#!/usr/bin/env bash
# A landing's Godot tests on saturn (Jeff, 2026-11-11: "go ahead and move
# landings' test runs to saturn"). This PC ran short of memory for a suite;
# saturn (Ubuntu, 24 cores, 30 GB) runs the whole suite in about five
# minutes. The land lock, the rebase and the push stay here; only the
# commit under test travels, as a git bundle, to a checkout of its own there
# (~/land/<tree>, a worktree of ~/psykinetic, which has no remote and no
# credentials). The result counts only for the commit it names.
#   tools/remote_tests.sh available          exit 0: saturn answers and is set up
#   tools/remote_tests.sh kind               the gate kind for this landing: suite_remote
#                                            when saturn answers (and LAND_LOCAL is unset), else suite;
#                                            suite_saturn in place of suite_remote to a caller that
#                                            sets LAND_TEMPLATE=3 (TASK 29: every Godot part there)
#   tools/remote_tests.sh prepare            send HEAD, check it out, import it
#   tools/remote_tests.sh part <name>        suite | state_test | net_test | server_boot | protocol,
#                                            on HEAD (protocol, first: the fonts' check, then the
#                                            PROTOCOL line of --print-protocol; server_boot:
#                                            tests/server_boot_test.sh on Linux; TASK 29)
#   tools/remote_tests.sh finish             give saturn's slot back
#   tools/remote_tests.sh slot               take saturn's slot only (tests/remote_slot_test.sh's)
#   tools/remote_tests.sh seed               prepare's durations step only (the same test's)
#   tools/remote_tests.sh script             print what runs on saturn (the same test's)
#   tools/remote_tests.sh run                prepare, the five parts, finish
# One landing's tests at a time there (a slot, ~/land/.busy, stale after 40
# minutes; waited for 10). A slot whose landing is gone on this PC is taken
# over at once (878 amended (1)): prepare tells saturn which trees are live
# here (the land lock's holder beaten in the last 150 s, and every tree with a
# running suite_remote take not waiting on the lock, 878 amended (2)) and
# whether this tree holds the lock; another tree's live holder refuses the slot
# at once (requeue); a holder that is
# neither live nor this tree's own earlier take is taken over only when
# nothing runs under ~/land/<holder> and the slot has gone 2 minutes
# untouched, each one logged in saturn's ~/land/.slot_clears.log. The timeouts there (slot 10 min, two imports 5
# each, the fonts' check 5 and the protocol line 2 first, the suite 20 with state_test's 15
# beside it, net_test 10 with server_boot's 5 beside it) sum under the gate's 60. A part prints the remote log and ends with
#   REMOTE <name>: PASS|FAIL sha=<sha> <seconds>s
# and exits 0 only on PASS for this checkout's HEAD. A lost connection is a
# fail, never a pass and never a quiet local rerun.
set -u

HOST="${PSYKINETIC_REMOTE_HOST:-jequig@saturn}"
JOBS="${PSYKINETIC_REMOTE_JOBS:-12}"
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=15 -o ServerAliveCountMax=4)
SCP=(scp -o BatchMode=yes -o ConnectTimeout=5 -q)

cd "$(dirname "$0")/.." || exit 1
tree="${PSYKINETIC_TREE:-$(basename "$(pwd)")}"
case "$tree" in
	*[!A-Za-z0-9_.-]*|"") echo "remote_tests: a tree name of letters, digits, _ . - only (got '$tree')"; exit 1 ;;
esac

