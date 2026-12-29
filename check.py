"""The rules for plugins in this repo. Needs Python 3.9 or newer and nothing else.

    python check.py                      checks everything here
    python check.py --before OTHER       also compares with an older copy of this repo
    python check.py --list COMMIT        prints the list that Skylight reads

It only reads files. It never runs a plugin.
"""

import argparse
import hashlib
import json
import re
import struct
import sys
import unicodedata
import zlib
from pathlib import Path

SYSTEMS = ("windows", "macos", "linux")
FILES, BYTES = 20, 512 * 1024
# What Skylight can show, see docs/plugins.md there.
COMMAND = 60
LENGTHS = {"name": 40, "description": 120, "author": 40, "version": 16, "website": 200}
LINE = 400
# Letters that cannot be written as readable source. Only their outlines and how they join, at most this large.
FONT = 128 * 1024
TABLES = {"BASE", "GDEF", "GPOS", "GSUB", "OS/2", "STAT", "cmap", "gasp", "glyf", "head", "hhea", "hmtx", "kern", "loca", "maxp", "name", "post"}
KINDS = {".py", ".js", ".mjs", ".cjs", ".sh", ".ps1", ".json", ".txt", ".md", ".css", ".html", ".svg", ".csv", ".toml"}
# Programs that may start a plugin, and the files they start.
STARTERS = {"python": {".py"}, "python3": {".py"}, "node": {".js", ".mjs", ".cjs"}, "sh": {".sh"}}
# An app must not be one of these: they run whatever they are told.
SHELLS = {
    "cmd", "powershell", "pwsh", "wscript", "cscript", "mshta", "rundll32", "regsvr32", "conhost", "wsl", "explorer",
    "sh", "bash", "zsh", "dash", "fish", "env", "osascript", "open", "python", "python3", "pythonw", "py", "node",
    "perl", "ruby", "curl", "wget", "msiexec", "certutil", "forfiles", "schtasks", "sudo",
}
# The only ones with programs, and where their releases are. Skylight knows the same two, and takes no others.
PROGRAMS = {"skylight-dock": "COPPSARY/skylight", "skylight-control": "COPPSARY/skylight-control"}
LARGE = 32 * 1024 * 1024
BOTH = {"kind", "updates", "github", "systems", "skylight", "license", "needs"}
APP = {"name", "description", "author", "website", "command"}
RESERVED = re.compile(r"(con|prn|aux|nul|com\d|lpt\d)(\..*)?", re.I)
# What the user can set, and what each kind may say besides what all of them may.
ALL = {"id", "type", "label", "note", "group", "when"}
SETTINGS = {
    "switch": {"default"}, "choice": {"options", "default"}, "number": {"min", "max", "unit", "default"},
    "text": {"hint", "default"}, "secret": {"hint"}, "button": set(),
}
ID = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")
PART = re.compile(r"[A-Za-z0-9_][A-Za-z0-9._-]*")
NUMBERS = re.compile(r"\d{1,5}(\.\d{1,5}){0,3}")


class Wrong(Exception):
    """Something the developer has to change."""


def need(good, what):
    if not good:
        raise Wrong(what)


def numbers(version):
    """1.10 is newer than 1.9, and the same as 1.10.0."""
    all_ = [int(n) for n in version.split(".")]
    while all_ and all_[-1] == 0:
        all_.pop()
    return all_


def text(data, where):
    try:
        found = data.decode("utf-8")
    except UnicodeDecodeError:
        raise Wrong(f"{where} is not plain text in UTF-8") from None
    for number, line in enumerate(found.split("\n"), 1):
        need(len(line) <= LINE, f"{where}, line {number}: longer than {LINE} characters, which nobody can review")
        for c in line.rstrip("\r"):
            # Characters that hide or reorder others. The joiners are part of some words and emoji.
            hidden = unicodedata.category(c) in ("Cf", "Cc", "Co", "Zl", "Zp") and c not in "\t\u200c\u200d"
            need(not hidden, f"{where}, line {number}: has a hidden character, U+{ord(c):04X}")
    return found


def object_(folder, name):
    def once(pairs):
        need(len(dict(pairs)) == len(pairs), f"{name} has the same name twice")
        return dict(pairs)

    file = folder / name
    need(file.is_file(), f"{name} is missing")
    try:
        read = json.loads(text(file.read_bytes(), name), object_pairs_hook=once)
    except (json.JSONDecodeError, RecursionError) as e:
        raise Wrong(f"{name} has a mistake in it: {e}") from None
    need(isinstance(read, dict), f"{name} has to be an object")
    return read


