"""Opens things for the assistant, and looks into folders. As this happens without asking, it only does what cannot do harm by itself.

Run as a program it is an MCP server with both tools, for Claude.
"""
import json, os, re, shutil, subprocess, sys, time
from urllib.parse import quote, urlsplit

QUIET = subprocess.CREATE_NO_WINDOW
# Files that are only shown. No programs, scripts, shortcuts or web pages.
SHOWN = set(".txt .md .pdf .png .jpg .jpeg .gif .webp .csv .docx .xlsx .pptx .mp3 .wav .mp4 .mov .mkv".split())
ABOUT = ("Opens something on the user's screen: an app by its name, a folder or a document by its full path, a website "
         "by its https address, or a web search. Fill in exactly one.")
FIELDS = {
    "app": "Name of an installed app, such as Spotify",
    "path": "Full path of a folder or document, such as C:\\Users\\me\\Desktop",
    "website": "Address of a site, such as https://github.com/owner/repo/issues. No ? or # in it",
    "search": "Words to search the web for",
}


LOOK = ("Shows what is in a folder, newest first, with when each thing was made and changed. If a git project is there, also its branch, "
        "address, uncommitted changes and last commits. Runs at once, so use it before any command.")
MOST = 150


class No(Exception):
    pass


def website(address):
    """The address, if it is a plain one. A long one could carry away what was read on this computer."""
    try:
        u = urlsplit(address)
        fine = u.scheme == "https" and u.hostname and not (u.query or u.fragment or u.username or u.port)
    except ValueError:
        fine = False
    if not fine or len(address) > 120 or not re.fullmatch(r"[A-Za-z0-9:/._~-]+", address):
        raise No("Only plain https addresses without ? or # can be opened")
    return address


def path(place):
    # Not \\server\share, which would tell that server who the user is.
    if not re.match(r"^[A-Za-z]:[\\/]", place) or ":" in place[2:]:
        raise No("Give the full path, beginning with a drive")
    place = os.path.realpath(place)
    if place.startswith("\\\\"):
        raise No("Only folders and documents on this computer can be opened")
    if os.path.isdir(place):
        return place
    if not os.path.isfile(place):
        raise No("There is nothing at " + place)
    if os.path.splitext(place)[1].lower() not in SHOWN:
        raise No("That kind of file is not opened without asking the user")
    return place


def apps():
    script = "[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-StartApps | ConvertTo-Json -Compress"
    out = subprocess.run(["powershell.exe", "-NoProfile", "-Command", script], capture_output=True, creationflags=QUIET, timeout=20)
    found = json.loads(out.stdout.decode("utf-8", "replace") or "[]")
    return {a["Name"]: a["AppID"] for a in (found if isinstance(found, list) else [found])}


def pick(name, all_apps):
    want = name.lower().strip()
    names = [n for n in all_apps if "uninstall" not in n.lower()]
    for test in (lambda n: n == want, lambda n: n.startswith(want), lambda n: want in n):
        hits = [n for n in names if want and test(n.lower())]
        if hits:
            return min(hits, key=len)
    raise No(f"No installed app is called {name}")


def open_it(app="", path_="", site="", search=""):
    if sum(map(bool, (app, path_, site, search))) != 1:
        raise No("Fill in exactly one")
    if app:
        every = apps()
        name = pick(app, every)
        # An id can be an address, from a shortcut to a website.
        if re.match(r"^[a-z][a-z0-9+.-]+:", every[name], re.I) and not re.match(r"^[A-Za-z]:\\", every[name]):
            raise No(f"{name} is a link and not an app")
        subprocess.Popen(["explorer.exe", "shell:AppsFolder\\" + every[name]])
        return "Opened " + name
    if path_:
        place = path(path_)
        os.startfile(place)
        return "Opened " + place
    if site:
        os.startfile(website(site))
        return "Opened " + site
    os.startfile("https://www.google.com/search?q=" + quote(search[:150]))
    return "Searched for " + search[:150]


