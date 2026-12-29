"""python -m unittest discover tests"""

import json
import shutil
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
import check  # noqa: E402
import release  # noqa: E402


class Case(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, True)
        self.new = self.copy(self.root)

    def copy(self, root, name="mine"):
        to = root / "plugins" / name
        shutil.copytree(ROOT / "template", to)
        return to

    def change(self, file, folder=None, **what):
        file = (folder or self.new) / file
        v = json.loads(file.read_text("utf-8"))
        for name, value in what.items():
            if value is None:
                v.pop(name, None)
            else:
                v[name] = value
        file.write_text(json.dumps(v, indent=1), "utf-8")

    def refused(self, why):
        good, bad = check.everything(self.root)
        self.assertNotIn("mine", good)
        self.assertRegex(bad["mine"], why)

    def app(self, command):
        shutil.rmtree(self.new)
        self.new.mkdir()
        shutil.copy(ROOT / "template/logo.png", self.new)
        shutil.copy(ROOT / "template/listing.json", self.new)
        self.change("listing.json", kind="app", updates="own", systems=["windows"], needs=None,
                    name="My app", description="An app with a card", author="Your name",
                    website="https://example.com", command=command)


class Plugins(Case):
    def test_everything_here_and_the_template_pass(self):
        self.assertEqual(check.everything(ROOT)[1], {})
        good, bad = check.everything(self.root)
        self.assertEqual((list(good), bad), (["mine"], {}))
        self.assertEqual([f["path"] for f in good["mine"]["files"]], ["logo.png", "main.py", "plugin.json"])

    def test_names_of_folders(self):
        for name in ("Mine", "my_plugin", "-mine", "a--b", "a" * 41, "con", "a.b"):
            with self.subTest(name), self.assertRaises(check.Wrong):
                check.plugin(self.root / "plugins" / name)

    def test_programs_archives_and_hidden_things(self):
        for name, data in {
            "run.exe": b"MZ", "a.zip": b"PK", "lib.pyd": b"", "x.lnk": b"", ".env": b"", "aux.py": b"", "a b.py": b"", "end.": b"",
            "cat.png": b"", "bin.py": b"\xff\xfe", "zero.py": b"a\0b", "bidi.py": "a = '\u202e'".encode(), "wide.py": "a\u200bb".encode(),
            "long.js": b"x" * 401, "bell.py": b"\x07",
        }.items():
            with self.subTest(name):
                file = self.new / name
                try:
                    file.write_bytes(data)
                except OSError:
                    continue
                if name not in [p.name for p in self.new.iterdir()]:
                    continue  # Windows changed the name.
                self.refused(".")
                file.unlink()

    def test_links(self):
        try:
            (self.new / "link.py").symlink_to(self.new / "main.py")
        except OSError:
            self.skipTest("This account cannot make links")
        self.refused("is a link")

    def test_size(self):
        (self.new / "big.txt").write_text("a line\n" * 80000)
        self.refused("too large")
        (self.new / "big.txt").unlink()
        for n in range(20):
            (self.new / f"{n}.txt").write_text("a")
        self.refused("More than 20")

    def test_logos(self):
        logo = self.new / "logo.png"
        good = logo.read_bytes()
        flipped = bytearray(good)
        flipped[len(good) // 2] ^= 1
        for bad in (b"GIF89a", good[:-20], good + b"MZ", bytes(flipped), good[:16] + b"\0\0\x10\0" * 2 + good[24:], b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR"):
            logo.write_bytes(bad)
            self.refused("logo.png")
        logo.unlink()
        self.refused("logo.png is missing")

    def test_fonts(self):
        names = [b"cmap", b"gasp", b"glyf", b"head", b"name"]
        start = 12 + 16 * len(names)
        good = b"\0\1\0\0" + struct.pack(">4H", len(names), 0, 0, 0)
        good += b"".join(struct.pack(">4s3I", name, 0, start + 60 * n, 57) for n, name in enumerate(names))
        good += (b"x" * 57 + b"\0" * 3) * len(names)
        font = self.new / "letters.ttf"
        font.write_bytes(good)
        self.refused("license in a file called NOTICE")
        (self.new / "NOTICE").write_text("SIL Open Font License")
        self.assertIn("mine", check.everything(self.root)[0])
        for bad in (b"MZ" + good[2:], good + b"MZ12", good[:-3] + b"MZ1", good[:-40], good.replace(b"gasp", b"fpgm", 1), good[:12], b"", good + b"\0" * check.FONT):
            font.write_bytes(bad)
            self.refused("letters.ttf")

    def test_commands(self):
        for command in (
            None, [], "python main.py", ["python"], ["python", "-c", "1"], ["python", "other.py"], ["python", "../main.py"], ["./main.py"],
            ["node", "main.py"], ["powershell", "main.py"], ["python", "main.py", "x" * 60], ["python", "main.py", "\u202e"], {"windows": ["python", "main.py"]},
        ):
            with self.subTest(command):
                self.change("plugin.json", command=command)
                self.refused("command")
        self.change("plugin.json", command=["python3", "main.py", "now"])
        self.assertEqual(check.everything(self.root)[1], {})

    def test_details(self):
        for what in ({"version": "one"}, {"version": None}, {"name": None}, {"name": " a"}, {"author": "a" * 41}, {"interval": 1}, {"interval": True},
                     {"website": "http://a.com"}, {"website": "https://a"}, {"website": "https://a.com/\n"}):
            with self.subTest(what):
                before = (self.new / "plugin.json").read_bytes()
                self.change("plugin.json", **what)
                self.refused(".")
                (self.new / "plugin.json").write_bytes(before)
        for what in ({"kind": "exe"}, {"updates": "never"}, {"github": "a b"}, {"systems": []}, {"systems": ["dos"]}, {"skylight": "1"},
                     {"license": None}, {"needs": "Python"}, {"typo": 1}):
            with self.subTest(what):
                before = (self.new / "listing.json").read_bytes()
                self.change("listing.json", **what)
                self.refused(".")
                (self.new / "listing.json").write_bytes(before)
        (self.new / "plugin.json").write_text('{"name": "a", "name": "b"}')
        self.refused("same name twice")

    def test_powershell_can_help_but_not_start(self):
        (self.new / "help.ps1").write_text("Get-Date\n")
        self.assertEqual(check.everything(self.root)[1], {})
        self.change("plugin.json", command=["powershell", "help.ps1"])
        self.assertIn("mine", check.everything(self.root)[1])

    def test_settings(self):
        good = [
            {"id": "a", "type": "switch", "label": "A", "default": True, "note": "More", "group": "First"},
            {"id": "b", "type": "choice", "label": "B", "options": ["x", {"id": "y", "label": "Why"}], "default": "y"},
            {"id": "c", "type": "number", "label": "C", "min": 1, "max": 5, "unit": " s", "default": 2, "note": "Long", "when": {"id": "b", "is": ["x", "y"]}},
            {"id": "d", "type": "text", "label": "D", "hint": "Name"}, {"id": "e", "type": "secret", "label": "E"}, {"id": "f", "type": "button", "label": "F"},
        ]
        self.change("plugin.json", settings=good)
        self.assertEqual(check.everything(self.root)[1], {})
        for bad, why in {
            "settings": "has to be a list", (): "has to be a list", (1,): "has to be an object",
        }.items():
            self.change("plugin.json", settings=list(bad) if isinstance(bad, tuple) else bad)
            self.refused(why)
        for change, why in (
            ({"id": "a b"}, "only letters"), ({"type": "other"}, "needs a type"), ({"type": ["switch"]}, "needs a type"), ({"label": ""}, "label of the setting"),
            ({"default": "known", "type": "secret"}, "does not have: default"), ({"type": "choice"}, "needs options"),
            ({"type": "choice", "options": ["a", "a"]}, "twice"), ({"type": "choice", "options": ["a"], "default": "b"}, "none of its options"),
            ({"type": "number", "min": 5, "max": 5}, "min below max"), ({"type": "number", "default": 101}, "from 0 to 100"), ({"default": 1}, "true or false"),
            ({"when": {"id": "a", "is": True}}, "another setting"), ({"when": {"id": "z", "is": 1}}, "another setting"), ({"when": "a"}, "another setting"),
        ):
            with self.subTest(change):
                self.change("plugin.json", settings=[{"id": "a", "type": "switch", "label": "A", **change}])
                self.refused(why)
        self.change("plugin.json", settings=[good[0], {**good[3], "label": "A"}])
        self.refused("same label")

    def test_start(self):
        self.change("plugin.json", start="begin")
        self.assertEqual(check.everything(self.root)[1], {})
        for bad in ("", "a b", 5, ["begin"], "x" * 41):
            with self.subTest(bad):
                self.change("plugin.json", start=bad)
                self.refused("start has to be")

    def test_apps(self):
        for command in (["app.exe"], ["C:/Windows/System32/cmd.exe", "/c", "x"], ["../../PowerShell.exe"], ["/usr/bin/env", "x"]):
            with self.subTest(command):
                self.app(command)
                self.refused("command of an app")
        self.app(["/usr/bin/my-app", "card"])
        self.assertEqual(check.everything(self.root)[1], {})
        (self.new / "main.py").write_text("")
        self.refused("only listing.json and logo.png")

    def own(self, **what):
        """The dock, as release.py writes it."""
        to = self.root / "plugins/skylight-dock"
        shutil.rmtree(to, True)
        self.copy(self.root, "skylight-dock")
        (to / "main.py").unlink()
        self.change("plugin.json", to, name="Skylight Dock", command=["skylight-dock.exe"])
        assets = [{"name": "skylight-dock.exe", "size": 2000000, "digest": "sha256:" + "a" * 64}]
        programs = release.listed(assets, ["skylight-dock.exe"], "COPPSARY/skylight", "v0.9.0")
        self.change("listing.json", to, kind="folder", updates="skylight", systems=["windows"], needs=None, programs=[{**programs[0], **what}])
        return to

    def test_our_own_programs(self):
        self.own()
        good, bad = check.everything(self.root)
        self.assertEqual(bad, {})
        self.assertEqual(good["skylight-dock"]["programs"][0]["from"], "https://github.com/COPPSARY/skylight/releases/download/v0.9.0/skylight-dock.exe")
        self.assertNotIn("programs", good["mine"])
        at = "https://github.com/COPPSARY/skylight/releases/download/v0.9.0/"
        for what in (
            {"from": at.replace("COPPSARY", "other") + "skylight-dock.exe"}, {"from": at + "x.exe"}, {"from": at.replace("skylight/", "skylight-control/") + "skylight-dock.exe"},
            {"from": at.replace("v0.9.0", "latest") + "skylight-dock.exe"}, {"sha256": "a"}, {"size": 99999999}, {"size": 0}, {"path": "../a.exe"}, {"path": "a.dll"},
        ):
            with self.subTest(what):
                self.own(**what)
                self.assertIn("skylight-dock", check.everything(self.root)[1])
        programs = json.loads((self.own() / "listing.json").read_text("utf-8"))["programs"]
        self.change("listing.json", programs=programs)
        self.refused("Only Skylight's own")

    def test_the_version_is_that_of_the_release(self):
        new = json.loads(release.manifest(b'{"name": "N", "description": "D", "author": "A", "command": ["x"]}', "1.2.3", "a/b"))
        self.assertEqual((new["version"], new["website"], new["command"]), ("1.2.3", "https://github.com/a/b", ["x"]))


class Changes(Case):
    def setUp(self):
        super().setUp()
        self.old = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.old, True)
        self.copy(self.old)

    def look(self, by="your-name"):
        good, bad = check.everything(self.root)
        return check.compare(self.root, self.old, good, bad, by), bad

    def test_nothing_changed(self):
        self.assertEqual(self.look("somebody"), ([], {}))

    def test_a_change_needs_a_higher_version(self):
        (self.new / "main.py").write_text("print(1)\n")
        for version, good in {"1.0": False, "1": False, "0.9": False, "1.0.0": False, "1.0.1": True, "1.10": True}.items():
            self.change("plugin.json", version=version)
            self.assertEqual("mine" not in self.look()[1], good, version)

    def test_a_reviewer_hears_of_it(self):
        self.change("plugin.json", version="2.0", command=["python", "main.py", "more"])
        self.change("listing.json", needs=["Python", "Docker"])
        tell = " ".join(self.look("stranger")[0])
        for what in ("belongs to your-name, not to stranger", "new command", "needs something else"):
            self.assertIn(what, tell)
        self.copy(self.root, "other")
        self.change("plugin.json", self.root / "plugins/other", name="Another", author="Sky-light")
        self.assertIn("calls itself Skylight's", " ".join(self.look()[0]))

    def test_taking_one_out(self):
        shutil.rmtree(self.new)
        self.assertRegex(self.look()[1]["mine"], "removed.json")
        (self.root / "removed.json").write_text('[{"id": "mine", "why": "It read files it did not need"}]')
        self.assertEqual(self.look()[1], {})
        self.copy(self.root)
        self.refused("removed before")

    def test_two_with_one_name(self):
        self.copy(self.root, "other")
        self.change("plugin.json", self.root / "plugins/other", name="my-PLUGIN")
        self.assertRegex(self.look()[1]["other"], "this name already")


if __name__ == "__main__":
    unittest.main()
