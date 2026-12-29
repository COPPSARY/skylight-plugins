# The tests of the C# part. test_lyrics.py runs them. Opens no window and sends nothing.
$ErrorActionPreference = 'Stop'
$code = foreach ($part in 'gpu', 'songs', 'scene', 'window') { & (Join-Path $PSScriptRoot "$part.ps1") }
Add-Type -TypeDefinition (($code -join "`n") + @'
namespace Lyr { using System; using System.Collections.Generic; using System.Drawing; using System.Linq;
public static class Tests {
    static int failed;
    static void Same(string what, object got, object want) { if (Equals(got, want)) return; failed++; Console.WriteLine(what + ": got " + got + ", not " + want); }
    static Dictionary<string, object> Found(string name, string by, double length, string text) { return new Dictionary<string, object> { { "trackName", name }, { "artistName", by }, { "duration", length }, { "syncedLyrics", text == null ? null : "[00:01.00] " + text } }; }
    static string First(List<Line> l) { return l == null ? null : l[0].text; }
    static double Lit(Gpu g) { using (var b = g.Shot()) { int n = 0; for (int y = 0; y < b.Height; y += 6) for (int x = 0; x < b.Width; x += 6) if (b.GetPixel(x, y).A > 200 && b.GetPixel(x, y).GetBrightness() > .5) n++; return n; } }

    static void Songs() {
        var lines = Lyrics.Parse("[ar:Someone]\n[00:12.50] Hello\n[01:02.00][00:05.00] Again\n\njunk\n[00:20.0]");
        Same("stamps", string.Join("|", lines.Select(l => l.at + " " + l.text).ToArray()), "5000 Again|12500 Hello|20000 |62000 Again");
        var many = new object[] { Found("Smile", "Olica", 227, "far"), Found("Smile", "Olica & Guest", 224, "near"), Found("Smile (Live)", "Olica", 223, "live"), Found("Smile Again", "Olica", 223, "another song"), Found("Smile", "Somebody", 223, "another singer"), Found("Smile", "Olica", 223, null) };
        Same("closest", First(Lyrics.Pick(many, "Smile", "Olica", 223)), "near"); Same("the live one", First(Lyrics.Pick(many, "Smile (Live)", "Olica", 223)), "live");
        Same("a video", First(Lyrics.Pick(many, "Olica - Smile (feat. Guest) [Official Video]", "Olica", 225)), "near"); Same("a channel", First(Lyrics.Pick(many, "Olica - Smile", "OlicaVEVO", 225)), "near"); Same("too long", Lyrics.Pick(many, "Smile", "Olica", 300), null);
        var asked = new List<string>(); Lyrics.Look("A & B?", "C", 61.6, path => { asked.Add(path); return null; });
        Same("what is asked", string.Join(" ", asked.ToArray()), "/api/get?track_name=A%20%26%20B%3F&artist_name=C&duration=62 /api/search?q=A%20%26%20B%3F%20C");
    }
    static void Words() {
        var s = new Song(); s.Give(new List<Line> { new Line { at = 1000, text = "one two" }, new Line { at = 3000, text = "" }, new Line { at = 90000, text = "three" }, new Line { at = 100000, text = "end" } });
        Same("words", s.words.Length, 4); Same("the first starts with its line", s.words[0].at, 1000.0); Same("they follow each other", s.words[1].at > 1500 && s.words[1].at + s.words[1].takes <= 3000, true);
        Same("a word is not dragged over a pause", s.words[2].takes < 2000, true); Same("lines without words do not count", s.words[2].order, 1); Same("before the first line", s.LineAt(500), -1); Same("line", s.LineAt(95000), 2);
        var khmer = "\u1781\u17D2\u1789\u17BB\u17C6\u179F\u17D2\u179A\u17A1\u17B6\u1789\u17CB\u17A2\u17D2\u1793\u1780"; var cut = Song.Split(khmer);
        Same("Khmer stays whole", string.Concat(cut.Select(w => w.t).ToArray()), khmer); Same("Khmer is cut", cut.Count > 1, true); Same("not inside a letter", cut.Any(w => w.t.EndsWith("\u17D2") || w.t[0] >= '\u17B4' && w.t[0] <= '\u17D3'), false);
        Same("spaces", string.Join("|", Song.Split("  a\u200bb  c ").Select(w => w.t).ToArray()), "a|b|c"); Same("nothing", Song.Split(" ").Count, 0);
    }
    static void Colours() {
        using (var b = new Bitmap(50, 50)) {
            using (var g = Graphics.FromImage(b)) g.Clear(Color.FromArgb(20, 30, 120)); var ink = Inks.Of(b); Same("blue stays blue", ink[0].b > ink[0].r && ink[0].b > ink[0].g, true); Same("bright enough on a dark wallpaper", .3 * ink[0].r + .59 * ink[0].g + .11 * ink[0].b > .6, true);
            using (var g = Graphics.FromImage(b)) g.Clear(Color.Gray); Same("grey", Inks.Of(b), Inks.None);
        }
    }
    static void Drawing(int w, int h, int texts) {
        using (var g = new Gpu(IntPtr.Zero, w, h)) {
            var s = new Scene(g); double now = 1000; Action<int> pass = n => { for (int i = 0; i < n; i++) { now += 60; s.clock += s.playing ? 60 : 0; s.Draw(now, 0); } }; s.time = "10:28"; s.date = "Tuesday"; pass(40); Same("without a song only the clock", string.Join(" ", s.hits.Select(x => x.id).ToArray()), "clock"); Same("then it rests", s.Pace, 0);
            foreach (var text in new[] { "Morning light, take your time", "a", "?!", "\u1781\u17D2\u1789\u17BB\u17C6\u179F\u17D2\u179A\u17A1\u17B6\u1789\u17CB", "\u062D\u0628\u064A\u0628\u064A \u0623\u0646\u0627", "\u541B\u306E\u540D\u306F\u4F55\u3067\u3059\u304B", string.Join(" ", Enumerable.Repeat("word", 45).ToArray()), "Supercalifragilisticexpialidocious" }.Take(texts)) {
                var song = new Song { title = text, by = "Someone", length = 20, state = "found" }; song.Give(new List<Line> { new Line { at = 0, text = text }, new Line { at = 4000, text = "" }, new Line { at = 6000, text = text } }); Recent.First(song); s.song = song; s.playing = true;
                for (int style = 0; style < 3; style++) { s.look.style = style; s.Restyle(); s.clock = 2500; pass(17); double before = Lit(g); if (text != "?!" && before < 60) Same("something is shown of " + text + " " + style, before, "more");
                    s.Open(true); pass(17); Same("whole screen", s.hits[0].id, "back"); s.Open(false); pass(17); s.clock = 7000; pass(3); }
            }
            Same("the list is never longer than it should be", Recent.All.Count, texts); s.browse = true; pass(17); Same("covers beside it", s.hits.Count(x => x.id.StartsWith("song:")), 4); s.browse = false; pass(17);
            foreach (var place in new[] { "left", "middle", "right" }) {
                s.look.place = place; pass(2); foreach (var id in new[] { "say", "style", "open", "play", "volume", "row:1" }) {
                    var hit = s.hits.Last(x => x.id == id); Same(place + " " + id + " is on the screen", hit.at.All(p => p.X >= 0 && p.X <= w && p.Y >= 0 && p.Y <= h), true);
                    Same(place + " " + id + " can be clicked", s.Under(hit.at.Average(p => p.X), hit.at.Average(p => p.Y)).id, id);
                }
            }
            s.look.place = "middle"; Func<float, bool, float> edge = (at, calm) => { Ani.Calm = calm; s.mx = at; pass(40); return s.hits.Last(x => x.id == "row:1").at.Min(q => q.X); }; float left = edge(-1, false), right = edge(1, false);
            Same("it leans towards the mouse", Math.Abs(left - right) > 8, true); Same("but not without animations", Math.Abs(edge(-1, true) - edge(1, true)) < .1, true); Ani.Calm = false; s.mx = 0; pass(40);
            s.Drag("main", -9999, -9999); Same("it cannot be lost", s.Place("main"), new PointF(20, 48)); s.Drag("clock", 300, 200); Same("dragged", s.Place("clock"), new PointF(300, 200));
            s.playing = false; pass(60); Same("it rests when paused", s.Pace, 0); Same("no trouble", g.Lost, false); Recent.All.Clear();
        }
    }
    static void Moving() {
        Same("on in Skylight", App.Moves("a = b\r\nanimations = on\r\n", false), true); Same("off in Skylight", App.Moves("animations = off\n", true), false);
        Same("as in Windows", App.Moves("# windows, on or off.\nanimations = windows\n", false), false); Same("no settings", App.Moves("", true), true);
    }
    public static int Run() { Songs(); Moving(); Words(); Colours(); Drawing(1920, 1080, 8); Drawing(1280, 1024, 5); if (failed == 0) Console.WriteLine("fine"); return failed; }
} }
'@) -ReferencedAssemblies System, System.Core, System.Drawing, System.Web.Extensions
[Lyr.Shapes]::Read((Join-Path $PSScriptRoot 'shapes.txt'))
exit [Lyr.Tests]::Run()
