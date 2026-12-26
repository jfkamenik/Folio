"""Offline tests for catch-up against realistic paginated arXiv Atom responses."""

import io
import unittest
import xml.etree.ElementTree as ET
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit

import feeds


FIRST = "2026-12-23"
LAST = "2026-12-25"


def entry(identifier="2612.11111", day=FIRST, categories=("hep-ph",)):
    terms = "".join(f'<category term="{code}"/>' for code in categories)
    return f"""<entry>
      <id>https://arxiv.org/abs/{identifier}</id>
      <published>{day}T23:59:52Z</published><updated>2027-01-03T00:00:00Z</updated>
      <title>New results</title><summary>Abstract</summary>{terms}
    </entry>"""


def page(*entries, offset=0, total=None):
    return ET.fromstring(f"""
      <feed xmlns="http://www.w3.org/2005/Atom" xmlns:o="http://a9.com/-/spec/opensearch/1.1/">
        <o:totalResults>{len(entries) if total is None else total}</o:totalResults>
        <o:startIndex>{offset}</o:startIndex>
        {''.join(entries)}
      </feed>""")


def params(call):
    return parse_qs(urlsplit(call.args[0]).query)


@patch("feeds._xml")
class HistoryTests(unittest.TestCase):
    def test_inclusive_utc_submission_range_and_paging(self, xml):
        xml.side_effect = [
            page(entry("2612.10001", LAST, ("gr-qc", "hep-th")), total=3),
            page(entry(), entry("2612.11111v2", categories=("hep-th",)), total=3, offset=1),
        ]
        result = feeds.history([" HEP-PH", "hep-th", "hep-ph"], FIRST, LAST)
        first, second = map(params, xml.call_args_list)
        self.assertEqual(first["search_query"], [
            "(cat:hep-ph OR cat:hep-th) AND submittedDate:[202612230000 TO 202612252359]"])
        self.assertEqual(first["sortBy"], ["submittedDate"])
        self.assertEqual(second, dict(first, start=["1"]))
        self.assertEqual(result["warnings"], [])
        cross, merged = result["papers"]
        self.assertEqual(cross["date"], LAST)
        self.assertEqual(merged["date"], FIRST)
        self.assertEqual(merged["categories"], ["hep-ph", "hep-th"])

    def test_archives_and_aliases(self, xml):
        xml.return_value = page(entry(categories=("astro-ph.CO",)),
                                entry("2612.22222", categories=("math-ph",)))
        result = feeds.history(["astro-ph", "astro-ph.CO", "math.MP"], FIRST, FIRST)
        self.assertEqual(len(result["papers"]), 2)
        query = params(xml.call_args)["search_query"][0]
        self.assertIn("cat:astro-ph.*", query)
        self.assertNotIn("cat:astro-ph.CO", query)
        self.assertIn("cat:math-ph", query)

    @patch("feeds._WINDOW", 2)
    def test_large_result_is_split_on_disjoint_days(self, xml):
        xml.side_effect = [page(total=3), page(entry("2612.22222", LAST)),
                           page(entry("2612.33333", "2026-12-24"), entry())]
        result = feeds.history(["hep-ph"], FIRST, LAST)
        self.assertEqual(len(result["papers"]), 3)
        self.assertEqual(result["warnings"], [])
        _, newer, older = map(params, xml.call_args_list)
        self.assertIn("[202612250000 TO 202612252359]", newer["search_query"][0])
        self.assertIn("[202612230000 TO 202612242359]", older["search_query"][0])

    def test_partial_results_report_missing_coverage(self, xml):
        for failure in (ValueError("Timed out"), page(total=2, offset=1),
                        page(entry(), total=2, offset=1), page(entry(), total=2),
                        page(entry(), total=3, offset=1), ET.fromstring("<feed/>")):
            with self.subTest(failure=failure):
                xml.side_effect = [page(entry(), total=2), failure]
                result = feeds.history(["hep-ph"], FIRST, LAST)
                self.assertEqual(len(result["papers"]), 1)
                self.assertIn("incomplete", result["warnings"][0])

    def test_skip_invalid_records(self, xml):
        xml.return_value = page(entry(), entry(day="2026-12-22"), entry(day="2026-12-26"),
                                entry(categories=("hep-th",)), "<entry/>")
        result = feeds.history(["hep-ph"], FIRST, LAST)
        self.assertEqual(len(result["papers"]), 1)
        self.assertIn("Skipped 4", result["warnings"][0])

    def test_empty_results_and_failed_requests_are_distinct(self, xml):
        xml.return_value = page()
        self.assertEqual(feeds.history(["hep-ph"], FIRST, LAST), {"papers": [], "warnings": []})
        xml.side_effect = ValueError("Offline")
        with self.assertRaisesRegex(ValueError, "Offline"):
            feeds.history(["hep-ph"], FIRST, LAST)

    @patch("feeds._SUBJECT_BATCH", 1)
    def test_rate_limit_stops_following_batches(self, xml):
        error = ValueError("Rate limited")
        error.__cause__ = HTTPError("https://export.arxiv.org", 429, "", {}, io.BytesIO())
        self.addCleanup(error.__cause__.close)
        xml.side_effect = [page(entry()), error]
        result = feeds.history(["hep-ph", "hep-th", "hep-lat"], FIRST, LAST)
        self.assertEqual(len(result["papers"]), 1)
        self.assertIn("Rate limited", result["warnings"][0])
        self.assertEqual(xml.call_count, 2)

    def test_validate_before_network(self, xml):
        for start, end in [(LAST, FIRST), ("bad", LAST), ("20261223", LAST), (None, LAST)]:
            with self.assertRaises(ValueError):
                feeds.history(["hep-ph"], start, end)
        with self.assertRaises(ValueError):
            feeds.history(["hep-ph+OR+all"], FIRST, LAST)
        xml.assert_not_called()


if __name__ == "__main__":
    unittest.main()
