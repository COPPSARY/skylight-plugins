# Talk

Hold a key, talk, and let go. Claude, Codex or Gemini answers on the island.

- "What is 15 percent of 240?"
- "Open Spotify" or "Open my downloads folder"
- "Check the open issues on my Skylight repo"
- "Go to the folder shop on my desktop and tell me what is not committed yet"

## Start

1. Turn Talk on in Skylight under **Settings > Plugins**. The island opens on it.
2. Hold **Right Ctrl** for two seconds, talk once it says *Listening*, and let go.

From then on it is there whenever Skylight is. **Pause** on its card stops it until you let it go on. You choose there who
answers, and whether answers are read aloud.

In Skylight, click Talk under **Settings > Plugins** to change the microphone (and test it), the key, how long to hold it,
and who answers. There is no folder to set: say which one you mean, and it finds it and stays there until you name another.
After an answer Talk listens again, so you can just talk back. It sends what you said once you pause, and ends when you say
nothing for a while, say "stop", or tap the key. **Keep listening** in the settings turns that off.
Most laptops handle Fn by themselves and never tell Windows, so Fn cannot be the key there.

## Who answers

| | Questions | Opens things | Works in folders | Needs |
|---|---|---|---|---|
| Claude | yes | yes | yes, and asks on the island first | Claude Code, signed in |
| Codex | yes | no | reads only | Codex, signed in |
| Gemini | yes | yes | no | a key from aistudio.google.com |

Claude answers with Sonnet and without your connectors, as that takes a third of the time. Both can be changed in the settings.

## What it hears and sends

- It looks only at whether the chosen key is down, and, while it is held, whether any other key is. It keeps no keys.
- It records only while the island shows that it listens, for a minute at most: while you hold the key, and after an answer until you pause. The sound is never saved to a file.
- Without a Gemini key, Windows turns the sound into words on this PC. With one, **the sound goes to Google**, unless you choose Windows in the settings.
- The words go to the assistant you chose. Google may keep a chat with Gemini for a while.
- Skylight and Talk both keep the Gemini key locked by Windows, so only your user can read it. Talk keeps its files in `%APPDATA%\Skylight\talk`. Your last question and answer are there too, while Talk is on.

## What it may do by itself

Read, see the names in a folder and how a git project there stands, look at issues and pull requests with `gh`, and open apps, folders, common documents, plain https addresses and web searches.
For all else Claude asks, and you answer on the island. Programs, scripts and shortcuts are never opened by a path.

Windows only. Python 3.10 or newer, with nothing else to install.
