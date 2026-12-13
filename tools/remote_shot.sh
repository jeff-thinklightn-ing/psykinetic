#!/usr/bin/env bash
# A shot or clip run on the laptop runner (lenovo-tethys; the coordinator's
# design, 2026-11-08), so a windowed run never takes this machine's screen:
#   tools/remote_shot.sh [--runner lenovo|atlas] [--with <local file>]... [--timeout MIN] [--repeat N] [--vsync off|default] [--driver vulkan|d3d12]
#     [--keep-cache] [--warm-from RUN] [--gpu-sample] [--joined [--server-args "ARGS"]] <sha> <name> -- <godot args>
# --keep-cache, --warm-from RUN (828 amended (12); the coordinator's approval, 2026-11-15): a run's
# own APPDATA starts with an empty pipeline cache (Godot's user://vulkan), so every run is a
# first play. --keep-cache keeps the run's user://vulkan when it ends, as the laptop's
# <runs>\caches\<name> with its build (the six newest kept); --warm-from RUN starts bot 1 with the
# one a run of that name kept on the same laptop (a player's next play), refused if there is
# none. runner.log says "cache: cold" or "cache: warm from RUN", the files and bytes, and
# whether the builds match, and ends "SHOT cache: ..."; the game reads it from
# PSYKINETIC_PIPELINE_CACHE (map_bench's "BENCH ran:" line).
# --gpu-sample (828 amended (12)): nvidia-smi samples the laptop's GPU once a second while each
# pass's game runs (out/gpu-<pass>.csv), started after the game and stopped with it by its PID.
# --vsync (828 amended (5)): off by default, the engine's --disable-vsync put first in the
# godot args, so a run's timing is the game's and not the laptop's present: the Atlas holds
# each frame 200 to 500 ms with vsync on (3.5 fps against 204 with it off, the same full
# world, 11-12; the Lenovo is unaffected), so a vsync-on run there plays the game clock at a
# third of its speed. --vsync default keeps the game's own setting, for a run that is about
# what a player gets. runner.log in the review folder ends with which ("SHOT vsync: off").
# --repeat N: the game run N times in a row with the same user data (the second
# starts after the first has exited and saved its caches: a player's next
# session); pass n's log comes back as out/godot-n.log.
# --runner: lenovo (lenovo-tethys, its clone on D:, the default) or atlas
# (asus-atlas, the low-spec player machine, C: only); D: below is the runner's drive.
# 1. D:\psykinetic (a clone with no remote) brought to <sha> by a git bundle
#    (only HEAD..sha when the laptop's HEAD is ours), refused if it has
#    changes. An untracked *.uid or *.import that <sha> tracks (the laptop's own
#    import made it first) is removed and named; any other untracked file <sha>
#    tracks refuses the run (828 amended (3)). Each --with file (a git-ignored shot scene, say) copied to the
#    same path in it; imported (headless, over ssh).
# 2. The game run in the laptop's logged-on session as a one-shot task
#    (an ssh session has no desktop: a window there fails its swapchain),
#    at once, on the laptop's screen in front without taking focus (Jeff,
#    2026-11-09: "i want the visuals to show up on screen when the screen is
#    on so i can see what being done"), the display kept on, silent, at 0,0
#    and 1600x900 or the screen's size, its user data its own, its host bound
#    to 127.0.0.1 (never open on the tailnet), stopped past the timeout or
#    from its tray icon ("stopped by user"). runner.log says whether the
#    laptop was used during the run and its power (mains, scheme, GPU state)
#    at start and end: a bench's caller says whether its timings count.
#    <Dir>\shown.txt appears once the window is up.
# 3. <Dir>\out (and the log) pulled to C:/dev/review/<name>, then the run's
#    folder on the laptop deleted.
# In the godot args, {out} is the run's output folder on the laptop. One run
# at a time (a lock on the laptop). Nothing is passed but the bundle, the
# --with files and the args: no agent, no forwarding, no token.
# No mode after the game's "--" gets --host (828 amended (2)): with none, a
# fresh settings file waits as a client behind the connect screen. A locked
# laptop is refused at once, and so are window and path flags and test scenes.
# A bench's worst frame on the Atlas: a stray ~450 ms frame now and then is the
# laptop's own (perf, 2026-11-12: 5 of 9 wilds runs on the Atlas, 0 of 5 on the
# Lenovo; the one caught spent ~420 ms outside everything the engine times, with
# nothing built). A bench whose worst frame matters runs on the Lenovo (--runner
# lenovo), and map_bench's --hitch-ms=N says what a long frame did.
# --joined (828 amended (4)): the game joins a server as a client, both on the laptop.
# The runner starts the game headless as `--server --bind 127.0.0.1` on a free
# loopback port first, with a user folder of its own in the run's folder (a fresh
# world: no state file, nothing of the box's, no player's id), waits for its
# "listening" line, and checks its sockets: one bound past loopback stops the run
# ("beyond loopback"; never a firewall rule). Then the windowed game as
# `--client --address=127.0.0.1 --port=P`. --server-args "<args>" go to the server
# alone (its clock, its map: --hour=21 --map=wilds), split on spaces. A joined run's
# args name no mode, address or port (it joins 127.0.0.1 and nothing else).
# Builder mode's panel (828 amended (11)): --server-args "--builder-stub
# --builders=70a70000-0000-4000-8000-000000000001" with the client's own
# --player-id=70a70000-0000-4000-8000-000000000001: the stub's answers over the wire. --builders
# takes only fixed test ids and only beside --builder-stub: a laptop's server never makes a real
# builder request.
# out/server.log comes back with the rest. Every run's processes, joined or not,
# are in a job object that Windows ends with the runner: a tray stop, a timeout,
# the client's crash or the runner's own end take the server with them.
# --tour <name> (828 amended (6)): a playtest tour (tests/tour/tours/<name>.gd, at <sha> or
# sent --with) played by a joined client on the laptop, its window on screen: --joined, and
# the runner gives the server --regenerate (laid fresh, as the box's) and its admin console on
# a free loopback port (the bot's setup), and the client tour.sh's own args: tests/tour/tour.tscn
# (the one test scene a laptop runs, and only so), --name=Tourbot, tour.sh's fixed test player
# id, --tour-admin=<that port>, --tour-out={out}, --tour-minutes (--tour-minutes N, default 20).
# The tour's scripts are parsed on the laptop at <sha> first. No godot args of the caller's;
# --tour-only SECTION sets the tour's TOUR_ONLY, and --server-args may add --test-foe=a,b and
# --sought-first (economy's crop.sought_first on for that server only, 613 amended (4)) and
# --test-hp (786: the admin verb "hp <player> <n>" for the tour's own top-ups; the runner gives
# a tour's server --run-marker=tour-<name>, which the verb needs beside it, 828 amended (8)).
# The marker makes the run a test's to Regen, which then lays nothing on the shared overlay: the
# runner gives the server --overlay-dir=user://tour_overlay/, inside its own APPDATA in the run's
# folder, fresh each run (828 amended (9)); a caller's --overlay-dir is refused. A tour whose
# server loads a regenerating level (its level.json at <sha> marked "regenerate") with no
# "[regen] <level>: generation" line in its log fails: its stills would show the bare template.
# --tour-bots 2 (828 amended (10)): a second client joins the same server once the first has
# (the runner refuses it under 4 GB free): --name=Tourbot2, the second fixed test id (its
# record in the run's own server data, never the box's), --tour-bot=N to each (tests/tour/
# bot.gd's tour_bot(), mark() and wait_mark() sync them through {out}/sync), 1536x864; its
# report and stills come back in bot2/ (bot2_*.png, bot 1's bot1_*.png), report.md's first
# line has every game's SCRIPT ERROR count, and the run is void if bot 2 never joined.
# One phase: the restart tour (TOUR_PHASES=2) stays on tools/tour.sh. report.md, its stills
# and both logs come back; report.md's first line is the server's SCRIPT ERROR count.
set -u
RUNNER=lenovo
REPEAT=1
TIMEOUT=""
WITH=()
VSYNC=off
DRIVER=""
KEEP_CACHE=0
WARM_FROM=""
GPU_SAMPLE=0
JOINED=0
SERVER_ARGS=""
TOUR=""
TOUR_ONLY=""
TOUR_MINUTES=""
TOUR_BOTS=""
DRY=0
while [ $# -gt 0 ]; do
	case "$1" in
		--with) WITH+=("$2"); shift 2 ;;
		--timeout) TIMEOUT="$2"; shift 2 ;;
		--runner) RUNNER="$2"; shift 2 ;;
		--repeat) REPEAT="$2"; shift 2 ;;
		--vsync) VSYNC="$2"; shift 2 ;;
		--driver) DRIVER="$2"; shift 2 ;;
		--keep-cache) KEEP_CACHE=1; shift ;;
		--warm-from) WARM_FROM="$2"; shift 2 ;;
		--gpu-sample) GPU_SAMPLE=1; shift ;;
		--joined) JOINED=1; shift ;;
		--server-args) SERVER_ARGS="$2"; shift 2 ;;
		--tour) TOUR="$2"; JOINED=1; shift 2 ;;
		--tour-only) TOUR_ONLY="$2"; shift 2 ;;
		--tour-minutes) TOUR_MINUTES="$2"; shift 2 ;;
		--tour-bots) TOUR_BOTS="$2"; shift 2 ;;
		# What would be sent (the game's and the server's args, the tour's file), the laptop
		# untouched: for tests/remote_shot_sockets_test.sh.
		--dry-run) DRY=1; shift ;;
		*) break ;;
	esac
