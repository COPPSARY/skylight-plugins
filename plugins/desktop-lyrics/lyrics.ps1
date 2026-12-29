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
    $code = foreach ($part in 'gpu', 'songs', 'scene', 'window') { & (Join-Path $PSScriptRoot "$part.ps1") }
    Add-Type -TypeDefinition ($code -join "`n") -ReferencedAssemblies System, System.Core, System.Drawing, System.Web.Extensions
    [Lyr.Shapes]::Read((Join-Path $PSScriptRoot 'shapes.txt'))

    # Asks Windows which song plays, on a thread of its own. This is the same that the volume keys show.
    $media = [PowerShell]::Create().AddScript({
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
        $null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
        $task = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
        $read = [IO.WindowsRuntimeStreamExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsStreamForRead' -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
        function Wait-Async($operation, $type) { $t = $task.MakeGenericMethod($type).Invoke($null, @($operation)); if ($t.Wait(5000)) { $t.Result } }
        function Read-Art($from) {
            if (-not $from) { return }
            $stream = Wait-Async ($from.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType])
            if (-not $stream) { return }
            $in = $read.Invoke($null, @($stream)); $all = New-Object IO.MemoryStream
            try { $in.CopyTo($all) } finally { $in.Dispose() }
            , $all.ToArray()
        }
        $manager = $chosen = $null; $song = ''; $since = [DateTime]::MinValue; $looks = 0
        while (-not [Lyr.App]::Over) {
            $order = [Lyr.App]::Order()
            try {
                if (-not $manager) { $manager = Wait-Async ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]) }
                # The one that plays, and the same as before while it does.
                $all = @($manager.GetSessions()); $current = $manager.GetCurrentSession()
                $same = $all | Where-Object { $chosen -and $_.SourceAppUserModelId -eq $chosen } | Select-Object -First 1
                $live = @($all | Where-Object { "$($_.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing' })
                $it = if ($same -and $live.SourceAppUserModelId -contains $chosen) { $live | Where-Object { $_.SourceAppUserModelId -eq $chosen } | Select-Object -First 1 }
                      elseif ($current -and $live.SourceAppUserModelId -contains $current.SourceAppUserModelId) { $current }
                      elseif ($live) { $live[0] } elseif ($same) { $same } else { $current }
                if (-not $it) { $chosen = $null; $song = ''; [Lyr.App]::None(); continue }
                $chosen = $it.SourceAppUserModelId
                switch -Regex ($order) {
                    '^play$' { $null = $it.TryTogglePlayPauseAsync() }
                    '^(next|prev)( \d+)?$' {
                        $back = $Matches[1] -eq 'prev'; $times = if ($Matches[2]) { [int]$Matches[2] } else { 1 }
                        for ($n = 0; $n -lt $times; $n++) { if ($n) { Start-Sleep -Milliseconds 130 }; $null = Wait-Async $(if ($back) { $it.TrySkipPreviousAsync() } else { $it.TrySkipNextAsync() }) ([bool]) }
                    }
                    '^resume$' { $null = $it.TryPlayAsync() }
                    '^seek (.+)$' { $null = $it.TryChangePlaybackPositionAsync([long]([double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) * 1e7)) }
                }
                if ($order) { Start-Sleep -Milliseconds 150 }
                $about = Wait-Async ($it.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
                if (-not $about -or -not $about.Title) { [Lyr.App]::None(); $song = ''; continue }
                $key = "$($about.Title)`n$($about.Artist)"
                if ($key -ne $song) { $song = $key; $since = [DateTime]::UtcNow; $looks = 0 }
                # The cover often comes a moment after the name.
                $art = $null
                if ($looks -lt 3 -and ([DateTime]::UtcNow - $since).TotalSeconds -ge (0, 1.2, 4)[$looks]) { $looks++; try { $art = Read-Art $about.Thumbnail } catch { } }
                $how = $it.GetPlaybackInfo(); $line = $it.GetTimelineProperties(); $plays = "$($how.PlaybackStatus)" -eq 'Playing'
                $at = $line.Position.TotalSeconds; $age = ([DateTimeOffset]::UtcNow - $line.LastUpdatedTime).TotalSeconds
                if ($plays -and $age -gt 0 -and $age -lt 86400) { $speed = $how.PlaybackRate; if (-not $speed) { $speed = 1 }; $at += $age * $speed }
                [Lyr.App]::Put($about.Title, $about.Artist, $chosen, $about.AlbumTitle, $about.TrackNumber, $art, $line.EndTime.TotalSeconds, $at, $plays, ($how.IsShuffleActive -eq $true))
            } catch { $manager = $null; $script:trouble = "$_ $($_.InvocationInfo.PositionMessage)"; [IO.File]::WriteAllText("$env:APPDATA\Skylight\desktop-lyrics\media-error.txt", $trouble); Start-Sleep -Milliseconds 800 }
        }
    })
    $null = $media.BeginInvoke()
    [Lyr.App]::Run($folder, $Try)
} catch {
    [IO.File]::WriteAllText((Join-Path $folder 'error.txt'), "$(Get-Date)`r`n$_`r`n$($_.ScriptStackTrace)")
} finally { $mutex.ReleaseMutex() }
# At once: other threads may still wait for an answer, for seconds.
[Diagnostics.Process]::GetCurrentProcess().Kill()
