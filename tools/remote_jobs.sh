#!/usr/bin/env bash
# A test scene run alone, on saturn (decision 978: G1 of TASK 14's saturn design,
# C:/dev/review/perf/saturn_design.md). The gate's scene kind sends a run here, as
# scene_remote, when saturn_jobs_allowed names the tree and saturn answers
# (tools/heavy_job.py); nobody runs it by hand. It sends this checkout as it
# stands, committed or not: HEAD's commits as a bundle (as a landing's), and what
# differs from HEAD as a tar laid over HEAD's checkout there. The snapshot's own
# objects go into neither store: here they are written to a private object folder
# in the job's temp folder (the shared store its alternate), and removed with it;
# there the tar's files are laid over HEAD and checked by a private object folder
# of their own, removed after.
#   tools/remote_jobs.sh available          exit 0: saturn answers and is set up (at most 8 s)
#   tools/remote_jobs.sh scene [--tree T] [--limit S] -- <tests/x_test.tscn | --serial>...
#   tools/remote_jobs.sh load_check [--tree T] [--limit S] -- <res://x.gd>...
#                                           tools/load_check.gd on those scripts there (the gate's
#                                           load_check_remote, TASK 29): its LOAD lines and verdict
#   tools/remote_jobs.sh import [--tree T] [--limit S]
#                                           the import there (the gate's import_remote, TASK 29);
#                                           the *.import and *.uid files it adds or changes over the
#                                           snapshot are listed, then written here (import_back)
#   tools/remote_jobs.sh shot [--tree T] [--limit S] -- <name> [<run args>...]
#                                           a picture run (TASK 70; tools/remote_shot_saturn.sh's, which
#                                           lays it in saturn's ~/shots/<name>/ first): its ticket here
#                                           (one at a time, SHOT_GB), then its in/run.sh with those args
#   tools/remote_jobs.sh snapshot <dir>     the snapshot alone, into <dir> (tests/remote_jobs_test.sh's)
#   tools/remote_jobs.sh script             print what runs on saturn (the same test's)
# Exit 0: the scenes passed, on this snapshot; 1: a scene failed, or the run or its
# connection was cut (never a quiet rerun here); 2: a usage fault; 7: not run on
# saturn, run it here (the line before says why: a file the filter refuses, the
# snapshot over its cap, saturn's queue waited out, its disk, its checkout not the
# snapshot); 8: saturn does not answer, run it here.
# On saturn (~/jobs, beside the landings' ~/land): a checkout a tree, ~/jobs/j-<tree> (a
# worktree of ~/psykinetic; "j-" so its folder name, and with it its test ports and scratch
# folders, is never its landing checkout's), its own user:// (~/jobs/.data/<tree>, made
# fresh each run), and a ledger (~/jobs/.ledger): first come, one job a tree, two at
# once, none while a landing holds ~/land/.busy, and only with the job's estimate and
# 8 GB free. A job waits there at most 15 minutes, then runs here.
# A picture run (TASK 70) holds a ticket of the same ledger under the name "shot", SHOT_GB its
# estimate: two at once (TASK 109 C), beside the scene jobs' two, three in all; it never starts
# while a landing holds ~/land/.busy, and its SHOT_WAIT_S (45 minutes) waited out it is refused
# (exit 7: a picture has no "here", so it waits longer than a scene; TASK 109 B). It runs in this
# job's own session, so a lost connection stops it whole. A picture run waiting while two run is
# passed by the jobs behind it, keeping its place.
# A load check (seconds of work) keeps a line of its own: one at a time, outside the two at once,
# first come among load checks, never waited on by another job (its estimate and margin checked).
set -u

HOST="${PSYKINETIC_REMOTE_HOST:-jequig@saturn}"
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=15 -o ServerAliveCountMax=4)
SCP=(scp -o BatchMode=yes -o ConnectTimeout=5 -q)
## The snapshot's tar beyond HEAD, at most (KB): over it, here.
CAP_KB=51200
## What reads as a key or a token in a file sent (828's contents filter).
TOKEN_RE='(api[_-]?key|token|secret|password|passwd|private key)[^a-z]{0,4}[:=]'
## Saturn's answer, at most (s).
ANSWER_SECONDS=8
HERE_CODE=7
NO_ANSWER_CODE=8

cd "$(dirname "$0")/.." || exit 1
tree="${PSYKINETIC_TREE:-$(basename "$(pwd)")}"

# The test's own figures (tests/remote_jobs_test.sh), sent only when its saturn is a
# folder here (PSYKINETIC_REMOTE_HERE): never on a real run.
test_said() {
	[ -n "${PSYKINETIC_REMOTE_HERE:-}" ] || { printf -- '-'; return; }
	said=""
	for each in mem:PSYKINETIC_JOBS_TEST_MEM_GB wait:PSYKINETIC_JOBS_TEST_WAIT cap:PSYKINETIC_JOBS_TEST_JOBS_CAP_KB floor:PSYKINETIC_JOBS_TEST_FLOOR_GB shots:PSYKINETIC_JOBS_TEST_SHOTS_CAP_KB; do
		name="${each#*:}"
		[ -n "${!name:-}" ] && said="$said${said:+;}${each%%:*}=${!name}"
	done
	printf '%s' "${said:--}"
}
[ -n "${PSYKINETIC_REMOTE_HERE:-}" ] && [ -n "${PSYKINETIC_JOBS_TEST_CAP_KB:-}" ] && CAP_KB="$PSYKINETIC_JOBS_TEST_CAP_KB"

# What runs on saturn, sent on stdin (nothing installed there but Godot and the clone),
# each argument quoted (878 amended (2)). Bounded to ANSWER_SECONDS for "available".
remote() {
	bound=()
	[ "$1" = available ] && bound=(timeout "$ANSWER_SECONDS")
	cmd="bash -s --$(printf ' %q' "$@")"
	if [ -n "${PSYKINETIC_REMOTE_HERE:-}" ]; then
		remote_script | HOME="$PSYKINETIC_REMOTE_HERE" "${bound[@]}" bash -c "$cmd"
	else
		remote_script | "${bound[@]}" "${SSH[@]}" "$HOST" "$cmd"
	fi
}
send() {
	if [ -n "${PSYKINETIC_REMOTE_HERE:-}" ]; then
		cp "$1" "$PSYKINETIC_REMOTE_HERE/jobs/.in/$2"
	else
		timeout 300 "${SCP[@]}" "$1" "$HOST:jobs/.in/$2"
	fi
}

