#!/usr/bin/env bash
# Saturn's slot taken over from a landing gone on this PC (878 amended (1)), refused at once to a
# live one, given back on a lost connection, and prepare's exit kept (878 amended (2)):
# tools/remote_tests.sh slot and prepare, its saturn side run here (PSYKINETIC_REMOTE_HERE: a scratch folder as its HOME), with a
# scratch land lock (PSYKINETIC_LAND_LOCK) and a scratch gate (HEAVY_JOBS_DIR). No ssh, no Godot.
# Each case writes a holder into the slot, then asks for it as tree "slottest".
set -u
cd "$(dirname "$0")/.." || exit 1
tmp="$(mktemp -d -t remote_slot.XXXXXX)"
sleeper=""
trap '[ -n "$sleeper" ] && kill "$sleeper" 2>/dev/null; rm -rf "$tmp"' EXIT
home="$tmp/saturn"
lock="$tmp/land.lock"
gate="$tmp/gate"
mkdir -p "$home/land/physics" "$home/land/slottest" "$gate/running" "$gate/queue"
export PSYKINETIC_REMOTE_HERE="$home" PSYKINETIC_LAND_LOCK="$lock" HEAVY_JOBS_DIR="$gate"
export PSYKINETIC_TREE=slottest PSYKINETIC_REMOTE_SLOT_WAIT=3
sha="$(git rev-parse HEAD)"
failed=0
check() { if [ "$1" = 0 ]; then echo "  PASS  $2"; else echo "  FAIL  $2"; failed=$((failed + 1)); fi; }

# The slot held by [holder line], last touched [seconds] ago.
held_by() {
	rm -rf "$home/land/.busy"
	mkdir -p "$home/land/.busy"
	echo "$1" >"$home/land/.busy/holder"
	touch -d "@$(( $(date +%s) - $2 ))" "$home/land/.busy"
}
# The land lock held by [tree], last beaten [seconds] ago; none with no tree.
lock_by() {
	rm -rf "$lock"
	[ -n "${1:-}" ] || return 0
	mkdir -p "$lock"
	echo "$1" >"$lock/owner"
	echo "a landing" >"$lock/what"
	echo $(( $(date +%s) - $2 )) >"$lock/taken"
	echo $(( $(date +%s) - $2 )) >"$lock/since"
}
# A running gate take for [tree] of [kind] (suite_remote), waiting on the land lock with
# [lock_wait] (878 amended (2)), or none.
take_by() {
	rm -f "$gate/running/"*.json
	[ -n "${1:-}" ] || return 0
	now=$(date +%s)
	kind="${2:-suite_remote}"
	extra=""
	[ -n "${3:-}" ] && extra=', "lock_wait": true'
	printf '{"tree": "%s", "kind": "%s", "pid": null, "queued": %s, "started": %s, "ram_gb": 1.6, "gpu": false, "watched": false%s}\n' \
		"$1" "$kind" "$now" "$now" "$extra" >"$gate/running/$1-$kind-1.json"
}
ask() {
	# 300 s, not 60 (878 amended (3)): the slot's leftover check walks /proc for each tree, milliseconds
	# on saturn and 17 s a walk on this PC under load (705 msys processes, 11-16); 60 s cut a waiting
	# row short (exit 124) on main.
	out="$(timeout 300 bash tools/remote_tests.sh slot 2>&1)"; code=$?
	holder="$(cat "$home/land/.busy/holder" 2>/dev/null)"
}
cleared() { grep -c "" "$home/land/.slot_clears.log" 2>/dev/null || echo 0; }

echo "== another tree's slot, its landing gone here =="
held_by "physics 2b928b9f7" 300; lock_by; take_by
ask
check $([ $code = 0 ] && [ "$holder" = "slottest $sha" ]; echo $?) "no lock, no gate take, 5 min untouched, nothing running: taken over at once ($code: $out)"
check $(grep -q "taken over by slottest $sha from 'physics 2b928b9f7' (3[0-9][0-9] s untouched): its landing gone on the PC (no land-lock beat in 150 s and no landing's suite_remote take), nothing running under ~/land/physics" "$home/land/.slot_clears.log"; echo $?) \
	"logged in ~/land/.slot_clears.log: $(tail -1 "$home/land/.slot_clears.log" 2>/dev/null)"
