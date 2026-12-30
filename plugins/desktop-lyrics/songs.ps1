# A song: its lyrics from lrclib.net, when each word is sung, the album it is from, and the colours of its cover. C#, like gpu.ps1.
@'
namespace Lyr {
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging;
using System.Globalization; using System.IO; using System.Linq; using System.Net; using System.Runtime.InteropServices; using System.Security.Cryptography; using System.Text;
using System.Text.RegularExpressions; using System.Threading; using System.Web.Script.Serialization;

// Times are in milliseconds. tight: no space before it, as in languages that write none.
public class Word { public string t; public int line, order; public double at, takes, beats; public bool tight; public double x, turn; }
public class Line { public double at; public string text; }

// One in the list. id is what Spotify calls it, if that is known.
// art has the cover of one that does not come from the album, and none is set when Spotify seems not to have it. file is a cover on this PC.
public class Row { public string title = "", by = "", id, picture, album, file; public bool none; public int no; public Song song, art; public Ani at = new Ani(0); public bool placed; }
// real: these are the songs of the album in their order, and not just more of the singer.
public class Album { public string name = "", by = ""; public bool real; public List<Row> rows = new List<Row>(); }

public class Song {
    public string title = "", by = "", app = "", state = ""; public double length; public Bitmap cover; public byte[] jpeg; public string coverKey = "";
    // What the app says about the album, and what was found for it.
    public string album = "", id; public int no; public Album list; readonly Row row = new Row();
    public Row Row { get { row.title = title; row.by = by; row.song = this; return row; } }
    public Col[] ink = Inks.None; public Word[] words = new Word[0]; public Line[] lines = new Line[0];
    // state is empty while it is looked up, then found, none or failed.
    public Ani card = new Ani(0, -120, 50, 0, 1); public double heard;
    public string Key { get { return title + "\n" + by; } }

    // How much later the words come than the lyrics say, in milliseconds, as the user set it.
    public int shift; List<Line> given;
    public void Give(List<Line> found) { given = found; Time(); }
    public void Shift(int to) { if (to == shift) return; shift = to; if (given != null) Time(); }
    void Time() {
        lines = given.OrderBy(l => l.at).Select(l => new Line { at = l.at + shift, text = l.text }).ToArray(); var all = new List<Word>(); double pace = Pace(lines);
        int order = 0;
        for (int i = 0; i < lines.Length; i++) {
            var mine = Split(lines[i].text); if (mine.Count == 0) continue;
            double sum = mine.Sum(w => w.beats), room = i + 1 < lines.Length ? lines[i + 1].at - lines[i].at : sum * pace * 1.1;
            // Only the start of a line is known. Its words fill it, unless it is much longer than the other lines of the song let one expect. Then the rest is a pause.
            double all_ = Math.Min(room, Math.Max(400, sum * pace * 1.1)), at = lines[i].at;
            foreach (var w in mine) { w.line = i; w.order = order; w.at = at; w.takes = w.beats / sum * all_; at += w.takes; all.Add(w); }
            order++;
        }
        for (int i = 0; i < all.Count; i++) { all[i].x = (i % 2 == 1 ? 1 : -1) * (125 + i * 53 % 5 * 14); all[i].turn = (i * 37 % 7 - 3) * .011; }
        words = all.ToArray();
    }
    public int LineAt(double clock) { int n = -1; while (n + 1 < lines.Length && lines[n + 1].at <= clock) n++; return n; }

    // How long a syllable takes in the slower lines of this song, in milliseconds. This and the numbers in Split are what came closest in some 7000 places of real songs, Khmer and English:
    // two lines were made one, and the start of the second was guessed.
    public static double Pace(Line[] lines) {
        var each = new List<double>(); for (int i = 0; i + 1 < lines.Length; i++) { double beats = Split(lines[i].text).Sum(w => w.beats), room = lines[i + 1].at - lines[i].at; if (beats > 0 && room > 200) each.Add(room / beats); }
        if (each.Count == 0) return 300; each.Sort(); return Math.Max(110, Math.Min(700, each[(int)(each.Count * .9)]));
    }