remote_script() {
	# 394 amended (73): saturn's quiet window ("HHMM HHMM", the gate's SATURN_QUIET), for its admit.
	printf 'QUIET_WINDOW=%q\n' "$(python -B "$(dirname "$0")/heavy_job.py" quiet --window 2>/dev/null)"
	cat <<'REMOTE'
set -u
verb="$1"; tree="${2:-}"; sha="${3:-}"
export PATH="$HOME/.local/bin:$PATH"
G="$HOME/godot/Godot_v4.7.2-stable_linux.x86_64"
REPO="$HOME/psykinetic"
J="$HOME/jobs"
LEDGER="$J/.ledger"
MARGIN_GB=8
GODOT_GB=1.8
MOST_AT_ONCE=2
## Picture runs at once (TASK 109 C; one before), beside the scene jobs' two, and every job but a load
## check at most ALL_AT_ONCE: two picture runs leave the scenes a slot, two scenes a picture run one.
## The probe of 12-20: two games at once on :99 drew within one alone's own frame-to-frame noise.
SHOTS_AT_ONCE=2
ALL_AT_ONCE=3
## A picture run's ledger slot (its pid file's name, never a test port's offset): 10 and 11.
SHOT_SLOT_BASE=10
DISK_FLOOR_GB=40
## ~/jobs at most (40 before 978 amended (8)): 60 leaves saturn's disk about 200 GB free when full.
JOBS_CAP_GB=60
## A job folder (~/jobs/j-<tree>, about 270 MB) no job has used in CLEAR_DAYS days is removed at a job's
## start, CLEAR_MOST at a time, oldest first (978 amended (8)): never one whose tree has a pid file or a
## live ticket, never the asker's own. Its user:// (~/jobs/.data/<tree>) goes with it; a tree's next job
## makes both again.
CLEAR_DAYS=7
CLEAR_MOST=20
## A picture run (TASK 70): a Godot drawing on :99, its server and an import beside it at most.
SHOT_GB=4
## A picture run's longest wait in the ledger (TASK 109 B; 15 minutes before, as a scene's): a picture
## has no "here" to run in, and five picture runs ahead are about 15 minutes.
SHOT_WAIT_S=2700
## ~/shots (the picture runs' folders, the seeds and the kept copies) at most.
SHOTS_CAP_GB=20
ASSETS='\.(glb|gltf|blend|png|jpg|jpeg|webp|svg|wav|ogg|mp3|ttf|otf|obj|fbx|exr|hdr|uid)$'

case "$verb" in
available)
	[ -x "$G" ] && git -C "$REPO" rev-parse -q --verify main >/dev/null || exit 1
	mkdir -p "$J/.in" || exit 1
	git -C "$REPO" for-each-ref --format='have %(objectname)' refs/heads refs/land refs/jobs
	git -C "$REPO" cat-file -e "$sha^{commit}" 2>/dev/null && echo has
	exit 0
	;;
back)
	# An import job's files (TASK 29), sent back once and removed: by its job's name alone.
	job="${4:-}"
	printf '%s' "$job" | grep -qE '^[A-Za-z0-9_.-]+\.tar$' || exit 2
	[ -f "$J/.out/$job" ] || exit 1
	cat "$J/.out/$job" && rm -f "$J/.out/$job"
	exit
	;;
scene|load_check|import|shot) ;;
*) echo "remote: no verb '$verb'"; exit 2 ;;
esac

valid() { printf '%s' "$1" | grep -qE "$2"; }
said_re='^(-|[a-z]+=[0-9.]+(;[a-z]+=[0-9.]+)*)$'
if [ "$verb" = shot ]; then
	# TASK 70: shot <tree> <name> <limit s> <said> -- <run.sh's own args>, the run laid in
	# ~/shots/<name>/ by tools/remote_shot_saturn.sh beforehand.
	name="$3"; limit="${4:-}"; said="${5:-}"; job=""
	shift 5 2>/dev/null || { echo "remote: a malformed shot line"; exit 2; }
	valid "$tree" '^[A-Za-z0-9][A-Za-z0-9_.-]*$' && valid "$name" '^[a-z0-9][a-z0-9_-]*$' && valid "$limit" '^[0-9]+$' \
		&& valid "$said" "$said_re" || { echo "remote: a malformed shot line"; exit 2; }
	[ "${1:-}" = -- ] && shift
	[ -f "$HOME/shots/$name/in/run.sh" ] || { echo "remote: no picture run laid in ~/shots/$name"; exit 2; }
else
	treesha="$4"; limit="$5"; said="$6"; job="$7"
	shift 7
	valid "$tree" '^[A-Za-z0-9][A-Za-z0-9_.-]*$' && valid "$sha" '^[0-9a-f]{40}$' && valid "$treesha" '^[0-9a-f]{40}$' \
		&& valid "$limit" '^[0-9]+$' && valid "$job" '^[A-Za-z0-9_.-]+\.tar$' \
		&& valid "$said" "$said_re" || { echo "remote: a malformed job line"; exit 2; }
	# "shot" is the picture runs' ledger name (their count and .pids/shot-<slot>): never a tree's.
	[ "$tree" != shot ] || { echo "remote: the tree name shot is the picture runs' own"; exit 2; }
fi
scenes=0; serial=""
case "$verb" in
scene)
	for arg in "$@"; do
		case "$arg" in
		--serial) serial=1 ;;
		net_test.tscn|*/net_test.tscn) echo "remote: $arg: net_test is no scene"; exit 2 ;;
		*) valid "$arg" '^tests/[A-Za-z0-9_]+\.tscn$' || { echo "remote: $arg: not --serial or tests/x_test.tscn"; exit 2; }
			scenes=$(( scenes + 1 )) ;;
		esac
	done
	[ "$scenes" -gt 0 ] || { echo "remote: no scene named"; exit 2; }
	;;
load_check)
	# TASK 29: scripts of the checkout alone, by their res:// path, never out of it.
	for arg in "$@"; do
		case "$arg" in *..*) echo "remote: $arg: a path out of the checkout"; exit 2 ;; esac
		valid "$arg" '^res://[A-Za-z0-9_./-]+\.gd$' || { echo "remote: $arg: not res://x.gd"; exit 2; }
		scenes=$(( scenes + 1 ))
	done
	[ "$scenes" -gt 0 ] || { echo "remote: no script named"; exit 2; }
	;;
import)
	[ "$#" -eq 0 ] || { echo "remote: import takes no argument"; exit 2; }
	scenes=1
	;;
shot) scenes=1 ;;
esac
# The test's figures (its saturn is a folder on the PC); a real job sends "-".
quiet_now=""; test_mem=""; wait_most=900; [ "$verb" = shot ] && wait_most="$SHOT_WAIT_S"; jobs_cap_kb=$(( JOBS_CAP_GB * 1048576 )); shots_cap_kb=$(( SHOTS_CAP_GB * 1048576 ))
for each in $(printf '%s' "$said" | tr ';' ' '); do
	case "$each" in
	mem=*) test_mem="${each#mem=}" ;;
	wait=*) wait_most="${each#wait=}" ;;
	cap=*) jobs_cap_kb="${each#cap=}" ;;
	floor=*) DISK_FLOOR_GB="${each#floor=}" ;;
	shots=*) shots_cap_kb="${each#shots=}" ;;
	quietnow=*) quiet_now="${each#quietnow=}" ;;
	clear=*) CLEAR_DAYS="${each#clear=}" ;;
	clearmost=*) CLEAR_MOST="${each#clearmost=}" ;;
	esac
done
at_once=$scenes
# A load_check or an import is one Godot.
[ -n "$serial" ] || [ "$verb" != scene ] && at_once=1
[ "$at_once" -gt 3 ] && at_once=3
estimate="$(awk -v n="$at_once" -v g="$GODOT_GB" 'BEGIN { printf "%.1f", n * g }')"
W="$J/j-$tree"
# A picture run: its own estimate, its ledger name "shot" (the tree that asked kept for its lines),
# and what a killed one left looked for in ~/shots.
who="$tree"
if [ "$verb" = shot ]; then estimate="$SHOT_GB"; tree=shot; W="$HOME/shots"; fi
mkdir -p "$LEDGER" "$J/.in" "$J/.data"
# (A picture run sends no tar: a name that is never there.)
IN="$J/.in/${job:-shot-$$.none}"
# A job's tar left by a run that never reached it (its connection lost before its turn).
find "$J/.in" -maxdepth 1 -name '*.tar' -mmin +120 -delete 2>/dev/null
find "$J/.out" -maxdepth 1 -name '*.tar' -mmin +120 -delete 2>/dev/null
here() { rm -f "$IN"; echo "here: $1"; exit 7; }