before=$(cleared)

held_by "physics 2b928b9f7" 300; lock_by physics 200; take_by
ask
check $([ $code = 0 ] && [ "$holder" = "slottest $sha" ]; echo $?) "its lock held but unbeaten 200 s, no gate take: taken over ($code)"

echo "== refused at once: either sign of life is enough (878 amended (2)) =="
refused() { printf '%s' "$out" | grep -q "saturn's slot is held by 'physics 2b928b9f7' ([0-9]* s), a landing live on the PC (its land-lock beat or its suite_remote take): refused at once; requeue (878 amended (2))"; }
held_by "physics 2b928b9f7" 300; lock_by physics 30; take_by
t0=$(date +%s); ask; took=$(( $(date +%s) - t0 ))
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ] && refused && [ $took -lt 3 ]; echo $?) "its lock beaten 30 s ago: refused at once, named, the slot kept ($code, ${took}s: $(printf '%s' "$out" | tail -1))"
held_by "physics 2b928b9f7" 300; lock_by physics 200; take_by physics
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ] && refused; echo $?) "its lock unbeaten but its suite_remote take running (between its take and its lock): refused at once ($code)"
held_by "physics 2b928b9f7" 300; lock_by; take_by physics
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ] && refused; echo $?) "no lock, its suite_remote take running: refused at once ($code)"
held_by "physics 2b928b9f7" 300; lock_by; take_by physics suite_saturn
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ] && refused; echo $?) "no lock, its suite_saturn take running (TASK 29): refused at once, as suite_remote's ($code)"

echo "== no sign of life: a scene's take, or a take still waiting on the lock (878 amended (2)) =="
held_by "physics 2b928b9f7" 300; lock_by; take_by physics scene
ask
check $([ $code = 0 ] && [ "$holder" = "slottest $sha" ]; echo $?) "its tree holds only a scene take (ui's load_check, 11-14): taken over ($code: $(printf '%s' "$out" | tail -1))"
held_by "physics 2b928b9f7" 300; lock_by; take_by physics suite_remote wait
ask
check $([ $code = 0 ] && [ "$holder" = "slottest $sha" ]; echo $?) "its tree's suite_remote take waits on the land lock (a requeue after the dead landing): taken over ($code)"

echo "== waits: saturn's own checks =="
held_by "physics 2b928b9f7" 60; lock_by; take_by
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ]; echo $?) "touched 60 s ago (under 2 min): waits ($code)"
held_by "physics 2b928b9f7" 300; lock_by; take_by
( cd "$home/land/physics" && exec sleep 600 ) &  # Outlives ask's 300 s; killed below.
sleeper=$!
until readlink "/proc/$sleeper/cwd" 2>/dev/null | grep -q "land/physics"; do :; done
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ]; echo $?) "a process running under ~/land/physics: waits, and it is not stopped ($code)"
check $(kill -0 "$sleeper" 2>/dev/null; echo $?) "that process still alive"
kill "$sleeper" 2>/dev/null; wait "$sleeper" 2>/dev/null; sleeper=""

echo "== this tree's own earlier take =="
held_by "slottest 0123abcd" 300; lock_by slottest 10; take_by slottest
ask
check $([ $code = 0 ] && [ "$holder" = "slottest $sha" ]; echo $?) "its own earlier sha, this take holding the land lock: taken over ($code: $out)"
check $(tail -1 "$home/land/.slot_clears.log" | grep -q "from 'slottest 0123abcd' .*(this tree's earlier take; this take holds the land lock)"; echo $?) "logged as such"
held_by "slottest 0123abcd" 300; lock_by builder 10; take_by slottest
ask
check $([ $code = 1 ] && [ "$holder" = "slottest 0123abcd" ]; echo $?) "its own earlier sha, the lock another tree's: waits ($code)"

echo "== nothing said, nothing taken over =="
held_by "physics 2b928b9f7" 300; lock_by physics 200; take_by
echo "not a time" >"$lock/since"
ask
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ]; echo $?) "the lock unreadable: no live list sent, waits ($code)"
lock_by; take_by
count=$(cleared)
check $([ "$count" = 5 ]; echo $?) "five takeovers logged in all ($count)"

