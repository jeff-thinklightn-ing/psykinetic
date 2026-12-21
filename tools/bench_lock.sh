#!/usr/bin/env sh
# One timing run at a time on this machine: worktrees share its CPU, so a benchmark taken
# while another tree runs a bench (or a many-process network test) measures the load, not
# the change. Take the lock before any run whose numbers you will report; release it after.
#   tools/bench_lock.sh take <tree> "<what>"   exit 1 if another tree holds it (prints who)
#   tools/bench_lock.sh release <tree>
#   tools/bench_lock.sh status
#   tools/bench_lock.sh beat <tree>            the holder is alive (no-op unless <tree> holds it,
#                                              or it was taken from the caller's checkout)
# The lock is the folder C:/dev/bench.lock (mkdir is atomic); one quiet for 30 minutes
# (PSYKINETIC_LOCK_STALE seconds) since its take or its holder's last beat is stale and may
# be taken over.
# As the land lock (tools/land_lock.sh sets these, 394 amended (31)):
# PSYKINETIC_LOCK_FROZEN_EXIT, the exit of a take refused by a lock whose "what"
# says "main frozen" (release's freeze), which is never beaten; and
# PSYKINETIC_LOCK_BEATS_GATE, each other take, refused or not, beats the
# caller's gate take of its landing kind (suite, suite_*; heavy_job beat), so it
# never goes stale here; and PSYKINETIC_LOCK_CLEAR_TRACKED, a take clears what would stop
# its checkout's rebase or is refused, exit PSYKINETIC_LOCK_TRACKED_EXIT (667 amended (2)).
set -u
LOCK="${PSYKINETIC_BENCH_LOCK:-/c/dev/bench.lock}"
STALE_SECONDS="${PSYKINETIC_LOCK_STALE:-1800}"
LABEL="${PSYKINETIC_LOCK_LABEL:-bench lock}"

