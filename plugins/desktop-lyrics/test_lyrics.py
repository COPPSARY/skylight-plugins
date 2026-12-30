"""python -m unittest, in this folder. Opens no window, starts nothing and sends nothing."""
import json, os, subprocess, tempfile, unittest
from pathlib import Path
from unittest import mock

import main


class Tests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        for what in (mock.patch.object(main, "HOME", self.home), mock.patch.object(main, "background")):
            what.start()
            self.addCleanup(what.stop)

    def on(self, yes):
        it = mock.patch.object(main, "runs", return_value=yes)
        it.start()
        self.addCleanup(it.stop)

    def test_the_part_on_the_desktop(self):
        done = subprocess.run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-STA", "-File", str(main.HERE / "test_lyrics.ps1")], capture_output=True, text=True, timeout=120)
        self.assertEqual((done.returncode, done.stdout.strip(), done.stderr.strip()), (0, "fine", ""))

    def test_cards(self):
        off = main.card(False, {}, False)
        self.assertEqual([a["id"] for a in off["actions"]], ["start", "settings"])
        self.assertIn("stopped by itself", main.card(False, {}, True)["lines"][0])
        for lyrics, text in (("found", "On your desktop"), ("none", "No synced lyrics for this one"), ("", "Looking for the lyrics")):
            card = main.card(True, {"title": "Smile", "by": "Olica", "lyrics": lyrics}, False)
            self.assertEqual((card["title"], card["lines"], card["text"]), ("Smile", ["Olica"], text))
        closed = main.card(True, {"title": "", "spotify": "closed"}, False)
        self.assertEqual((closed["text"], closed["actions"][0]), ("Spotify is closed", {"id": "spotify", "label": "Open Spotify"}))
        self.assertEqual([a["id"] for a in main.card(True, {"spotify": "opening"}, False)["actions"]], ["settings", "quit"])
        self.assertEqual(main.card(True, {"spotify": "missing"}, False)["lines"], ["Play a song in any app"])
        for card in (off, closed, main.card(True, {}, False), card):
            self.assertLessEqual(len(card["actions"]), 3)
            self.assertIn(main.SETTINGS, card["actions"])

    def test_turning_on(self):
        self.on(False)
        (self.home / "off").touch()  # Hidden before.
        self.assertEqual(main.act("wake")["text"], "Off")
        main.background.assert_not_called()
        (self.home / "order").write_text("quit")  # Left from before, and would end it at once.
        (self.home / "error.txt").write_text("old")
        self.assertEqual(main.act("start")["text"], "On your desktop")
        main.background.assert_called_once_with()
        self.assertEqual(list(self.home.iterdir()), [])
        main.act("show")  # The button in the settings.
        self.assertEqual(main.background.call_count, 2)
        main.runs.return_value = True
        main.act("show")
        self.assertEqual(main.background.call_count, 2)

    def test_showing_waits_for_one_that_ends(self):
        self.on(True)
        main.runs.side_effect = [True, True, False, False]
        (self.home / "order").write_text("quit")
        main.act("show")
        main.background.assert_called_once_with()

    def test_orders_reach_it_only_while_it_runs(self):
        self.on(False)
        main.act("reset")
        self.assertFalse((self.home / "order").exists())
        main.runs.return_value = True
        self.assertIsNone(main.act("open"))
        self.assertEqual((self.home / "order").read_text(), "open")
        for what in ("sooner", "later"):
            self.assertIsNone(main.act(what))
            self.assertEqual((self.home / "order").read_text(), what)
        main.runs.side_effect = [True, True, False]
        self.assertEqual(main.act("quit")["text"], "Off")
        self.assertEqual((self.home / "order").read_text(), "quit")
        self.assertTrue((self.home / "off").exists())

    def test_every_state_of_spotify_has_its_words(self):
        source = (main.HERE / "spotify.ps1").read_text("utf-8")
        states = {s.strip().lower() for s in source.split("enum Is {")[1].split("}")[0].split(",")}
        self.assertLessEqual(set(main.SPOTIFY), states)
        self.on(True)
        self.assertIsNone(main.act("spotify"))
        self.assertEqual((self.home / "order").read_text(), "spotify")

    def test_the_settings_are_those_the_desktop_reads(self):
        mine = {s["id"] for s in json.loads((main.HERE / "plugin.json").read_text("utf-8"))["settings"] if s["type"] != "button"}
        source = (main.HERE / "window.ps1").read_text("utf-8")
        for name in mine:
            self.assertIn(f'Of(s, "{name}"', source)


if __name__ == "__main__":
    unittest.main()
