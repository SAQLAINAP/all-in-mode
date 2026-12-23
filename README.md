# All-in Mode

Close your laptop, walk away, and keep using your coding agent from your phone.

![Mockup of a phone showing a finished coding task beside a closed laptop](docs/mockup-phone-and-laptop.jpg)

*Mockup. The chat is a shortened version of a real test, shown in a generic app. Your agent's app will look different.*

All-in Mode is a small switch that keeps a laptop awake with the lid closed. Your phone connects
through the agent's own remote feature, so there is no extra server to run. It works with Claude Code, Codex,
Grok Build (formerly Cursor), GitHub Copilot CLI, OpenCode and Antigravity.

![With All-in Mode on, a phone reaches the closed laptop through the agent's servers. With it off, the laptop sleeps.](docs/how-it-works.svg)

| Version | Status |
|---|---|
| macOS (menu bar) | Tested on macOS 27.2: with Claude Code, on battery with the lid closed for over 20 minutes, no sleep |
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

![Mockup of a Mac desktop with the All-in Mode menu open](docs/mockup-mac.jpg)

The icon and menu change when the mode is on:

![The macOS menu with All-in Mode off and on](docs/mac-menu.svg)

*Both pictures are generated from the app's real menu text. They are not screenshots, so details may look slightly different on your Mac.*

## Use it

1. **Connect your phone** to your agent. See [Connect your agent](#connect-your-agent).
2. **Pick a time limit** in the bolt menu. The default is 4 hours.
3. **Choose "Turn All-in mode on…"** and enter your Mac password.
4. **Close the lid** and carry on from your phone.

When you open the lid, the menu says whether the Mac stayed awake.

The laptop still needs internet. On the move, connect it to your phone's hotspot before you close the lid.

## Connect your agent

All-in Mode keeps the whole laptop awake, so it doesn't need setting up for each agent. Each agent has its own way in
from a phone:

| Agent | On the laptop | On the phone |
|---|---|---|
| **Claude Code** | Type `/remote-control`, or turn on Remote Control for the session in the desktop app | Claude app, **Code** tab ([docs](https://code.claude.com/docs/en/remote-control)) |
| **Codex** | ChatGPT desktop app: Settings > Connections > Control this Mac or PC. Can't be set up from the Codex CLI | ChatGPT app ([docs](https://learn.chatgpt.com/docs/remote-connections)) |
| **Grok Build CLI** | Type `/remote`, then press Enter on Remote Control until it says Connected | Grok Build app ([docs](https://docs.grok.com/build/features/remote-control)) |
| **Grok Build desktop** (formerly Cursor) | Turn on Remote Control in Settings > Agents, then type `/remote-control`. Beta, needs a paid plan | Grok Build app ([docs](https://docs.grok.com/build/agents-window/help/ai-features/mobile-app.md)) |
| **GitHub Copilot CLI** | `/environments` > Incoming connections > Accept remote connections, then `/remote on` | GitHub Mobile, or github.com ([docs](https://docs.github.com/en/copilot/how-tos/copilot-cli/steer-remotely)) |
| **OpenCode** | Run `opencode pair --remote`. This makes your OpenCode server reachable from the internet, protected by its password | Browser or OpenCode app ([docs](https://opencode.ai/docs/web/)) |
| **Antigravity** | Antigravity app or CLI, signed in to the same Google account | Antigravity Mobile ([docs](https://antigravity.google/docs)) |

**Only Claude Code has been tested with All-in Mode so far.** The other steps come from each vendor's docs, checked in
December 2026, and may change. Work accounts may need an admin to turn the feature on.

Some of these apps have their own "keep awake" setting. Check whether it covers a closed lid: Codex's docs, for example,
say a closed lid also needs an external display.

Using something else? All-in Mode still keeps it running. To reach it from a phone, use that tool's own remote feature,
or SSH over a private network such as Tailscale.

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

[MIT](LICENSE). This is an unofficial project, not made or endorsed by any of the companies whose agents it mentions.
