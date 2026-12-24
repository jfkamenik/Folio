"""Offline regression tests for daily release and seed ingestion."""

import io
import unittest
import xml.etree.ElementTree as ET
from datetime import datetime
from unittest.mock import patch
from urllib.error import HTTPError

import feeds


THURSDAY = "Thu, 24 Dec 2026 00:00:00 -0500"
FRIDAY = "Fri, 25 Dec 2026 00:00:00 -0500"


def rss(items="", release=THURSDAY):
    return ET.fromstring(f"""
        <rss xmlns:dc="http://purl.org/dc/elements/1.1/"
             xmlns:arxiv="http://arxiv.org/schemas/atom">
          <channel>
            <lastBuildDate>Sat, 26 Dec 2026 16:30:00 +0000</lastBuildDate>
            <pubDate>{release}</pubDate>
            {items}
          </channel>
        </rss>""")


def item(identifier="2612.12345", kind="new", subject="hep-ph", release=THURSDAY):
    return rf"""
        <item>
          <title>$\mu$ decay &amp; $\nu$</title>
          <link>https://arxiv.org/abs/{identifier}</link>
          <description>arXiv:{identifier}v1 Announce Type: {kind}
            Abstract: A limit $m &lt; 2$ for $\mu$ decay.</description>
          <category>{subject}</category>
          <pubDate>{release}</pubDate>
          <arxiv:announce_type>{kind}</arxiv:announce_type>
          <dc:creator>A. A. Example (University, Country), P. Te\v{{s}}ek,
            A. B. Smith, Jr., H. B\"oer</dc:creator>
        </item>"""


