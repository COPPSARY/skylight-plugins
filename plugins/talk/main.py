"""The card of Talk, and its buttons. Skylight runs this now and then."""
import ctypes, json, os, subprocess, sys, winreg
from pathlib import Path

import common


def runs():
    kernel = ctypes.WinDLL("kernel32")
    kernel.OpenMutexW.restype = ctypes.c_void_p
    held = kernel.OpenMutexW(0x00100000, False, "SkylightTalk")
    if held:
        kernel.CloseHandle(ctypes.c_void_p(held))
    return bool(held)


def background(file, *more):
    """Starts a part of Talk that stays. Skylight lets what a button opened run on."""
    window = Path(sys.executable).with_name("pythonw.exe")
    subprocess.Popen([str(window if window.exists() else sys.executable), str(common.HERE / file), *more], cwd=common.HERE,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, close_fds=True)


def order(what):
    common.HOME.mkdir(parents=True, exist_ok=True)
    (common.HOME / "order").write_text(what)


def at_sign_in(on):
    place = r"Software\Microsoft\Windows\CurrentVersion\Run"
    line = f'"{Path(sys.executable).with_name("pythonw.exe")}" "{common.HERE / "talk.py"}"'
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, place, 0, winreg.KEY_READ | winreg.KEY_SET_VALUE) as k:
        try:
            now = winreg.QueryValueEx(k, "SkylightTalk")[0]
        except FileNotFoundError:
            now = None
        if on and now != line:
            winreg.SetValueEx(k, "SkylightTalk", 0, winreg.REG_SZ, line)
        elif not on and now:
            winreg.DeleteValue(k, "SkylightTalk")


def act(what):
    if what == "start":
        background("talk.py")
        return card(True, {})
    if what == "test":
        background("talk.py", "--test")
    elif what == "copy":
        answer = (common.read("state.json") or {}).get("answer", "")
        subprocess.run(["clip.exe"], input=answer.encode("utf-16"), creationflags=common.QUIET)
        common.tell("Copied", icon="check", color="#30d158")
    elif what in ("stop", "new", "quit"):
        order(what)
        if what == "quit":
            return card(False, {})
    return None


def card(on, state):
    s = common.settings()
    key, who = common.KEYS[s["key"]], s["brain"].title()
    settings = {"id": "settings", "label": "Settings"}
    if not on:
        return {"title": "Talk", "text": "Off", "icon": "phone", "lines": [f"Then hold {key} and talk to {who}"],
                "actions": [{"id": "start", "label": "Turn on"}, settings]}
    heard, answer = state.get("heard"), state.get("answer")
    if state.get("now") in ("hearing", "working"):
        return {"title": who, "text": "Working on it", "color": "#0a84ff", "icon": "timer", "lines": [common.short(heard, 60)] if heard else [],
                "actions": [{"id": "stop", "label": "Stop"}], "live": True, "bar": f"{who} is working"}
    if answer:
        return {"title": state.get("who") or who, **common.whole(answer), "color": "#30d158", "icon": "mic",
                "lines": ["You: " + common.short(heard, 55)] if heard else [],
                "actions": [{"id": "copy", "label": "Copy"}, {"id": "new", "label": "New chat"}, settings]}
    return {"title": f"Hold {key} to talk", "text": who + " is listening for it", "color": "#30d158", "icon": "mic",
            "lines": [f"Hold it for {s['hold']:g} s, talk, and let go"], "actions": [settings, {"id": "quit", "label": "Turn off"}]}


if __name__ == "__main__":
    start = common.take()
    if start is not None:
        at_sign_in(start)
    wanted = os.environ.get("SKYLIGHT_ACTION")
    shown = act(wanted) if wanted else card(runs(), common.read("state.json") or {})
    if shown:
        # Skylight shows these in its settings, along with those in plugin.json.
        shown["options"] = {"mic": common.mics()}
        print(json.dumps(shown))
