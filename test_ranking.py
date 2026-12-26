"""Offline behavior checks and an optional rolling author-retrieval benchmark.

    python3 -m unittest test_ranking
    python3 test_ranking.py --benchmark profile.json feed.json

The benchmark uses known authorship as a proxy for relevance. It cannot
establish what the reader will actually want to read or compare to iArxiv.
"""
import json
import sys
import unittest

from ranking import rank


def paper(pid, title, issued="2026-01-15", **extra):
    return {"id": pid, "title": title, "date": issued, "abstract": "",
            "authors": [], "categories": [], **extra}


def ordered(papers, works=None, **options):
    defaults = dict(topics=[], authors=[], feedback=[], seeds=[], half_life=2)
    return rank(papers, works or [], **{**defaults, **options})


class RankingTests(unittest.TestCase):
    def setUp(self):
        self.stars = paper("1", "Pulsars and stellar clusters")
        self.jets = paper("2", "Jets and muon showers")
        self.papers = [self.stars, self.jets]

    def test_time_decay_reverses_old_majority_without_forgetting_it(self):
        works = [paper("a", "Pulsars and stellar clusters", "2010-01-02"),
                 paper("b", "Pulsars and stellar clusters", "2012-03-04"),
                 paper("c", "Jets and muon showers", "2025-08-08")]
        flat = ordered(self.papers, works, half_life=1e6)
        recent = ordered(self.papers, works)
        self.assertEqual(flat[0]["id"], "1")
        self.assertEqual(recent[0]["id"], "2")
        self.assertGreater(recent[-1]["score"], 0)

    def test_large_teams_dont_dominate(self):
        works = [dict(self.stars, id="a", authors=["X. Brown"] * 500),
                 dict(self.jets, id="b", authors=["J. Jones"])]
        ranked = ordered([dict(self.stars, authors=["X. Brown"]), self.jets], works)
        self.assertEqual(ranked[0]["id"], "2")
        self.assertNotIn("Brown", str(ranked[1]["reasons"]))

    def test_long_range_uses_one_global_ranking(self):
        candidates = [paper(str(i), "Stellar clusters") for i in range(1100)]
        candidates.append(paper("last", "Muon showers and jets"))
        results = ordered(candidates, works=[self.jets])
        self.assertEqual(results[0]["id"], "last")
        self.assertEqual(len(results), len(candidates))
        self.assertEqual(results[1]["score"], results[-1]["score"])

    def test_recurring_coauthor(self):
        works = [paper(pid, "Lorentz symmetry", authors=["H. Brown"]) for pid in ("a", "b")]
        result = ordered([self.stars, dict(self.jets, authors=["Henry Brown"])], works)
        self.assertEqual(result[0]["id"], "2")
        self.assertIn("Coauthor", str(result[0]["reasons"]))

    def test_topic_and_followed_author(self):
        self.assertEqual(ordered(self.papers, topics=["muon showers"])[0]["id"], "2")
        people = [dict(self.stars, authors=["James Doe"]),
                  dict(self.jets, authors=["Jérémie Doe"])]
        self.assertEqual(ordered(people, authors=["Doe, Jeremie"])[0]["id"], "2")

    def test_anchors_can_suggest_an_unfamiliar_subject(self):
        seed = paper("a", "Transverse muon showers")
        first = ordered(self.papers, seeds=[seed])[0]
        self.assertEqual(first["id"], "2")
        self.assertEqual(first["related"][0]["id"], "a")
        self.assertIn(seed["title"], first["digest"])

    def test_feedback_generalizes_both_ways(self):
        old = paper("a", "Future muon showers")
        positive = ordered(self.papers, feedback=[dict(old, vote=1)])
        negative = ordered(self.papers[::-1], feedback=[dict(old, vote=-1)])
        self.assertEqual(positive[0]["id"], "2")
        self.assertEqual(negative[0]["id"], "1")
        self.assertIn("downranked", str(negative[-1]["reasons"]))

    def test_no_self_feedback(self):
        first = ordered([self.jets], feedback=[dict(self.jets, id="arXiv:2v3", vote=1)])[0]
        self.assertEqual(first["score"], 0)

    def test_physics_notation_and_spelling(self):
        p = paper("3", r"Flavour violation in $B\rightarrow K$ transitions")
        q = ordered([self.stars, p], topics=["B → K", "flavor violation"])[0]
        self.assertEqual(q["id"], "3")
        self.assertGreater(q["score"], ordered([p], topics=["B → K"])[0]["score"])
        for topic, title in [("UHECR", "Ultra-high energy cosmic rays"),
                             ("SMEFT", "Standard Model effective field theory"),
                             (r"b\to s", "b → s transitions")]:
            self.assertGreater(ordered([paper("0", title)], topics=[topic])[0]["score"], 0)

    def test_explanation_and_digest_grounded_in_input(self):
        sentence = "We find that muon showers can penetrate to the surface."
        p = dict(self.jets, abstract="We describe the apparatus. " + sentence)
        ref = paper("a", "Jets and muon showers", "2024-01-01")
        result = ordered([p], [ref])[0]
        self.assertIn("2024", result["digest"])
        self.assertTrue(result["digest"].endswith(sentence))
        self.assertEqual(result["related"][0]["title"], ref["title"])
        self.assertNotIn("digest", p)
        self.assertNotIn("score", ref)

    def test_incomplete_records_and_empty_inputs(self):
        self.assertEqual(ordered([]), [])
        result = ordered([{}, {"title": None}], [{"date": "unknown", "authors": None}])
        self.assertEqual(len(result), 2)
        self.assertEqual([x["score"] for x in result], [0, 0])


def benchmark(profile_path, feed_path):
    with open(profile_path, encoding="utf-8") as file:
        works = json.load(file)["works"]
    with open(feed_path, encoding="utf-8") as file:
        papers = json.load(file)["papers"]
    works = [p for p in works if p.get("date") and p.get("id")]
    known = {w["id"] for w in works}
    distractors = [p for p in papers if p["id"] not in known]
    latest = max(int(p["date"][:4]) for p in works)
    print(f"Rolling retrieval test against {len(distractors)} other papers.")
    print("First held-out year, training size, held-out size, AP flat, AP two-year")
    folds = []
    for year in range(latest - 4, latest + 1):
        split = f"{year}-01-01"
        train = [p for p in works if p["date"] < split]
        # Hold out all subsequent small-team works. Omit categories, names
        # and dates so retrieval is based purely on title and abstract.
        test = [p for p in works if p["date"] >= split and len(p["authors"]) < 10]
        if not train or not test:
            continue
        targets = {p["id"] for p in test}
        pool = [dict(p, authors=[], categories=[], date=split) for p in distractors + test]
        def average_precision(years):
            ranked = ordered(pool, train, half_life=years)
            positions = [i for i, p in enumerate(ranked, 1) if p["id"] in targets]
            return sum(j / r for j, r in enumerate(positions, 1)) / len(targets)
        flat, recent = average_precision(1e6), average_precision(2)
        folds.append((flat, recent))
        print(year, len(train), len(test), f"{flat:.3f}", f"{recent:.3f}")
    if folds:
        print("Mean AP", *(f"{sum(v) / len(v):.3f}" for v in zip(*folds)))
    print("Overlapping folds. Authorship is only a proxy for interest.")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--benchmark":
        benchmark(*sys.argv[2:])
    else:
        unittest.main()