# What runs on saturn. Arguments: verb tree sha jobs [part]. Sent on stdin so
# nothing is installed there but Godot and the clone. 878 amended (2): ssh joins
# its arguments into one line that saturn's login shell parses, so each is quoted
# (printf %q): unquoted, prepare's "live=a,b;mine=1" ended the line at the ";",
# saturn ran "mine=1" last, and every prepare's exit came back 0 whatever it said
# (combat's "PASS remote_prepare 619s" on a refused slot, 11-14). The test's
# saturn here gets the same line through bash -c, never the arguments as an array.
remote() {
	cmd="bash -s --$(printf ' %q' "$@")"
	if [ -n "${PSYKINETIC_REMOTE_HERE:-}" ]; then
		remote_script | HOME="$PSYKINETIC_REMOTE_HERE" bash -c "$cmd"
	else
		remote_script | "${SSH[@]}" "$HOST" "$cmd"
	fi
}
# tests/remote_slot_test.sh runs it here, its HOME a scratch folder (PSYKINETIC_REMOTE_HERE).
remote_script() {
	cat <<'REMOTE'
set -u
verb="$1"; tree="$2"; sha="$3"; jobs="$4"; part="${5:-}"
export PATH="$HOME/.local/bin:$PATH"
G="$HOME/godot/Godot_v4.7.2-stable_linux.x86_64"
REPO="$HOME/psykinetic"
W="$HOME/land/$tree"
BUSY="$HOME/land/.busy"
LOGS="$HOME/land/.logs/$tree"
mkdir -p "$HOME/land/.logs" "$HOME/land/.in"
# This shell leads its own session (sshd starts it so), and a test under
# `timeout` leaves its process group but never its session: whatever this
# shell started is stopped by session, never by name.
sid="$(ps -o sid= -p $$ | tr -d ' ')"
end_session() { [ -n "$sid" ] && pkill -TERM -s "$sid" 2>/dev/null; }
# 878 amended (2): a landing stopped on the PC, or its connection lost, gives saturn's
# slot back here, and only its own: the holder removed when it names this tree and
# sha (give_back), never another landing's; what runs is stopped by this shell's own
# session id, recorded above.
give_back() {
	if mine; then
		rm -rf "$BUSY"
		echo "remote: the slot given back ($1)" >&2
	fi
}
watcher=""
stop_watcher() {
	[ -n "$watcher" ] || return 0
	pkill -P "$watcher" 2>/dev/null; kill "$watcher" 2>/dev/null
	watcher=""
}
# The connection watched: with no terminal there is no HUP when the PC's side dies
# (a stopped landing, a lost network), and what this shell started would run on in
# the checkout. A blank line to stderr every ten seconds; when it can't be written,
# the slot is given back and the session ends.
watch_connection() {
	( trap '' PIPE; while sleep 10; do echo >&2 || { give_back "the connection was lost"; end_session; sleep 3; [ -n "$sid" ] && pkill -KILL -s "$sid"; exit; }; done ) &
	watcher=$!
}
trap 'trap - TERM HUP INT; give_back "stopped"; end_session' HUP TERM INT
trap 'stop_watcher' EXIT
# What an earlier run left in a tree's checkout (its shell died with the
# connection, its Godots ran on): this user's processes whose folder is that
# checkout, stopped by id.
running_in() {
	for p in /proc/[0-9]*; do
		pid="${p#/proc/}"
		[ "$pid" = "$$" ] && continue
		c="$(readlink "$p/cwd" 2>/dev/null)" || continue
		case "$c" in "$1"|"$1"/*) printf ' %s' "$pid" ;; esac
	done
}
stop_leftovers() {
	left="$(running_in "$1")"
	[ -n "$left" ] || return 0
	echo "remote: stopping what an earlier run left in $1:$left"
	kill -TERM $left 2>/dev/null; sleep 3; kill -KILL $left 2>/dev/null
	return 0
}

holder() { cat "$BUSY/holder" 2>/dev/null; }
mine() { [ "$(holder)" = "$tree $sha" ]; }
# 878 amended (1): what this PC said with prepare ("live=a,b;mine=1"; nothing
# said, nothing taken over early). A holder is gone when its tree is not live
# here (no land-lock beat in 150 s and no landing's suite_remote take: both
# signs, never one; 878 amended (2): a scene, load_check or import take, or a
# suite_remote take still waiting on the land lock, is no sign), or is this
# tree's own earlier take while this take holds the land lock. Another tree's
# live holder refuses the slot at once (is_live): a landing runs only under the
# land lock, so a live holder beside this take is a fault to requeue past,
# never ten minutes' wait.
said_live=""; said_mine=""; said_wait=600; said_any=""; said_keep=""; said_keep_any=""
case "${part:-}" in
live=*|wait=*|keep=*)
	for each in $(printf '%s' "$part" | tr ';' ' '); do
		case "$each" in
		live=*) said_live=",${each#live=},"; said_any=1 ;;
		mine=*) said_mine="${each#mine=}" ;;
		wait=*) said_wait="${each#wait=}" ;;
		keep=*) said_keep=",${each#keep=},"; said_keep_any=1 ;;
		esac
	done
	;;
esac
gone_why() {
	[ -n "$said_any" ] || return 1
	case "$1" in
	"$tree") [ "$2" != "$sha" ] && [ "$said_mine" = 1 ] && echo "this tree's earlier take; this take holds the land lock" ;;
	*) case "$said_live" in *",$1,"*) return 1 ;; esac
		echo "no land-lock beat in 150 s and no landing's suite_remote take" ;;
	esac
}
is_live() {
	[ -n "$said_any" ] || return 1
	case "$said_live" in *",$1,"*) return 0 ;; esac
	return 1
}
take_slot() {
	waited=0
	while ! mkdir "$BUSY" 2>/dev/null; do
		if mine; then return 0; fi
		age=$(( $(date +%s) - $(stat -c %Y "$BUSY" 2>/dev/null || echo 0) ))
		other="$(holder)"
		if [ -n "$other" ] && [ "${other%% *}" != "$tree" ] && is_live "${other%% *}"; then
			echo "remote: saturn's slot is held by '$other' ($age s), a landing live on the PC (its land-lock beat or its suite_remote take): refused at once; requeue (878 amended (2))"
			return 1
		fi
		why=""
		[ "$age" -ge 120 ] && [ -n "$other" ] && why="$(gone_why "${other%% *}" "${other#* }")"
		if [ -n "$why" ] && [ -z "$(running_in "$HOME/land/${other%% *}")" ] && [ "$(holder)" = "$other" ]; then
			echo "$(date '+%Y-%m-%d %H:%M:%S') taken over by $tree $sha from '$other' ($age s untouched): its landing gone on the PC ($why), nothing running under ~/land/${other%% *}" >>"$HOME/land/.slot_clears.log"
			echo "remote: the slot held by '$other' ($age s untouched) taken over: its landing is gone on the PC ($why)"
			rm -rf "$BUSY"
			continue
		fi
		if [ "$age" -gt 2400 ]; then
			echo "remote: the slot held by '$(holder)' is $age s old: taken over"
			other="$(holder)"; other="${other%% *}"
			[ -n "$other" ] && stop_leftovers "$HOME/land/$other"
			rm -rf "$BUSY"
			continue
		fi
		[ "$waited" -ge "$said_wait" ] && { echo "remote: saturn's slot is held by '$(holder)' ($age s); waited $(( said_wait / 60 )) minutes"; return 1; }
		sleep 5; waited=$(( waited + 5 ))
	done
	echo "$tree $sha" > "$BUSY/holder"
}
# 90 amended (2): a scene's cap is twice its last run in .godot/test_durations.txt
# (90 amended (1)), which a checkout keeps between its tree's landings (git clean
# without -x). A fresh ~/land/<tree> has none, and its scenes met the bare 300 s
# floor (view_test, 271 s alone, failed that way at 01:57 on 11-14): it takes the
# newest one under ~/land. Only into this landing's own folder; said in one line.
seed_durations() {
	if [ -f "$W/.godot/test_durations.txt" ]; then
		echo "durations: own"
		return 0
	fi
	newest="$(ls -t "$HOME"/land/*/.godot/test_durations.txt 2>/dev/null | head -1)"
	if [ -z "$newest" ]; then
		echo "durations: none (each scene's cap the 300 s floor)"
		return 0
	fi
	from="${newest#"$HOME/land/"}"
	mkdir -p "$W/.godot" && cp "$newest" "$W/.godot/test_durations.txt" && echo "durations: seeded from ${from%%/*}"
}

