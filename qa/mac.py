"""Offline Mac UI smoke test. Run with python3 -B qa/mac.py in a GUI session."""
import contextlib
import datetime as dt
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import engine


def seed(db):
    today = dt.datetime.now(dt.timezone.utc).date()
    categories = ["hep-ph", "astro-ph.HE", "hep-ex"]

    def paper(i, title, abstract, category=0, days=0):
        date = today - dt.timedelta(days=days)
        return dict(id=f"{date:%y%m}.{i:05d}", date=date.isoformat(), title=title, abstract=abstract,
                    authors=["L. Navarro", "A. Chen", "R. Taylor"], categories=[categories[category]])

    works = [paper(12, "Rare B decays and light scalar particles", "Angular observables for meson decays.", days=120),
             paper(13, "Ultra-high-energy cosmic rays", "Shower depth and cosmic ray composition.", 1, 180),
             paper(14, "Dark matter at colliders", "Searches with displaced jets.", 2, 240)]
    engine.activate(db, dict(source="Alex Example", name="Alex Example", provider="arXiv",
                             works=works, categories=categories))
    papers = [
        paper(1234, "Searching for light scalars in rare $B$ meson decays",
              "We study how angular observables in rare meson decays can distinguish a light scalar from a "
              "contact interaction. Using simulated events, we compare the sensitivity of several strategies and "
              "identify which measurements best separate the two hypotheses. We also examine how detector "
              "acceptance changes these observables across the accessible range of masses."),
        paper(2345, "Reconstructing the composition of ultra-high-energy cosmic rays",
              "We explore the relationship between air shower development and the mass of the primary cosmic ray. "
              "We combine the depth of the shower maximum with ground-level muon measurements to quantify how "
              "hadronic uncertainties affect composition estimates. We also examine how detector acceptance and "
              "atmospheric conditions affect the measurement.", 1),
        paper(3456, "Probing dark matter with displaced jets at future colliders",
              "This study examines displaced jets as signatures of a dark sector across several future collider designs.", 2),
    ]
    papers[1]["authors"] = ["T. Moreno", "M. Rivera"]
    papers += [paper(4000+i, f"Study {i} of the early universe", "A simulated observation.", i % 3)
               for i in range(40)]
    row = engine.current(db)
    engine.record(db, row, dict(papers=papers, date=today.isoformat(), warnings=[]))
    older = paper(5000, "A distinct historical result", "An earlier submission.", 1, 1)
    with patch.object(engine.feeds, "history", return_value=dict(papers=papers+[older], warnings=[])):
        engine.catchup(db, row, 3)


# Each line runs in WKWebView. A non-true answer, JS exception or early exit fails the test.
STEPS = """
return library==='daily'&&filtered.length===43&&shown<filtered.length&&shown>0
window.initial=shown;$('#scroller').scrollTop=$('#scroller').scrollHeight;return true
return shown>window.initial&&$('#list').children.length===shown
for(let i=0;i<43;i++)document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'j',bubbles:true}));return shown===43&&cursor===42&&$('.focused').dataset.rank==='43'&&!!$('[data-act=top]')
const q=$('#query');q.value=filtered[42].id;q.dispatchEvent(new Event('input'));return shown===1&&$('.card').dataset.rank==='43'
await action('clear');await action('catchup');$('#days').value=0;rangeHint();return $('[data-act=fetchHistory]').disabled
await action('range',$('[data-act=range][data-value="3"]'));return $('#days').value==='3'&&!$('[data-act=fetchHistory]').disabled
await action('previousSearch');return library==='catchup'&&filtered.length===44&&!!$('.submitted')
$('#query').value='distinct historical';render();await action('save',$('[data-act=save]'));await action('like',$('[data-act=like]'));return !!state.marks[filtered[0].id].saved&&state.marks[filtered[0].id].vote===1
await action('saved');return shown===1&&$('.card h2').innerText.includes('historical')
await action('daily');return filtered.length===43&&$('#scroller').scrollTop===0
""".strip().splitlines()


def run():
    app = subprocess.check_output(["bash", "build.sh", "--qa"], cwd=ROOT, text=True).strip()
    with tempfile.TemporaryDirectory() as folder:
        engine.HOME = Path(folder) / "library"
        with contextlib.closing(engine.connect()) as db:
            seed(db)
        (Path(folder) / "steps.txt").write_text("\n".join(STEPS))
        env = dict(os.environ, FOLIO_HOME=str(engine.HOME), FOLIO_QA=folder)
        log = subprocess.check_output([app + "/Contents/MacOS/Folio"], env=env, text=True, timeout=90)
        if any(f"step {i} success(1)" not in log for i in range(len(STEPS))):
            raise SystemExit("Mac UI check failed\n" + log)
        print(f"Folio for Mac · {len(STEPS)} UI checks passed")


if __name__ == "__main__":
    run()
