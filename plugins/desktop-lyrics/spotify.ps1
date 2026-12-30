# The way to Spotify: the command line tool that comes with its app, and works with whoever is logged in there. So no sign-in or key is needed here. C#, like gpu.ps1.
@'
namespace Lyr {
using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Linq; using System.Text;
using System.Text.RegularExpressions; using System.Threading; using System.Threading.Tasks; using System.Web.Script.Serialization;

// Something that went wrong, in words for the user.
public class Trouble : Exception { public Trouble(string say) : base(say) { } }

public static class Spotify {
    // Old: it runs, but has no such tool, or one that does not answer. Then songs are given to it as links.
    public enum Is { Unknown, Missing, Old, Closed, Opening, LoggedOut, Ready }
    static volatile Is state; public static Is State { get { return state; } }
    // How long it may take to start, in milliseconds.
    public const double Patience = 45000;
    // What it needs from this PC. The tests put others here.
    public static Func<string[], string> Run = Tool; public static Func<bool> Runs = Running, There = Installed; public static Func<string> Where = Find; public static Action<bool> Launch = Start;
    static readonly Stopwatch watch = Stopwatch.StartNew(); public static Func<double> Clock = () => watch.Elapsed.TotalMilliseconds;
    static readonly AutoResetEvent bell = new AutoResetEvent(false); static double since = -1, opened = -1, without = -1; static int fails; static volatile bool doubt;

    // --- Whether it can be used.
    // While all is well this only looks whether Spotify still runs. The tool is asked when that is not sure.
    public static void Look() {
        double now = Clock();
        if (!Runs()) { since = without = -1; fails = 0; if (opened >= 0 && now - opened > Patience) opened = -1; state = opened >= 0 ? Is.Opening : There() ? Is.Closed : Is.Missing; return; }
        if (since < 0) since = now; if (state == Is.Ready && !doubt) return; if (Where() == null) { state = Is.Old; return; }
        try {
            object on; bool logged = Read(Run(new[] { "status", "--format", "json" })).TryGetValue("logged_in", out on) && true.Equals(on); doubt = false; fails = 0;
            // For a moment after it started it says so too, although somebody is logged in.
            if (logged) { state = Is.Ready; opened = without = -1; } else { if (without < 0) without = now; state = now - without > 8000 ? Is.LoggedOut : Is.Opening; }
        } catch (Trouble) { fails++; if (now - Math.Max(since, opened) < Patience) state = Is.Opening; else if (fails > 2) state = Is.Old; }
    }
    public static void Watch(Func<bool> over, Func<bool> seen) {
        new Thread(() => { while (!over()) { try { Look(); } catch (Exception) { } bell.WaitOne(state == Is.Opening ? 500 : seen() ? 2000 : 6000); } }) { IsBackground = true }.Start();
    }
    // Starts it. Unless it is to be shown, it stays small.
    public static void Open(bool show) { opened = Clock(); state = Is.Opening; Launch(show); bell.Set(); }
    public static void Reset() { state = Is.Unknown; since = opened = without = -1; fails = 0; doubt = false; }