# 878 amended (7): a landing's own clearing at its finish, inside its slot (the coordinator's approval of 12-21: ~/land
# held 339 checkouts of about 290 MB, 295 of them unused 7 days): the checkouts of trees with no landing
# here in CLEAR_DAYS (their last prepare, ~/land/.logs/<tree>, which prepare removes and makes anew each
# time, so its time is that prepare's; the checkout folder's own time with none), oldest
# first, CLEAR_MOST at most and CLEAR_SECONDS at most, each removed with git worktree remove. Never this
# landing's own, never one the PC names as holding or waiting on the land lock (keep=, from finish; with
# no keep= said, nothing is cleared), never one with a process standing in it. Each said and in
# ~/land/.clears.log. A cleared tree's next landing makes its checkout afresh, as a new tree's first.
CLEAR_DAYS=14
CLEAR_MOST=20
CLEAR_SECONDS=60
clear_unused() {
	[ -n "$said_keep_any" ] || return 0
	mine || return 0
	local now t0 cut n each t last age mb
	now=$(date +%s); t0=$now; cut=$(( now - CLEAR_DAYS * 86400 )); n=0
	for each in $(for d in "$HOME"/land/*/; do
			d="${d%/}"; t="${d##*/}"
			# A name outside a tree name's letters would split in this list: never cleared.
			case "$t" in ''|*[!A-Za-z0-9_.-]*) continue ;; esac
			[ -e "$d/.git" ] || continue
			last="$HOME/land/.logs/$t"; [ -d "$last" ] || last="$d"
			echo "$(stat -c %Y "$last" 2>/dev/null || echo "$now") $t"
		done | sort -n | awk -v c="$cut" '$1 < c { print $1 ":" $2 }'); do
		[ "$n" -ge "$CLEAR_MOST" ] && break
		[ $(( $(date +%s) - t0 )) -ge "$CLEAR_SECONDS" ] && break
		t="${each#*:}"; age=$(( (now - ${each%%:*}) / 86400 ))
		[ "$t" = "$tree" ] && continue
		case "$said_keep" in *",$t,"*) continue ;; esac
		[ -z "$(running_in "$HOME/land/$t")" ] || continue
		mb="$(du -sm "$HOME/land/$t" 2>/dev/null | cut -f1)"
		s0=$(date +%s%N)
		if git -C "$REPO" worktree remove --force "$HOME/land/$t" 2>/dev/null; then
			rm -rf "$HOME/land/.logs/$t"
			n=$(( n + 1 ))
			took="$(awk -v n="$(( $(date +%s%N) - s0 ))" 'BEGIN { printf "%.1f", n / 1e9 }')"
			echo "$(date '+%Y-%m-%d %H:%M:%S') cleared ~/land/$t by $tree $sha: no landing in $age days, ${mb:-?} MB, ${took} s" >>"$HOME/land/.clears.log"
			echo "remote: cleared ~/land/$t: no landing in $age days, ${mb:-?} MB, ${took} s (its next landing makes its checkout afresh)"
		fi
	done
	return 0
}

