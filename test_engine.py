import datetime as dt
import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch
import engine
import schedule


def paper(code, title, day="2026-02-02"):
    return dict(id=code, title=title, date=day, authors=["A. Test"], categories=["hep-ph"],
                abstract="We measure " + title + ".")


PAPER = paper("2602.00001", "Muon neutrino oscillations")
ALSO = paper("2602.00002", "Axion couplings")
PROFILE = dict(source="A Author", name="A Author", provider="arXiv", categories=["hep-ph"],
               works=[paper("2302.00003", "Neutrino oscillations","2023-02-02")])
ISSUE = dict(papers=[PAPER,ALSO], date=PAPER["date"], warnings=[])


class EngineTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = patch.object(engine,"HOME",Path(tmp.name))
        home.start()
        self.addCleanup(home.stop)
        self.db = engine.connect()
        self.addCleanup(self.db.close)
        engine.activate(self.db,PROFILE)
        self.record(ISSUE)

    def record(self, data):
        return engine.record(self.db, engine.current(self.db), data)

    def ask(self, op="view", **args):
        return engine.dispatch(self.db,dict(op=op, key=1, **args))

    def test_schedule(self):
        cfg = schedule.config()
        self.assertTrue(cfg["RunAtLoad"])
        self.assertEqual(cfg["StartCalendarInterval"][0],dict(Hour=7, Minute=15))
        self.assertEqual(cfg["ProgramArguments"][-1],"morning")
        row = dict(engine.current(self.db))
        row.update(checked=time.time()-86400,attempt=time.time()-86400)
        class Morning(dt.datetime):
            @classmethod
            def now(cls, tz=None):
                return cls.combine(dt.date.today(), engine.TARGET)
        with patch.object(engine.dt, "datetime", Morning):
            self.assertTrue(engine.due(row))
            # A completed release prevents the fallback timers from polling.
            row.update(checked=Morning.now().timestamp(),retry=0)
            self.assertFalse(engine.due(row))
            row.update(retry=1)
            self.assertTrue(engine.due(row))
            row.update(attempt=time.time())
            self.assertFalse(engine.due(row))

    def test_offline(self):
        with patch.object(engine.feeds, "fetch",side_effect=ValueError("offline")):
            with self.assertRaisesRegex(ValueError,"offline"):
                self.ask("refresh")
        view = self.ask()
        self.assertIn("offline",view["warning"])
        self.assertEqual(len(view["papers"]),2)
        with patch.object(engine.feeds, "fetch") as fetch:
            self.assertTrue(self.ask("morning")["skipped"])
            fetch.assert_not_called()

    def test_stale_and_empty_keep_previous(self):
        self.record(dict(ISSUE,papers=[],date="2026-02-04"))
        self.record(dict(ISSUE,date="2026-02-01"))
        self.assertEqual(self.ask()["days"],[PAPER["date"]])
        self.assertEqual(len(self.ask()["papers"]),2)
        self.record(dict(ISSUE,papers=[PAPER],warnings=["partial"]))
        self.assertEqual(len(self.ask()["papers"]),2)

    def test_profile_isolation_and_persistence(self):
        self.ask("mark",field="saved",value=1,id=PAPER["id"],day=PAPER["date"])
        self.ask("mark",field="vote",value=-1,id=PAPER["id"],day=PAPER["date"])
        engine.activate(self.db,dict(PROFILE,source="B Author",name="B Author"))
        self.assertFalse(self.ask()["marks"])
        with self.assertRaises(ValueError):
            self.ask("mark",field="vote",value=1,id=PAPER["id"],day=PAPER["date"])
        self.ask("switch",target=1)
        self.assertTrue(self.ask()["marks"][PAPER["id"]]["saved"])
        self.assertEqual(self.ask(library="feedback")["papers"][0]["id"],PAPER["id"])
        self.assertEqual(self.ask()["marks"][PAPER["id"]]["vote"],-1)
        with patch.object(engine,"MAX_ISSUES",1):
            self.record(dict(ISSUE,papers=[ALSO],date="2026-02-05"))
        self.assertEqual(len(self.ask()["days"]),1)
        self.assertEqual(self.ask(library="saved")["papers"][0]["id"],PAPER["id"])
        self.ask("mark",field="vote",value=0,id=PAPER["id"],day=PAPER["date"])
        self.assertFalse(self.ask(library="feedback")["papers"])
        self.assertTrue(self.ask(library="saved")["papers"])

    def test_preferences_and_seed(self):
        cfg = self.ask()["prefs"]
        self.assertEqual(self.ask()["papers"][0]["id"],PAPER["id"])
        cfg.update(topics=["axion"],seeds=["https://arxiv.org/abs/"+ALSO["id"]+"v1"])
        with patch.object(engine.feeds,"lookup",side_effect=AssertionError):
            self.assertFalse(self.ask("configure",prefs=cfg)["refresh"])
        self.assertEqual(self.ask()["papers"][0]["id"],ALSO["id"])
        cfg.update(categories=["cs.X-invalid"])
        with self.assertRaises(ValueError):
            self.ask("configure",prefs=cfg)
        self.assertEqual(self.ask()["prefs"]["categories"],["hep-ph"])

    def test_skip_authored_and_snapshot(self):
        self.record(dict(ISSUE,papers=[PAPER,ALSO]+PROFILE["works"]))
        self.assertEqual(len(self.ask()["papers"]),2)
        self.record(dict(ISSUE,papers=[ALSO],date="2026-02-03"))
        self.assertEqual(len(self.ask()["papers"]),1)
        self.assertEqual(len(self.ask(day=ISSUE["date"])["papers"]),2)

    def test_local_summary_only(self):
        cfg=dict(model="local",topics=["muon"])
        with patch.object(engine,"ollama",return_value={"models":[{"name":"a:cloud"},{"name":"local"}]}):
            self.assertEqual(engine.models(),["local"])
        with patch.object(engine,"ollama",side_effect=[{"models":[{"name":"local"}]},{"remote_host":"example.org"}]) as call:
            with self.assertRaisesRegex(ValueError,"downloaded"):
                engine.summarize(PAPER,cfg)
            self.assertEqual(call.call_count,2)
        with patch.object(engine,"ollama",side_effect=[{"models":[{"name":"local"}]}, {}, {"response":"Summary."}]) as call:
            summary=engine.summarize(self.ask()["papers"][0],cfg)
            self.assertEqual(summary["answer"],"Summary.")
            data=json.loads(call.call_args[0][1]["prompt"])
            self.assertEqual(data["topics"],["muon"])
            self.assertNotIn("authors",data)
            self.assertNotIn("source",data)

    def test_reject_downgrade(self):
        self.db.execute("UPDATE profiles SET updated=0")
        self.db.commit()
        bad=dict(PROFILE,works=[dict(PROFILE["works"][0],abstract="")])
        with patch.object(engine.feeds,"fetch",return_value=ISSUE), patch.object(engine.profiles,"import_profile",return_value=bad),patch.object(time,"sleep"):
            self.ask("refresh")
        self.assertIn("previous publication",self.ask()["warning"])
        self.assertEqual(self.ask()["updated"],0)


if __name__=="__main__":
    unittest.main()
