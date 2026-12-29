# Desktop lyrics

The words of the song that plays, on your desktop like a wallpaper. Click them, and they fill the whole screen.

- Works with any app that Windows shows on its volume keys, such as Spotify, or a browser.
- Two styles: words on a ball that fly past you on the whole screen, or plain ones in white or green.
- A clock, the songs you played last, the cover, and a player with a volume slider. All of it takes the colours of the cover.

## Start

1. Turn Desktop lyrics on in Skylight under **Settings > Plugins**.
2. Click it there, then click **Show the lyrics on the desktop**. **Turn on** on its card in the island does the same.
3. Play a song, and look at your desktop. The lyrics are behind your windows.

| On the desktop | |
|---|---|
| Click the words | The whole screen. **Esc** or a click goes back, **Space** pauses, and the arrows change the song |
| Drag a part | Moves it. The clock, the list, the words with their cover, and the player each go anywhere |
| **Aa** | The next style |
| Click the cover | Looks through the covers of the last songs |
| Click a song in the list | Looks for it in Spotify if it came from there, or else on YouTube Music in your browser. Windows cannot play a song by its name |

In Skylight, click Desktop lyrics under **Settings > Plugins** for the style, left, middle or right, which screen, which parts
show, how dark the wallpaper gets, and whether it turns on when you sign in.

## What it sends and keeps

- **The title, the artist and the length of each song go to [lrclib.net](https://lrclib.net)**, a free collection of lyrics that Skylight uses too. Nothing says who you are, but it sees your internet address as any website does.
- That is for all that plays, so also the title of a video in your browser.
- The last 8 songs and their covers are kept on this PC in `%APPDATA%\Skylight\desktop-lyrics`, for the list. Videos without lyrics are left out of it. Delete the folder to forget them.
- It sends nothing else, unless you click a song in the list.

## Good to know

- lrclib.net knows when a line starts, not each word. When each word lights up within its line is a guess from how long the words are.
- Songs without synced lyrics show their title.
- It moves if **Animations** is on in Skylight, also when they are off in Windows. The parts lean towards the mouse while it is over that screen.
- It draws only while some of the desktop can be seen, and rests when the music is paused.
- It lies above the icons on your desktop. They can still be clicked wherever there is no part of it.
- It goes away when you close Skylight, and stops when you turn the plugin off.

Windows 10 or 11, and Python 3.9 or newer, with nothing else to install. The drawing is C# in the `.ps1` files, which Windows'
own PowerShell compiles when it starts. The letters are Ultra and Abril Fatface, see [NOTICE](NOTICE).
