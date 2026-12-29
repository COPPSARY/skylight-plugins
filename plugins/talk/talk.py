"""Waits for the key, listens while it is held, and brings the answer to the island. Runs in the background."""
import ctypes, os, subprocess, sys, threading, time

import brains, common

LISTENING, WORKING = "#ff453a", "#0a84ff"
IDLE = 900  # Seconds after which the assistant is closed, to give its memory back.
user32 = ctypes.WinDLL("user32")
user32.GetAsyncKeyState.restype = ctypes.c_short


def down(key):
    return bool(user32.GetAsyncKeyState(key) & 0x8000)


def others_down(key):
    """Any other key, as in Ctrl+C. Which one it is goes nowhere."""
    if key == 0x86:  # The Copilot key presses two more by itself.
        return False
    same = {0xA2: 0x11, 0xA3: 0x11, 0xA0: 0x10, 0xA1: 0x10, 0xA4: 0x12, 0xA5: 0x12}.get(key)
    skip = {key, same} | ({0x11, 0xA2} if key == 0xA5 else set())  # AltGr also presses Ctrl.
    return any(down(k) for k in range(8, 255) if k not in skip)


class Hold:
    """Turns a key into: warm (get ready), start, stop, or cancel."""
    WARM = 0.25

    def __init__(self, seconds):
        self.seconds, self.since, self.state = seconds, None, "up"

    def look(self, pressed, others, now):
        if self.state == "up" and pressed:
            self.state, self.since = "spoilt" if others else "down", now
        elif self.state == "spoilt" and not pressed:
            self.state = "up"
        elif self.state in ("down", "warm"):
            if not pressed or others:
                was, self.state = self.state, "spoilt" if pressed else "up"
                return "cancel" if was == "warm" else None
            if now - self.since >= self.seconds:
                self.state = "on"
                return "start"
            if self.state == "down" and now - self.since >= min(self.WARM, self.seconds / 2):
                self.state = "warm"
                return "warm"
        elif self.state == "on" and not pressed:
            self.state = "up"
            return "stop"
        return None


class Ears:
    """The recorder. It hears nothing until it is told "go"."""

    def __init__(self, hear, mic=""):
        command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(common.HERE / "ears.ps1"), "-Device", str(common.mic(mic))]
        self.process = subprocess.Popen(command + (["-Hear"] if hear else []), stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        stderr=subprocess.DEVNULL, text=True, encoding="utf-8", errors="replace", creationflags=common.QUIET)
        self.level, self.result, self.done = None, ("error", "The recorder closed"), threading.Event()
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        for line in self.process.stdout:
            what, _, rest = line.rstrip("\r\n").partition(" ")
            if what == "level":
                self.level = int(rest)
            elif what in ("text", "wav", "error"):
                self.result = (what, rest)
                break
        self.done.set()

    def say(self, word):
        try:
            self.process.stdin.write(word + "\n")
            self.process.stdin.flush()
        except OSError:
            pass

    def close(self):
        if self.process.poll() is None:
            self.process.kill()


class Pause:
    """Tells by the loudness when somebody began to talk without the key, and when they are done."""
    NOBODY, DONE, MOST = 10, 1.4, 58

    def __init__(self, answer=""):
        self.start = self.since = self.last = None
        self.nobody = min(40, max(self.NOBODY, len(answer) / 18))  # Time to read it first.
        self.begun, self.past = False, []

    def look(self, level, now):
        self.start = self.start or now
        # How loud the room is by itself: the quietest of the last seconds, as there are gaps between words.
        self.past = [p for p in self.past if now - p[0] < 4] + [(now, level)]
        if level >= max(25, min(p[1] for p in self.past) + 15):
            if self.last is None or now - self.last > 0.4:
                self.since = now
            self.last = now
            self.begun = self.begun or now - self.since >= 0.25  # A click or a knock is shorter.
        if self.begun:
            return "end" if now - self.last > self.DONE or now - self.start > self.MOST else None
        return "nobody" if now - self.start > self.nobody else None


ENOUGH = {"stop", "stop listening", "that's all", "thats all", "that is all", "never mind", "nevermind", "bye", "goodbye"}