done
[ $# -ge 3 ] && [ "$3" = "--" ] || { echo "usage: remote_shot.sh [--runner lenovo|atlas] [--with FILE]... [--timeout MIN] [--repeat N] [--vsync off|default] [--keep-cache] [--warm-from RUN] [--gpu-sample] [--joined [--server-args \"ARGS\"]] [--tour NAME [--tour-only SECTION] [--tour-minutes N] [--tour-bots 2]] <sha> <name> -- <godot args>"; exit 2; }
[ -z "$SERVER_ARGS" ] || [ $JOINED -eq 1 ] || { echo "--server-args: only with --joined"; exit 2; }
if [ -n "$TOUR" ]; then
	case "$TOUR" in *[!a-z0-9_]*) echo "--tour: a tour's name, a-z, 0-9 and _"; exit 2 ;; esac
	case "$TOUR_ONLY" in *[!a-z0-9_]*) echo "--tour-only: a section's name, a-z, 0-9 and _"; exit 2 ;; esac
	TOUR_MINUTES="${TOUR_MINUTES:-20}"
	case "$TOUR_MINUTES" in [1-9]|[1-5][0-9]|60) ;; *) echo "--tour-minutes: 1 to 60"; exit 2 ;; esac
	TOUR_BOTS="${TOUR_BOTS:-1}"
	case "$TOUR_BOTS" in 1|2) ;; *) echo "--tour-bots: 1 or 2"; exit 2 ;; esac
	[ "$REPEAT" = 1 ] || { echo "--repeat: not with --tour (one phase; the restart tour stays on tools/tour.sh)"; exit 2; }
	# The client's own limit (tour.sh's: the tour's watchdog, then 250 s), and the run's past it.
	TOUR_SECONDS=$((TOUR_MINUTES * 60 + 250))
	TIMEOUT="${TIMEOUT:-$((TOUR_SECONDS / 60 + 3))}"
