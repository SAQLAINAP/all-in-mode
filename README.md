# All-in Mode

A menu bar switch that keeps this Mac awake with the lid closed, so Claude Code stays reachable from a phone
through Remote Control in Claude's own app. Tested on macOS 27.2, on battery with the lid closed.

A Windows version is in [`windows/`](windows/README.md). It has not been run on a Windows machine yet.

- `./build.sh` builds `All-in Mode.app`. `./test.sh` tests the safety cut-offs against a fake `pmset` (no root).
- Turning on asks for an admin password, because it runs `pmset -a disablesleep 1`. Turning off does not.
- Normal sleep comes back when you switch off, the app quits, the battery reaches 15% while unplugged, or the time limit passes.
- Log, including whether the Mac stayed awake during each lid-close: `~/Library/Logs/AllInMode.log`

If the Mac loses power or crashes while the mode is on, sleep may still be disabled afterwards.
Open the app and choose "Restore normal sleep", or run `sudo pmset -a disablesleep 0`.