# A process's session and start (clock ticks after boot), from /proc/<pid>/stat: the fields
# after its name's ")", the 4th and the 20th (stat's 6th and 22nd). Linux's and Cygwin's alike.
sid_start() { s="$(cat "/proc/$1/stat" 2>/dev/null)" || return 1; s="${s##*) }"; set -- $s; [ "$#" -ge 20 ] && printf '%s %s' "$4" "${20}"; }
# This shell leads its own session (sshd starts it so): what it started is stopped by
# session, never by name (878 amended (2)).
sid="$(ps -o sid= -p $$ 2>/dev/null | tr -d ' ')"
# The same session and this shell's start as /proc reads them, for the job's pid file.
job_sid=""; job_start=""
read -r job_sid job_start <<<"$(sid_start $$)"
end_session() { [ -n "$sid" ] && pkill -TERM -s "$sid" 2>/dev/null; }
ticket="$LEDGER/$(date +%s%N)-$tree-$$"
give_back() { [ -e "$ticket" ] && rm -f "$ticket" && echo "remote: $tree's job left the ledger ($1)" >&2; rm -f "$IN"; }
watcher=""
stop_watcher() {
	[ -n "$watcher" ] || return 0
	pkill -P "$watcher" 2>/dev/null; kill "$watcher" 2>/dev/null
	watcher=""
}
# A blank line to stderr every ten seconds; when it can't be written the job's ticket is
# given back, its tar removed and its session ended (878 amended (2), as a landing's).
watch_connection() {
	( trap '' PIPE; while sleep 10; do echo >&2 || { give_back "the connection was lost"; end_session; sleep 3; [ -n "$sid" ] && pkill -KILL -s "$sid"; exit; }; done ) >/dev/null &
	watcher=$!
}
trap 'trap - TERM HUP INT; give_back "stopped"; end_session' HUP TERM INT
trap 'stop_watcher; rm -f "$ticket"' EXIT
# What a job started, and only that (the coordinator's row (b) on G1's switch-on): each job
# writes ~/jobs/.pids/<tree> before it starts anything, "<session> <its session leader's start>
# <its own start>", and removes it when it ends. A file still there at the next job of the tree
# is a job that died without its end (a KILL, saturn's restart): stopped then are the processes
# in that session, started at or after that job, and standing in its checkout; never by name or
# pattern, never a process of another session (a person's shell in ~/jobs/j-<tree> is its own
# ssh session's) nor one older than the job. A session whose number has since been given to a
# new leader (its start not the one written) is left whole.
PIDS="$J/.pids"
## A job's pid file: its tree's; a picture run's its slot's (shot-10, shot-11: TASK 109 C), so one
## picture run never reads another's live file as a dead run's.
pidname="$tree"
stop_leftovers() {
	file="$PIDS/$pidname"
	[ -f "$file" ] || return 0
	osid=""; olead=""; ostart=""
	read -r osid olead ostart <"$file" 2>/dev/null
	rm -f "$file"
	case "$osid$olead$ostart" in ''|*[!0-9]*) echo "remote: $tree's earlier pid file unreadable: nothing stopped"; return 0 ;; esac
	if [ -e "/proc/$osid" ]; then
		read -r _ lead <<<"$(sid_start "$osid")"
		[ "$lead" = "$olead" ] || { echo "remote: session $osid is a new one since $tree's earlier job: nothing stopped"; return 0; }
	fi
	left=""
	for p in /proc/[0-9]*; do
		pid="${p#/proc/}"
		[ "$pid" = "$$" ] && continue
		read -r psid pstart <<<"$(sid_start "$pid")"
		[ "$psid" = "$osid" ] && [ -n "$pstart" ] && [ "$pstart" -ge "$ostart" ] || continue
		c="$(readlink "$p/cwd" 2>/dev/null)" || continue
		case "$c" in "$W"|"$W"/*) left="$left $pid" ;; esac
	done
	[ -n "$left" ] || return 0
	echo "remote: stopping what $tree's earlier job (session $osid) left in $W:$left"
	kill -TERM $left 2>/dev/null; sleep 3; kill -KILL $left 2>/dev/null
	return 0
}

# The ledger: a ticket a job, "<state> <GB> <since>", named by its arrival (first come)
# and its shell's pid; a ticket whose shell is gone is dropped.
lock_ledger() {
	tries=0
	until mkdir "$LEDGER.lock" 2>/dev/null; do
		tries=$(( tries + 1 ))
		if [ "$tries" -ge 100 ]; then
			rm -rf "$LEDGER.lock"  # 20 s: its holder died inside (it holds it for milliseconds)
			tries=0
		fi
		sleep 0.2
	done
}
unlock_ledger() { rmdir "$LEDGER.lock" 2>/dev/null; }
# The job folders no job has used in CLEAR_DAYS days (978 amended (8)): picked and moved aside under
# the ledger's lock (a rename: a tree's job that arrives after it makes its folder again), then
# removed, each listed here and in ~/jobs/.clears.log. A folder's own time is its last job's (each
# job touches it). The folder goes by git worktree remove, its registration in ~/psykinetic with it.
clear_unused() {
	picked=""; n=0
	lock_ledger
	live=" "
	for each in $(ls "$LEDGER" 2>/dev/null); do
		rest="${each#*-}"
		kill -0 "${each##*-}" 2>/dev/null && live="$live${rest%-*} "
	done
	for d in $(find "$J" -mindepth 1 -maxdepth 1 -type d -name 'j-*' -mtime +"$CLEAR_DAYS" -printf '%T@ %f\n' 2>/dev/null | sort -n | cut -d' ' -f2); do
		[ "$n" -lt "$CLEAR_MOST" ] || break
		t="${d#j-}"
		{ [ "$t" = "$who" ] || [ "$t" = "$tree" ] || [ -e "$PIDS/$t" ]; } && continue
		case "$live" in *" $t "*) continue ;; esac
		days=$(( ( $(date +%s) - $(stat -c %Y "$J/$d") ) / 86400 ))
		mkdir -p "$J/.clearing"
		aside="$J/.clearing/$d.$$"
		git -C "$REPO" worktree move "$J/$d" "$aside" 2>/dev/null || mv "$J/$d" "$aside" 2>/dev/null \
			|| { echo "remote: ~/jobs/$d not cleared (it would not move aside)"; continue; }
		[ -d "$J/.data/$t" ] && mv "$J/.data/$t" "$aside.data" 2>/dev/null
		picked="$picked $d:$days"; n=$(( n + 1 ))
	done
	unlock_ledger
	for each in $picked; do
		d="${each%%:*}"; aside="$J/.clearing/$d.$$"
		mb=$(( $(du -sk "$aside" 2>/dev/null | cut -f1) / 1024 ))
		git -C "$REPO" worktree remove --force "$aside" 2>/dev/null; rm -rf "$aside" "$aside.data"
		line="cleared ~/jobs/$d: no job in ${each#*:} days, $mb MB"
		echo "remote: $line"
		echo "$(date '+%F %T') $line (at $who's $verb)" >>"$J/.clears.log"
	done
	return 0
}
clear_unused

# Saturn's disk: never under 40 GB free, and ~/jobs never over its cap (nothing here is
# cleared by hand: a raise is perf's, on the coordinator's word).
free_kb="$(df -Pk "$HOME" | awk 'NR == 2 { print $4 }')"
[ "${free_kb:-0}" -ge $(( DISK_FLOOR_GB * 1048576 )) ] || here "saturn's disk has $(( ${free_kb:-0} / 1048576 )) GB free, under $DISK_FLOOR_GB"
used_kb="$(du -sk "$J" 2>/dev/null | cut -f1)"
[ "${used_kb:-0}" -le "$jobs_cap_kb" ] || here "~/jobs holds $(( ${used_kb:-0} / 1024 )) MB, over its cap of $(( jobs_cap_kb / 1024 )) MB"
if [ "$verb" = shot ]; then
	shots_kb="$(du -sk "$HOME/shots" 2>/dev/null | cut -f1)"
	[ "${shots_kb:-0}" -le "$shots_cap_kb" ] || here "~/shots holds $(( ${shots_kb:-0} / 1024 )) MB, over its cap of $(( shots_cap_kb / 1024 )) MB"
fi

available_gb() {
	if [ -n "$test_mem" ]; then echo "$test_mem"; return; fi
	awk '/^MemAvailable:/ { printf "%.1f", $2 / 1048576 }' /proc/meminfo
}
# Admits this job (its ticket to "run") or prints why it waits.
admit() {
	lock_ledger
	first=""; running=0; shots=0; owed=0; same=""; used=" "; shot_used=" "; now=$(date +%s); waiting=""; check_runs=""
	for each in $(ls "$LEDGER" 2>/dev/null | sort); do
		pid="${each##*-}"
		if ! kill -0 "$pid" 2>/dev/null; then rm -f "$LEDGER/$each"; continue; fi
		read -r state gb since slot what <"$LEDGER/$each" 2>/dev/null || continue
		rest="${each#*-}"
		if [ "$state" = run ]; then
			# A load check runs outside the two at once and holds neither of their slots (TASK 109 3a);
			# a picture run is counted with the picture runs, its slot among theirs (TASK 109 C).
			if [ "$what" = load_check ]; then check_runs=1
			elif [ "${rest%-*}" = shot ]; then shots=$(( shots + 1 )); shot_used="$shot_used${slot:-} "
			else running=$(( running + 1 )); used="$used${slot:-} "; fi
			[ "${rest%-*}" = "$tree" ] && [ "$tree" != shot ] && same=1
			[ $(( now - since )) -lt 60 ] && owed="$(awk -v a="$owed" -v b="$gb" 'BEGIN { print a + b }')"
		else
			waiting="$waiting $each:$what"
		fi
	done
	# First come; but a picture run waiting while SHOTS_AT_ONCE picture runs run cannot start whatever
	# else stands, so the jobs behind it pass it and it keeps its place (TASK 109 A: three scenes
	# sat behind a waiting picture run, 12-20, a slot and 23 GB free). Load checks (seconds of
	# work) keep a line of their own, first come among them, outside the two at once (TASK 109 3a):
	# a load check waits only on load checks ahead, and no other job waits on one.
	for each in $waiting; do
		it="${each%:*}"; rest="${it#*-}"
		if [ "$LEDGER/$it" != "$ticket" ]; then
			if [ "$verb" = load_check ]; then
				[ "${each##*:}" = load_check ] || continue
			else
				[ "${each##*:}" = load_check ] && continue
				[ "$shots" -ge "$SHOTS_AT_ONCE" ] && [ "${rest%-*}" = shot ] && continue
			fi
		fi
		first="$it"
		break
	done
	why=""
	if [ -d "$HOME/land/.busy" ]; then
		why="it yields to a landing, which holds saturn's slot ($(cat "$HOME/land/.busy/holder" 2>/dev/null))"
	elif [ "$LEDGER/$first" != "$ticket" ]; then
		rest="${first#*-}"
		why="behind ${rest%-*}'s job"
	elif [ -n "$same" ]; then
		why="$tree's own other job runs"
	elif [ "$verb" = load_check ] && [ -n "$check_runs" ]; then
		why="a load check runs, one at a time"
	elif [ "$verb" = shot ] && [ "$shots" -ge "$SHOTS_AT_ONCE" ]; then
		why="$shots picture runs run, $SHOTS_AT_ONCE at most"
	elif [ "$verb" != load_check ] && [ "$verb" != shot ] && [ "$running" -ge "$MOST_AT_ONCE" ]; then
		why="$running jobs run, $MOST_AT_ONCE at most"
	elif [ "$verb" != load_check ] && [ $(( running + shots )) -ge "$ALL_AT_ONCE" ]; then
		why="$(( running + shots )) jobs run with the picture runs, $ALL_AT_ONCE at most"
	else
		free="$(available_gb)"
		if ! awk -v f="$free" -v o="$owed" -v e="$estimate" -v m="$MARGIN_GB" 'BEGIN { exit !(f - o >= e + m) }'; then
			why="$free GB free less $owed owed is under $estimate + $MARGIN_GB"
		fi
	fi
	if [ -z "$why" ]; then
		# Its ledger slot, the lowest no running job holds: its test ports' offset.
		# A load check's is MOST_AT_ONCE, a slot of its own: it opens no test port (it ends before them).
		# A picture run's is SHOT_SLOT_BASE and up, among the picture runs' own (TASK 109 C).
		slot=0
		[ "$verb" = load_check ] && slot="$MOST_AT_ONCE"
		while [ "$slot" -lt "$MOST_AT_ONCE" ] && case "$used" in *" $slot "*) true ;; *) false ;; esac; do slot=$(( slot + 1 )); done
		if [ "$verb" = shot ]; then
			slot="$SHOT_SLOT_BASE"
			while case "$shot_used" in *" $slot "*) true ;; *) false ;; esac; do slot=$(( slot + 1 )); done
		fi
		echo "run $estimate $now $slot $verb" >"$ticket"
		unlock_ledger
		return 0
	fi
	unlock_ledger
	echo "$why"
	return 1
}
# Saturn's quiet window (394 amended (73); QUIET_WINDOW from the sender's gate): its line, or exit 1
# outside it. The test's clock is its own (quietnow=HHMM).
quiet_line() {
	[ -n "${QUIET_WINDOW:-}" ] || return 1
	set -- $QUIET_WINDOW
	[ "$#" = 2 ] || return 1
	local s=$(( 10#${1:0:2} * 60 + 10#${1:2:2} )) e=$(( 10#${2:0:2} * 60 + 10#${2:2:2} )) at="${quiet_now:-$(date +%H%M)}"
	local n=$(( 10#${at:0:2} * 60 + 10#${at:2:2} ))
	if [ "$s" -le "$e" ]; then [ "$n" -ge "$s" ] && [ "$n" -lt "$e" ] || return 1
	else [ "$n" -ge "$s" ] || [ "$n" -lt "$e" ] || return 1; fi
	echo "saturn's quiet window ${1:0:2}:${1:2:2}-${2:0:2}:${2:2:2} (heavy_job.py SATURN_QUIET; Jeff's UPS, 12-21): not a fault"
}
echo "wait $estimate 0 - $verb" >"$ticket"
watch_connection
waited=0; said_why=""
while :; do
	# A ticket given back (a TERM, a lost connection: give_back) is a job that no longer waits.
	[ -e "$ticket" ] || exit 1
	# Inside the window nothing starts: a picture run is refused and a load check runs here at once; a
	# scene or an import waits to its end, its wait not counted against its limit.
	if quiet="$(quiet_line)"; then
		case "$verb" in
		shot) here "$quiet; a picture run never starts there: resend after it" ;;
		load_check) here "$quiet; a load check runs here" ;;
		esac
		[ "$quiet" = "$said_why" ] || { echo "remote: $tree's job waits: $quiet; on at its end"; said_why="$quiet"; }
		sleep 5; continue
	fi
	why="$(admit)" && break
	# Said when the reason changes, and again every five minutes it stands (never a silent wait).
	if [ "$why" != "$said_why" ]; then
		echo "remote: $tree's job waits: $why"; said_why="$why"
	elif [ "$waited" -gt 0 ] && [ $(( waited % 300 )) -eq 0 ]; then
		echo "remote: $tree's job still waits ($(( waited / 60 )) min of $(( wait_most / 60 ))): $why"
	fi
	[ "$waited" -ge "$wait_most" ] && here "saturn's queue waited out ($(( waited / 60 )) min; last: $why)"
	sleep 5; waited=$(( waited + 5 ))
done
[ "$waited" -gt 0 ] && echo "remote: $tree's job admitted after ${waited}s"
read -r _ _ _ slot _ <"$ticket"
t0=$(date +%s)
own_pids() {
	if [ -n "$job_sid" ] && [ -n "$job_start" ]; then
		read -r _ lead_start <<<"$(sid_start "$job_sid")"
		echo "$job_sid ${lead_start:-0} $job_start" >"$PIDS/$pidname" && pids_mine=1
	fi
}
if [ "$verb" = shot ]; then
	# TASK 70: the picture run, in this job's own session (a lost connection's end stops it whole, its
	# Godots with it; what a killed one left in ~/shots is stopped by the next, as a scene's), its
	# ticket held to its end. Its exit is its own (6: void; 7: a landing waited out before a start).
	pids_mine=""
	pidname="shot-$slot"
	trap 'stop_watcher; rm -f "$ticket"; [ -n "$pids_mine" ] && rm -f "$PIDS/$pidname"' EXIT
	mkdir -p "$PIDS"
	stop_leftovers
	own_pids
	cd "$HOME/shots/$name" || exit 1
	echo "remote: $who's picture run $name holds the ledger's slot $slot"
	# Another picture run on :99 at its start: its watch is off (x11grab records the whole screen).
	beside=""
	for each in $(ls "$LEDGER" 2>/dev/null); do
		[ "$LEDGER/$each" = "$ticket" ] && continue
		case "$each" in *-shot-*) read -r st _ <"$LEDGER/$each" 2>/dev/null; [ "$st" = run ] && beside=1 ;; esac
	done
	PSYKINETIC_SHOT_BESIDE="$beside" PSYKINETIC_SHOT_TICKET="$ticket" timeout --kill-after=30 "$limit" bash in/run.sh "$@" </dev/null 2>&1
	code=$?
	stop_watcher
	exit "$code"
fi

# HEAD's commits (a ref a tree, as refs/land/<tree> is a landing's), then HEAD checked out.
[ -f "$IN" ] || { echo "remote: the job's tar is gone"; exit 1; }
work="$(mktemp -d "$J/.job.XXXXXX")" || exit 1
# Its pid file is removed at its end only once it has written its own (the coordinator's mend):
# a job that ends before that (its tar, its bundle, a sha saturn lacks) leaves an earlier dead
# job's file for the next job to act on.
pids_mine=""
trap 'stop_watcher; rm -f "$ticket"; [ -n "$pids_mine" ] && rm -f "$PIDS/$tree"; rm -rf "$work"' EXIT
tar -xf "$IN" -C "$work" && rm -f "$IN" || { echo "remote: the job's tar did not unpack"; exit 1; }
if [ -f "$work/head.bundle" ]; then
	git -C "$REPO" fetch -q --force "$work/head.bundle" "HEAD:refs/jobs/$tree" || { echo "remote: the bundle did not fetch"; exit 1; }
fi
git -C "$REPO" cat-file -e "$sha^{commit}" 2>/dev/null || { echo "remote: saturn does not have $sha"; exit 1; }
mkdir -p "$PIDS"
stop_leftovers
own_pids
if [ -e "$W/.git" ]; then
	git -C "$W" checkout -q --force --detach "$sha" && git -C "$W" clean -fdq || { echo "remote: could not check out $sha in $W"; exit 1; }
else
	git -C "$REPO" worktree add -q --force --detach "$W" "$sha" || { echo "remote: could not make $W"; exit 1; }
fi
cd "$W" || exit 1
# Its last job, for clear_unused (978 amended (8)).
touch "$W"
[ "$(git rev-parse HEAD)" = "$sha" ] || { echo "remote: $W is at $(git rev-parse HEAD), not $sha"; exit 1; }

# The files over HEAD, laid on, and the tree they make checked against the snapshot's, in
# a private object folder (the store its alternate), so none of them enters the store.
[ -f "$work/overlay.tar" ] && { tar -xf "$work/overlay.tar" -C "$W" || { echo "remote: the overlay did not unpack"; exit 1; }; }
[ -s "$work/deleted" ] && xargs -0 rm -f -- <"$work/deleted"
rm -f override.cfg
priv="$work/verify"
mkdir -p "$priv/objects"
cp "$(git rev-parse --path-format=absolute --git-path index)" "$priv/index"
pg() { GIT_INDEX_FILE="$priv/index" GIT_OBJECT_DIRECTORY="$priv/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$(git -C "$REPO" rev-parse --path-format=absolute --git-common-dir)/objects" git -c gc.auto=0 -c maintenance.auto=false "$@"; }
pg add -A . && pg rm -q --cached --ignore-unmatch -- override.cfg >/dev/null
got="$(pg write-tree)"
if [ "$got" != "$treesha" ]; then
	git checkout -q --force --detach "$sha"; git clean -fdq
	here "saturn's checkout made tree $got, not the snapshot's $treesha (tell perf)"
fi
# The import's key: the assets and .uid files by content, the scripts and scenes by path,
# and every class_name line. The checkout is imported on first use (twice, judged on the
# second, as a landing's), when the key changes, and when the overlay carries an asset (its
# .import is made here and cleared by the next checkout). Each counts inside the limit.
key="$( { pg ls-files -s | awk -F '\t' -v a="$ASSETS" '$2 ~ a { print } $2 ~ /\.(gd|tscn|tres)$/ { print $2 }'
	pg ls-files -z -- '*.gd' | xargs -0 grep -h '^class_name ' 2>/dev/null | sort; } | md5sum | cut -c1-32)"
[ "$verb" = import ] || rm -rf "$priv"
mkdir -p .godot build/logs
passes=0; why=""
if [ ! -f .godot/global_script_class_cache.cfg ]; then
	passes=2; why="first use"
elif [ "$(cat .godot/jobs_import_key 2>/dev/null)" != "$key" ]; then
	passes=1; why="a class_name, script, scene or asset changed"
elif [ -f "$work/overlay.tar" ] && tar -tf "$work/overlay.tar" | grep -qiE "$ASSETS"; then
	passes=1; why="the overlay carries an asset"
elif [ "$verb" = import ]; then
	passes=1; why="asked"
fi
pass=0
while [ "$pass" -lt "$passes" ]; do
	pass=$(( pass + 1 ))
	timeout 300 "$G" --headless --audio-driver Dummy --path . --import >"build/logs/jobs_import$pass.log" 2>&1 </dev/null
	code=$?
done
if [ "$passes" -gt 0 ]; then
	if [ "$code" -ne 0 ] || { [ "$verb" != import ] && grep -q "SCRIPT ERROR" "build/logs/jobs_import$passes.log"; }; then
		grep -E "SCRIPT ERROR|^ERROR" -A3 "build/logs/jobs_import$passes.log" | head -40
		echo "REMOTE $verb: FAIL tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s (the import, exit $code)"
		exit 1
	fi
	if [ "$verb" = import ] && grep -q "SCRIPT ERROR" "build/logs/jobs_import$passes.log"; then
		echo "remote: the import's script errors, as an import here shows them:"
		grep -E "SCRIPT ERROR" -A3 "build/logs/jobs_import$passes.log" | head -40
	fi
	echo "$key" >.godot/jobs_import_key
	echo "remote: imported ($why, $passes pass$([ "$passes" -gt 1 ] && echo es), $(( $(date +%s) - t0 ))s)"
fi
if [ "$verb" = import ]; then
	# TASK 29, the coordinator's term (4): what the import added or changed over the snapshot.
	# Only *.import and *.uid files go back (the PC lists them before it writes any); anything
	# else it made or changed is named here and never sent.
	pg add -A . && pg rm -q --cached --ignore-unmatch -- override.cfg >/dev/null
	mkdir -p "$J/.out"
	: >"$work/back"; backs=0
	while IFS= read -r -d '' status && IFS= read -r -d '' path; do
		case "$status:$path" in
		[AM]:*.import|[AM]:*.uid) printf '%s\0' "$path" >>"$work/back"; backs=$(( backs + 1 )) ;;
		*) echo "remote: the import also made $status $path: never sent back" ;;
		esac
	done < <(pg diff --cached --name-status -z --no-renames "$treesha")
	rm -rf "$priv"
	if [ "$backs" -gt 0 ]; then
		tar -cf "$J/.out/$job" --null -T "$work/back" || { echo "REMOTE import: FAIL tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s (its files did not pack)"; exit 1; }
	fi
	stop_watcher
	echo "REMOTE import: PASS tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s back=$backs"
	exit 0
fi
if [ "$verb" = load_check ]; then
	# TASK 29: tools/load_check.gd on the named scripts, as tools/load_check.sh runs it here,
	# its own user:// and the game's mind at nothing; its lines and verdict to the PC.
	export XDG_DATA_HOME="$J/.data/$tree" PSYKINETIC_LLM_URL="http://127.0.0.1:9/api/chat"
	rm -rf "$XDG_DATA_HOME"; mkdir -p "$XDG_DATA_HOME"
	left=$(( limit - ($(date +%s) - t0) ))
	[ "$left" -gt 240 ] && left=240
	if [ "$left" -lt 30 ]; then
		echo "REMOTE load_check: FAIL tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s (under 30 s of its limit left after the import)"
		exit 1
	fi
	lc="$work/load_check.log"
	timeout --kill-after=10 "$left" "$G" --headless --audio-driver Dummy --path . --log-file "$lc" \
		--script res://tools/load_check.gd -- "$@" </dev/null >/dev/null 2>&1
	code=$?
	grep -aE "^LOAD |^SCRIPT ERROR|^ERROR: Failed to load script|^   at: " "$lc" 2>/dev/null
	verdict="$(grep -a "^LOAD_CHECK: " "$lc" 2>/dev/null | tail -1)"
	[ -n "$verdict" ] && echo "$verdict"
	stop_watcher
	case "$code:$verdict" in
	"0:LOAD_CHECK: PASS"*) echo "REMOTE load_check: PASS tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s"; exit 0 ;;
	esac
	echo "REMOTE load_check: FAIL tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s$([ -n "$verdict" ] || echo " (Godot gave no verdict, exit $code)")"
	exit 1
fi
# Its test ports (the coordinator's correction 2): j-<tree> is unlisted, so its own offset
# would be the md5 one in UNLISTED_COUNT, which two jobs, or a job and a landing under an
# unlisted name, can share. Each running job takes an offset of its ledger slot instead,
# a multiple of STEP above both the listed offsets and the hashed range (test_ports.gd's).
ports_const() { awk -v n="$1" '$1 == "const" && $2 == n { print $4; exit }' tests/test_ports.gd 2>/dev/null; }
step="$(ports_const STEP)"; unlisted_base="$(ports_const UNLISTED_BASE)"; unlisted_count="$(ports_const UNLISTED_COUNT)"
for each in "$step" "$unlisted_base" "$unlisted_count" "$slot"; do
	case "$each" in
	''|*[!0-9]*) here "no ports: tests/test_ports.gd gives no STEP, UNLISTED_BASE or UNLISTED_COUNT, or no slot (tell perf)" ;;
	esac
done
port_base=$(( unlisted_base + step * unlisted_count ))
listed_top="$(awk '!/^#/ && NF == 2 && $2 ~ /^[0-9]+$/ { if ($2 + 0 > m) m = $2 + 0 } END { print m + 0 }' tests/port_offsets.txt 2>/dev/null)"
[ "${listed_top:-0}" -ge "$port_base" ] && port_base=$(( listed_top + step ))
export PSYKINETIC_TEST_PORT_OFFSET=$(( port_base + step * slot ))
echo "remote: test ports at offset $PSYKINETIC_TEST_PORT_OFFSET (slot $slot)"
# A scene's cap is twice its last run (90 amended (1)): a fresh checkout takes the newest
# times there are, a landing's or a job's (90 amended (2)).
if [ ! -f .godot/test_durations.txt ]; then
	newest="$(ls -t "$HOME"/land/*/.godot/test_durations.txt "$J"/j-*/.godot/test_durations.txt 2>/dev/null | head -1)"
	[ -n "$newest" ] && cp "$newest" .godot/test_durations.txt
