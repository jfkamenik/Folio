"""Offline Mac UI smoke test. Run with python3 -B qa/mac.py in a GUI session."""
import contextlib
from http.server import HTTPServer
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import engine
from desktop import LocalModel, STEPS, seed


def run():
    app = subprocess.check_output(["bash", "build.sh", "--qa"], cwd=ROOT, text=True).strip()
    with tempfile.TemporaryDirectory() as folder:
        engine.HOME = Path(folder) / "library"
        with contextlib.closing(engine.connect()) as db:
            seed(db)
        (Path(folder) / "steps.txt").write_text("\n".join(STEPS))
        env = dict(os.environ, FOLIO_HOME=str(engine.HOME), FOLIO_QA=folder)
        with HTTPServer(("127.0.0.1", 0), LocalModel) as server:
            server.calls = 0
            env["FOLIO_TEST_PORT"] = str(server.server_port)
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                log = subprocess.check_output([app + "/Contents/MacOS/Folio"], env=env, text=True, timeout=90)
            finally:
                server.shutdown()
        if any(f"step {i} success(1)" not in log for i in range(len(STEPS))):
            raise SystemExit("Mac UI check failed\n" + log)
        assert server.calls == 2, "Unexpected summary request count"
        print(f"Folio for Mac · {len(STEPS)} UI checks passed")


if __name__ == "__main__":
    run()
