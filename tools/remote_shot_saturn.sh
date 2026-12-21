#!/usr/bin/env bash
# A still or clip run on saturn (TASK 70; the coordinator's design approval of 12-14): `tools/remote_shot.sh
# --runner saturn ...` comes here. The game draws on saturn's own NVIDIA screen, :99 (Jeff's
# saturn-gpu-x.service, an Xorg on the 3080 Ti that drives no output and no session's lock can touch),
# never on his desktop session.
#   tools/remote_shot.sh --runner saturn [--with FILE]... [--with-dir DIR] [--timeout MIN] [--size WxH]
#     [--camera low|high] [--watch on|off] [--joined [--server-args "ARGS"] [--seed DIR | --seed-kept NAME]
#     [--keep-seed NAME TEXT] [--headless-client]] [--tour NAME [--tour-only SECTION] [--tour-minutes N]]
#     <sha> <name> [-- <godot args>]
# 1. Saturn's ~/shots/<name>/in/ laid: <sha>'s commits saturn lacks as a bundle (a ref of its own,
#    refs/shots/<name>, made and removed here), the --with files as a tar (each named on the line, under
#    --with-dir or this checkout, through 828's name and contents filter), a seed, and the run script
#    (tools/remote_shot_saturn_run.sh, as this checkout has it; runner.log names its sha256 and a run
#    whose script is not the one sent is void). A run of that name there already, or a hand run's
#    ~/shots/.busy, refuses the run (the .busy never touched).
# 2. tools/remote_jobs.sh's shot verb: a ticket in saturn's job ledger (one picture run at a time,
#    4 GB, counted with the scene jobs' two at once; never started while a landing holds saturn's
#    slot, refused after 45 minutes' wait: TASK 109 B), then the run in that job's own session (a lost
#    connection stops it whole). The run lays <sha> as a plain archive, imports it twice, starts
#    the game with --display-driver x11 --rendering-driver vulkan --disable-vsync --audio-driver
#    Dummy, its window from the run's own settings file (--size, default 1920x1080: :99 gives every
#    window 1920x1080 otherwise; --camera, default low), its user data its own, the game's mind at
#    nothing; a game that names no mode hosts on 127.0.0.1. A landing that starts mid-run puts the
#    run at nice 10 on saturn's last 4 threads, and runner.log says "a landing ran during: yes/no".
#    --watch on (the default; off for anything timed) records :99 as out/watch.mp4, 2 fps, 640 wide.
#    Void (exit 6): not drawn on the 3080 Ti, another aspect than asked, a movie that did not finish,
#    a joined client that never joined, a returned file holding the run's token, the import failing
#    twice. A picture drawn at another size of the same aspect is kept as drawn with a scaled copy
#    beside it (<name>_<WxH>.png).
# 3. out/, runner.log and the manifest pulled to C:/dev/review/<name>/; saturn's folder removed, or,
#    when fewer files came back than the manifest lists, kept as ~/shots/kept-<name> for its owner.
# --joined, --tour, --server-args: as the laptops' (828 amended (4), (6), (8), (9)): the server on a
# free loopback port, headless, its sockets checked on loopback; --server-args from the laptops' list.
# --keep-seed NAME TEXT keeps the server's user data as ~/shots/seeds/NAME once TEXT is in its log (a
# test world and the fixed test ids only); --seed-kept NAME starts the server from it.
# A clip (TASK 109 (1)): `--write-movie {out}/<name>.avi --fixed-fps N --quit-after F`, F at most
# MOVIE_MOST_FRAMES (60 s at 30 fps; --quit-after is required), encoded on saturn to <name>.mp4 with
# <name>_sheet.png beside it (16 frames, 4 by 4); its .avi never comes back. A .png target (one
# picture a frame, each sent back) at most MOVIE_MOST_PNG frames. Saturn's disk is read first: under
# SHOT_DISK_FLOOR_GB free the run is not made (exit 7).
# Not on saturn (refused): --repeat, --vsync default, --keep-cache, --warm-from, --gpu-sample,
# --tour-bots, --dry-run; benches stay on the Lenovo. Exit 0: run ok; 1: a fault; 2: a usage fault;
# 6: void; 7: not run (saturn busy: a landing, the queue, a hand run).
set -u
TIMEOUT=""; SIZE=1920x1080; CAMERA=low; WATCH=1; WITH=(); WITH_DIR=""; JOINED=0; SERVER_ARGS=""; SEED=""; SEED_KEPT=""
TOUR=""; TOUR_ONLY=""; TOUR_MINUTES=""; KEEP_SEED=""; KEEP_WHEN=""; HEADLESS=0
while [ $# -gt 0 ]; do
	case "$1" in
		--runner) [ "${2:-}" = saturn ] || { echo "remote_shot_saturn: --runner saturn only"; exit 2; }; shift 2 ;;
		--with) WITH+=("$2"); shift 2 ;;
		--with-dir) WITH_DIR="$2"; shift 2 ;;
		--timeout) TIMEOUT="$2"; shift 2 ;;
		--size) SIZE="$2"; shift 2 ;;
		--camera) CAMERA="$2"; shift 2 ;;
		--watch) case "${2:-}" in on) WATCH=1 ;; off) WATCH=0 ;; *) echo "--watch: on or off"; exit 2 ;; esac; shift 2 ;;
		--screen) [ "${2:-}" = gpu ] || { echo "--screen: gpu only (his desktop session only when Jeff asks to watch live: not built)"; exit 2; }; shift 2 ;;
		--joined) JOINED=1; shift ;;
		--server-args) SERVER_ARGS="$2"; shift 2 ;;
		--seed) SEED="$2"; shift 2 ;;
		--seed-kept) SEED_KEPT="$2"; shift 2 ;;
		--keep-seed) KEEP_SEED="$2"; KEEP_WHEN="${3:-}"; shift 3 ;;
		--headless-client) HEADLESS=1; WATCH=0; shift ;;
		--tour) TOUR="$2"; JOINED=1; shift 2 ;;
		--tour-only) TOUR_ONLY="$2"; shift 2 ;;
		--tour-minutes) TOUR_MINUTES="$2"; shift 2 ;;
		--repeat|--vsync|--warm-from|--tour-bots) echo "$1: not on saturn (the laptops' runners have it)"; exit 2 ;;
		--keep-cache|--gpu-sample|--dry-run) echo "$1: not on saturn (the laptops' runners have it)"; exit 2 ;;
		*) break ;;
	esac