    // Words of a line, and how long each is sung compared with the others. Languages without spaces are cut where their words end.
    public static List<Word> Split(string text) {
        var all = new List<Word>();
        foreach (var piece in Regex.Split(text, "[\\s\u200b]+")) {
            if (piece.Length == 0) continue; if (!piece.Any(Spoken.Close)) { all.Add(new Word { t = piece, beats = Spoken.Beats(piece) + .6 }); continue; }
            int a = 0; foreach (int b in Spoken.Cuts(piece)) { all.Add(new Word { t = piece.Substring(a, b - a), tight = a > 0, beats = Spoken.Beats(piece.Substring(a, b - a)) }); a = b; }
            // A breath where the writer left a space.
            all[all.Count - 1].beats += 1.3;
        }
        return all;
    }
}

// Where words end in languages that write no spaces, which Windows has a dictionary for, and how many syllables they have.
public static class Spoken {
    [DllImport("icu", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr ubrk_open(int kind, [MarshalAs(UnmanagedType.LPStr)] string language, IntPtr text, int length, ref int trouble);
    [DllImport("icu", CallingConvention = CallingConvention.Cdecl)] static extern int ubrk_next(IntPtr b);
    [DllImport("icu", CallingConvention = CallingConvention.Cdecl)] static extern void ubrk_close(IntPtr b);
    static bool Khmer(char c) { return c >= 0x1780 && c <= 0x17D3; }
    static bool Wide(char c) { return c >= 0x2E80 && c <= 0x9FFF; }
    // Thai, Lao, Burmese and Khmer, and then Chinese and Japanese.
    public static bool Close(char c) { return c >= 0x0E00 && c <= 0x109F || c >= 0x1780 && c <= 0x17FF || Wide(c); }

    // The ends of the words, or nothing on a Windows that is too old to know.
    static List<int> Ends(string t) {
        var all = new List<int>(); var text = Marshal.StringToHGlobalUni(t);
        try { int trouble = 0, n; var b = ubrk_open(1, "km", text, t.Length, ref trouble); if (trouble > 0 || b == IntPtr.Zero) return all; try { while ((n = ubrk_next(b)) >= 0) all.Add(n); } finally { ubrk_close(b); } }
        catch (DllNotFoundException) { } catch (EntryPointNotFoundException) { } finally { Marshal.FreeHGlobal(text); } return all;
    }
    // Where letters may be parted, without a dictionary.
    static List<int> Letters(string t) {
        return StringInfo.ParseCombiningCharacters(t).Where(i => i > 0 && t[i - 1] != '\u17D2' && !(t[i - 1] >= '\u0E40' && t[i - 1] <= '\u0E44') && (char.IsLetterOrDigit(t[i]) || char.IsHighSurrogate(t[i])) && t[i] != '\u17D7' && t[i] != '\u0E46').Concat(new[] { t.Length }).ToList();
    }
    // Words of one syllable go together with the next, as each alone would be gone before it is read.
    public static List<int> Cuts(string t) {
        var may = Letters(t); var ends = Ends(t).Where(may.Contains).ToList(); bool known = ends.Count > 0; if (!known) ends = may; var all = new List<int>(); int from = 0;
        for (int i = 0; i < ends.Count; i++) { double now = Beats(t.Substring(from, ends[i] - from)), more = i + 1 < ends.Count ? Beats(t.Substring(ends[i], ends[i + 1] - ends[i])) : 0; if (more > 0 && (now < 2 || more < 2 && now + more <= 3 && Rest(t, ends, i + 1) < 2) && now + more <= 4) continue; all.Add(ends[i]); from = ends[i]; }
        if (all.Count == 0 || all[all.Count - 1] != t.Length) all.Add(t.Length); return all;
    }
    static double Rest(string t, List<int> ends, int i) { return Beats(t.Substring(ends[i - 1])); }

    // About how many syllables. It only has to be right compared with other words of the song.
    public static double Beats(string t) {
        double n = 0; bool open = false, vowel = false; int thai = 0;
        for (int i = 0; i < t.Length; i++) {
            char c = t[i];
            if (c >= 0x1780 && c <= 0x17B3) {
                // One letter with all that hangs on it. A bare one after another only closes that syllable, and one with the sign of silence is not said.
                int e = i + 1; bool bare = c <= 0x17A2, silent = false; while (e < t.Length && (t[e] == 0x17D2 && e + 1 < t.Length || t[e] >= 0x17B4 && t[e] <= 0x17D1 || t[e] == 0x17D3 || t[e] == 0x17DD)) { if (t[e] == 0x17CD) silent = true; if (t[e] == 0x17D2) { bare = false; e++; } else if (t[e] <= 0x17C8) bare = false; e++; }
                if (!silent) { if (bare && open) open = false; else { n++; open = true; } } i = e - 1; vowel = false;
            }
            // Said twice.
            else if (c == 0x17D7) { n *= 2; open = false; }
            else if (Wide(c)) { if (char.IsLetter(c)) n++; }
            else if (c >= 0x0E00 && c <= 0x109F) { if (char.IsLetter(c)) thai++; }
            else { bool v = "aeiouy\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef\u00f2\u00f3\u00f4\u00f5\u00f6\u00f9\u00fa\u00fb\u00fc".IndexOf(char.ToLowerInvariant(c)) >= 0; if (v && !vowel) n++; else if (!v && char.IsLetter(c) && c >= 0x0370) n += .45; vowel = v; open = false; }
        }
        // An e at the end is mostly silent, as in time.
        if (n > 1 && Regex.IsMatch(t, "[b-df-hj-km-np-tv-z]e[^\\p{L}]*$", RegexOptions.IgnoreCase)) n--; n += thai / 2.6; return n > 0 ? n : t.Any(char.IsLetterOrDigit) ? 1 : .3;
    }
}

// A value on its way: slow, fast, slow.
public class Ani {
    public static double Now; public static bool Calm; double[] from, to; double start, takes;
    public Ani(params double[] v) { from = to = v; }
    public static double Ease(double x) { return x <= 0 ? 0 : x >= 1 ? 1 : x < .5 ? 4 * x * x * x : 1 - 4 * Math.Pow(1 - x, 3); }
    public Ani To(double takes, params double[] v) { if (v.SequenceEqual(to)) return this; from = All(); to = v; start = Now; this.takes = Calm ? 1 : takes; return this; }
    public Ani Set(params double[] v) { from = to = v; return this; }
    // Whether anything that was asked for since it was set to false still moves.
    public static bool Moving;
    double Done { get { if (from == to) return 1; double x = (Now - start) / takes; if (x < 1) Moving = true; else from = to; return Ease(x); } }
    public double this[int i] { get { double x = Done; return from[i] + (to[i] - from[i]) * x; } }
    public double[] All() { var r = new double[to.Length]; for (int i = 0; i < r.Length; i++) r[i] = this[i]; return r; }
}

public static class Lyrics {
    const string Host = "https://lrclib.net";
    // Seconds a copy may differ in length. More, and the lines would come at the wrong time.
    const double Apart = 5;
    // Another version of a song has its own timing.
    static readonly string[] Versions = { "live", "remix", "acoustic", "instrumental", "karaoke", "sped", "slowed", "cover" };
    static readonly Dictionary<string, List<Line>> had = new Dictionary<string, List<Line>>();

    public static void Find(Song s) {
        string key = s.Key + "\n" + Math.Round(s.length); List<Line> known; s.state = "";
        lock (had) if (had.TryGetValue(key, out known)) { s.Give(known); s.state = known.Count > 0 ? "found" : "none"; return; }
        string title = s.title, by = s.by; double length = s.length;
        var work = new Thread(() => {
            try {
                var found = Look(title, by, length, Ask) ?? new List<Line>();
                lock (had) { if (had.Count > 40) had.Clear(); had[key] = found; }
                s.Give(found); s.state = found.Count > 0 ? "found" : "none";
            } catch (Exception) { s.state = "failed"; }
        });
        work.IsBackground = true; work.Start();
    }
    public static List<Line> Look(string title, string by, double length, Func<string, object> ask) {
        var same = Timed(ask("/api/get?track_name=" + Uri.EscapeDataString(title) + "&artist_name=" + Uri.EscapeDataString(by) + "&duration=" + Math.Round(length)) as Dictionary<string, object>);
        if (same != null) return same;
        // That needs the very same names and length. Many songs were added from a video, with a longer title and a few seconds more.
        string who = Names(by).FirstOrDefault(), name = Name(title, by); if (name == null || who == null) return null;
        var many = ask("/api/search?q=" + Uri.EscapeDataString(name + " " + who)) as object[];
        var one = many == null ? null : Pick(many, title, by, length); if (one != null || !name.Any(Spoken.Close)) return one;
        // The singer may be written in other letters there.
        many = ask("/api/search?q=" + Uri.EscapeDataString(name)) as object[]; return many == null ? null : Pick(many, title, by, length);
    }
    static object Ask(string path) { return Ask(Host + path, null); }
    public static object Ask(string address, string send) {
        ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
        var ask = (HttpWebRequest)WebRequest.Create(address); ask.UserAgent = "Skylight desktop lyrics"; ask.Timeout = ask.ReadWriteTimeout = 12000; ask.AutomaticDecompression = DecompressionMethods.GZip;
        try {
            if (send != null) { var all = Encoding.UTF8.GetBytes(send); ask.Method = "POST"; ask.ContentType = "application/json"; ask.ContentLength = all.Length; using (var to = ask.GetRequestStream()) to.Write(all, 0, all.Length); }
            using (var answer = ask.GetResponse()) using (var from = new StreamReader(answer.GetResponseStream(), Encoding.UTF8)) {
                var text = new StringBuilder(); var part = new char[8192]; int n;
                while ((n = from.Read(part, 0, part.Length)) > 0) { text.Append(part, 0, n); if (text.Length > 3000000) return null; }
                return new JavaScriptSerializer { MaxJsonLength = 4000000 }.DeserializeObject(text.ToString());
            }
        } catch (WebException e) { var r = e.Response as HttpWebResponse; if (r != null && r.StatusCode == HttpStatusCode.NotFound) { r.Close(); return null; } throw; }
    }
    public static string Text(Dictionary<string, object> v, string name) { object o; return v != null && v.TryGetValue(name, out o) ? o as string : null; }
    static List<Line> Timed(Dictionary<string, object> song) { var text = Text(song, "syncedLyrics"); if (text == null) return null; var lines = Parse(text); return lines.Any(l => l.text.Length > 0) ? lines : null; }

    // The lyrics of the same song that is closest in length.
    public static List<Line> Pick(object[] found, string title, string by, double length) {
        var first = Name(title, by); if (first == null) return null;
        var ours = Bare(first); var singers = Names(by).Select(Bare).Where(n => n.Length > 0).ToList(); var fits = new List<KeyValuePair<double, Dictionary<string, object>>>();
        foreach (var one in found.OfType<Dictionary<string, object>>()) {
            string name = Text(one, "trackName"), who = Text(one, "artistName"); object d; if (name == null || who == null || !one.TryGetValue("duration", out d) || d == null) continue;
            double apart = Math.Abs(Convert.ToDouble(d, CultureInfo.InvariantCulture) - length);
            // The singer is sometimes only in the title.
            if (apart <= Apart && Pieces(name).Any(p => Bare(p) == ours) && (singers.Any(s => Bare(who).Contains(s) || Bare(name).Contains(s)) || apart <= 2 && ours.Any(Spoken.Close) && who.Any(Spoken.Close) != by.Any(Spoken.Close)) && Version(name) == Version(title)) fits.Add(new KeyValuePair<double, Dictionary<string, object>>(apart, one));
        }
        return fits.OrderBy(f => f.Key).Select(f => Timed(f.Value)).FirstOrDefault(l => l != null);
    }
    // Whether two titles are the same song.
    public static bool Same(string a, string b, string by) { var x = Name(a, by); var y = Name(b, by); return x != null && y != null && Bare(x) == Bare(y) && Version(a) == Version(b); }
    // Whether one of the singers is the same.
    public static bool Sung(string a, string b) { var y = Names(b).Select(Bare).Where(n => n.Length > 0).ToList(); return Names(a).Select(Bare).Any(n => n.Length > 0 && y.Any(o => o.Contains(n) || n.Contains(o))); }
    public static string Version(string title) { var words = Regex.Split(title.ToLowerInvariant(), "[^\\p{L}\\p{N}]+"); return string.Join(" ", Versions.Where(v => words.Contains(v)).ToArray()); }
    // The parts of a title such as Singer - Song (feat. Guest) [Official Video].
    public static List<string> Pieces(string title) {
        return Regex.Split(title, "[()\\[\\]|\"]| - ").Select(p => Regex.Replace(p, "( feat| ft\\.| ft ).*$", "", RegexOptions.IgnoreCase | RegexOptions.Singleline).Trim()).Where(p => Bare(p).Length > 0).ToList();
    }
    // The channel of a video is often called OlicaVEVO or Olica - Topic.
    public static List<string> Names(string by) { return Regex.Replace(by, "( - Topic|VEVO| Official)$", "", RegexOptions.IgnoreCase).Split(',', '&', ';').Select(n => n.Trim()).Where(n => n.Length > 0).ToList(); }
    // The part of the title that is the song. In that of a video the singer is often first.
    public static string Name(string title, string by) { var all = Pieces(title); var who = Names(by).Select(Bare).ToList(); return all.FirstOrDefault(p => !who.Contains(Bare(p))) ?? all.FirstOrDefault(); }
    // Only what counts when comparing: no spaces, signs or capitals.
    // The vowels of Khmer and its neighbours are signs, but without them it would be another word.
    public static string Bare(string s) { return new string(s.Where(c => char.IsLetterOrDigit(c) || c >= 0x0E00 && c <= 0x109F && char.IsLetter(c) == false && !char.IsPunctuation(c) || c >= 0x17B6 && c <= 0x17D3).Select(char.ToLowerInvariant).ToArray()); }
    // Reads [mm:ss.xx] text, including several stamps on one line.
    public static List<Line> Parse(string text) {
        var lines = new List<Line>();
        foreach (var one in text.Split('\n')) {
            var rest = one.Trim(); var stamps = new List<double>(); Match m;
            while ((m = Regex.Match(rest, "^\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]\\s*")).Success) { stamps.Add((double.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture) * 60 + double.Parse(m.Groups[2].Value, CultureInfo.InvariantCulture)) * 1000); rest = rest.Substring(m.Length); }
            foreach (var at in stamps) lines.Add(new Line { at = at, text = rest });
        }
        return lines.OrderBy(l => l.at).ToList();
    }
}

// The songs of the album, from the public list of Apple's shop, and what Spotify calls them, from ListenBrainz.
public static class Albums {
    public const string Shop = "https://itunes.apple.com"; const string Links = "https://labs.api.listenbrainz.org/spotify-id-from-metadata/json";
    static readonly Dictionary<string, Album> had = new Dictionary<string, Album>();