held() { [ -d "$LOCK" ]; }
# Seconds since the holder took it or last beat ("since"; 667 amended: a landing beats
# while its tests run, so a long one never goes stale, and every checkout's copy, old or
# new, reads the same file). A lock with no "since" (667 amended (6)) counts from its folder's
# own mtime: one another tree has only just taken, its time not yet written, is as new as its
# folder, and a release's remnant (files a reader held open, the rest removed) goes stale by
# the rule from when it was left, never "0 min" for ever.
age() {
	since=$(cat "$LOCK/since" 2>/dev/null)
	[ -n "$since" ] || since=$(stat -c %Y "$LOCK" 2>/dev/null)
	[ -n "$since" ] || since=$(date +%s)
	echo $(( $(date +%s) - since ))
}
# Minutes since the take itself ("taken"; a lock taken before the beat has only "since").
held_min() {
	taken=$(cat "$LOCK/taken" 2>/dev/null)
	[ -n "$taken" ] || { echo $(( $(age) / 60 )); return; }
	echo $(( ($(date +%s) - taken) / 60 ))
}
who() {
	beat=""
	[ -f "$LOCK/taken" ] && [ "$(cat "$LOCK/taken")" != "$(cat "$LOCK/since" 2>/dev/null)" ] && beat=", last beat $(age) s ago"
	# 667 amended (5): a lock whose holder has not beaten since its take (its taken equals its
	# since) says so, with the seconds: a landing's land.sh beats in its first second.
	[ -f "$LOCK/taken" ] && [ ! -d "$LOCK/first_beat" ] && [ "$(cat "$LOCK/taken")" = "$(cat "$LOCK/since" 2>/dev/null)" ] 		&& beat=", never beaten ($(age) s)"
	echo "$(cat "$LOCK/owner" 2>/dev/null) ($(cat "$LOCK/what" 2>/dev/null)), $(held_min) min$beat"
}
# Every take, takeover and release, with the time, beside the lock (<lock>.log), so two
# landings that overlapped can be traced afterwards. Refusals are not logged (loops retry).
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$LOCK.log" 2>/dev/null || true; }
# The lock folder removed, every place it is (667 amended (6)): on Windows a file another
# process holds open (a waiter's read; Python's open() doesn't share delete) survives rm -rf,
# "Device or resource busy", and the folder stayed held with its owner named (combat-lob's
# release, 11-15 15:18:05: three landings waited 3.5 min for a hand release). Tried again
# till it is gone, PSYKINETIC_LOCK_REMOVE_TRIES (10) tries 0.5 s apart, each try that leaves
# files logged with their names; 1 if it is still there after the last.
remove_lock() {
	rl_tries=0
	while :; do
		rm -rf "$LOCK" 2>/dev/null
		[ -d "$LOCK" ] || return 0
		rl_tries=$((rl_tries + 1))
		rl_left="$(ls -A "$LOCK" 2>/dev/null | tr '\n' ' ')"
		log "$1: $LOCK still there after try $rl_tries (left: ${rl_left:-nothing})"
		[ "$rl_tries" -lt "${PSYKINETIC_LOCK_REMOVE_TRIES:-10}" ] || return 1
		sleep 0.5
	done
}
# A removal that never finished (667 amended (6)): logged and said, exit 5. A landing's land
# script has pushed already: it says so and goes on to give its gate take back, never loops on
# the release; the next take sees the lock held with its owner named, stale by the rule.
release_incomplete() {
	log "release incomplete by $1: $LOCK still there after ${PSYKINETIC_LOCK_REMOVE_TRIES:-10} tries (left: $(ls -A "$LOCK" 2>/dev/null | tr '\n' ' '))"
	echo "$LABEL: release incomplete by $1: $LOCK still there (a file held open); it goes stale by the rule; nothing to do but go on (667 amended (6))"
	exit 5
}
beat_gate() {
	[ -n "${PSYKINETIC_LOCK_BEATS_GATE:-}" ] || return 0
	# 0 beaten, 1 no take to beat (a docs push) or not this try's turn; anything
	# else a fault, told (394 amended (37)): in the gate's log, else beside the lock.
	if [ -n "${PSYKINETIC_LOCK_ORDERED:-}" ]; then
		# The land lock's order (394 amended (36)): the try recorded beside the lock, the take beaten.
		said="$(python -B "$(dirname "$0")/heavy_job.py" lock_turn "$1" "$LOCK" 2>&1)"; code=$?
	else
		said="$(python -B "$(dirname "$0")/heavy_job.py" beat "$1" 2>&1)"; code=$?
	fi
	if [ "$code" -gt 1 ] || printf '%s' "$said" | grep -q "Traceback"; then
		said="$(printf '%s' "$said" | tail -1)"
		python -B "$(dirname "$0")/heavy_job.py" note "$1" beat_failed "exit $code: $said" >/dev/null 2>&1 || log "beat_failed by $1: exit $code: $said"
	fi
	return 0
}
# A free (or stale) land lock goes to the first live landing in the order
# (394 amended (36); heavy_job.py lock_turn says why not, exit 1); only release's freeze,
# "main frozen" in its what, takes it past them.
turn_ok() {
	[ -n "${PSYKINETIC_LOCK_ORDERED:-}" ] || return 0
	printf '%s' "$2" | grep -qi "main frozen" && return 0
	python -B "$(dirname "$0")/heavy_job.py" lock_turn "$1" "$LOCK" --free
}

# 667 amended (4), the land lock's (PSYKINETIC_LOCK_FREEZE_MARK, a folder: owner, why, since,
# beat): a pending freeze. Release writes it at once; from then a take whose what lacks
# "main frozen" is refused as by a held freeze (exit PSYKINETIC_LOCK_FROZEN_EXIT), saying
# "main frozen (pending)", while a landing already holding the lock goes on (its beat, push and
# release never read the mark). Unbeaten for STALE_SECONDS, the mark is passed and logged.
MARK="${PSYKINETIC_LOCK_FREEZE_MARK:-}"
mark_age() {
	beat=$(cat "$MARK/beat" 2>/dev/null)
	[ -n "$beat" ] || beat=$(date +%s)
	echo $(( $(date +%s) - beat ))
}
mark_who() {
	echo "$(cat "$MARK/owner" 2>/dev/null) ($(cat "$MARK/why" 2>/dev/null)), $(( ($(date +%s) - $(cat "$MARK/since" 2>/dev/null || date +%s)) / 60 )) min, last beat $(mark_age) s ago"
}
beat_mark() {
	[ -n "$MARK" ] && [ -d "$MARK" ] && [ "$(cat "$MARK/owner" 2>/dev/null)" = "$1" ] || return 0
	date +%s >"$MARK/beat.tmp" 2>/dev/null && mv -f "$MARK/beat.tmp" "$MARK/beat" 2>/dev/null
	return 0
}