class Talk:
    def __init__(self):
        self.show, self.s, self.stamp = common.Teller(), common.settings(), None
        self.hold, self.ears, self.brain, self.of = Hold(self.s["hold"]), None, None, None
        self.busy, self.stopped, self.used, self.wave = False, False, time.monotonic(), 0
        self.starts = threading.Lock()
        self.again, self.free = None, None  # The answer to go on from, and the pause that ends listening without the key.
        self.state("ready")

    def state(self, now, **more):
        old = common.read("state.json") or {}
        keep = {k: old[k] for k in ("heard", "answer", "who") if k in old}
        self.write({**keep, "now": now, **more})

    def write(self, state):
        common.write("state.json", {"pid": os.getpid(), "version": common.VERSION, **state})

    def refresh(self):
        """Takes new settings as they are saved."""
        try:
            stamp = (common.HOME / "settings.json").stat().st_mtime_ns
        except OSError:
            stamp = 0
        if stamp != self.stamp and self.hold.state == "up" and not self.busy and not self.free:
            self.stamp, self.s = stamp, common.settings()
            self.hold = Hold(self.s["hold"])
            self.forget()

    def ready(self):
        """Whoever answers, started if need be."""
        who = brains.ALL.get(self.s["brain"], brains.Claude)
        with self.starts:
            if not self.brain or not self.brain.alive() or not isinstance(self.brain, who):
                self.forget()
                self.brain = who(self.s, self.step)
            return self.brain

    def early(self):
        """Starts them while the user still talks, so that they are there when the words are."""
        def run():
            try:
                self.ready()
            except Exception:  # It is tried again with the words, and told then.
                pass
        threading.Thread(target=run, daemon=True).start()

    def forget(self):
        if self.brain:
            self.brain.close()
        self.brain = None

    def orders(self):
        file = common.HOME / "order"
        try:
            order = file.read_text().strip()
            file.unlink()
        except OSError:
            return
        self.again = None
        if self.free:
            self.cancel()
        if order == "quit":
            raise SystemExit
        if order == "stop":
            self.stopped = self.busy
            self.forget()
        elif order == "new" and not self.busy:
            self.forget()
            self.write({"now": "ready"})

    def run(self):
        last = checked = time.monotonic()
        while True:
            now = time.monotonic()
            key = self.s["key"]
            pressed = down(key)
            if pressed and (self.free or self.again):
                # A tap ends it, and holding it starts anew.
                self.cancel()
            elif self.again and not self.busy:
                self.follow()
            elif self.free:
                self.listen(now)
            early = self.hold.state in ("down", "warm") or self.hold.state == "up" and pressed
            what = self.hold.look(pressed, early and others_down(key), now)
            if what:
                getattr(self, what)()
            if self.hold.state == "on" and self.ears and now - self.wave > 0.12:
                self.wave = now
                if self.ears.level is not None:  # Only once sound comes in, or the first words are lost.
                    self.show("Listening", self.s["brain"].title(), "mic", LISTENING, self.ears.level)
            if now - last > 0.5:
                last = now
                self.orders()
                self.refresh()
                if now - checked > 10 and not self.busy:
                    checked = now
                    if not common.wanted():  # Turned off in Skylight, or removed.
                        raise SystemExit
                if self.brain and not self.busy and now - self.used > IDLE:
                    self.forget()
            time.sleep(0.02 if self.hold.state != "up" else 0.04)

    def follow(self):
        """Listens for more after an answer, for as long as the island shows it."""
        self.answer, self.again = self.again, None
        if self.hold.state != "up" or not common.tell("Listening", icon="mic", color=LISTENING, level=0, **common.whole(self.answer)):
            return
        self.show.seen = True
        self.warm()
        self.free = Pause(self.answer)
        self.ears.say("go")

    def listen(self, now):
        if self.ears.done.is_set() or not self.show.seen:
            why = self.ears.result[1]
            self.cancel()
            return self.show("Talk", common.short(why), "alert", "#ff9f0a")
        if self.ears.level is None:
            return
        what = self.free.look(self.ears.level, now)
        if what == "end":
            self.free = None
            self.stop(True)
        elif what == "nobody":
            self.cancel()
            self.show(f"Hold {common.KEYS[self.s['key']]} to go on", icon="mic", color="#30d158", action="copy", **common.whole(self.answer))
        elif now - self.wave > 0.12:
            self.wave = now
            self.show("Listening", icon="mic", color=LISTENING, level=self.ears.level, **common.whole(self.answer))

    def warm(self):
        if not self.busy:
            gemini = self.s["ears"] == "gemini" or self.s["ears"] == "auto" and common.load_key()
            self.ears = Ears(not gemini, self.s["mic"])

    def cancel(self):
        self.again = self.free = None
        if self.ears:
            self.ears.close()
            self.ears = None

    def start(self):
        if self.busy:
            self.show("Still working", "Stop it on the card of Talk", "timer")
            return
        # Never listens unseen: without an answer Talk is turned off in Skylight, or Skylight is closed.
        if not self.ears or not common.tell("Get ready", self.s["brain"].title(), "mic", WORKING):
            return self.cancel()
        self.ears.say("go")
        self.early()

    def stop(self, alone=False):
        if not self.ears:
            return
        ears, self.ears, self.busy, self.stopped = self.ears, None, True, False
        ears.say("stop")
        self.show("One moment", "", "mic", WORKING)
        threading.Thread(target=self.turn, args=(ears, alone), daemon=True).start()

    def turn(self, ears, alone=False):
        who = brains.ALL.get(self.s["brain"], brains.Claude)
        try:
            self.state("hearing")
            heard = self.words(ears)
            if alone and heard.lower().strip(" .!,").replace("\u2019", "'") in ENOUGH | {""}:
                self.show("OK", f"Hold {common.KEYS[self.s['key']]} to go on", "check", "#30d158")
                return self.state("ready")
            if not heard:
                self.show("I heard nothing", "Hold the key while you talk", "mic-off")
                return self.state("ready")
            self.state("working", heard=heard, answer="", who=who.name)
            self.show(who.name, "\u201c" + common.short(heard, 100) + "\u201d", "mic", WORKING)
            answer = self.ready().ask(heard)
            if self.stopped:
                raise brains.Trouble("Stopped")
            self.state("ready", heard=heard, answer=answer, who=who.name)
            self.show(who.name, icon="check", color="#30d158", action="copy", **common.whole(answer or "Done"))
            if self.s["speak"] and answer:
                self.speak(answer)
            if self.s["keep"]:
                self.again = answer or "Done"
        except brains.Trouble as e:
            why = "Stopped" if self.stopped else str(e)
            self.show(why if self.stopped else who.name, "" if self.stopped else common.short(why), "cross" if self.stopped else "alert", None if self.stopped else "#ff9f0a")
            self.state("ready", answer=why)
        except Exception as e:  # Whatever it is, the next try has to work.
            self.show("Talk", "Something went wrong: " + type(e).__name__, "alert", "#ff9f0a")
            self.state("ready", answer=f"{type(e).__name__}: {e}")
        finally:
            ears.close()
            self.used, self.busy = time.monotonic(), False

    def words(self, ears):
        if not ears.done.wait(45):
            raise brains.Trouble("Turning the sound into words took too long")
        what, rest = ears.result
        if what == "error":
            raise brains.Trouble(rest)
        if what == "wav":
            if len(rest) < 14000:  # A third of a second.
                return ""
            key = common.load_key()
            if not key:
                raise brains.Trouble("Paste a Gemini key in the settings of Talk first")
            return brains.transcribe(rest, self.s, key)
        return rest.strip()

    def step(self, what):
        self.show(self.s["brain"].title(), what, "timer", WORKING)

    def speak(self, text):
        p = subprocess.Popen(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(common.HERE / "ears.ps1"), "-Say", "1"],
                             stdin=subprocess.PIPE, creationflags=common.QUIET)
        p.communicate(text[:600].encode())


