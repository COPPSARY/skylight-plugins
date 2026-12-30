# The tests of the C# part. test_lyrics.py runs them. Opens no window and sends nothing.
$ErrorActionPreference = 'Stop'
$code = foreach ($part in 'gpu', 'spotify', 'songs', 'scene', 'window') { & (Join-Path $PSScriptRoot "$part.ps1") }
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
        Func<string, string> split = t => string.Join("|", Song.Split(t).Select(w => w.t).ToArray()); Same("Khmer words stay whole", split("\u1794\u17BE\u1798\u17B7\u1793\u1785\u1784\u17CB\u1798\u17BE\u179B"), "\u1794\u17BE\u1798\u17B7\u1793|\u1785\u1784\u17CB\u1798\u17BE\u179B");
        Same("said twice stays with its word", split("\u1795\u17D2\u1791\u17BD\u1793\u17D7").Contains("|"), false);
            foreach (var b in new[] { "\u1794\u1784 1", "\u179F\u1784\u17D2\u179F\u17B6\u179A 2", "\u178A\u17C6\u178E\u17BE\u179A 2", "\u178F\u17D2\u179A\u1787\u17B6\u1780\u17CB 2", "time 1", "remember 3", "the 1", "you're 1" }) Same("syllables of " + b, Spoken.Beats(b.Split(' ')[0]).ToString(), b.Split(' ')[1]);
        var slow = Enumerable.Range(0, 9).Select(i => new Line { at = i * 3000, text = "one two three four" }).ToArray(); Same("its own pace", Song.Pace(slow) > Song.Pace(slow.Select(l => new Line { at = l.at / 2, text = l.text }).ToArray()) * 1.9, true);
        Same("another Khmer song", Lyrics.Same("\u1794\u17B6\u1784", "\u1794\u17BE\u1784", ""), false); Same("the same one", Lyrics.Same("\u1794\u17B6\u1784 (Live)", "\u1794\u17B6\u1784 (live)", ""), true);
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
    static void Songs2() {
        var asked = new List<string>(); Func<string, string, object, object, Dictionary<string, object>> one = (title, album, id, no) => new Dictionary<string, object> { { "wrapperType", "track" }, { "kind", "song" }, { "trackName", title }, { "artistName", "Olica" }, { "collectionName", album }, { "collectionId", id }, { "artistId", 9 }, { "discNumber", 1 }, { "trackNumber", no }, {
            "trackCount", 3 } };
        Func<object[], object> all = r => new Dictionary<string, object> { { "results", r } }; var none = all(new object[0]);
        Func<string, object> ask = path => { asked.Add(path); return path.Contains("id=7") ? all(new object[] { new Dictionary<string, object> { { "wrapperType", "collection" } }, one("Two", "Sun", 7, 2), one("Smile (feat. Guest)", "Sun", 7, 1), one("Three", "Sun", 7, 3) }) : path.Contains("id=9") ? all(new object[] {
            one("Alone", "Alone - Single", 8, 1), one("Smile", "Sun", 7, 1), one("Smile (Live)", "Sun Live", 6, 1) }) : path.Contains("id=8") ? all(new object[] { one("Alone", "Alone - Single", 8, 1) }) : path.Contains("Alone") ? all(new object[] { one("Alone", "Alone - Single", 8, 1) }) : path.Contains("Olica") ? all(new object[] {
            one("Smile", "Best of", 5, 1), one("Smile (feat. Guest)", "Sun - EP", 7, 1) }) : none; };
        var a = Albums.Look("Smile", "Olica", "Sun (Deluxe)", "KH", ask); Same("the album in its order", a.name + ":" + string.Join("|", a.rows.Select(r => r.no + r.title).ToArray()), "Sun:1Smile (feat. Guest)|2Two|3Three"); Same("it is one", a.real, true);
        Same("which one plays", Scene.At(a, new Song { title = "Two", by = "Olica" }), 1); Same("with a guest", Scene.At(a, new Song { title = "Smile", by = "Olica" }), 0); Same("not in it", Scene.At(a, new Song { title = "Four", by = "Olica" }), -1);
        var b = Albums.Look("Alone", "Olica", "Alone", "KH", ask); Same("a song on its own has more by the singer, each once", b.real + string.Join("|", b.rows.Select(r => r.title).ToArray()), "FalseAlone|Smile"); Same("nobody knows it", Albums.Look("x", "Nobody", "", "KH", ask), null); Same("both shops were asked", asked.Any(p => p.Contains("country=KH") && p.Contains("Nobody")), true);
        Same("an album that only the list of the singer has", Albums.Look("Lost", "Olica", "Rain", "KH", p => p.Contains("entity=album") ? all(new object[] { new Dictionary<string, object> { { "wrapperType", "collection" }, { "collectionName", "Rain" }, { "artistName", "Olica" }, { "collectionId", 7 }, { "trackCount", 3 } } }) : ask(p)).name, "Rain");
        Albums.Name(a.rows, a.name, (to, what) => { Same("without the guest", what.Contains("feat"), false); return new object[] { new Dictionary<string, object> { { "spotify_track_ids", new object[] { "2dNVHgOx99fv4oSVF9GN1Y" } } }, new Dictionary<string, object> { { "spotify_track_ids", new object[0] } }, new Dictionary<string, object> { { "spotify_track_ids", new object[] {
            "../bad" } } } }; });
        Same("links", string.Join("|", a.rows.Select(r => r.id ?? "-").ToArray()), "2dNVHgOx99fv4oSVF9GN1Y|-|-");
        using (var g = new Gpu(IntPtr.Zero, 1280, 720)) {
            var s = new Scene(g); double now = 1000; Action<int> pass = n => { for (int i = 0; i < n; i++) { now += 60; s.Draw(now, 0); } }; var long_ = new Album { name = "Long", by = "Olica", real = true }; for (int i = 1; i < 21; i++) long_.rows.Add(new Row { title = "Song " + i, by = "Olica", no = i });
            s.song = new Song { title = "Song 19", by = "Olica", state = "none", list = long_ }; s.screens = 2; pass(30); Same("from the one that plays on", string.Join("|", s.Lines.Take(3).Select(r => r.title).ToArray()), "Song 19|Song 20|Song 1"); Same("other screen", s.hits.Any(h => h.id == "screen"), true);
            Same("far ones are not shown", s.hits.Any(h => h.id == "row:12"), false); s.Roll(10); pass(20); Same("until it is rolled", s.hits.Any(h => h.id == "row:12"), true); Same("the one that plays stays", s.hits.Any(h => h.id == "row:0"), true); s.Roll(99); pass(20); Same("the last", s.hits.Any(h => h.id == "row:19"), true);
            s.song.title = "Song 3"; pass(30); Same("the next song", s.Lines[0].title, "Song 3");
        }
    }
    static void Quick() {
        // Words that follow each other quickly must not make it jump.
        using (var g = new Gpu(IntPtr.Zero, 640, 360)) {
            var s = new Scene(g); var song = new Song { title = "a", by = "b" }; song.Give(new List<Line> { new Line { at = 0, text = "a b c d e f g h i j k l m n o p q r s t" }, new Line { at = 1500, text = "slow" }, new Line { at = 6000, text = "end" } }); s.song = song; s.Draw(1000, 0);
            Same("a word is in front when it is sung", s.Spot(1620) > 19.6 && s.Spot(1300) < 19, true); double was = s.Spot(-500), most = 0; for (double c = -500; c < 7000; c += 4) { double p = s.Spot(c); most = Math.Max(most, Math.Abs(p - was)); if (p < was - 1e-9) Same("never back", p, was); was = p; } Same("no jumps", most < .12, true);
        }
    }
    static void Moving() {
        Same("on in Skylight", App.Moves("a = b\r\nanimations = on\r\n", false), true); Same("off in Skylight", App.Moves("animations = off\n", true), false);
        Same("as in Windows", App.Moves("# windows, on or off.\nanimations = windows\n", false), false); Same("no settings", App.Moves("", true), true);
    }
    static void Glass() {
        var p = Pane.Skylight("a = b\r\ntheme = glass\r\ntheme_colour = #102030\r\ntheme_cover = 26\r\ntheme_blur = 7\r\ntheme_vivid = 999\r\n");
        Same("as in Skylight", p.cover + " " + p.blur + " " + p.vivid + " " + p.edge, "26 7 200 50"); Same("its colour", p.tint.Value.r + " " + p.tint.Value.b, 16 / 255f + " " + 48 / 255f);
        p = Pane.Skylight("theme = solid\ntheme_colour = #ff0000\ntheme_cover = 100\n"); Same("a plain one is glass here", p.cover + " " + p.tint.Value.r, "34 1"); Same("no settings", Pane.Skylight("").Same(new Pane()), true);
        Same("each kind is another", Pane.Of("clear").Same(Pane.Of("frosted")), false);
    }
    static string Asked(Row r) { string all = ""; Albums.Name(new List<Row> { r }, "", (to, what) => { all = System.Text.RegularExpressions.Regex.Match(what, "track_name\":\"([^\"]*)").Groups[1].Value + "|"; return null; }); return all; }
    static void Searches() {
        Func<string, string, string, object> one = (title, by, album) => new Dictionary<string, object> { { "kind", "song" }, { "wrapperType", "track" }, { "trackName", title }, { "artistName", by }, { "collectionName", album }, { "artworkUrl100", "https://a.mzstatic.com/1.jpg" } };
        var asked = new List<string>(); var rows = Search.Look("a & b", "KH", path => { asked.Add(path); return new Dictionary<string, object> { { "results", path.Contains("country=KH") ? new object[0] : new[] { one("Smile", "Olica", "Sun - Single"), one("smile", "Olica", "Best of"), one("Smile", "Guest", "Rain") } } }; });
        Same("each once, by any singer", string.Join("|", rows.Select(r => r.title + " " + r.by + " " + r.album).ToArray()), "Smile Olica Sun|Smile Guest Rain"); Same("in this country first", asked.Count + " " + asked[1].Contains("country=US&term=a%20%26%20b"), "2 True");
        int turn = 0; Search.Link(rows, (to, what) => { turn++; int n = turn == 1 ? 2 : 1; Same("which album", what.Contains(turn == 1 ? "\"Sun\"" : "release_name\":\"\""), true); var all = new object[n]; for (int i = 0; i < n; i++) all[i] = new Dictionary<string, object> { { "spotify_track_ids", turn == 1 && i == 0 ? new object[] { "2dNVHgOx99fv4oSVF9GN1Y" } : new object[0] } }; return all; });
        Same("a remix is asked for as one", Asked(new Row { title = "Smile (Remix) [feat. A]", by = "Olica", art = new Song() }) + Asked(new Row { title = "Smile (feat. A)", by = "Olica", art = new Song() }), "Smile (Remix) [feat. A]|Smile|");
        Same("links", turn + " " + rows[0].id + " " + rows[0].none + " " + rows[1].none, "2 2dNVHgOx99fv4oSVF9GN1Y False True"); Same("another singer", Lyrics.Sung("Olica & Guest", "guest") + " " + Lyrics.Sung("Olica", "Somebody"), "True False");
        using (var g = new Gpu(IntPtr.Zero, 1280, 720)) {
            var s = new Scene(g); double now = 1000; Action<int> pass = n => { for (int i = 0; i < n; i++) { now += 16; s.Draw(now, 0); } }; var list = new Album { name = "Long", by = "Olica", real = true }; for (int i = 1; i < 21; i++) list.rows.Add(new Row { title = "Song " + i, by = "Olica", no = i });
            s.song = new Song { title = "Song 1", by = "Olica", state = "none", list = list }; pass(90); Func<string, float> top = id => { var h = s.hits.LastOrDefault(x => x.id == id); return h == null ? -1 : h.at.Min(q => q.Y); };
            Same("the icon can be clicked", s.Under(s.hits.Last(h => h.id == "search").at.Average(q => q.X), s.hits.Last(h => h.id == "search").at.Average(q => q.Y)).id, "search");
            // The end gives a little, comes back, and never swings.
            s.Roll(99); pass(150); float rest = top("row:19"), least = rest; s.Roll(3); for (int i = 0; i < 20; i++) { pass(1); least = Math.Min(least, top("row:19")); } pass(150); Same("the end gives", rest - least > 4 && rest - least < 40, true); Same("and comes back", Math.Abs(top("row:19") - rest) < .1, true);
            s.Roll(-4); float was = top("row:19"); bool back = false; for (int i = 0; i < 60; i++) { pass(1); float y = top("row:19"); if (y < 0) break; if (y < was - .01) back = true; was = y; } Same("one way only", back, false); pass(150); Same("then it rests", s.Pace, 0);
            s.Searching = true; s.Results = rows; s.Query = "smile"; pass(90); Same("what was found", s.Lines.Count + " " + s.hits.Count(h => h.id.StartsWith("row:")) + " " + s.hits.Any(h => h.id == "field") + s.hits.Any(h => h.id == "search"), "2 2 TrueFalse");
            s.Searching = false; s.Results = null; pass(90); Same("and back", s.Lines[0].title, "Song 1");
        }
    }
    static void Coming() {
        using (var g = new Gpu(IntPtr.Zero, 1280, 720)) {
            var s = new Scene(g); double now = 1000; Action<int> pass = n => { for (int i = 0; i < n; i++) { now += 16; s.Draw(now, 0); } }; s.time = "10:28"; pass(90); double all = Lit(g); s.Here = false; pass(11); double part = g.Seen; pass(20);
            Same("it goes bit by bit", part > 0 && part < 1, true); Same("gone", s.Gone, true); Same("and nothing is left", Lit(g), 0.0); s.Here = true; now += 60000; pass(1); Same("not at once, however long it was away", g.Seen < .05, true);
            double was = 0; for (int i = 0; i < 80; i++) { pass(1); if (g.Seen < was) Same("only forward", g.Seen, was); was = g.Seen; } Same("all there", was, 1.0); Same("as before", Math.Abs(Lit(g) - all) < all * .1, true); pass(5); Same("then it rests", s.Pace, 0);
        }
    }
    static void Khmer() {
        float alone, both; Same("the font is there", Shapes.Khmer("\u1780"), true); Same("only for Khmer", Shapes.Khmer("abc"), false); Shapes.Word("ball", "\u1780", 0, out alone).Dispose(); Shapes.Word("ball", "\u1780\u17D2\u1780", 0, out both).Dispose();
        Same("a letter below another takes no room beside it", both < alone * 1.5, true);
    }
    // Answers as the tool of Spotify 1.3.14 gives them. Nothing is started.
    static void Tool() {
        Same("quotes", Spotify.Quoted("say \"hi\" \\"), "\"say \\\"hi\\\" \\\\\""); Same("plain", Spotify.Quoted("a b"), "\"a b\""); var asked = new List<string>(); string says = "{}"; Exception bad = null; bool runs = false, there = true; double now = 1000; string tool = "x"; bool? shown = null;
        var was = new { Spotify.Run, Spotify.Runs, Spotify.There, Spotify.Where, Spotify.Launch, Spotify.Clock };
        Spotify.Run = a => { asked.Add(string.Join("|", a)); if (bad != null) throw bad; return says; }; Spotify.Runs = () => runs; Spotify.There = () => there; Spotify.Where = () => tool; Spotify.Launch = s => shown = s; Spotify.Clock = () => now; Spotify.Reset();
        try {
            Action<string, Spotify.Is> look = (what, want) => { now += 500; Spotify.Look(); Same(what, Spotify.State, want); };
            there = false; look("no Spotify", Spotify.Is.Missing); there = true; look("closed", Spotify.Is.Closed); Same("it is not asked while it is closed", asked.Count, 0);
            Spotify.Open(false); Same("it is started small", shown, false); look("on its way", Spotify.Is.Opening); runs = true; bad = Spotify.Why("Spotify desktop client is not running"); look("its window is there first", Spotify.Is.Opening);
            bad = null; says = "{\"running\":true,\"logged_in\":false}"; look("the account comes a moment later", Spotify.Is.Opening); now += 9000; look("nobody is logged in", Spotify.Is.LoggedOut); says = "{\"running\":true,\"logged_in\":true}"; look("ready", Spotify.Is.Ready);
            int n = asked.Count; look("still", Spotify.Is.Ready); Same("it is not asked again while all is well", asked.Count, n); Spotify.Why("HTTP request failed"); look("but after trouble", Spotify.Is.Ready); Same("once", asked.Count, n + 1);
            runs = false; look("closed by the user", Spotify.Is.Closed); runs = true; tool = null; look("without the tool", Spotify.Is.Old); tool = "x"; Spotify.Reset(); bad = Spotify.Why("broken"); look("it may still start", Spotify.Is.Opening); now += 50000; look("a try", Spotify.Is.Opening); look("another", Spotify.Is.Old); bad = null; look("it came back", Spotify.Is.Ready);
            runs = false; Spotify.Open(true); now += 46000; look("it never came", Spotify.Is.Closed); runs = true;

            says = "{\"artists\":[],\"tracks\":[{\"uri\":\"spotify:track:3BbuUp95sJ1hUBP2bNLGjs\",\"name\":\"Time To Rise (feat. Master Kong Nay & Sophia Kao) - Nay U Remix\",\"artists\":[\"VannDa\",\"Sophia Kao\"],\"image\":\"spotify:image:ab67616d0000485183e0b5b38d72f3f73bd3e955\"},"
                + "{\"uri\":\"spotify:track:3MGmO9N4dl21ubKjSCSQ3A\",\"name\":\"Time To Rise (feat. Master Kong Nay)\",\"artists\":[\"VannDa\",\"Master Kong Nay\"],\"image\":\"bad\"},{\"uri\":\"spotify:episode:3MGmO9N4dl21ubKjSCSQ3A\",\"name\":\"x\"}]}";
            var rows = Spotify.Search(" --type x", 20); Same("never an option", asked.Last(), "search|type x|--type|track|--limit|20|--format|json"); Same("what was found", string.Join("|", rows.Select(r => r.by + " " + (r.picture ?? "-")).ToArray()), "VannDa, Sophia Kao https://i.scdn.co/image/ab67616d00001e0283e0b5b38d72f3f73bd3e955|VannDa, Master Kong Nay -");
            n = asked.Count; Same("nothing to look for", Spotify.Search("--", 20).Count + " " + (asked.Count - n), "0 0"); Same("not the remix", Spotify.Match("Time To Rise", "VannDa"), "3MGmO9N4dl21ubKjSCSQ3A"); Same("a name in other letters", Spotify.Match("Time To Rise", "\u179C\u178E\u17D2\u178E\u178A\u17B6"), "3MGmO9N4dl21ubKjSCSQ3A");
                Same("another song", Spotify.Match("Something else", "VannDa"), null);
            says = "{\"currently_playing\":{\"description\":\"National Treasures \u2014 Drake\",\"uri\":\"spotify:track:393OFJFZKIIv66JmJcNm9D\",\"context_description\":\"Nemzzz Mix\",\"is_playing\":false}}"; var p = Spotify.Now(); Same("what plays", p.id + p.from + p.on, "393OFJFZKIIv66JmJcNm9DNemzzz MixFalse"); says = "{}"; Same("nothing plays", Spotify.Now().id, null);
                Same("nothing comes", Spotify.Next().rows.Count, 0);
            says = "{\"currently_playing\":{\"uri\":\"spotify:track:393OFJFZKIIv66JmJcNm9D\"},\"next_tracks\":[{\"uri\":\"spotify:episode:6wt8cP0IS02qFL3dbU5V4S\",\"name\":\"Talk\",\"artist\":\"A\"},{\"uri\":\"spotify:track:6wt8cP0IS02qFL3dbU5V4S\",\"name\":\"Innit\",\"artist\":\"Nemzzz\"}]}"; var c = Spotify.Next();
                Same("steps count what is not a song too", c.id + c.rows.Count + c.rows[0].title + c.rows[0].no, "393OFJFZKIIv66JmJcNm9D1Innit2");
            says = "{\"entities\":[{\"uri\":\"spotify:track:6wt8cP0IS02qFL3dbU5V4S\",\"image_url\":\"https://i.scdn.co/image/ab67616d00004851f907de96b9a4fbc04accc0d5\"}]}"; Spotify.Pictures(c.rows); Same("its cover", c.rows[0].picture, "https://i.scdn.co/image/ab67616d00001e02f907de96b9a4fbc04accc0d5");
                Same("only from there", Spotify.Cover("https://example.com/image/ab67616d00004851f907de96b9a4fbc04accc0d5"), null);
            says = "broken"; string say = null; try { Spotify.Now(); } catch (Trouble e) { say = e.Message; } Same("an answer that makes no sense", say, "Spotify does not answer");
                foreach (var w in new[] { "RATE_LIMITED:Too fast", "Error: not logged in:Log in", "HTTP request failed:Spotify could not", "client is not running:Spotify is closed" }) Same("words for " + w, Spotify.Why(w.Split(':').First() == "Error" ? "not logged in" : w.Split(':')[0]).Message.StartsWith(w.Split(':').Last().Trim()), true);
        } finally { Spotify.Run = was.Run; Spotify.Runs = was.Runs; Spotify.There = was.There; Spotify.Where = was.Where; Spotify.Launch = was.Launch; Spotify.Clock = was.Clock; Spotify.Reset(); }
    }
    static void Tabs() {
        using (var g = new Gpu(IntPtr.Zero, 1280, 720)) {
            var s = new Scene(g); double now = 1000; Action<int> pass = n => { for (int i = 0; i < n; i++) { now += 60; s.Draw(now, 0); } }; Func<string, bool> can = id => { var h = s.hits.LastOrDefault(x => x.id == id); return h != null && s.Under(h.at.Average(q => q.X), h.at.Average(q => q.Y)).id == id && h.at.All(q => q.X >= 0 && q.X <= 1280 && q.Y >= 0 && q.Y <= 720); };
            foreach (var one in new[] { new { Is = Spotify.Is.Closed, button = true }, new { Is = Spotify.Is.Opening, button = false }, new { Is = Spotify.Is.LoggedOut, button = true }, new { Is = Spotify.Is.Ready, button = true }, new { Is = Spotify.Is.Missing, button = false } })
                foreach (var place in new[] { "left", "middle", "right" }) { s.look.place = place; s.Link = one.Is; pass(20); Same(one.Is + " " + place + " says what to do", can("idle") || can("connect"), true); Same(one.Is + " " + place + " has a button", can("connect"), one.button); }
            s.Link = Spotify.Is.Ready; s.Tab = 2; pass(30); Same("an empty list keeps its tabs", can("tab:0"), true);
            s.Tabbed = Enumerable.Range(1, 12).Select(i => new Row { title = "Song " + i, by = "Olica", no = i, art = new Song() }).ToList(); foreach (var place in new[] { "left", "middle", "right" }) { s.look.place = place; pass(30); for (int i = 0; i < 4; i++) Same(place + " tab " + i, can("tab:" + i), true); Same(place + " row", can("row:0"), true); }
            Same("no song on top in what was played", s.Lines[0].title, "Song 1"); s.song = new Song { title = "Now", by = "Olica", state = "none" }; s.Tab = 1; pass(30); Same("what comes next is below what plays", s.Lines[0].title + s.Lines[1].title, "NowSong 1"); Same("no card while something plays", s.hits.Any(h => h.id == "connect"), false);
            s.Searching = true; pass(30); Same("no tabs while searching", s.hits.Any(h => h.id.StartsWith("tab:")), false);
        }
    }
    static void Played() {
        var home = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "lyrics-test-" + Guid.NewGuid().ToString("N")); System.IO.Directory.CreateDirectory(home);
        try {
            Recent.All.Clear(); Recent.All.Add(new Song { title = "Old", by = "Olica", app = "Spotify.exe", coverKey = "ab" }); Plays.Load(home); Same("it starts with the last songs", Plays.Rows(false).Single().title + Plays.Rows(true).Count, "Old1"); Same("their covers stay", Plays.Uses("ab"), true);
            var a = new Song { title = "A", by = "Olica", app = "Spotify.exe", id = "x" }; Plays.Seen(a); Same("the last one first", Plays.Rows(false)[0].title, "A"); Same("only heard for a moment", Plays.Rows(true).Count, 1); Plays.Count(a); Plays.Count(a); a.Shift(-400); Plays.Shifted(a); Same("the most first", Plays.Rows(true)[0].title + Plays.Rows(true)[0].id, "Ax");
            string file = System.IO.Path.Combine(home, "plays.json"); for (int i = 0; i < 500 && Plays.Left > 0; i++) System.Threading.Thread.Sleep(10); Plays.Load(home); Same("kept in a file", Plays.Rows(true)[0].title + Plays.Rows(false).Count, "A2"); Same("so is how much sooner its words come", Plays.Shift(a), -400);
            a.Give(new List<Line> { new Line { at = 5000, text = "one two" } }); Same("sooner", a.lines[0].at + a.words[0].at, 9200.0); a.Shift(200); Same("later", a.lines[0].at, 5200.0);
            System.IO.File.WriteAllText(file, "{broken"); Plays.Load(home); Same("a broken file does not matter", Plays.Rows(false).Single().title, "Old");
        } finally { Recent.All.Clear(); System.IO.Directory.Delete(home, true); }
    }
    public static int Run() { Tool(); Tabs(); Played(); Glass(); Searches(); Coming(); Khmer(); Songs(); Songs2(); Quick(); Moving(); Words(); Colours(); Drawing(1920, 1080, 8); Drawing(1280, 1024, 5); if (failed == 0) Console.WriteLine("fine"); return failed; }
} }
'@) -ReferencedAssemblies System, System.Core, System.Drawing, System.Web.Extensions
[Lyr.Shapes]::Read((Join-Path $PSScriptRoot 'shapes.txt'))
exit [Lyr.Tests]::Run()