fi

# Its own user:// (Godot's on Linux is $XDG_DATA_HOME's), fresh; the game's mind at nothing.
export XDG_DATA_HOME="$J/.data/$tree"
rm -rf "$XDG_DATA_HOME"; mkdir -p "$XDG_DATA_HOME"
export GODOT_PATH="$G" HEAVY_JOB_INSIDE=1 PSYKINETIC_TEST_JOBS="$at_once" PSYKINETIC_LLM_URL="http://127.0.0.1:9/api/chat"
unset PSYKINETIC_LLM_MODEL PSYKINETIC_VOICE_URL PSYKINETIC_VOICE_MODEL
left=$(( limit - ($(date +%s) - t0) ))
if [ "$left" -lt 60 ]; then
	echo "REMOTE scene: FAIL tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s (under a minute of its limit left after the import)"
	exit 1
fi
nice -n 10 timeout --kill-after=10 "$left" bash tests/run.sh "$@" </dev/null 2>&1
code=$?
# The run's own exit is 0 or 1 (the coordinator's correction 4): a scene's own 7 or 8 must
# never read on the PC as "run it here", where a pass would hide this fail.
[ "$code" -eq 0 ] || code=1
stop_watcher
echo "REMOTE scene: $([ "$code" -eq 0 ] && echo PASS || echo FAIL) tree=$treesha sha=$sha $(( $(date +%s) - t0 ))s"
exit "$code"
REMOTE
}

