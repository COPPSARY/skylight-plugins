# Adding a plugin

[How to make a plugin](https://github.com/COPPSARY/skylight/blob/main/docs/plugins.md) explains the card, the buttons
and `plugin.json`. This page is about getting yours into the list.

## Which kind is yours?

| | A plugin with its files here | An app that adds itself |
|---|---|---|
| **For** | A script | A program people install anyway |
| **You send** | `plugin.json`, the script, `logo.png` and `listing.json` | `logo.png` and `listing.json` |
| **People click** | **Install** | **Get it**, which opens your website |
| **`kind`** | `folder` | `app` |

## listing.json

| Name | What | |
|---|---|---|
| `kind` | `folder` or `app` | Needed |
| `updates` | `skylight`: Skylight offers your new versions. `own`: you update it yourself, and Skylight leaves it alone. Always `own` for an app | Needed |
| `github` | Your user name on GitHub. Only you, or somebody you agree to, changes the plugin later | Needed |
| `systems` | Some of `windows`, `macos` and `linux`. Only those you tried | Needed |
| `skylight` | The oldest version it works with, such as `0.8.6` | Needed |
| `license` | Such as `MIT` | Needed |
| `needs` | Programs people must have, such as `["Python", "GitHub CLI"]` | |

An app has its `name`, `description`, `author`, `website` and `command` here as well. The command has to be exactly the
one your app writes to its `plugin.json`, as people only see a ✓ then. See
[Skylight Control](plugins/skylight-control/listing.json).

## The rules

`python check.py` looks at these:

- The folder has a short name in `a-z`, `0-9` and `-`. It is the id, and stays the same for good.
- `name`, `description`, `author`, `version` and `website` are there.
- `logo.png` is a square PNG, from 64 to 1024 pixels.
- Everything else is source that a person can read: no programs, archives or minified code. At most 20 files and 512 KB.
- The one exception is a TrueType font (`.ttf`) of up to 128 KB, with its license in a file called `NOTICE`. Leave out the
  letters you do not need, and its hinting, as that is a program.
- If there are `settings`, Skylight can show all of them. It leaves out what is wrong without a word.
- `start`, if it is there, is the `id` of an action. Skylight does it when the plugin is turned on and when Skylight starts.
- Only Skylight Dock and Skylight Control have `programs`. They come from releases of Skylight itself, and
  `python release.py` fills them in.
- The command is `python`, `python3`, `node` or `sh` with a file of the plugin, and at most 60 characters long.

A maintainer looks at these:

- It does what its description says, and nothing else.
- It does not download and run other code, nor install packages.
- It reads and sends only what it needs. If it sends anything, its description or a `README.md` beside it says so.
- What `start` does is needed for the plugin to work, and nothing of it stays once the plugin is turned off.
- It asks for no passwords. Keys stay in a file or the keychain of the user, never in the plugin.
- Its name and logo are yours to use.

## New versions

Change the files, raise `version`, and open a pull request. With `updates` set to `skylight`, people see an
**Update** button after it is merged. If the command changes, they are asked to agree to it again.

If you update it yourself, with `own`, the ✓ goes away on computers where its files are no longer the ones here.

## Taking one out

Delete its folder, and add its id and the reason to `removed.json`. Skylight then turns it off for everyone who has it
and shows them the reason. The id cannot be used again.
