# Records the microphone, only between "go" and "stop", and keeps the sound in memory.
# Opening it can take a second, so that happens before "go". It hears nothing until then.
# It runs in Windows' own PowerShell, as Skylight would take another program that listens for a phone call.
#
# In:  go | stop | (the end of the input, which quits)      Out: ready | level 0-100 | wav <base64> | text <words> | error <why>
# -Hear also turns the sound into words with the speech recognition of Windows. -File hears a file instead, for trying it out.
param([switch]$Hear, [int]$Device = -1, [string]$File = '', [string]$Say = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
function Send-Line([string]$text) { [Console]::Out.WriteLine($text); [Console]::Out.Flush() }

function Get-Words([byte[]]$wav) {
    Add-Type -AssemblyName System.Speech
    $all = [Speech.Recognition.SpeechRecognitionEngine]::InstalledRecognizers()
    if ($all.Count -eq 0) { throw 'Windows has no speech recognition here. Paste a Gemini key in the settings of Talk' }
    $mine = $all | Where-Object { $_.Culture.Name -eq (Get-Culture).Name } | Select-Object -First 1
    if (-not $mine) { $mine = $all[0] }
    $ear = New-Object Speech.Recognition.SpeechRecognitionEngine $mine
    $ear.LoadGrammar((New-Object Speech.Recognition.DictationGrammar))
    $ear.SetInputToWaveStream((New-Object IO.MemoryStream (, $wav)))
    $words = @()
    while ($true) {
        try { $r = $ear.Recognize() } catch [InvalidOperationException] { break }
        if ($null -eq $r) { break }
        $words += $r.Text
    }
    $ear.Dispose()
    ($words -join ' ').Trim()
}

try {
    if ($Say) {
        # Reads the answer aloud. The text comes in the input, so that it is not in the list of processes.
        Add-Type -AssemblyName System.Speech
        $in = New-Object IO.StreamReader ([Console]::OpenStandardInput()), ([Text.Encoding]::UTF8)
        (New-Object Speech.Synthesis.SpeechSynthesizer).Speak($in.ReadToEnd())
        return
    }
    if ($File) { Send-Line ('text ' + (Get-Words ([IO.File]::ReadAllBytes($File)))); return }

    Add-Type -TypeDefinition @'
using System; using System.IO; using System.Runtime.InteropServices; using System.Threading;
public class Mic {
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct Format { public short tag, channels; public int rate, bytes; public short block, bits, extra; }
    [StructLayout(LayoutKind.Sequential)] struct Head { public IntPtr data; public int size, used; public IntPtr user; public int flags, loops; public IntPtr next, other; }
    [DllImport("winmm")] static extern int waveInOpen(out IntPtr h, int device, ref Format f, IntPtr call, IntPtr user, int flags);
    [DllImport("winmm")] static extern int waveInPrepareHeader(IntPtr h, IntPtr head, int size);
    [DllImport("winmm")] static extern int waveInUnprepareHeader(IntPtr h, IntPtr head, int size);
    [DllImport("winmm")] static extern int waveInAddBuffer(IntPtr h, IntPtr head, int size);
    [DllImport("winmm")] static extern int waveInStart(IntPtr h);
    [DllImport("winmm")] static extern int waveInReset(IntPtr h);
    [DllImport("winmm")] static extern int waveInClose(IntPtr h);
    const int Rate = 16000, Part = 3200, Parts = 6, Most = 60;   // A part is a tenth of a second. Never more than a minute.
    volatile bool stop, go; Thread work; MemoryStream sound = new MemoryStream(); public string Error; public int Device = -1;
    public void Start() { work = new Thread(Run); work.IsBackground = true; work.Start(); }
    public void Go() { go = true; }
    public byte[] Stop() {
        // The key is often let go with the last word still on its way.
        if (go) Thread.Sleep(400);
        stop = true; work.Join(3000);
        var all = new MemoryStream(); var w = new BinaryWriter(all); var pcm = sound.ToArray();
        w.Write(new[] {'R','I','F','F'}); w.Write(36 + pcm.Length); w.Write(new[] {'W','A','V','E','f','m','t',' '});
        w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(Rate); w.Write(Rate * 2); w.Write((short)2); w.Write((short)16);
        w.Write(new[] {'d','a','t','a'}); w.Write(pcm.Length); w.Write(pcm); w.Flush();
        return all.ToArray();
    }
    void Run() {
        IntPtr h; var f = new Format { tag = 1, channels = 1, rate = Rate, bytes = Rate * 2, block = 2, bits = 16 };
        int bad = waveInOpen(out h, Device, ref f, IntPtr.Zero, IntPtr.Zero, 0);
        if (bad != 0) { Error = "The microphone could not be opened (" + bad + ")"; return; }
        int size = Marshal.SizeOf(typeof(Head)); var heads = new IntPtr[Parts];
        try {
            for (int i = 0; i < Parts; i++) {
                heads[i] = Marshal.AllocHGlobal(size);
                Marshal.StructureToPtr(new Head { data = Marshal.AllocHGlobal(Part), size = Part }, heads[i], false);
                waveInPrepareHeader(h, heads[i], size); waveInAddBuffer(h, heads[i], size);
            }
            while (!go && !stop) Thread.Sleep(5);
            if (!stop) waveInStart(h);
            var part = new byte[Part]; int at = 0;
            while (!stop && sound.Length < Rate * 2 * Most) {
                var head = (Head)Marshal.PtrToStructure(heads[at], typeof(Head));
                if ((head.flags & 1) == 0) { Thread.Sleep(10); continue; }
                Marshal.Copy(head.data, part, 0, Part); sound.Write(part, 0, head.used);
                double sum = 0; for (int i = 0; i + 1 < head.used; i += 2) { double v = BitConverter.ToInt16(part, i) / 32768.0; sum += v * v; }
                double db = 10 * Math.Log10(sum / Math.Max(1, head.used / 2) + 1e-9);
                Console.Out.WriteLine("level " + (int)Math.Max(0, Math.Min(100, (db + 55) * 2.2))); Console.Out.Flush();
                waveInAddBuffer(h, heads[at], size); at = (at + 1) % Parts;
            }
        } finally {
            waveInReset(h);
            foreach (var p in heads) if (p != IntPtr.Zero) {
                var head = (Head)Marshal.PtrToStructure(p, typeof(Head));
                waveInUnprepareHeader(h, p, size); Marshal.FreeHGlobal(head.data); Marshal.FreeHGlobal(p);
            }
            waveInClose(h);
        }
    }
}
'@
    $mic = New-Object Mic
    $mic.Device = $Device
    $mic.Start()
    Send-Line 'ready'
    while ($null -ne ($line = [Console]::In.ReadLine())) {
        if ($line -eq 'go') { $mic.Go() }
        elseif ($line -eq 'stop') {
            $wav = $mic.Stop()
            if ($mic.Error) { throw $mic.Error }
            if ($Hear) { Send-Line ('text ' + (Get-Words $wav)) } else { Send-Line ('wav ' + [Convert]::ToBase64String($wav)) }
            return
        }
    }
} catch { Send-Line ('error ' + $_.Exception.Message) }
