"""python -m unittest, in this folder. Opens, records and sends nothing."""
import json, os, tempfile, unittest

import brains, common, main, opener, talk


class Tests(unittest.TestCase):
    def hold(self, *looks, seconds=2.0):
        h = talk.Hold(seconds)
        return [w for w in (h.look(p, o, t) for t, p, o in looks) if w]

    def test_a_long_hold_listens_until_it_is_let_go(self):
        self.assertEqual(self.hold((0, 1, 0), (.3, 1, 0), (1.9, 1, 0), (2, 1, 0), (9, 1, 0), (9.1, 0, 0), (9.2, 0, 0)), ["warm", "start", "stop"])

    def test_a_tap_does_nothing(self):
        self.assertEqual(self.hold((0, 1, 0), (.1, 0, 0)), [])
        self.assertEqual(self.hold((0, 1, 0), (.5, 1, 0), (1, 0, 0), (3, 0, 0)), ["warm", "cancel"])

    def test_a_shortcut_is_no_hold(self):
        self.assertEqual(self.hold((0, 1, 0), (.1, 1, 1), (3, 1, 0), (9, 1, 0)), [])
        self.assertEqual(self.hold((0, 1, 1), (3, 1, 0)), [])
        self.assertEqual(self.hold((0, 1, 0), (.5, 1, 0), (1, 1, 1), (5, 1, 0), (6, 0, 0)), ["warm", "cancel"])

    def test_typing_while_talking_does_not_end_it(self):
        self.assertEqual(self.hold((0, 1, 0), (2, 1, 0), (3, 1, 1), (4, 0, 0)), ["start", "stop"])

    def pause(self, *levels):
        """One level each tenth of a second. Gives what ended it, and when."""
        p = talk.Pause()
        return next(((what, round(n / 10, 1)) for n, l in enumerate(levels) if (what := p.look(l, 100 + n / 10))), None)

    def test_a_pause_ends_what_is_said_without_the_key(self):
        talks = [60, 55, 20, 62, 58] * 6
        self.assertEqual(self.pause(*[5] * 20, *talks, *[6] * 30)[0], "end")
        self.assertIsNone(self.pause(*[5] * 20, *talks, *[6] * 10, *talks))  # A breath between two sentences.
        self.assertEqual(self.pause(*[5] * 150)[0], "nobody")
        self.assertLess(self.pause(*[0] * 3, *[45, 47, 46] * 50)[1], 8)  # A loud room does not keep it open for a minute.
        self.assertEqual(self.pause(*[5] * 20, 80, *[5] * 120)[0], "nobody")  # A knock.
        self.assertEqual(self.pause(*[5] * 5, *[60, 20] * 400)[0], "end")

    def test_looking_shows_names_and_no_contents(self):
        with tempfile.TemporaryDirectory() as d:
            os.mkdir(os.path.join(d, "older"))
            with open(os.path.join(d, "a.txt"), "w") as f:
                f.write("secret")
            text, fine = opener.use({"folder": d}, True)
            self.assertTrue(fine and "1 folders and 1 files" in text and "a.txt" in text and "secret" not in text)
            for bad in (os.path.join(d, "a.txt"), "Desktop", "\\\\server\\share", ""):
                self.assertFalse(opener.use({"folder": bad}, True)[1], bad)

    def test_a_long_answer_is_shown_whole(self):
        answer = "One sentence of many. " * 30
        self.assertEqual(common.whole(answer), {"text": "", "long": answer})
        self.assertEqual(common.whole("Short"), {"text": "Short"})
        self.assertEqual(main.card(True, {"now": "ready", "heard": "a", "answer": answer})["long"], answer)
        p = talk.Pause(answer)  # And there is time to read it.
        self.assertTrue(30 < p.nobody <= 40)

    def test_it_goes_on_after_an_answer(self):
        said, told, asked = ["and now?", "Stop."], [], []

        class Ears:
            def __init__(self, *_):
                self.level, self.done, self.result, self.n = 0, talk.threading.Event(), ("text", said[0] if said else ""), 0
            def say(self, word):
                if word == "stop":
                    said.pop(0)
                    self.done.set()
            def close(self):
                pass

        class Brain:
            name = "Claude"
            def __init__(self, *_): pass
            def alive(self): return True
            def close(self): pass
            def ask(self, text):
                asked.append(text)
                return "It is " + text

        old = talk.Ears, common.tell, common.HOME, brains.ALL, brains.Claude
        talk.Ears, common.HOME = Ears, common.Path(tempfile.mkdtemp())
        common.tell = lambda *a, **k: told.append((a[0], k.get("text"))) or True
        brains.ALL, brains.Claude = {"claude": Brain}, Brain
        try:
            t = talk.Talk()
            first = Ears(); first.result = ("text", "what"); first.done.set()
            t.turn(first)
            for _ in range(2):
                self.assertTrue(t.again)
                t.follow()
                self.assertIn(("Listening", common.short(t.answer)), told)
                now = 100
                for level in [5] * 10 + [60] * 10 + [5] * 20:
                    now += 0.1
                    if t.free:
                        t.ears.level = level
                        t.listen(now)
                for _ in range(200):
                    if not t.busy:
                        break
                    talk.time.sleep(0.01)
            self.assertEqual(asked, ["what", "and now?"])  # "Stop" is for Talk.
            self.assertFalse(t.again or t.free)
            t.s["keep"] = False
            t.turn(first)
            self.assertIsNone(t.again)
        finally:
            talk.Ears, common.tell, common.HOME, brains.ALL, brains.Claude = old

    def test_only_plain_addresses(self):
        for good in ("https://github.com/COPPSARY/skylight/issues", "https://youtube.com"):
            self.assertEqual(opener.website(good), good)
        for bad in ("http://a.com", "file:///c:/x", "https://a.com/?q=secret", "https://a.com/#x", "https://me@a.com", "https://a.com/" + "x" * 200,
                    "javascript:alert(1)", "https://a.com/a b", "ms-settings:", "", "https://a.com:99999/"):
            with self.assertRaises(opener.No, msg=bad):
                opener.website(bad)

    def test_only_folders_and_documents(self):
        with tempfile.TemporaryDirectory() as d:
            d = os.path.realpath(d)
            for name in ("a.txt", "b.exe", "c.lnk", "d.html", "e.bat", "f.ps1", "g"):
                open(os.path.join(d, name), "w").close()
            self.assertEqual(opener.path(d), d)
            self.assertEqual(opener.path(os.path.join(d, "a.txt")), os.path.join(d, "a.txt"))
            for name in ("b.exe", "c.lnk", "d.html", "e.bat", "f.ps1", "g", "none.txt", "a.txt:x.txt"):
                with self.assertRaises(opener.No, msg=name):
                    opener.path(os.path.join(d, name))
        for bad in (r"\\server\share", "//server/share", "notes.txt", "calc", "C:"):
            with self.assertRaises(opener.No, msg=bad):
                opener.path(bad)

    def test_the_closest_app(self):
        every = {"Spotify": "s", "Uninstall Spotify": "u", "Visual Studio Code": "c", "Visual Studio 2022": "v"}
        self.assertEqual(opener.pick("spotify", every), "Spotify")
        self.assertEqual(opener.pick("studio code", every), "Visual Studio Code")
        for bad in ("", "word"):
            with self.assertRaises(opener.No):
                opener.pick(bad, every)

    def test_exactly_one_thing(self):
        self.assertEqual(opener.use({}), ("Fill in exactly one", False))
        self.assertEqual(opener.use({"app": "a", "search": "b"}), ("Fill in exactly one", False))
        self.assertFalse(opener.use({"path": 5})[1])

    def test_the_answer_of_gemini(self):
        self.assertEqual(brains.said_in({"steps": [{"type": "thought"}, {"type": "model_output", "content": [{"type": "text", "text": " Hi "}]}]}), "Hi")
        self.assertEqual(brains.said_in({}), "")

    def test_a_missing_microphone_is_the_usual_one(self):
        self.assertEqual((common.mic(""), common.mic("not there")), (-1, -1))
        for i, name in enumerate(common.mics()):
            self.assertEqual(common.mic(name), common.mics().index(name))

    def test_the_key_is_locked(self):
        self.assertNotIn(b"secret", common._crypt("CryptProtectData", b"secret"))
        self.assertEqual(common._crypt("CryptUnprotectData", common._crypt("CryptProtectData", b"secret")), b"secret")

    def test_settings_come_from_skylight(self):
        kept, common.HOME = common.HOME, common.Path(tempfile.mkdtemp())
        try:
            given = {f["id"]: f.get("default", "") for f in json.loads((common.HERE / "plugin.json").read_text("utf-8"))["settings"] if f["type"] != "button"}
            os.environ["SKYLIGHT_SETTINGS"] = json.dumps({**given, "gemini_key": "secret", "key": "120", "mic": "Jack", "start": True})
            common.take()
            self.assertNotIn("SKYLIGHT_SETTINGS", os.environ)
            s = common.settings()
            self.assertEqual((s["key"], s["mic"], s["hold"], s["brain"], common.load_key()), (120, "Jack", 2.0, "claude", "secret"))
            self.assertNotIn("secret", (common.HOME / "settings.json").read_text("utf-8"))
            os.environ["SKYLIGHT_SETTINGS"] = json.dumps(given)
            common.take()
            self.assertEqual((common.load_key(), common.settings()["mic"]), ("", ""))
            self.assertNotIn("start", common.read("settings.json"))
            common.take()  # Without any it leaves them as they are.
            self.assertEqual(common.settings()["key"], 163)
        finally:
            common.HOME = kept

    def test_cards_fit(self):
        for on, state in ((False, {}), (True, {}), (True, {"now": "working", "heard": "x " * 200}), (True, {"now": "ready", "heard": "a", "answer": "b " * 300})):
            card = main.card(on, state)
            self.assertLessEqual(len(card["actions"]), 3)
            self.assertLessEqual(len(card.get("lines", [])), 2)

    def test_a_control_is_a_setting(self):
        """Skylight keeps what is chosen on the card only if a setting has that id and takes that value."""
        fields = {f["id"]: f for f in common.ABOUT["settings"]}
        for control in main.card(True, {})["controls"]:
            field = fields[control["id"]]
            self.assertEqual((field["type"], field["label"]), (control["type"], control["label"]))
            self.assertEqual([o["id"] for o in field.get("options", [])], [o["id"] for o in control.get("options", [])])
            self.assertEqual(control["value"], field["default"])

    def test_a_pause_is_remembered_and_start_respects_it(self):
        kept, common.HOME = common.HOME, common.Path(tempfile.mkdtemp())
        did, old = [], (main.background, main.runs, main.not_at_sign_in)
        main.background, main.runs, main.not_at_sign_in = lambda *a: did.append(a[0]), lambda: False, lambda: did.append("sign in")
        try:
            self.assertEqual(main.act("pause")["title"], "Paused")
            self.assertEqual((main.act("start")["title"], did), ("Paused", ["sign in"]))
            self.assertIn("Hold", main.act("resume")["title"])
            self.assertEqual(did, ["sign in", "talk.py"])
            self.assertFalse(common.paused())
            main.act("start")
            self.assertEqual(did.count("talk.py"), 2)
            self.assertEqual(main.card(False, {})["title"], "Talk stopped")
        finally:
            common.HOME, (main.background, main.runs, main.not_at_sign_in) = kept, old

    def test_an_older_one_makes_way(self):
        kept, common.HOME = common.HOME, common.Path(tempfile.mkdtemp())
        alive, did, old = [True], [], (main.background, main.runs, main.order)
        main.background, main.runs, main.order = lambda *a: did.append(a[0]), lambda: alive[0], lambda what: (did.append(what), alive.clear(), alive.append(False))
        try:
            common.write("state.json", {"now": "ready"})
            main.begin()
            self.assertEqual(did, ["quit", "talk.py"])
            alive[0] = True
            common.write("state.json", {"now": "ready", "version": common.VERSION})
            main.begin()
            self.assertEqual(did, ["quit", "talk.py"])
        finally:
            common.HOME, (main.background, main.runs, main.order) = kept, old

    def test_it_goes_once_it_is_turned_off(self):
        kept, common.HOME = common.HOME, common.Path(tempfile.mkdtemp()) / "talk"
        try:
            self.assertTrue(common.wanted())  # Nothing to read is no reason to go.
            file = common.HOME.parent / "plugins.json"
            for text, wanted in ((json.dumps({common.ID: ["python", "main.py"]}), True), ("{", True), ("{}", False)):
                file.write_text(text)
                self.assertEqual(common.wanted(), wanted, text)
        finally:
            common.HOME = kept

    def test_steps_name_no_path(self):
        self.assertEqual(brains.step_name("Read", {"file_path": "C:/Users/me/secret/a.txt"}), "reading a.txt")
        self.assertEqual(brains.step_name("Bash", {"command": "rm -rf"}), "running a command")


if __name__ == "__main__":
    unittest.main()
