"""What the parts of Talk share: settings, the key for Gemini, and the way to the island."""
import ctypes, json, os, subprocess, threading, time
from ctypes import wintypes
from pathlib import Path

HERE = Path(__file__).resolve().parent
# Not in the folder of the plugin, which an update replaces.
HOME = Path(os.environ["APPDATA"]) / "Skylight" / "talk"
ID = os.environ.get("SKYLIGHT_PLUGIN_ID") or HERE.name
QUIET = subprocess.CREATE_NO_WINDOW
ABOUT = json.loads((HERE / "plugin.json").read_text("utf-8"))
VERSION = ABOUT["version"]

# Keys that do not type anything, by their number in Windows. Those in plugin.json.
KEYS = {int(o["id"]): o["label"] for f in ABOUT["settings"] if f["id"] == "key" for o in f["options"]}
DEFAULTS = {
    "brain": "claude",       # claude, codex or gemini
    "ears": "auto",          # auto, gemini or windows
    "mic": "",               # empty is the one Windows uses
    "key": 0xA3,
    "hold": 2.0,             # seconds
    "keep": True,            # listens again after an answer
    "speak": False,
    "claude_model": "sonnet",  # empty is the one Claude uses anyway
    "connectors": False,     # connecting to them takes Claude some seconds
    "gemini_model": "gemini-flash-latest",
    "transcribe_model": "gemini-transcribe-1",
}


def read(name, other=None):
    try:
        return json.loads((HOME / name).read_text("utf-8"))
    except (OSError, ValueError):
        return other


def write(name, value):
    HOME.mkdir(parents=True, exist_ok=True)
    new = HOME / (name + ".new")
    new.write_text(json.dumps(value, ensure_ascii=False, indent=1), "utf-8")
    for _ in range(20):
        try:
            return os.replace(new, HOME / name)
        except PermissionError:  # Somebody reads it right now.
            time.sleep(0.02)


def settings():
    s = {**DEFAULTS, **(read("settings.json") or {})}
    if s["key"] not in KEYS:
        s["key"] = DEFAULTS["key"]
    s["hold"] = min(5.0, max(0.3, float(s["hold"])))
    return s


def paused():
    return (HOME / "paused").exists()


def pause(on):
    """Also after a restart, until the user lets it go on."""
    HOME.mkdir(parents=True, exist_ok=True)
    (HOME / "paused").touch() if on else (HOME / "paused").unlink(missing_ok=True)


def wanted():
    """Whether Talk is still turned on in Skylight."""
    try:
        return ID in json.loads((HOME.parent / "plugins.json").read_text("utf-8"))
    except (OSError, ValueError):  # Being written, or by another version of Skylight.
        return True


def take():
    """Keeps what is set in Skylight for the part in the background."""
    # What this starts must not get the key along with the rest.
    new = json.loads(os.environ.pop("SKYLIGHT_SETTINGS", "null"))
    if not new:
        return
    key = new.pop("gemini_key", "")
    new.pop("start", None)  # Was a setting once. Now Skylight starts it.
    new["key"] = int(new["key"])
    new["mic"] = "" if new["mic"] == "default" else new["mic"]
    new.pop("folder", None)  # Was a setting once. Now the user just says it.
    if new != read("settings.json"):
        write("settings.json", new)
    if key != load_key():
        save_key(key)


def desktop():
    import winreg
    place = r"Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, place) as k:
            path = os.path.expandvars(winreg.QueryValueEx(k, "Desktop")[0])
    except OSError:
        path = ""
    return path if os.path.isdir(path) else os.path.expanduser("~")


class Caps(ctypes.Structure):
    _fields_ = [("maker", wintypes.WORD), ("product", wintypes.WORD), ("version", wintypes.UINT), ("name", wintypes.WCHAR * 32),
                ("formats", wintypes.DWORD), ("channels", wintypes.WORD), ("reserved", wintypes.WORD)]


def mics():
    """The names of the microphones, in the order of their numbers. Windows cuts them at 31 characters."""
    sound, found = ctypes.WinDLL("winmm"), []
    for i in range(sound.waveInGetNumDevs()):
        caps = Caps()
        sound.waveInGetDevCapsW(ctypes.c_size_t(i), ctypes.byref(caps), ctypes.sizeof(caps))
        found.append(caps.name)
    return found


def mic(name):
    """The number of a microphone, which changes as they come and go. -1 is the one Windows uses."""
    every = mics() if name else []
    return every.index(name) if name in every else -1


# --- The key for Gemini, locked by Windows so that only this user can read it.

class Blob(ctypes.Structure):
    _fields_ = [("size", wintypes.DWORD), ("data", ctypes.c_void_p)]


def _crypt(name, data):
    held = ctypes.create_string_buffer(data, len(data))
    into, out = Blob(len(data), ctypes.cast(held, ctypes.c_void_p)), Blob()
    call = getattr(ctypes.WinDLL("crypt32", use_last_error=True), name)
    if not call(ctypes.byref(into), None, None, None, None, 1, ctypes.byref(out)):
        raise OSError("Windows could not lock or unlock the key")
    try:
        return ctypes.string_at(out.data, out.size)
    finally:
        free = ctypes.WinDLL("kernel32").LocalFree
        free.argtypes = [ctypes.c_void_p]
        free(out.data)


def save_key(text):
    HOME.mkdir(parents=True, exist_ok=True)
    file = HOME / "gemini.key"
    if text:
        file.write_bytes(_crypt("CryptProtectData", text.encode()))
    else:
        file.unlink(missing_ok=True)


def load_key():
    try:
        return _crypt("CryptUnprotectData", (HOME / "gemini.key").read_bytes()).decode()
    except (OSError, ValueError):
        return ""


# --- The island.

def whole(text):
    """How an answer is shown: beside the title if it is short, and else below it with all its lines."""
    return {"text": "", "long": text} if len(text) > 70 or "\n" in text else {"text": text}


def tell(title, text="", icon="mic", color=None, level=None, action=None, long=None):
    """Shows an alert. False if Talk is turned off in Skylight, or Skylight is not there."""
    what = {"kind": "alert", "from": ID, "about": "talk", "title": title, "text": text, "icon": icon}
    what.update({k: v for k, v in (("color", color), ("level", level), ("action", action), ("long", long)) if v is not None})
    for _ in range(4):
        try:
            with open(r"\\.\pipe\skylight", "r+b", buffering=0) as pipe:
                pipe.write(json.dumps(what, ensure_ascii=False).encode() + b"\n")
                return pipe.read(16).startswith(b"shown")
        except FileNotFoundError:
            return False
        except OSError:  # All busy, or closed without an answer, which means no.
            time.sleep(0.03)
    return False


class Teller:
    """Shows alerts from a thread of its own, and only the newest when they come fast."""

    def __init__(self):
        self.next, self.ready, self.seen = None, threading.Condition(), True
        threading.Thread(target=self._run, daemon=True).start()

    def __call__(self, *a, **k):
        with self.ready:
            self.next = (a, k)
            self.ready.notify()

    def _run(self):
        while True:
            with self.ready:
                self.ready.wait_for(lambda: self.next)
                (a, k), self.next = self.next, None
            self.seen = tell(*a, **k)


def short(text, most=115):
    text = " ".join(text.split())
    return text if len(text) <= most else text[:most].rsplit(" ", 1)[0] + "\u2026"