# The snapshot (978; the coordinator's corrections 1 and 2) into folder [param 1]: "tree"
# (the tree of this checkout as `git add -A` sees it, override.cfg left out), "overlay.tar"
# (every file that differs from HEAD's, LF as a checkout there has it), "deleted" (the paths
# HEAD has and the checkout not, NUL between) and "count". Its objects are written to
# [param 1]/objects, never to the shared store (its alternate). Every file sent passes 828's
# name and contents filter (remote_shot.sh's --with), tracked or not; a refused one sends
# nothing. Returns HERE_CODE with the line saying why.
snapshot() {
	out="$1"
	mkdir -p "$out/objects" || return 1
	store="$(git rev-parse --path-format=absolute --git-common-dir)/objects"
	cp "$(git rev-parse --path-format=absolute --git-path index)" "$out/index" || return 1
	g() { GIT_INDEX_FILE="$out/index" GIT_OBJECT_DIRECTORY="$out/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$store" git -c gc.auto=0 -c maintenance.auto=false "$@"; }
	g add -A . 2>"$out/add.log" || { cat "$out/add.log"; echo "here: the snapshot's add failed"; return "$HERE_CODE"; }
	g rm -q --cached --ignore-unmatch -- override.cfg >/dev/null || return 1
	g write-tree >"$out/tree" || { echo "here: the snapshot's tree was not written"; return "$HERE_CODE"; }
	: >"$out/deleted"; : >"$out/sent"
	count=0
	g diff --cached --raw --no-abbrev -z --no-renames HEAD >"$out/raw" || return 1
	while IFS= read -r -d '' meta && IFS= read -r -d '' path; do
		read -r _ mode _ blob status <<<"$meta"
		case "$status" in
		D) printf '%s\0' "$path" >>"$out/deleted"; continue ;;
		esac
		case "$mode" in
		100644|100755) ;;
		*) echo "here: $path is a link or a submodule (mode $mode): never sent"; return "$HERE_CODE" ;;
		esac
		# Never a token or a credential, nor anything off the box (828): by name, then by what it holds.
		case "$(basename "$path" | tr 'A-Z' 'a-z')" in
		.env*|*.env|*.key|*.pem|*.pfx|*.p12|id_*|*token*|*secret*|*credential*|*password*|*freesound*|override.cfg|project.godot|world.json|mind.log|*.jsonl)
			echo "here: $path is refused by name (a credential, a token, project.godot or the box's: never sent)"; return "$HERE_CODE" ;;
		esac
		# A file HEAD has: only the lines the snapshot adds over HEAD's (saturn has the rest
		# already; main.gd, net.gd and some forty more hold such a word in HEAD); a file HEAD
		# has not: the whole of it (the coordinator's correction 1 on 978).
		if [ "$status" = A ]; then
			holds="$(grep -aiE "$TOKEN_RE" -- "$path" | head -1)"
		else
			holds="$(g diff --cached -a -U0 --no-color --no-ext-diff --no-textconv HEAD -- "$path" \
				| awk '/^@@/ { body = 1; next } body && /^\+/ { print substr($0, 2) }' | grep -aiE "$TOKEN_RE" | head -1)"
		fi
		if [ -n "$holds" ]; then
			echo "here: $path is refused (it holds what reads as a key or a token$([ "$status" = A ] || echo ", in a line it adds over HEAD"))"; return "$HERE_CODE"
		fi
		printf '%s %s\t%s\0' "$mode" "$blob" "$path" >>"$out/sent"
		count=$(( count + 1 ))
	done <"$out/raw"
	echo "$count" >"$out/count"
	if [ -s "$out/sent" ]; then
		# The overlay's files alone, in a tree of their own (no list of paths on a line).
		GIT_INDEX_FILE="$out/overlay.index" GIT_OBJECT_DIRECTORY="$out/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$store" \
			git update-index -z --index-info <"$out/sent" || return 1
		overlay="$(GIT_INDEX_FILE="$out/overlay.index" GIT_OBJECT_DIRECTORY="$out/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$store" git write-tree)" || return 1
		g -c core.autocrlf=false archive --format=tar -o "$out/overlay.tar" "$overlay" || return 1
		size_kb=$(( ($(stat -c %s "$out/overlay.tar") + 1023) / 1024 ))
		if [ "$size_kb" -gt "$CAP_KB" ]; then
			echo "here: the snapshot is $size_kb KB beyond HEAD, over its cap of $CAP_KB KB"; return "$HERE_CODE"
		fi
	fi
	return 0
}