def words(v, what, most):
    good = isinstance(v, str) and v.strip() == v and v and " ".join(v.split()) == v
    need(good, f"{what} is missing, or has spaces it should not have")
    need(len(v) <= most, f"{what} is longer than {most} characters")
    return v


def details(v):
    found = {what: words(v.get(what), what, most) for what, most in LENGTHS.items() if what in v or what != "version"}
    site = found["website"]
    need(re.fullmatch(r"https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(/[!-~]*)?", site), "website has to start with https://")
    return found


def logo(data):
    need(data[:16] == b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR", "logo.png is not a PNG")
    at, kinds = 8, []
    while at < len(data):
        need(at + 12 <= len(data), "logo.png is cut off")
        (length,), kind = struct.unpack(">I", data[at:at + 4]), data[at + 4:at + 8]
        end = at + 12 + length
        need(end <= len(data), "logo.png is cut off")
        need(zlib.crc32(data[at + 4:end - 4]) == struct.unpack(">I", data[end - 4:end])[0], "logo.png is damaged")
        kinds.append(kind)
        at = end
        if kind == b"IEND":
            break
    need(kinds[-1:] == [b"IEND"] and b"IDAT" in kinds and at == len(data), "logo.png is cut off, or has something after it")
    w, h = struct.unpack(">II", data[16:24])
    need(w == h and 64 <= w <= 1024, f"logo.png is {w} by {h}. It has to be square, from 64 to 1024 pixels")


def font(data, path):
    need(len(data) <= FONT, f"{path} is larger than {FONT // 1024} KB. Leave out the letters that are not needed")
    need(data[:4] == b"\0\1\0\0" and len(data) >= 12, f"{path} is not a TrueType font")
    count = struct.unpack(">H", data[4:6])[0]
    end = 12 + 16 * count
    need(count and end <= len(data), f"{path} is cut off")
    parts, names = [], set()
    for at in range(12, end, 16):
        name, _, start, size = struct.unpack(">4sIII", data[at:at + 16])
        name = name.decode("latin-1").strip()
        need(name in TABLES and name not in names, f"{path} has something a font does not need: {name!r}")
        names.add(name)
        parts.append((start, start + size))
    need({"glyf", "cmap", "head", "name"} <= names, f"{path} has no letters")
    # Nothing may hide between the parts or after them.
    for start, stop in sorted(parts):
        need(end <= start <= end + 3 and stop <= len(data) and not any(data[end:start]), f"{path} has something between its parts")
        end = stop
    need(len(data) - end <= 3 and not any(data[end:]), f"{path} has something after its end")


def files(folder):
    """Every file of the plugin, by its path."""
    found, seen = {}, set()
    for file in sorted(folder.rglob("*")):
        path = file.relative_to(folder).as_posix()
        need(not file.is_symlink(), f"{path} is a link")
        parts = path.split("/")
        good = all(PART.fullmatch(p) and not p.endswith(".") and not RESERVED.fullmatch(p) for p in parts) and len(parts) <= 4
        need(good, f"{path}: use only letters, digits, dots, - and _ in names, and at most 3 folders")
        if file.is_dir():
            continue
        need(file.is_file(), f"{path} is not a file")
        need(path.lower() not in seen, f"{path} is there twice, in capitals and not")
        seen.add(path.lower())
        need(len(seen) <= FILES, f"More than {FILES} files")
        need(file.stat().st_size <= BYTES, f"{path} is too large")
        data = file.read_bytes()
        if path == "logo.png":
            logo(data)
        elif file.suffix.lower() == ".ttf":
            font(data, path)
        else:
            known = file.suffix.lower() in KINDS or file.name in ("LICENSE", "NOTICE")
            need(known, f"{path}: only readable source is taken, no programs, archives or other pictures")
            text(data, path)
        found[path] = data
    need("logo.png" in found, "logo.png is missing")
    need("NOTICE" in found or not any(path.lower().endswith(".ttf") for path in found), "A font needs its license in a file called NOTICE")
    need(sum(map(len, found.values())) <= BYTES, f"Larger than {BYTES // 1024} KB together")
    return found


def shown(command):
    return " ".join(json.dumps(w) if not w or re.search(r'[\s"]', w) else w for w in command)


def commands(v, systems):
    """The command for each system it is made for."""
    given = v.get("command")
    if isinstance(given, dict):
        need(set(given) == set(systems), "command has to name the same systems as listing.json")
    else:
        given = {system: given for system in systems}
    for command in given.values():
        good = isinstance(command, list) and command and all(isinstance(w, str) and w and w.isascii() and w.isprintable() for w in command)
        need(good, 'command has to be a list of words, such as ["python3", "main.py"]')
        need(len(shown(command)) <= COMMAND, f"command is longer than {COMMAND} characters, which Skylight cannot show")
    return {system: given[system] for system in SYSTEMS if system in given}


def settings(v):
    """What the user can set, as Skylight shows it. It leaves out what is wrong without a word, so that is told here."""
    need(isinstance(v, list) and 0 < len(v) <= 24, "settings has to be a list of 1 to 24")
    seen = set()
    for one in v:
        need(isinstance(one, dict), "Each of the settings has to be an object")
        id_, kind = one.get("id"), one.get("type")
        need(isinstance(id_, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,40}", id_), "The id of a setting may have only letters, digits, - and _")
        need(isinstance(kind, str) and kind in SETTINGS, f"The setting {id_} needs a type: {', '.join(SETTINGS)}")
        unknown = set(one) - ALL - SETTINGS[kind]
        need(not unknown, f"The setting {id_} has something that a {kind} does not have: {', '.join(sorted(unknown))}")
        for what, most in {"label": 40, "note": 90, "hint": 40, "group": 40}.items():
            if what in one or what == "label":
                words(one.get(what), f"The {what} of the setting {id_}", most)
        for name in (("id", id_), ("label", one["label"])):
            need(name not in seen, f"Two settings have the same {name[0]}: {name[1]}")
            seen.add(name)
        first = one.get("default")
        if kind == "choice":
            options = one.get("options")
            need(isinstance(options, list) and len(options) <= 15, f"The setting {id_} needs options, 15 at most")
            ids = []
            for o in options:
                o = {"id": o, "label": o} if isinstance(o, str) else o
                need(isinstance(o, dict) and set(o) == {"id", "label"} and isinstance(o["id"], str), f"An option of the setting {id_} has to be a word, or an id with a label")
                words(o["label"], f"An option of the setting {id_}", 36)
                ids.append(o["id"])
            need(len(set(ids)) == len(ids), f"The setting {id_} has an option twice")
            need(first is None or first in ids, f"The default of the setting {id_} is none of its options")
        elif kind == "number":
            low, high = one.get("min", 0), one.get("max", 100)
            need(all(type(n) is int and 0 <= n <= 100000 for n in (low, high)) and low < high, f"The setting {id_} needs whole numbers, with min below max")
            need(first is None or type(first) is int and low <= first <= high, f"The default of the setting {id_} has to be from {low} to {high}")
            need(isinstance(one.get("unit", ""), str) and len(one.get("unit", "")) <= 8, f"The unit of the setting {id_} is longer than 8 characters")
        elif kind == "switch":
            need(first is None or isinstance(first, bool), f"The default of the setting {id_} has to be true or false")
        elif kind == "text":
            need(first is None or isinstance(first, str) and len(first) <= 400, f"The default of the setting {id_} has to be a text")
    for one in v:
        when = one.get("when")
        good = when is None or isinstance(when, dict) and set(when) == {"id", "is"} and when["id"] != one["id"]
        need(good and (when is None or any(o["id"] == when["id"] for o in v)), f"when of the setting {one['id']} has to name another setting and what it is")


def listing(v, app):
    unknown = set(v) - BOTH - (APP if app else set())
    need(not unknown, f"listing.json has something unknown: {', '.join(sorted(unknown))}")
    need(v.get("updates") in ("skylight", "own"), 'updates has to be "skylight" or "own"')
    need(not app or v["updates"] == "own", 'An app updates itself, so its updates has to be "own"')
    need(re.fullmatch(r"[A-Za-z0-9](-?[A-Za-z0-9]){0,38}", str(v.get("github"))), "github has to be your user name on GitHub")
    systems = v.get("systems")
    good = isinstance(systems, list) and systems and all(s in SYSTEMS for s in systems) and len(set(systems)) == len(systems)
    need(good, f"systems has to be a list with some of {', '.join(SYSTEMS)}")
    need(re.fullmatch(r"\d+\.\d+\.\d+", str(v.get("skylight"))), "skylight has to be the oldest version it works with, such as 0.8.6")
    words(v.get("license"), "license", 40)
    needs = v.get("needs", [])
    need(isinstance(needs, list) and len(needs) <= 4, "needs has to be a list of at most 4 programs")
    for one in needs:
        words(one, "needs", 24)
    return systems, needs


def programs(id_, v):
    """The programs of our own plugins. They are not here, but in a release."""
    if v is None:
        return []
    need(id_ in PROGRAMS, "Only Skylight's own plugins have programs")
    need(isinstance(v, list) and 0 < len(v) <= 3, "programs has to be a list of 1 to 3")
    for one in v:
        need(isinstance(one, dict) and set(one) == {"path", "size", "sha256", "from"}, "Each of the programs has path, size, sha256 and from")
        path = one["path"]
        need(isinstance(path, str) and PART.fullmatch(path) and path.endswith(".exe"), "A program has to be an .exe")
        need(type(one["size"]) is int and 0 < one["size"] <= LARGE, f"{path} is too large")
        need(re.fullmatch(r"[0-9a-f]{64}", str(one["sha256"])), f"{path} needs its sha256")
        place = rf"https://github\.com/{re.escape(PROGRAMS[id_])}/releases/download/v\d+\.\d+\.\d+/{re.escape(path)}"
        need(re.fullmatch(place, str(one["from"])), f"{path} has to come from a release of {PROGRAMS[id_]}")
    need(len({one["path"].lower() for one in v}) == len(v), "A program is there twice")
    need(len({one["from"].split("/")[-2] for one in v}) == 1, "All programs have to be from the same release")
    return v


def plugin(folder):
    """One plugin as the list has it, or what is wrong with it."""
    need(ID.fullmatch(folder.name) and len(folder.name) <= 40 and not RESERVED.fullmatch(folder.name),
         "The name of the folder may have only a-z, 0-9 and single -, and up to 40 of them")
    found = files(folder)
    about = object_(folder, "listing.json")
    need(about.get("kind") in ("folder", "app"), 'kind has to be "folder" or "app"')
    app = about["kind"] == "app"
    brought = programs(folder.name, about.pop("programs", None))
    systems, needs = listing(about, app)
    need(not brought or not app and systems == ["windows"], "Programs are for a folder plugin for Windows")
    if app:
        need(set(found) == {"listing.json", "logo.png"}, "An app has only listing.json and logo.png here")
        said, command = details(about), commands(about, systems)
        for one in command.values():
            program = re.split(r"[/\\]", one[0])
            need(len(program) > 1, "The command of an app has to say where the app is")
            need(re.sub(r"\.\w+$", "", program[-1]).lower() not in SHELLS, "The command of an app has to start the app itself")
    else:
        own = object_(folder, "plugin.json")
        said, command = details(own), commands(own, systems)
        need(NUMBERS.fullmatch(said.get("version", "")), "version has to be numbers, such as 1.0")
        every = own.get("interval", 60)
        need(isinstance(every, int) and not isinstance(every, bool) and 5 <= every <= 86400, "interval has to be from 5 to 86400")
        if "settings" in own:
            settings(own["settings"])
        need("start" not in own or isinstance(own["start"], str) and re.fullmatch(r"[A-Za-z0-9_-]{1,40}", own["start"]),
             "start has to be the id of an action, of letters, digits, - and _")
        for one in command.values():
            if one[0] in {b["path"] for b in brought}:
                continue
            kinds = STARTERS.get(one[0])
            need(kinds, f"command has to start with one of {', '.join(STARTERS)}")
            good = len(one) > 1 and one[1] in found and Path(one[1]).suffix in kinds
            need(good, f"command has to name a file of the plugin after {one[0]}")
    # Skylight installs what it runs. The listing is only for here.
    sent = {path: data for path, data in found.items() if path != "listing.json"}
    return {
        "id": folder.name, "kind": about["kind"], **said, "command": command, "systems": systems, "needs": needs,
        "skylight": about["skylight"], "updates": about["updates"], "license": about["license"], "github": about["github"],
        "files": [{"path": p, "size": len(d), "sha256": hashlib.sha256(d).hexdigest()} for p, d in sent.items()],
        **({"programs": brought} if brought else {}),
    }


def removed(root):
    file = root / "removed.json"
    all_ = json.loads(file.read_text("utf-8")) if file.exists() else []
    good = isinstance(all_, list) and all(isinstance(r, dict) and set(r) == {"id", "why"} for r in all_)
    need(good, "removed.json has to be a list with an id and a why in each")
    for r in all_:
        need(isinstance(r["id"], str) and ID.fullmatch(r["id"]), "removed.json has a wrong id")
        words(r["why"], "why", 120)
    return all_


def everything(root):
    """All plugins and what is wrong, by id."""
    good, bad = {}, {}
    folder = root / "plugins"
    for one in sorted(folder.iterdir()) if folder.is_dir() else []:
        try:
            need(one.is_dir() and not one.is_symlink(), "Only folders go in plugins")
            good[one.name] = plugin(one)
        except Wrong as e:
            bad[one.name] = str(e)
    names = {}
    for id_, p in good.copy().items():
        # Nobody should be able to pose as another one.
        key = re.sub(r"\W|_", "", p["name"].casefold())
        if key in names:
            bad[id_] = f"There is a plugin with this name already: {names[key]}"
            del good[id_]
        names.setdefault(key, id_)
    try:
        for r in removed(root):
            if r["id"] in good:
                bad[r["id"]] = "This id was removed before, and cannot be used again"
                del good[r["id"]]
    except (Wrong, ValueError) as e:
        bad["removed.json"] = str(e)
    return good, bad


def compare(root, before, good, bad, by):
    """What is wrong next to the older copy, and what a reviewer should know."""
    old, _ = everything(before)
    tell = []
    gone = {r["id"] for r in removed(root)} if "removed.json" not in bad else set()
    for id_, was in old.items():
        now = good.get(id_)
        if now is None:
            if id_ not in bad and id_ not in gone:
                bad[id_] = "It was taken out, so it has to be in removed.json with the reason"
            continue
        if now == was:
            continue
        if was["github"] != by:
            tell.append(f"{id_} belongs to {was['github']}, not to {by}. Ask them first.")
        for one in now.get("programs", []):
            if one not in was.get("programs", []):
                tell.append(f"{id_} has a new program: {one['from']}")
        # Skylight's own may change, as it knows them by their id.
        if now["kind"] != was["kind"] and id_ not in PROGRAMS:
            bad[id_] = "An app cannot become a folder plugin with the same id, nor the other way round"
        elif now["kind"] == was["kind"] == "folder" and (now["files"], now.get("programs")) != (was["files"], was.get("programs")) and numbers(now["version"]) <= numbers(was["version"]):
            bad[id_] = f"It changed, so its version has to be higher than {was['version']}"
        if now["command"] != was["command"]:
            tell.append(f"{id_} has a new command: {json.dumps(now['command'])}")
        if now["needs"] != was["needs"]:
            tell.append(f"{id_} needs something else now: {', '.join(now['needs']) or 'nothing'}")
    for id_, now in good.items():
        if id_ not in old:
            tell.append(f"{id_} is new. By {now['author']}, sent by {by}.")
            if "skylight" in re.sub(r"\W", "", (now["name"] + now["author"]).casefold()):
                tell.append(f"{id_} calls itself Skylight's. Is it?")
    return tell


def main():
    ask = argparse.ArgumentParser(description="Checks the plugins in this repo.")
    ask.add_argument("root", nargs="?", type=Path, default=Path(__file__).resolve().parent)
    ask.add_argument("--before", type=Path, metavar="OTHER")
    ask.add_argument("--by", default="somebody", help="who sent it, on GitHub")
    ask.add_argument("--list", metavar="COMMIT")
    said = ask.parse_args()
    good, bad = everything(said.root)
    tell = compare(said.root, said.before, good, bad, said.by) if said.before else []
    if bad:
        for id_, why in bad.items():
            print(f"✗ {id_}: {why}", file=sys.stderr)
        return 1
    if said.list:
        need(re.fullmatch(r"[0-9a-f]{40}", said.list), "That is not a commit")
        print(json.dumps({"schema": 1, "commit": said.list, "plugins": list(good.values()), "removed": removed(said.root)}, ensure_ascii=False, indent=1))
        return 0
    for id_ in good:
        print(f"✓ {id_}")
    for line in tell:
        print(f"! {line}")
    return 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    sys.exit(main())