class FeedTests(unittest.TestCase):
    def test_category_input(self):
        self.assertEqual(feeds.validate_categories(
            [" HEP-PH ", "hep-ph", "astro-PH.co", "cs.lg", "physics.INS-DET"]),
            ["hep-ph", "astro-ph.CO", "cs.LG", "physics.ins-det"])
        for bad in ([], ["cs.AI", ""], ["hep-typo"], ["../rss"], ["hep-ph?evil"]):
            with self.assertRaises(ValueError):
                feeds.validate_categories(bad)

    def test_id_normalization(self):
        for text, expected in [
            ("arXiv: 2612.12345v1", "2612.12345"),
            ("https://arxiv.org/pdf/hep-ph/9901234v2.pdf#page=2", "hep-ph/9901234"),
            ("https://arxiv.org/html/1706.03762v7", "1706.03762"),
            ("https://doi.org/10.48550/arXiv.1308.1234", "1308.1234"),
            ("https://arxiv.org/abs/math.GT/0309136", "math/0309136"),
        ]:
            self.assertEqual(feeds.normalize_id(text), expected)
        for bad in ("arxiv:", "2613.12233", "https://example.com/abs/2612.12345", "2612.1234&n=99"):
            with self.assertRaises(ValueError):
                feeds.normalize_id(bad)

    @patch("feeds._expected_date", return_value="2026-12-24")
    @patch("feeds._xml")
    def test_release_math_authors_deduplication(self, xml, _):
        xml.return_value = rss(item() + item("2612.12345v1", "cross", "hep-th") +
                               item("2612.12346", "replace") + item("2612.12347", "replace-cross") +
                               item("2612.12348", "cross", "hep-th"))
        result = feeds.fetch(["hep-ph", "hep-th"])
        xml.assert_called_once_with("https://rss.arxiv.org/rss/hep-ph+hep-th")
        self.assertEqual(result["warnings"], [])
        self.assertEqual(result["date"], "2026-12-24")
        self.assertEqual([p["id"] for p in result["papers"]], ["2612.12345", "2612.12348"])
        first = result["papers"][0]
        self.assertEqual(first["date"], result["date"])
        self.assertEqual(first["categories"], ["hep-ph", "hep-th"])
        self.assertEqual(first["authors"], ["A. A. Example", "P. Tešek", "A. B. Smith, Jr.", "H. Böer"])
        self.assertEqual(first["title"], r"$\mu$ decay & $\nu$")
        self.assertEqual(first["abstract"], r"A limit $m < 2$ for $\mu$ decay.")

    @patch("feeds._expected_date", return_value="2026-12-25")
    @patch("feeds._xml")
    def test_mixed_and_malformed_releases(self, xml, _):
        xml.side_effect = [
            rss(item()),
            rss(item("2612.12346", release=FRIDAY) + item("2612.12347") +
                item("broken", release=FRIDAY), FRIDAY),
            ValueError("Offline"),
        ]
        result = feeds.fetch(feeds.CATEGORIES[:33])
        self.assertEqual(result["date"], "2026-12-25")
        self.assertEqual([p["id"] for p in result["papers"]], ["2612.12346"])
        self.assertEqual(len(result["warnings"]), 3)

    @patch("feeds._expected_date", return_value="2026-12-25")
    @patch("feeds._xml")
    def test_stale_and_empty_release(self, xml, _):
        xml.return_value = rss()
        result = feeds.fetch(["hep-th"])
        self.assertEqual(result["date"], "2026-12-24")
        self.assertEqual(result["papers"], [])
        self.assertTrue(result["warnings"])

    @patch("feeds.datetime")
    def test_weekend_uses_friday(self, clock):
        for day in (25, 26, 27):
            clock.now.return_value = datetime(2026, 12, day, 9)
            self.assertEqual(feeds._expected_date(), "2026-12-25")

    @patch("feeds._expected_date", return_value="2026-12-24")
    @patch("feeds._xml")
    def test_split_saturated_combined_feed(self, xml, _):
        xml.side_effect = [rss("<item/>" * 2000), rss(item()), rss(item("2612.12346"))]
        result = feeds.fetch(["cs", "math"])
        self.assertEqual(len(result["papers"]), 2)
        self.assertEqual(xml.call_count, 3)

    @patch("feeds._next_request", 0)
    @patch("feeds.time.sleep")
    @patch("feeds.urlopen")
    def test_rate_limit_aborts_remaining_requests(self, urlopen, _):
        urlopen.side_effect = HTTPError("https://rss.arxiv.org", 429, "Slow down", {}, io.BytesIO())
        with self.assertRaisesRegex(ValueError, "limiting"):
            feeds.fetch(feeds.CATEGORIES[:33])
        self.assertEqual(urlopen.call_count, 1)

    @patch("feeds._next_request", 0)
    @patch("feeds.time.sleep")
    @patch("feeds.urlopen")
    def test_malformed_xml_and_pacing(self, urlopen, sleep):
        urlopen.side_effect = [io.BytesIO(b"bad xml"), io.BytesIO(b"<rss/>")]
        for _ in range(2):
            with self.assertRaises(ValueError):
                feeds.fetch(["hep-th"])
        sleep.assert_called_once()
        self.assertGreater(sleep.call_args.args[0], 2.9)

    @patch("feeds._xml")
    def test_seed_lookup(self, xml):
        xml.return_value = ET.fromstring(r"""
          <feed xmlns="http://www.w3.org/2005/Atom" xmlns:arxiv="http://arxiv.org/schemas/atom">
            <entry>
              <id>http://arxiv.org/abs/2612.12345v2</id>
              <published>2026-12-20T08:59:52Z</published><updated>2026-12-22T11:00:00Z</updated>
              <title>My title</title><summary>My $\nu$ abstract.</summary>
              <author><name>G. B\"oer</name></author><author><name>Y. Yu</name></author>
              <category term="hep-th"/><category term="hep-ph"/>
              <arxiv:primary_category term="hep-ph"/>
            </entry>
          </feed>""")
        paper = feeds.lookup("https://arxiv.org/pdf/2612.12345v1.pdf")
        xml.assert_called_once_with("https://export.arxiv.org/api/query?id_list=2612.12345")
        self.assertEqual(paper["authors"], ["G. Böer", "Y. Yu"])
        self.assertEqual(paper["categories"], ["hep-ph", "hep-th"])
        self.assertEqual(paper["date"], "2026-12-20")
        with self.assertRaisesRegex(ValueError, "No paper"):
            feeds.lookup("1001.0012")


if __name__ == "__main__":
    unittest.main()
