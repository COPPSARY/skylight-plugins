"""Puts a release of Skylight's own programs in the list. Needs GitHub's `gh`.

    python release.py skylight-dock v0.8.13
    python release.py skylight-control v0.3.0

It asks GitHub how large the released programs are and what their checksums are. Look at the
change, run check.py, and open a pull request.
"""

import base64
import json
import re
import subprocess
import sys
from pathlib import Path

from check import PROGRAMS

ROOT = Path(__file__).resolve().parent
# Which programs, and where the rest of the plugin is in that repo.
PARTS = {
    "skylight-dock": (["skylight-dock.exe"], "MIT", {
        "plugin.json": "crates/skylight-dock/plugin.json",
        "logo.png": "crates/skylight-dock/assets/logo.png",
        "LICENSE": "LICENSE",
    }),
    "skylight-control": (["skylight-control.exe", "skylight-control-helper.exe"], "GPL-3.0", {
        "plugin.json": "packaging/plugin/plugin.json",
        "logo.png": "crates/core/assets/logo.png",
        "LICENSE": "LICENSE",
        "licenses/glass.txt": "crates/glass/LICENSE",
        "licenses/notices.txt": "crates/glass/NOTICE",
        "licenses/inter-font.txt": "crates/glass/assets/ui-font-license.txt",
    }),
}
# The first Skylight that can install programs.
FIRST = "0.8.13"


def ask(path):
    return json.loads(subprocess.run(["gh", "api", path], check=True, capture_output=True).stdout)


def listed(assets, names, repo, tag):
    """The programs as listing.json has them, from what GitHub says about the release."""
    all_ = {a["name"]: a for a in assets}
    found = []
    for name in names:
        if name not in all_:
            sys.exit(f"{name} is not in the release {tag} of {repo}")
        kind, _, sum_ = (all_[name].get("digest") or "").partition(":")
        if kind != "sha256":
            sys.exit(f"GitHub does not say the checksum of {name}")
        found.append({"path": name, "size": all_[name]["size"], "sha256": sum_, "from": f"https://github.com/{repo}/releases/download/{tag}/{name}"})
    return found


def manifest(data, version, repo):
    """plugin.json with the version of the release."""
    v = json.loads(data)
    first = {what: v.pop(what) for what in ("name", "description", "author")}
    v = {**first, "website": v.pop("website", f"https://github.com/{repo}"), "version": version, **v}
    return (json.dumps(v, ensure_ascii=False, indent=2) + "\n").encode()


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in PARTS or not re.fullmatch(r"v\d+\.\d+\.\d+", sys.argv[2]):
        sys.exit(__doc__)
    id_, tag = sys.argv[1:]
    repo, (names, license_, files) = PROGRAMS[id_], PARTS[id_]
    programs = listed(ask(f"repos/{repo}/releases/tags/{tag}")["assets"], names, repo, tag)
    folder = ROOT / "plugins" / id_
    for to, path in files.items():
        data = base64.b64decode(ask(f"repos/{repo}/contents/{path}?ref={tag}")["content"])
        file = folder / to
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(manifest(data, tag[1:], repo) if to == "plugin.json" else data)
    old = folder / "listing.json"
    was = json.loads(old.read_text("utf-8")) if old.exists() else {}
    # The oldest Skylight it works with. Raise it by hand if the new version needs more.
    since = was.get("skylight", FIRST) if "programs" in was else FIRST
    listing = {
        "kind": "folder", "updates": "skylight", "github": "nithkidd", "systems": ["windows"],
        "skylight": since, "license": license_, "programs": programs,
    }
    old.write_text(json.dumps(listing, indent=2) + "\n", "utf-8", newline="\n")
    print(f"{id_} {tag[1:]} is in {folder}")


if __name__ == "__main__":
    main()
