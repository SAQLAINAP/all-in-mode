#!/bin/bash
# Runs the real watchdog script against a fake pmset. Needs no root and changes no settings.
cd "$(dirname "$0")"
BIN="$PWD/All-in Mode.app/Contents/MacOS/AllInMode"
FAIL=0
GOT=$(printf '/Applications/Cursor.app/Contents/MacOS/Cursor\n/usr/local/bin/codex\nclaude\n/Applications/Claude.app/Contents/MacOS/Claude\n/x/Claude Helper\n/usr/bin/cursord\n' | "$BIN" --agents)
if [ "$GOT" = "Claude, Codex, Cursor" ]; then echo "ok   detects agents"; else echo "FAIL detects agents ($GOT)"; FAIL=1; fi
same() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (got $2, wanted $3)"; FAIL=1; fi; }
# Heat levels: 0 nominal, 1 fair, 2 serious, 3 critical.
same "ignores mild heat" "$("$BIN" --heat 1 9999)" false
same "allows a short burst of serious heat" "$("$BIN" --heat 2 60)" false
same "cuts off after lasting serious heat" "$("$BIN" --heat 2 120)" true
same "cuts off at once when critical" "$("$BIN" --heat 3 0)" true
same "time left, hours and minutes" "$("$BIN" --time-left 9600)" "2 h 40 min"
same "time left, whole hours" "$("$BIN" --time-left 14400)" "4 h"
same "time left, under an hour" "$("$BIN" --time-left 61)" "2 min"
same "time left, never negative" "$("$BIN" --time-left -5)" "0 min"

# Each watchdog case runs in its own folder with its own fake pmset, all at the same time.
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
batt() { printf "Now drawing from '%s'\n -InternalBattery-0 (id=1234567)\t%s%%; discharging; 2:04 remaining\n" "$1" "$2" > "$T/batt"; }
check() { same "$1" "$(cat "$T/state")" "$2"; }
start() { touch "$T/a flag"; /bin/bash -c "$("$BIN" --print-watchdog "$T/pmset" "$T/a flag" "$1" 15 "$2")"; }
setup() {
  T="$ROOT/$1"; mkdir "$T"
  printf '#!/bin/bash\nif [ "$2" = batt ]; then cat "%s/batt"; else echo "$3" > "%s/state"; fi\n' "$T" "$T" > "$T/pmset"
  chmod +x "$T/pmset"; batt "Battery Power" 80
}

switch_off() { start $$ 0; sleep 3; check "stays on while healthy" 1; rm "$T/a flag"; sleep 3; check "restores sleep on switch-off" 0; }
low_battery() { start $$ 0; sleep 2; batt "Battery Power" 15; sleep 3; check "restores sleep at battery floor" 0; }
plugged_in() { batt "AC Power" 10; start $$ 0; sleep 4; check "ignores low battery when plugged in" 1; rm "$T/a flag"; sleep 2; }
time_limit() { start $$ 3; sleep 7; check "restores sleep at time limit" 0; }
app_dies() { sleep 300 & A=$!; start $A 0; sleep 2; kill $A; wait $A 2>/dev/null; sleep 3; check "restores sleep if the app dies" 0; }

CASES="switch_off low_battery plugged_in time_limit app_dies"
for c in $CASES; do ( FAIL=0; setup $c; $c; exit $FAIL ) > "$ROOT/$c.txt" 2>/dev/null & PIDS="$PIDS $!"; done
for p in $PIDS; do wait $p || FAIL=1; done
for c in $CASES; do cat "$ROOT/$c.txt"; done
exit $FAIL
