"""Install or remove Folio's per-user morning refresh job."""
import os
from pathlib import Path
import plistlib
import subprocess
import sys

LABEL = "org.folio.arxiv-reader.morning"
TARGET = "gui/" + str(os.getuid())
JOB = Path.home() / "Library" / "LaunchAgents" / (LABEL + ".plist")
STORE = Path.home() / "Library" / "Application Support" / "Folio"
ENGINE = Path.home() / "Applications" / "Folio.app" / "Contents" / "Resources" / "engine.py"


def launch(*args, **kw):
    return subprocess.run(["/bin/launchctl", *args], **kw)


def config():
    python = next(p for p in ("/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3")
                  if os.access(p, os.X_OK))
    return dict(Label=LABEL, ProgramArguments=[python,"-I","-B",str(ENGINE),"morning"],
                RunAtLoad=True, ProcessType="Background",
                StartCalendarInterval=[dict(Hour=h,Minute=15) for h in (7,8,10)],
                StandardOutPath=str(STORE / "refresh.log"),
                StandardErrorPath=str(STORE / "refresh-error.log"))


def main():
    if sys.argv[1:] not in (["install"], ["remove"]):
        raise SystemExit("Use schedule.py install or schedule.py remove")
    if JOB.is_symlink() or (JOB.exists() and str(ENGINE) not in plistlib.loads(JOB.read_bytes()).get("ProgramArguments", [])):
        raise SystemExit(f"Unexpected job at {JOB}. Left unchanged.")
    if sys.argv[1]=="install" and not ENGINE.is_file():
        raise SystemExit("Install Folio in ~/Applications first.")
    if not launch("print", TARGET+"/"+LABEL, capture_output=True).returncode:
        launch("bootout", TARGET+"/"+LABEL, check=True)
    if sys.argv[1]=="remove":
        JOB.unlink(missing_ok=True)
        print("Morning refresh disabled. The library was preserved.")
        return
    JOB.parent.mkdir(exist_ok=True,parents=True)
    STORE.mkdir(exist_ok=True,parents=True,mode=0o700)
    JOB.write_bytes(plistlib.dumps(config()))
    JOB.chmod(0o644)
    launch("bootstrap", TARGET,str(JOB),check=True)
    print("Folio refresh installed at 07:15 local time with catch-up on login and retries at 08:15 and 10:15.")


if __name__=="__main__":
    main()
