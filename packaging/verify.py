"""Inspect a freshly built Folio package without installing it."""
import json
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


def verify(package, workspace):
    domain = subprocess.check_output(["/usr/sbin/installer", "-dominfo", "-pkg", package], text=True)
    assert domain.strip() == "CurrentUserHomeDirectory", f"Unexpected Installer domains: {domain!r}"
    unpacked = workspace / "expanded"
    subprocess.run(["pkgutil", "--expand-full", package, unpacked], check=True)
    component = unpacked / "Folio.pkg"
    assert list(unpacked.glob("*.pkg")) == [component]
    assert not (component / "Scripts").exists()
    payload = component / "Payload"
    app = payload / "Folio.app"
    assert list(payload.iterdir()) == [app]
    contents = app / "Contents"
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    bundle_id = info["CFBundleIdentifier"]

    distribution = ET.parse(unpacked / "Distribution")
    # Installer can omit otherwise allowed destinations on a restricted Mac.
    assert distribution.find("domains").attrib == {
        "enable_anywhere": "false",
        "enable_currentUserHome": "true",
        "enable_localSystem": "false",
    }
    assert distribution.find(".//os-version").get("min") == info["LSMinimumSystemVersion"]
    assert distribution.find(".//must-close/app").get("id") == bundle_id
    metadata = ET.parse(component / "PackageInfo").getroot()
    assert metadata.get("identifier") == bundle_id + ".pkg"
    assert metadata.get("version") == info["CFBundleShortVersionString"]
    assert metadata.get("install-location") == "/Applications"
    assert metadata.get("relocatable") == "false"
    for policy in ("strict-identifier", "bundle-version", "upgrade-bundle"):
        assert metadata.find(f"{policy}/bundle").get("id") == bundle_id, policy

    subprocess.run(["codesign", "--verify", "--strict", "--all-architectures", app], check=True)
    subprocess.run(["xcrun", "lipo", contents / "MacOS/Folio", "-verify_arch", "arm64", "x86_64"], check=True)
    result = subprocess.check_output(
        [sys.executable, "-I", "-B", contents / "Resources/engine.py"],
        input=b'{"op":"view"}', env=dict(os.environ, FOLIO_HOME=str(workspace / "library")),
    )
    initial = json.loads(result)["result"]
    assert initial["profile"] is None and not initial["researchers"]


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp:
        verify(Path(sys.argv[1]).resolve(), Path(temp))
