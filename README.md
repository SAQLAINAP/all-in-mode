# All-in Mode

[![Tests](https://github.com/SAQLAINAP/all-in-mode/actions/workflows/test.yml/badge.svg)](https://github.com/SAQLAINAP/all-in-mode/actions/workflows/test.yml)

Close your laptop, walk away, and keep using your coding agent from your phone.

![Mockup of a phone showing a finished coding task beside a closed laptop](docs/mockup-phone-and-laptop.jpg)

All-in Mode is a small switch for macOS and Windows that keeps a laptop awake with the lid closed. Your phone connects
through the agent's own remote feature, so there is no extra server to run. It works with Claude Code, Codex,
Grok Build (formerly Cursor), GitHub Copilot CLI, OpenCode and Antigravity.

## What it looks like

| macOS: menu bar | Windows: system tray |
|:---:|:---:|
| ![Mockup of a Mac desktop with the All-in Mode menu open](docs/mockup-mac.jpg) | ![Mockup of a Windows desktop with the All-in Mode tray menu open](docs/mockup-windows.jpg) |
| **Tested** on macOS 27.2 with Claude Code: over 20 minutes on battery with the lid closed, no sleep | **Tests pass on a Windows Server machine at GitHub.** Not yet tried on a real laptop with the lid closed, so run the self-test first |

<details>
<summary>The menus up close, off and on</summary>

**macOS**

![The macOS menu with All-in Mode off and on](docs/mac-menu.svg)

**Windows**

![The Windows tray menu with All-in Mode off and on](docs/windows-menu.svg)

</details>

*All pictures are generated from the apps' real menu text. They are mockups, not screenshots, and your agent's phone app
will look different from the one shown.*

## How it works

![With All-in Mode on, a phone reaches the closed laptop through the agent's servers. With it off, the laptop sleeps.](docs/how-it-works.svg)

## Set up

### macOS

You need Xcode's command line tools (`xcode-select --install`).

```bash
git clone https://github.com/SAQLAINAP/all-in-mode.git
cd all-in-mode
./build.sh
open "All-in Mode.app"
```

A bolt icon appears in the menu bar.

### Windows

1. Download this repo (**Code > Download ZIP**), unzip it and open the `windows` folder.
2. Run `Self-test.cmd`. It changes the lid and sleep settings for about a second, puts them back, and prints PASS or FAIL.
3. If it passes, run `All-in Mode.cmd`. A bolt icon appears near the clock. It may be under the **^** arrow.

## Use it

1. **Connect your phone** to your agent. See [Connect your agent](#connect-your-agent).
2. **Open the menu:** click the bolt on a Mac, or right-click it on Windows.
3. **Pick a time limit.** The default is 4 hours.
4. **Turn All-in mode on.** A Mac asks for your password.
5. **Close the lid** and carry on from your phone.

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

Normal sleep comes back when you switch off, the app quits, the battery reaches 15% while unplugged, or the time limit
passes. The Mac app also switches off if the Mac overheats. If that happens with the lid closed, the Mac goes to sleep.

| | macOS | Windows |
|---|---|---|
| **What it changes** | `pmset -a disablesleep 1` | Lid-close action and sleep timer, saved first and put back afterwards |
| **Admin password** | Needed to turn on, not to turn off | Not normally needed |
| **After a crash or power loss** | Open the app and choose "Restore normal sleep", or run `sudo pmset -a disablesleep 0` | Restores itself at the next sign-in, or run `powershell -ExecutionPolicy Bypass -File AllInMode.ps1 -Restore` |
| **Did it stay awake?** | The menu tells you when you open the lid | The log notes if the laptop slept |
| **Heat cut-off** | At once if macOS reports critical heat, or after 2 minutes of serious heat | Not yet |
| **Time left in the menu** | Yes | Not yet |
| **Open at login** | Tick it in the menu | Not yet |
| **Log** | `~/Library/Logs/AllInMode.log` | `%LOCALAPPDATA%\AllInMode\AllInMode.log` |
| **Tests** | `./test.sh` uses a fake `pmset` and leaves your settings alone | `Self-test.cmd`. `windows/test.ps1` also starts the real app and checks that it recovers from a crash |

- A laptop that is shut down can't be reached.
- A closed laptop doing heavy work gets warm. Give it some airflow.
- On a work laptop, check that your IT team allows this.
- **Windows with Modern Standby:** some newer laptops sleep on lid-close even when set to "do nothing", especially on
  battery. Test yours before relying on it. `powercfg /a` shows whether it uses "Standby (S0 Low Power Idle)".

## Licence

[MIT](LICENSE). This is an unofficial project, not made or endorsed by any of the companies whose agents it mentions.