    public static void Find(Song s) {
        string title = s.title, by = s.by, album = s.album, key = album.Length > 0 ? "a\n" + album + "\n" + by : "s\n" + s.Key; Album known; lock (had) if (had.TryGetValue(key, out known)) { s.list = known; return; }
        bool links = s.app.IndexOf("spotify", StringComparison.OrdinalIgnoreCase) >= 0 && Spotify.State == Spotify.Is.Old; string here; try { here = RegionInfo.CurrentRegion.TwoLetterISORegionName; } catch (ArgumentException) { here = "US"; }
        var work = new Thread(() => {
            try {
                var found = Look(title, by, album, here, path => Lyrics.Ask(Shop + path, null)); lock (had) { if (had.Count > 40) had.Clear(); had[key] = found; }
                s.list = found; if (found != null && links) Name(found.rows, found.real ? found.name : "", (to, what) => Lyrics.Ask(to, what));
            } catch (Exception) { }
        });
        work.IsBackground = true; work.Start();
    }
    public static List<Dictionary<string, object>> Results(object said) { var all = said as Dictionary<string, object>; object r; return all == null || !all.TryGetValue("results", out r) || !(r is object[]) ? new List<Dictionary<string, object>>() : ((object[])r).OfType<Dictionary<string, object>>().ToList(); }
    static int Number(Dictionary<string, object> v, string name) { object o; return v.TryGetValue(name, out o) && o is int ? (int)o : 0; }
    static string Id(Dictionary<string, object> v, string name) { object o; return v.TryGetValue(name, out o) && (o is int || o is long) ? Convert.ToString(o, CultureInfo.InvariantCulture) : null; }
    // Apple adds what kind it is, and others which edition.
    static string Short(string album) { return Lyrics.Bare(Regex.Replace(Regex.Replace(album ?? "", " - (Single|EP)$", ""), "[(\\[].*$", "")); }