def git(place, *what):
    program = shutil.which("git")
    if not program:
        return ""
    # Nothing that the settings of a project name is run along with it.
    quiet = ["--no-pager", "-c", "core.fsmonitor=false", "-c", "log.showSignature=false"]
    out = subprocess.run([program, *quiet, "-C", place, *what], capture_output=True, stdin=subprocess.DEVNULL, creationflags=QUIET, timeout=15,
                         env={**os.environ, "GIT_OPTIONAL_LOCKS": "0", "GIT_TERMINAL_PROMPT": "0"})
    return out.stdout.decode("utf-8", "replace").strip() if out.returncode == 0 else ""


def look(place):
    """Names and dates, and never what is in a file."""
    place = path(place)
    if not os.path.isdir(place):
        raise No("That is not a folder")
    day = lambda t: time.strftime("%Y-%m-%d %H:%M", time.localtime(t))
    rows = []
    with os.scandir(place) as all_:
        for one in all_:
            try:
                s = one.stat(follow_symlinks=False)
                made = getattr(s, "st_birthtime", s.st_ctime)
                rows.append((made, f"{'folder' if one.is_dir() else 'file'} | {one.name} | made {day(made)} | changed {day(s.st_mtime)}"
                             + ("" if one.is_dir() else f" | {s.st_size} bytes")))
            except OSError:
                pass
    rows.sort(reverse=True)
    folders = sum(r[1].startswith("folder") for r in rows)
    out = [f"{place}: {folders} folders and {len(rows) - folders} files, hidden ones too"] + [r[1] for r in rows[:MOST]]
    if len(rows) > MOST:
        out.append(f"and {len(rows) - MOST} older ones")
    if os.path.exists(os.path.join(place, ".git")):
        changes = git(place, "status", "--short", "--branch").splitlines()
        # A key can be a part of the address.
        out += ["", "Git project " + re.sub(r"//[^/@]*@", "//", git(place, "remote", "get-url", "origin")), *changes[:60]]
        out.append(f"{max(0, len(changes) - 1)} uncommitted changes. Last commits:")
        out.append(git(place, "log", "-10", "--no-show-signature", "--date=format:%Y-%m-%d %H:%M", "--format=%h | %ad | %an | %s"))
    return "\n".join(out)


def use(given, look_only=False):
    """Takes what the assistant filled in. Gives what happened, and whether it worked."""
    get = lambda k: given.get(k) if isinstance(given.get(k), str) else ""
    try:
        if look_only:
            return look(get("folder")), True
        return open_it(get("app"), get("path"), get("website"), get("search")), True
    except No as e:
        return str(e), False
    except (OSError, ValueError, subprocess.SubprocessError) as e:
        return "That did not work: " + type(e).__name__, False


def schema():
    return {"type": "object", "properties": {k: {"type": "string", "description": v} for k, v in FIELDS.items()}}


def serve():
    sys.stdin.reconfigure(encoding="utf-8")
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    for line in sys.stdin:
        try:
            m = json.loads(line)
        except ValueError:
            continue
        if "id" not in m:
            continue
        out = {"jsonrpc": "2.0", "id": m["id"]}
        ask = m.get("params") or {}
        if m.get("method") == "initialize":
            out["result"] = {"protocolVersion": ask.get("protocolVersion", "2025-06-18"), "capabilities": {"tools": {}},
                             "serverInfo": {"name": "talk", "version": "0.1"}}
        elif m.get("method") == "tools/list":
            out["result"] = {"tools": [
                {"name": "open", "description": ABOUT, "inputSchema": schema()},
                {"name": "look", "description": LOOK, "annotations": {"readOnlyHint": True}, "inputSchema": {"type": "object", "required": ["folder"], "properties": {
                    "folder": {"type": "string", "description": "Full path, such as C:\\Users\\me\\Desktop"}}}}]}
        elif m.get("method") == "tools/call" and ask.get("name") in ("open", "look"):
            text, fine = use(ask.get("arguments") or {}, ask["name"] == "look")
            out["result"] = {"content": [{"type": "text", "text": text}], "isError": not fine}
        elif m.get("method") == "ping":
            out["result"] = {}
        else:
            out["error"] = {"code": -32601, "message": "Not here"}
        print(json.dumps(out, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    serve()