scene_args=()
check_scene_args() {
	[ "$#" -gt 0 ] || { echo "remote_jobs: scene -- <tests/x_test.tscn | --serial>..."; return 2; }
	named=0
	for arg in "$@"; do
		case "$arg" in
		--serial) ;;
		net_test.tscn|*/net_test.tscn) echo "remote_jobs: $arg: net_test runs alone as the net kind, never as a scene"; return 2 ;;
		*) printf '%s' "$arg" | grep -qE '^tests/[A-Za-z0-9_]+\.tscn$' || { echo "remote_jobs: $arg: not --serial or tests/x_test.tscn"; return 2; }
			[ -f "$arg" ] || { echo "remote_jobs: no scene $arg"; return 2; }
			named=$(( named + 1 )) ;;
		esac
	done
	[ "$named" -gt 0 ] || { echo "remote_jobs: no scene named"; return 2; }
}
check_load_check_args() {
	[ "$#" -gt 0 ] || { echo "remote_jobs: load_check -- <res://x.gd>..."; return 2; }
	for arg in "$@"; do
		case "$arg" in *..*) echo "remote_jobs: $arg: a path out of the checkout"; return 2 ;; esac
		printf '%s' "$arg" | grep -qE '^res://[A-Za-z0-9_./-]+\.gd$' || { echo "remote_jobs: $arg: not res://x.gd"; return 2; }
		[ -f "${arg#res://}" ] || { echo "remote_jobs: no script ${arg#res://}"; return 2; }
	done
}