    static bool Running() { var all = Process.GetProcessesByName("Spotify"); foreach (var p in all) p.Dispose(); return all.Length > 0; }
    static string Home { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Spotify"); } }
    static bool Installed() { if (File.Exists(Path.Combine(Home, "Spotify.exe"))) return true; try { using (var k = Microsoft.Win32.Registry.ClassesRoot.OpenSubKey("spotify")) return k != null; } catch (Exception) { return false; } }
    static string found;
    // Beside the program. That from the Microsoft Store is somewhere else, which only shows while it runs.
    static string Find() {
        if (found != null && File.Exists(found)) return found; found = null; var file = Path.Combine(Home, "spotify_cli.exe"); if (File.Exists(file)) return found = file;
        foreach (var p in Process.GetProcessesByName("Spotify")) using (p) try { file = Path.Combine(Path.GetDirectoryName(p.MainModule.FileName), "spotify_cli.exe"); if (found == null && File.Exists(file)) found = file; } catch (Exception) { }
        return found;
    }
    static void Start(bool show) { var file = Path.Combine(Home, "Spotify.exe"); using (File.Exists(file) ? Process.Start(file, show ? "" : "--minimized") : Process.Start("spotify:")) { } }

    // --- Asking it.
    // One part of a command, so that Windows hands it over as it is, whatever is in it.
    public static string Quoted(string s) { return "\"" + Regex.Replace(Regex.Replace(s, "(\\\\*)\"", "$1$1\\\""), "(\\\\+)$", "$1$1") + "\""; }
    static string Tool(string[] what) {
        var file = Where(); if (file == null) throw new Trouble("Update Spotify to pick songs here");
        var how = new ProcessStartInfo(file, string.Join(" ", what.Select(Quoted).ToArray())) { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true, StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8 };
        try {
            using (var p = Process.Start(how)) {
                var said = p.StandardOutput.ReadToEndAsync(); var bad = p.StandardError.ReadToEndAsync();
                if (!p.WaitForExit(8000)) { try { p.Kill(); } catch (InvalidOperationException) { } throw Why("no answer"); }
                Task.WaitAll(new Task[] { said, bad }, 2000); if (p.ExitCode != 0) throw Why(bad.Result + " " + said.Result); return said.Result;
            }
        } catch (System.ComponentModel.Win32Exception) { throw Why("no answer"); }
    }
    public static Trouble Why(string said) {
        said = said.ToLowerInvariant(); if (said.Contains("rate limit") || said.Contains("rate_limit")) return new Trouble("Too fast for Spotify. Try again in a moment"); doubt = true; bell.Set();
        return new Trouble(said.Contains("not running") ? "Spotify is closed" : said.Contains("not logged in") ? "Log in to Spotify first" : said.Contains("no answer") ? "Spotify does not answer" : "Spotify could not do that. Is this PC online?");
    }
    static Dictionary<string, object> Read(string said) {
        try { return new JavaScriptSerializer { MaxJsonLength = 4000000 }.DeserializeObject(said) as Dictionary<string, object> ?? new Dictionary<string, object>(); } catch (ArgumentException) { throw Why("no answer"); } catch (InvalidOperationException) { throw Why("no answer"); }
    }
    static Dictionary<string, object> Ask(params string[] what) { return Read(Run(what.Concat(new[] { "--format", "json" }).ToArray())); }
    static IEnumerable<Dictionary<string, object>> Each(Dictionary<string, object> v, string name) { object o; return v.TryGetValue(name, out o) && o is object[] ? ((object[])o).OfType<Dictionary<string, object>>() : new Dictionary<string, object>[0]; }
    static string Id(Dictionary<string, object> v) { var m = Regex.Match(Lyrics.Text(v, "uri") ?? "", "^spotify:track:([A-Za-z0-9]{22})$"); return m.Success ? m.Groups[1].Value : null; }

    // The address of a cover, a little larger than the one it gives.
    public static string Cover(string image) { var m = Regex.Match(image ?? "", "^(?:spotify:image:|https://i\\.scdn\\.co/image/)([0-9a-f]{40})$"); return m.Success ? "https://i.scdn.co/image/" + m.Groups[1].Value.Replace("ab67616d00004851", "ab67616d00001e02") : null; }
    static Row Song(Dictionary<string, object> v) {
        string id = Id(v), title = Lyrics.Text(v, "name"), by = Lyrics.Text(v, "artist"); if (id == null || string.IsNullOrEmpty(title)) return null; object o;
        if (by == null) by = string.Join(", ", (v.TryGetValue("artists", out o) || v.TryGetValue("contributors", out o)) && o is object[] ? ((object[])o).Select(a => a as string ?? Lyrics.Text(a as Dictionary<string, object>, "name")).Where(a => a != null).ToArray() : new string[0]);
        return new Row { id = id, title = title, by = by, picture = Cover(Lyrics.Text(v, "image") ?? Lyrics.Text(v, "image_url")), art = new Song { title = title, by = by, app = "Spotify" } };
    }

    public static List<Row> Search(string text, int most) {
        // What starts with a dash would be taken for an option.
        text = text.TrimStart('-', ' ').Trim(); if (text.Length == 0) return new List<Row>(); return Each(Ask("search", text, "--type", "track", "--limit", most.ToString()), "tracks").Select(Song).Where(r => r != null).ToList();
    }
    // What Spotify calls a song that is known by its name only.
    public static string Match(string title, string by) {
        var who = Lyrics.Names(by).FirstOrDefault() ?? by; var all = Search((Lyrics.Name(title, by) ?? title) + " " + who, 10); var same = all.Where(r => Lyrics.Same(r.title, title, by)).ToList();
        // Names that are not in Latin letters are written differently from list to list, so the same title will do.
        var one = same.FirstOrDefault(r => Lyrics.Sung(r.by, by)) ?? same.FirstOrDefault(); return one == null ? null : one.id;
    }
    public static void Play(string id) { Run(id == null ? new[] { "play" } : new[] { "play", "spotify:track:" + id }); }

    public class Playing { public string id, said = "", from = ""; public bool on; }
    public static Playing Now() {
        object o; var all = Ask("now-playing"); var v = all.TryGetValue("currently_playing", out o) ? o as Dictionary<string, object> : null; if (v == null) return new Playing();
        return new Playing { id = Id(v), said = Lyrics.Text(v, "description") ?? "", from = Lyrics.Text(v, "context_description") ?? "", on = v.TryGetValue("is_playing", out o) && true.Equals(o) };
    }
    // What comes next. no is how many steps away each is.
    public class Coming { public string id; public List<Row> rows = new List<Row>(); }
    public static Coming Next() {
        object o; var all = Ask("queue", "list"); var v = all.TryGetValue("currently_playing", out o) ? o as Dictionary<string, object> : null; var c = new Coming { id = v == null ? null : Id(v) }; int no = 0;
        foreach (var one in Each(all, "next_tracks")) { no++; var r = Song(one); if (r == null) continue; r.no = no; c.rows.Add(r); if (c.rows.Count == 40) break; } return c;
    }
    // recent or top, from all that the user plays with. Not every account gets an answer.
    public static List<Row> History(string which) {
        var all = Ask("history", which, "--type", "track", "--limit", "50"); var rows = new List<Row>(); var had = new HashSet<string>();
        foreach (var key in all.Keys) foreach (var v in Each(all, key)) { object t; var r = Song(v) ?? (v.TryGetValue("track", out t) && t is Dictionary<string, object> ? Song((Dictionary<string, object>)t) : null); if (r != null && had.Add(r.id)) rows.Add(r); } return rows;
    }
    // Where the covers of these are.
    public static void Pictures(List<Row> rows) {
        var want = rows.Where(r => r.id != null && r.picture == null).ToList(); if (want.Count == 0) return; var got = new Dictionary<string, string>();
        foreach (var v in Each(Ask(new[] { "lookup" }.Concat(want.Select(r => "spotify:track:" + r.id).Distinct()).ToArray()), "entities")) { var id = Id(v); if (id != null) got[id] = Cover(Lyrics.Text(v, "image_url")); }
        foreach (var r in want) { string at; if (got.TryGetValue(r.id, out at)) r.picture = at; }
    }
}
}
'@
