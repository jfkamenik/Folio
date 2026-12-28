"""Build Linux previews by default. Use --release for versioned distribution files."""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist"
ID = "org.folio.ArxivReader"
VERSION = "1.2.1"
LABEL = f"Folio-{VERSION}-linux"
UNITS = ("folio-arxiv.service", "folio-arxiv.timer")
DESKTOP = (ID + ".desktop", ID + ".svg")
CONTROL = """Package: folio-arxiv
Version: {version}
Architecture: all
Maintainer: Folio <10244016+jfkamenik@users.noreply.github.com>
Section: science
Priority: optional
Depends: python3 (>= 3.9), python3-gi, gir1.2-gtk-3.0, gir1.2-webkit2-4.1 (>= 2.40), gir1.2-secret-1, ca-certificates, poppler-utils
Recommends: fonts-cantarell, default-dbus-session-bus
Homepage: https://github.com/jfkamenik/Folio
Description: Personal arXiv reader for researchers
 Rank new papers, review recent submissions, save papers and optionally
 generate summaries using a local or hosted language model.
"""


def stage(folder):
    # Only package explicit runtime files. Never copy a checkout or user state wholesale.
    (folder / "linux").mkdir(parents=True)
    for name in ("engine.py", "feeds.py", "profiles.py", "ranking.py", "LICENSE"):
        shutil.copyfile(ROOT / name, folder / name)
    for name in ("folio.py", "summaries.py", "settings.py", *DESKTOP, *UNITS):
        shutil.copyfile(ROOT / "linux" / name, folder / "linux" / name)
    for name in ("folio-arxiv", "install.sh"):
        shutil.copyfile(ROOT / "linux" / name, folder / name)
        (folder / name).chmod(0o755)
    # The packaged guide can display the bundled screenshot even when offline.
    guide = (ROOT / "linux/README.md").read_text(encoding="utf-8")
    guide = re.sub(r"^\[linux-preview\]: .+$", "[linux-preview]: Feed.png", guide, flags=re.MULTILINE)
    (folder / "linux/README.md").write_text(guide, encoding="utf-8")
    for name in ("linux/Feed.png", "ui/index.html", "ui/folio.js", "ui/folio.css",
                 "ui/katex/LICENSE", "ui/katex/katex.min.js", "ui/katex/katex.min.css",
                 "ui/katex/fonts/KaTeX_*.woff2"):
        paths = list(ROOT.glob(name))
        if not paths:
            raise FileNotFoundError(name)
        for path in paths:
            dest = folder / path.relative_to(ROOT)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, dest)


def debian(tree, app, output, version):
    binary = tree / "usr/bin/folio-arxiv"
    binary.parent.mkdir(parents=True)
    binary.symlink_to("../share/folio-arxiv/folio-arxiv")
    (app / "install.sh").unlink()
    for name, folder in [(DESKTOP[0], "share/applications"), (DESKTOP[1], "share/icons/hicolor/scalable/apps"),
                         *((name, "lib/systemd/user") for name in UNITS)]:
        dest = tree / "usr" / folder
        dest.mkdir(parents=True, exist_ok=True)
        (app / "linux" / name).rename(dest / name)
    (tree / "DEBIAN").mkdir()
    (tree / "DEBIAN/control").write_text(CONTROL.format(version=version))
    subprocess.run(["dpkg-deb", "--root-owner-group", "--build", tree, output], check=True)


def publish_local(path, out):
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    shutil.copyfile(path, out / path.name)
    (out / (path.name + ".sha256")).write_text(f"{digest}  {path.name}\n")
    print(digest, path.name)


def build_time():
    if "SOURCE_DATE_EPOCH" in os.environ:
        return int(os.environ["SOURCE_DATE_EPOCH"])
    if (ROOT / ".git").exists() and shutil.which("git"):
        return int(subprocess.check_output(["git", "log", "-1", "--format=%ct"], cwd=ROOT))
    return int(Path(__file__).stat().st_mtime)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true", help="Build stable packages for this Linux version")
    parser.add_argument("--output", type=Path, default=OUT, help="Output directory (default: dist)")
    args = parser.parse_args()
    # Local and CI builds should not expose the builder's login, group or umask.
    os.umask(0o022)
    epoch = build_time()
    os.environ["SOURCE_DATE_EPOCH"] = str(epoch)
    label = LABEL if args.release else LABEL + "-preview"
    # Debian sorts '~' before the stable version, even on the same commit.
    version = VERSION if args.release else f"{VERSION}~preview.{epoch}"

    def metadata(entry):
        entry.uid = entry.gid = 0
        entry.uname = entry.gname = "root"
        entry.mtime = epoch
        return entry

    args.output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        tree = tmp / "package"
        app = tree / "usr/share/folio-arxiv"
        stage(app)
        archive = tmp / (label + ".tar.gz")
        with archive.open("wb") as file, gzip.GzipFile("", "wb", fileobj=file, mtime=epoch) as stream:
            with tarfile.open(fileobj=stream, mode="w") as tar:
                tar.add(app, arcname="folio-arxiv", filter=metadata)
        publish_local(archive, args.output)
        if shutil.which("dpkg-deb"):
            output = tmp / (label + "_all.deb")
            debian(tree, app, output, version)
            publish_local(output, args.output)


if __name__ == "__main__":
    main()