def test():
    """Shows how loud the microphone is. The sound is thrown away."""
    ears, loud, start = Ears(False, common.settings()["mic"]), 0, time.monotonic()
    ears.say("go")
    try:
        while not ears.done.is_set() and time.monotonic() - start < (5 if loud else 9):
            if ears.level is not None:
                if not loud:
                    loud, start = 1, time.monotonic()
                loud = max(loud, ears.level)
                if not common.tell("Say something", "", "mic", LISTENING, ears.level):
                    return
            time.sleep(0.1)
        fine = loud > 25
        why = ears.result[1] if ears.done.is_set() else "Try another one"
        common.tell("I hear you" if fine else "I hear nothing", "" if fine else why, "check" if fine else "mic-off", "#30d158" if fine else "#ff9f0a")
    finally:
        ears.close()


def main():
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateMutexW.restype = ctypes.c_void_p
    held = kernel.CreateMutexW(None, False, "SkylightTalk")
    if ctypes.get_last_error() == 183:  # It runs already.
        return
    (common.HOME / "order").unlink(missing_ok=True)
    talk = Talk()
    try:
        talk.run()
    finally:
        talk.cancel()
        talk.forget()
        (common.HOME / "state.json").unlink(missing_ok=True)
        del held


if __name__ == "__main__":
    test() if "--test" in sys.argv else main()
