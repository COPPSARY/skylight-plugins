# Desktop lyrics

The words of the song that plays, on your desktop like a wallpaper. Click them, and they fill the whole screen.

- Works with any app that Windows shows on its volume keys, such as Spotify, or a browser.
- Two styles: words on a ball that fly past you on the whole screen, or plain ones in white or green.
- A clock, the songs of the album, the cover, and a player with a volume slider. All of it takes the colours of the cover.

## Start

1. Turn Desktop lyrics on in Skylight under **Settings > Plugins**. The lyrics come with it, and again each time Skylight starts.
2. Play a song, and look at your desktop. The lyrics are behind your windows.

**Hide the lyrics** in its settings, or **Turn off** on its card, puts them away until you show them again.

| On the desktop | |
|---|---|
| Click the words | The whole screen. **Esc** or a click goes back, **Space** pauses, and the left and right arrows change the song. If the words are not in time, the **up** arrow makes them come 0.2 s sooner and the **down** arrow 0.2 s later. That is remembered for each song, and is in the settings too |
| Drag a part | Moves it. The clock, the list, the words with their cover, and the player each go anywhere |
| **Aa** | The next style |
| Click the cover | Looks through the covers of the last songs |
| **Album**, **Up next**, **Recent**, **Top** | The songs of the album, what Spotify plays next, what you played last, and what you played most |
| Click a song in a list, or a cover | Plays it. If Spotify is closed, it opens first. Music that does not come from Spotify is looked for on YouTube Music in your browser |
| Turn the mouse wheel over the list | The other songs in it |
| The magnifier over the list | Type a song or a singer, and click a result to play it. The arrows and **Enter** work too, and **Esc** closes it |
| The screen with an arrow | Moves all of it to the next screen, if there are several |

In Skylight, click Desktop lyrics under **Settings > Plugins** for the screen, the style, left, middle or right, which parts
show, and how dark the wallpaper gets.

## Spotify

There is nothing to set up: no account to connect, no key and no client ID. The Spotify app comes with a small command line
tool, and this plugin uses it to search, to play the song you click, and to see what comes next. It works with whoever is
logged in to the app. Spotify made it, and your password never comes near this plugin.

- It needs the Spotify app on this PC, and Spotify Premium to pick single songs.
- An older Spotify may lack the tool. Then songs are given to it as links, which some versions open without playing. Update Spotify to change that.
- **Recent** and **Top** ask Spotify first. It does not answer for every account. Then they show what was played on this PC while the lyrics were on.

## Glass

The player and the buttons are glass, and the cover and the list can be too. It is the same glass as your Skylight, and
changes with it. Or pick **Glass**, **Frosted**, **Clear** or **My own**, with a colour, how strong it is, the blur, the
colours behind it, the bend at the edge, the outline and the light from above.

## What it sends and keeps

- **The title, the artist and the length of each song go to [lrclib.net](https://lrclib.net)**, a free collection of lyrics that Skylight uses too. Nothing says who you are, but it sees your internet address as any website does.
- That is for all that plays, so also the title of a video in your browser.
- **The title, the artist and the album also go to Apple's music search (itunes.apple.com)**, for the songs of the album. Turn the lists off, and they do not.
- **What you type in the search goes to Spotify** through its app, a moment after you stop typing. If Spotify is closed or finds nothing, it goes to Apple's music search. The small covers come from the picture servers of the two (i.scdn.co and mzstatic.com).
- Only with an older Spotify, the titles, artists and albums of the songs in the lists go to [ListenBrainz](https://listenbrainz.org), which knows their links.
- The last 200 songs, how often each was played, and their covers are kept on this PC in `%APPDATA%\Skylight\desktop-lyrics`, for **Recent** and **Top**. Videos without lyrics are left out. Turn the lyrics off and delete `plays.json` and `recent.json` there to forget them.
- It sends nothing else, unless you click a song that has to be looked for.

## Good to know

- lrclib.net knows when a line starts, not each word. When each word lights up within its line is a guess from how long the words are.
- Songs without synced lyrics show their title.
- It moves if **Animations** is on in Skylight, also when they are off in Windows. The parts lean towards the mouse while it is over that screen.
- It comes in softly when you go back to the desktop. It draws only while some of the desktop can be seen, and rests when the music is paused.
- It lies above the icons on your desktop. They can still be clicked wherever there is no part of it.
- A song that comes up soon is stepped to, so the album or playlist goes on after it. Any other plays on its own, and then Spotify goes on with songs like it.
- A song counts for **Top** once you heard 30 seconds of it.
- If a song cannot be played, the list says why.
- The search takes the keyboard only while it is open.
- It goes away when you close Skylight, and stops when you turn the plugin off.

Windows 10 or 11. If the PC has no Python, Skylight gets its own small copy for plugins. The drawing is C# in the `.ps1` files, which Windows'
own PowerShell compiles when it starts. The letters are Outfit, and Noto Sans Khmer for Khmer, as in Skylight. See [NOTICE](NOTICE).
