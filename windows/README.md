# All-in Mode for Windows

A tray switch that keeps a Windows laptop awake with the lid closed, so your coding agent stays reachable from a phone.
The [main README](../README.md#connect-your-agent) shows how to connect each agent.

**Not yet run on a Windows machine.** Run the self-test below first.

![Mockup of a Windows desktop with the All-in Mode tray menu open](../docs/mockup-windows.jpg)

![The Windows tray menu with All-in Mode off and on](../docs/windows-menu.svg)

*Both pictures are generated from the menu text in the code. They are not screenshots.*

1. Copy this folder to the Windows laptop.
2. Run `Self-test.cmd`. It changes the lid and sleep settings for about a second, puts them back, and prints PASS or FAIL.
3. Run `All-in Mode.cmd`, then right-click the bolt icon near the clock (it may be under the ^ arrow) to turn the mode on.

Normal settings come back when you switch off, exit, reach the time limit, or hit 15% battery while unplugged.
To restore them by hand: `powershell -ExecutionPolicy Bypass -File AllInMode.ps1 -Restore`

Log: `%LOCALAPPDATA%\AllInMode\AllInMode.log`. It notes if the laptop slept while the mode was on.

Known limit: many newer laptops use Modern Standby, and some sleep on lid-close even when set to "do nothing",
especially on battery. Test yours before relying on it. `powercfg /a` shows whether it uses "Standby (S0 Low Power Idle)".