echo "== prepare through a real command line, as ssh hands it over (878 amended (2)) =="
# A small repo of its own (remote_tests.sh and the gate beside it) and a saturn with a clone of it
# and a stand-in Godot: the import fails when import_fails is there, else sleeps FAKE_IMPORT_SLEEP.
mini="$tmp/mini"
home2="$tmp/saturn2"
mkdir -p "$mini/tools" "$home2/land" "$home2/godot"
cp tools/remote_tests.sh tools/heavy_job.py "$mini/tools/"
git -C "$mini" init -q
git -C "$mini" add tools
git -C "$mini" -c user.name=slottest -c user.email=slottest@example.invalid commit -q -m mini
minisha="$(git -C "$mini" rev-parse HEAD)"
git clone -q "$mini" "$home2/psykinetic"
# Each import counted in imports.n; an import whose number import_crash lists finishes and is
# ended by a signal (134), with a SCRIPT ERROR line too when crash_script_error is there.
cat >"$home2/godot/Godot_v4.7.2-stable_linux.x86_64" <<'GODOT'
#!/bin/sh
n=$(( $(cat "$HOME/imports.n" 2>/dev/null || echo 0) + 1 )); echo "$n" >"$HOME/imports.n"
[ -f "$HOME/import_fails" ] && { echo "SCRIPT ERROR: a stand-in failure"; exit 1; }
case " $(cat "$HOME/import_crash" 2>/dev/null) " in
*" $n "*) echo "[ DONE ] reimport"; [ -f "$HOME/crash_script_error" ] && echo "SCRIPT ERROR: a stand-in failure"; exit 134 ;;
esac
sleep "${FAKE_IMPORT_SLEEP:-0}"
exit 0
GODOT
chmod +x "$home2/godot/Godot_v4.7.2-stable_linux.x86_64"
held2() {
	rm -rf "$home2/land/.busy"
	[ -n "${1:-}" ] || return 0
	mkdir -p "$home2/land/.busy"
	echo "$1" >"$home2/land/.busy/holder"
	touch -d "@$(( $(date +%s) - $2 ))" "$home2/land/.busy"
}
prep() {
	out="$(cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh prepare 2>&1)"; code=$?
	holder="$(cat "$home2/land/.busy/holder" 2>/dev/null)"
}
held2; lock_by slottest 5; take_by slottest
prep
check $([ $code = 0 ] && [ "$holder" = "slottest $minisha" ] && printf '%s' "$out" | grep -q "checked out and imported"; echo $?) "a free slot: prepared, exit 0 ($code: $(printf '%s' "$out" | grep '^remote' | tail -1))"
touch "$home2/import_fails"
prep
check $([ $code != 0 ] && printf '%s' "$out" | grep -q "remote: the import failed"; echo $?) "a failed import: exit non-zero ($code: $(printf '%s' "$out" | grep '^remote' | tail -1))"
rm -f "$home2/import_fails"
# 878 amended (6): the second import ended by a signal with no SCRIPT ERROR gets a third, which decides.
imports() { rm -f "$home2/imports.n"; prep; ran="$(cat "$home2/imports.n" 2>/dev/null)"; }
touch "$home2/import_fails"; imports; rm -f "$home2/import_fails"
check $([ $code != 0 ] && [ "$ran" = 2 ] && ! printf '%s' "$out" | grep -q "once more"; echo $?) "a plain failure never reruns: two imports ($code, $ran)"
echo 2 >"$home2/import_crash"; imports
check $([ $code = 0 ] && [ "$ran" = 3 ] && printf '%s' "$out" | grep -q "remote: the import crashed at its end (exit 134, no SCRIPT ERROR): once more, the third decides" \
	&& printf '%s' "$out" | grep -q "checked out and imported"; echo $?) "the second crashed at its end: a third, its 0 decides ($code, $ran imports: $(printf '%s' "$out" | grep '^remote' | tail -1))"