elif [ -n "$TOUR_ONLY$TOUR_MINUTES$TOUR_BOTS" ]; then
	echo "--tour-only, --tour-minutes, --tour-bots: only with --tour"; exit 2
fi
TIMEOUT="${TIMEOUT:-15}"
# Each runner: its ssh address, the drive its clone and runs are on, and the
# shell its ssh server starts (atlas's is PowerShell; every line here is cmd's).
case "$REPEAT" in [1-5]) ;; *) echo "repeat: 1 to 5"; exit 2 ;; esac
case "$VSYNC" in off|default) ;; *) echo "vsync: off or default"; exit 2 ;; esac
# --driver (TASK 48, branch only): the rendering driver, an engine arg put first; left out, nothing changes.
case "$DRIVER" in ""|vulkan|d3d12) ;; *) echo "driver: vulkan or d3d12"; exit 2 ;; esac
case "$RUNNER" in
	lenovo) HOST=jequi@lenovo-tethys; DRIVE=D; SHELL_KIND=cmd ;;
	atlas) HOST=jequi@asus-atlas; DRIVE=C; SHELL_KIND=powershell ;;
	*) echo "runner: lenovo or atlas"; exit 2 ;;
esac
ROOT="$DRIVE:\\psykinetic"
RUNS="$DRIVE:\\psykinetic-runs"
SHA="$(git rev-parse --verify "$1^{commit}")" || exit 2
NAME="$2"
shift 3
case "$NAME" in *[!A-Za-z0-9_-]*|"") echo "name: letters, digits, _ and - only"; exit 2 ;; esac
case "$NAME" in caches|lock) echo "name: $NAME is the runner's own folder"; exit 2 ;; esac
case "$WARM_FROM" in *[!A-Za-z0-9_-]*) echo "--warm-from: a run's name, letters, digits, _ and - only (never a path)"; exit 2 ;; esac
[ "$WARM_FROM" != "$NAME" ] || [ -z "$WARM_FROM" ] || [ $KEEP_CACHE -eq 0 ] || { echo "--warm-from $NAME with --keep-cache: the warm run would keep over its own source; name it apart"; exit 2; }
if [ -n "$TOUR" ]; then
	[ $# -eq 0 ] || { echo "$1: refused (a tour's args come from the runner: --tour-only, --tour-minutes, --server-args)"; exit 2; }
	tour_file="tests/tour/tours/$TOUR.gd"
	sent=0
	for file in "${WITH[@]}"; do [ "$file" -ef "$tour_file" ] && sent=1; done
	git cat-file -e "$SHA:$tour_file" 2>/dev/null || [ $sent -eq 1 ] || { echo "--tour $TOUR: no $tour_file at $SHA (commit it, or send it --with)"; exit 2; }
fi
DIR="$RUNS\\$NAME"
OUT_FWD="$DRIVE:/psykinetic-runs/$NAME/out"  # Forward slashes: a bash replacement eats backslashes.
REVIEW="C:/dev/review/$NAME"
SSH=(ssh -o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes -o ConnectTimeout=15 "$HOST")
SCP=(scp -q -o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes)
here="$(cd "$(dirname "$0")/.." && pwd)"
cd "$here"
# The --with files checked before the laptop is touched (828): each a file named on the line,
# in this tree, never a credential, a token or the box's.
WITH_REL=()
for file in "${WITH[@]}"; do
	# (realpath --relative-to gives an absolute path under Git Bash.)
	[ -f "$file" ] || { echo "--with $file: a file named on the line, not a folder or a glob"; exit 2; }
	# Never a token or a credential, nor anything off the box (828): by name, then by what it holds.
	case "$(basename "$file" | tr 'A-Z' 'a-z')" in
		.env*|*.env|*.key|*.pem|*.pfx|*.p12|id_*|*token*|*secret*|*credential*|*password*|*freesound*|override.cfg|project.godot|world.json|mind.log|*.jsonl)
			echo "--with $file: refused (a credential, a token or the box's: never sent)"; exit 2 ;;
	esac
	if grep -qiE '(api[_-]?key|token|secret|password|passwd|private key)[^a-z]{0,4}[:=]' "$file"; then
		echo "--with $file: refused (it holds what reads as a key or a token)"; exit 2
	fi
	# Both in one form: Git Bash's pwd gives C:/... or /c/... by how it got there.
	abs="$(cygpath -u "$(cd "$(dirname "$file")" && pwd)/$(basename "$file")")"
	rel="${abs#"$(cygpath -u "$here")"/}"
	case "$rel" in /*) echo "--with $file: not in this tree"; exit 2 ;; esac
	WITH_REL+=("$rel")
done
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# The laptop's paths for scp (forward slashes).
fwd() { printf '%s' "$1" | tr '\\' '/'; }
# The runner's copy is this run's own (828 amended (4)): one shared copy was written by every
# remote_shot before it asks for the laptop's lock, so a tree waiting on the lock replaced the
# runner under a run that held it, and that run's task started another tree's runner (main's,
# which had no -Joined: four joined proofs ended in a parameter error before a line ran, 11-12).
# A short random name (8 hex), not the run's: schtasks /tr holds 261 characters and the run's
# name is in it once already (-Dir).
helper="$RUNS\\r-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n').ps1"
drop_helper() { rsh "if exist $helper del /q $helper" >/dev/null 2>&1; }
# A cmd line run on the runner. Where its ssh server starts PowerShell, the line
# goes as base64 inside a -EncodedCommand script that hands it to cmd.exe as it is
# (no quoting of PowerShell's between), its exit code back.
rsh() {
	if [ "$SHELL_KIND" = cmd ]; then
		"${SSH[@]}" "$1"
		return
	fi
	local line script
	line="$(printf '%s' "$1" | base64 -w0)"
	script="\$ProgressPreference = 'SilentlyContinue'; \$i = New-Object System.Diagnostics.ProcessStartInfo 'cmd.exe'; \$i.Arguments = '/c ' + [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$line')); \$i.UseShellExecute = \$false; \$p = [Diagnostics.Process]::Start(\$i); \$p.WaitForExit(); exit \$p.ExitCode"
	"${SSH[@]}" "powershell -NoProfile -NonInteractive -EncodedCommand $(printf '%s' "$script" | iconv -f utf-8 -t utf-16le | base64 -w0)"
}
rps() { rsh "powershell -NoProfile -ExecutionPolicy Bypass -File $helper -Root $ROOT -Runs $RUNS $*"; }

# The game's args: {out} filled in, and the host bound to 127.0.0.1 after the game's "--".
# The runner sets the window, the path and the audio itself, and a test scene runs headless in
# the suite, never on a laptop (828 amended (2)): refused before the laptop is touched.
ARGS=()
dashed=0
moded=0
for arg in "$@"; do
	if [ "$arg" = "--" ] && [ $dashed -eq 0 ]; then
		dashed=1
	elif [ $dashed -eq 0 ]; then
		case "$arg" in
			--headless|--path|--path=*|--position|--position=*|--resolution|--resolution=*|--fullscreen|--maximized)
				echo "$arg: refused (the runner sets the window and the path; a laptop run is windowed)"; exit 2 ;;
			res://tests/*|tests/*)
				echo "$arg: refused (a test scene runs headless in the suite, not on a laptop)"; exit 2 ;;
			--disable-vsync)
				echo "$arg: refused (remote_shot's --vsync says it)"; exit 2 ;;
		esac
	else
		# A mode named after the game's "--" (Net._parse_args); --menu wants the menu on purpose.
		case "$arg" in --host|--client|--server|--practice|--menu) moded=1 ;; esac
		# Joined: the runner names the mode, the address and the port, 127.0.0.1 only (828 amended (4)).
		if [ $JOINED -eq 1 ]; then
			case "$arg" in
				--host|--client|--server|--practice|--menu|--address|--address=*|--port|--port=*|--bind|--bind=*|--token|--token=*)
					echo "$arg: refused (a joined run joins its own server on 127.0.0.1; the runner names the mode, address and port)"; exit 2 ;;
			esac
		fi
	fi
	ARGS+=("${arg//\{out\}/$OUT_FWD}")
done
if [ -n "$TOUR" ]; then
	# tour.sh's client (828 amended (6)), the runner adding the mode, address, port and --tour-admin.
	ARGS=(--scene res://tests/tour/tour.tscn -- --name=Tourbot --player-id=70a70000-0000-4000-8000-000000000001
		"--tour=$TOUR" "--tour-out=$OUT_FWD" "--tour-minutes=$TOUR_MINUTES" "--test-exit-after=$TOUR_SECONDS" --tour-phase=1)
	# Two bots (828 amended (10)): this one says it is bot 1; the runner makes bot 2's args from these.
	[ "$TOUR_BOTS" = 2 ] && ARGS+=(--tour-bot=1)
	dashed=1
fi
[ $dashed -eq 1 ] || ARGS+=("--")
# No mode named: a fresh settings file joins 127.0.0.1 as a client, finds no server and waits
# behind the connect screen, so a bench times that screen and a shot finds no player (11-10).
# A joined run's client mode comes from the runner, with the server's port.
if [ $moded -eq 0 ] && [ $JOINED -eq 0 ]; then
	ARGS+=("--host")
	echo "remote_shot: no mode named (--host, --client, --server, --practice or --menu): added --host"
fi
ARGS+=("--bind=127.0.0.1")
# 828 amended (5): vsync off unless --vsync default, an engine arg (before the game's "--").
[ "$VSYNC" = off ] && ARGS=("--disable-vsync" "${ARGS[@]}")
echo "SHOT vsync: $VSYNC"
[ -n "$DRIVER" ] && ARGS=("--rendering-driver" "$DRIVER" "${ARGS[@]}") && echo "SHOT driver: $DRIVER"
printf '%s\n' "${ARGS[@]}" >"$TMP/args.txt"
# The server's own args (828 amended (4)): the world it makes, nothing that reaches out
# (no address, port, bind, state, token, admin, model or log): an allowlist, each --key=value.
: >"$TMP/server_args.txt"
if [ $JOINED -eq 1 ]; then
	read -r -a server_words <<<"$SERVER_ARGS"
	builder_stub=0
	builders=""
	for arg in "${server_words[@]}"; do
		case "$arg" in
			--hour=*|--map=*|--day-minutes=*|--weather=*|--season=*|--season-days=*|--max-players=*|--no-companions|--still-monsters)
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# Builder mode's panel, joined (828 amended (11)): answers from StubClaude's script.
			--builder-stub)
				builder_stub=1
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# Who may build besides a host: only beside --builder-stub (checked after the loop), and
			# only the fixed test ids (70a70000-0000-4000-8000-<12 digits>, the client's --player-id),
			# never a player's.
			--builders=*)
				ids="${arg#--builders=}"
				[ -n "$ids" ] || { echo "--server-args $arg: refused (a test id, 70a70000-0000-4000-8000-<12 digits>)"; exit 2; }
				IFS=, read -r -a id_words <<<"$ids"
				for id in "${id_words[@]}"; do
					[[ "$id" =~ ^70a70000-0000-4000-8000-[0-9]{12}$ ]] || { echo "--server-args $arg: refused ($id is not a fixed test id, 70a70000-0000-4000-8000-<12 digits>; never a player's)"; exit 2; }
				done
				builders="$arg"
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# A tour's foe beside the player (828 amended (6)): under --tour only.
			--test-foe=*)
				[ -n "$TOUR" ] || { echo "--server-args $arg: refused (only with --tour)"; exit 2; }
				# Kinds and hands joined by + (392 amended (7): --test-foe=robber+robber+great_bear,sword+shield,1,around).
				# A kind's ":<temperament>" (392 amended (9): --test-foe=imp:bold,,1,around,held).
				case "${arg#--test-foe=}" in *[!a-z0-9_,+:]*|"") echo "--server-args $arg: refused (foes and weapons, a-z, 0-9, _, +, : and ,)"; exit 2 ;; esac
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# The first rescue's walk (613 amended (4)): sought_first on for this server only.
			--sought-first)
				[ -n "$TOUR" ] || { echo "--server-args $arg: refused (only with --tour)"; exit 2; }
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# A tour's hp top-ups (786, 828 amended (8)): the verb answers only with --run-marker,
			# which the runner adds under --tour; never the box's.
			--test-hp)
				[ -n "$TOUR" ] || { echo "--server-args $arg: refused (only with --tour)"; exit 2; }
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			# A tour's visiting pedlar at his stand (711 amended (2)): under --tour only, "pedlar" alone; the
			# server answers it only beside --test-hp and the runner's --run-marker.
			--test-visitor=*)
				[ -n "$TOUR" ] || { echo "--server-args $arg: refused (only with --tour)"; exit 2; }
				[ "${arg#--test-visitor=}" = "pedlar" ] || { echo "--server-args $arg: refused (only --test-visitor=pedlar)"; exit 2; }
				printf '%s\n' "$arg" >>"$TMP/server_args.txt" ;;
			*) echo "--server-args $arg: refused (the server takes --hour, --map, --day-minutes, --weather, --season, --season-days, --max-players as --key=value, and --no-companions, --still-monsters, --builder-stub, --builders=<test ids> with it; --test-foe=a,b, --sought-first, --test-hp and --test-visitor=pedlar with --tour; the runner names the rest, the admin port too)"; exit 2 ;;
		esac
	done
	# A laptop's server never makes a real builder request: --builders turns builder mode on only
	# for a key in its environment, so it comes with the stub or not at all (828 amended (11)).
	[ -z "$builders" ] || [ $builder_stub -eq 1 ] || { echo "--server-args $builders: refused without --builder-stub (a laptop's server never makes a real builder request)"; exit 2; }
	# A tour's server is laid as the box's is (tour.sh's --regenerate), and marked as a test's
	# (--run-marker: test-only verbs such as --test-hp's answer only beside one; 828 amended (8)).
	# Marked, Regen lays only on an overlay of the run's own (dungeon's --overlay-dir, 541): one
	# inside the server's APPDATA, which the runner makes in the run's folder (828 amended (9);
	# from 409fad948 until it, every laptop tour's barrow and Ossuary were the bare template).
	[ -z "$TOUR" ] || printf '%s\n' "--regenerate" "--run-marker=tour-$NAME" "--overlay-dir=user://tour_overlay/" >>"$TMP/server_args.txt"
	# The tour's own file for the runner (its section): the runner starts the admin console when it is there.
	[ -z "$TOUR" ] || printf 'tour=%s\nonly=%s\nbots=%s\n' "$TOUR" "$TOUR_ONLY" "$TOUR_BOTS" >"$TMP/tour.txt"
fi
# The runner's options (828 amended (12)), one name=value a line: the pipeline cache kept, warmed
# from a kept one, the GPU sampled.
printf 'keep=%s\nwarm=%s\ngpu=%s\n' "$KEEP_CACHE" "$WARM_FROM" "$GPU_SAMPLE" >"$TMP/opts.txt"
if [ $DRY -eq 1 ]; then
	for file in args server_args tour opts; do
		[ -f "$TMP/$file.txt" ] && sed "s/^/$file: /" "$TMP/$file.txt"
	done
	echo "timeout: $TIMEOUT min"
	exit 0
fi

rsh "if not exist $RUNS mkdir $RUNS" >/dev/null || { echo "laptop not reachable"; exit 1; }
# Locked (or at its logon screen): the task would never show a window, and the run would wait
# out its whole timeout for nothing (atlas, 11-10). Refused at once.
if rsh "tasklist /nh /fi \"imagename eq LogonUI.exe\" | find /i \"LogonUI.exe\"" >/dev/null 2>&1; then
	echo "the laptop is locked (LogonUI runs): nothing run; ask Jeff to unlock it"; exit 1
fi
"${SCP[@]}" tools/remote_shot_run.ps1 "$HOST:$(fwd "$helper")" || exit 1
rps -Mode lock -Dir "$NAME" -StaleMin $((TIMEOUT + 25)) || { echo "the laptop runner is busy"; drop_helper; exit 1; }
release() { rps -Mode unlock >/dev/null 2>&1; drop_helper; }
trap 'release; rm -rf "$TMP"' EXIT
# A crashed run's runner copy is swept by the next run holding the lock: r-*.ps1 last written
# before yesterday (forfiles' whole days; a run lasts under an hour, so none is in use).
rsh "forfiles /p $RUNS /m r-*.ps1 /d -1 /c \"cmd /c del /q @path\"" >/dev/null 2>&1
# The copies kept from short pull-backs (828 amended (15)): two days, and the oldest first once
# together past 2 GB; only <Runs>\kept-* folders, each one dropped said here.
rps -Mode sweep 2>/dev/null | tr -d '\r' | sed -n 's/^dropped: /remote_shot: a kept copy dropped on the laptop: /p'
# The runner this run copied, by its hash: runner.log names the copy that ran, and the two match.
RUNNER_SHA="$(sha256sum tools/remote_shot_run.ps1 | cut -c1-16)"
echo "runner: $(fwd "$helper"), sha256 $RUNNER_SHA"
# --warm-from (828 amended (12)): a cache this runner kept for that run on this laptop, else nothing runs.
if [ -n "$WARM_FROM" ] && ! rsh "if exist $RUNS\\caches\\$WARM_FROM\\vulkan\\nul (echo kept)" 2>/dev/null | grep -q kept; then
	echo "--warm-from $WARM_FROM: no pipeline cache kept by a run of that name on $RUNNER (a run keeps its own with --keep-cache): nothing run"; exit 1
fi

# 1. The clone to <sha>.
state="$(rsh "git -C $ROOT rev-parse HEAD && git -C $ROOT status --porcelain --untracked-files=no" | tr -d '\r')"
remote_head="$(printf '%s\n' "$state" | head -1)"
if [ "$(printf '%s\n' "$state" | sed -n '2,$p' | grep -c .)" -ne 0 ]; then
	echo "$ROOT has changes; nothing touched:"; printf '%s\n' "$state" | sed -n '2,$p'; exit 1
fi
if [ "$remote_head" != "$SHA" ]; then
	# Untracked files there that <sha> tracks would stop the checkout (828 amended
	# (3)): a generated one (*.uid, *.import, the laptop's own import wrote it before
	# its tree committed it) is removed and named; anything else refuses the run.
	. "$here/tools/remote_shot_clash.sh"
	git ls-tree -r --name-only "$SHA" > "$TMP/tracked.txt"
	rsh "git -C $ROOT ls-files --others --exclude-standard" | tr -d '\r' > "$TMP/untracked.txt" \
		|| { echo "the clone's untracked files could not be listed; nothing touched"; exit 1; }
	clashes "$TMP/tracked.txt" "$TMP/untracked.txt" > "$TMP/clashes.txt"
	if grep -q '^stop ' "$TMP/clashes.txt"; then
		echo "$ROOT has untracked files $SHA tracks, not generated ones; nothing touched:"
		sed -n 's/^stop //p' "$TMP/clashes.txt"; exit 1
	fi
	sed -n 's/^remove //p' "$TMP/clashes.txt" | while IFS= read -r path; do
		rsh "del /q \"$ROOT\\$(printf '%s' "$path" | tr '/' '\\')\"" >/dev/null || { echo "could not remove $path"; exit 1; }
		echo "remote_shot: removed $ROOT's untracked $path, which $SHA tracks (a generated file; 828 amended (3))"
	done || exit 1
	git update-ref refs/remote-shot/tip "$SHA"
	if git merge-base --is-ancestor "$remote_head" "$SHA" 2>/dev/null; then
		git bundle create -q "$TMP/tip.bundle" "^$remote_head" refs/remote-shot/tip
	else
		git bundle create -q "$TMP/tip.bundle" refs/remote-shot/tip
	fi
	git update-ref -d refs/remote-shot/tip
	"${SCP[@]}" "$TMP/tip.bundle" "$HOST:$(fwd "$RUNS")/tip.bundle" || exit 1
	rsh "git -C $ROOT fetch -q $RUNS\\tip.bundle refs/remote-shot/tip && git -C $ROOT checkout -q --detach $SHA && del $RUNS\\tip.bundle" || { echo "refresh failed"; exit 1; }
fi
for i in "${!WITH[@]}"; do
	file="${WITH[$i]}"
	rel="${WITH_REL[$i]}"
	# Forward slashes throughout: a backslash before $( stops the substitution.
	to="$(fwd "$ROOT")/$rel"
	rsh "powershell -NoProfile -Command \"New-Item -ItemType Directory -Force '$(dirname "$to")' | Out-Null\"" >/dev/null \
		|| { echo "--with $file: no folder for it"; exit 1; }
	"${SCP[@]}" "$file" "$HOST:$to" || { echo "--with $file: not copied"; exit 1; }
done
rps -Mode import -TimeoutMin 20 || { echo "import failed"; exit 1; }
# A tour's scripts parsed there first, at <sha> (tour.sh's check): one that will not load leaves
# the client with nothing to quit it.
if [ -n "$TOUR" ]; then
	rps -Mode parse -Dir "$TOUR" -TimeoutMin 5 || { echo "--tour $TOUR: its scripts do not parse at $SHA; nothing run"; exit 1; }
fi

# 2. The run, in the logged-on session.
# (cmd: the parentheses keep the mkdir out of the if's body.)
rsh "(if exist $DIR rmdir /s /q $DIR) & mkdir $DIR" >/dev/null || { echo "no run folder"; exit 1; }
# The run folder (its out and its APPDATA) and its task go however this ends (828; the task
# since 828 amended (2): a stopped run left psyk_shot_<name> on the laptop).
task="psyk_shot_$NAME"
# A copy kept because its pull-back came back short (KEEP_RUN, 828 amended (15)) is left.
trap 'rsh "schtasks /delete /f /tn $task" >/dev/null 2>&1; [ "${KEEP_RUN:-0}" = 1 ] || rsh "if exist $DIR rmdir /s /q $DIR" >/dev/null 2>&1; release; rm -rf "$TMP"' EXIT
"${SCP[@]}" "$TMP/args.txt" "$HOST:$(fwd "$DIR")/args.txt" || exit 1
"${SCP[@]}" "$TMP/opts.txt" "$HOST:$(fwd "$DIR")/opts.txt" || exit 1
joined_flag=""
if [ $JOINED -eq 1 ]; then
	"${SCP[@]}" "$TMP/server_args.txt" "$HOST:$(fwd "$DIR")/server_args.txt" || exit 1
	[ -z "$TOUR" ] || "${SCP[@]}" "$TMP/tour.txt" "$HOST:$(fwd "$DIR")/tour.txt" || exit 1
	joined_flag=" -Joined"
fi
# (2>nul: schtasks warns that /ST 00:00 is past; the task is run at once by /run.)
rsh "schtasks /create /f /tn $task /sc once /st 00:00 /it /rl limited /tr \"powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File $helper -Root $ROOT -Runs $RUNS -Mode run -Dir $DIR -TimeoutMin $TIMEOUT -Repeat $REPEAT$joined_flag\" >nul 2>nul && schtasks /run /tn $task >nul" \
	|| { echo "no task (is anyone logged on?)"; exit 1; }
done=""
for _ in $(seq 1 $(((TIMEOUT + 3) * 6))); do
	done="$(rsh "if exist $DIR\\done.txt type $DIR\\done.txt" 2>/dev/null | tr -d '\r')"
	[ -n "$done" ] && break
	sleep 10
done
rsh "schtasks /delete /f /tn $task" >/dev/null 2>&1
echo "run: ${done:-no answer (no interactive session?)}"

# 3. The frames back; the laptop's copy gone only once the copy here is proved whole (828 amended
# (15), the coordinator's terms, 2026-11-16): pc-character's root3_12b on the Atlas came back with
# 61 of 112 stills and no godot.log, scp's errors thrown away, and its copy was then removed and the
# joined check called a client that had joined "never connected". The runner lists the run's
# files and sizes first (-Mode manifest, that run's own folder only); both pulls keep their exits
# and errors; tools/remote_shot_pull.sh checks each listed file came at its size. Short, or the list
# unread: the copy is kept as <Runs>\kept-<name> and the run ends here, before any verdict.
mkdir -p "$REVIEW"
. tools/remote_shot_pull.sh
manifest="$(rps -Mode manifest -Dir $DIR 2>/dev/null)"; listed=$?
manifest="$(printf '%s\n' "$manifest" | tr -d '\r' | grep '|')"
PULL="$TMP/pull"
mkdir -p "$PULL"
"${SCP[@]}" -r "$HOST:$(fwd "$DIR")/out/." "$PULL/" 2>"$TMP/pull.err"; out_rc=$?
log_rc=0
if printf '%s\n' "$manifest" | grep -q '^godot\.log|'; then
	"${SCP[@]}" "$HOST:$(fwd "$DIR")/godot.log" "$PULL/godot.log" 2>>"$TMP/pull.err"; log_rc=$?
fi
cp -rf "$PULL/." "$REVIEW/"
if [ $listed -eq 0 ] && pulled="$(printf '%s\n' "$manifest" | pull_short "$PULL")" && [ $out_rc -eq 0 ] && [ $log_rc -eq 0 ]; then
	echo "pull-back: $pulled, whole"
	rsh "rmdir /s /q $DIR" >/dev/null 2>&1
	rsh "if exist $DIR (echo left) else (echo gone)" 2>/dev/null | grep -q gone || echo "warning: $DIR still on the laptop"
else
	[ $listed -eq 0 ] || pulled="the laptop's list of the run's files unread"
	KEEP_RUN=1
	kept="$(rps -Mode keep -Dir $DIR 2>/dev/null | tr -d '\r' | tail -1)"
	echo "remote_shot: the pull-back came back short: ${pulled:-unchecked}; scp exits $out_rc (out) and $log_rc (godot.log)$([ -s "$TMP/pull.err" ] && printf '; scp said: %s' "$(head -c 300 "$TMP/pull.err" | tr '\n' ' ')")"
	case "$kept" in
		*kept-*)
			echo "remote_shot: the laptop's copy is kept at $kept (dropped after two days, or sooner once kept copies pass 2 GB); the session that owns this look pulls it again, under its own laptop OK, with:"
			echo "  scp -q -r -o BatchMode=yes $HOST:$(fwd "$kept")/out/. $REVIEW/"
			echo "  scp -q -o BatchMode=yes $HOST:$(fwd "$kept")/godot.log $REVIEW/godot.log" ;;
		*) echo "remote_shot: the laptop's copy could not be kept as kept-$NAME (${kept:-no answer}); left at $DIR" ;;
	esac
	echo "remote_shot: no verdict read off a short copy: this run's stills and numbers are unchecked, not void"
	exit 1
fi
printf 'SHOT vsync: %s\n' "$VSYNC" >>"$REVIEW/runner.log"
[ -z "$DRIVER" ] || printf 'SHOT driver: %s\n' "$DRIVER" >>"$REVIEW/runner.log"
# 828 amended (12): no figure read without its pipeline cache's state (the runner's "cache:" line).
# (The BOM too: PowerShell's Add-Content opens runner.log with one, before its first line, "cache: ...".)
cache_line="$(sed -e '1s/^\xEF\xBB\xBF//' -e 's/\r$//' "$REVIEW/runner.log" 2>/dev/null | grep "^cache: " | head -1 | sed 's/^cache: //')"
printf 'SHOT cache: %s%s\n' "${cache_line:-unread}" "$([ $KEEP_CACHE -eq 1 ] && echo "; kept as $NAME")" >>"$REVIEW/runner.log"
grep -h "^cache\|^gpu sampling\|^SHOT cache" "$REVIEW/runner.log" 2>/dev/null
ls "$REVIEW"
# The runner that ran is the one sent (828 amended (4)), else this run's numbers and stills are
# another tool's: said, and the run fails.
ran_sha="$([ -f "$REVIEW/runner.log" ] && tr -d '\357\273\277\r' < "$REVIEW/runner.log" | sed -n 's/^runner: .*, sha256 \([0-9a-f]*\)$/\1/p' | tail -1)"
if [ -n "$ran_sha" ] && [ "$ran_sha" != "$RUNNER_SHA" ]; then
	echo "remote_shot: the runner that ran (sha256 $ran_sha) is not the one sent ($RUNNER_SHA): this run's results are another tool's"; exit 1
fi
# The laptop's load (828 amended (14)): said for every run, a starved one first, so a report that
# reads timings or stalls sees it before them.
grep -h "^STARVED" "$REVIEW/runner.log" 2>/dev/null | sed 's/^/remote_shot: /'
grep -h "^load at start\|^load during\|^run's peak" "$REVIEW/runner.log" 2>/dev/null
# A joined run's client that never joined its server: the connect screen over whatever it drew;
# its stills are void (828 amended (4)). runner.log's joined lines say why.
if [ $JOINED -eq 1 ]; then
	grep -h "^joined\|^server" "$REVIEW/runner.log" 2>/dev/null
	if ! grep -q "\[net\] connected as peer" "$REVIEW/godot.log" 2>/dev/null; then
		echo "remote_shot: the joined client never connected to its server: its stills are void"; exit 1
	fi
	# A tour (828 amended (6)): report.md opens with the server's SCRIPT ERROR count (the
	# coordinator's condition; a joined report reads that first), and its lines are said here.
	if [ -n "$TOUR" ]; then
		errors="$(grep -c "SCRIPT ERROR" "$REVIEW/server.log" 2>/dev/null)"
		# Two bots (828 amended (10)): each game's count on the first line, bot 2's report and
		# stills in bot2/ (bot2_*.png; bot 1's bot1_*.png), void if bot 2 never joined.
		counts="server SCRIPT ERRORs: ${errors:-unread} (out/server.log)"
		if [ "$TOUR_BOTS" = 2 ]; then
			# (grep -c prints 0 and exits 1 when none: its count is kept, "unread" only for no file.)
			one="$([ -f "$REVIEW/godot.log" ] && grep -c "SCRIPT ERROR" "$REVIEW/godot.log"; true)"
			two="$([ -f "$REVIEW/bot2/godot.log" ] && grep -c "SCRIPT ERROR" "$REVIEW/bot2/godot.log"; true)"
			counts="$counts; bot 1: ${one:-unread} (godot.log); bot 2: ${two:-unread} (bot2/godot.log)"
		fi
		if [ -f "$REVIEW/report.md" ]; then
			# A starved laptop's lines head the report, above the counts (828 amended (14)).
			starved="$(grep -h "^STARVED" "$REVIEW/runner.log" 2>/dev/null | tr -d '\357\273\277\r')"
			{ [ -n "$starved" ] && printf '%s\n\n' "$starved"; printf '%s\n\n' "$counts"; cat "$REVIEW/report.md"; } >"$TMP/report.md"
			mv "$TMP/report.md" "$REVIEW/report.md"
		else
			echo "remote_shot: the tour wrote no report.md"
		fi
		echo "$counts"
		if [ "$TOUR_BOTS" = 2 ]; then
			grep -h "^bot 2" "$REVIEW/runner.log" 2>/dev/null
			if ! grep -q "\[net\] connected as peer" "$REVIEW/bot2/godot.log" 2>/dev/null; then
				echo "remote_shot: bot 2 never connected to its server: a two-bot tour's stills are void"; exit 1
			fi
			grep -hE "^\[tour\]|^RESULT" "$REVIEW/bot2/godot.log" 2>/dev/null | tail -20 | sed 's/^/bot 2: /'
		fi
		# A regenerating level the server loaded with no generation laid (828 amended (9)): the
		# stills show the template no player meets. Silent from 409fad948 (look214_ossuary).
		bare="$(sh tools/tour_bare_levels.sh "$SHA" "$REVIEW/server.log" | paste -sd ' ' -)"
		if [ -n "$bare" ]; then
			echo "remote_shot: the tour's server loaded a regenerating level with no generation laid: $bare (no [regen] line): its stills show the bare template, void (828 amended (9)); generations are laid one level at a time on the slow tick (684), so a tour going in early sends \"regenerate now <level>\" first"
			exit 1
		fi
		grep -hE "^\[tour\]|^RESULT" "$REVIEW/godot.log" 2>/dev/null | tail -40
	fi
# A game that joined as a client and never hosted, unless --client was asked: no level of its own,
# the connect screen over whatever it drew; its numbers and stills are void (828 amended (2)).
elif ! printf '%s\n' "${ARGS[@]}" | grep -qx -- "--client"; then
	if grep -q "client connecting to" "$REVIEW/godot.log" 2>/dev/null && ! grep -q "host listening" "$REVIEW/godot.log" 2>/dev/null; then
		echo "remote_shot: the game ran as a client and never hosted: its numbers and stills are void"; exit 1
	fi
fi
case "$done" in "exit 0") exit 0 ;; *) exit 1 ;; esac
