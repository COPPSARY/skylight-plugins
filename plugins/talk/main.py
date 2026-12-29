"""The card of Talk, and its buttons. Skylight runs this now and then."""
import ctypes, json, os, subprocess, sys, time, winreg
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


def not_at_sign_in():
    """Before 0.4 it could start by itself. Now Skylight does that."""
    place = r"Software\Microsoft\Windows\CurrentVersion\Run"
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, place, 0, winreg.KEY_SET_VALUE) as k:
        try:
            winreg.DeleteValue(k, "SkylightTalk")
        except FileNotFoundError:
            pass


def begin():
    """Starts the part that waits for the key, unless it runs. One of an older version goes first."""
    if runs() and (common.read("state.json") or {}).get("version") != common.VERSION:
        order("quit")
        for _ in range(40):
            if not runs():
                break
            time.sleep(0.1)
    if not runs():
        background("talk.py")


def act(what):
    if what == "start":  # Skylight asks for this when Talk is turned on, and when Skylight starts.
        not_at_sign_in()
        if common.paused():
            return card(False, {})
        begin()
        return card(True, {})
    if what == "resume":
        common.pause(False)
        begin()
        return card(True, {})
    if what == "pause":
        common.pause(True)
        order("quit")
        return card(False, {})
    if what == "test":
        background("talk.py", "--test")
    elif what == "copy":
        answer = (common.read("state.json") or {}).get("answer", "")
        subprocess.run(["clip.exe"], input=answer.encode("utf-16"), creationflags=common.QUIET)
        common.tell("Copied", icon="check", color="#30d158")
    elif what in ("stop", "new"):
        order(what)
        # The other part looks for it twice a second. Then the card tells what came of it.
        for _ in range(20):
            time.sleep(0.1)
            if not (common.HOME / "order").exists() and (common.read("state.json") or {}).get("now") == "ready":
                break
    return None


def card(on, state):
    s = common.settings()
    key, who = common.KEYS[s["key"]], s["brain"].title()
    if not on:
        if common.paused():
            return {"title": "Paused", "text": f"Holding {key} does nothing now", "icon": "pause", "actions": [{"id": "resume", "label": "Go on"}]}
        return {"title": "Talk stopped", "text": f"Start it to hold {key} and talk to {who}", "icon": "phone", "actions": [{"id": "resume", "label": "Start"}]}
    heard, answer = state.get("heard"), state.get("answer")
    if state.get("now") in ("hearing", "working"):
        return {"title": who, "text": "Working on it", "color": "#0a84ff", "icon": "timer", "lines": [common.short(heard, 60)] if heard else [],
                "actions": [{"id": "stop", "label": "Stop"}], "live": True, "bar": f"{who} is working"}
    if answer:
        return {"title": state.get("who") or who, **common.whole(answer), "color": "#30d158", "icon": "mic",
                "lines": ["You: " + common.short(heard, 55)] if heard else [],
                "actions": [{"id": "copy", "label": "Copy"}, {"id": "new", "label": "New chat"}]}
    # Both are settings of Talk too, so Skylight keeps what is chosen.
    who = {"type": "choice", "id": "brain", "label": "Who answers", "value": s["brain"],
           "options": [{"id": b, "label": b.title()} for b in ("claude", "codex", "gemini")]}
    aloud = {"type": "switch", "id": "speak", "label": "Read answers aloud", "value": s["speak"]}
    return {"title": f"Hold {key} to talk", "text": f"Hold it for {s['hold']:g} s, talk, and let go", "color": "#30d158", "icon": "mic",
            "controls": [who, aloud], "actions": [{"id": "pause", "label": "Pause"}]}


if __name__ == "__main__":
    common.take()
    wanted = os.environ.get("SKYLIGHT_ACTION")
    # What was clicked is answered with how things are now.
    shown = wanted and act(wanted) or card(runs(), common.read("state.json") or {})
    # Skylight shows these in its settings, along with those in plugin.json.
    shown["options"] = {"mic": common.mics()}
    print(json.dumps(shown))
