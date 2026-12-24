"""Offline tests of the public profile importers and title disambiguation."""

import unittest
import xml.etree.ElementTree as ET
from unittest.mock import patch

import profiles


SCHOLAR = "https://scholar.google.com/citations?user=AbCdEf012345&hl=en"
ROW = """
<tr class="gsc_a_tr"><td class="gsc_a_t"><a class="gsc_a_at">{}</a>
<div class="gs_gray">A Example, P Test, ...</div><div class="gs_gray">Journal</div></td>
<td class="gsc_a_y"><span>2025</span></td></tr>
"""
HTML = ('<div id="gsc_prf_in">Ana Example</div>'
        + ROW.format('New <svg aria-label="B"></svg> decays')
        + ROW.format("New B decays") + ROW.format("Correction: New B decays")
        + ROW.format("Cold dark matter"))
ATOM = ET.fromstring("""
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Ana Example's articles on arXiv</title>
  <entry>
    <id>https://arxiv.org/abs/2401.12345v2</id>
    <title>New B decays</title>
    <summary>Some physics.</summary>
    <published>2024-01-19T13:00:00Z</published>
    <author><name>Ana Example</name></author>
    <category term="hep-ph"/>
  </entry>
  <entry>
    <id>https://arxiv.org/abs/2502.12345v1</id>
    <title>Different subject</title>
    <summary>Not from Scholar.</summary>
    <published>2025-02-19T13:00:00Z</published>
    <author><name>Ana Example</name></author>
    <category term="math.AG"/>
  </entry>
  <entry><title>Malformed entry without ID</title></entry>
</feed>""")


class ProfileTests(unittest.TestCase):
    @patch("profiles.feeds._xml", return_value=ATOM)
    def test_atom(self, xml):
        source = "https://arxiv.org/a/example_a_1.html?tracking=foo"
        profile = profiles.import_profile(source)
        xml.assert_called_once_with("https://arxiv.org/a/example_a_1.atom")
        self.assertEqual(profile["name"], "Ana Example")
        self.assertEqual(profile["source"], source)
        self.assertEqual(profile["categories"], ["math.AG", "hep-ph"])
        self.assertEqual([p["id"] for p in profile["works"]], ["2502.12345", "2401.12345"])

    @patch("profiles.feeds._xml", return_value=ATOM)
    def test_name(self, xml):
        profile = profiles.import_profile("Example, Ana")
        self.assertEqual(profile["name"], "Ana Example")
        self.assertIn("other researchers", profile["note"])
        self.assertIn("sortBy=submittedDate", xml.call_args.args[0])

    @patch("profiles._read", return_value=HTML)
    @patch("profiles.feeds._xml", return_value=ATOM)
    def test_scholar_enrichment(self, xml, read):
        profile = profiles.import_profile(SCHOLAR)
        self.assertIn("sortby=pubdate", read.call_args.args[0])
        self.assertEqual(len(profile["works"]), 2)
        recent, matched = profile["works"]
        self.assertEqual(recent["title"], "Cold dark matter")
        self.assertEqual(recent["authors"], ["A Example", "P Test"])
        self.assertEqual(matched["id"], "2401.12345")
        self.assertEqual(matched["date"], "2024-01-19")
        self.assertEqual(profile["categories"], ["hep-ph"])
        self.assertNotIn("2502.12345", str(profile))

    @patch("profiles._read", return_value=HTML)
    @patch("profiles.feeds._xml", side_effect=ValueError("API offline"))
    def test_title_only(self, xml, read):
        profile = profiles.import_profile(SCHOLAR)
        self.assertEqual(profile["provider"], "Google Scholar")
        self.assertEqual(profile["categories"], [])
        self.assertEqual(len(profile["works"]), 2)
        self.assertIn("titles", profile["note"])

    @patch("profiles._read", return_value="<html>Sorry</html>")
    def test_blocked_page(self, read):
        with self.assertRaisesRegex(ValueError, "public publication list"):
            profiles.import_profile(SCHOLAR)

    @patch("profiles._read")
    @patch("profiles.feeds._xml")
    def test_invalid_input_never_fetched(self, xml, read):
        for source in ("", "John", "https://example.com/a/example_j_1",
                       "https://arxiv.org/abs/2502.12345", "http://localhost:3000/foo",
                       "https://scholar.google.com/citations?user=abc/123",
                       "https://arxiv.org/a/example_j_1/../../other"):
            with self.subTest(source=source), self.assertRaises(ValueError):
                profiles.import_profile(source)
        xml.assert_not_called()
        read.assert_not_called()

    @patch("profiles._inspire_records")
    def test_curated_id_requires_two_distinct_matches(self, records):
        author = {"name": {"value": "Example, Ana"},
                  "ids": [{"schema": "INSPIRE BAI", "value": "A.Example.1"}]}
        papers = [{"arxiv_eprints": [{"value": "2401.1234" + str(i), "categories": ["hep-ph"]}],
                   "titles": [{"source": "arXiv", "title": title}],
                   "preprint_date": "2024-01-12",
                   "authors": [{"full_name": "Example, Ana"}],
                   "abstracts": [{"source": "arXiv", "value": r"On $B\\to K$."}]}
                  for i, title in enumerate(["New B decays", "Cold dark matter", "Neutrino masses"])]
        records.side_effect = [[author], papers, [author], papers]
        self.assertFalse(profiles._inspire("Ana Example", {"newbdecays"}))
        works = profiles._inspire("Ana Example", {"newbdecays", "colddarkmatter"})
        self.assertEqual(len(works), 3)
        self.assertEqual(works[0]["abstract"], r"On $B\to K$.")
        self.assertEqual(works[0]["authors"], ["Ana Example"])


if __name__ == "__main__":
    unittest.main()