echo "2 3" >"$home2/import_crash"; imports
check $([ $code != 0 ] && [ "$ran" = 3 ] && printf '%s' "$out" | grep -q "remote: the import failed (exit 134)"; echo $?) "the third crashed too: failed, no fourth ($code, $ran imports)"
echo 2 >"$home2/import_crash"; touch "$home2/crash_script_error"; imports
check $([ $code != 0 ] && [ "$ran" = 2 ] && ! printf '%s' "$out" | grep -q "once more" && printf '%s' "$out" | grep -q "remote: the import failed"; echo $?) "a crash with a SCRIPT ERROR line never reruns ($code, $ran imports)"
rm -f "$home2/import_crash" "$home2/crash_script_error" "$home2/imports.n"
held2 "physics 2b928b9f7" 300; lock_by slottest 5; take_by physics
prep
check $([ $code = 1 ] && [ "$holder" = "physics 2b928b9f7" ] && printf '%s' "$out" | grep -q "refused at once; requeue"; echo $?) "a refused slot: exit 1, the holder named and kept ($code: $(printf '%s' "$out" | grep '^remote' | tail -1))"
held2 "slottest 0123abcd" 300; lock_by slottest 5; take_by slottest
prep
check $([ $code = 0 ] && [ "$holder" = "slottest $minisha" ] && tail -1 "$home2/land/.slot_clears.log" 2>/dev/null | grep -q "this tree's earlier take; this take holds the land lock"; echo $?) \
	"mine=1 arrives through the line: this tree's earlier sha taken over ($code: $(tail -1 "$home2/land/.slot_clears.log" 2>/dev/null))"
# 394 amended (73): inside saturn's quiet window a landing's prepare refuses, nothing sent and no slot taken.
held2; lock_by slottest 5; take_by slottest
out="$(cd "$mini" && HEAVY_JOB_TEST_QUIET_NOW=02:30 PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh prepare 2>&1)"; code=$?
check $([ $code = 1 ] && [ ! -d "$home2/land/.busy" ] && printf '%s' "$out" | grep -q "^remote: SATURN QUIET WINDOW: saturn's quiet window 02:05-03:05 .*not a fault.*no part ran; requeue"; echo $?) \
	"inside saturn's quiet window: refused, exit 1, no slot taken ($code: $(printf '%s' "$out" | tail -1))"
lock_by; take_by

echo "== the kind a landing takes (TASK 29) =="
kind_of() { (cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 60 bash tools/remote_tests.sh kind 2>&1); }
# `available` wants saturn's clone to have main (this stand-in's was cloned from a master).
git -C "$home2/psykinetic" branch -q -f main HEAD
out="$(kind_of)"
check $([ "$out" = suite_remote ]; echo $?) "a land script before template 3: suite_remote, as before ($out)"
out="$(LAND_TEMPLATE=3 kind_of)"
check $([ "$out" = suite_saturn ]; echo $?) "land_template3 (LAND_TEMPLATE=3): suite_saturn ($out)"
out="$(LAND_TEMPLATE=3 LAND_LOCAL=1 kind_of)"
check $([ "$out" = suite ]; echo $?) "LAND_LOCAL=1 keeps it here whatever the template ($out)"

echo "== the connection lost: the slot given back, only its own (878 amended (2)) =="
bash tools/remote_tests.sh script >"$tmp/saturn.sh"
# stderr closed: the watcher's line can't be written, as when the PC's side is gone.
held2
( cd "$mini" && HOME="$home2" FAKE_IMPORT_SLEEP=16 exec bash "$tmp/saturn.sh" prepare slottest "$minisha" 12 "live=,;mine=1" >/dev/null 2>&- ) &
lost=$!
sleep 4
during="$(cat "$home2/land/.busy/holder" 2>/dev/null)"
sleep 10
after="$(cat "$home2/land/.busy/holder" 2>/dev/null)"
check $([ "$during" = "slottest $minisha" ] && [ -z "$after" ] && [ ! -d "$home2/land/.busy" ]; echo $?) "its own holder given back within the watcher's ten seconds (held '$during', then '$after')"
wait "$lost" 2>/dev/null
held2
( cd "$mini" && HOME="$home2" FAKE_IMPORT_SLEEP=16 exec bash "$tmp/saturn.sh" prepare slottest "$minisha" 12 "live=,;mine=1" >/dev/null 2>&- ) &
lost=$!
sleep 4
echo "physics 2b928b9f7" >"$home2/land/.busy/holder"
sleep 10
after="$(cat "$home2/land/.busy/holder" 2>/dev/null)"
check $([ "$after" = "physics 2b928b9f7" ]; echo $?) "the holder another landing's by then: left alone ('$after')"
wait "$lost" 2>/dev/null
held2

