# Plugins for Skylight

Small programs that add a card to [Skylight](https://github.com/COPPSARY/skylight), the island at the top of your desktop.
This is the list that Skylight's settings show under **Plugins**, **Browse plugins**.

> Browsing and installing come with Skylight 0.8.7. In 0.8.6 you can already use these: copy a folder from
> [`plugins`](plugins) to your plugins folder, without its `listing.json`, and turn it on in the settings.

## What the ✓ means

A maintainer looked at this version of the plugin before it came in. It does **not** mean that it is safe: a plugin
can do all that you can, and people miss things. Only install what you need, from authors you trust.

- **A plugin with its files here:** the files you get are exactly the ones that were looked at.
- **An app that adds itself**: only its entry here was looked at, not the app.
- **Skylight Dock and Skylight Control** are ours. They are programs, so they come from our own releases on GitHub, and
  Skylight checks that they are exactly the ones named here.

Found something harmful? Please [report it in private](https://github.com/COPPSARY/skylight-plugins/security/advisories/new).

## Add yours

1. Fork this repo and copy [`template`](template) to `plugins/your-plugin`.
2. Change its files, and try it in Skylight.
3. Run `python check.py`. It says what is wrong, if anything.
4. Open a pull request.

After the automatic check, one maintainer looks at it. When it is merged, it is in the list a few minutes later.
[Contributing](CONTRIBUTING.md) has the rules and all details.

## Licence

Each plugin has the licence that its `listing.json` names. Everything else here is under the [MIT License](LICENSE).
