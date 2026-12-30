"""The card of Desktop lyrics, and its buttons. Skylight runs this now and then. What is on the desktop is in lyrics.ps1."""
import ctypes, json, os, subprocess, sys, time, winreg
from pathlib import Path

HERE = Path(__file__).resolve().parent
# Not in the folder of the plugin, which an update replaces.
HOME = Path(os.environ["APPDATA"]) / "Skylight" / "desktop-lyrics"
NAME = "SkylightDesktopLyrics"
SETTINGS = {"id": "settings", "label": "Settings"}
# While nothing plays: how it is with Spotify, what to do, and the button for it.
SPOTIFY = {
    "closed": ("Spotify is closed", "Open it, or play a song in any app", "Open Spotify"),
    "opening": ("Opening Spotify", "This takes a few seconds", None),
    "loggedout": ("Log in to Spotify first", "Then play a song", "Show Spotify"),
    "ready": ("Nothing is playing", "Play a song in any app", "Play"),
}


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


def forget_sign_in():
    """Version 0.1 started itself at sign-in. Now Skylight does that."""
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Run", 0, winreg.KEY_SET_VALUE) as k:
            winreg.DeleteValue(k, NAME)
    except OSError:
        pass


def ended(most=3):
    """Whether it is gone, after waiting for that a little."""
    until = time.monotonic() + most
    while runs():
        if time.monotonic() > until:
            return False
        time.sleep(0.05)
    return True


def act(what):
    """Does what a button asks, and gives the card for it if that is known already."""
    # The card has the one, the settings the other. Skylight itself asks for wake when it starts, or when the plugin is turned on.
    hidden = HOME / "off"
    if what == "wake" and hidden.exists():
        return card(False, {}, "")
    if what in ("start", "show", "wake"):
        hidden.unlink(missing_ok=True)
        (HOME / "error.txt").unlink(missing_ok=True)
        # One that was just told to end is on its way out.
        if (HOME / "order").exists() and read_order() == "quit":
            ended()
        (HOME / "order").unlink(missing_ok=True)
        if not runs():
            background()
        return card(True, {}, "")
    if what == "quit":
        hidden.touch()
    if what in ("open", "reset", "quit", "spotify", "sooner", "later") and runs():
        write("order", what)
    if what == "quit":
        ended()
        return card(False, {}, "")


def read_order():
    try:
        return (HOME / "order").read_text("utf-8").strip()
    except OSError:
        return ""


def card(on, song, trouble):
    title, by = song.get("title"), song.get("by")
    if not on:
        lines = ["It stopped by itself. Turn it on to try again"] if trouble else ["Then play a song, and look at your desktop"]
        return {"title": "Desktop lyrics", "text": "Off", "icon": "note", "lines": lines, "actions": [{"id": "start", "label": "Turn on"}, SETTINGS]}
    off = {"id": "quit", "label": "Turn off"}
    if not title:
        text, line, button = SPOTIFY.get(song.get("spotify"), ("On your desktop", "Play a song in any app", None))
        return {"title": "Desktop lyrics", "text": text, "color": "#30d158", "icon": "note", "lines": [line],
                "actions": ([{"id": "spotify", "label": button}] if button else []) + [SETTINGS, off]}
    found = {"found": "On your desktop", "none": "No synced lyrics for this one", "failed": "The lyrics could not be reached"}.get(song.get("lyrics"), "Looking for the lyrics")
    return {"title": title, "text": found, "color": "#30d158" if song.get("lyrics") == "found" else "#ff9f0a", "icon": "note", "lines": [by] if by else [],
            "actions": [{"id": "open", "label": "Whole screen"}, SETTINGS, off]}


if __name__ == "__main__":
    HOME.mkdir(parents=True, exist_ok=True)
    if "--start" in sys.argv:
        sys.exit(forget_sign_in())
    settings = json.loads(os.environ.get("SKYLIGHT_SETTINGS") or "null")
    if settings and settings != read("settings.json"):
        write("settings.json", json.dumps(settings))
    # The part on the desktop goes by this to know that the plugin is still turned on.
    (HOME / "alive").touch()
    wanted = os.environ.get("SKYLIGHT_ACTION")
    if wanted == "wake":
        forget_sign_in()
    shown = act(wanted) if wanted else card(runs(), read("now.json"), (HOME / "error.txt").exists())
    if shown:
        print(json.dumps(shown))
