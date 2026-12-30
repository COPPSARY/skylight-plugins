# What is on the desktop: the clock, the last songs, the cover, the words and the player. C#, like gpu.ps1.
# Places are for a screen of 1920 by 1080, and grow along with it.
@'
namespace Lyr {
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Drawing2D; using System.Globalization; using System.Linq; using System.Threading; using System.Text.RegularExpressions;

public class Look {
    // style: 0 on a ball and flying, 1 plain in white, 2 plain in green.
    public int style; public string place = "middle"; public bool clock = true, list = true, bar = true, glow = true; public double dark = .45;
    // Whether the cover and the song that plays lie on glass too.
    public bool panes;
}
public class Hit { public string id, piece; public PointF[] at; }

public class Scene {
    class Glyph { public Tex sharp, soft; public double x, y, w, h, wide; }
    class Label { public Tex sharp, soft; public double w, h; }
    class Put { public Word w; public double x, y, size, mid; }
    class Block { public List<Put> all; public double gone; }

    readonly Gpu g; readonly double S, ox, oy; readonly Mat flat; public Look look = new Look();
    public Song song; public double clock, volume = .7, mx, my; public bool playing, muted, full, browse, quiet, knob;
    public Dictionary<string, PointF> moved = new Dictionary<string, PointF>();
    public List<Hit> hits = new List<Hit>(); public string hover = ""; public string time = "", date = ""; public Tex wall; public int screens = 1;
    // How soon it has to be drawn again: 2 at once, 1 every other time, 0 not at all.
    public int Pace;
    double last, sway, thick, tx, ty; Col[] ink = (Col[])Inks.None.Clone(); static readonly Col White = new Col(1, 1, 1), Black = new Col(0, 0, 0);
    readonly Ani desk = new Ani(1), room = new Ani(1), black = new Ani(0), flying = new Ani(0), page = new Ani(0), paged = new Ani(0), bar = new Ani(0, 0), barOn = new Ani(1), say = new Ani(1), sayAt = new Ani(50, 0), there = new Ani(0), idle = new Ani(0), wallOn = new Ani(0), light = new Ani(0), pick = new Ani(0);
    List<Block> blocks = new List<Block>(); Word[] sheet; List<Put> small_ = new List<Put>(), large = new List<Put>(), smallOld = new List<Put>(), largeOld = new List<Put>(); double turned = -9999; int shown = -1; Word[] of; RectangleF from = new RectangleF(1000, 360, 430, 400);
    readonly double[][] dust = new double[70][];

    public Scene(Gpu g) {
        this.g = g; S = g.S; ox = (g.W / S - 1920) / 2; oy = (g.H / S - 1080) / 2; flat = new Mat().Move(ox, oy, 0);
        var r = new Random(7); for (int i = 0; i < dust.Length; i++) dust[i] = new[] { (r.NextDouble() - .5) * 2600, (r.NextDouble() - .5) * 1700, r.NextDouble() * 9 };
    }

