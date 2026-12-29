"""The card of Desktop lyrics, and its buttons. Skylight runs this now and then. What is on the desktop is in lyrics.ps1."""
import ctypes, json, os, subprocess, sys, time, winreg
from pathlib import Path

HERE = Path(__file__).resolve().parent
# Not in the folder of the plugin, which an update replaces.
HOME = Path(os.environ["APPDATA"]) / "Skylight" / "desktop-lyrics"
NAME = "SkylightDesktopLyrics"
SETTINGS = {"id": "settings", "label": "Settings"}


def runs():
    kernel = ctypes.WinDLL("kernel32")
    kernel.OpenMutexW.restype = ctypes.c_void_p
    held = kernel.OpenMutexW(0x00100000, False, NAME)
    if held:
        kernel.CloseHandle(ctypes.c_void_p(held))
    return bool(held)


def background():
    """Starts the part that stays. Skylight lets what a button opened run on."""
    subprocess.Popen(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-STA", "-File", str(HERE / "lyrics.ps1")], cwd=HERE,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, close_fds=True, creationflags=subprocess.CREATE_NO_WINDOW)


def read(name):
    try:
        return json.loads((HOME / name).read_text("utf-8"))
    except (OSError, ValueError):
        return {}


def write(name, text):
    """In one go, as the other part may read it right now."""
    new = HOME / (name + ".new")
    new.write_text(text, "utf-8")
    for _ in range(20):
        try:
            return os.replace(new, HOME / name)
        except PermissionError:
            time.sleep(0.02)


def at_sign_in(on):
    line = f'"{Path(sys.executable).with_name("pythonw.exe")}" "{HERE / "main.py"}" --start'
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Run", 0, winreg.KEY_READ | winreg.KEY_SET_VALUE) as k:
        try:
            now = winreg.QueryValueEx(k, NAME)[0]
        except FileNotFoundError:
            now = None
        if on and now != line:
            winreg.SetValueEx(k, NAME, 0, winreg.REG_SZ, line)
        elif not on and now:
            winreg.DeleteValue(k, NAME)


def act(what):
    """Does what a button asks, and gives the card for it if that is known already."""
    # The card has the one, the settings the other, where a switch is called start.
    if what in ("start", "show"):
        (HOME / "error.txt").unlink(missing_ok=True)
        (HOME / "order").unlink(missing_ok=True)
        if not runs():
            background()
        return card(True, {}, "")
    if what in ("open", "reset", "quit") and runs():
        write("order", what)
    return card(False, {}, "") if what == "quit" else None


def card(on, song, trouble):
    title, by = song.get("title"), song.get("by")
    if not on:
        lines = ["It stopped by itself. Turn it on to try again"] if trouble else ["Then play a song, and look at your desktop"]
        return {"title": "Desktop lyrics", "text": "Off", "icon": "note", "lines": lines, "actions": [{"id": "start", "label": "Turn on"}, SETTINGS]}
    off = {"id": "quit", "label": "Turn off"}
    if not title:
        return {"title": "Desktop lyrics", "text": "On your desktop", "color": "#30d158", "icon": "note", "lines": ["Play a song in any app"], "actions": [SETTINGS, off]}
    found = {"found": "On your desktop", "none": "No synced lyrics for this one", "failed": "The lyrics could not be reached"}.get(song.get("lyrics"), "Looking for the lyrics")
    return {"title": title, "text": found, "color": "#30d158" if song.get("lyrics") == "found" else "#ff9f0a", "icon": "note", "lines": [by] if by else [],
            "actions": [{"id": "open", "label": "Whole screen"}, SETTINGS, off]}


if __name__ == "__main__":
    HOME.mkdir(parents=True, exist_ok=True)
    if "--start" in sys.argv:
        background()
        sys.exit()
    settings = json.loads(os.environ.get("SKYLIGHT_SETTINGS") or "null")
    if settings:
        at_sign_in(settings.pop("start", False))
        if settings != read("settings.json"):
            write("settings.json", json.dumps(settings))
    # The part on the desktop goes by this to know that the plugin is still turned on.
    (HOME / "alive").touch()
    wanted = os.environ.get("SKYLIGHT_ACTION")
    shown = act(wanted) if wanted else card(runs(), read("now.json"), (HOME / "error.txt").exists())
    if shown:
        print(json.dumps(shown))