case "$verb" in
available)
	[ -x "$G" ] && git -C "$REPO" rev-parse -q --verify main >/dev/null || exit 1
	# What saturn already has, for the sender to leave out of its bundle.
	git -C "$REPO" for-each-ref --format='have %(objectname)' refs/heads refs/land
	;;
has)
	git -C "$REPO" cat-file -e "$sha^{commit}" 2>/dev/null
	;;
slot)
	take_slot || exit 1
	echo "remote: the slot is $tree's for $sha"
	;;
prepare)
	take_slot || exit 1
	watch_connection
	stop_leftovers "$W"
	rm -rf "$LOGS"; mkdir -p "$LOGS"
	bundle="$HOME/land/.in/$tree.bundle"
	if [ -f "$bundle" ]; then
		git -C "$REPO" fetch -q --force "$bundle" "HEAD:refs/land/$tree" || { echo "remote: the bundle did not fetch"; exit 1; }
		rm -f "$bundle"
	fi
	git -C "$REPO" cat-file -e "$sha^{commit}" 2>/dev/null || { echo "remote: saturn does not have $sha"; exit 1; }
	if [ -e "$W/.git" ]; then
		git -C "$W" checkout -q --force --detach "$sha" && git -C "$W" clean -fdq || { echo "remote: could not check out $sha in $W"; exit 1; }
	else
		git -C "$REPO" worktree prune
		git -C "$REPO" worktree add -q --force --detach "$W" "$sha" || { echo "remote: could not make $W"; exit 1; }
	fi
	cd "$W" || exit 1
	[ "$(git rev-parse HEAD)" = "$sha" ] || { echo "remote: $W is at $(git rev-parse HEAD), not $sha"; exit 1; }
	[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "remote: $W is not clean"; exit 1; }
	# Twice: a first pass on a fresh .godot logs font errors, the second is clean.
	timeout 300 "$G" --headless --audio-driver Dummy --path . --import >"$LOGS/import1.log" 2>&1 </dev/null
	timeout 300 "$G" --headless --audio-driver Dummy --path . --import >"$LOGS/import2.log" 2>&1 </dev/null
	code=$?; last="$LOGS/import2.log"
	# 878 amended (6): an import ended by a signal (exit over 128: Godot's crash at its end, 134 or 139)
	# with no SCRIPT ERROR line is run once more, and that one decides; a SCRIPT ERROR or a plain
	# failure never reruns. companions-t105c's first landing, 12-21 05:50: a fresh checkout's second
	# import finished ("[ DONE ] reimport") and aborted on its way out.
	if [ "$code" -gt 128 ] && ! grep -q "SCRIPT ERROR" "$last"; then
		echo "remote: the import crashed at its end (exit $code, no SCRIPT ERROR): once more, the third decides"
		timeout 300 "$G" --headless --audio-driver Dummy --path . --import >"$LOGS/import3.log" 2>&1 </dev/null
		code=$?; last="$LOGS/import3.log"
	fi
	if [ "$code" -ne 0 ] || grep -q "SCRIPT ERROR" "$last"; then
		grep -E "SCRIPT ERROR|^ERROR" -A3 "$last" | head -40
		echo "remote: the import failed (exit $code)"; exit 1
	fi
	seed_durations
	echo "remote: $tree at $sha checked out and imported on $(hostname)"
	;;
