# All-in Mode

Close your laptop, walk away, and keep using Claude Code from your phone.

All-in Mode is a small switch that keeps a laptop awake with the lid closed. Your phone connects through
Remote Control in Claude's own app, so there is no extra phone app or server to set up.

![With All-in Mode on, a phone reaches the closed laptop through Claude's servers. With it off, the laptop sleeps.](docs/how-it-works.svg)

| Version | Status |
|---|---|
| macOS (menu bar) | Tested on macOS 27.2: 10 minutes on battery with the lid closed, no sleep and no dropped connection |
| Windows (tray) | Written but **not yet run on a Windows machine**. See [`windows/`](windows/README.md) |

## Set up on a Mac

You need Xcode's command line tools (`xcode-select --install`).

```bash
git clone https://github.com/SAQLAINAP/all-in-mode.git
cd all-in-mode
./build.sh
open "All-in Mode.app"
```

A bolt icon appears in the menu bar.

![The macOS menu with All-in Mode off and on](docs/mac-menu.svg)

*Illustration, not a screenshot. Details may look slightly different on your Mac.*

## Use it

1. **Connect your phone.** Turn on Remote Control for your Claude Code session, then open it in the **Code** tab of the Claude mobile app. In the terminal, type `/remote-control`.
2. **Pick a time limit** in the bolt menu. The default is 4 hours.
3. **Choose "Turn All-in mode on…"** and enter your Mac password.
4. **Close the lid** and carry on from your phone.

When you open the lid, the menu says whether the Mac stayed awake.

The laptop still needs internet. On the move, connect it to your phone's hotspot before you close the lid.

## Good to know

- Normal sleep comes back when you switch off, the app quits, the battery reaches 15% while unplugged, or the time limit passes.
- It asks for an admin password because it runs `pmset -a disablesleep 1`. Turning off needs no password.
- A laptop that is shut down can't be reached.
- A closed laptop doing heavy work gets warm. Give it some airflow.
- On a work laptop, check that your IT team allows this.
- Log: `~/Library/Logs/AllInMode.log`

If the Mac loses power or crashes while the mode is on, sleep may still be disabled afterwards.
Open the app and choose "Restore normal sleep", or run `sudo pmset -a disablesleep 0`.

`./test.sh` checks the safety cut-offs against a fake `pmset`, without changing your settings.

## Licence

[MIT](LICENSE). This is an unofficial project, not made or endorsed by Anthropic.
