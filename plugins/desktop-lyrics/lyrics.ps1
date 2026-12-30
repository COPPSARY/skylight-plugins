# Shows the lyrics on the desktop until it is told to stop. It runs in Windows' own PowerShell, which compiles the C# in the other files.
# -Try shows it without Skylight, for trying it out.
param([switch]$Try)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $env:APPDATA 'Skylight\desktop-lyrics'
$null = New-Item -ItemType Directory -Force $folder
$new = $false
$mutex = New-Object Threading.Mutex $true, 'SkylightDesktopLyrics', ([ref]$new)
if (-not $new) { return }

try {
    $code = foreach ($part in 'gpu', 'spotify', 'songs', 'scene', 'window') { & (Join-Path $PSScriptRoot "$part.ps1") }
    Add-Type -TypeDefinition ($code -join "`n") -ReferencedAssemblies System, System.Core, System.Drawing, System.Web.Extensions
    [Lyr.Shapes]::Read((Join-Path $PSScriptRoot 'shapes.txt'))

    # Windows knows which song plays, and has the buttons for it. This is the same that the volume keys show.
    $both = {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
        $null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
        $task = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
        function Wait-Async($operation, $type, $most = 5000) { $t = $task.MakeGenericMethod($type).Invoke($null, @($operation)); if ($t.Wait($most)) { $t.Result } }
        function Get-Manager { Wait-Async ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]) }
        function Write-Trouble($what) { try { [IO.File]::WriteAllText("$env:APPDATA\Skylight\desktop-lyrics\media-error.txt", "$what $($what.InvocationInfo.PositionMessage)") } catch { } }
        $manager = $null
    }
    # One only does what is clicked, so that a click never waits for anything else.
    $hands = {
        while (-not [Lyr.App]::Over) {
            $order = [Lyr.App]::Order(); if (-not $order) { continue }
            try {
                if (-not $manager) { $manager = Get-Manager }
                $it = @($manager.GetSessions()) | Where-Object { $_.SourceAppUserModelId -eq [Lyr.App]::Chosen } | Select-Object -First 1
                if (-not $it) { $it = $manager.GetCurrentSession() }
                if (-not $it) { continue }
                switch -Regex ($order) {
                    '^(pause|resume)$' {
                        # Some apps only know one button for both.
                        $can = $it.GetPlaybackInfo().Controls
                        $null = if ($order -eq 'pause' -and $can.IsPauseEnabled) { $it.TryPauseAsync() } elseif ($order -eq 'resume' -and $can.IsPlayEnabled) { $it.TryPlayAsync() } else { $it.TryTogglePlayPauseAsync() }
                    }
                    '^(next|prev)( \d+)?$' {
                        $back = $Matches[1] -eq 'prev'; $times = if ($Matches[2]) { [int]$Matches[2] } else { 1 }
                        for ($n = 0; $n -lt $times; $n++) {
                            if ($n) { Start-Sleep -Milliseconds 130 }
                            $step = if ($back) { $it.TrySkipPreviousAsync() } else { $it.TrySkipNextAsync() }
                            if ($times -gt 1) { $null = Wait-Async $step ([bool]) 1000 }
                        }
                    }
                    '^seek (.+)$' { $null = $it.TryChangePlaybackPositionAsync([long]([double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) * 1e7)) }
                }
            } catch { $manager = $null; Write-Trouble $_ }
        }
    }
    # The other only looks which song plays.
    $eyes = {
        $read = [IO.WindowsRuntimeStreamExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsStreamForRead' -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
        function Read-Art($from) {
            if (-not $from) { return }
            $stream = Wait-Async ($from.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType]) 1500
            if (-not $stream) { return }
            $in = $read.Invoke($null, @($stream)); $all = New-Object IO.MemoryStream
            try { $in.CopyTo($all) } finally { $in.Dispose() }
            , $all.ToArray()
        }
        function Send-Song($it, $about, $art) {
            $how = $it.GetPlaybackInfo(); $line = $it.GetTimelineProperties(); $plays = "$($how.PlaybackStatus)" -eq 'Playing'
            $at = $line.Position.TotalSeconds; $age = ([DateTimeOffset]::UtcNow - $line.LastUpdatedTime).TotalSeconds
            if ($plays -and $age -gt 0 -and $age -lt 86400) { $speed = $how.PlaybackRate; if (-not $speed) { $speed = 1 }; $at += $age * $speed }
            [Lyr.App]::Put($about.Title, $about.Artist, $it.SourceAppUserModelId, $about.AlbumTitle, $about.TrackNumber, $art, $line.EndTime.TotalSeconds, $at, $plays, ($how.IsShuffleActive -eq $true))
        }
        $chosen = $null; $song = ''; $since = [DateTime]::MinValue; $looks = 0
        while (-not [Lyr.App]::Over) {
            [Lyr.App]::Rest()
            try {
                if (-not $manager) { $manager = Get-Manager }
                # The one that plays, and the same as before while it does.
                $all = @($manager.GetSessions()); $it = $null
                if ($all.Count -eq 1) { $it = $all[0] } elseif ($all.Count) {
                    $current = $manager.GetCurrentSession()
                    $same = $all | Where-Object { $chosen -and $_.SourceAppUserModelId -eq $chosen } | Select-Object -First 1
                    $live = @($all | Where-Object { "$($_.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing' })
                    $it = if ($same -and $live.SourceAppUserModelId -contains $chosen) { $live | Where-Object { $_.SourceAppUserModelId -eq $chosen } | Select-Object -First 1 }
                          elseif ($current -and $live.SourceAppUserModelId -contains $current.SourceAppUserModelId) { $current }
                          elseif ($live) { $live[0] } elseif ($same) { $same } else { $current }
                }
                if (-not $it) { $chosen = $null; $song = ''; [Lyr.App]::None(); continue }
                $chosen = [Lyr.App]::Chosen = $it.SourceAppUserModelId
                $about = Wait-Async ($it.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]) 1500
                if (-not $about) { continue }
                if (-not $about.Title) { [Lyr.App]::None(); $song = ''; continue }
                $key = "$($about.Title)`n$($about.Artist)"
                if ($key -ne $song) { $song = $key; $since = [DateTime]::UtcNow; $looks = 0 }
                # The name first, as the cover can take long. That often comes a moment later too.
                Send-Song $it $about $null
                if ($looks -lt 3 -and ([DateTime]::UtcNow - $since).TotalSeconds -ge (0, 1.2, 4)[$looks]) { $looks++; $art = $null; try { $art = Read-Art $about.Thumbnail } catch { }; if ($art) { Send-Song $it $about $art } }
            } catch { $manager = $null; Write-Trouble $_; Start-Sleep -Milliseconds 800 }
        }
    }
    $running = foreach ($part in $hands, $eyes) { $one = [PowerShell]::Create().AddScript("$both`n$part"); $null = $one.BeginInvoke(); $one }
    [Lyr.App]::Run($folder, $Try)
} catch {
    [IO.File]::WriteAllText((Join-Path $folder 'error.txt'), "$(Get-Date)`r`n$_`r`n$($_.ScriptStackTrace)")
} finally { $mutex.ReleaseMutex() }
# At once: other threads may still wait for an answer, for seconds.
[Diagnostics.Process]::GetCurrentProcess().Kill()