seed)
	# tests/remote_slot_test.sh's: the durations step of prepare alone.
	mkdir -p "$W"
	seed_durations
	;;
part)
	mine || { echo "remote: the slot is not $tree's for $sha (held by '$(holder)'): prepare first"; exit 1; }
	cd "$W" || exit 1
	[ "$(git rev-parse HEAD)" = "$sha" ] || { echo "remote: $W is at $(git rev-parse HEAD), not $sha"; exit 1; }
	touch "$BUSY"
	export GODOT_PATH="$G" HEAVY_JOB_INSIDE=1 PSYKINETIC_TEST_JOBS="$jobs"
	case "$part" in
	suite|state_test|net_test|server_boot|protocol) ;;
	*) echo "remote: no part '$part'"; exit 1 ;;
	esac
	watch_connection  # (878 amended (2): it gives the slot back too.)
	t0=$(date +%s)
	case "$part" in
	suite) timeout 1200 bash tests/run.sh </dev/null 2>&1 ;;
	state_test) timeout 900 bash tests/state_test.sh </dev/null 2>&1 ;;
	net_test) timeout 600 bash tests/net_test.sh </dev/null 2>&1 ;;
	# TASK 29: the exported server on the box's own platform (linux_release.x86_64 from
	# ~/.local/share/godot/export_templates): the boot alone, its fonts made by the protocol part.
	server_boot) timeout 300 bash tests/server_boot_test.sh </dev/null 2>&1 ;;
	# First, before any other part (the coordinator's mend): the fonts' check, which can start an
	# import of its own (land.sh's font_import, never beside a running part), then the line.
	protocol)
		if timeout 300 bash tools/fonts_imported.sh . </dev/null 2>&1; then
			said="$(timeout 120 "$G" --headless --audio-driver Dummy --path . -- --print-protocol </dev/null 2>/dev/null)"
			printf '%s\n' "$said" | grep '^PROTOCOL '
			printf '%s\n' "$said" | grep -q '^PROTOCOL '
		else
			echo "remote: the fonts' check failed"; false
		fi ;;
	esac
	code=$?
	stop_watcher
	touch "$BUSY"
	echo "REMOTE $part: $([ "$code" -eq 0 ] && echo PASS || echo FAIL) sha=$sha $(( $(date +%s) - t0 ))s"
	exit "$code"
	;;
finish)
	clear_unused
	if mine; then rm -rf "$BUSY"; fi
	;;
*)
	echo "remote: no verb '$verb'"; exit 1 ;;
esac
REMOTE
}

sha="$(git rev-parse HEAD)" || exit 1
# 878 amended (1): the trees whose landings are live on this PC, for saturn's
# slot: the land lock's holder when beaten in the last 150 s, and every tree
# with a running suite_remote take not waiting on the land lock (878 amended
# (2): ui's scene and load_check takes kept its dead landing's slot from being
# taken over, 11-14; the gate drops the dead and those from before a boot). With "mine=1" when this tree holds the lock. Nothing printed when
# either can't be read: saturn then takes nothing over early.
live_here() {
	lock="${PSYKINETIC_LAND_LOCK:-/c/dev/land.lock}"
	owner=""; mine=0
	if [ -d "$lock" ]; then
		owner="$(cat "$lock/owner" 2>/dev/null)"
		since="$(cat "$lock/since" 2>/dev/null)"
		[ "$owner" = "$tree" ] && mine=1
		case "$since" in ''|*[!0-9]*) return 1 ;; esac
		[ $(( $(date +%s) - since )) -le 150 ] || owner=""
	fi
	gate="$(python -B -c "