# An import job's files, written here (TASK 29, the coordinator's term (4)). Before anything is
# written every file is listed, adds or changes, and one whose copy here differs from HEAD's
# committed copy is named so; none is written that 828's name and contents filter refuses (then
# nothing is), that is not a *.import or *.uid, or that changed here since the snapshot (kept,
# named). A file the same as here but for its line ends is left as it is. After it, `git status`
# shows nothing but what it showed before and the files written, or the job fails saying what.
import_back() {
	back="$tmp/back"
	mkdir -p "$back"
	remote back "$tree" "$sha" "$job" >"$tmp/back.tar" 2>/dev/null || { echo "remote_jobs: the import's files did not come back"; return 1; }
	tar -xf "$tmp/back.tar" -C "$back" || { echo "remote_jobs: the import's files did not unpack"; return 1; }
	(cd "$back" && find . -type f -print0) >"$tmp/back.list"
	before="$(git status --porcelain -z --untracked-files=all --no-renames | tr '\0' '\n' | cut -c4- | sort)"
	plan=(); said=(); kept=0; same=0
	while IFS= read -r -d '' each; do
		each="${each#./}"
		case "$each" in
		*.import|*.uid) ;;
		*) echo "remote_jobs: $each came back and is no *.import or *.uid: nothing written"; return 1 ;;
		esac
		case "/$each/" in */../*) echo "remote_jobs: $each: a path out of the checkout: nothing written"; return 1 ;; esac
		case "$(basename "$each" | tr 'A-Z' 'a-z')" in
		.env*|*.env|*.key|*.pem|*.pfx|*.p12|id_*|*token*|*secret*|*credential*|*password*|*freesound*|override.cfg|project.godot|world.json|mind.log|*.jsonl)
			echo "remote_jobs: $each is refused by name: nothing written"; return 1 ;;
		esac
		if grep -aiqE "$TOKEN_RE" -- "$back/$each"; then
			echo "remote_jobs: $each is refused (it holds what reads as a key or a token): nothing written"; return 1
		fi
		# What the snapshot sent at that path (none: it had no file there) against what is here now.
		was="$(awk -v RS='\0' -F '\t' -v p="$each" '$2 == p { split($1, a, " "); print a[3]; exit }' "$tmp/snaptree")"
		now=""
		[ -f "$each" ] && now="$(git hash-object -- "$each")"
		if [ "$now" != "$was" ]; then
			said+=("  kept    $each (it changed here since the snapshot: not written)"); kept=$(( kept + 1 )); continue
		fi
		if [ -f "$each" ] && tr -d '\r' <"$each" | cmp -s - "$back/$each"; then
			same=$(( same + 1 )); continue
		fi
		note=""
		if [ -f "$each" ] && git ls-files --error-unmatch -- "$each" >/dev/null 2>&1 && ! git diff --quiet HEAD -- "$each"; then
			note=" (its copy here differs from HEAD's committed copy)"
		fi
		said+=("  $([ -f "$each" ] && echo "changes" || echo "adds   ") $each$note")
		plan+=("$each")
	done <"$tmp/back.list"
	echo "remote_jobs: the import writes ${#plan[@]} file(s) here$([ "$same" -gt 0 ] && echo ", $same the same but for line ends left as they are")$([ "$kept" -gt 0 ] && echo ", $kept kept")$([ ${#said[@]} -gt 0 ] && echo :)"
	[ ${#said[@]} -gt 0 ] && printf '%s\n' "${said[@]}"
	for each in "${plan[@]}"; do
		mkdir -p "$(dirname "$each")" && cp "$back/$each" "$each" || { echo "remote_jobs: $each was not written"; return 1; }
	done
	after="$(git status --porcelain -z --untracked-files=all --no-renames | tr '\0' '\n' | cut -c4- | sort)"
	more="$(comm -13 <(printf '%s\n' "$before" ${plan[@]+"${plan[@]}"} | sort -u) <(printf '%s\n' "$after"))"
	if [ -n "$more" ]; then
		echo "remote_jobs: git status shows more than the import's files:"; printf '%s\n' "$more" | sed 's/^/  /'
		return 1
	fi
	return 0
}

verb="${1:-}"
[ "$#" -gt 0 ] && shift
limit=1200
while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do
	case "$1" in
	--tree) tree="${2:-}"; shift 2 ;;
	--limit) limit="${2:-}"; shift 2 ;;
	*) [ "$verb" = snapshot ] && break; echo "remote_jobs: $1: no such option"; exit 2 ;;
	esac
done
[ "${1:-}" = "--" ] && shift
case "$tree" in
	*[!A-Za-z0-9_.-]*|[!A-Za-z0-9]*|"") echo "remote_jobs: a tree name of letters, digits, _ . - only, its first a letter or digit (got '$tree')"; exit 2 ;;
esac
case "$limit" in ''|*[!0-9]*) echo "remote_jobs: --limit takes seconds"; exit 2 ;; esac
# "shot" is the picture runs' ledger name (TASK 70): never a tree's for a scene, a load check or an import.
case "$verb" in scene|load_check|import) [ "$tree" != shot ] || { echo "remote_jobs: the tree name shot is the picture runs' own"; exit 2; } ;; esac
sha="$(git rev-parse HEAD)" || exit 1

case "$verb" in
available)
	remote available "$tree" "$sha" >/dev/null 2>&1 || exit "$NO_ANSWER_CODE"
	;;
snapshot)
	[ -n "${1:-}" ] || { echo "remote_jobs: snapshot <dir>"; exit 2; }
	snapshot "$1"
	;;
script)
	remote_script
	;;
shot)
	# TASK 70: tools/remote_shot_saturn.sh's picture run, laid in saturn's ~/shots/<name>/ already.
	name="${1:-}"
	printf '%s' "$name" | grep -qE '^[a-z0-9][a-z0-9_-]*$' || { echo "remote_jobs: shot -- <name> [<run args>...]"; exit 2; }
	shift
	# 394 amended (73): no picture run starts inside saturn's quiet window.
	if quiet="$(python -B "$(dirname "$0")/heavy_job.py" quiet "$tree" 2>/dev/null)"; then
		echo "here: $quiet; a picture run never starts there: resend after it"; exit "$HERE_CODE"
	fi
	# Saturn's stderr is only its ten-second line to this connection.
	remote shot "$tree" "$name" "$limit" "$(test_said)" -- "$@" 2>/dev/null
	exit $?
	;;
scene|load_check|import)
	case "$verb" in
	scene) check_scene_args "$@" || exit 2; what="scenes" ;;
	load_check) check_load_check_args "$@" || exit 2; what="load check" ;;
	import) [ "$#" -eq 0 ] || { echo "remote_jobs: import takes no argument"; exit 2; }; what="import" ;;
	esac
	tmp="$(mktemp -d -t psykinetic-jobs.XXXXXX)" || exit 1
	trap 'rm -rf "$tmp"' EXIT
	snapshot "$tmp/snap" || { code=$?; [ "$code" = "$HERE_CODE" ] || echo "here: the snapshot failed (exit $code)"; exit "$HERE_CODE"; }
	treesha="$(cat "$tmp/snap/tree")"
	# An import's files are written only where the checkout still holds what was sent (import_back).
	[ "$verb" = import ] && { g ls-tree -r -z "$treesha" >"$tmp/snaptree" || exit 1; }
	there="$(remote available "$tree" "$sha" 2>/dev/null)" || { echo "here: saturn does not answer (in ${ANSWER_SECONDS} s)"; exit "$NO_ANSWER_CODE"; }
	mkdir -p "$tmp/send"
	[ -f "$tmp/snap/overlay.tar" ] && mv "$tmp/snap/overlay.tar" "$tmp/send/"
	mv "$tmp/snap/deleted" "$tmp/send/"
	if ! printf '%s\n' "$there" | grep -qx has; then
		# Only what saturn lacks: every commit it names that this checkout knows is left out.
		known=""
		for each in $(printf '%s\n' "$there" | sed -n 's/^have //p' | sort -u); do
			git cat-file -e "$each^{commit}" 2>/dev/null && known="$known ^$each"
		done
		git bundle create "$tmp/send/head.bundle" HEAD $known >"$tmp/bundle.log" 2>&1 || { cat "$tmp/bundle.log"; echo "here: HEAD did not bundle"; exit "$HERE_CODE"; }
	fi
	count="$(cat "$tmp/snap/count")"
	# Its snapshot's objects go with its folder, before anything is sent.
	rm -rf "$tmp/snap"
	tar -cf "$tmp/job.tar" -C "$tmp/send" . || exit 1
	job="$tree-$(date +%s)-$$.tar"
	echo "remote_jobs: $tree's $what on saturn: HEAD ${sha:0:12}$([ -f "$tmp/send/head.bundle" ] && echo " (bundled)") with $count file(s) over it, tree ${treesha:0:12}, $(( ($(stat -c %s "$tmp/job.tar") + 1023) / 1024 )) KB sent"
	[ "$verb" = import ] && echo "remote_jobs: an import on saturn does not refresh this checkout's .godot (its class cache and imported files): a Godot run here through the gate imports here first"
	send "$tmp/job.tar" "$job" || { echo "here: the job did not reach saturn"; exit "$HERE_CODE"; }
	out="$tmp/out"
	# Saturn's stderr is only its ten-second line to this connection.
	# The gate's status reads its last "waits" or "admitted" line there (TASK 109 3c).
	remote "$verb" "$tree" "$sha" "$treesha" "$limit" "$(test_said)" "$job" "$@" 2>/dev/null | tee "$out" ${PSYKINETIC_REMOTE_SAID:+"$PSYKINETIC_REMOTE_SAID"}
	code="${PIPESTATUS[0]}"
	[ "$code" = "$HERE_CODE" ] && exit "$HERE_CODE"
	last="$(grep -E "^REMOTE $verb: " "$out" | tail -1)"
	# Only this snapshot's own PASS line passes: a cut connection, or a line for another tree, never does.
	case "$last" in
		"REMOTE $verb: PASS tree=$treesha sha=$sha "*)
			if [ "$code" -eq 0 ]; then
				[ "$verb" = import ] || exit 0
				case "$last" in *" back=0") ;; *)
					import_back || { echo "REMOTE import: FAIL tree=$treesha sha=$sha (its files here: the lines above)"; exit 1; } ;;
				esac
				# The coordinator's guard: this checkout's .godot was not refreshed; the gate imports
				# here first before a Godot run here, while the mark is newer than every
				# .godot/editor/filesystem_cache* (any import here voids it).
				mkdir -p .godot && echo "$treesha $sha $(date +%Y-%m-%dT%H:%M:%S)" >.godot/imported_on_saturn
				echo "remote_jobs: marked .godot/imported_on_saturn: this checkout's .godot is stale here until an import here"
				exit 0
			fi ;;
	esac
	[ -n "$last" ] || echo "REMOTE $verb: FAIL tree=$treesha sha=$sha (no result line: the connection or the run was cut, exit $code)"
	exit 1
	;;
*)
	sed -n '2,41p' "$0"
	exit 2
	;;
esac