done
usage="usage: remote_shot.sh --runner saturn [--with FILE]... [--with-dir DIR] [--timeout MIN] [--size WxH] [--camera low|high] [--watch on|off] [--joined [--server-args \"ARGS\"] [--seed DIR | --seed-kept NAME] [--keep-seed NAME TEXT] [--headless-client]] [--tour NAME [--tour-only SECTION] [--tour-minutes N]] <sha> <name> [-- <godot args>]"
[ $# -ge 2 ] || { echo "$usage"; exit 2; }
SHA_IN="$1"; NAME="$2"; shift 2
if [ $# -gt 0 ]; then [ "$1" = -- ] || { echo "$usage"; exit 2; }; shift; fi
case "$NAME" in ''|[!a-z0-9]*|*[!a-z0-9_-]*) echo "name: lower-case letters, digits, _ and -, its first a letter or digit"; exit 2 ;; esac
case "$NAME" in kept-*|seeds) echo "name: $NAME is the runner's own"; exit 2 ;; esac
[[ "$SIZE" =~ ^[1-9][0-9]{2,3}x[1-9][0-9]{2,3}$ ]] || { echo "--size: WxH, 100 to 9999 each"; exit 2; }
case "$CAMERA" in low|high) ;; *) echo "--camera: low or high"; exit 2 ;; esac
for a in "$@"; do
	case "$a" in
		--settings*) echo "$a: refused (the runner writes the run's own settings file: --size, --camera)"; exit 2 ;;
		--headless|--fullscreen|--maximized|--windowed|--position*|--resolution*|--path*|--display-driver*|--rendering-driver*|--audio-driver*|--screen*|--disable-vsync|-w|--log-file*)
			echo "$a: refused (the runner sets the screen, the window, the path, the logs and the audio)"; exit 2 ;;
		*tests/*_test.tscn*) echo "$a: refused (a test scene runs through the gate, not a picture run)"; exit 2 ;;
	esac
done
# Joined (828 amended (4)'s rules): the server's args from the laptops' list only; a seed only beside --joined.
if [ -n "$SERVER_ARGS$SEED$SEED_KEPT$KEEP_SEED" ] || [ "$HEADLESS" = 1 ]; then
	[ "$JOINED" = 1 ] || { echo "--server-args, --seed, --seed-kept, --keep-seed and --headless-client go with --joined"; exit 2; }
fi
for arg in $SERVER_ARGS; do
	case "$arg" in
		--hour=*|--map=*|--day-minutes=*|--weather=*|--season=*|--season-days=*|--max-players=*|--no-companions|--still-monsters|--builder-stub) ;;
		--test-foe=*|--sought-first|--test-hp|--test-visitor=pedlar) [ -n "$TOUR" ] || { echo "--server-args $arg: only with --tour"; exit 2; } ;;
		--builders=*) [[ "${arg#--builders=}" =~ ^(70a70000-0000-4000-8000-00000000000[0-9],?)+$ ]] || { echo "$arg: fixed test ids only"; exit 2; } ;;
		*) echo "--server-args $arg: refused (the laptops' list: --hour, --map, --day-minutes, --weather, --season, --season-days, --max-players, --no-companions, --still-monsters, --builder-stub, --builders=<test ids>)"; exit 2 ;;
	esac
	case "$arg" in *[!A-Za-z0-9=,._:-]*) echo "--server-args $arg: refused (a character the list never has)"; exit 2 ;; esac
done
if [ "$JOINED" = 1 ]; then
	for a in "$@"; do
		case "$a" in --host|--client|--server|--address*|--port*|--bind*) echo "$a: refused (a joined run joins its own server on 127.0.0.1; the runner names the mode, address and port)"; exit 2 ;; esac
		case "$a" in --player-id=*) [[ "${a#--player-id=}" =~ ^70a70000-0000-4000-8000-00000000000[0-9]$ ]] || { echo "$a: fixed test ids only"; exit 2; } ;; esac
	done
fi
[ -z "$SEED" ] || [ -z "$SEED_KEPT" ] || { echo "--seed and --seed-kept: one seed"; exit 2; }
[ -z "$SEED" ] || [ -d "$SEED" ] || { echo "--seed: $SEED is not a folder"; exit 2; }
[ -z "$SEED_KEPT" ] || [[ "$SEED_KEPT" =~ ^[a-z0-9_]+$ ]] || { echo "--seed-kept NAME: a-z, 0-9 and _"; exit 2; }
[ -z "$KEEP_SEED" ] || { [[ "$KEEP_SEED" =~ ^[a-z0-9_]+$ ]] && [ -n "$KEEP_WHEN" ]; } || { echo "--keep-seed NAME TEXT: NAME of a-z, 0-9 and _, TEXT a line the server logs"; exit 2; }
if [ -n "$TOUR" ]; then
	case "$TOUR$TOUR_ONLY" in *[!a-z0-9_]*) echo "--tour, --tour-only: a-z, 0-9 and _"; exit 2 ;; esac
	[ $# -eq 0 ] || { echo "$1: refused (a tour's args come from the runner: --tour-only, --tour-minutes, --server-args)"; exit 2; }
	TOUR_MINUTES="${TOUR_MINUTES:-20}"
	case "$TOUR_MINUTES" in [1-9]|[1-5][0-9]|60) ;; *) echo "--tour-minutes: 1 to 60"; exit 2 ;; esac
	TIMEOUT="${TIMEOUT:-$((TOUR_MINUTES + 5))}"
elif [ -n "$TOUR_ONLY$TOUR_MINUTES" ]; then
	echo "--tour-only, --tour-minutes: only with --tour"; exit 2
fi
TIMEOUT="${TIMEOUT:-15}"
# A clip's caps (TASK 109 (1)), read before saturn is touched.
MOVIE_MOST_FRAMES=1800; MOVIE_MOST_PNG=120; SHOT_DISK_FLOOR_GB=40
# (The test's own floor only when its saturn is a folder here.)
floor_gb=$SHOT_DISK_FLOOR_GB
[ -n "${PSYKINETIC_REMOTE_HERE:-}" ] && floor_gb="${PSYKINETIC_SHOT_TEST_FLOOR_GB:-$SHOT_DISK_FLOOR_GB}"
case "$floor_gb" in ''|*[!0-9]*) echo "PSYKINETIC_SHOT_TEST_FLOOR_GB: a whole number"; exit 2 ;; esac
movie=""; quit_after=""; prev=""
for a in "$@"; do
	case "$a" in --write-movie=*|--quit-after=*) echo "$a: give it as two words (${a%%=*} <value>)"; exit 2 ;; esac
	[ "$prev" = --write-movie ] && movie="$a"
	[ "$prev" = --quit-after ] && quit_after="$a"
	prev="$a"
done
if [ -n "$movie" ]; then
	case "$movie" in *.avi) most=$MOVIE_MOST_FRAMES ;; *.png) most=$MOVIE_MOST_PNG ;; *) echo "--write-movie $movie: .avi (a clip) or .png (frames) only"; exit 2 ;; esac
	case "$quit_after" in ''|*[!0-9]*) echo "--write-movie needs --quit-after <frames> (at most $most)"; exit 2 ;; esac
	[ "$quit_after" -ge 1 ] && [ "$quit_after" -le "$most" ] || { echo "--quit-after $quit_after: at most $most frames for a ${movie##*.} movie"; exit 2; }
fi
case "$TIMEOUT" in [1-9]|[1-9][0-9]) ;; *) echo "--timeout: 1 to 99 minutes"; exit 2 ;; esac

cd "$(dirname "$0")/.." || exit 1
here="$(pwd)"
tree="${PSYKINETIC_TREE:-$(basename "$here")}"
SHA="$(git rev-parse --verify -q "$SHA_IN^{commit}")" || { echo "no commit $SHA_IN here"; exit 2; }
if [ -n "$TOUR" ]; then
	sent=0; for file in "${WITH[@]}"; do [ "$file" = "tests/tour/tours/$TOUR.gd" ] && sent=1; done
	git cat-file -e "$SHA:tests/tour/tours/$TOUR.gd" 2>/dev/null || [ $sent = 1 ] || { echo "--tour $TOUR: no tests/tour/tours/$TOUR.gd at $SHA (commit it, or send it --with)"; exit 2; }
fi
# The --with files checked before saturn is touched (828): each a file named on the line, under its
# folder, never a credential, a token or the box's.
WITH_DIR="${WITH_DIR:-$here}"
[ -d "$WITH_DIR" ] || { echo "--with-dir: $WITH_DIR is not a folder"; exit 2; }
TOKEN_RE='(api[_-]?key|token|secret|password|passwd|private key)[^a-z]{0,4}[:=]'
filtered() {  # file shown-as
	case "$(basename "$1" | tr 'A-Z' 'a-z')" in
		.env*|*.env|*.key|*.pem|*.pfx|*.p12|id_*|*token*|*secret*|*credential*|*password*|*freesound*|override.cfg|project.godot|world.json|mind.log|*.jsonl)
			echo "$2: refused (a credential, a token or the box's: never sent)"; return 1 ;;
	esac
	if grep -qaiE "$TOKEN_RE" "$1"; then echo "$2: refused (it holds what reads as a key or a token)"; return 1; fi
}
for file in "${WITH[@]}"; do
	case "/$file/" in */../*|//*) echo "--with $file: a path under --with-dir, never out of it"; exit 2 ;; esac
	[ -f "$WITH_DIR/$file" ] || { echo "--with $file: no such file under $WITH_DIR (a file named on the line, not a folder or a glob)"; exit 2; }
	filtered "$WITH_DIR/$file" "--with $file" || exit 2
done
if [ -n "$SEED" ]; then
	# A seed holds only a test player's state.
	while IFS= read -r -d '' f; do filtered "$f" "--seed ${f#"$SEED"/}" || exit 2; done < <(find "$SEED" -type f -print0)
	if grep -r -a -o -h -E '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "$SEED" | grep -v -E '^70a70000-0000-4000-8000-[0-9]{12}$' | grep -q .; then
		echo "--seed: an id that is not a fixed test id: refused"; exit 2
	fi
fi
REVIEW="${PSYKINETIC_SHOT_REVIEW:-/c/dev/review}/$NAME"
[ -e "$REVIEW" ] && { echo "$REVIEW exists: pick another name"; exit 2; }
RUN_SCRIPT="$here/tools/remote_shot_saturn_run.sh"
[ -f "$RUN_SCRIPT" ] || { echo "no tools/remote_shot_saturn_run.sh here"; exit 1; }
SENT_SHA="$(sha256sum "$RUN_SCRIPT" | cut -c1-64)"
LIMIT=$((TIMEOUT + 20))

# Saturn, or (tests/remote_shot_saturn_test.sh) a folder here standing for its HOME.
HOST="${PSYKINETIC_REMOTE_HOST:-jequig@saturn}"
SSH=(ssh -o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 -o ServerAliveCountMax=4 "$HOST")
on_saturn() {
	if [ -n "${PSYKINETIC_REMOTE_HERE:-}" ]; then HOME="$PSYKINETIC_REMOTE_HERE" bash -c "$1"; else "${SSH[@]}" "$1"; fi
}
send() {
	if [ -n "${PSYKINETIC_REMOTE_HERE:-}" ]; then cp "$1" "$PSYKINETIC_REMOTE_HERE/shots/$NAME/in/$2"
	else timeout 300 scp -o BatchMode=yes -o ConnectTimeout=8 -q "$1" "$HOST:shots/$NAME/in/$2"; fi
}
tmp="$(mktemp -d -t psykinetic-shot.XXXXXX)" || exit 1
trap 'rm -rf "$tmp"; git update-ref -d "refs/shots/$NAME" 2>/dev/null' EXIT

# 1. Its folder there, fresh; a hand run's mark or a folder of that name refuses it.
seed_line=""
[ -n "$SEED_KEPT" ] && seed_line="cp \"\$S/seeds/$SEED_KEPT/seed.tar\" \"\$S/$NAME/in/seed.tar\" 2>/dev/null || { rm -rf \"\$S/$NAME\"; echo \"--seed-kept: no seed ~/shots/seeds/$SEED_KEPT on saturn\"; exit 2; }"
there="$(on_saturn "set -u
S=\"\$HOME/shots\"; mkdir -p \"\$S\" || exit 1
if [ -d \"\$S/.busy\" ]; then echo \"saturn busy: a hand run holds ~/shots/.busy (\$(cat \"\$S/.busy/by.txt\" 2>/dev/null)): not run\"; exit 7; fi
free_kb=\$(df -Pk \"\$HOME\" | awk 'NR == 2 { print \$4 }')
[ \"\${free_kb:-0}\" -ge $(( floor_gb * 1048576 )) ] || { echo \"saturn's disk has \$(( \${free_kb:-0} / 1048576 )) GB free, under $floor_gb: not run\"; exit 7; }
for f in \"\$S/$NAME\" \"\$S/kept-$NAME\"; do [ -e \"\$f\" ] && { echo \"~/\${f#\$HOME/} is on saturn already: pick another name\"; exit 2; }; done
mkdir -p \"\$S/$NAME/in\" || exit 1
$seed_line
git -C \"\$HOME/psykinetic\" cat-file -e $SHA^{commit} 2>/dev/null && echo has
git -C \"\$HOME/psykinetic\" for-each-ref --format='have %(objectname)' refs/heads refs/land refs/jobs
exit 0" 2>&1)"; code=$?
if [ $code != 0 ]; then
	printf '%s\n' "$there" | grep -v '^have ' | grep . || echo "remote_shot_saturn: saturn does not answer (exit $code): not run"
	[ $code = 7 ] || [ $code = 2 ] || code=7
	exit $code
fi
clear_there() { on_saturn "rm -rf \"\$HOME/shots/$NAME\""; }
fail_send() { echo "remote_shot_saturn: $1: not run"; clear_there; exit 1; }
if ! printf '%s\n' "$there" | grep -qx has; then
	# Only what saturn lacks: every commit it names that this checkout knows is left out.
	known=""
	for each in $(printf '%s\n' "$there" | sed -n 's/^have //p' | sort -u); do
		git cat-file -e "$each^{commit}" 2>/dev/null && known="$known ^$each"
	done
	git update-ref "refs/shots/$NAME" "$SHA" || fail_send "no ref for the bundle"
	git bundle create "$tmp/commits.bundle" "refs/shots/$NAME" $known >"$tmp/bundle.log" 2>&1 || { cat "$tmp/bundle.log"; fail_send "$SHA did not bundle"; }
	git update-ref -d "refs/shots/$NAME"
	send "$tmp/commits.bundle" commits.bundle || fail_send "the bundle did not reach saturn"
fi
if [ ${#WITH[@]} -gt 0 ]; then
	tar -C "$WITH_DIR" -cf "$tmp/with.tar" "${WITH[@]}" && send "$tmp/with.tar" with.tar || fail_send "the --with files did not reach saturn"
fi
if [ -n "$SEED" ]; then
	tar -C "$SEED" -cf "$tmp/seed.tar" . && send "$tmp/seed.tar" seed.tar || fail_send "the seed did not reach saturn"
fi
send "$RUN_SCRIPT" run.sh || fail_send "the run script did not reach saturn"
echo "remote_shot_saturn: $tree's run $NAME at ${SHA:0:12}$([ -f "$tmp/commits.bundle" ] && echo " (bundled)"), ${#WITH[@]} file(s) with it, limit $LIMIT min"

# 2. Its ticket, then the run.
# The game's own limit is --timeout; the run's (its imports, its server, its pull) is 20 minutes over it.
RUN=(--sha "$SHA" --size "$SIZE" --limit "$TIMEOUT" --camera "$CAMERA" --watch "$WATCH")
[ "$JOINED" = 1 ] && RUN+=(--joined --server-args "$SERVER_ARGS")
[ -n "$TOUR" ] && RUN+=(--tour "$TOUR" --tour-only "$TOUR_ONLY" --tour-minutes "$TOUR_MINUTES")
[ "$HEADLESS" = 1 ] && RUN+=(--headless-client)
[ -n "$KEEP_SEED" ] && RUN+=(--keep-seed "$KEEP_SEED" --keep-when "$KEEP_WHEN")
PSYKINETIC_TREE="$tree" bash tools/remote_jobs.sh shot --tree "$tree" --limit $((LIMIT * 60 + 60)) -- "$NAME" "${RUN[@]}" -- "$@" | tee "$tmp/run.out"
code="${PIPESTATUS[0]}"
case "$code" in
	124) if grep -q "godot: exit 124 " "$tmp/run.out"; then echo "remote_shot_saturn: timeout's 124: the game passed its --timeout ($TIMEOUT min)"
		else echo "remote_shot_saturn: timeout's 124: the run passed its limit ($((LIMIT * 60 + 60)) s)"; fi ;;
	*) echo "remote_shot_saturn: run exit $code" ;;
esac
if ! grep -q " run $NAME at " "$tmp/run.out"; then
	# It never started: the queue, a landing or a fault before its first line; nothing to pull.
	clear_there
	grep -q "queue waited out\|yields to a landing" "$tmp/run.out" && { echo "remote_shot_saturn: saturn busy: not run"; exit 7; }
	[ "$code" = 0 ] && code=1
	exit "$code"
fi

# 3. Back here: out/, runner.log and the manifest; then saturn's folder. A movie's .avi frames never
# come back or stay: a run cut short leaves them, so they go first (TASK 109 (1)).
on_saturn "find \"\$HOME/shots/$NAME/out\" -name '*.avi' -delete 2>/dev/null"
mkdir -p "$REVIEW"
if on_saturn "tar -C \"\$HOME/shots/$NAME\" -cf - out runner.log manifest.txt" 2>/dev/null | tar -xf - -C "$REVIEW"; then
	want=-1; [ -f "$REVIEW/manifest.txt" ] && want=$(wc -l <"$REVIEW/manifest.txt" | tr -d ' ')
	got=$(cd "$REVIEW/out" 2>/dev/null && find . -type f | wc -l | tr -d ' ')
	ran="$(sed -n 's/.*runner: sha256 \([0-9a-f]*\)$/\1/p' "$REVIEW/runner.log" | tail -1)"
	[ "$ran" = "$SENT_SHA" ] || { echo "remote_shot_saturn: the run script that ran ($ran) is not the one sent ($SENT_SHA): void"; code=6; }
	if [ "$want" = "$got" ]; then
		echo "remote_shot_saturn: $got files back in $REVIEW"; clear_there
	else
		on_saturn "mv \"\$HOME/shots/$NAME\" \"\$HOME/shots/kept-$NAME\""
		echo "remote_shot_saturn: $got of $want files back: saturn's copy kept as ~/shots/kept-$NAME (its owner pulls it again)"
		[ "$code" = 0 ] && code=1
	fi
else
	on_saturn "mv \"\$HOME/shots/$NAME\" \"\$HOME/shots/kept-$NAME\"" 2>/dev/null
	echo "remote_shot_saturn: the pull-back failed: saturn's copy kept as ~/shots/kept-$NAME"
	[ "$code" = 0 ] && code=1
fi
exit "$code"