case "${1:-status}" in
	freeze)
		tree="${2:?tree name}"; why="${3:?why}"
		[ -n "$MARK" ] || { echo "$LABEL: no freeze mark here"; exit 2; }
		if [ -d "$MARK" ] && [ "$(cat "$MARK/owner" 2>/dev/null)" != "$tree" ] && [ "$(mark_age)" -le "$STALE_SECONDS" ]; then
			echo "$LABEL: a freeze is already pending by $(mark_who)"; exit 1
		fi
		rm -rf "$MARK"; mkdir "$MARK" || exit 1
		now=$(date +%s)
		echo "$tree" >"$MARK/owner"; echo "$why" >"$MARK/why"; echo "$now" >"$MARK/since"; echo "$now" >"$MARK/beat"
		log "freeze pending by $tree ($why)"
		echo "$LABEL: freeze pending by $tree ($why): no new take but its own; $(if held; then echo "held by $(who), which goes on"; else echo "free"; fi)"
		;;
	unfreeze)
		tree="${2:?tree name}"
		if [ -n "$MARK" ] && [ -d "$MARK" ]; then
			if [ "$(cat "$MARK/owner" 2>/dev/null)" != "$tree" ] && [ "$(mark_age)" -le "$STALE_SECONDS" ]; then
				echo "$LABEL: the freeze is pending by $(mark_who), not $tree; not removed"; exit 1
			fi
			rm -rf "$MARK"; log "freeze mark removed by $tree"
		fi
		if held && [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$tree" ]; then
			remove_lock "release by $tree" || release_incomplete "$tree"
			log "released by $tree"; echo "$LABEL: unfrozen and released by $tree"
		else
			echo "$LABEL: unfrozen by $tree"
		fi
		;;
	take)
		tree="${2:?tree name}"; what="${3:-bench}"
		# 394 amended (73): inside saturn's quiet window the land lock answers a take as a freeze does,
		# so a landing waiting on it gives its gate take back and its row waits in the queue.
		if [ -n "${PSYKINETIC_LOCK_FROZEN_EXIT:-}" ]; then
			if quiet="$(python -B "$(dirname "$0")/heavy_job.py" quiet "$tree" 2>/dev/null)"; then
				log "refused $tree ($what): $quiet"
				echo "$LABEL: $quiet: release your suite take and requeue"
				exit "$PSYKINETIC_LOCK_FROZEN_EXIT"
			fi
			[ -n "$quiet" ] && log "$tree ($what): $quiet"  # Release's pass, with whose word it rode on.
		fi
		if [ -n "$MARK" ] && [ -d "$MARK" ] && ! printf '%s' "$what" | grep -qi "main frozen"; then
			if [ "$(mark_age)" -gt "$STALE_SECONDS" ]; then
				log "pending freeze stale, passed by $tree: $(mark_who)"
			else
				log "refused $tree ($what): main frozen (pending) by $(mark_who)"
				echo "$LABEL: main frozen (pending) by $(mark_who): release your suite take and requeue"
				exit "${PSYKINETIC_LOCK_FROZEN_EXIT:-3}"
			fi
		fi
		beat_mark "$tree"  # The freeze's own tries keep its mark live while it waits.
		if [ ! -d "$LOCK" ] && ! turn_ok "$tree" "$what"; then
			exit 1
		fi
		if ! mkdir "$LOCK" 2>/dev/null; then
			if [ "$(age)" -gt "$STALE_SECONDS" ]; then
				turn_ok "$tree" "$what" || exit 1
				echo "$LABEL: taking over a stale lock from $(who)"
				log "takeover by $tree from $(who)"
				remove_lock "takeover by $tree" || { log "takeover by $tree incomplete: the stale lock's folder stays"; echo "$LABEL: the stale lock could not be removed (a file held open); retry"; exit 1; }
				mkdir "$LOCK" || exit 1
			elif [ -n "${PSYKINETIC_LOCK_FROZEN_EXIT:-}" ] && grep -qi "main frozen" "$LOCK/what" 2>/dev/null; then
				echo "$LABEL: main frozen by $(who): release your suite take and requeue"
				exit "$PSYKINETIC_LOCK_FROZEN_EXIT"
			else
				beat_gate "$tree"
				echo "$LABEL: held by $(who); wait and retry"
				exit 1
			fi
		fi
		now=$(date +%s)
		echo "$tree" >"$LOCK/owner"; echo "$what" >"$LOCK/what"; echo "$now" >"$LOCK/taken"; echo "$now" >"$LOCK/since"
		# The checkout it was taken from (decision 883): tests/land.sh run there under
		# another name lands under the lock's (physics' second take under the lock, 11-12).
		git rev-parse --show-toplevel >"$LOCK/checkout" 2>/dev/null
		# 667 amended (2), the land lock's (PSYKINETIC_LOCK_CLEAR_TRACKED): once taken, the
		# checkout's untracked paths that origin/main tracks, which would stop its rebase, are
		# cleared (a generated *.import or *.uid) or the take refused, the lock given back,
		# exit PSYKINETIC_LOCK_TRACKED_EXIT. Never on release's freeze.
		if [ -n "${PSYKINETIC_LOCK_CLEAR_TRACKED:-}" ] && ! printf '%s' "$what" | grep -qi "main frozen"; then
			if ! TRACKED_LOG="$LOCK.log" TRACKED_TREE="$tree" sh "$(dirname "$0")/tracked_on_main.sh" --clear; then
				# Given back, and no waiter either: its try left in .waiters would keep the next
				# landing behind it by the lock's order (394 amended (36)) for LOCK_LIVE_SECONDS.
				remove_lock "given back by $tree" || release_incomplete "$tree"
				rm -f "$LOCK.waiters/$tree.json"
				log "refused $tree ($what): an untracked path origin/main tracks; given back (667 amended (2))"
				echo "$LABEL: not taken: an untracked path origin/main tracks, named above; commit, move or remove it, then take again (667 amended (2))"
				exit "${PSYKINETIC_LOCK_TRACKED_EXIT:-4}"
			fi
		fi
		rm -f "$LOCK.waiters/$tree.json"  # 394 amended (36): in, no longer waiting.
		log "taken by $tree ($what)"
		PSYKINETIC_LOCK_ORDERED= beat_gate "$tree"  # A plain beat: no longer a waiter.
		echo "$LABEL: taken by $tree ($what)"
		;;
	release)
		tree="${2:?tree name}"
		if held && [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$tree" ]; then
			remove_lock "release by $tree" || release_incomplete "$tree"
			log "released by $tree"; echo "$LABEL: released by $tree"
		elif held; then
			echo "$LABEL: held by $(who), not $tree; not released"; exit 1
		else
			echo "$LABEL: not held"
		fi
		;;
	beat)
		# The holder is alive: "since" moves to now, so staleness counts from here.
		# Silent and exit 0 unless <tree> holds it (a loop beats whatever happened).
		tree="${2:?tree name}"
		# 667 amended (5): or a beat from the checkout the lock was taken from ($LOCK/checkout,
		# decision 883), whatever name land.sh runs under there; the same exact compare of
		# `git rev-parse --show-toplevel` as land.sh's. A free lock, or one another checkout
		# took under another name, is never beaten.
		mine=""
		if held; then
			if [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$tree" ]; then
				mine=1
			elif [ -s "$LOCK/checkout" ] && [ "$(cat "$LOCK/checkout" 2>/dev/null)" = "$(git rev-parse --show-toplevel 2>/dev/null)" ]; then
				mine=1
			fi
		fi
		if [ -n "$mine" ]; then
			date +%s >"$LOCK/since.tmp" 2>/dev/null && mv -f "$LOCK/since.tmp" "$LOCK/since" 2>/dev/null
			# Its first beat logged once per take (mkdir is atomic): how long the take waited for
			# its tests, the number a stale time before the first beat is to be set from.
			if mkdir "$LOCK/first_beat" 2>/dev/null; then
				taken=$(cat "$LOCK/taken" 2>/dev/null)
				log "first beat by $tree after $(( $(date +%s) - ${taken:-$(date +%s)} )) s ($(cat "$LOCK/owner" 2>/dev/null)'s take)"
			fi
		fi
		beat_mark "$tree"  # The freeze holding the lock keeps its mark live (667 amended (4)).
		exit 0
		;;
	status)
		if held; then echo "$LABEL: held by $(who)"; else echo "$LABEL: free"; fi
		if [ -n "$MARK" ] && [ -d "$MARK" ]; then echo "$LABEL: freeze pending by $(mark_who)"; fi
		;;
	*) echo "usage: $0 take <tree> \"<what>\" | release <tree> | beat <tree> | freeze <tree> \"<why>\" | unfreeze <tree> | status"; exit 2 ;;
esac