echo "== a landing's finish clears checkouts unused CLEAR_DAYS (878 amended (7); the coordinator's approval, 12-21) =="
# Other trees' checkouts as prepare makes them, each's last prepare (~/land/.logs/<tree>) set back.
old_land() {  # tree days [nologs]
	git -C "$home2/psykinetic" worktree add -q --force --detach "$home2/land/$1" HEAD
	if [ -n "${3:-}" ]; then
		touch -d "$2 days ago" "$home2/land/$1"
	else
		mkdir -p "$home2/land/.logs/$1" && touch -d "$2 days ago" "$home2/land/.logs/$1"
	fi
}
old_land olda 20; old_land oldb 30; old_land nologs 25 nologs; old_land kept 40; old_land recent 3
touch -d "50 days ago" "$home2/land/.logs/slottest"
rm -f "$home2/land/.clears.log"
noclear="$tmp/noclear.sh"
(cd "$mini" && bash tools/remote_tests.sh script) >"$noclear"
held2 "slottest $minisha" 5
out="$(HOME="$home2" bash "$noclear" finish slottest "$minisha" 0 2>&1)"; code=$?
check $([ $code = 0 ] && [ -d "$home2/land/olda" ] && [ -d "$home2/land/oldb" ] && [ ! -e "$home2/land/.clears.log" ] && [ ! -d "$home2/land/.busy" ]; echo $?) \
	"nothing said of who holds or waits on the land lock: nothing cleared, the slot given back ($code)"
held2 "slottest $minisha" 5; lock_by slottest 5; take_by slottest
mkdir -p "$lock.waiters" && echo '{}' >"$lock.waiters/kept.json"
out="$(cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh finish 2>&1)"; code=$?
gone_all=0; for t in olda oldb nologs; do [ -e "$home2/land/$t" ] && gone_all=1; git -C "$home2/psykinetic" worktree list | grep -q "/land/$t " && gone_all=1; done
check $([ $code = 0 ] && [ "$gone_all" = 0 ] && [ ! -e "$home2/land/.logs/olda" ]; echo $?) \
	"its finish: the three over 14 days gone, worktrees and their logs ($code: $(printf '%s' "$out" | tr '\n' '|'))"
check $([ -d "$home2/land/kept" ] && [ -d "$home2/land/recent" ] && [ -d "$home2/land/slottest" ]; echo $?) \
	"kept: a tree waiting on the land lock (40 days), one used 3 days ago, the landing's own (50 days)"
check $([ "$(grep -c '' "$home2/land/.clears.log")" = 3 ] && head -1 "$home2/land/.clears.log" | grep -q "cleared ~/land/oldb by slottest $minisha: no landing in 30 days" \
	&& printf '%s' "$out" | grep -q "^remote: cleared ~/land/olda: no landing in 20 days, .* MB, .* s (its next landing makes its checkout afresh)"; echo $?) \
	"oldest first, each in ~/land/.clears.log and said on the landing's lines ($(head -1 "$home2/land/.clears.log"))"
