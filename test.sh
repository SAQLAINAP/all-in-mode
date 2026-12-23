#!/bin/bash
# Runs the real watchdog script against a fake pmset. Needs no root and changes no settings.
cd "$(dirname "$0")"
BIN="$PWD/All-in Mode.app/Contents/MacOS/AllInMode"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cat > "$T/pmset" <<P
#!/bin/bash
if [ "\$2" = batt ]; then cat "$T/batt"; else echo "\$3" > "$T/state"; fi
P
chmod +x "$T/pmset"
FAIL=0
GOT=$(printf '/Applications/Cursor.app/Contents/MacOS/Cursor\n/usr/local/bin/codex\nclaude\n/Applications/Claude.app/Contents/MacOS/Claude\n/x/Claude Helper\n/usr/bin/cursord\n' | "$BIN" --agents)
if [ "$GOT" = "Claude, Codex, Cursor" ]; then echo "ok   detects agents"; else echo "FAIL detects agents ($GOT)"; FAIL=1; fi
batt() { printf "Now drawing from '%s'\n -InternalBattery-0 (id=1234567)\t%s%%; discharging; 2:04 remaining\n" "$1" "$2" > "$T/batt"; }
check() { local s; s=$(cat "$T/state"); if [ "$s" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1 (state $s, wanted $2)"; FAIL=1; fi; }
start() { touch "$T/a flag"; /bin/bash -c "$("$BIN" --print-watchdog "$T/pmset" "$T/a flag" "$1" 15 "$2")"; }

batt "Battery Power" 80; sleep 300 & A=$!
start $A 0; sleep 3; check "stays on while healthy" 1
rm "$T/a flag"; sleep 2; check "restores sleep on switch-off" 0
start $A 0; sleep 2; batt "Battery Power" 15; sleep 2; check "restores sleep at battery floor" 0
batt "AC Power" 10; start $A 0; sleep 3; check "ignores low battery when plugged in" 1
rm "$T/a flag"; sleep 2
batt "Battery Power" 80; start $A 3; sleep 6; check "restores sleep at time limit" 0
start $A 0; sleep 2; kill $A; wait $A 2>/dev/null; sleep 2; check "restores sleep if the app dies" 0
exit $FAIL
