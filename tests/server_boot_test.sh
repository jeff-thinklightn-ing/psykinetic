#!/usr/bin/env bash
# The server as the box runs it (decision 450): the "Linux Server" preset
# exported as a pack (the box's own export: dedicated_server, art/audio left
# out, scripts as binary tokens) and booted by this Godot's Windows release
# template, the same runtime as the box's, beside it under the pack's name,
# on a fresh user:// with no snapshot; a headless client joins so a zone
# wakes and ticks. Fails on a failed export or boot, no client joining, or
# any "SCRIPT ERROR" / "ERROR:" line: what only the exported pack hits (a
# resource the filters leave out, a script that loads only in the editor)
# turned up first on the box. The server listens on 127.0.0.1 only (--bind)
# and runs from one path per checkout (build/server_boot), so Windows'
# firewall, which asks once per program path for a listener on every
# address, doesn't ask on each landing (450 amended; Jeff had about twenty
# prompts in an evening from a fresh temp folder each time).
#   tests/server_boot_test.sh   exit 0 = it boots clean
# Godot is taken from $GODOT_PATH, or `godot` on PATH; the templates from
# Godot's export_templates folder for its version.
# On Linux (saturn, a landing_remote landing's server_boot part; TASK 29) the
# pack boots on linux_release.x86_64, the box's own platform, from
# ~/.local/share/godot/export_templates/<version>/ (XDG_DATA_HOME's): the same
# lines and checks, its user:// a temp folder through XDG_DATA_HOME, its
# listeners read with ss. On Windows, as before, the Windows release template.
set -u
case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) windows=1 ;;
	*) windows="" ;;
esac
# A path as Godot takes it: Windows' own form there, as it is elsewhere.
native() { if [ -n "$windows" ]; then cygpath -w "$1"; else printf '%s' "$1"; fi; }

GODOT="${GODOT_PATH:-godot}"
case "$GODOT" in
	*_console.exe) ;;
	*.exe)
		console="${GODOT%.exe}_console.exe"
		if [ -f "$console" ]; then GODOT="$console"; fi
		;;
esac

cd "$(dirname "$0")/.."
. tests/godot_log.sh  # Its logs in build/logs (decision 664).
. tests/test_ports.sh
PORT=$((17892 + PORT_OFFSET))
ADMIN=$((PORT + 1))
STATUS=$((PORT + 2))
DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT
BIN=build/server_boot
mkdir -p "$BIN"