import sys
sys.path.insert(0, 'tools')
import heavy_job as gate
with gate.StateLock():
    print(','.join(sorted({each['tree'] for each in gate._entries('running') if each.get('kind') in ('suite_remote', 'suite_saturn') and not each.get('lock_wait')})))
" 2>/dev/null)" || return 1
	case "$owner,$gate" in *[!A-Za-z0-9_.,-]*) return 1 ;; esac
	echo "live=$owner,$gate;mine=$mine"
}
# What finish tells saturn's clearing: every tree holding or waiting on the land lock (its holder, its
# waiters, every landing's gate take or queued row). Nothing printed when any of it can't be read:
# saturn then clears nothing.
keep_here() {
	lock="${PSYKINETIC_LAND_LOCK:-/c/dev/land.lock}"
	owner=""
	[ -d "$lock" ] && owner="$(cat "$lock/owner" 2>/dev/null)"
	waiters="$(ls "$lock.waiters" 2>/dev/null | sed -n 's/\.json$//p' | tr '\n' ',')"
	gate="$(python -B -c "
import sys
sys.path.insert(0, 'tools')
import heavy_job as gate
with gate.StateLock():
    print(','.join(sorted({each['tree'] for folder in ('running', 'queue') for each in gate._entries(folder)
        if each.get('kind') in ('suite', 'suite_remote', 'suite_saturn') or each.get('asked') in ('suite', 'suite_remote', 'suite_saturn')})))
" 2>/dev/null)" || return 0
	case "$owner,$waiters$gate" in *[!A-Za-z0-9_.,-]*) return 0 ;; esac
	echo "keep=$owner,$waiters$gate"
}
# What prepare tells saturn's slot: the live list, and a test's own wait (tests/remote_slot_test.sh;
# a landing never sets PSYKINETIC_REMOTE_SLOT_WAIT, so its prepare waits the 10 minutes).
slot_said() {
	said="$(live_here)"
	[ -n "${PSYKINETIC_REMOTE_SLOT_WAIT:-}" ] && said="${said:-live_unread=1};wait=$PSYKINETIC_REMOTE_SLOT_WAIT"
	case "$said" in live_unread=*) said="wait=${said#*;wait=}" ;; esac
	printf '%s' "$said"
}
# Tracked files changed and not committed, less the pages a landing
# regenerates (no Godot test reads them): the commit is what saturn tests.
uncommitted() {
	git status --porcelain --untracked-files=no | grep -vE '^.. (docs/|CHANGELOG\.md$|art/kit/status\.json$)'
}

case "${1:-}" in
available)
	remote available "$tree" "$sha" "$JOBS" >/dev/null 2>&1
	;;
kind)
	# Uncommitted work is tried here, as before: saturn tests commits.
	if [ -z "${LAND_LOCAL:-}" ] && [ -z "$(uncommitted)" ] && remote available "$tree" "$sha" "$JOBS" >/dev/null 2>&1; then
		# TASK 29: suite_saturn only to land_template3 (LAND_TEMPLATE=3), which runs no import
		# of its own; an older land script keeps suite_remote and runs as before.
		if [ "${LAND_TEMPLATE:-}" = 3 ]; then echo suite_saturn; else echo suite_remote; fi
	else
		echo suite
	fi
	;;