    public static Album Look(string title, string by, string album, string here, Func<string, object> ask) {
        var who = Lyrics.Names(by); var name = Lyrics.Name(title, by); if (who.Count == 0 || name == null) return null; var singers = who.Select(Lyrics.Bare).Where(n => n.Length > 0).ToList();
        string singer = null, there = "US"; Dictionary<string, object> its = null;
        foreach (var shop in new[] { "US", here }.Distinct()) {
            Func<string, List<Dictionary<string, object>>> search = word => Results(ask("/search?media=music&entity=song&limit=50&country=" + shop + "&term=" + Uri.EscapeDataString(word + " " + who[0]))).Where(h => { var a = Lyrics.Bare(Lyrics.Text(h, "artistName") ?? ""); return singers.Any(a.Contains) && Id(h, "collectionId") != null; }).ToList();
            Func<List<Dictionary<string, object>>, Dictionary<string, object>> most = l => l.OrderByDescending(h => Math.Min(30, Number(h, "trackCount"))).FirstOrDefault(), named = l => most(l.Where(h => Short(Lyrics.Text(h, "collectionName")) == Short(album)).ToList());
            Func<List<Dictionary<string, object>>, string> sings = l => l.Where(h => Lyrics.Bare(Lyrics.Text(h, "artistName") ?? "") == singers[0]).Select(h => Id(h, "artistId")).FirstOrDefault(a => a != null);
            // By the name of the album, by that of the song, and then in all that the singer has made.
            Dictionary<string, object> ours = null; string whose = null;
            if (album.Length > 0) { var hits = search(album); ours = named(hits); whose = sings(hits); }
            if (ours == null) {
                var hits = album == name ? new List<Dictionary<string, object>>() : search(name); if (album.Length > 0) ours = named(hits); whose = whose ?? sings(hits);
                if (ours == null && album.Length > 0 && whose != null) ours = named(Results(ask("/lookup?entity=album&limit=200&country=" + shop + "&id=" + whose)).Where(h => Lyrics.Text(h, "wrapperType") == "collection").ToList());
                // Of several with the song, the one with the most songs is the album, and the others are singles.
                if (ours == null) ours = most(hits.Where(h => Lyrics.Same(Lyrics.Text(h, "trackName") ?? "", title, by)).ToList());
            }
            if (singer == null && (whose ?? (ours == null ? null : Id(ours, "artistId"))) != null) { singer = whose ?? Id(ours, "artistId"); there = shop; its = ours; }
            if (ours == null) continue; var all = Rows(ask("/lookup?entity=song&limit=200&country=" + shop + "&id=" + Id(ours, "collectionId")), true);
            if (all.Count > 1) return new Album { name = Regex.Replace(Lyrics.Text(ours, "collectionName") ?? "", " - (Single|EP)$", ""), by = Lyrics.Text(ours, "collectionArtistName") ?? Lyrics.Text(ours, "artistName"), real = true, rows = all };
        }
        // A song on its own, or one that is not there. What else the singer has made is more use than a list of one.
        if (singer == null) return null; var more = Rows(ask("/lookup?entity=song&limit=30&country=" + there + "&id=" + singer), false);
        return more.Count > 1 ? new Album { name = its == null ? who[0] : Lyrics.Text(its, "artistName"), by = "More songs", rows = more } : null;
    }
    static List<Row> Rows(object said, bool ordered) {
        var songs = Results(said).Where(r => Lyrics.Text(r, "wrapperType") == "track" && Lyrics.Text(r, "trackName") != null && Lyrics.Text(r, "kind") == "song"); if (ordered) songs = songs.OrderBy(r => Number(r, "discNumber")).ThenBy(r => Number(r, "trackNumber"));
        var had = new HashSet<string>(); var all = new List<Row>(); foreach (var r in songs) if (ordered || had.Add(Lyrics.Bare(Lyrics.Pieces(Lyrics.Text(r, "trackName")).FirstOrDefault() ?? ""))) all.Add(new Row { title = Lyrics.Text(r, "trackName"), by = Lyrics.Text(r, "artistName") ?? "", no = all.Count + 1 }); return all;
    }
    public static void Name(List<Row> rows, string album, Func<string, string, object> ask) {
        var want = rows.Where(r => r.id == null).Take(60).ToList(); if (want.Count == 0) return;
        var said = ask(Links, new JavaScriptSerializer().Serialize(want.Select(r => new { artist_name = Lyrics.Names(r.by).FirstOrDefault() ?? r.by, release_name = r.album ?? album, track_name = r.art != null && Lyrics.Version(r.title).Length > 0 ? r.title : Lyrics.Pieces(r.title).FirstOrDefault() ?? r.title }))) as object[];
        if (said == null || said.Length != want.Count) return;
        for (int i = 0; i < said.Length; i++) { object ids; var one = said[i] as Dictionary<string, object>; if (one == null || !one.TryGetValue("spotify_track_ids", out ids)) continue; var first = ids is object[] ? ((object[])ids).OfType<string>().FirstOrDefault() : null; if (first != null && Regex.IsMatch(first, "^[A-Za-z0-9]{22}$")) want[i].id = first; }
    }
}

// Songs by what the user types: from Spotify if it is open, or else from the same shop.
public static class Search {
    // state is what to say while there is nothing to pick. covers goes up with each cover that came.
    public class Answer { public string text, state = ""; public List<Row> rows; public volatile int covers; }
    public static volatile Answer Now; static int turn;
    public static void For(string text) {
        int mine = Interlocked.Increment(ref turn); text = text.Trim(); Now = null; if (text.Length == 0) return; string here; try { here = RegionInfo.CurrentRegion.TwoLetterISORegionName; } catch (ArgumentException) { here = "US"; }
        var work = new Thread(() => {
            // Not for each letter, only when the typing rests.
            Thread.Sleep(300); if (mine != turn) return; var a = new Answer { text = text };
            if (Spotify.State == Spotify.Is.Ready) try { a.rows = Spotify.Search(text, 20); } catch (Trouble) { a.rows = null; }
            if (mine != turn) return; if (a.rows == null || a.rows.Count == 0) try { a.rows = Look(text, here, path => Lyrics.Ask(Albums.Shop + path, null)); if (a.rows.Count == 0) a.state = "Nothing found"; } catch (Exception) { a.state = "No answer. Is this PC online?"; }
            if (mine != turn) return; Now = a; if (a.rows == null || a.rows.Count == 0) return;
            if (Spotify.State == Spotify.Is.Old) ThreadPool.QueueUserWorkItem(o => { try { Link(a.rows, (to, what) => Lyrics.Ask(to, what)); a.covers++; } catch (Exception) { } });
            Covers(a.rows, () => mine != turn, () => a.covers++);
        });
        work.IsBackground = true; work.Start();
    }
    // The covers of a list, one after the other, until it is not wanted any more.
    public static void Covers(List<Row> rows, Func<bool> over, Action came) {
        foreach (var r in rows) { if (over()) return; if (r.art == null || r.art.cover != null) continue; try { var b = r.file != null ? Tiny(File.ReadAllBytes(r.file)) : r.picture != null ? Picture(r.picture) : null; if (b != null) { r.art.coverKey = r.file ?? r.picture; r.art.cover = b; came(); } } catch (Exception) { } }
    }
    static Bitmap Tiny(byte[] all) { using (var from = new MemoryStream(all)) using (var b = new Bitmap(from)) { double k = Math.Min(1, 160.0 / Math.Max(b.Width, b.Height)); return new Bitmap(b, Math.Max(1, (int)(b.Width * k)), Math.Max(1, (int)(b.Height * k))); } }
    // On the very album first, and then on any.
    public static void Link(List<Row> rows, Func<string, string, object> ask) { Albums.Name(rows, "", ask); foreach (var r in rows) r.album = null; Albums.Name(rows, "", ask); foreach (var r in rows) r.none = r.id == null; }
    public static List<Row> Look(string text, string here, Func<string, object> ask) {
        foreach (var shop in new[] { here, "US" }.Distinct()) { var all = Rows(ask("/search?media=music&entity=song&limit=30&country=" + shop + "&term=" + Uri.EscapeDataString(text))); if (all.Count > 0) return all; } return new List<Row>();
    }
    static List<Row> Rows(object said) {
        var all = new List<Row>(); var had = new HashSet<string>();
        foreach (var r in Albums.Results(said)) {
            string title = Lyrics.Text(r, "trackName"), by = Lyrics.Text(r, "artistName") ?? ""; if (title == null || Lyrics.Text(r, "kind") != "song" || !had.Add(Lyrics.Bare(title) + "\n" + Lyrics.Bare(by))) continue;
            all.Add(new Row { title = title, by = by, picture = Lyrics.Text(r, "artworkUrl100"), album = Regex.Replace(Lyrics.Text(r, "collectionName") ?? "", " - (Single|EP)$", ""), art = new Song { title = title, by = by } }); if (all.Count == 20) break;
        }
        return all;
    }
    static Bitmap Picture(string address) {
        Uri at; if (!Uri.TryCreate(address, UriKind.Absolute, out at) || at.Scheme != "https" || !at.Host.EndsWith(".mzstatic.com") && at.Host != "i.scdn.co") return null;
        var ask = (HttpWebRequest)WebRequest.Create(at); ask.UserAgent = "Skylight desktop lyrics"; ask.Timeout = ask.ReadWriteTimeout = 8000;
        using (var answer = ask.GetResponse()) using (var from = answer.GetResponseStream()) using (var all = new MemoryStream()) {
            var part = new byte[8192]; int n; while ((n = from.Read(part, 0, part.Length)) > 0) { all.Write(part, 0, n); if (all.Length > 500000) return null; }
            return Tiny(all.ToArray());
        }
    }
}

public static class Inks {
    public static readonly Col[] None = { Col.Hex(0xC9D4EA), Col.Hex(0x7F96D8), Col.Hex(0xEEF2FF) };
    static Col Hsl(double h, double s, double l) {
        Func<double, double> f = n => { double k = (n + h * 12) % 12, a = s * Math.Min(l, 1 - l); return l - a * Math.Max(-1, Math.Min(Math.Min(k - 3, 9 - k), 1)); };
        return new Col(f(0), f(8), f(4));
    }
    // Three bright colours of a cover: the one there is most of, and two that differ from it.
    public static Col[] Of(Bitmap cover) {
        const int N = 36; var much = new double[N]; var S = new double[N]; var L = new double[N]; double all = 0;
        using (var small = new Bitmap(40, 40, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(small)) { g.InterpolationMode = InterpolationMode.HighQualityBilinear; g.DrawImage(cover, 0, 0, 40, 40); }
            for (int i = 0; i < 1600; i++) {
                var c = small.GetPixel(i % 40, i / 40); double s = c.GetSaturation(), l = c.GetBrightness(), chroma = s * (1 - Math.Abs(2 * l - 1)); if (chroma < .1) continue;
                int at = (int)(c.GetHue() / 360 * N) % N; much[at] += chroma * chroma; S[at] += s * chroma * chroma; L[at] += l * chroma * chroma; all += chroma;
            }
        }
        if (all < 20) return None;
        var soft = new double[N]; for (int i = 0; i < N; i++) soft[i] = much[i] + .6 * (much[(i + 1) % N] + much[(i + N - 1) % N]);
        Func<int, int, int> away = (a, b) => { int d = Math.Abs(a - b); return Math.Min(d, N - d); };
        int one = Enumerable.Range(0, N).OrderByDescending(i => soft[i]).First();
        int two = Enumerable.Range(0, N).Where(i => away(i, one) >= 4).OrderByDescending(i => soft[i]).First(); if (soft[two] < soft[one] * .03) two = (one + N - 6) % N;
        int three = Enumerable.Range(0, N).Where(i => away(i, one) >= 3 && away(i, two) >= 3).OrderByDescending(i => soft[i]).First(); if (soft[three] < soft[one] * .03) three = (one + 3) % N;
        Func<int, double, double, double, Col> make = (i, s, lo, hi) => Hsl((i + .5) / N, Math.Max(s, much[i] > 0 ? S[i] / much[i] : s), Math.Max(lo, Math.Min(hi, much[i] > 0 ? L[i] / much[i] : lo)));
        // Blue and red look darker than yellow, so they are made lighter until they are as bright.
        Func<Col, double, Col> bright = (c, least) => { while (.3 * c.r + .59 * c.g + .11 * c.b < least) c = Col.Mix(c, new Col(1, 1, 1), .06); return c; };
        return new[] { bright(make(one, .95, .68, .76), .66), bright(make(two, .92, .58, .66), .4), bright(make(three, .92, .66, .78), .55) };
    }
}

// What was played last, in a file on this PC.
public static class Recent {
    public const int Most = 8; public static List<Song> All = new List<Song>(); static string home;
    public static string Hash(byte[] data) { using (var h = SHA1.Create()) return BitConverter.ToString(h.ComputeHash(data)).Replace("-", "").Substring(0, 20).ToLowerInvariant(); }
    public static void Load(string folder) {
        home = folder; All.Clear();
        try {
            foreach (var one in ((object[])new JavaScriptSerializer().DeserializeObject(File.ReadAllText(Path.Combine(home, "recent.json"), Encoding.UTF8))).Cast<Dictionary<string, object>>().Take(Most)) {
                var s = new Song { title = (string)one["title"], by = (string)one["by"], app = (string)one["app"], coverKey = Regex.Replace((string)one["cover"], "[^a-z0-9]", ""), album = Lyrics.Text(one, "album") ?? "", id = Lyrics.Text(one, "id"), length = Convert.ToDouble(one["length"]) };
                if (s.coverKey.Length > 0) try { using (var b = new Bitmap(Path.Combine(home, "covers", s.coverKey + ".jpg"))) s.cover = new Bitmap(b); s.ink = Inks.Of(s.cover); } catch (ArgumentException) { }
                All.Add(s);
            }
        } catch (Exception) { }
    }
    static readonly object disk = new object();
    // On another thread, as a disk can be slow.
    public static void Save() { var all = All.Select(s => new Song { title = s.title, by = s.by, app = s.app, album = s.album, id = s.id, coverKey = s.coverKey, jpeg = s.jpeg, length = s.length }).ToList(); ThreadPool.QueueUserWorkItem(o => { lock (disk) Save(all); }); }
    static void Save(List<Song> All) {
        try {
            var covers = Path.Combine(home, "covers"); Directory.CreateDirectory(covers);
            foreach (var s in All.Where(s => s.jpeg != null && s.coverKey.Length > 0)) { var file = Path.Combine(covers, s.coverKey + ".jpg"); if (!File.Exists(file)) File.WriteAllBytes(file, s.jpeg); }
            foreach (var file in Directory.GetFiles(covers, "*.jpg")) if (All.All(s => s.coverKey != Path.GetFileNameWithoutExtension(file)) && !Plays.Uses(Path.GetFileNameWithoutExtension(file))) File.Delete(file);
            string into = Path.Combine(home, "recent.json"), fresh = into + ".new";
            File.WriteAllText(fresh, new JavaScriptSerializer().Serialize(All.Select(s => new { title = s.title, by = s.by, app = s.app, album = s.album, id = s.id, cover = s.coverKey, length = s.length })), new UTF8Encoding(false));
            if (File.Exists(into)) File.Replace(fresh, into, null); else File.Move(fresh, into);
        } catch (Exception) { }
    }
    public static void First(Song s) { All.Remove(s); All.Insert(0, s); while (All.Count > Most) All.RemoveAt(All.Count - 1); }
}

// Which songs were played on this PC, and how often each was. In a file, for when Spotify does not tell.
public static class Plays {
    class One { public string title, by, app, id, cover; public int times, shift; public double last; }
    const int Most = 200; public const int Shown = 50; static List<One> all = new List<One>(); static string home; static readonly object gate = new object(), disk = new object();
    static double Today { get { return (DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds; } }
    public static void Load(string folder) {
        lock (gate) {
            home = folder; all = new List<One>(); string file = Path.Combine(home, "plays.json");
            try { if (File.Exists(file)) { all = new JavaScriptSerializer().Deserialize<List<One>>(File.ReadAllText(file, Encoding.UTF8)).Where(o => o != null && o.title != null && o.by != null).Where((o, i) => i < Most || o.shift != 0).ToList(); foreach (var o in all) o.cover = Regex.Replace(o.cover ?? "", "[^a-z0-9]", ""); } }
            catch (Exception) { }
            // The first time there are only the last few.
            if (all.Count == 0) { int n = 0; all = Recent.All.Select(s => new One { title = s.title, by = s.by, app = s.app, id = s.id, cover = s.coverKey, times = 1, last = Today - n++ }).ToList(); }
        }
    }
    static One Of(Song s) { var o = all.FirstOrDefault(x => x.title == s.title && x.by == s.by); if (o == null) all.Add(o = new One { title = s.title, by = s.by }); o.app = s.app; o.id = s.id ?? o.id; if (s.coverKey.Length > 0) o.cover = s.coverKey; return o; }
    public static void Seen(Song s) { lock (gate) { Of(s).last = Today; all = all.OrderByDescending(o => o.last).Where((o, i) => i < Most || o.shift != 0).ToList(); } Save(); }
    public static int Shift(Song s) { lock (gate) { var o = all.FirstOrDefault(x => x.title == s.title && x.by == s.by); return o == null ? 0 : o.shift; } }
    public static void Shifted(Song s) { lock (gate) { var o = Of(s); o.shift = s.shift; if (o.last == 0) o.last = Today; } Save(); }
    // It was heard for long enough to count.
    public static void Count(Song s) { lock (gate) Of(s).times++; Save(); }
    public static bool Uses(string cover) { lock (gate) return all.Any(o => o.cover == cover); }
    public static List<Row> Rows(bool top) {
        lock (gate) return (top ? all.Where(o => o.times > 0).OrderByDescending(o => o.times).ThenByDescending(o => o.last) : all.OrderByDescending(o => o.last)).Take(Shown)
            .Select(o => new Row { title = o.title, by = o.by, id = o.id, file = string.IsNullOrEmpty(o.cover) ? null : Path.Combine(home, "covers", o.cover + ".jpg"), art = new Song { title = o.title, by = o.by, app = o.app ?? "" } }).ToList();
    }
    // How many times it has still to be written.
    public static int Left;
    static void Save() {
        Interlocked.Increment(ref Left); ThreadPool.QueueUserWorkItem(x => { lock (disk) try {
            string text; lock (gate) { if (home == null) return; text = new JavaScriptSerializer().Serialize(all); } string into = Path.Combine(home, "plays.json"), fresh = into + ".new";
            File.WriteAllText(fresh, text, new UTF8Encoding(false)); if (File.Exists(into)) File.Replace(fresh, into, null); else File.Move(fresh, into);
        } catch (Exception) { } finally { Interlocked.Decrement(ref Left); } });
    }
}
}
'@