fail() {
	echo "FAIL  $1"
	# The client's and server's own output kept past the trap (450 amended (3)): try 2 of
	# v0.1.241's cut had a client error loop no file held after it.
	[ -f "$DIR/client.log" ] && cp "$DIR/client.log" build/logs/server_boot_client_stdout.log
	[ -f "$DIR/server.log" ] && cp "$DIR/server.log" build/logs/server_boot_server.log
	for log in "$DIR"/*.log; do
		[ -f "$log" ] && { echo "--- $(basename "$log")"; grep -v "savepack\|^\[test\] \(tiles\|slots\)" "$log" | tail -40; }
	done
	echo
	echo "RESULT: FAIL"
	exit 1
}

version="$("$GODOT" --version | cut -d. -f1-4)"
if [ -n "$windows" ]; then
	templates="${APPDATA:-}/Godot/export_templates/$version"
	[ -f "$templates/windows_release_x86_64.exe" ] || fail "no Windows release template for $version in $templates (the editor's Export > Manage Export Templates)"
else
	templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version"
	[ -f "$templates/linux_release.x86_64" ] || fail "no Linux release template for $version in $templates"
fi

started=$(date +%s)
"$GODOT" --log-file "$(godot_log server_boot_export)" --headless --path . --export-pack "Linux Server" "$(native "$DIR/server.pck")" </dev/null >"$DIR/export.log" 2>&1 \
	|| fail "the Linux Server pack did not export"
[ -s "$DIR/server.pck" ] || fail "the export made no pack"
echo "PASS  the Linux Server pack exported ($(( $(date +%s) - started )) s, $(du -k "$DIR/server.pck" | cut -f1) KB)"

# The template finds server.pck beside server.exe; release templates refuse
# --main-pack. The console wrapper runs server.exe and passes its output.
cp "$DIR/server.pck" "$BIN/server.pck" || fail "could not copy the pack to $BIN (a server from an earlier run still running?)"
if [ -n "$windows" ]; then
	cp "$templates/windows_release_x86_64.exe" "$BIN/server.exe" || fail "could not copy the template to $BIN"
	cp "$templates/windows_release_x86_64_console.exe" "$BIN/server.console.exe" || fail "could not copy the console template to $BIN"
	SERVER="$BIN/server.console.exe"
else
	# On Linux the template finds server.pck beside server.x86_64 the same way.
	cp "$templates/linux_release.x86_64" "$BIN/server.x86_64" && chmod +x "$BIN/server.x86_64" || fail "could not copy the template to $BIN"
	SERVER="$BIN/server.x86_64"
fi
mkdir -p "$DIR/appdata"
# user:// on a fresh folder: APPDATA on Windows, XDG_DATA_HOME elsewhere (each ignores the other).
USERDIR="$(native "$DIR/appdata")"
started=$(date +%s)
# Waits on lines, not times: beside the suite a client took over 6 s to join
# (perf's first landing of this). The server's own exit bounds the run.
# The client starts once the server is ready, not once it listens: it listens
# before its _boot loads the wilds, and beside the suite that load ran some
# 30 s past the client's own 25 (economy's and items' landings, 2026-10-23:
# "connecting", never seen, final tick=0). The admin console opens after the
# boot. The server stops when the client is done (--test-exit-on), bounded
# by --test-exit-after.
STOP="$DIR/stop"
APPDATA="$USERDIR" XDG_DATA_HOME="$USERDIR" timeout 180 "$SERVER" --headless --server --bind=127.0.0.1 "--port=$PORT" "--admin-port=$ADMIN" \
	"--status-port=$STATUS" "--state=$(native "$DIR/world.json")" --token=boottest "--test-exit-on=$(native "$STOP")" --test-exit-after=150 --test-temple-day \
	</dev/null >"$DIR/server.log" 2>&1 &
server=$!
for _ in $(seq 1 480); do
	grep -q "\[admin\] console on" "$DIR/server.log" 2>/dev/null && break
	kill -0 "$server" 2>/dev/null || break
	sleep 0.25
done
# Where it listens, while it runs: 127.0.0.1, not every address.
if [ -n "$windows" ]; then
	netstat -an -p UDP 2>/dev/null | grep -E "[:.]($PORT|$STATUS)[[:space:]]" >"$DIR/bound.txt"
else
	ss -uan 2>/dev/null | grep -E "[:.]($PORT|$STATUS)[[:space:]]" >"$DIR/bound.txt"
fi
# The client stops once the server has it joined, not on a clock (450 amended (3)): its
# --test-exit-after timer starts only at its Main's ready (main.gd), so the old 60 s cap held
# its whole start and 25 s more, and beside the suite's launch burst a start past 35 s was
# cut by the cap (v0.1.241's cut, twice; animation's 20:07 landing on the same sha joined
# and was cut by it as well). --test-exit-on is the flag net_test's clients and this server
# already take (main.gd's _exit_on_file, armed at the client's ready, before it connects):
# its file and the file's ".quit" are this test's own, in its temp folder; the box's
# command line never carries it. --test-exit-after stays as the backstop, the cap inside
# the server's 150.
CSTOP="$DIR/client_stop"
CAP=120
client_started=$(date +%s)
APPDATA="$USERDIR" XDG_DATA_HOME="$USERDIR" timeout $CAP "$GODOT" --log-file "$(godot_log server_boot_client)" --headless --path . --client --address=127.0.0.1 "--port=$PORT" --token=boottest \
	--name=BootTest --player-id=b0070000-0000-4000-8000-000000000001 "--test-exit-on=$(native "$CSTOP")" --test-exit-after=90 </dev/null >"$DIR/client.log" 2>&1 &
client=$!
first=""   # Seconds from the client's start to its first script line ("[level] ...").
joined=""  # ... to the server's "joined as" line, when its stop file is made.
while kill -0 "$client" 2>/dev/null; do
	[ -z "$first" ] && grep -q "^\[" "$DIR/client.log" 2>/dev/null && first=$(( $(date +%s) - client_started ))
	if [ -z "$joined" ] && grep -q "joined as" "$DIR/server.log" 2>/dev/null; then
		touch "$CSTOP" "$CSTOP.quit"
		joined=$(( $(date +%s) - client_started ))
	fi
	sleep 0.25
done
wait "$client"
client_code=$?
client_s=$(( $(date +%s) - client_started ))
[ -z "$first" ] && grep -q "^\[" "$DIR/client.log" 2>/dev/null && first=$client_s
[ -z "$joined" ] && grep -q "joined as" "$DIR/server.log" 2>/dev/null && joined=$client_s
touch "$STOP"
wait "$server"
code=$?
[ "$code" -eq 0 ] || fail "the exported server exited $code"
echo "PASS  the exported server booted and quit cleanly ($(( $(date +%s) - started )) s)"
grep -q "server listening on port $PORT" "$DIR/server.log" || fail "the server never listened"
if ! grep -q "joined as" "$DIR/server.log"; then
	if [ "$client_code" = 124 ] && [ -z "$first" ]; then
		fail "no client joined: the client was cut by its $CAP s cap before its first script line"
	elif grep -q "connected as peer" "$DIR/client.log"; then
		fail "no client joined: the client connected, never joined (first line at $first s, ended at $client_s s, exit $client_code)"
	elif [ "$client_code" != 124 ]; then
		fail "no client joined: the client exited on its own before joining (exit $client_code at $client_s s, first line at ${first:-none} s)"
	else
		fail "no client joined: the client was cut by its $CAP s cap, never connected (first line at $first s)"
	fi
fi
# Its stop honoured: it quits within the settle (10 s at most) and its report of being
# told to, never on the backstop's 90 s or the cap. A join in the cap's last 40 s is let be.
if [ $(( client_s - joined )) -gt 40 ]; then
	fail "the client joined at $joined s but did not quit on its stop file (ended at $client_s s, exit $client_code)"
fi
quit="quit on its stop at $client_s s"
[ "$client_code" = 124 ] && quit="cut by its $CAP s cap at $client_s s, $(( client_s - joined )) s after its stop"
# --status-port taken from the command line (431 amended: it was left out of
# the options Net reads, and the box never answered a status query).
grep -q "answering status on UDP $STATUS" "$DIR/server.log" || fail "the server did not answer status on UDP $STATUS (--status-port)"
# 127.0.0.1 alone, or (Linux: a dual-stack socket, ss) its IPv4-mapped form [::ffff:127.0.0.1].
on_loopback() { grep -qE "(^|[[:space:]])(127\.0\.0\.1|\[::ffff:127\.0\.0\.1\]):$1[[:space:]]" "$DIR/bound.txt"; }
on_loopback "$STATUS" || fail "the server's status port UDP $STATUS was not bound on 127.0.0.1"
joined_line="PASS  a client joined it (its first script line at ${first:-?} s, joined at $joined s, $quit)"
echo "$joined_line"
# Kept past the trap and the landing's own logs (450 amended (4)): the client's margin read on
# a loaded pass (a landing or a cut's local suite), one line a run, its date, time and tested sha.
echo "$(date '+%Y-%m-%d %H:%M:%S') $(git rev-parse HEAD 2>/dev/null || echo no-sha) $joined_line" >>build/logs/server_boot_joins.log
on_loopback "$PORT" || fail "the server's UDP $PORT was not seen on 127.0.0.1 ($(tr -s ' ' <"$DIR/bound.txt" | head -2))"
grep -q "0.0.0.0:\($PORT\|$STATUS\)\|\*:\($PORT\|$STATUS\)\|\[::\]:\($PORT\|$STATUS\)" "$DIR/bound.txt" && fail "the server listens on every address on UDP $PORT or $STATUS, not 127.0.0.1 alone"
echo "PASS  it listened on 127.0.0.1 alone"
# A test-only flag on the box's command line (no --run-marker) is refused,
# loudly (404 amended: --test-temple-day): its one ERROR, and never honoured.
grep -q "ERROR: \[test\] --test-temple-day without --run-marker: ignored" "$DIR/server.log" || fail "--test-temple-day without --run-marker was not refused with its ERROR"
grep -q "today is everyone's temple day" "$DIR/server.log" && fail "--test-temple-day took effect on the box's command line"
echo "PASS  --test-temple-day without --run-marker: refused, with its one ERROR"
errors="$(grep -h -E "SCRIPT ERROR|^ERROR:" "$DIR/export.log" "$DIR/server.log" | grep -v "^ERROR: \[test\] --test-temple-day without --run-marker")"
[ -z "$errors" ] || { echo "$errors" | head -20; fail "errors in the export or the exported server's log"; }
echo "PASS  no errors in the export or the server's log"
echo
echo "RESULT: PASS"
