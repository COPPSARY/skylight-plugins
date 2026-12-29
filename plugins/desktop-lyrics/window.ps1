# The two windows, the mouse, the volume and the loop that draws. C#, like gpu.ps1.
# One window shows everything and lets every click through. The other cannot be seen, and is only where something can be clicked.
@'
namespace Lyr {
using System; using System.Collections.Generic; using System.Diagnostics; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging;
using System.Globalization; using System.IO; using System.Linq; using System.Runtime.InteropServices; using System.Text; using System.Text.RegularExpressions; using System.Threading; using System.Web.Script.Serialization;

[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class DeviceList { }
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDeviceList { void x3(); [PreserveSig] int GetDefault(int flow, int role, out ISound d); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface ISound { [PreserveSig] int Activate(ref Guid id, int how, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILoud {
    void x3(); void x4(); void x5(); void x6(); [PreserveSig] int Set(float v, ref Guid who); void x8(); [PreserveSig] int Get(out float v);
    void x10(); void x11(); void x12(); void x13(); [PreserveSig] int Mute([MarshalAs(UnmanagedType.Bool)] bool on, ref Guid who); [PreserveSig] int Muted([MarshalAs(UnmanagedType.Bool)] out bool on);
}
// The volume, on a thread of its own, as Windows can take a tenth of a second to answer.
static class Loud {
    static readonly object gate = new object(); static readonly AutoResetEvent bell = new AutoResetEvent(false); static double want = -1; static int mute = -1; static double level = .5; static bool off; public static volatile bool Look; static double told;
    public static void Start() { var t = new Thread(Run); t.IsBackground = true; t.Start(); }
    static void Run() {
        object list = null, it = null; ISound d = null; int round = 0; var me = Guid.Empty;
        while (true) {
            bool asked = bell.WaitOne(1500); if (!Look && !asked) continue;
            try {
                // Headphones come and go, so now and then it asks which one is used.
                if (it == null || !asked && ++round % 4 == 0) {
                    if (list == null) list = new DeviceList(); ISound fresh; if (((IDeviceList)list).GetDefault(0, 1, out fresh) < 0) continue; object got; var id = typeof(ILoud).GUID; int hr = fresh.Activate(ref id, 23, IntPtr.Zero, out got); if (hr < 0) { Marshal.ReleaseComObject(fresh); continue; }
                    if (it != null && !ReferenceEquals(it, got)) Marshal.ReleaseComObject(it); if (d != null && !ReferenceEquals(d, fresh)) Marshal.ReleaseComObject(d); it = got; d = fresh;
                }
                var l = (ILoud)it; double w; int m; lock (gate) { w = want; m = mute; want = mute = -1; }
                if (w >= 0) { l.Set((float)w, ref me); if (w > 0) l.Mute(false, ref me); } if (m >= 0) l.Mute(m == 1, ref me);
                float v; bool now; if (l.Get(out v) >= 0 && l.Muted(out now) >= 0) lock (gate) { level = v; off = now; }
            } catch (COMException) { it = null; d = null; } catch (InvalidCastException) { it = null; d = null; }
        }
    }
    static double Now { get { return Environment.TickCount; } }
    // What was just set counts until Windows has it too.
    public static bool Read(Scene s) { lock (gate) { if (Math.Abs(Now - told) < 1200 || Math.Abs(s.volume - level) < .004 && s.muted == off) return false; s.volume = level; s.muted = off; return true; } }
    public static void Set(double v) { lock (gate) { want = v; told = Now; } bell.Set(); }
    public static void Mute(bool on) { lock (gate) { mute = on ? 1 : 0; told = Now; } bell.Set(); }
}

public static class App {
    delegate IntPtr Proc(IntPtr h, uint m, IntPtr w, IntPtr l); delegate bool Each(IntPtr h, IntPtr l); delegate bool EachScreen(IntPtr m, IntPtr dc, ref Rect r, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int l, t, r, b; }
    [StructLayout(LayoutKind.Sequential)] struct Pt { public int x, y; }
    [StructLayout(LayoutKind.Sequential)] struct Msg { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public Pt p; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Class { public uint style; public Proc proc; public int a, b; public IntPtr inst, icon, cursor, back; public string menu, name; }
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern ushort RegisterClassW(ref Class c);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern IntPtr CreateWindowExW(uint ex, string c, string t, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr p);
    [DllImport("user32")] static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32")] static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32")] static extern bool PeekMessageW(out Msg m, IntPtr h, uint a, uint b, uint how);
    [DllImport("user32")] static extern bool TranslateMessage(ref Msg m);
    [DllImport("user32")] static extern IntPtr DispatchMessageW(ref Msg m);
    [DllImport("user32")] static extern uint MsgWaitForMultipleObjectsEx(uint n, IntPtr h, uint ms, uint wake, uint flags);
    [DllImport("user32")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int he, uint flags);
    [DllImport("user32")] static extern bool ShowWindow(IntPtr h, int how);
    [DllImport("user32")] static extern bool SetLayeredWindowAttributes(IntPtr h, int key, byte a, int how);
    [DllImport("user32")] static extern bool GetLayeredWindowAttributes(IntPtr h, out int key, out byte a, out int how);
    [DllImport("user32")] static extern int SetWindowRgn(IntPtr h, IntPtr r, bool draw);
    [DllImport("gdi32")] static extern IntPtr CreatePolygonRgn(Pt[] p, int n, int mode);
    [DllImport("gdi32")] static extern IntPtr CreateRectRgn(int a, int b, int c, int d);
    [DllImport("gdi32")] static extern int CombineRgn(IntPtr to, IntPtr a, IntPtr b, int how);
    [DllImport("gdi32")] static extern bool DeleteObject(IntPtr o);
    [DllImport("user32")] static extern bool GetCursorPos(out Pt p);
    [DllImport("user32")] static extern IntPtr WindowFromPoint(Pt p);
    [DllImport("user32")] static extern IntPtr SetCapture(IntPtr h);
    [DllImport("user32")] static extern bool ReleaseCapture();
    [DllImport("user32")] static extern IntPtr LoadCursorW(IntPtr i, IntPtr n);
    [DllImport("user32")] static extern IntPtr SetCursor(IntPtr c);
    [DllImport("user32")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32")] static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint key);
    [DllImport("user32")] static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32")] static extern bool EnumWindows(Each e, IntPtr l);
    [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32")] static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32")] static extern int GetWindowLongW(IntPtr h, int i);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("dwmapi")] static extern int DwmGetWindowAttribute(IntPtr h, int what, out Rect r, int size);
    [DllImport("dwmapi")] static extern int DwmGetWindowAttribute(IntPtr h, int what, out int v, int size);
    [DllImport("user32")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, EachScreen e, IntPtr l);
    [DllImport("user32")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    [DllImport("user32")] static extern IntPtr OpenInputDesktop(uint f, bool inherit, uint access);
    [DllImport("user32")] static extern bool CloseDesktop(IntPtr d);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern bool SystemParametersInfoW(uint what, uint n, StringBuilder s, uint f);
    [DllImport("user32")] static extern bool SystemParametersInfoW(uint what, uint n, out int v, uint f);
    [DllImport("winmm")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("kernel32")] static extern uint SetThreadExecutionState(uint s);
    [DllImport("gdi32", CharSet = CharSet.Unicode)] static extern IntPtr CreateDCW(string d, string n, IntPtr o, IntPtr m);
    [DllImport("gdi32")] static extern int GetDeviceCaps(IntPtr dc, int what);
    [DllImport("gdi32")] static extern bool DeleteDC(IntPtr dc);
    [StructLayout(LayoutKind.Sequential)] struct Chip { public IntPtr dc; public uint chip, idLow; public int idHigh; public uint source; }
    [StructLayout(LayoutKind.Sequential)] struct Beat { public uint chip, device, source; }
    [DllImport("gdi32")] static extern int D3DKMTOpenAdapterFromHdc(ref Chip c);
    [DllImport("gdi32")] static extern int D3DKMTWaitForVerticalBlankEvent(ref Beat b);
    [DllImport("gdi32")] static extern int D3DKMTCloseAdapter(ref uint chip);
    [DllImport("user32")] static extern IntPtr MonitorFromWindow(IntPtr h, uint how);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfoW(IntPtr m, ref Info i);
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Info { public int size; public Rect all, work; public uint flags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string name; }
    static readonly IntPtr Top = (IntPtr)(-1), NotTop = (IntPtr)(-2), Bottom = (IntPtr)1;

    static IntPtr show, touch; static Proc proc; static Gpu gpu; static Scene scene; static Rect screen; static string home; static bool free; static readonly Stopwatch watch = Stopwatch.StartNew();
    static double Now { get { return watch.Elapsed.TotalMilliseconds; } }
    static bool dirty = true, lost, seen = true, had, closing; static double tended = -9999, slow = -9999, stirred, stale, closed; static Pt mouse;
    static string settingsRead = "-", wallRead = "", screenWanted = "main", regionWas = "", styleSeen, placeSeen, screenSeen; static Dictionary<string, object> settings; static double regionAt;
    static string down; static string piece; static Pt from; static PointF start; static bool dragged; static Dictionary<string, object> kept = new Dictionary<string, object>();

    // --- What the part that asks Windows for the song says, on a thread of its own.
    class News { public string title, by, app, album, key; public byte[] jpeg; public Bitmap cover; public Col[] ink; public int no; public double length, at, stamp; public bool playing, shuffled, none; }
    static readonly object gate = new object(); static News news; static readonly Queue<string> orders = new Queue<string>(); static readonly AutoResetEvent bell = new AutoResetEvent(false);
    public static volatile bool Over; static double zero, aim; static Song now; static double asked; static bool playing, shuffled;
    public static void Put(string title, string by, string app, string album, int no, byte[] art, double length, double at, bool playing, bool shuffled) {
        var n = new News { title = title, by = by, app = app, album = album ?? "", no = no, length = length, at = at * 1000, stamp = Now, playing = playing, shuffled = shuffled };
        // The cover is read and measured here, as that takes longer than the picture on the screen may.
        if (art != null && art.Length > 0) try { using (var from = new MemoryStream(art)) using (var b = new Bitmap(from)) n.cover = Small(b, 600); n.ink = Inks.Of(n.cover); n.key = Recent.Hash(art); using (var to = new MemoryStream()) { n.cover.Save(to, ImageFormat.Jpeg); n.jpeg = to.ToArray(); } } catch (ArgumentException) { n.cover = null; }
        lock (gate) { if (n.cover == null && news != null && news.title == title && news.by == by) { n.cover = news.cover; n.ink = news.ink; n.key = news.key; n.jpeg = news.jpeg; } news = n; }
    }
    public static void None() { lock (gate) news = new News { none = true }; }
    // Waits for something to do with the song.
    public static string Order() { lock (gate) if (orders.Count > 0) return orders.Dequeue(); bell.WaitOne(goes != null ? 120 : seen ? 500 : 2000); lock (gate) return orders.Count > 0 ? orders.Dequeue() : ""; }
    static void Ask(string what) { lock (gate) orders.Enqueue(what); bell.Set(); }

    static readonly string[] Browsers = { "brave", "chrome", "msedge", "firefox", "opera", "vivaldi", "arc", "zen", "308046B0AF4A39CB" };
    static bool Browser(string app) { return Browsers.Any(b => app.IndexOf(b, StringComparison.OrdinalIgnoreCase) >= 0); }

    static void Listen() {
        News n; lock (gate) { n = news; news = null; }
        if (n != null && n.none) { if (now != null) { now = null; scene.song = null; playing = scene.playing = false; Tell(); } dirty = true; }
        else if (n != null) {
            if (now == null || now.title != n.title || now.by != n.by) {
                now = Recent.All.FirstOrDefault(s => s.title == n.title && s.by == n.by) ?? new Song { title = n.title, by = n.by }; now.app = n.app; now.state = ""; now.words = new Word[0]; now.lines = new Line[0]; now.heard = Now; asked = 0; zero = double.NaN; sought = false;
                scene.song = now; if (Recent.All.Contains(now) || !Browser(n.app)) { Recent.First(now); Recent.Save(); } Tell();
            }
            if (n.cover != null && n.key != now.coverKey) { now.cover = n.cover; now.jpeg = n.jpeg; now.coverKey = n.key; now.ink = n.ink; if (Recent.All.Contains(now)) Recent.Save(); }
            now.no = n.no; shuffled = n.shuffled; if (n.album.Length > 0 && n.album != now.album) { now.album = n.album; now.list = null; sought = false; if (Recent.All.Contains(now)) Recent.Save(); }
            double at = n.at - n.stamp; if (!n.playing) { zero = aim = at; scene.clock = n.at; } else { aim = at; if (double.IsNaN(zero) || Math.Abs(at - zero) > 350 || !playing) zero = at; }
            if (n.length > 0 && Math.Abs(n.length - now.length) > .5) { bool new_ = Math.Abs(n.length - now.length) > 2; now.length = n.length; if (new_) asked = 0; }
            playing = scene.playing = n.playing; dirty = true;
        }
        if (now != null && asked == 0 && Now - now.heard > (now.length > 0 ? 300 : 4000)) { asked = Now; Lyrics.Find(now); }
        if (now != null && !sought && scene.look.list && Now - now.heard > 700) { sought = true; if (now.list == null) Albums.Find(now); }
        if (now != null && now.state == "failed" && Now - asked > 30000) { asked = Now; Lyrics.Find(now); }
        if (now != null && now.state != told) {
            if (now.state == "none") { now.Give(new List<Line> { new Line { at = -60000, text = now.title } }); }
            if (now.state == "found" && !Recent.All.Contains(now)) { Recent.First(now); Recent.Save(); } Tell();
        }
        if (goes != null) Go();
    }
    // The time of the song for the next picture. What Windows says is a little off each time, and is followed slowly, so that nothing jumps.
    static void Follow(double at, double dt) {
        if (!playing || double.IsNaN(zero)) return; zero += (aim - zero) * (1 - Math.Exp(-dt / 900)); scene.clock = zero + at; if (now != null && now.length > 0) scene.clock = Math.Min(scene.clock, now.length * 1000);
    }
    static string told; static bool sought;
    // For the card in Skylight.
    static void Tell() {
        told = now == null ? null : now.state; dirty = true;
        Write("now.json", new Dictionary<string, object> { { "title", now == null ? "" : now.title }, { "by", now == null ? "" : now.by }, { "lyrics", told ?? "" } });
    }
    static Bitmap Small(Bitmap b, int most) {
        double k = Math.Min(1, most / (double)Math.Max(b.Width, b.Height)); var to = new Bitmap(Math.Max(1, (int)(b.Width * k)), Math.Max(1, (int)(b.Height * k)), PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(to)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.DrawImage(b, 0, 0, to.Width, to.Height); } return to;
    }

    // --- Files.
    static readonly Dictionary<string, string> toWrite = new Dictionary<string, string>(); static readonly object disk = new object();
    static void Write(string name, object what) { var text = new JavaScriptSerializer().Serialize(what); lock (toWrite) toWrite[name] = text; ThreadPool.QueueUserWorkItem(o => Flush()); }
    static void Flush() {
        lock (disk) {
            Dictionary<string, string> all; lock (toWrite) { all = new Dictionary<string, string>(toWrite); toWrite.Clear(); }
            foreach (var f in all) try { string into = Path.Combine(home, f.Key), fresh = into + ".new"; File.WriteAllText(fresh, f.Value, new UTF8Encoding(false)); if (File.Exists(into)) File.Replace(fresh, into, null); else File.Move(fresh, into); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }
    }
    static Dictionary<string, object> Read(string name) { try { return new JavaScriptSerializer().DeserializeObject(File.ReadAllText(Path.Combine(home, name), Encoding.UTF8)) as Dictionary<string, object>; } catch (Exception) { return null; } }
    static T Of<T>(Dictionary<string, object> v, string name, T other) { object o; if (v == null || !v.TryGetValue(name, out o) || o == null) return other; try { return (T)Convert.ChangeType(o, typeof(T), CultureInfo.InvariantCulture); } catch (Exception) { return other; } }
    static void Keep() {
        kept["style"] = scene.look.style; kept["styleSeen"] = styleSeen; kept["placeSeen"] = placeSeen; kept["screenSeen"] = screenSeen; kept["screen"] = screenWanted; kept["moved"] = scene.moved.ToDictionary(m => m.Key, m => (object)new[] { m.Value.X, m.Value.Y }); Write("state.json", kept);
    }
    static void Settings() {
        Dictionary<string, object> s; lock (gate) { s = settings; settings = null; } if (s == null) return; var look = scene.look;
        look.clock = Of(s, "clock", true); look.list = Of(s, "list", true); look.bar = Of(s, "bar", true); look.glow = Of(s, "glow", true); look.dark = Of(s, "dark", 45) / 100.0; look.panes = Of(s, "glass_all", false); glass = Glass(s);
        // The Aa button and dragging change these too, so a setting only counts when it is new.
        string style = Of(s, "style", "ball"), place = Of(s, "place", "middle"), on = Of(s, "screen", "main");
        if (style != styleSeen) { styleSeen = style; look.style = Math.Max(0, Array.IndexOf(new[] { "ball", "white", "green" }, style)); scene.Restyle(); }
        look.place = place; if (place != placeSeen) { if (placeSeen != null) scene.moved.Clear(); placeSeen = place; }
        if (on != screenSeen) { screenSeen = on; if (screenWanted != on) { screenWanted = on; lost = true; } } Keep(); dirty = true;
    }

    // The glass: that of Skylight, one of three, or one of the user's own.
    static Func<string, Pane> glass = all => new Pane(); static string island = "";
    static Func<string, Pane> Glass(Dictionary<string, object> s) {
        var kind = Of(s, "glass", "skylight"); if (kind == "skylight") return Pane.Skylight; if (kind != "own") { var made = Pane.Of(kind); return all => made; }
        var tints = new Dictionary<string, int> { { "black", 0 }, { "white", 0xffffff }, { "blue", 0x0a1230 }, { "purple", 0x260e34 }, { "green", 0x08261a }, { "red", 0x300a10 } }; int tint; bool plain = tints.TryGetValue(Of(s, "glass_tint", "cover"), out tint);
        var own = new Pane { cover = Of(s, "glass_cover", 34), blur = Of(s, "glass_blur", 9), vivid = Of(s, "glass_vivid", 150), bend = Of(s, "glass_bend", 50), edge = Of(s, "glass_edge", 50), shine = Of(s, "glass_shine", 40), tint = plain ? Col.Hex(tint) : (Col?)null };
        return all => own;
    }

    // --- The windows.
    static readonly string[] Screens = { "main", "second", "third" }; static int screens = 1;
    static Rect Screen() {
        var all = new List<Rect>(); EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, (IntPtr m, IntPtr dc, ref Rect r, IntPtr l) => { all.Add(r); return true; }, IntPtr.Zero); screens = Math.Min(3, Math.Max(1, all.Count));
        all = all.OrderBy(r => r.l == 0 && r.t == 0 ? 0 : 1).ThenBy(r => r.l).ToList(); int n = Array.IndexOf(Screens, screenWanted); return all.Count == 0 ? new Rect { r = 1920, b = 1080 } : all[n >= 0 && n < all.Count ? n : 0];
    }
    static void Build() {
        var old = scene; if (gpu != null) gpu.Dispose(); if (show != IntPtr.Zero) DestroyWindow(show); if (touch != IntPtr.Zero) DestroyWindow(touch);
        lost = false; full_ = false; wallRead = regionWas = ""; screen = Screen(); int w = screen.r - screen.l, h = screen.b - screen.t;
        // Layered, see-through for the mouse, never in the taskbar, never taking the keyboard.
        show = CreateWindowExW(0x80000 | 0x20 | 0x80 | 0x08000000 | 0x00200000, "SkylightLyrics", "Desktop lyrics", 0x80000000, screen.l, screen.t, w, h, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        touch = CreateWindowExW(0x80000 | 0x80 | 0x08000000, "SkylightLyrics", "Desktop lyrics input", 0x80000000, screen.l, screen.t, w, h, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        if (show == IntPtr.Zero || touch == IntPtr.Zero) throw new Exception("Windows made no window"); SetLayeredWindowAttributes(touch, 0, 1, 2);
        gpu = new Gpu(show, w, h); scene = new Scene(gpu); if (old != null) { scene.look = old.look; scene.moved = old.moved; scene.song = old.song; scene.playing = old.playing; scene.clock = old.clock; scene.volume = old.volume; scene.muted = old.muted; scene.time = old.time; scene.date = old.date; } scene.screens = screens; scene.Hide();
        var i = new Info { size = Marshal.SizeOf(typeof(Info)) }; GetMonitorInfoW(MonitorFromWindow(show, 2), ref i); var dc = CreateDCW(i.name, null, IntPtr.Zero, IntPtr.Zero); int beats = dc == IntPtr.Zero ? 60 : GetDeviceCaps(dc, 116);
        if (wire.chip != 0) D3DKMTCloseAdapter(ref wire.chip); var chip = new Chip { dc = dc }; wire = dc != IntPtr.Zero && D3DKMTOpenAdapterFromHdc(ref chip) >= 0 ? new Beat { chip = chip.chip, source = chip.source } : new Beat(); if (dc != IntPtr.Zero) DeleteDC(dc);
        // It is on all day, so a fast screen is only drawn on each time while something is used. Always a whole number of beats, or it would stutter.
        beat = 1000.0 / Math.Max(30, Math.Min(500, beats)); every = Math.Max(1, (int)Math.Round(beats / 72.0)); quick = Math.Max(1, (int)Math.Round(beats / 150.0));
        Region(true); Low(); ShowWindow(show, 4); ShowWindow(touch, 4); dirty = true; slow = -9999;
    }
    // From the background a program may only lift the newest of its windows, but others may be put right behind that one.
    static void Lift() { SetWindowPos(touch, Top, 0, 0, 0, 0, 0x13); SetWindowPos(show, touch, 0, 0, 0, 0, 0x13); }
    static bool raised;
    // Right above the desktop. The one that is clicked has to be the upper one.
    static void Low() { raised = false; SetWindowPos(touch, NotTop, 0, 0, 0, 0, 0x13); SetWindowPos(show, NotTop, 0, 0, 0, 0, 0x13); SetWindowPos(touch, Bottom, 0, 0, 0, 0, 0x13); SetWindowPos(show, Bottom, 0, 0, 0, 0, 0x13); }

    // Only where something can be clicked. Everywhere else the desktop itself is.
    static void Region(bool at_once) {
        if (full_) { if (regionWas != "all") { regionWas = "all"; SetWindowRgn(touch, IntPtr.Zero, false); } return; }
        if (!at_once && Now - regionAt < 120) return; var was = new StringBuilder(); foreach (var h in scene.hits) if (h.id != "back") foreach (var p in h.at) was.Append((int)p.X / 4).Append(' ').Append((int)p.Y / 4).Append(' ');
        if (was.ToString() == regionWas) return; regionWas = was.ToString(); regionAt = Now; var all = CreateRectRgn(0, 0, 0, 0);
        foreach (var h in scene.hits) if (h.id != "back") { var one = CreatePolygonRgn(h.at.Select(p => new Pt { x = (int)p.X, y = (int)p.Y }).ToArray(), 4, 2); CombineRgn(all, all, one, 2); DeleteObject(one); }
        SetWindowRgn(touch, all, false);
    }

    static bool full_; static int every = 1, quick = 1; static double beat = 1000 / 60.0, tick, stirredAt = -9999, last; static Beat wire;
    // Waits for the screen itself, as any other clock is a little off, which is seen as a stutter now and then.
    static void Wait(int each) {
        for (int past = (int)((Now - last) / beat + .05); past < each; past++) { double from = Now; if (wire.chip != 0 && D3DKMTWaitForVerticalBlankEvent(ref wire) >= 0 && (Now - from > .05 || past + 1 < each)) continue; double left = (each - past) * beat - 1 - (Now - from); if (left >= 1) Thread.Sleep((int)Math.Min(left, 50)); break; }
        last = Now;
    }
    public static void Open(bool on) {
        if (on == scene.full || on && scene.song == null) return; if (on) Find(false); scene.Open(on); stirred = Now; dirty = true; down = null;
        if (on) { full_ = true; closing = false; seen = true; Lift(); Region(true); had = false; SetForegroundWindow(touch); RegisterHotKey(touch, 1, 0x4000, 0x1B); SetThreadExecutionState(0x80000002); }
        else { closing = true; closed = Now; UnregisterHotKey(touch, 1); SetThreadExecutionState(0x80000000); }
    }

    static IntPtr Heard(IntPtr h, uint m, IntPtr w, IntPtr l) {
        try {
            if (h == touch) switch (m) {
                case 0x201: case 0x203: Down((short)((long)l & 0xffff), (short)((long)l >> 16 & 0xffff)); return IntPtr.Zero;
                case 0x200: if (full_) { Pt p; GetCursorPos(out p); if (p.x != mouse.x || p.y != mouse.y) Stir(); } dirty = true; Move((short)((long)l & 0xffff), (short)((long)l >> 16 & 0xffff)); return IntPtr.Zero;
                case 0x20A: Pt q; GetCursorPos(out q); var over_ = scene.Under(q.x - screen.l, q.y - screen.t); if (over_ != null && over_.piece == "queue") { scene.Roll((short)((long)w >> 16) / -120.0 * 1.4); dirty = true; } return IntPtr.Zero;
                case 0x202: Up((short)((long)l & 0xffff), (short)((long)l >> 16 & 0xffff)); return IntPtr.Zero;
                case 0x215: down = piece = null; dirty = true; break;
                case 0x20: SetCursor(scene.full && scene.quiet ? IntPtr.Zero : LoadCursorW(IntPtr.Zero, (IntPtr)(scene.hover != "" && scene.hover != "back" && scene.hover != "clock" && scene.hover != "queue" && scene.hover != "bar" ? 32649 : 32512))); return (IntPtr)1;
                case 0x21: return (IntPtr)(scene.full ? 1 : 3);
                case 0x312: Open(false); return IntPtr.Zero;
                case 0x102: if (scene.Typing) { Typed((char)(int)w); return IntPtr.Zero; } break;
                case 0x100: if (scene.Typing) { Press((int)w); return IntPtr.Zero; } Stir(); switch ((int)w) { case 0x1B: Open(false); break; case 0x20: Ask("play"); break; case 0x25: Ask("prev"); break; case 0x27: Ask("next"); break; } return IntPtr.Zero;
                case 0x06: if (((long)w & 0xffff) != 0) had = true; else if (had && scene.full) Open(false); else if (scene.Typing) { scene.Typing = false; if (scene.Query.Length == 0) Find(false); dirty = true; } break;
            }
            if (m == 0x7E || m == 0x1A && (long)w == 0x14) { if (m == 0x7E) lost = true; else wallRead = ""; slow = -9999; }
        } catch (Exception e) { Log(e); }
        return DefWindowProcW(h, m, w, l);
    }
    static void Stir() { stirred = Now; if (scene.quiet) { scene.quiet = false; dirty = true; } }
    static void Down(int x, int y) {
        var hit = scene.Under(x, y); if (hit == null) return; SetCapture(touch); down = hit.id; from = new Pt { x = x, y = y }; dragged = false; piece = scene.full ? null : hit.piece; if (piece != null) start = scene.Place(piece); dirty = true;
        if (down == "volume") { piece = null; scene.knob = true; Slide(x); } if (down == "rail") piece = null;
    }
    static void Slide(int x) { double v = scene.Along("volume", x); scene.volume = v; scene.muted = v <= 0; Loud.Set(v); dirty = true; }
    static void Move(int x, int y) {
        if (down == null) return; if (down == "volume") { Slide(x); return; } if (piece == null) return; double dx = (x - from.x) / gpu.S, dy = (y - from.y) / gpu.S;
        if (!dragged && Math.Sqrt(dx * dx + dy * dy) < 6) return; dragged = true; scene.Drag(piece, start.X + dx, start.Y + dy); dirty = true;
    }
    static void Up(int x, int y) {
        string was = down; bool moved = dragged; down = piece = null; dragged = false; scene.knob = false; ReleaseCapture(); dirty = true;
        if (moved) { Keep(); return; } if (was == null) return; var hit = scene.Under(x, y);
        if (was == "rail") { if (now != null && now.length > 0) { double to = scene.Along("rail", x) * now.length; Ask("seek " + to.ToString(CultureInfo.InvariantCulture)); zero = aim = to * 1000 - Now; scene.clock = to * 1000; } return; }
        if (hit != null && hit.id == was) Click(was);
    }
    // --- The search. The keyboard is only taken while something is typed, and then given back.
    static IntPtr before; static Search.Answer answer; static int covers;
    [DllImport("user32")] static extern bool OpenClipboard(IntPtr h);
    [DllImport("user32")] static extern bool CloseClipboard();
    [DllImport("user32")] static extern IntPtr GetClipboardData(uint kind);
    [DllImport("kernel32")] static extern IntPtr GlobalLock(IntPtr h);
    [DllImport("kernel32")] static extern bool GlobalUnlock(IntPtr h);
    static string Copied() { if (!OpenClipboard(touch)) return ""; try { var h = GetClipboardData(13); var p = h == IntPtr.Zero ? h : GlobalLock(h); if (p == IntPtr.Zero) return ""; try { return Marshal.PtrToStringUni(p) ?? ""; } finally { GlobalUnlock(h); } } finally { CloseClipboard(); } }
    static void Find(bool on) {
        dirty = true; if (on != scene.Searching) { scene.Searching = on; scene.Query = ""; Changed(); }
        if (on) { var f = GetForegroundWindow(); if (f != touch) before = f; scene.Typing = true; scene.TypedAt = Now; SetForegroundWindow(touch); if (!raised) Low(); return; }
        if (!scene.Typing) return; scene.Typing = false; if (GetForegroundWindow() == touch && before != IntPtr.Zero) SetForegroundWindow(before);
    }
    static void Changed() {
        bool some = scene.Query.Trim().Length > 0; scene.Picked = -1; scene.TypedAt = Now; scene.Note = null; if (!some) scene.Results = null; scene.Finding = !scene.Searching ? "" : some ? "Searching\u2026" : Recent.All.Count > 0 ? "Recently played" : ""; Search.For(scene.Query, Has(null)); dirty = true;
    }
    static void Typed(char c) {
        string q = scene.Query, was = q;
        if (c == 8) q = q.Length == 0 ? q : q.Substring(0, q.Length - (q.Length > 1 && char.IsLowSurrogate(q[q.Length - 1]) ? 2 : 1)); else if (c == 127) q = q.TrimEnd().Substring(0, q.TrimEnd().LastIndexOf(' ') + 1); else if (c == 22) q += Copied().Split('\r', '\n')[0]; else if (c >= ' ') q += c;
        if (q.Length > 80) q = q.Substring(0, 80); if (q == was) return; scene.Query = q; Changed();
    }
    static void Press(int key) {
        int n = scene.Lines.Count; if (key == 0x1B) Find(false); else if (key == 0x0D) { if (n > 0 && (scene.Results != null || scene.Picked >= 0)) Again(scene.Lines[Math.Max(0, Math.Min(n - 1, scene.Picked))]); }
        else if ((key == 0x26 || key == 0x28) && n > 0) { scene.Picked = Math.Max(0, Math.Min(n - 1, scene.Picked + (key == 0x28 ? 1 : -1))); scene.Reach(scene.Picked); } dirty = true;
    }
    // What was found comes from another thread.
    static void Hear() {
        var a = Search.Now; if (a == null || !scene.Searching || a.text != scene.Query.Trim() || a == answer && a.covers == covers) return; if (a != answer) { scene.Results = a.rows ?? new List<Row>(); scene.Finding = a.state; } answer = a; covers = a.covers; dirty = true;
    }
    // Whether the music comes from Spotify. For a song that was searched for it is enough that Spotify runs.
    static bool Has(string app) { if (app == null) app = now != null ? now.app : ""; if (app.IndexOf("spotify", StringComparison.OrdinalIgnoreCase) >= 0) return true; var all = Process.GetProcessesByName("Spotify"); foreach (var p in all) p.Dispose(); return all.Length > 0; }

    public static void Click(string id) {
        dirty = true; string[] p = id.Split(':');
        switch (p[0]) {
            case "say": case "open": Open(true); break;
            case "back": Open(false); break;
            case "style": scene.look.style = (scene.look.style + 1) % 3; scene.browse = false; scene.Restyle(); Keep(); break;
            case "browse": case "card": if (!scene.full) scene.browse = !scene.browse; break;
            case "prev": case "next": case "play": Ask(id); break;
            case "mute": scene.muted = !scene.muted; Loud.Mute(scene.muted); break;
            case "search": case "field": Find(true); break;
            case "unsearch": Find(false); break;
            case "row": Again(scene.Lines[Math.Min(int.Parse(p[1]), scene.Lines.Count - 1)]); break;
            case "song": Again(Recent.All[Math.Min(int.Parse(p[1]), Recent.All.Count - 1)].Row); break;
            case "screen": screenWanted = Screens[(Math.Max(0, Array.IndexOf(Screens, screenWanted)) + 1) % screens]; lost = true; Keep(); break;
        }
    }
    // Windows cannot play a song by its name, only the next one and the one before. So within the album it is stepped to, and no window opens.
    // Any other song is given to Spotify as a link. Its window is kept where it was.
    class Way { public Row to; public string step, was, turn, album, passed; public double since, turned; public bool again, strayed; public IntPtr window, above, front; public bool small; public int next, tries; public Album list; public volatile bool done; }
    static volatile Way goes; static string proved; static readonly HashSet<string> unlike = new HashSet<string>(); static double noted;
    static bool Is(Row r) { return now != null && (r.song == now || Lyrics.Same(r.title, now.title, now.by) && (r.art == null || Lyrics.Sung(r.by, now.by))); }
    static int Place(Album list, Row r) { return list.rows.FindIndex(x => x == r || Lyrics.Same(x.title, r.title, r.by) && (r.art == null || Lyrics.Sung(x.by, r.by))); }
    static void Again(Row r) {
        if (Is(r)) { Ask("play"); if (r.art != null) Find(false); return; } scene.Note = null; var way = new Way { to = r, since = Now, list = now == null ? null : now.list, album = now == null ? "" : now.album }; goes = way; scene.Going = r; if (Steps(way)) return;
        string app = r.song != null ? r.song.app : now != null ? now.app : ""; if (r.art != null ? Has(app) : app.IndexOf("spotify", StringComparison.OrdinalIgnoreCase) >= 0) { Link(way); return; }
        End(true); Start("https://music.youtube.com/search?q=" + Uri.EscapeDataString(r.title + " " + r.by));
    }
    static bool Start(string what) { try { using (Process.Start(what)) { } return true; } catch (Exception e) { Log(e); return false; } }
    static void Step(Way w, string step) { w.step = step; w.since = Now; w.again = false; }
    static void End(bool well) {
        var w = goes; goes = null; w.done = true; scene.Going = null; dirty = true; if (well) { if (w.to.art != null || scene.Searching) Find(false); return; }
        if (w.strayed) Ask(w.turn == "next" ? "prev" : "next"); scene.Note = "Spotify could not switch to that one"; noted = Now;
    }
    // The first step shows whether the songs play in the order of the album. After that all are taken at once.
    static bool Steps(Way w) {
        if (now == null || w.list == null || !w.list.real || shuffled || unlike.Contains(w.album) || ++w.tries > 5) return false; int at = Scene.At(w.list, now), to = Place(w.list, w.to); if (at < 0 || to < 0 || at == to) return false;
        int many = proved == w.album ? Math.Abs(to - at) : 1; Step(w, "steps"); w.was = now.title; w.turned = 0; w.turn = to > at ? "next" : "prev"; w.next = at + (to > at ? many : -many);
        // The first step back only goes to the start of the song, unless it has just begun.
        Ask(w.turn + " " + (to < at && scene.clock > 2800 ? many + 1 : many)); return true;
    }
    static void Link(Way w) {
        Step(w, "ask"); if (w.to.id != null) return; string album = w.to.song != null ? w.to.song.album : w.list != null && w.list.real ? w.album : "";
        ThreadPool.QueueUserWorkItem(o => { try { Albums.Name(new List<Row> { w.to }, album, (to, what) => Lyrics.Ask(to, what)); } catch (Exception) { } w.again = true; });
    }
    static void Go() {
        var w = goes; double since = Now - w.since; dirty = true; if (now == null && w.step != "ask") { if (since > 6000) End(false); return; }
        if (now != null && now.list == null && w.list != null && now.album == w.album) { now.list = w.list; sought = true; }
        if (w.step != "ask" && Is(w.to)) {
            if (w.step == "steps") { proved = w.album; Step(w, "there"); since = 0; } if (playing || since > 4000) End(true); else if (since > 700 && !w.again) { w.again = true; Ask("resume"); } return;
        }
        if (w.step == "ask") { if (w.to.id != null) { Look(w); if (Start("spotify:track:" + w.to.id)) { Step(w, "opened"); Hold(w); } else End(false); } else if (w.again || since > 7000) End(false); return; }
        if (w.step != "steps") { if (since > 5000) End(false); return; }
        if (now.title == w.was) { if (since < 1500) return; if (!w.again) { w.again = true; w.since = Now; Ask(w.turn + " 1"); } else Link(w); return; }
        // Several steps pass by other songs, so it waits until they are over.
        int at = now.album == w.album ? Scene.At(w.list, now) : -1; if (at == w.next) { proved = w.album; if (!Steps(w)) Link(w); return; }
        if (w.turned == 0 || w.turn + now.title != w.passed) { w.passed = w.turn + now.title; w.turned = Now; } if (Now - w.turned < 900) return;
        if (at >= 0 && proved == w.album) { if (!Steps(w)) Link(w); return; } unlike.Add(w.album); if (proved == w.album) proved = null; w.strayed = true; Link(w);
    }
    // Spotify comes to the front with it. It goes back to where it was, so that the desktop stays in sight.
    static IntPtr Spotify() { var h = IntPtr.Zero; foreach (var p in Process.GetProcessesByName("Spotify")) { if (h == IntPtr.Zero) h = p.MainWindowHandle; p.Dispose(); } return h; }
    static void Look(Way w) { w.window = Spotify(); w.small = w.window == IntPtr.Zero || IsIconic(w.window); w.front = GetForegroundWindow(); w.above = w.window == IntPtr.Zero ? IntPtr.Zero : GetWindow(w.window, 3); }
    static void Back(Way w) {
        var h = Spotify(); if (h == IntPtr.Zero || h == w.front) return;
        if (w.small) ShowWindowAsync(h, 7); else if (w.above != IntPtr.Zero) SetWindowPos(h, w.above, 0, 0, 0, 0, 0x4013); if (w.front != IntPtr.Zero && w.front != h) SetForegroundWindow(w.front);
    }

    // Spotify shows itself a moment after it has the link, and is put back as soon as it does. Only for a short while, as the user may want to see it.
    static void Hold(Way w) {
        var t = new Thread(() => {
            try { double from = Now; int times = 0; while (Now - from < 3500 && times < 3 && !Over) { var h = Spotify(); if (h != IntPtr.Zero && h != w.front && (GetForegroundWindow() == h || w.small && IsWindowVisible(h) && !IsIconic(h))) { Back(w); times++; Thread.Sleep(120); } Thread.Sleep(15); } } catch (Exception e) { Log(e); }
        }); t.IsBackground = true; t.Start();
    }

    // --- Now and then.
    static string Name(IntPtr h) { var s = new StringBuilder(64); GetClassNameW(h, s, 64); return s.ToString(); }
    static bool Desktop(IntPtr h) { var n = Name(h); return n == "Progman" || n == "WorkerW" || n == "SHELLDLL_DefView" || n == "SysListView32"; }
    // Whether anything of it can be seen, by looking at points all over the screen. Also whether the desktop came to the front, over it.
    static bool Seen(out bool under) {
        const int X = 48, Y = 27; var hidden = new bool[X * Y]; int left = X * Y; bool below = false; under = false;
        var d = OpenInputDesktop(0, false, 1); if (d == IntPtr.Zero) return false; CloseDesktop(d); double w = (screen.r - screen.l) / (double)X, h = (screen.b - screen.t) / (double)Y;
        EnumWindows((o, l) => {
            if (o == show || o == touch) return false; if (!IsWindowVisible(o) || IsIconic(o)) return true; int cloaked; if (DwmGetWindowAttribute(o, 14, out cloaked, 4) >= 0 && cloaked != 0) return true;
            var name = Name(o); if (name == "Progman" || name == "WorkerW") { below = true; return true; } int ex = GetWindowLongW(o, -20); if ((ex & 0x20) != 0) return true; int k, how; byte a; if ((ex & 0x80000) != 0 && GetLayeredWindowAttributes(o, out k, out a, out how) && (how & 2) != 0 && a < 60) return true;
            Rect r; if (DwmGetWindowAttribute(o, 9, out r, 16) < 0) return true;
            for (int y = 0; y < Y; y++) for (int x = 0; x < X; x++) { double px = screen.l + (x + .5) * w, py = screen.t + (y + .5) * h; if (!hidden[y * X + x] && px >= r.l && px < r.r && py >= r.t && py < r.b) { hidden[y * X + x] = true; left--; } }
            return true;
        }, IntPtr.Zero);
        under = below; return left > X * Y * .02;
    }
    static void Wall() {
        var path = new StringBuilder(520); SystemParametersInfoW(0x73, 520, path, 0); var file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"Microsoft\Windows\Themes\TranscodedWallpaper"); if (!File.Exists(file)) file = path.ToString();
        var stamp = path.Length > 0 && File.Exists(file) ? file + File.GetLastWriteTimeUtc(file).Ticks : "none"; if (stamp == wallRead) return; wallRead = stamp;
        if (stamp == "none") { gpu.Drop(gpu.Back); gpu.Drop(scene.wall); gpu.Back = scene.wall = null; dirty = true; return; }
        int W = gpu.W, H = gpu.H;
        // Reading it takes a third of a second, which would be seen.
        ThreadPool.QueueUserWorkItem(o => {
            try {
                var big = new Bitmap(W, H, PixelFormat.Format32bppPArgb); var tiny = new Bitmap(960, 540, PixelFormat.Format32bppPArgb);
                using (var from = new MemoryStream(File.ReadAllBytes(file))) using (var pic = new Bitmap(from)) {
                    double k = Math.Max(W / (double)pic.Width, H / (double)pic.Height), w = pic.Width * k, h = pic.Height * k;
                    using (var g = Graphics.FromImage(big)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.DrawImage(pic, (float)(W - w) / 2, (float)(H - h) / 2, (float)w, (float)h); }
                    using (var g = Graphics.FromImage(tiny)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.DrawImage(big, new Rectangle(0, 0, 960, 540)); }
                }
                lock (gate) walls = new[] { big, tiny };
            } catch (Exception e) { Log(e); }
        });
    }
    static Bitmap[] walls;
    static void Hang() {
        Bitmap[] fresh; lock (gate) { fresh = walls; walls = null; } if (fresh == null) return;
        if (fresh[0].Width == gpu.W && fresh[0].Height == gpu.H) { gpu.Drop(gpu.Back); gpu.Drop(scene.wall); scene.wall = gpu.Upload(fresh[0], false, false); gpu.Back = gpu.Upload(fresh[1], true, false); dirty = true; }
        foreach (var b in fresh) b.Dispose();
    }
    // What has to be looked at now and then takes a few milliseconds each, in which nothing would move. So another thread does it.
    static volatile bool lookSeen = true, lookUnder, lookCalm, lookFresh, lookSkylight = true; static string order; static double away, watched = -9999;
    static void Watch() {
        double since = Math.Min(1000, Now - watched); watched = Now;
        var file = Path.Combine(home, "order"); if (File.Exists(file)) try { var what = File.ReadAllText(file).Trim(); File.Delete(file); if (what == "quit") { Over = true; return; } lock (gate) order = what; } catch (IOException) { }
        file = Path.Combine(home, "settings.json"); var stamp = File.Exists(file) ? File.GetLastWriteTimeUtc(file).Ticks.ToString() : ""; if (stamp != settingsRead) { var s = Read("settings.json"); if (s != null || stamp == "") { settingsRead = stamp; lock (gate) settings = s ?? new Dictionary<string, object>(); } }
        if (!free && Now - looked > 4000) { looked = Now; var all = Process.GetProcessesByName("skylight"); lookSkylight = all.Length > 0; foreach (var p in all) p.Dispose(); }
        // Skylight runs the plugin every few seconds, which leaves a sign. When only the sign is missing, the plugin was turned off. Without Skylight nothing is shown, and it starts this again itself.
        if (!free) { var sign = Path.Combine(home, "alive"); bool fresh = File.Exists(sign) && Math.Abs((DateTime.UtcNow - File.GetLastWriteTimeUtc(sign)).TotalSeconds) < 50; stale = lookSkylight && !fresh ? stale + since : 0; away = lookSkylight ? 0 : away + since; if (stale > 40000 || away > 60000) { Over = true; return; } }
        lookCalm = Calm(); if (!full_ && show != IntPtr.Zero) { bool under; lookSeen = Seen(out under); lookUnder = under; } lookFresh = true;
    }
    // Windows tells when another window comes to the front or is put away. Then it looks often for a moment, so that the lyrics are there while the window still leaves.
    delegate void Heard_(IntPtr hook, uint what, IntPtr h, int part, int child, uint thread, uint time); static Heard_ told_; static double lively;
    [DllImport("user32")] static extern IntPtr SetWinEventHook(uint from, uint to, IntPtr module, Heard_ told, uint process, uint thread, uint how);
    [DllImport("user32")] static extern bool UnhookWinEvent(IntPtr hook);
    static void Eyes() {
        SetThreadDpiAwarenessContext((IntPtr)(-4)); told_ = (a, b, c, d, e, f, g) => lively = Now + 900; var hooks = new[] { new uint[] { 3, 3 }, new uint[] { 0xA, 0xB }, new uint[] { 0x16, 0x17 }, new uint[] { 0x8017, 0x8018 } }.Select(k => SetWinEventHook(k[0], k[1], IntPtr.Zero, told_, 0, 0, 2)).ToArray();
        while (!Over) {
            bool was = lookSeen; try { Watch(); } catch (Exception e) { Log(e); } if (was != lookSeen) PostMessageW(touch, 0, IntPtr.Zero, IntPtr.Zero);
            double until = Now + (Now < lively ? 45 : 350); while (!Over && Now < until) { bool calm = Now > lively; MsgWaitForMultipleObjectsEx(0, IntPtr.Zero, (uint)Math.Max(1, until - Now), 0x4ff, 4); Msg m; while (PeekMessageW(out m, IntPtr.Zero, 0, 0, 1)) DispatchMessageW(ref m); if (calm && Now < lively) break; }
        }
        foreach (var h in hooks) if (h != IntPtr.Zero) UnhookWinEvent(h);
    }
    static void Tend() {
        if (Now - tended > 400) {
            tended = Now; if (scene.Note != null && Now - noted > 5000) { scene.Note = null; dirty = true; } var t = DateTime.Now; var c = CultureInfo.CurrentCulture;
            var time = t.ToString(c.DateTimeFormat.ShortTimePattern.Contains("H") ? "H:mm" : "h:mm", CultureInfo.InvariantCulture); if (time != scene.time) { scene.time = time; scene.date = t.ToString("dddd, ", c) + t.ToString(c.DateTimeFormat.MonthDayPattern, c); dirty = true; }
            Loud.Look = seen; if (seen && !scene.knob && Loud.Read(scene)) dirty = true; if (Now - slow > 2000) { slow = Now; if (seen) Wall(); }
        }
        if (!lookFresh) return; lookFresh = false; Settings(); string what; lock (gate) { what = order; order = null; } if (what == "reset") { scene.moved.Clear(); Keep(); dirty = true; } else if (what == "open") Open(true);
        var pane = glass(island); if (!pane.Same(gpu.Pane)) { gpu.Pane = pane; dirty = true; }
        if (lookCalm != Ani.Calm) { Ani.Calm = lookCalm; dirty = true; } if (full_) return;
        bool was = seen, hide = !lookSkylight; seen = lookSeen && !hide; if (seen && !was) dirty = true; if (hide != Hidden) { Hidden = hide; ShowWindow(show, hide ? 0 : 4); ShowWindow(touch, hide ? 0 : 4); }
        // Win+D lifts the desktop over all windows, and this with it.
        if (lookUnder) { raised = true; Lift(); SetWindowPos(touch, NotTop, 0, 0, 0, 0, 0x13); SetWindowPos(show, touch, 0, 0, 0, 0, 0x13); } else if (raised && !Desktop(GetForegroundWindow()) && GetForegroundWindow() != touch) Low();
    }
    // Skylight has a setting for animations, which can be on although they are off in Windows.
    static bool Calm() {
        int moves; bool windows = !SystemParametersInfoW(0x1042, 0, out moves, 0) || moves != 0; string all = "";
        try { all = File.ReadAllText(Path.Combine(Path.GetDirectoryName(home), "settings.txt")); } catch (IOException) { } catch (UnauthorizedAccessException) { } island = all; return !Moves(all, windows);
    }
    public static bool Moves(string settings, bool windows) { var m = Regex.Match(settings, @"^animations *= *(on|off)\b", RegexOptions.Multiline); return m.Success ? m.Groups[1].Value == "on" : windows; }
    [DllImport("user32")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32")] static extern IntPtr GetWindow(IntPtr h, uint which);
    [DllImport("user32")] static extern bool ShowWindowAsync(IntPtr h, int how);
    static bool Hidden; static double looked = -9999;

    static void Log(Exception e) { try { File.WriteAllText(Path.Combine(home, "error.txt"), DateTime.Now + "\r\n" + e); } catch (Exception) { } }
    public static int Frames; public static double Busy;

    public static void Run(string folder, bool alone) {
        home = folder; free = alone; Directory.CreateDirectory(home); SetThreadDpiAwarenessContext((IntPtr)(-4)); proc = Heard; var c = new Class { proc = proc, name = "SkylightLyrics" }; RegisterClassW(ref c);
        Recent.Load(home); Watch(); if (Over) return; kept = Read("state.json") ?? kept; screenWanted = Of(kept, "screen", Of(settings, "screen", "main")); screenSeen = Of<string>(kept, "screenSeen", null); styleSeen = Of<string>(kept, "styleSeen", null); placeSeen = Of<string>(kept, "placeSeen", null); Build(); scene.look.style = Math.Max(0, Math.Min(2, Of(kept, "style", 0)));
        object where; if (kept.TryGetValue("moved", out where) && where is Dictionary<string, object>) foreach (var m in (Dictionary<string, object>)where) try { var p = (object[])m.Value; scene.moved[m.Key] = new PointF(Convert.ToSingle(p[0]), Convert.ToSingle(p[1])); } catch (Exception) { }
        Tell(); int trouble = 0; timeBeginPeriod(1); Loud.Start(); System.Runtime.GCSettings.LatencyMode = System.Runtime.GCLatencyMode.SustainedLowLatency; new Thread(Eyes) { IsBackground = true }.Start();
        while (!Over) {
            Msg m; while (PeekMessageW(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessageW(ref m); }
            try {
                if (lost || gpu.Lost) { if (scene.full) Open(false); Thread.Sleep(300); Build(); } Listen(); Hear(); Tend(); Hang(); if (closing && Now - closed > 950) { closing = false; full_ = false; Low(); Region(true); dirty = true; }
                bool here = seen || full_; if (here != scene.Here) { scene.Here = here; dirty = true; }
                if (scene.Gone) { MsgWaitForMultipleObjectsEx(0, IntPtr.Zero, 400, 0x4ff, 4); continue; }
                Pt p; GetCursorPos(out p); bool moved = p.x != mouse.x || p.y != mouse.y; mouse = p;
                if (moved || dirty) {
                    var at = WindowFromPoint(p); bool mine = at == touch || down != null; var hit = mine ? scene.Under(p.x - screen.l, p.y - screen.t) : null; var id = down != null ? down : hit == null ? "" : hit.id; if (id != scene.hover) { scene.hover = id; dirty = true; }
                    if (moved && down == null && (mine || Desktop(at)) && p.x >= screen.l && p.x < screen.r && p.y >= screen.t && p.y < screen.b) { scene.mx = (p.x - screen.l) * 2.0 / gpu.W - 1; scene.my = (p.y - screen.t) * 2.0 / gpu.H - 1; dirty = true; }
                }
                if (scene.full && !scene.quiet && Now - stirred > 2200 && (scene.hover == "back" || scene.hover == "")) { scene.quiet = true; SetCursor(IntPtr.Zero); dirty = true; }
                if (moved && scene.hover != "") stirredAt = Now;
                if (dirty || scene.Pace > 0) {
                    dirty = false; int each = full_ || Ani.Moving || Now - stirredAt < 400 ? quick : every; Wait(each); double step = each * beat, began = Now, idle = gpu.Waited;
                    // Pictures come at even times on the screen, though not here. So they are drawn for even times.
                    double off = began - tick - step; tick = Math.Abs(off) > 60 ? began : tick + step + off * .06; Follow(tick, Math.Min(100, step)); scene.Draw(tick, 0); Region(false); Frames++; Busy += Now - began - (gpu.Waited - idle);
                } else MsgWaitForMultipleObjectsEx(0, IntPtr.Zero, 60, 0x4ff, 4);
                trouble = 0;
            } catch (Exception e) { Log(e); if (++trouble > 5) throw; lost = true; Thread.Sleep(500 * trouble); }
        }
        if (seen && !Hidden) try { scene.Here = false; for (int i = 0; i < 200 && !scene.Gone; i++) { Wait(quick); scene.Draw(Now, 0); } } catch (Exception e) { Log(e); }
        ShowWindow(show, 0); ShowWindow(touch, 0); Flush(); UnregisterHotKey(touch, 1); DestroyWindow(show); DestroyWindow(touch); gpu.Dispose();
    }
}
}
'@