    static double Clamp(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
    static double Ease(double x) { return x <= 0 ? 0 : x >= 1 ? 1 : x < .5 ? 8 * x * x * x * x : 1 - 8 * Math.Pow(1 - x, 4); }
    // The softest start and end.
    static double Glide(double x) { return x <= 0 ? 0 : x >= 1 ? 1 : x * x * x * (x * (x * 6 - 15) + 10); }
    static Col Mix(Col a, Col b, double f) { return Col.Mix(a, b, f); }

    // --- Pictures that are kept while they are used.
    class Kept { public object it; public Tex[] all; public double used; }
    readonly Dictionary<string, Kept> kept = new Dictionary<string, Kept>(); double swept;
    T Keep<T>(string key, Func<T> make, Func<T, Tex[]> parts) where T : class {
        Kept k; if (!kept.TryGetValue(key, out k)) { var it = make(); kept[key] = k = new Kept { it = it, all = parts(it) }; }
        k.used = Ani.Now; return (T)k.it;
    }
    void Sweep() {
        if (Ani.Now - swept < 1000) return; swept = Ani.Now;
        foreach (var old in kept.Where(k => Ani.Now - k.Value.used > 6000).ToList()) { foreach (var t in old.Value.all) g.Drop(t); kept.Remove(old.Key); }
    }

    // Making the letters of a word takes some milliseconds, in which nothing would move. So those that come soon are made on a thread of their own.
    class Made { public Glyph it; public Raw sharp, soft; }
    readonly Dictionary<string, Made> ready = new Dictionary<string, Made>(); readonly HashSet<string> asked = new HashSet<string>(); readonly Queue<string[]> todo = new Queue<string[]>(); Thread maker;
    void Prepare(string set, string t) {
        var key = set + "|" + t; lock (ready) { if (ready.ContainsKey(key) || !asked.Add(key)) return; todo.Enqueue(new[] { set, t }); Monitor.Pulse(ready); }
        if (maker == null) { maker = new Thread(Work) { IsBackground = true, Priority = ThreadPriority.BelowNormal }; maker.Start(); }
    }
    void Work() {
        while (true) {
            string[] one; lock (ready) { while (todo.Count == 0) { if (!Monitor.Wait(ready, 20000) && todo.Count == 0) { maker = null; return; } } one = todo.Dequeue(); }
            Made made = null; try { made = Make(one[0], one[1], S); } catch (Exception) { } lock (ready) { asked.Remove(one[0] + "|" + one[1]); if (ready.Count > 60) ready.Clear(); if (made != null) ready[one[0] + "|" + one[1]] = made; }
        }
    }
    bool Ready(string key) { lock (ready) return ready.ContainsKey(key); }
    Glyph Letters(string set, string t) {
        return Keep(set + "|" + t, () => {
            Made made; lock (ready) { if (ready.TryGetValue(set + "|" + t, out made)) ready.Remove(set + "|" + t); } if (made == null) made = Make(set, t, S);
            made.it.sharp = g.Upload(made.sharp, true); if (made.soft != null) made.it.soft = g.Upload(made.soft, true); return made.it;
        }, m => m.soft == null ? new[] { m.sharp } : new[] { m.sharp, m.soft });
    }
    static Made Make(string set, string t, double S) {
            float wide; double between = set == "ball" ? -6 : set == "fly" ? -24 : set == "white" ? -12 : 0, pad = set == "fly" ? 30 : 110;
            using (var path = Shapes.Word(set == "plain" ? set : "round", t, (float)between, out wide)) {
                var b = path.PointCount > 0 ? path.GetBounds() : new RectangleF(0, -500, 10, 10);
                var made = new Glyph { x = b.X - pad, y = b.Y - pad, w = b.Width + 2 * pad, h = b.Height + 2 * pad, wide = wide };
                Action<Graphics> draw = to => {
                    to.TranslateTransform((float)-made.x, (float)-made.y); to.FillPath(Brushes.White, path);
                    if (set == "fly") using (var pen = new Pen(Color.White, 8)) { pen.LineJoin = LineJoin.Round; to.DrawPath(pen, path); }
                };
                double k = Math.Min((set == "plain" ? .25 : .3) * S, 4000 / made.w);
                return new Made { it = made, sharp = set == "plain" ? Gpu.Softened(made.w, made.h, k, 1, draw) : Gpu.Painted(made.w, made.h, k, true, draw), soft = set == "fly" ? null : Gpu.Softened(made.w, made.h, Math.Min(.06 * S, k), 2, draw) };
            }
    }

    const double Pad = 14;
    Label Text(string s, double size, bool bold, double most) {
        return Keep("text|" + size + bold + most + "|" + s, () => {
            using (var font = Shapes.Font(s, bold ? "Segoe UI Semibold" : "Segoe UI", (float)(Shapes.Khmer(s) ? size * .9 : size))) using (var how = new StringFormat(StringFormat.GenericTypographic)) {
                how.FormatFlags |= StringFormatFlags.NoWrap; how.Trimming = StringTrimming.EllipsisCharacter; SizeF big;
                using (var b = new Bitmap(1, 1)) using (var m = Graphics.FromImage(b)) { m.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAlias; big = m.MeasureString(s, font, 100000, how); }
                double w = Math.Min(Math.Ceiling(big.Width) + 1, most), h = Math.Ceiling(big.Height); var made = new Label { w = w, h = h };
                Action<Graphics> draw = to => to.DrawString(s, font, Brushes.White, new RectangleF((float)Pad, (float)Pad, (float)w, (float)h + 4), how);
                made.sharp = g.Paint(w + 2 * Pad, h + 2 * Pad, S * 1.6, true, draw); made.soft = g.Soft(w + 2 * Pad, h + 2 * Pad, S * .5, 2, draw); return made;
            }
        }, m => new[] { m.sharp, m.soft });
    }
    // x is the left, the middle or the right of the text, y the middle of its line.
    double Say(Mat m, string s, double x, double y, double size, bool bold, Col c, double a, double most, int side, double shadow) {
        if (string.IsNullOrEmpty(s) || a < .004) return 0; var t = Text(s, size, bold, most); x -= side * t.w / 2 + Pad; y -= t.h / 2 + Pad;
        if (shadow > 0) g.Letters(m, t.soft, x, y + 1, Black, a * shadow);
        g.Letters(m, t.sharp, x, y, c, a); return t.w;
    }
    // An icon of 24 or 32 units, as lines, or filled where a part starts with *.
    void Icon(Mat m, string id, string[] parts, double box, double x, double y, double size, double a) {
        var t = Keep("icon|" + id, () => g.Paint(box, box, size / box * S * 2, true, to => {
            foreach (var one in parts) using (var path = new GraphicsPath()) {
                Shapes.Add(path, one.TrimStart('*'), 0, 0, false); if (one[0] == '*') to.FillPath(Brushes.White, path);
                if (one[0] != '*' || box == 24) using (var pen = new Pen(Color.White, 2.4f)) { pen.StartCap = pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round; to.DrawPath(pen, path); }
            }
        }), i => new[] { i });
        g.Letters(m, t, x, y, size, size, White, a, 0);
    }
    Tex Cover(Song s) {
        if (s.cover == null) return null;
        return Keep("cover|" + s.coverKey + s.Key, () => g.Paint(224, 232, S * 1.5, false, to => {
            to.InterpolationMode = InterpolationMode.HighQualityBicubic; double k = Math.Max(224.0 / s.cover.Width, 232.0 / s.cover.Height), w = s.cover.Width * k, h = s.cover.Height * k;
            using (var all = new System.Drawing.Imaging.ImageAttributes()) { all.SetWrapMode(WrapMode.TileFlipXY); to.DrawImage(s.cover, new[] { new PointF((float)(112 - w / 2), (float)(116 - h / 2)), new PointF((float)(112 + w / 2), (float)(116 - h / 2)), new PointF((float)(112 - w / 2), (float)(116 + h / 2)) }, new RectangleF(0, 0, s.cover.Width, s.cover.Height), GraphicsUnit.Pixel,
                all); }
        }), t => new[] { t });
    }
    void Art(Mat m, Song s, double x, double y, double w, double h, double r, double bright, double a) {
        var t = Cover(s); if (t != null) { g.Picture(m, t, x, y, w, h, r, bright, a); return; }
        g.Plate(m, x, y, w, h, r, Mix(Black, s.ink[1], .55 * bright), a, Mix(Black, s.ink[0], .35 * bright), a, 0, 0);
        Icon(m, "note" + (int)w, new[] { "M9 18L9 6L19 4L19 16", "*M9 18Q9 20.500 6.500 20.500Q4 20.500 4 18.500Q4 16.500 6.500 16.500Q9 16.500 9 18Z", "*M19 16Q19 18.500 16.500 18.500Q14 18.500 14 16.500Q14 14.500 16.500 14.500Q19 14.500 19 16Z" }, 24, x + w * .3, y + h * .3, w * .4, .7 * a);
    }

    // --- Where things are.
    PointF Home(string piece) {
        bool l = look.place == "left", r = look.place == "right";
        switch (piece) { case "clock": return new PointF(770, 62); case "queue": return new PointF(l ? 1294 : 196, 338); case "main": return new PointF(l ? 110 : r ? 850 : 640, 398); default: return new PointF(l ? 110 : r ? 850 : 640, 822); }
    }
    static SizeF Size(string piece) { switch (piece) { case "clock": return new SizeF(380, 273); case "queue": return new SizeF(430, 642); case "main": return new SizeF(1010, 400); default: return new SizeF(1000, 70); } }
    public PointF Place(string piece) { var p = Home(piece); PointF d; return moved.TryGetValue(piece, out d) ? Fit(piece, p.X + d.X, p.Y + d.Y) : p; }
    static PointF Fit(string piece, double x, double y) { var s = Size(piece); return new PointF((float)Clamp(x, 20, 1900 - s.Width * (piece == "queue" ? .7 : 1)), (float)Clamp(y, 48, 1020 - s.Height)); }
    public void Drag(string piece, double x, double y) { var h = Home(piece); var p = Fit(piece, x, y); moved[piece] = new PointF(p.X - h.X, p.Y - h.Y); }

    PointF[] Corners(Mat m, double x, double y, double w, double h) {
        var r = new PointF[4]; for (int i = 0; i < 4; i++) { double X, Y, Z; m.At(x + (i == 1 || i == 2 ? w : 0), y + (i > 1 ? h : 0), out X, out Y, out Z); if (Z < .05) return null; r[i] = new PointF((float)(X / Z * S), (float)(Y / Z * S)); }
        return r;
    }
    void Touch(string id, string piece, Mat m, double x, double y, double w, double h) { var c = Corners(m, x, y, w, h); if (c != null) hits.Add(new Hit { id = id, piece = piece, at = c }); }
    public static bool Inside(PointF[] p, double x, double y) {
        bool inside = false; for (int i = 0, j = 3; i < 4; j = i++) if ((p[i].Y > y) != (p[j].Y > y) && x < (p[j].X - p[i].X) * (y - p[i].Y) / (p[j].Y - p[i].Y) + p[i].X) inside = !inside;
        return inside;
    }
    public Hit Under(double x, double y) { for (int i = hits.Count - 1; i >= 0; i--) if (Inside(hits[i].at, x, y)) return hits[i]; return null; }

    // --- The plain words are used for a title without lyrics too, as there is nothing to fly past.
    int Style { get { return full && look.style == 0 && song != null && song.state != "found" ? 1 : look.style; } }
    public void Open(bool on) {
        if (full == on) return; full = on; browse = false; int style = Style;
        desk.To(500, on ? 0 : 1); room.To(900, on ? 1.35 : 1); black.To(900, on ? style == 0 ? 1 : .45 : 0); flying.To(700, on && style == 0 ? 1 : 0);
        page.To(500, on && style > 0 ? 1 : 0); paged.To(900, on ? 1 : 0); wallOn.To(on ? 500 : 900, on && style > 0 ? 1 : 0); bar.To(900, on ? -180 - (Place("bar").X - 640) : 0, on ? 118 - (Place("bar").Y - 822) : 0); if (!on) quiet = false;
    }

    // It comes in part by part when the desktop is in sight again, and goes the same way, only faster. In milliseconds.
    const double Arrive = 950, Leave = 300; double come = Arrive; public bool Here = true; public string Note; public bool Gone { get { return !Here && come <= 0; } }
    public void Hide() { come = 0; }
    double Come(double wait) { return Ani.Calm ? 1 : Glide((come - wait) / 700); }

    // Draws it all. now is in milliseconds.
    public void Draw(double now, int every) {
        double dt = Clamp(now - last, 0, 100); last = now; frame = Math.Min(dt, 60); Ani.Now = now; Ani.Moving = false; hits.Clear(); if (playing && !Ani.Calm) sway += dt; bool settle = false;
        var want = song == null ? Inks.None : song.ink; double f = 1 - Math.Exp(-dt / 300);
        for (int i = 0; i < 3; i++) { var c = Mix(ink[i], want[i], f); if (Math.Abs(c.r - want[i].r) + Math.Abs(c.g - want[i].g) + Math.Abs(c.b - want[i].b) > .01) settle = true; ink[i] = c; }
        double thickTo = full && Style == 0 ? 1 : 0; thick += (thickTo - thick) * (1 - Math.Exp(-dt / 260)); if (Math.Abs(thick - thickTo) > .004) settle = true;
        if (Ani.Calm) mx = my = 0; double lag = 1 - Math.Exp(-dt / 240); tx += (mx - tx) * lag; ty += (my - ty) * lag; if (Math.Abs(tx - mx) + Math.Abs(ty - my) > .004) settle = true;
        there.To(500, song == null ? 0 : 1); idle.To(500, song == null && Link != Spotify.Is.Unknown ? 1 : 0); light.To(900, look.glow && song != null ? 1 : 0); barOn.To(600, song != null && (full ? !quiet : look.bar) ? 1 : 0); say.To(500, browse ? 0 : 1); sayAt.To(900, browse ? -300 : 50, browse ? 1 : 0);
        bool fresh = Here && come <= 0; if (come < Arrive && Here || come > 0 && !Here) { come = Clamp(come + Math.Min(dt, 34) * (Here ? 1 : -Arrive / Leave), 0, Arrive); Ani.Moving = true; } g.Seen = Glide(come / 620);
        Speak(now); if (fresh) { blocks.RemoveAll(b => b.gone > 0); smallOld = new List<Put>(); largeOld = new List<Put>(); }

        g.Begin(); g.Time = sway / 1000; g.Thick = thick; g.LightOn = light[0]; double wide = g.W / S, tall = g.H / S;
        if (wallOn[0] > 0 && wall != null) g.Ready(new Mat(), wall, 0, 0, wide, tall, wallOn[0]);
        g.Plate(new Mat(), -2, -2, wide + 4, tall + 4, 0, Col.Hex(0x04050f), look.dark);
        if (black[0] > 0) g.Plate(new Mat(), -2, -2, wide + 4, tall + 4, 0, Col.Hex(0x020206), black[0] * (wall == null && Style > 0 ? 1.9 : 1));
        g.Light(new Mat(), wide, tall);
        if (full) Touch("back", null, new Mat(), 0, 0, wide, tall);
        if (desk[0] > 0) {
            g.Alpha = desk[0]; double k = room[0];
            var eye = flat.Move(960, 540, 0).Size(k, k).Move(-960, -540, 0).Mul(Mat.Eye(960, 507.6, 1150));
            var world = eye.Move(960, 540, 0).TurnY(tx * 3.2).TurnX(-ty * 2.2).Move(-960, -540, 0);
            if (look.clock) Clock(world.Move(0, (Come(0) - 1) * 18, 0)); if (look.list) Queue(world.Move((1 - Come(80)) * (look.place == "left" ? 44 : -44), 0, 0)); if (there[0] > 0 && song != null) { g.Alpha = desk[0] * there[0]; Main(world.Move(0, (1 - Come(140)) * 26, 0), now); }
            g.Alpha = desk[0]; if (idle[0] > 0) Idle(world.Move(0, (1 - Come(140)) * 26, 0), now);
            g.Alpha = 1;
        }
        if (flying[0] > 0 && song != null) { g.Alpha = flying[0]; Fly(dt); }
        if (page[0] > 0 && song != null) Page();
        g.Alpha = 1; if (barOn[0] > 0 && song != null) Bar(); if (full && Note != null) Say(new Mat(), Note, wide / 2, tall * .08, tall * .026, true, White, .9, wide * .6, 1, .7);
        g.End(ink[0], ink[1], ink[2], every); Ahead(); Sweep();
        bool words = playing && song != null && song.words.Any(w => clock > w.at - 270 && clock < w.at + Math.Max(380, w.takes + 380));
        Pace = Ani.Moving || settle || words || playing && full || blocks.Any(b => b.gone > 0) ? 2 : playing || Typing ? 1 : 0;
    }

    void Clock(Mat world) {
        var p = Place("clock"); var m = world.Move(p.X, p.Y, -60); if (time.Length == 0) return;
        Say(m, date, 190, 13, 19, true, ink[0], 1, 420, 1, 0);
        for (int n = 0; n < 2; n++) {
            float pen = n == 0 ? 15 : 8.5f; var t = Keep("clock|" + n + time, () => g.Paint(480, 260, S * 1.4, true, to => {
                double x = 240 - (time.Sum(c => c == ':' ? 34 : 98) - 22) / 2.0;
                using (var path = new GraphicsPath()) using (var ink_ = new Pen(Color.White, pen)) {
                    foreach (char c in time) { if (c == ':') { Shapes.Add(path, "M2 78L2 79M2 152L2 153", (float)x, 12, false); x += 34; } else { Shapes.Add(path, Shapes.All["clock"][c].path, (float)x, 12, true); x += 98; } }
                    ink_.StartCap = ink_.EndCap = LineCap.Round; ink_.LineJoin = LineJoin.Round; to.DrawPath(ink_, path);
                }
            }), i => new[] { i });
            g.Letters(m, t, -50, 25, 480, 260, n == 0 ? ink[0] : Mix(Col.Hex(0x0a0a1a), ink[0], .45), 1, 0);
        }
        Touch("clock", "clock", m, 0, 0, 380, 273);
    }

    // The songs of the album from the one that plays on, those that were played last, or what was searched for.
    // Tab says which: 0 the album, 1 what comes next, 2 played last, 3 played most. Those of 1 to 3 are in Tabbed, and Sub says where they are from. Doing is what the song that was clicked waits for.
    public int Tab, TabbedBy; public List<Row> Tabbed = new List<Row>(); public string Sub = "", Doing; public Spotify.Is Link; static readonly string[] Tabs = { "Album", "Up next", "Recent", "Top" }, Heads = { "", "Up next", "Recently played", "Most played" };
    public List<Row> Lines = new List<Row>(); public Row Going; object listed; readonly Ani seen = new Ani(1), find = new Ani(0), thumb = new Ani(0);
    public bool Searching, Typing; public string Query = "", Finding = ""; public List<Row> Results; public int Picked = -1; public double TypedAt;
    // rolled is where the list should be, in rows, and at_ where it is. It follows like something heavy on a spring. Past an end it gives a little, and comes back.
    double rolled, at_, speed, most, rolledAt = -9999, frame;
    public void Roll(double rows) {
        double to = rolled + rows, end = rows > 0 ? most : 0; bool past = rows > 0 ? to > end : to < end; rolledAt = Ani.Now;
        if (!past) rolled = to; else { bool was = rows > 0 ? rolled > end : rolled < end; rolled = end + Clamp(was ? rolled - end + rows * .35 : (to - end) * .35, -.85, .85); }
    }
    // Brings a row into sight.
    public void Reach(int row) { rolledAt = Ani.Now; if (row < rolled) rolled = row; else if (row > rolled + 3) rolled = Math.Min(most, row - 3); }
    void Rolling(double dt) {
        double edge = Clamp(rolled, 0, most); if (Ani.Calm) { rolled = at_ = edge; speed = 0; return; }
        rolled += (edge - rolled) * (1 - Math.Exp(-dt / 95)); if (Math.Abs(rolled - edge) < .002) rolled = edge;
        const double Pull = .0145; double off = at_ - rolled, k = (speed + Pull * off) * dt, e = Math.Exp(-Pull * dt); at_ = rolled + (off + k) * e; speed = (speed - Pull * k) * e;
        if (Math.Abs(at_ - rolled) < .001 && Math.Abs(speed) < .00002 && rolled == edge) { at_ = rolled; speed = 0; } else Ani.Moving = true;
    }
    bool Order() {
        Lines.Clear(); if (Searching) { if (Results != null) Lines.AddRange(Results); else if (Query.Trim().Length == 0) foreach (var s in Recent.All) Lines.Add(s.Row); return false; }
        if (Tab > 0) { if (Tab == 1 && song != null) Lines.Add(song.Row); Lines.AddRange(Tabbed); return Tab == 1 && song != null; }
        var album = song == null ? null : song.list; if (album == null) { foreach (var s in Recent.All) Lines.Add(s.Row); return song != null && Recent.All.Count > 0 && Recent.All[0] == song; }
        int at = At(album, song); if (at < 0) Lines.Add(song.Row); for (int i = 0; i < album.rows.Count; i++) Lines.Add(album.rows[(Math.Max(0, at) + i) % album.rows.Count]); return true;
    }
    public static int At(Album album, Song s) { int at = album.rows.FindIndex(r => Lyrics.Same(r.title, s.title, s.by)); return at < 0 && album.real && s.no > 0 && s.no <= album.rows.Count && Lyrics.Bare(album.rows[s.no - 1].title).Length == 0 ? s.no - 1 : at; }
    static readonly string[] Glass_ = { "M17 10.500Q17 13.192 15.096 15.096Q13.192 17 10.500 17Q7.808 17 5.904 15.096Q4 13.192 4 10.500Q4 7.808 5.904 5.904Q7.808 4 10.500 4Q13.192 4 15.096 5.904Q17 7.808 17 10.500Z", "M15.400 15.400L20 20" };
    // Where songs are typed. It opens from the icon to the left.
    void Field(Mat m, double f, double had) {
        double w = 44 + 386 * f, x = 430 - w; g.Alpha = had * Clamp(f * 1.6, 0, 1); g.Glass(m, x, 2, w, 46, 23, Glass(), 1, Behind); Touch("field", "queue", m, x, 2, w, 46);
        g.Alpha = had * Clamp(f * 2 - 1, 0, 1); if (g.Alpha <= 0) return; Icon(m, "search", Glass_, 24, x + 15, 15, 20, .75);
        // Of a long text the end is shown, as that is where it goes on.
        var t = Query.Length > 30 ? "\u2026" + Query.Substring(Query.Length - 29).TrimStart() : Query; double end = 0;
        if (t.Length == 0) Say(m, "Search for a song", x + 48, 25, 18, false, White, .55, 320, 0, 0); else end = Say(m, t, x + 48, 25, 18, false, White, 1, 324, 0, 0) + (t.Length - t.TrimEnd(' ').Length) * 5;
        if (Typing && (Ani.Now - TypedAt) % 1060 < 580) g.Plate(m, x + 48 + Math.Min(end, 326) + 1, 14, 2, 22, 1, White, 1);
        if (hover == "unsearch") g.Plate(m, 388, 7, 36, 36, 18, White, .19); Icon(m, "close", new[] { "M6 6L18 18", "M18 6L6 18" }, 24, 397, 16, 18, .85); Touch("unsearch", "queue", m, 384, 5, 44, 40);
    }
    void Queue(Mat world) {
        bool on = Order(); if (Lines.Count == 0 && !Searching && Tab == 0) return; var album = song == null || Searching || Tab > 0 ? null : song.list; object now = Searching && Results != null ? Results : !Searching && Tab > 0 ? Tabs[Tab] : album == null ? (object)Recent.All : album; bool last_ = album == null && Tab == 0;
        if (now != listed) { listed = now; foreach (var r in Lines) r.placed = false; seen.Set(0); seen.To(Searching ? 450 : 800, 1); rolled = at_ = speed = 0; }
        bool right = look.place == "left"; var p = Place("queue"); double side = right ? 430 : 0, had = g.Alpha, shown = had * seen[0], f = find.To(520, Searching ? 1 : 0)[0];
        var m = world.Move(p.X + side, p.Y + 270, 70).TurnY(right ? -42 : 42).Move(-side, -270, 0); Touch("queue", "queue", m, 0, 0, 430, 56);
        if (f < 1) {
            g.Alpha = shown * Clamp(1 - f * 1.6, 0, 1); double left = 16, wide = 370; if (last_) { left = 96; for (int i = Math.Min(3, Recent.All.Count) - 1; i >= 0; i--) Art(m, Recent.All[i], 16 + (2 - i) * 15, (2 - i) * 7, 34, 34, 6, 1, 1); }
            Say(m, Tab > 0 ? Heads[Tab] : last_ ? "Recently played" : album == null ? "" : album.name, left, 13, 21, true, White, 1, wide - left, 0, .7);
            Say(m, Note != null ? Note : Tab > 0 ? Sub : album == null ? "Pick one to hear it again" : album.real ? album.by + "  \u00b7  " + album.rows.Count + " songs" : album.by, left, 38, 16, false, White, .75, wide - left, 0, .7);
            g.Alpha = had * Clamp(1 - f * 2, 0, 1); if (hover == "search") g.Plate(m, 384, 5, 40, 40, 20, White, .19); Icon(m, "search", Glass_, 24, 393, 14, 22, .95); if (!Searching) Touch("search", "queue", m, 382, 3, 44, 44);
        }
        // The other lists. What is below them moves up while something is searched for.
        if (f < 1) {
            g.Alpha = had * Clamp(1 - f * 2, 0, 1); double x = 12;
            for (int i = 0; i < 4; i++) {
                double w = new[] { 72, 84, 78, 56 }[i]; string id = "tab:" + i; if (i == Tab || hover == id) g.Plate(m, x, 60, w, 28, 14, White, i == Tab ? .24 : .12);
                Say(m, Tabs[i], x + w / 2, 73, 15, i == Tab, White, i == Tab ? 1 : .75, w, 1, .7); if (!Searching) Touch(id, "queue", m, x, 58, w, 32); x += w + 6;
            }
        }
        if (f > 0) Field(m, f, had);
        string status = !Searching ? "" : Note ?? Finding; g.Alpha = had * f; if (status.Length > 0) Say(m, status, 18, 70, 16, false, White, .75, 400, 0, .7);
        m = m.Move(0, 42 * (1 - f), 0); pick.To(Searching ? 260 : 900, on ? 1 : 0); g.Alpha = had;
        if (pick[0] > 0) {
            var up = m.Move(0, 0, 34); g.Alpha = had * pick[0]; g.Shadow(up, -12, 82, 470, 80, 17, 40, .6);
            if (look.panes) g.Glass(up, -12, 60, 470, 80, 17, Glass(), 1, Behind);
            else g.Plate(up, -12, 60, 470, 80, 17, Mix(Col.Hex(0xa7a3a0), ink[0], .34), .92, Mix(Col.Hex(0x6f6c70), ink[0], .22), .88, 1, 1);
        }
        g.Alpha = shown; double first = on ? 154 : status.Length > 0 ? 92 : 70; int above = on ? 1 : 0; most = Math.Max(0, (first + (Lines.Count - 1 - above) * 66 - 352) / 66); Rolling(frame);
        double held = Clamp(at_, 0, most), over = at_ - held, more = Clamp((most - at_) / 1.2, 0, 1);
        for (int i = Lines.Count - 1; i >= 0; i--) {
            var s = Lines[i]; bool top = on && i == 0; double y = top ? 69 : first + (i - above) * 66; if (!s.placed) { s.at.Set(y); s.placed = true; } s.at.To(900, y);
            // They fade out where more follow, and where they roll below the one that plays. At an end all of them give, those nearest to it the most.
            y = s.at[0]; if (!top) { double near = Clamp((i - above - held) / 4, 0, 1); y -= (held + over * (.45 + .55 * (over > 0 ? near : 1 - near))) * 66; }
            double a = top ? 1 : Clamp(1 + (y - first) / 50, 0, 1) * (1 - Clamp((y - 280) / 260, 0, 1) * (.25 + .75 * more)); if (y > 420) a *= Clamp((540 - y) / 120, 0, 1); if (a < .02) continue;
            var row = m.Move(0, 0, top ? 36 : 0); string id = "row:" + i; if (hover == id || s == Going || Searching && i == Picked) g.Plate(row, 0, y, 430, 62, 14, White, (hover == id && s != Going ? .1 : .2) * a);
            if (s.none) a *= .4; var cover = top ? song : s.song ?? s.art; if (cover != null) Art(row, cover, 18, y + 7, 48, 48, 7, 1, a); else Say(row, s.no.ToString(), 42, y + 31, 18, true, White, .6 * a, 60, 1, .7);
            Say(row, s.title, 84, y + 19, 20, true, White, a, 330, 0, top ? 0 : .7); Say(row, s == Going && Doing != null ? Doing : s.by, 84, y + 43, 16, false, White, .75 * a, 330, 0, top ? 0 : .7); if (a > (s.none ? .12 : .3)) Touch(id, "queue", row, 0, y, 430, 62);
        }
        thumb.To(thumb[0] < .5 && last - rolledAt < 900 ? 200 : 500, most > 0 && last - rolledAt < 900 ? 1 : 0); if (last - rolledAt < 1000) Ani.Moving = true;
        if (thumb[0] > 0) { double all = 352 + 62 - first, big = all * all / (all + most * 66), sunk = Math.Abs(over) * 40; big = Math.Max(24, big - sunk); g.Alpha = had * thumb[0]; g.Plate(m, right ? -9 : 436, first + (all - big) * (most > 0 ? held / most : 0), 4, big, 2, White, .45); }
        g.Alpha = had;
    }

    // Where the words are, while nothing plays: what the matter is, and a button for it.
    void Idle(Mat world, double now) {
        var p = Place("main"); var m = world.Move(p.X + 235, p.Y + 110, 0); string title = "Nothing is playing", text = "Go on where you were, or pick a song", button = "Play"; double had = g.Alpha; g.Alpha = had * idle[0];
        switch (Link) {
            case Spotify.Is.Closed: title = "Spotify is closed"; text = "Pick a song and it opens by itself. Other music apps work too"; button = "Open Spotify"; break;
            case Spotify.Is.Opening: title = "Opening Spotify\u2026"; text = "This takes a few seconds"; button = null; break;
            case Spotify.Is.LoggedOut: title = "Log in to Spotify first"; text = "Then come back here"; button = "Show Spotify"; break;
            case Spotify.Is.Missing: case Spotify.Is.Old: text = "Play a song in any app"; button = null; break;
        }
        if (Note != null) text = Note; else if (Doing != null && Going != null && Link != Spotify.Is.Opening) text = Going.title;
        g.Shadow(m, 0, 24, 540, 148, 26, 44, .5); g.Glass(m, 0, 0, 540, 148, 26, Glass(), 1, Behind); Touch("idle", "main", m, 0, 0, 540, 148); double most = button == null ? 480 : 330;
        Icon(m, "note", new[] { "M9 18L9 6L19 4L19 16", "*M9 18Q9 20.500 6.500 20.500Q4 20.500 4 18.500Q4 16.500 6.500 16.500Q9 16.500 9 18Z", "*M19 16Q19 18.500 16.500 18.500Q14 18.500 14 16.500Q14 14.500 16.500 14.500Q19 14.500 19 16Z" }, 24, 24, 20, 22, .85);
        Say(m, title, 58, 31, 21, true, White, 1, most - 20, 0, 0); Say(m, text, 26, 72, 16, false, White, .75, 488, 0, 0);
        if (Link == Spotify.Is.Opening) { double at = (now / 1300) % 1, a = Ani.Calm ? 0 : Glide(at); g.Plate(m, 26, 114, 488, 4, 2, White, .19); g.Plate(m, 26 + a * 368, 114, 120, 4, 2, White, .95); if (!Ani.Calm) Ani.Moving = true; }
        if (button != null) { double w = button.Length * 8.6 + 44; var b = m.Move(516 - w, 97, 14); g.Plate(b, 0, 0, w, 36, 18, White, hover == "connect" ? 1 : .88); Say(b, button, w / 2, 17, 15, true, Col.Hex(0x101116), 1, w, 1, 0); Touch("connect", "main", b, 0, 0, w, 36); }
        g.Alpha = had;
    }

    void Main(Mat world, double now) {
        var p = Place("main"); var m = world.Move(p.X, p.Y, 0); var all = Recent.All.Contains(song) ? Recent.All : new List<Song> { song }; int n = all.Count, at = all.IndexOf(song);
        var order = new List<KeyValuePair<double, Song>>();
        for (int i = 0; i < n; i++) {
            double d = i - at; if (d > n / 2.0) d -= n; if (d < -n / 2.0) d += n; double far = Math.Abs(d), way = Math.Sign(d); bool on = far == 0 || browse && far < 3;
            if (browse) all[i].card.To(900, 362 + way * (far > 0 ? 196 + (far - 1) * 150 : 0), far > 0 ? -40 - far * 95 : 70, -way * (30 + far * 8), on ? 1 : 0, far > 0 ? 1 - .2 * far : 1); else all[i].card.To(900, 0, far > 0 ? -120 : 40, far > 0 ? 50 : 15, on ? 1 : 0, 1);
            order.Add(new KeyValuePair<double, Song>(far, all[i]));
        }
        foreach (var one in order.OrderByDescending(o => o.Key)) {
            var s = one.Value; double a = s.card[3], b = s.card[4]; if (a <= 0) continue; var c = m.Move(143 + s.card[0], 187, s.card[1]).TurnY(s.card[2]).Move(-123, -161, 0); var tint = one.Key == 0 ? ink[0] : s.ink[0];
            g.Shadow(c, 0, 30, 246, 322, 22, 52, .6 * a); if (look.panes) g.Glass(c, 0, 0, 246, 322, 22, Glass(), a, Behind * b); else g.Plate(c, 0, 0, 246, 322, 22, Mix(Black, Mix(Col.Hex(0xaaa6a4), tint, .32), b), a, Mix(Black, Mix(Col.Hex(0x5c595e), tint, .22), b), a, 1, 0);
            Art(c, s, 11, 11, 224, 232, 13, b, a); Say(c, s.title, 123, 266, 19, true, White, a * b, 218, 1, 0); Say(c, s.by, 123, 291, 15, false, White, .8 * a * b, 218, 1, 0);
            if (one.Key == 0 || browse && one.Key < 3) Touch(one.Key == 0 ? "card" : "song:" + all.IndexOf(s), "main", c, 0, 0, 246, 322);
        }
        double z = sayAt[0], turned = sayAt[1], had = g.Alpha; g.Alpha = had * say[0];
        if (say[0] > 0) {
            if (look.style == 0) { var b = m.Move(924, 186, z).TurnY(-30 - 30 * turned).Move(-640, -220, 0); Ball(b, now); if (!browse) Touch("say", "main", b, 70, 40, 500, 360); }
            else { var b = m.Move(826, 160, z).TurnY(-24 - 36 * turned).Move(-430, -200, 0); Plain(b, small_, smallOld); from = Box(b); if (!browse) Touch("say", "main", b, 0, 0, 430, 400); }
        }
        g.Alpha = had; if (Note != null && !look.list) Say(m, Note, 868, 336, 16, false, White, .85, 420, 1, .7);
        string[] ids = screens > 1 ? new[] { "screen", "style", "browse", "open" } : new[] { "style", "browse", "open" };
        for (int k = 0; k < ids.Length; k++) {
            int i = k + 3 - ids.Length; var r = m.Move(846 + i * 54, 350, 20); g.Glass(r, 0, 0, 44, 44, 22, hover == ids[k] ? Mix(Glass(), White, .2) : Glass(), 1, Behind);
            if (i < 0) Icon(r, "screen", new[] { "M4 5L20 5L20 16L4 16Z", "M9 20L15 20", "M8.500 10.500L15 10.500", "M12.500 8L15 10.500L12.500 13" }, 24, 11, 11, 22, 1);
            else if (i == 0) Say(r, "Aa", 22, 21, 17, true, White, 1, 44, 1, 0);
            else if (i == 1) Icon(r, "covers", new[] { "M7 6Q7 4 9 4L15 4Q17 4 17 6L17 18Q17 20 15 20L9 20Q7 20 7 18Z", "M3 7L3 17", "M21 7L21 17" }, 24, 11, 11, 22, 1);
            else Icon(r, "open", new[] { "M14 4L20 4L20 10", "M10 20L4 20L4 14", "M20 4L13 11", "M4 20L11 13" }, 24, 11, 11, 22, 1);
            Touch(ids[k], "main", r, 0, 0, 44, 44);
        }
    }
    // Without a colour of its own the glass takes that of the cover.
    Col Glass() { return g.Pane.tint.HasValue ? g.Pane.tint.Value : Mix(Black, ink[0], .3); }
    double Behind { get { return 1 - look.dark * .8; } }
    RectangleF Box(Mat m) { var c = Corners(m, 0, 0, 430, 400); if (c == null) return from; float l = c.Min(q => q.X), t = c.Min(q => q.Y); return new RectangleF((float)(l / S - ox), (float)(t / S - oy), (float)((c.Max(q => q.X) - l) / S), (float)((c.Max(q => q.Y) - t) / S)); }

    void Bar() {
        var p = Place("bar"); double a = barOn[0]; var m = flat.Move(p.X + bar[0], p.Y + bar[1] + (1 - Come(220)) * 30, 0); g.Alpha = a; double seen = Behind * (1 - black[0]);
        g.Shadow(m, 0, 18, 1000, 70, 35, 40, .5); g.Glass(m, 0, 0, 1000, 70, 35, Glass(), 1, seen); if (a > .5) Touch("bar", "bar", m, 0, 0, 1000, 70);
        string[] ids = { "prev", "play", "next", "mute" }; int[] at = { 16, 68, 120, 790 };
        for (int i = 0; i < 4; i++) {
            if (hover == ids[i]) g.Plate(m, at[i], 12, 46, 46, 23, White, .19); double x = at[i] + 12;
            if (i == 0) Icon(m, "prev", new[] { "*M16 7L16 25L4 16ZM28 7L28 25L16 16Z" }, 32, x, 24, 22, 1);
            else if (i == 1) Icon(m, playing ? "pause" : "play", new[] { playing ? "*M8 6L14 6L14 26L8 26ZM18 6L24 6L24 26L18 26Z" : "*M9 5L9 27L27 16Z" }, 32, x, 24, 22, 1);
            else if (i == 2) Icon(m, "next", new[] { "*M4 7L4 25L16 16ZM16 7L16 25L28 16Z" }, 32, x, 24, 22, 1);
            else {
                Icon(m, "loud", new[] { "*M4 9.500L4 14.500L7.500 14.500L12 18.500L12 5.500L7.500 9.500Z" }, 24, x, 24, 22, 1); bool off = muted || volume <= 0;
                if (off) Icon(m, "loud0", new[] { "M16 9.500L21 14.500", "M21 9.500L16 14.500" }, 24, x, 24, 22, 1);
                else { Icon(m, "loud1", new[] { "M15.500 9.300Q17.600 12 15.500 14.700" }, 24, x, 24, 22, 1); Icon(m, "loud2", new[] { "M18.300 6.600Q22.500 12 18.300 17.400" }, 24, x, 24, 22, volume > .5 ? 1 : .3); }
            }
            if (a > .5) Touch(ids[i], "bar", m, at[i], 12, 46, 46);
        }
        Art(m, song, 192, 12, 46, 46, 8, 1, 1); double w = Say(m, song.title, 252, 29, 16, true, White, 1, 330, 0, 0);
        Say(m, song.by + (song.state == "none" ? "  \u00b7  No synced lyrics" : song.state == "failed" ? "  \u00b7  Lyrics could not be reached" : ""), 252 + w + 8, 30, 14, false, White, .7, 506 - w, 0, 0);
        double done = song.length > 0 ? Clamp(clock / 1000 / song.length, 0, 1) : 0; bool near = hover == "rail"; double thin = near ? 6 : 4;
        g.Plate(m, 252, 48.5 - thin / 2, 514, thin, thin / 2, White, .19); if (done > 0) g.Plate(m, 252, 48.5 - thin / 2, Math.Max(thin, 514 * done), thin, thin / 2, White, 1); if (a > .5) Touch("rail", "bar", m, 252, 40, 514, 18);
        double v = muted ? 0 : volume; bool grip = knob || hover == "volume"; thin = grip ? 6 : 4;
        g.Plate(m, 842, 35 - thin / 2, 124, thin, thin / 2, White, .19); if (v > 0) g.Plate(m, 842, 35 - thin / 2, Math.Max(thin, 124 * v), thin, thin / 2, White, 1);
        if (grip) { g.Shadow(m, 842 + 110 * v, 30, 14, 14, 7, 5, .4); g.Plate(m, 842 + 110 * v, 28, 14, 14, 7, White, 1); } if (a > .5) Touch("volume", "bar", m, 836, 19, 136, 32); g.Alpha = 1;
    }
    // How far along the slider or the line of the song a point on the screen is.
    public double Along(string id, double x) { var p = Place("bar"); double left = p.X + bar[0] + ox + (id == "rail" ? 252 : 842); return Clamp((x / S - left) / (id == "rail" ? 514 : 124), 0, 1); }

    // --- The words of now.
    // A line leaves while the first word of the next one comes, so that they never lie over each other.
    const double Away = 460, Early = 380;
    void Speak(double now) {
        if (song == null || song.words != of) { of = song == null ? null : song.words; shown = -1; sheet = null; foreach (var b in blocks) if (b.gone == 0) b.gone = now; small_ = new List<Put>(); large = new List<Put>(); smallOld = new List<Put>(); largeOld = new List<Put>(); if (of == null) return; }
        blocks.RemoveAll(b => b.gone > 0 && now - b.gone > Away); int line = song.LineAt(clock + Early);
        if (line != shown) { shown = line; foreach (var b in blocks) if (b.gone == 0) b.gone = now; var mine = of.Where(w => w.line == line).ToArray(); if (mine.Length > 0 && look.style == 0) blocks.Add(new Block { all = Rows(mine) }); }
        if (look.style > 0 || page[0] > 0 || full) { var ws = Sheet(clock); if (sheet == null || ws.Length > 0 && (sheet.Length == 0 || ws[0] != sheet[0])) { if (sheet != null) { smallOld = small_; largeOld = large; turned = now; } sheet = ws; small_ = Wide(ws, 430, 400, 4); large = Wide(ws, 1920, 1080, 44); } }
    }
    public void Restyle() { shown = -1; sheet = null; blocks.Clear(); smallOld = new List<Put>(); largeOld = new List<Put>(); }
    Word[] Sheet(double at) { if (of.Length == 0) return of; int n = 0; foreach (var w in of) if (w.at <= at + 280) n = w.order; else break; return of.Where(w => w.order / 2 == n / 2).ToArray(); }
    static bool Backwards(IEnumerable<Word> ws) { return ws.Any(w => w.t.Any(c => c >= 0x0590 && c <= 0x08FF)); }

    // Breaks the line into rows, each as wide as the ball is there. Sizes are in ball units: the ball is 2 across.
    List<Put> Rows(Word[] ws) {
        var gs = ws.Select(w => Letters("ball", w.t)).ToArray(); double row = ws.Any(w => Shapes.Khmer(w.t)) ? 1.24 : .93; int M = ws.Length, n = (int)Clamp(Math.Round(string.Join(" ", ws.Select(w => w.t).ToArray()).Length / 7.5), 1, Math.Min(4, M)); double best = double.MaxValue; int[] cut = null; double[] len = null;
        Func<int, double> gap = i => ws[i].tight ? 14 : 260;
        Action<int, int[]> go = null; go = (left, cuts) => {
            int start = cuts[cuts.Length - 1];
            if (left > 1) { for (int i = start + 1; i <= M - left + 1; i++) go(left - 1, cuts.Concat(new[] { i }).ToArray()); return; }
            var L = new double[n]; for (int r = 0; r < n; r++) { int e = r + 1 < n ? cuts[r + 1] : M; for (int j = cuts[r]; j < e; j++) L[r] += gs[j].wide + (j > cuts[r] ? gap(j) : 0); }
            double mean = L.Average(), c = L.Max() * n + L.Sum(x => (x - mean) * (x - mean)) / 1500; if (c < best) { best = c; cut = cuts; len = L; }
        };
        if (M > 22) { cut = Enumerable.Range(0, n).Select(r => r * M / n).ToArray(); len = Enumerable.Range(0, n).Select(r => Enumerable.Range(cut[r], (r + 1 < n ? cut[r + 1] : M) - cut[r]).Sum(j => gs[j].wide + (j > cut[r] ? gap(j) : 0))).ToArray(); } else go(n, new[] { 0 });
        var size = len.Select((L, i) => { double v = n > 1 ? (i / (n - 1.0) * 2 - 1) * .7 : 0; return Math.Min(n < 3 ? .66 : .54, 1.62 * Math.Sqrt(1 - v * v * .3) / L * 1000); }).ToArray();
        double k = Math.Min(1, 1.72 / (size.Sum() * row)), y = -size.Sum() * row * k / 2; var all = new List<Put>(); bool back = Backwards(ws);
        for (int i = 0; i < n; i++) {
            double s = size[i] * k / 1000, high = size[i] * k * row, x = -len[i] * s / 2, foot = y + high * .8; int e = i + 1 < n ? cut[i + 1] : M;
            for (int q = cut[i]; q < e; q++) { int j = back ? cut[i] + e - 1 - q : q; if (q > cut[i]) x += gap(back ? j + 1 : j) * s; all.Add(new Put { w = ws[j], x = x, y = foot, size = s, mid = x + gs[j].wide * s / 2 }); x += gs[j].wide * s; }
            y += high;
        }
        return all;
    }
    static PointF OnBall(double x, double y, double spin, double nod) {
        double lo = x * .74 + spin, la = y * .76 + nod, c = Math.Cos(la), q = 1 / (2.45 - c * Math.Cos(lo)); return new PointF((float)(320 + c * Math.Sin(lo) * q * 635), (float)(220 + Math.Sin(la) * q * 412));
    }
    void Ball(Mat m, double now) {
        double spin = Math.Sin(sway / 2600) * .13, nod = Math.Sin(sway / 3700 + 1) * .09;
        for (int turn = 0; turn < 2; turn++) foreach (var b in blocks) {
            double gone = b.gone > 0 ? Glide((now - b.gone) / Away) : 0;
            foreach (var o in b.all) {
                double e = Glide((clock - o.w.at + 260) / 560), a = e * (1 - gone) * (1 - gone); if (a < .01) continue;
                double live = (1 - gone) * (1 - Glide((clock - o.w.at - o.w.takes + 120) / 460)), z = .82 + .18 * e, roll = (1 - e) * .3 - gone * .42; var t = o; var l = Letters("ball", o.w.t);
                g.Bent(turn == 0 ? m.Move(0, 6, 0) : m, turn == 0 ? l.soft : l.sharp, (int)Clamp(l.w * o.size * 22, 3, 22), b.all.Count > 14 ? 3 : 5, (u, v) => {
                    double ex = l.x + u * l.w, ey = l.y + v * l.h, x = t.x + ex * t.size, y = ey * t.size; x = t.mid + (x - t.mid) * z; y = t.y + y * z + roll; return OnBall(x, y, spin, nod);
                }, turn == 0 ? Black : Mix(ink[0], White, live * .93), turn == 0 ? a * .6 : a);
            }
        }
    }

    // The plain style: as few rows as fit, so that the letters are as big as they can be, and every row pulled out to both edges.
    static string Small(string t) { return Regex.Replace(t.ToLowerInvariant(), "[^\\p{L}\\p{M}\\p{N}'\u2019]", ""); }
    List<Put> Wide(Word[] ws, double W, double H, double pad) {
        var t = ws.Select(w => new { w, s = Clean(w.t) }).Where(x => x.s.Length > 0).ToArray(); var all = new List<Put>(); int M = t.Length; if (M == 0) return all;
        var gs = t.Select(x => Letters(Flat, x.s)).ToArray(); var L = gs.Select((x, i) => x.wide / 1000 * Narrow(t[i].s)).ToArray(); double gap = .24, w_ = W - 2 * pad, h = H - 2 * pad, size = 0; List<int> cuts = null;
        // Words of a language that writes no spaces stand close, and Khmer needs room below its letters.
        bool tall = t.Any(x => Shapes.Khmer(x.s)); var before = t.Select(x => x.w.tight ? .02 : gap).ToArray();
        for (int n = 1; n <= Math.Min(M, 9); n++) {
            var cost = new double[n + 1, M + 1]; var back = new int[n + 1, M + 1]; for (int i = 0; i <= n; i++) for (int j = 0; j <= M; j++) cost[i, j] = double.MaxValue; cost[0, 0] = 0;
            for (int k = 1; k <= n; k++) for (int e = k; e <= M; e++) { double sum = 0; for (int b = e - 1; b >= k - 1; b--) { sum += L[b] + (b + 1 < e ? before[b + 1] : 0); double c = Math.Max(cost[k - 1, b], sum + (e - b == 1 ? .8 : 0)); if (c < cost[k, e]) { cost[k, e] = c; back[k, e] = b; } } }
            var mine = new List<int> { M }; for (int k = n, e = M; k > 0; k--) { e = back[k, e]; mine.Insert(0, e); }
            double wide = 0; for (int k = 0; k < n; k++) { double sum = 0; for (int j = mine[k]; j < mine[k + 1]; j++) sum += L[j] + (j > mine[k] ? before[j] : 0); wide = Math.Max(wide, sum); }
            double fits = Math.Min(h / n * (tall ? .72 : 1.04), w_ / wide); if (cuts == null || fits > size) { size = fits; cuts = mine; }
        }
        int rows = cuts.Count - 1; bool rtl = Backwards(ws), even = look.style != 2 || tall; if (even) size = Math.Min(size, h * .42); double step = even || tall ? size * (tall ? 1.42 : 1.04) : rows > 1 ? (h - size * .98) / (rows - 1) : 0, top = even ? Math.Max(0, (h - size * .98 - step * (rows - 1)) / 2) : 0;
        for (int i = 0; i < rows; i++) {
            int a = cuts[i], b = cuts[i + 1]; double x = pad, sum = 0; for (int j = a; j < b; j++) sum += L[j]; double free = even ? gap * size : (w_ - sum * size) / Math.Max(1, b - a - 1); if (even && rtl) x += w_ - sum * size - free * (b - a - 1);
            for (int q = a; q < b; q++) { int j = rtl ? a + b - 1 - q : q; all.Add(new Put { w = t[j].w, x = x, y = pad + top + i * step + size * .8065, size = size / 1000 }); x += L[j] * size + (even && !rtl && q + 1 < b ? before[q + 1] * size : free); }
        }
        return all;
    }
    // White is in the letters of the ball, green narrow and a little blurred.
    string Flat { get { return look.style == 2 ? "plain" : "white"; } }
    double Narrow(string t) { return look.style == 2 && !Shapes.Khmer(t) ? .8 : 1; }
    string Clean(string t) { return look.style == 2 ? Small(t) : t.Trim(); }
    void Plain(Mat m, List<Put> all, double fade) {
        var c = Style == 2 ? Col.Hex(0x8ace00) : White; if (fade <= 0) return;
        for (int turn = 0; turn < 2; turn++) foreach (var o in all) {
            double e = Glide((clock - o.w.at + 200) / 340); if (e <= 0) continue; var l = Letters(Flat, Clean(o.w.t)); double s = o.size, thin = Narrow(o.w.t), down = (turn == 0 ? 20 * s : 0) + (1 - e) * 90 * s;
            g.Letters(m, turn == 0 ? l.soft : l.sharp, o.x + l.x * s * thin, o.y + l.y * s + down, l.w * s * thin, l.h * s, turn == 0 ? Black : c, (turn == 0 ? .55 : 1) * e * fade, 0);
        }
    }
    // The words before fade out below those of now.
    void Plain(Mat m, List<Put> all, List<Put> old) { if (old.Count > 0) Plain(m, old, 1 - Glide((last - turned) / 300)); Plain(m, all, 1); }
    void Page() {
        double k = paged[0], w = from.Width / 1920, h = from.Height / 1080; g.Alpha = page[0];
        Plain(flat.Move(from.X * (1 - k), from.Y * (1 - k), 0).Size(w + (1 - w) * k, h + (1 - h) * k), large, largeOld); g.Alpha = 1;
    }

    // --- The whole screen: words stand one behind another, and the camera flies past them.
    const double Apart = 2.1;
    int WordAt(double c) { int lo = 0, hi = of.Length - 1; while (lo < hi) { int mid = (lo + hi + 1) / 2; if (of[mid].at <= c) lo = mid; else hi = mid - 1; } return lo; }
    public double Spot(double c) {
        // Several quick words may be on their way at once. Each is there when it is sung, so it leaves for that a little before.
        int k = WordAt(c), first = Math.Max(0, k - 4); double p = first - 1; for (int j = first; j < k + 5 && j < of.Length; j++) { double takes = Clamp(Math.Min(of[j].takes, j > 0 ? of[j].at - of[j - 1].at : 9999) * .9, 240, 460); p += Glide((c - of[j].at - 100) / takes + 1); }
        return p * .82 + .18 * (k + Clamp((c - of[k].at) / of[k].takes, 0, 1));
    }
    double Side(double q) { int i = (int)Clamp(Math.Floor(q), 0, of.Length - 1), j = Math.Min(i + 1, of.Length - 1); return .72 * (of[i].x + (of[j].x - of[i].x) * Glide(q - i)); }
    static string Bare(string t) { return Regex.Replace(t, "[,.]$", ""); }
    void Fly(double dt) {
        if (of == null || of.Length == 0) return; double p = Spot(clock), was = Spot(clock - 55), go = p - was, vx = 960, vy = 296 + Math.Sin(sway / 2900) * 8; int i0 = (int)Clamp(Math.Floor(p), 0, of.Length - 1); if (!playing || Ani.Calm) { was = p; go = 0; }
        Col near = Mix(ink[0], White, .8), far = Mix(ink[1], White, .35); g.Add = true;
        for (int i = Math.Min(of.Length - 1, i0 + 5); i >= Math.Max(0, i0 - 1); i--) {
            // Khmer goes far above and below its line, so fewer words are shown behind each other, and a little higher.
            var w = of[i]; bool tall = Shapes.Khmer(w.t); double low = tall ? 290 : 345; var l = Letters("fly", Bare(w.t)); double L = l.wide * .25 + 40, zz = 1 + (i - p) * Apart, za = 1 + (i - was) * Apart, px = Math.Abs(1 / Clamp(zz, .12, 99) - 1 / Clamp(za, .12, 99)) * (low + L / 2);
            int n = (int)Math.Round(Clamp(px / (zz > 1.5 ? 1.6 : 6), 1, zz < .6 ? 26 : 44));
            for (int s = 0; s < n; s++) {
                double q = was + go * (n > 1 ? s / (n - 1.0) : 1), z = 1 + (i - q) * Apart; if (z < .09 || z > 10.5) continue;
                double k = Math.Min(1, 1500 / L) / z, dist = (z - 1) / Apart, fade = dist < .15 ? 1 : Clamp(1.02 - dist * (tall ? .45 : .25), 0, 1), a = fade / n * (z < .5 ? Clamp((z - .09) * 2.6, 0, 1) : 1); if (a <= 0) continue;
                g.Letters(flat.Move(vx + (w.x - Side(q)) / z, vy + low / z, 0).Turn(w.turn).Size(k, k), l.sharp, -L / 2 + 20 + l.x * .25, 65 + l.y * .25, l.w * .25, l.h * .25, Mix(near, far, Clamp(dist * 1.6, 0, 1)), a, 0);
            }
        }
        double move = playing && !Ani.Calm ? dt * .00035 + Math.Abs(go) * dt / 55 * 1.1 : 0;
        foreach (var d in dust) {
            d[2] -= move; if (d[2] < .25) d[2] += 8.7; double z = d[2], y = z + move * 2.2 + .012, x1 = vx + d[0] / z, y1 = vy + d[1] / z, x2 = vx + d[0] / y, y2 = vy + d[1] / y; if (x1 < -200 || x1 > 2100 || y1 < -200 || y1 > 1300) continue;
            double thin = Clamp(1.6 / z, .7, 2.6), len = Math.Sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1)); g.Plate(flat.Move(x1, y1, 0).Turn(Math.Atan2(y2 - y1, x2 - x1)), -thin / 2, -thin / 2, len + thin, thin, thin / 2, White, Clamp((9 - z) / 9, 0, 1) * .6);
        }
        g.Add = false;
    }

    // The words that come soon are asked for, and handed to the graphics chip one in each drawing.
    void Ahead() {
        if (of == null || of.Length == 0) return; int now = WordAt(clock); string set = full && Style == 0 ? "fly" : look.style == 0 ? "ball" : Flat; int most = set == "fly" ? 9 : 26;
        for (int i = Math.Max(0, now - 1); i < Math.Min(of.Length, now + most); i++) {
            var t = set == "fly" ? Bare(of[i].t) : set == "ball" ? of[i].t : Clean(of[i].t); if (t.Length == 0) continue;
            bool had = kept.ContainsKey(set + "|" + t); if (had || Ready(set + "|" + t)) { Letters(set, t); if (!had) return; } else if (playing || full) Prepare(set, t);
        }
    }
}
}
'@