prepare)
	# 394 amended (73): no landing's saturn prepare starts inside saturn's quiet window (a lock taken
	# just before it); land.sh shows this line, and nothing runs here in its place.
	if quiet="$(python -B "$(dirname "$0")/heavy_job.py" quiet "$tree" 2>/dev/null)"; then
		echo "remote: SATURN QUIET WINDOW: $quiet; not this commit's fault; no part ran; requeue after it"
		exit 1
	fi
	# The commit is what is tested. A generated page or the CHANGELOG changed
	# and not yet committed (a landing's own regeneration) is said and let by:
	# no Godot test reads them. Anything else uncommitted refuses.
	dirty="$(uncommitted)"
	if [ -n "$dirty" ]; then
		echo "remote_tests: tracked files are changed and not committed; the commit is what is tested"
		echo "$dirty" | head -10
		exit 1
	fi
	git status --porcelain --untracked-files=no | sed 's/^/remote_tests: uncommitted, not sent: /' | head -5
	if ! remote has "$tree" "$sha" "$JOBS" 2>/dev/null; then
		there="$(remote available "$tree" "$sha" "$JOBS" 2>/dev/null | sed -n 's/^have //p' | sort -u)"
		[ -n "$there" ] || { echo "remote_tests: saturn does not answer"; exit 1; }
		tmp="$(mktemp -d -t psykinetic-remote.XXXXXX)"
		trap 'rm -rf "$tmp"' EXIT
		# Only what saturn lacks: every commit it names that this checkout
		# knows is left out (its main, and each tree's last tested tip).
		known=""
		for each in $there; do
			git cat-file -e "$each^{commit}" 2>/dev/null && known="$known ^$each"
		done
		( cd "$tmp" && git -C "$OLDPWD" bundle create "$tmp/$tree.bundle" HEAD $known ) >"$tmp/bundle.log" 2>&1
		if [ ! -s "$tmp/$tree.bundle" ]; then
			cat "$tmp/bundle.log"
			echo "remote_tests: could not bundle $sha"; exit 1
		fi
		( cd "$tmp" && "${SCP[@]}" "$tree.bundle" "$HOST:land/.in/$tree.bundle" ) || { echo "remote_tests: could not send the bundle"; exit 1; }
	fi
	# The watcher's blank lines (878 amended (2)) left out of what prepare shows.
	remote prepare "$tree" "$sha" "$JOBS" "$(slot_said)" 2> >(grep -v '^$' >&2)
	;;
slot)
	# tests/remote_slot_test.sh's: take saturn's slot only, as prepare would.
	remote slot "$tree" "$sha" "$JOBS" "$(slot_said)"
	;;
seed)
	# tests/remote_slot_test.sh's: prepare's durations step alone (90 amended (2)).
	remote seed "$tree" "$sha" "$JOBS"
	;;
part)
	name="${2:-}"
	out="$(mktemp -t psykinetic-remote-part.XXXXXX)"
	# The remote side's stderr is only its ten-second line to this connection.
	remote part "$tree" "$sha" "$JOBS" "$name" 2>/dev/null | tee "$out"
	code="${PIPESTATUS[0]}"
	last="$(grep -E "^REMOTE $name: " "$out" | tail -1)"
	rm -f "$out"
	# Only this commit's own PASS line passes: a lost connection (255) or a
	# line for another sha never does.
	case "$last" in
		"REMOTE $name: PASS sha=$sha "*) [ "$code" -eq 0 ] && exit 0 ;;
	esac
	[ -n "$last" ] || echo "REMOTE $name: FAIL sha=$sha (no result line: the connection or the run was cut, exit $code)"
	exit 1
	;;
finish)
	remote finish "$tree" "$sha" "$JOBS" "$(keep_here)"
	;;
script)
	# tests/remote_slot_test.sh's: what runs on saturn, printed (878 amended (2)), so the
	# test can run it with its stderr cut, as a lost connection leaves it.
	remote_script
	;;
run)
	bash "$0" prepare || { bash "$0" finish; echo "REMOTE TESTS: FAIL sha=$sha (prepare)"; exit 1; }
	started=$(date +%s)
	failed=""
	bash "$0" part protocol || failed="$failed protocol"
	bash "$0" part state_test >"${TMPDIR:-/tmp}/remote-$tree-state.log" 2>&1 &
	state_pid=$!
	bash "$0" part suite || failed="$failed suite"
	wait "$state_pid" || failed="$failed state_test"
	tail -3 "${TMPDIR:-/tmp}/remote-$tree-state.log"
	bash "$0" part net_test || failed="$failed net_test"
	bash "$0" part server_boot || failed="$failed server_boot"
	bash "$0" finish
	if [ -z "$failed" ]; then
		echo "REMOTE TESTS: PASS sha=$sha (protocol, suite, state_test, net_test, server_boot; $(( $(date +%s) - started ))s)"
	else
		echo "REMOTE TESTS: FAIL sha=$sha ($failed; $(( $(date +%s) - started ))s)"
		exit 1
	fi
	;;
*)
	sed -n '2,20p' "$0"
	exit 2
	;;
esac