check $([ ! -d "$home2/land/.busy" ]; echo $?) "the slot given back after"
rm -rf "$lock.waiters"
# A tree prepared today whose log files are 40 days old by name: prepare makes its log folder anew, so kept.
old_land daily 40
touch -d "40 days ago" "$home2/land/.logs/daily"/* 2>/dev/null; : >"$home2/land/.logs/daily/import1.log"; touch -d "40 days ago" "$home2/land/.logs/daily/import1.log" "$home2/land/.logs/daily"
held2; lock_by daily 5; take_by daily
out="$(cd "$mini" && PSYKINETIC_TREE=daily PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh prepare 2>&1)"; code=$?
fresh=$(( $(date +%s) - $(stat -c %Y "$home2/land/.logs/daily") ))
(cd "$mini" && PSYKINETIC_TREE=daily PSYKINETIC_REMOTE_HERE="$home2" timeout 60 bash tools/remote_tests.sh finish >/dev/null 2>&1)
held2 "slottest $minisha" 5; lock_by slottest 5; take_by slottest
out="$(cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh finish 2>&1)"; code2=$?
check $([ $code = 0 ] && [ "$fresh" -lt 120 ] && [ -d "$home2/land/daily" ] && ! grep -q "land/daily " "$home2/land/.clears.log"; echo $?) \
	"a tree prepared today, its log files 40 days old by name: its log folder made anew ($fresh s old), kept by the next finish ($code $code2)"
# A checkout whose name a tree could not have (a space): never cleared, and never read as another name.
git -C "$home2/psykinetic" worktree add -q --force --detach "$home2/land/bad name" HEAD && touch -d "60 days ago" "$home2/land/bad name"
old_land bad 2
held2 "slottest $minisha" 5
out="$(cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh finish 2>&1)"; code=$?
check $([ -d "$home2/land/bad name" ] && [ -d "$home2/land/bad" ] && ! grep -q "land/bad" "$home2/land/.clears.log"; echo $?) \
	"a checkout named with a space: never cleared, and 'bad' (2 days) not cleared in its place ($code)"
check $(grep -qE "MB, [0-9]+\.[0-9] s$" "$home2/land/.clears.log"; echo $?) "each clearing logs its seconds ($(tail -1 "$home2/land/.clears.log"))"
held2 "physics 2b928b9f7" 5; old_land olda 20
out="$(cd "$mini" && PSYKINETIC_REMOTE_HERE="$home2" timeout 120 bash tools/remote_tests.sh finish 2>&1)"; code=$?
check $([ -d "$home2/land/olda" ] && [ "$(cat "$home2/land/.busy/holder")" = "physics 2b928b9f7" ]; echo $?) "a finish whose slot is another's clears nothing and leaves it"
held2

echo "== a fresh checkout's scene times (90 amended (2)) =="
mine_file="$home/land/slottest/.godot/test_durations.txt"
rm -rf "$home/land/slottest/.godot" "$home/land/physics/.godot"
out="$(timeout 60 bash tools/remote_tests.sh seed 2>/dev/null)"  # stdout: what land.sh greps (here ps -o errs)
check $([ "$out" = "durations: none (each scene's cap the 300 s floor)" ] && [ ! -e "$mine_file" ]; echo $?) "none anywhere: no file, said ($out)"
mkdir -p "$home/land/physics/.godot" "$home/land/builder/.godot"
printf '262 tests/view_test.tscn\n' >"$home/land/builder/.godot/test_durations.txt"
touch -d "@$(( $(date +%s) - 600 ))" "$home/land/builder/.godot/test_durations.txt"
printf '271 tests/view_test.tscn\n' >"$home/land/physics/.godot/test_durations.txt"
out="$(timeout 60 bash tools/remote_tests.sh seed 2>/dev/null)"  # stdout: what land.sh greps (here ps -o errs)
check $([ "$out" = "durations: seeded from physics" ] && [ "$(cat "$mine_file" 2>/dev/null)" = "271 tests/view_test.tscn" ]; echo $?) \
	"a fresh folder: the newest file copied in ($out: $(cat "$mine_file" 2>/dev/null))"
check $([ "$(cat "$home/land/builder/.godot/test_durations.txt")" = "262 tests/view_test.tscn" ] \
	&& [ "$(cat "$home/land/physics/.godot/test_durations.txt")" = "271 tests/view_test.tscn" ]; echo $?) "the others untouched"
printf '140 tests/view_test.tscn\n' >"$mine_file"
touch -d "@$(( $(date +%s) - 3600 ))" "$mine_file"
out="$(timeout 60 bash tools/remote_tests.sh seed 2>/dev/null)"  # stdout: what land.sh greps (here ps -o errs)
check $([ "$out" = "durations: own" ] && [ "$(cat "$mine_file")" = "140 tests/view_test.tscn" ]; echo $?) "its own, though older: left alone ($out)"

[ "$failed" = 0 ] && echo "RESULT: PASS" || echo "RESULT: FAIL ($failed failed)"
[ "$failed" = 0 ]
