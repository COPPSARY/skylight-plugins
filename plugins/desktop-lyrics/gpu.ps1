# The drawing: a see-through window on the graphics chip, and pictures and letters for it.
# It is C# that Windows' own PowerShell compiles when the plugin starts. Only parts that come with Windows are used.
@'
namespace Lyr {
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging; using System.Drawing.Text;
using System.Globalization; using System.IO; using System.Linq; using System.Runtime.InteropServices; using System.Text;

// Each lists the functions of Windows in their order. Those that are not used are only counted: x3 is the one at place 3.
[ComImport, Guid("db6f6ddb-ac77-4e88-8253-819df9bbf140"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDevice {
    [PreserveSig] int CreateBuffer(ref BufferDesc d, IntPtr data, out IntPtr made);
    void x4();
    [PreserveSig] int CreateTexture2D(ref TexDesc d, IntPtr data, out IntPtr made);
    void x6();
    [PreserveSig] int CreateShaderResourceView(IntPtr of, IntPtr d, out IntPtr made);
    void x8();
    [PreserveSig] int CreateRenderTargetView(IntPtr of, IntPtr d, out IntPtr made);
    void x10();
    [PreserveSig] int CreateInputLayout([MarshalAs(UnmanagedType.LPArray)] Element[] e, int n, IntPtr code, IntPtr size, out IntPtr made);
    [PreserveSig] int CreateVertexShader(IntPtr code, IntPtr size, IntPtr link, out IntPtr made);
    void x13(); void x14();
    [PreserveSig] int CreatePixelShader(IntPtr code, IntPtr size, IntPtr link, out IntPtr made);
    void x16(); void x17(); void x18(); void x19();
    [PreserveSig] int CreateBlendState(ref BlendDesc d, out IntPtr made);
    void x21();
    [PreserveSig] int CreateRasterizerState(ref RasterDesc d, out IntPtr made);
    [PreserveSig] int CreateSamplerState(ref SamplerDesc d, out IntPtr made);
}
[ComImport, Guid("c0bfa96c-e089-44fb-8eaf-26f8796190da"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IContext {
    void x3(); void x4(); void x5(); void x6();
    [PreserveSig] void VSSetConstantBuffers(int at, int n, ref IntPtr b);
    [PreserveSig] void PSSetShaderResources(int at, int n, [MarshalAs(UnmanagedType.LPArray)] IntPtr[] v);
    [PreserveSig] void PSSetShader(IntPtr s, IntPtr c, int n);
    [PreserveSig] void PSSetSamplers(int at, int n, ref IntPtr s);
    [PreserveSig] void VSSetShader(IntPtr s, IntPtr c, int n);
    void x12();
    [PreserveSig] void Draw(int n, int from);
    [PreserveSig] int Map(IntPtr r, int sub, int how, int flags, out Mapped m);
    [PreserveSig] void Unmap(IntPtr r, int sub);
    [PreserveSig] void PSSetConstantBuffers(int at, int n, ref IntPtr b);
    [PreserveSig] void IASetInputLayout(IntPtr l);
    [PreserveSig] void IASetVertexBuffers(int at, int n, ref IntPtr b, ref int stride, ref int offset);
    void x19(); void x20(); void x21(); void x22(); void x23();
    [PreserveSig] void IASetPrimitiveTopology(int t);
    void x25(); void x26(); void x27(); void x28(); void x29(); void x30(); void x31(); void x32();
    [PreserveSig] void OMSetRenderTargets(int n, ref IntPtr v, IntPtr depth);
    void x34();
    [PreserveSig] void OMSetBlendState(IntPtr b, IntPtr factor, uint mask);
    void x36(); void x37(); void x38(); void x39(); void x40(); void x41(); void x42();
    [PreserveSig] void RSSetState(IntPtr s);
    [PreserveSig] void RSSetViewports(int n, ref Viewport v);
    void x45(); void x46();
    [PreserveSig] void CopyResource(IntPtr to, IntPtr from);
    [PreserveSig] void UpdateSubresource(IntPtr r, int sub, IntPtr box, IntPtr data, int row, int depth);
    void x49();
    [PreserveSig] void ClearRenderTargetView(IntPtr v, [MarshalAs(UnmanagedType.LPArray)] float[] c);
    void x51(); void x52(); void x53();
    [PreserveSig] void GenerateMips(IntPtr v);
}
[ComImport, Guid("77db970f-6276-48ba-ba28-070143b4392c"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDxgiDevice { void x3(); void x4(); void x5(); void x6(); [PreserveSig] int GetAdapter(out IDxgiAdapter a); void x8(); void x9(); void x10(); void x11(); [PreserveSig] int SetMaximumFrameLatency(int n); }
[ComImport, Guid("2411e7e1-12ac-4ccf-bd14-9798e8534dc0"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDxgiAdapter { void x3(); void x4(); void x5(); [PreserveSig] int GetParent(ref Guid id, out IFactory f); }
[ComImport, Guid("50c83a1c-e072-4c48-87b0-3630fa36a6d0"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IFactory {
    void x3(); void x4(); void x5(); void x6(); void x7(); void x8(); void x9(); void x10(); void x11(); void x12(); void x13();
    void x14(); void x15(); void x16(); void x17(); void x18(); void x19(); void x20(); void x21(); void x22(); void x23();
    [PreserveSig] int CreateSwapChainForComposition([MarshalAs(UnmanagedType.IUnknown)] object device, ref ChainDesc d, IntPtr output, out IChain c);
}
[ComImport, Guid("790a45f7-0d42-4876-983a-0a55cfe6f4aa"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IChain {
    void x3(); void x4(); void x5(); void x6(); void x7();
    [PreserveSig] int Present(int every, int flags);
    [PreserveSig] int GetBuffer(int n, ref Guid id, out IntPtr b);
}
[ComImport, Guid("C37EA93A-E7AA-450D-B16F-9746CB0407F3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IComp {
    [PreserveSig] int Commit(); void x4(); void x5();
    [PreserveSig] int CreateTargetForHwnd(IntPtr h, bool top, out ICompTarget t);
    [PreserveSig] int CreateVisual(out ICompVisual v);
}
[ComImport, Guid("eacdd04c-117e-4e17-88f4-d1b12b0e3d89"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ICompTarget { [PreserveSig] int SetRoot(ICompVisual v); }
[ComImport, Guid("4d93059d-097b-4651-9a60-f0f25116e2f3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ICompVisual {
    void x3(); void x4(); void x5(); void x6(); void x7(); void x8(); void x9(); void x10(); void x11(); void x12(); void x13(); void x14();
    [PreserveSig] int SetContent([MarshalAs(UnmanagedType.IUnknown)] object c);
}
[ComImport, Guid("8BA5FB08-5195-40e2-AC58-0D989C3A0102"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IBlob { [PreserveSig] IntPtr Pointer(); [PreserveSig] IntPtr Size(); }

[StructLayout(LayoutKind.Sequential)] struct BufferDesc { public int size, usage, bind, cpu, misc, stride; }
[StructLayout(LayoutKind.Sequential)] struct TexDesc { public int w, h, mips, array, format, samples, quality, usage, bind, cpu, misc; }
[StructLayout(LayoutKind.Sequential)] struct Element { [MarshalAs(UnmanagedType.LPStr)] public string name; public int index, format, slot, offset, per, step; }
[StructLayout(LayoutKind.Sequential)] struct BlendOne { public int on, src, dst, op, srcA, dstA, opA; public byte mask; }
[StructLayout(LayoutKind.Sequential)] struct BlendDesc { public int cover, independent; [MarshalAs(UnmanagedType.ByValArray, SizeConst = 8)] public BlendOne[] t; }
[StructLayout(LayoutKind.Sequential)] struct RasterDesc { public int fill, cull, ccw, bias; public float clamp, slope; public int depthClip, scissor, multi, lines; }
[StructLayout(LayoutKind.Sequential)] struct SamplerDesc { public int filter, u, v, w; public float bias; public int aniso, cmp; public float r, g, b, a, min, max; }
[StructLayout(LayoutKind.Sequential)] struct Mapped { public IntPtr data; public int row, depth; }
[StructLayout(LayoutKind.Sequential)] struct Viewport { public float x, y, w, h, near, far; }
[StructLayout(LayoutKind.Sequential)] struct ChainDesc { public int w, h, format, stereo, samples, quality, usage, count, scaling, effect, alpha, flags; }

public struct Col {
    public float r, g, b;
    public Col(double r, double g, double b) { this.r = (float)r; this.g = (float)g; this.b = (float)b; }
    public static Col Hex(int c) { return new Col((c >> 16 & 255) / 255.0, (c >> 8 & 255) / 255.0, (c & 255) / 255.0); }
    public static Col Mix(Col a, Col b, double f) { return new Col(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f); }
}

// A place in the room: turns and moves, one after another, as in CSS.
public class Mat {
    public double[] m;
    public Mat() { m = new double[] { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }; }
    Mat(double[] m) { this.m = m; }
    public Mat Mul(Mat b) {
        var r = new double[16];
        for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) for (int k = 0; k < 4; k++) r[i * 4 + j] += m[i * 4 + k] * b.m[k * 4 + j];
        return new Mat(r);
    }
    public Mat Move(double x, double y, double z) { return Mul(new Mat(new double[] { 1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1 })); }
    public Mat Size(double x, double y) { return Mul(new Mat(new double[] { x, 0, 0, 0, 0, y, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 })); }
    public Mat TurnY(double deg) { double a = deg * Math.PI / 180, c = Math.Cos(a), s = Math.Sin(a); return Mul(new Mat(new double[] { c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1 })); }
    public Mat TurnX(double deg) { double a = deg * Math.PI / 180, c = Math.Cos(a), s = Math.Sin(a); return Mul(new Mat(new double[] { 1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1 })); }
    public Mat Turn(double rad) { double c = Math.Cos(rad), s = Math.Sin(rad); return Mul(new Mat(new double[] { c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 })); }
    public static Mat Eye(double x, double y, double far) { return new Mat().Move(x, y, 0).Mul(new Mat(new double[] { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, -1 / far, 1 })).Move(-x, -y, 0); }
    public void At(double x, double y, out double X, out double Y, out double W) {
        X = m[0] * x + m[1] * y + m[3]; Y = m[4] * x + m[5] * y + m[7]; W = m[12] * x + m[13] * y + m[15];
    }
}

// A picture that is ready for the graphics chip. Making it takes a while and can be done on any thread.
public class Raw {
    public byte[] all; public int w, h; public double wide, tall; public bool letters;
    public Raw(Bitmap b, bool letters) {
        w = b.Width; h = b.Height; wide = w; tall = h; this.letters = letters; var l = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppPArgb);
        var from = new byte[l.Stride * h]; Marshal.Copy(l.Scan0, from, 0, from.Length); b.UnlockBits(l); if (!letters) { all = from; return; }
        all = new byte[w * h]; for (int i = 0; i < all.Length; i++) all[i] = from[i * 4 + 3];
    }
}
public class Tex { public IntPtr tex, view; public int w, h; public double wide, tall; public int used; }

// The outlines in shapes.txt.
public class Shapes {
    public class One { public float wide; public string path; }
    public static Dictionary<string, Dictionary<char, One>> All = new Dictionary<string, Dictionary<char, One>>();
    // Khmer letters change with those beside them, so they are not in the file of shapes, but in the font that Skylight has too.
    static PrivateFontCollection mine; static readonly object hand = new object();
    public static bool Khmer(string t) { return mine != null && t.Any(c => c >= 0x1780 && c <= 0x17FF || c >= 0x19E0 && c <= 0x19FF); }
    public static Font Font(string t, string other, float size) { if (!Khmer(t)) return new Font(other, size, FontStyle.Regular, GraphicsUnit.Pixel); lock (hand) using (var f = mine.Families[0]) return new Font(f, size, FontStyle.Regular, GraphicsUnit.Pixel); }
    public static void Read(string file) {
        var khmer = Path.Combine(Path.GetDirectoryName(file), "khmer.ttf"); if (mine == null && File.Exists(khmer)) { var all = new PrivateFontCollection(); all.AddFontFile(khmer); if (all.Families.Length > 0) mine = all; }
        Dictionary<char, One> set = null; One last = null; var more = new StringBuilder();
        foreach (var line in File.ReadAllLines(file, Encoding.UTF8)) {
            if (line.Length == 0 || line[0] == '#') continue;
            if (line[0] == ' ') { more.Append(line.Substring(1)); continue; }
            if (last != null) { last.path = more.ToString(); last = null; } more.Length = 0;
            if (line[0] == '=') { All[line.Substring(1)] = set = new Dictionary<char, One>(); continue; }
            var p = line.Split(new[] { ' ' }, 3); last = new One(); last.wide = float.Parse(p[1], CultureInfo.InvariantCulture); set[(char)Convert.ToInt32(p[0], 16)] = last; more.Append(p[2]);
        }
        if (last != null) last.path = more.ToString();
    }
    // steps: each point is counted from the last one, as in the file.
    public static void Add(GraphicsPath to, string path, float dx, float dy, bool steps) {
        int i = 0; PointF at = steps ? new PointF(dx, dy) : new PointF(), start = at;
        Func<float> num = () => {
            while (i < path.Length && path[i] == ' ') i++;
            int from = i; while (i < path.Length && (path[i] == '-' || path[i] == '.' || char.IsDigit(path[i]))) i++;
            return float.Parse(path.Substring(from, i - from), CultureInfo.InvariantCulture);
        };
        Func<PointF> point = () => { float x = num(), y = num(); return steps ? new PointF(at.X + x, at.Y + y) : new PointF(x + dx, y + dy); };
        while (i < path.Length) {
            char c = path[i++];
            if (c == 'M') { at = start = point(); to.StartFigure(); }
            else if (c == 'L') { var p = point(); if (p != at) to.AddLine(at, p); at = p; }
            else if (c == 'Q') { var q = point(); var p = point(); to.AddBezier(at, new PointF(at.X + (q.X - at.X) * 2 / 3, at.Y + (q.Y - at.Y) * 2 / 3), new PointF(p.X + (q.X - p.X) * 2 / 3, p.Y + (q.Y - p.Y) * 2 / 3), p); at = p; }
            else if (c == 'C') { var a = point(); var b = point(); var p = point(); to.AddBezier(at, a, b, p); at = p; }
            else if (c == 'Z') { to.CloseFigure(); at = start; }
        }
    }
    // A word, 1000 to the height of a line, with its foot at 0. A letter that is not in the set comes from Windows, with the whole word.
    public static GraphicsPath Word(string set, string word, float between, out float wide) {
        var path = new GraphicsPath(FillMode.Winding); Dictionary<char, One> all; bool own = All.TryGetValue(set, out all);
        if (own) foreach (char c in word) if (!all.ContainsKey(c)) own = false;
        wide = 0;
        if (own) { foreach (char c in word) { Add(path, all[c].path, wide, 0, true); wide += all[c].wide + between; } wide -= between; return path; }
        bool plain = set == "plain", khmer = Khmer(word); var kind = plain || khmer ? FontStyle.Regular : FontStyle.Bold;
        // Only one thread may use a font at a time.
        lock (hand) using (var family = khmer ? mine.Families[0] : new FontFamily(plain ? "Arial" : "Segoe UI")) {
            var how = new StringFormat(StringFormat.GenericTypographic); how.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces | StringFormatFlags.NoWrap;
            float up = 1000f * family.GetCellAscent(kind) / family.GetEmHeight(kind);
            path.AddString(word, family, (int)kind, 1000, new PointF(0, -up), how);
            using (var bmp = new Bitmap(1, 1)) using (var g = Graphics.FromImage(bmp)) using (var font = new Font(family, 100, kind, GraphicsUnit.Pixel)) wide = Math.Max(g.MeasureString(word, font, 100000, how).Width * 10, path.PointCount > 0 ? path.GetBounds().Right : 0);
            how.Dispose();
        }
        return path;
    }
}

// What the glass is like. The numbers are those of Skylight's own glass: percent, and blur in units of the design.
public class Pane {
    public double cover = 34, blur = 9, vivid = 150, edge = 50, shine = 40, bend = 50; public Col? tint = Col.Hex(0x101116);
    public static Pane Of(string kind) {
        if (kind == "frosted") return new Pane { cover = 56, blur = 30, vivid = 125, edge = 34, shine = 24, tint = Col.Hex(0x1e222a) };
        if (kind == "clear") return new Pane { cover = 18, blur = 3, vivid = 120, edge = 62, shine = 48, tint = Col.Hex(0) }; return new Pane();
    }
    // The glass that is chosen for the island. If that is a plain colour or a picture, its colour is kept, and it is glass here.
    public static Pane Skylight(string settings) {
        Func<string, string> get = name => { var m = System.Text.RegularExpressions.Regex.Match(settings, "^theme" + name + " *= *([^\r\n]*)", System.Text.RegularExpressions.RegexOptions.Multiline); return m.Success ? m.Groups[1].Value.Trim() : ""; };
        var p = new Pane(); int colour; if (get("_colour").StartsWith("#") && int.TryParse(get("_colour").Substring(1), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out colour)) p.tint = Col.Hex(colour); if (get("") != "glass") return p;
        Func<string, double, double, double> num = (name, most, other) => { double v; return double.TryParse(get(name), NumberStyles.Float, CultureInfo.InvariantCulture, out v) ? Math.Max(0, Math.Min(most, v)) : other; };
        p.cover = num("_cover", 100, p.cover); p.blur = num("_blur", 60, p.blur); p.vivid = num("_vivid", 200, p.vivid); p.edge = num("_edge", 100, p.edge); p.shine = num("_shine", 100, p.shine); return p;
    }
    public bool Same(Pane o) { return o != null && cover == o.cover && blur == o.blur && vivid == o.vivid && edge == o.edge && shine == o.shine && bend == o.bend && tint.HasValue == o.tint.HasValue && (!tint.HasValue || tint.Value.r == o.tint.Value.r && tint.Value.g == o.tint.Value.g && tint.Value.b == o.tint.Value.b); }
}

public class Gpu : IDisposable {
    [DllImport("d3d11")] static extern int D3D11CreateDevice(IntPtr adapter, int kind, IntPtr soft, int flags, IntPtr levels, int n, int sdk, out IDevice d, out int level, out IContext c);
    [DllImport("dcomp")] static extern int DCompositionCreateDevice(IDxgiDevice d, ref Guid id, out IComp c);
    [DllImport("d3dcompiler_47")] static extern int D3DCompile([MarshalAs(UnmanagedType.LPStr)] string code, IntPtr size, IntPtr name, IntPtr defs, IntPtr inc, [MarshalAs(UnmanagedType.LPStr)] string entry, [MarshalAs(UnmanagedType.LPStr)] string target, int f1, int f2, out IBlob made, out IBlob wrong);

    const string Code = @"
cbuffer All : register(b0) { float4 screen; float4 ca; float4 cb; float4 cc; float4 edge; float4 pane; float4 rims; };
Texture2D tex : register(t0); Texture2D back : register(t1); SamplerState smp : register(s0);
struct V { float4 pos : SV_Position; float4 uv : TEXCOORD0; float4 c : COLOR0; float4 d : COLOR1; float4 how : TEXCOORD1; };
V vs(float4 pos : POSITION, float4 uv : TEXCOORD0, float4 c : COLOR0, float4 d : COLOR1, float4 how : TEXCOORD1) { V o; o.pos = pos; o.uv = uv; o.c = c; o.d = d; o.how = how; return o; }
float box(float2 p, float2 b, float r) { float2 q = abs(p) - b + r; return length(max(q, 0)) + min(max(q.x, q.y), 0) - r; }
float wob(float s, float t, float k) { return .5 + .27 * sin(s * 2.1 + t * .42 + k) + .23 * sin(s * 5.3 - t * .61 + k * 2.3); }
float noise(float2 p) { return frac(52.9829189 * frac(dot(p, float2(.06711056, .00583715)))); }
float4 one(V i) {
    int kind = (int)(i.how.x + .5);
    float2 at = i.uv.xy, half_ = i.uv.zw * .5;
    if (kind == 0) return i.c * tex.SampleBias(smp, at, i.how.y).a;                       // letters
    if (kind == 4) {                                                                      // the light along the edge
        float2 px = at * screen.xy; float thick = edge.x, t = screen.z, clear = 1, sum = 0; float3 col = 0;
        float3 warm = lerp(ca.rgb, lerp(cc.rgb, cb.rgb, .35), thick * .85);
        [unroll] for (int e = 0; e < 4; e++) {
            float d = e == 0 ? px.y : e == 1 ? screen.y - px.y : e == 2 ? px.x : screen.x - px.x;
            float s = (e < 2 ? at.x * 1.9 : at.y * 1.1), k = e == 0 ? 0 : e == 1 ? 3.1 : e == 2 ? 5.2 : 7.7;
            float a = saturate(wob(s, t, k)), m = saturate((wob(s * .8, t * .7, k + 4) - .25) * 2);
            float T = lerp(9.6 + 54 * pow(a, 2.6), 18 + 336 * pow(a, 2.8), thick) * edge.z;
            float v = exp(-pow(max(d, 0) / T, 1.25));
            col += (m < .5 ? lerp(warm, cc.rgb, m * 2) : lerp(cc.rgb, cb.rgb, m * 2 - 1)) * v; sum += v; clear *= 1 - v;
        }
        float a = (1 - clear) * (.94 - .1 * thick) * edge.y;
        return float4(col / max(sum, .0001) * a, a);
    }
    if (kind == 5) { float4 c = tex.Sample(smp, at) * i.c; return c + (noise(i.pos.xy) - .5) / 255 * (c.a > .004); }  // a picture that is ready
    float d = box(at, half_, i.how.y), soft = max(fwidth(d), .0001), in_ = saturate(.5 - d / soft);
    if (kind == 3) return i.c * smoothstep(i.how.z, -i.how.z, d);                         // a shadow
    float2 p = at / i.uv.zw + .5;
    if (kind == 2) return float4(tex.Sample(smp, p).rgb, 1) * i.c * in_;                  // a picture with round corners
    float4 c = lerp(i.c, i.d, saturate(p.x * .75 + p.y * .25));                           // a plate
    if (kind == 6) {                                                                      // glass: the wallpaper, bent at the edge and blurred
        float2 way = float2(ddx(d), ddy(d)); way /= max(length(way), .0001);
        float near = saturate(1 + d / (.62 * min(half_.x, half_.y))), turn = noise(i.pos.xy) * 6.283; float3 sum = 0;
        float2 from = i.pos.xy - way * near * near * near * pane.y * edge.z;
        [unroll] for (int e = 0; e < 14; e++) {
            float far = sqrt((e + .5) / 14), way_ = e * 2.39996 + turn;
            sum += back.SampleLevel(smp, (from + float2(cos(way_), sin(way_)) * far * pane.x * edge.z) / screen.xy, rims.w).rgb;
        }
        sum /= 14; sum = saturate(lerp(dot(sum, float3(.3, .59, .11)), sum, pane.z)) * i.d.r;
        float top = saturate(1 - p.y); sum = lerp(sum, i.c.rgb / max(i.c.a, .001), pane.w) + rims.x * (.1 * top * top + .22 * near * near * top);
        c = float4(sum + (noise(i.pos.xy + 7) - .5) / 255, 1) * i.d.a;
    }
    float rim = saturate((d + 2.2 * edge.z) / soft), up = saturate(-at.y / half_.y);
    c.rgb += rim * (.12 + .5 * up * up) * i.how.z * c.a;
    float foot = saturate((d + 3.4 * edge.z) / soft) * saturate(at.y / half_.y * 4 - 3);
    c.rgb = lerp(c.rgb, ca.rgb * c.a, foot * i.how.w);
    return min(c, c.a) * in_;                                                             // no colour can be brighter than it is thick
}
// All of it comes and goes together. The light is drawn twice, so not the first time.
float4 ps(V i) : SV_Target { float4 c = one(i); return (int)(i.how.x + .5) == 4 ? c : c * rims.y; }
";

    IDevice dev; IContext ctx; IChain chain; IComp comp; ICompTarget target; ICompVisual visual;
    IntPtr rtv, buffer, cbuf, vs, ps, layout, over, add, sampler, raster, backTex; Tex light; IntPtr lightTo; int format = 87;
    public int W, H; public double S; public Tex Back; public bool Lost; float[] v = new float[20 * 30000]; int n;
    class Part { public int from, count; public IntPtr view; public bool add; }
    List<Part> parts = new List<Part>(); List<Tex> mine = new List<Tex>();
    static Guid Texture2D = new Guid("6f15aaf2-d208-4e89-9ab4-489535d34f9c");
    public bool Add; public double Alpha = 1; public float Accent = 1;

    static void Ok(int hr, string what) { if (hr < 0) throw new Exception(what + " failed: 0x" + hr.ToString("X8")); }

    public Gpu(IntPtr window, int w, int h) {
        W = w; H = h; S = Math.Min(w / 1920.0, h / 1080.0); int level;
        int hr = D3D11CreateDevice(IntPtr.Zero, 1, IntPtr.Zero, 0x20, IntPtr.Zero, 0, 7, out dev, out level, out ctx);
        if (hr < 0) Ok(D3D11CreateDevice(IntPtr.Zero, 5, IntPtr.Zero, 0x20, IntPtr.Zero, 0, 7, out dev, out level, out ctx), "The graphics chip");
        if (window != IntPtr.Zero) {
            var dxgi = (IDxgiDevice)dev; IDxgiAdapter adapter; Ok(dxgi.GetAdapter(out adapter), "GetAdapter"); dxgi.SetMaximumFrameLatency(1);
            Guid id = typeof(IFactory).GUID; IFactory factory; Ok(adapter.GetParent(ref id, out factory), "GetParent");
            var d = new ChainDesc { w = w, h = h, format = 87, samples = 1, usage = 0x20, count = 2, effect = 3, alpha = 1 };
            Ok(factory.CreateSwapChainForComposition(dev, ref d, IntPtr.Zero, out chain), "The see-through window");
            IntPtr back; id = Texture2D; Ok(chain.GetBuffer(0, ref id, out back), "GetBuffer"); backTex = back;
            id = typeof(IComp).GUID; Ok(DCompositionCreateDevice(dxgi, ref id, out comp), "DirectComposition");
            Ok(comp.CreateTargetForHwnd(window, true, out target), "CreateTargetForHwnd"); Ok(comp.CreateVisual(out visual), "CreateVisual");
            visual.SetContent(chain); target.SetRoot(visual); comp.Commit();
            Marshal.ReleaseComObject(factory); Marshal.ReleaseComObject(adapter);
        } else {
            var t = new TexDesc { w = w, h = h, mips = 1, array = 1, format = 87, samples = 1, bind = 0x20 };
            Ok(dev.CreateTexture2D(ref t, IntPtr.Zero, out backTex), "A picture to draw on");
        }
        Ok(dev.CreateRenderTargetView(backTex, IntPtr.Zero, out rtv), "CreateRenderTargetView");
        var a = Compile("vs", "vs_4_0"); var b = Compile("ps", "ps_4_0");
        Ok(dev.CreateVertexShader(a.Pointer(), a.Size(), IntPtr.Zero, out vs), "CreateVertexShader");
        Ok(dev.CreatePixelShader(b.Pointer(), b.Size(), IntPtr.Zero, out ps), "CreatePixelShader");
        var e = new Element[5]; string[] names = { "POSITION", "TEXCOORD", "COLOR", "COLOR", "TEXCOORD" }; int[] at = { 0, 0, 0, 1, 1 };
        for (int i = 0; i < 5; i++) e[i] = new Element { name = names[i], index = at[i], format = 2, offset = i * 16 };
        Ok(dev.CreateInputLayout(e, 5, a.Pointer(), a.Size(), out layout), "CreateInputLayout");
        Marshal.ReleaseComObject(a); Marshal.ReleaseComObject(b);
        var vb = new BufferDesc { size = v.Length * 4, usage = 2, bind = 1, cpu = 0x10000 }; Ok(dev.CreateBuffer(ref vb, IntPtr.Zero, out buffer), "CreateBuffer");
        var c = new BufferDesc { size = 112, usage = 2, bind = 4, cpu = 0x10000 }; Ok(dev.CreateBuffer(ref c, IntPtr.Zero, out cbuf), "CreateBuffer");
        over = Blend(6); add = Blend(2);
        var s = new SamplerDesc { filter = 0x15, u = 3, v = 3, w = 3, cmp = 1, aniso = 1, max = float.MaxValue }; Ok(dev.CreateSamplerState(ref s, out sampler), "CreateSamplerState");
        var r = new RasterDesc { fill = 3, cull = 1, depthClip = 0 }; Ok(dev.CreateRasterizerState(ref r, out raster), "CreateRasterizerState");
        light = new Tex { w = 384, h = 216 };
        var l = new TexDesc { w = 384, h = 216, mips = 1, array = 1, format = 10, samples = 1, bind = 0x28 };
        Ok(dev.CreateTexture2D(ref l, IntPtr.Zero, out light.tex), "The light"); Ok(dev.CreateShaderResourceView(light.tex, IntPtr.Zero, out light.view), "The light"); Ok(dev.CreateRenderTargetView(light.tex, IntPtr.Zero, out lightTo), "The light");
        mine.Add(light);
    }
    static IBlob Compile(string entry, string target) {
        IBlob made, wrong; int hr = D3DCompile(Code, (IntPtr)Code.Length, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, entry, target, 1 << 15, 0, out made, out wrong);
        if (hr < 0) throw new Exception(wrong == null ? "D3DCompile failed" : Marshal.PtrToStringAnsi(wrong.Pointer()));
        return made;
    }
    IntPtr Blend(int dst) {
        var one = new BlendOne { on = 1, src = 2, dst = dst, op = 1, srcA = 2, dstA = dst, opA = 1, mask = 15 };
        var d = new BlendDesc { t = new[] { one, one, one, one, one, one, one, one } }; IntPtr made; Ok(dev.CreateBlendState(ref d, out made), "CreateBlendState"); return made;
    }

    // Pictures. The bitmap has to be 32 bits with its colours already multiplied. Letters keep only how thick they are, a quarter of the memory.
    public Tex Upload(Bitmap b, bool mips, bool letters) { return Upload(new Raw(b, letters), mips); }
    public Tex Upload(Raw b, bool mips) {
        bool letters = b.letters; var t = new Tex { w = b.w, h = b.h, wide = b.wide, tall = b.tall };
        var d = new TexDesc { w = t.w, h = t.h, mips = mips ? 0 : 1, array = 1, format = letters ? 65 : 87, samples = 1, bind = mips ? 0x28 : 8, misc = mips ? 1 : 0 };
        Ok(dev.CreateTexture2D(ref d, IntPtr.Zero, out t.tex), "CreateTexture2D"); Ok(dev.CreateShaderResourceView(t.tex, IntPtr.Zero, out t.view), "CreateShaderResourceView");
        var held = GCHandle.Alloc(b.all, GCHandleType.Pinned); try { ctx.UpdateSubresource(t.tex, 0, IntPtr.Zero, held.AddrOfPinnedObject(), letters ? t.w : t.w * 4, 0); } finally { held.Free(); }
        if (mips) ctx.GenerateMips(t.view);
        mine.Add(t); return t;
    }
    public void Drop(Tex t) { if (t == null || !mine.Remove(t)) return; Marshal.Release(t.view); Marshal.Release(t.tex); }
    // Draws with GDI+ into a picture of w by h units, k dots to a unit.
    public Tex Paint(double w, double h, double k, bool letters, Action<Graphics> draw) { return Upload(Painted(w, h, k, letters, draw), true); }
    public static Raw Painted(double w, double h, double k, bool letters, Action<Graphics> draw) {
        using (var b = new Bitmap(Math.Max(1, Math.Min(4096, (int)Math.Ceiling(w * k))), Math.Max(1, Math.Min(4096, (int)Math.Ceiling(h * k))), PixelFormat.Format32bppPArgb)) {
            using (var g = Graphics.FromImage(b)) { g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality; g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAlias; g.ScaleTransform((float)k, (float)k); draw(g); }
            return new Raw(b, letters) { wide = b.Width / k, tall = b.Height / k };
        }
    }
    // The same, but soft, for shadows below letters.
    public Tex Soft(double w, double h, double k, int far, Action<Graphics> draw) { return Upload(Softened(w, h, k, far, draw), true); }
    public static Raw Softened(double w, double h, double k, int far, Action<Graphics> draw) {
        using (var b = new Bitmap(Math.Max(1, (int)Math.Ceiling(w * k)), Math.Max(1, (int)Math.Ceiling(h * k)), PixelFormat.Format32bppPArgb)) {
            using (var g = Graphics.FromImage(b)) { g.SmoothingMode = SmoothingMode.AntiAlias; g.ScaleTransform((float)k, (float)k); draw(g); }
            var l = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadWrite, PixelFormat.Format32bppPArgb);
            var all = new byte[l.Stride * b.Height]; Marshal.Copy(l.Scan0, all, 0, all.Length);
            for (int turn = 0; turn < 2; turn++) { Blur(all, b.Width, b.Height, 4, l.Stride, far); Blur(all, b.Height, b.Width, l.Stride, 4, far); }
            Marshal.Copy(all, 0, l.Scan0, all.Length); b.UnlockBits(l);
            return new Raw(b, true) { wide = b.Width / k, tall = b.Height / k };
        }
    }
    static void Blur(byte[] all, int n, int lines, int step, int next, int far) {
        var row = new byte[n];
        for (int y = 0; y < lines; y++) {
            int at = y * next + 3, sum = 0; for (int i = 0; i < n; i++) row[i] = all[at + i * step];
            for (int i = 0; i <= far && i < n; i++) sum += row[i];
            for (int i = 0; i < n; i++) { all[at + i * step] = (byte)(sum / (2 * far + 1)); if (i + far + 1 < n) sum += row[i + far + 1]; if (i - far >= 0) sum -= row[i - far]; }
        }
    }

    // One corner. Places are in units of the design, 1080 of them to the height of the screen.
    void Corner(double X, double Y, double Z, double u, double w, double sx, double sy, float[] c, float[] d, float kind, float p, float q, float r) {
        v[n++] = (float)(X * 2 * S / W - Z); v[n++] = (float)(Z - Y * 2 * S / H); v[n++] = 0; v[n++] = (float)Z;
        v[n++] = (float)u; v[n++] = (float)w; v[n++] = (float)sx; v[n++] = (float)sy;
        for (int i = 0; i < 4; i++) v[n++] = c[i]; for (int i = 0; i < 4; i++) v[n++] = d[i];
        v[n++] = kind; v[n++] = p; v[n++] = q; v[n++] = r;
    }
    // Whether there is room for so many corners. Room for the light is always kept, as it comes last.
    bool Room(int corners, bool last) { return n + (corners + (last ? 0 : 6)) * 20 <= v.Length; }
    void Batch(Tex t, int from) {
        if (n == from) return;
        IntPtr view = t == null ? IntPtr.Zero : t.view; var last = parts.Count > 0 ? parts[parts.Count - 1] : null; int count = (n - from) / 20;
        if (last != null && last.view == view && last.add == Add) last.count += count; else parts.Add(new Part { from = from / 20, count = count, view = view, add = Add });
    }
    float[] Pre(Col c, double a) { a *= Alpha; return new[] { (float)(c.r * a), (float)(c.g * a), (float)(c.b * a), (float)a }; }

    void Quad(Mat m, double x, double y, double w, double h, double grow, bool local, Tex t, float[] c, float[] d, float kind, float p, float q, float r) {
        if (!Room(6, kind == 4)) return; int from = n; double[] X = new double[4], Y = new double[4], Z = new double[4];
        for (int i = 0; i < 4; i++) { m.At(x + (i % 2 == 0 ? -grow : w + grow), y + (i < 2 ? -grow : h + grow), out X[i], out Y[i], out Z[i]); if (Z[i] < .02) return; }
        foreach (int i in new[] { 0, 1, 2, 2, 1, 3 }) {
            double u = i % 2, w_ = i < 2 ? 0 : 1; if (local) { u = (u * 2 - 1) * (w / 2 + grow); w_ = (w_ * 2 - 1) * (h / 2 + grow); }
            Corner(X[i], Y[i], Z[i], u, w_, w, h, c, d, kind, p, q, r);
        }
        Batch(t, from);
    }
    static readonly float[] None = new float[4];
    public void Letters(Mat m, Tex t, double x, double y, double w, double h, Col c, double a, double soft) { Quad(m, x, y, w, h, 0, false, t, Pre(c, a), None, 0, (float)soft, 0, 0); }
    public void Letters(Mat m, Tex t, double x, double y, Col c, double a) { Letters(m, t, x, y, t.wide, t.tall, c, a, 0); }
    public void Ready(Mat m, Tex t, double x, double y, double w, double h, double a) { float k = (float)(a * Alpha); Quad(m, x, y, w, h, 0, false, t, new[] { k, k, k, k }, None, 5, 0, 0, 0); }
    public void Picture(Mat m, Tex t, double x, double y, double w, double h, double r, double bright, double a) { Quad(m, x, y, w, h, 1.5, true, t, Pre(new Col(bright, bright, bright), a), None, 2, (float)r, 0, 0); }
    public void Plate(Mat m, double x, double y, double w, double h, double r, Col c, double a, Col d, double b, double rim, double foot) { Quad(m, x, y, w, h, 1.5, true, null, Pre(c, a), Pre(d, b), 1, (float)r, (float)rim, (float)foot); }
    public void Plate(Mat m, double x, double y, double w, double h, double r, Col c, double a) { Plate(m, x, y, w, h, r, c, a, c, a, 0, 0); }
    public void Glass(Mat m, double x, double y, double w, double h, double r, Col c, double a, double seen) {
        if (Back == null) Plate(m, x, y, w, h, r, c, a * .85, c, a * .85, .5, 0); else Quad(m, x, y, w, h, 1.5, true, null, Pre(c, 1), new[] { (float)seen, 0, 0, (float)(a * Alpha) }, 6, (float)r, (float)(Pane.edge / 100), 0);
    }
    public void Shadow(Mat m, double x, double y, double w, double h, double r, double soft, double a) { Quad(m, x, y, w, h, soft, true, null, Pre(new Col(0, 0, 0), a), None, 3, (float)r, (float)soft, 0); }
    // Letters on a bent sheet of nx by ny pieces. place gives where each point of it is.
    public void Bent(Mat m, Tex t, int nx, int ny, Func<double, double, PointF> place, Col c, double a) {
        if (!Room(nx * ny * 6, false)) return; int from = n; var pre = Pre(c, a); var X = new double[(nx + 1) * (ny + 1)]; var Y = new double[X.Length]; var Z = new double[X.Length];
        for (int i = 0; i < X.Length; i++) { var p = place(i % (nx + 1) / (double)nx, i / (nx + 1) / (double)ny); m.At(p.X, p.Y, out X[i], out Y[i], out Z[i]); if (Z[i] < .02) return; }
        for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) foreach (int k in new[] { 0, 1, 2, 2, 1, 3 }) {
            int gx = i + k % 2, gy = j + k / 2, at = gy * (nx + 1) + gx; Corner(X[at], Y[at], Z[at], gx / (double)nx, gy / (double)ny, 0, 0, pre, None, 0, 0, 0, 0);
        }
        Batch(t, from);
    }
    public void Light(Mat m, double w, double h) { if (LightOn > 0) Ready(m, light, 0, 0, w, h, 1); }
    public double LightOn, Thick, Time, Waited, Seen = 1; public Pane Pane = new Pane();

    static void Four(float[] to, int at, Col c) { to[at] = c.r; to[at + 1] = c.g; to[at + 2] = c.b; to[at + 3] = 1; }
    public void Begin() { n = 0; parts.Clear(); Add = false; Alpha = 1; }
    // Draws all at once. every is how many beats of the screen to wait.
    public void End(Col a, Col b, Col c, int every) {
        Mapped m; var k = new float[28]; k[0] = W; k[1] = H; k[2] = (float)Time; Four(k, 4, a); Four(k, 8, b); Four(k, 12, c); k[16] = (float)Thick; k[17] = (float)LightOn; k[18] = (float)S;
        k[20] = (float)Pane.blur; k[21] = (float)(Pane.bend * 1.1); k[22] = (float)(Pane.vivid / 100); k[23] = (float)(Pane.cover / 100); k[24] = (float)(Pane.shine / 100); k[25] = (float)Seen;
        k[27] = Back == null ? 0 : (float)Math.Max(0, Math.Log(Math.Max(1, Pane.blur * S * .55 * Back.w / W), 2));
        Ok(ctx.Map(cbuf, 0, 4, 0, out m), "Map"); Marshal.Copy(k, 0, m.data, 28); ctx.Unmap(cbuf, 0);
        // The light is drawn small first, as it is soft anyway.
        int main = n; Quad(new Mat(), 0, 0, W / S, H / S, 0, false, null, None, None, 4, 0, 0, 0); parts.Last().count -= 6;
        if (ctx.Map(buffer, 0, 4, 0, out m) < 0) { Lost = true; return; } Marshal.Copy(v, 0, m.data, n); ctx.Unmap(buffer, 0);
        int stride = 80, zero = 0; ctx.IASetInputLayout(layout); ctx.IASetVertexBuffers(0, 1, ref buffer, ref stride, ref zero); ctx.IASetPrimitiveTopology(4);
        ctx.VSSetShader(vs, IntPtr.Zero, 0); ctx.PSSetShader(ps, IntPtr.Zero, 0); ctx.VSSetConstantBuffers(0, 1, ref cbuf); ctx.PSSetConstantBuffers(0, 1, ref cbuf); ctx.PSSetSamplers(0, 1, ref sampler); ctx.RSSetState(raster);
        var views = new IntPtr[2]; ctx.PSSetShaderResources(0, 2, views);
        if (LightOn > 0) { var small = new Viewport { w = 384, h = 216, far = 1 }; ctx.OMSetRenderTargets(1, ref lightTo, IntPtr.Zero); ctx.RSSetViewports(1, ref small); ctx.ClearRenderTargetView(lightTo, None); ctx.OMSetBlendState(over, IntPtr.Zero, 0xffffffff); ctx.Draw(6, main / 20); }
        var whole = new Viewport { w = W, h = H, far = 1 }; ctx.OMSetRenderTargets(1, ref rtv, IntPtr.Zero); ctx.RSSetViewports(1, ref whole); ctx.ClearRenderTargetView(rtv, None);
        views[1] = Back == null ? IntPtr.Zero : Back.view;
        foreach (var p in parts) if (p.count > 0) { views[0] = p.view; ctx.PSSetShaderResources(0, 2, views); ctx.OMSetBlendState(p.add ? add : over, IntPtr.Zero, 0xffffffff); ctx.Draw(p.count, p.from); }
        var wait = System.Diagnostics.Stopwatch.StartNew(); if (chain != null && chain.Present(every, 0) < 0) Lost = true; Waited += wait.Elapsed.TotalMilliseconds;
    }
    // What was drawn last, for the tests.
    public Bitmap Shot() {
        var d = new TexDesc { w = W, h = H, mips = 1, array = 1, format = format, samples = 1, usage = 3, cpu = 0x20000 }; IntPtr copy; Ok(dev.CreateTexture2D(ref d, IntPtr.Zero, out copy), "CreateTexture2D");
        ctx.CopyResource(copy, backTex); Mapped m; Ok(ctx.Map(copy, 0, 1, 0, out m), "Map");
        var b = new Bitmap(W, H, PixelFormat.Format32bppPArgb); var l = b.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb); var row = new byte[W * 4];
        for (int y = 0; y < H; y++) { Marshal.Copy(IntPtr.Add(m.data, y * m.row), row, 0, row.Length); Marshal.Copy(row, 0, IntPtr.Add(l.Scan0, y * l.Stride), row.Length); }
        b.UnlockBits(l); ctx.Unmap(copy, 0); Marshal.Release(copy); return b;
    }
    public void Dispose() {
        foreach (var t in mine.ToArray()) Drop(t);
        foreach (var p in new[] { lightTo, rtv, backTex, buffer, cbuf, vs, ps, layout, over, add, sampler, raster }) if (p != IntPtr.Zero) Marshal.Release(p);
        foreach (var o in new object[] { visual, target, comp, chain, ctx, dev }) if (o != null) Marshal.ReleaseComObject(o);
    }
}
}
'@
