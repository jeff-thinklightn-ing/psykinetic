#!/usr/bin/env bash
# The saturn side of a picture run (TASK 70; tools/remote_shot_saturn.sh lays it in ~/shots/<name>/in/
# and tools/remote_jobs.sh's shot verb starts it there once its ledger ticket is held, in that job's
# own session: a lost connection ends the session, and this run with it). Nobody runs it by hand.
#   bash in/run.sh --sha SHA --size WxH --limit MIN [--camera low|high] [--watch 1|0] [--joined]
#     [--server-args "ARGS"] [--tour NAME [--tour-only SECTION] [--tour-minutes N]] [--headless-client]
#     [--keep-seed NAME --keep-when TEXT] -- <godot args>
# Everything it writes is under its folder (~/shots/<name>/), but a seed kept (~/shots/seeds/NAME).
# It leaves out/ (stills, clips as .mp4, godot.log, the imports' logs, server.log, report.md),
# runner.log and manifest.txt for the PC to pull. Exit 0: run ok; 1: a fault; 2: a usage fault;
# 6: void (each cause said in runner.log's VOID line); 7: a landing held saturn 15 minutes before a
# Godot start.
set -u
SHA=""; SIZE=""; LIMIT=""; CAMERA=low; WATCH=1; JOINED=0; SERVER_ARGS=""; TOUR=""; TOUR_ONLY=""; TOUR_MINUTES=20
HEADLESS=0; KEEP_SEED=""; KEEP_WHEN=""
while [ $# -gt 0 ]; do
	case "$1" in
		--sha) SHA="$2"; shift 2 ;;
		--size) SIZE="$2"; shift 2 ;;
		--limit) LIMIT="$2"; shift 2 ;;
		--camera) CAMERA="$2"; shift 2 ;;
		--watch) WATCH="$2"; shift 2 ;;
		--joined) JOINED=1; shift ;;
		--server-args) SERVER_ARGS="$2"; shift 2 ;;
		--tour) TOUR="$2"; shift 2 ;;
		--tour-only) TOUR_ONLY="$2"; shift 2 ;;
		--tour-minutes) TOUR_MINUTES="$2"; shift 2 ;;
		--headless-client) HEADLESS=1; WATCH=0; shift ;;
		--keep-seed) KEEP_SEED="$2"; shift 2 ;;
		--keep-when) KEEP_WHEN="$2"; shift 2 ;;
		--) shift; break ;;
		*) echo "run.sh: $1: no such option"; exit 2 ;;
	esac
done
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]] && [[ "$SIZE" =~ ^[0-9]+x[0-9]+$ ]] && [[ "$LIMIT" =~ ^[0-9]+$ ]] && [[ "$TOUR_MINUTES" =~ ^[0-9]+$ ]] \
	&& [[ "$CAMERA" =~ ^(low|high)$ ]] && [[ "$TOUR$TOUR_ONLY$KEEP_SEED" =~ ^[a-z0-9_]*$ ]] || { echo "run.sh: a malformed run line"; exit 2; }
W="${SIZE%x*}"; H="${SIZE#*x}"
R="$(pwd)"
NAME="$(basename "$R")"
mkdir -p out data config
GODOT="$HOME/godot/Godot_v4.7.2-stable_linux.x86_64"
LOG="$R/runner.log"
say() { echo "$(date '+%H:%M:%S') $*" | tee -a "$LOG"; }
NPROC="$(nproc 2>/dev/null || echo 8)"
LAST4="$((NPROC - 4))-$((NPROC - 1))"

# Every process under pid [param 1], by /proc's parent field (never by name or pattern).
descendants() {
	local top="$1" p s pp found=1 have=" $1 "
	local all=""
	for p in /proc/[0-9]*; do
		s="$(cat "$p/stat" 2>/dev/null)" || continue
		s="${s##*) }"; set -- $s
		all="$all ${p#/proc/}:$2"
	done
	while [ "$found" = 1 ]; do
		found=0
		for each in $all; do
			case "$have" in *" ${each#*:} "*) case "$have" in *" ${each%%:*} "*) ;; *) have="$have${each%%:*} "; found=1 ;; esac ;; esac
		done
	done
	for p in $have; do [ "$p" != "$top" ] && printf '%s ' "$p"; done
}
# The direct child of [param 1] (timeout's, the Godot it ran), or [param 1] itself.
child_of() {
	local parent="$1" p s
	for p in /proc/[0-9]*; do
		s="$(cat "$p/stat" 2>/dev/null)" || continue
		s="${s##*) }"; set -- $s
		[ "$2" = "$parent" ] && { echo "${p#/proc/}"; return; }
	done
	echo "$parent"
}
# A PNG's size from its header (IHDR's width and height), "WxH".
png_size() { od -An -tu1 -j16 -N8 "$1" 2>/dev/null | awk '{ printf "%dx%d", $1 * 16777216 + $2 * 65536 + $3 * 256 + $4, $5 * 16777216 + $6 * 65536 + $7 * 256 + $8 }'; }

GPID=""; FPID=""; SPID=""; NPID=""; void=""; APORT=""
finish() {
	[ -n "$NPID" ] && kill -TERM "$NPID" 2>/dev/null
	[ -n "$FPID" ] && kill -INT "$FPID" 2>/dev/null
	[ -n "$GPID" ] && kill -TERM "$GPID" 2>/dev/null
	[ -n "$SPID" ] && kill -TERM "$SPID" 2>/dev/null
	rm -f "$R/running"
	# Whatever this run started that is still up, by its pid.
	left="$(descendants $$)"
	[ -n "$left" ] && kill -TERM $left 2>/dev/null
	rm -rf "$R/tree" "$R/git" "$R/data" "$R/config" "$R/server_data" "$R/server_config"
	[ -f "$R/manifest.txt" ] || ( cd "$R/out" 2>/dev/null && find . -type f -printf '%s %P\n' | sort -k2 > ../manifest.txt )
}
trap finish EXIT
trap 'exit 143' TERM HUP INT
touch "$R/running"

# A landing first: each Godot start waits out ~/land/.busy, 15 minutes at most.
landing_free() {
	local n=0
	while [ -e "$HOME/land/.busy" ]; do
		[ "$n" = 0 ] && say "waits: a landing holds saturn's slot"
		sleep 20; n=$((n + 1))
		[ "$n" -ge 45 ] && { say "saturn busy: a landing, 15 minutes: refused (exit 7)"; exit 7; }
	done
}
# A landing that starts mid-run: what this run started to nice 10 and the last 4 threads, once.
(
	while [ -e "$R/running" ]; do
		if [ -e "$HOME/land/.busy" ] && [ ! -e "$R/yielded" ]; then
			touch "$R/yielded"
			for p in $(descendants $$); do renice -n 10 -p "$p" >/dev/null 2>&1; taskset -a -cp "$LAST4" "$p" >/dev/null 2>&1; done
			echo "$(date '+%H:%M:%S') a landing started: this run at nice 10 on threads $LAST4" >>"$LOG"
		fi
		sleep 10
	done
) &

export XDG_DATA_HOME="$R/data" XDG_CONFIG_HOME="$R/config"
export PSYKINETIC_LLM_URL=http://127.0.0.1:9/api/chat
unset PSYKINETIC_LLM_MODEL PSYKINETIC_VOICE_URL PSYKINETIC_VOICE_MODEL WAYLAND_DISPLAY
export DISPLAY=:99

say "run $NAME at $SHA, $SIZE, limit $LIMIT min, screen gpu (:99), camera $CAMERA, watch $([ "$WATCH" = 1 ] && echo on || echo off)"
# Another picture run on :99 when this one started (TASK 109 C: two at once): no watch, which would
# record both games' windows; the picture itself is the game's own and is not touched.
if [ -n "${PSYKINETIC_SHOT_BESIDE:-}" ] && [ "$WATCH" = 1 ]; then WATCH=0; say "watch: off (another picture run on :99 at the start)"; fi
say "runner: sha256 $(sha256sum "$R/in/run.sh" | cut -c1-64)"

# The checkout: a plain archive of the sha, from saturn's clone when it has it, else from the
# bundle sent (fetched into a store of the run's own, the clone's objects its alternate).
GD="$HOME/psykinetic/.git"
if [ -f in/commits.bundle ]; then
	# (The clone's store as git itself names it, so the alternate reads on any git.)
	git init -q --bare "$R/git" && echo "$(git -C "$HOME/psykinetic" rev-parse --path-format=absolute --git-common-dir)/objects" > "$R/git/objects/info/alternates"
	git --git-dir="$R/git" fetch -q in/commits.bundle "+refs/shots/$NAME:refs/heads/run" || { say "the bundle did not fetch"; exit 1; }
	GD="$R/git"
fi
git --git-dir="$GD" cat-file -e "$SHA^{commit}" 2>/dev/null || { say "saturn does not have $SHA"; exit 1; }
mkdir -p tree && git --git-dir="$GD" archive "$SHA" | tar -x -C tree || { say "could not lay $SHA"; exit 1; }
if [ -f in/with.tar ]; then tar -xf in/with.tar -C tree && say "with: $(tar -tf in/with.tar | grep -v '/$' | tr '\n' ' ')"; fi

landing_free
t0=$(date +%s)
# Two imports, as a landing's prepare: the first meets every file; a first import's crash
# (12-14: one exit 139 in seven runs) is said by name and the second runs; the second failing
# voids the run, not the commit.
for i in 1 2; do
	timeout 1200 nice -n 5 "$GODOT" --headless --audio-driver Dummy --path tree --log-file "$R/out/import$i.log" --import > /dev/null 2>&1 < /dev/null
	ic=$?
	say "import $i: exit $ic$([ $ic = 139 ] && echo " (Godot crashed: segfault)"), $(grep -c 'SCRIPT ERROR' "out/import$i.log") SCRIPT ERROR"
done
if [ "$ic" != 0 ]; then
	say "VOID: the second import failed too (exit $ic): saturn's import, not the commit's"
	exit 6
fi
say "imports: $(( $(date +%s) - t0 )) s"

# The game args: {out} is the run's out folder; a game run that names no mode hosts on loopback.
ARGS=()
movie_asked=0
for a in "$@"; do
	b="${a//\{out\}/$R/out}"
	ARGS+=("$b")
	# A folder an arg names under out/ is made first (the movie maker's frames need theirs).
	case "$b" in "$R/out/"*/*) mkdir -p "$(dirname "$b")" ;; esac
	[ "$a" = --write-movie ] && movie_asked=1
done
scene=0; mode=0; after=0
for a in "${ARGS[@]}"; do
	case "$a" in *.tscn) scene=1 ;; --) after=1 ;; --host|--client|--server|--tour*) [ $after = 1 ] && mode=1 ;; esac
done
TOKEN=""
if [ "$JOINED" = 1 ]; then
	# Joined (828 amended (4) on saturn): a headless server of the run's own on a free loopback
	# port, its own user data (a fresh world, or the seed sent), this run's own token in the
	# environment only (690: never on a command line, in a file or a log); every socket it holds
	# checked on loopback; then the game joins it as a client.
	[ $mode = 1 ] && { say "a joined run names no mode of its own: refused"; exit 2; }
	PORT="$(python3 -c 'import socket; s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
	TOKEN="$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
	export PSYKINETIC_TOKEN="$TOKEN"
	mkdir -p server_data server_config
	if [ -f in/seed.tar ]; then
		tar -xf in/seed.tar -C server_data && say "seeded: $(tar -tf in/seed.tar | grep -v '/$' | sed 's|.*/||' | sort | uniq -c | tr -s ' \n' ' ')"
	fi
	read -r -a SARGS <<< "$SERVER_ARGS"
	# A run that keeps a seed or starts from one: the server's state file in its own user data (a
	# tour's server has none otherwise), so the seed holds the world and its players.
	if [ -n "$KEEP_SEED" ] || [ -f in/seed.tar ]; then
		SARGS+=("--state=user://tour_state.json")
		say "server state: user://tour_state.json$([ -f server_data/godot/app_userdata/Psykinetic/tour_state.json ] && echo ", from the seed")"
	fi
	if [ -n "$TOUR" ]; then
		# A tour (828 amended (6), (8), (9)): its server laid as the box's, marked as a test's, Regen's
		# overlay its own; its admin console on a free loopback port for the bot's setup; the client is
		# tour.sh's own, at tests/tour/tour.tscn, as the fixed test player.
		APORT="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
		SARGS+=(--regenerate "--run-marker=tour-$NAME" "--overlay-dir=user://tour_overlay/" "--admin-port=$APORT")
		[ -f "tree/tests/tour/tours/$TOUR.gd" ] || { say "VOID: no tour tests/tour/tours/$TOUR.gd at $SHA or sent"; exit 6; }
		ARGS=(--scene res://tests/tour/tour.tscn -- --name=Tourbot --player-id=70a70000-0000-4000-8000-000000000001
			"--tour=$TOUR" "--tour-out=$R/out" "--tour-minutes=$TOUR_MINUTES" "--test-exit-after=$((TOUR_MINUTES * 60 + 250))" --tour-phase=1)
		after=1
		export TOUR_ONLY
		say "tour: $TOUR$([ -n "$TOUR_ONLY" ] && echo ", section $TOUR_ONLY"), $TOUR_MINUTES min"
	fi
	landing_free
	XDG_DATA_HOME="$R/server_data" XDG_CONFIG_HOME="$R/server_config" timeout "$((LIMIT * 60))" nice -n 5 "$GODOT" --headless --audio-driver Dummy \
		--path tree --log-file "$R/out/server.log" -- --server --bind=127.0.0.1 --port="$PORT" "${SARGS[@]}" > out/server_stdout.log 2>&1 < /dev/null &
	SPID=$!
	n=0
	until grep -q "\[net\] server listening on port $PORT" out/server.log 2>/dev/null && { [ -z "$APORT" ] || grep -q "\[admin\] console on 127.0.0.1:$APORT" out/server.log; }; do
		kill -0 "$SPID" 2>/dev/null || { say "VOID: the server exited before it listened"; exit 6; }
		sleep 0.5; n=$((n + 1)); [ $n -ge 180 ] && { say "VOID: the server never listened (90 s)"; exit 6; }
	done
	gpid="$(child_of "$SPID")"
	# (ss -H: State, Recv-Q, Send-Q, Local, Peer: the local address is the fourth column for both.)
	ends="$(ss -H -lnup 2>/dev/null | grep "pid=$gpid," | awk '{print $4}'; ss -H -ltnp 2>/dev/null | grep "pid=$gpid," | awk '{print $4}')"
	wide="$(echo "$ends" | grep -v -E '^(127\.0\.0\.1|\[::1\]|\[::ffff:127\.0\.0\.1\]):' | grep . )"
	say "joined: server pid $gpid on 127.0.0.1:$PORT, args: ${SERVER_ARGS:-none}, listening after $((n / 2)) s; sockets: $(echo $ends)"
	[ -n "$wide" ] && { say "VOID: the server listened beyond loopback ($(echo $wide)): stopped"; exit 6; }
	[ -z "$ends" ] && { say "VOID: the server's sockets not found: stopped"; exit 6; }
	# A seed kept (the coordinator's TASK 66 ruling (3)): once KEEP_WHEN is in the server's log, its
	# user data after the next snapshot (every 3 s: 6 s catches one) goes to ~/shots/seeds/KEEP_SEED/
	# seed.tar, the form --seed-kept sends. A local test world and the fixed test players only: a file
	# holding the token, or an id outside 70a70000-0000-4000-8000-<12 digits>, keeps nothing.
	if [ -n "$KEEP_SEED" ]; then
		(
			while sleep 5; do
				[ -e "$R/running" ] || exit 0
				grep -q -F -- "$KEEP_WHEN" out/server.log 2>/dev/null && break
			done
			say "seed: \"$KEEP_WHEN\" in the server's log; kept after the next snapshot (${KEEP_AFTER:-6} s)"
			sleep "${KEEP_AFTER:-6}"
			S="$HOME/shots/seeds/$KEEP_SEED"
			rm -rf "$S.new"; mkdir -p "$S.new"
			tar -C "$R/server_data" -cf "$S.new/seed.tar" .
			# The token from the environment, never on grep's line (690: never on a command line).
			if tar -xOf "$S.new/seed.tar" | grep -q -a -F -f <(printenv PSYKINETIC_TOKEN); then rm -rf "$S.new"; say "seed: NOT kept: a file held the run's token"; exit 0; fi
			bad="$(tar -xOf "$S.new/seed.tar" | grep -a -o -E '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | sort -u | grep -v -E '^70a70000-0000-4000-8000-[0-9]{12}$' | head -3)"
			if [ -n "$bad" ]; then rm -rf "$S.new"; say "seed: NOT kept: ids outside the test ids ($(echo $bad))"; exit 0; fi
			rm -rf "$S"; mv "$S.new" "$S"
			say "seed: kept in ~/shots/seeds/$KEEP_SEED, $(du -sh "$S/seed.tar" | cut -f1), $(tar -tf "$S/seed.tar" | grep -v '/$' | wc -l) files"
		) &
	fi
	[ $after = 0 ] && ARGS+=(--)
	ARGS+=(--client --address=127.0.0.1 --port="$PORT")
	[ -n "$APORT" ] && ARGS+=("--tour-admin=$APORT")
elif [ $scene = 0 ] && [ $mode = 0 ]; then
	[ $after = 0 ] && ARGS+=(--)
	ARGS+=(--host --bind=127.0.0.1)
	say "no mode named: --host --bind=127.0.0.1 added"
fi

# The run's own settings file (Net's --settings): the window at the size asked (Net sets the window
# from it before the first frame; :99 gave --resolution and override.cfg 1920x1080 whatever was
# asked, 12-14) and the camera a new player gets with a settings file (low; 623 amended), or high.
printf 'window_width=%s\nwindow_height=%s\n%s' "$W" "$H" "$([ "$CAMERA" = high ] && echo 'camera=high')" > "$R/settings.cfg"
dashed=0; for a in "${ARGS[@]}"; do [ "$a" = -- ] && dashed=1; done
[ $dashed = 1 ] || ARGS+=(--)
ARGS+=("--settings=$R/settings.cfg")
say "settings: window ${W}x${H}, camera $CAMERA"
landing_free
# A headless client (the coordinator's TASK 66 fallback, a tour run to a seed): no window, no watch,
# no stills; the device and size checks are not asked of it.
if [ "$HEADLESS" = 1 ]; then
	say "godot (headless client): --headless --audio-driver Dummy --path tree ${ARGS[*]}"
	DRAW=(--headless --audio-driver Dummy)
else
	say "godot: --display-driver x11 --rendering-driver vulkan --audio-driver Dummy --disable-vsync --position 0,0 --path tree ${ARGS[*]}"
	DRAW=(--display-driver x11 --rendering-driver vulkan --audio-driver Dummy --disable-vsync --position 0,0)
fi
t0=$(date +%s)
timeout "$((LIMIT * 60))" nice -n 5 "$GODOT" "${DRAW[@]}" --path tree "${ARGS[@]}" > out/godot.log 2>&1 < /dev/null &
GPID=$!
if [ "$WATCH" = 1 ]; then
	# What :99 shows, for the run's watcher (the coordinator's (1)): 2 frames a second, 640 wide.
	sleep 3
	nice -n 10 ffmpeg -loglevel error -y -f x11grab -framerate 2 -video_size 1920x1080 -i :99.0+0,0 \
		-vf scale=640:-2 -c:v libx264 -preset veryfast -pix_fmt yuv420p out/watch.mp4 < /dev/null > out/watch.log 2>&1 &
	FPID=$!
	# Another picture run that starts during this one draws on the same :99 (TASK 109 C): from its
	# admission the watch stops, keeping what it had (this run's window alone), and the log says when.
	if [ -n "${PSYKINETIC_SHOT_TICKET:-}" ]; then
		rm -f "$R/beside_began"
		( while kill -0 "$GPID" 2>/dev/null; do
			for t in "$(dirname "$PSYKINETIC_SHOT_TICKET")"/*-shot-*; do
				[ "$t" = "$PSYKINETIC_SHOT_TICKET" ] && continue
				st=""; read -r st _ <"$t" 2>/dev/null
				if [ "$st" = run ]; then
					echo "$(date +%T) $(( $(date +%s) - t0 ))" >"$R/beside_began"
					kill -INT "$FPID" 2>/dev/null
					exit 0
				fi
			done
			sleep 2
		done ) &
		NPID=$!
	fi
fi
wait "$GPID"; code=$?
GPID=""
if [ -n "$NPID" ]; then kill -TERM "$NPID" 2>/dev/null; wait "$NPID" 2>/dev/null; NPID=""; fi
if [ -f "$R/beside_began" ]; then
	read -r at into <"$R/beside_began"; rm -f "$R/beside_began"
	say "watch: another picture run began on :99 at $at, $into s into this run: the watch stopped there and holds this run's window alone; the stills and the clip are this run's own"
fi
secs=$(( $(date +%s) - t0 ))
if [ -n "$FPID" ]; then
	kill -INT "$FPID" 2>/dev/null; wait "$FPID" 2>/dev/null; FPID=""
	say "watch.mp4: $(stat -c %s out/watch.mp4 2>/dev/null || echo 0) bytes"
fi
say "godot: exit $code in $secs s$([ "$code" = 124 ] && echo " (timeout's 124: the run passed its limit)")"
if [ -n "$SPID" ]; then
	kill -TERM "$SPID" 2>/dev/null; wait "$SPID" 2>/dev/null; SPID=""
	if grep -q -E '\[net\] (connected|joined)' out/godot.log; then
		say "joined: the client joined the server"
	else
		say "joined: the client NEVER joined the server"; void="$void the client never joined;"
	fi
	[ -n "$TOUR" ] && say "tour verdict: $(head -1 out/report.md 2>/dev/null | sed 's/^# //')"
	# No returned file holds the run's token.
	grep -r -l -F -f <(printenv PSYKINETIC_TOKEN) out runner.log 2>/dev/null | grep . && void="$void a returned file holds the run's token;"
	unset PSYKINETIC_TOKEN
fi

# What makes the run void, each said.
if [ "$HEADLESS" = 1 ]; then
	say "device: none asked (a headless client)"
else
	dev="$(grep -m1 -o 'Using Device #[0-9]*: .*' out/godot.log)"
	say "device: ${dev:-none}"
	case "$dev" in *"NVIDIA GeForce RTX 3080 Ti"*) ;; *) void="$void not drawn on the 3080 Ti;" ;; esac
fi
# The size drawn: :99 gives every window its 1920x1080 whatever is asked but by the settings file
# (12-14). A picture drawn at another size of the same aspect is kept as drawn, and a scaled copy
# (<name>_<WxH>, lanczos) is made beside it, only then (the coordinator's ruling); another aspect is void.
GOT=""
if [ "$movie_asked" = 1 ]; then
	movie="$(grep -m1 -o 'recording movie in [0-9]*[x×][0-9]*' out/godot.log | sed 's/×/x/')"
	GOT="${movie#recording movie in }"
	say "movie: ${GOT:-no recording line}; $(grep -m1 -o '[0-9]* frames at .*' out/godot.log)"
	grep -q '^Done recording movie' out/godot.log || void="$void the movie maker did not finish;"
fi
first="$(find out -name '*.png' | sort | head -1)"
[ -z "$GOT" ] && [ -n "$first" ] && GOT="$(png_size "$first")"
SCALE=""
if [ -n "$GOT" ] && [ "$GOT" != "$SIZE" ]; then
	gw="${GOT%x*}"; gh="${GOT#*x}"
	if [ $((W * gh)) -eq $((H * gw)) ]; then
		SCALE="$W:$H"
		say "drawn at $GOT: a scaled copy at $SIZE beside each (the same view, one aspect)"
	else
		void="$void drawn at $GOT, another aspect than $SIZE;"
	fi
fi
n=0
for f in $(find out -name '*.png' | sort); do
	n=$((n + 1))
	if [ -n "$SCALE" ] && [ "$movie_asked" = 0 ]; then
		nice -n 10 ffmpeg -loglevel error -y -i "$f" -vf "scale=$SCALE:flags=lanczos" "${f%.png}_$SIZE.png" < /dev/null
	fi
	beside="${f%.png}_$SIZE.png"
	[ $n -le 12 ] && say "still: ${f#out/} $(png_size "$f")$([ -f "$beside" ] && echo "; beside it ${beside#out/}")"
done
[ $n -gt 12 ] && say "stills: $n in all"
for f in $(find out -name '*.avi'); do
	nice -n 10 ffmpeg -loglevel error -y -i "$f" -c:v libx264 -pix_fmt yuv420p "${f%.avi}.mp4" < /dev/null && rm -f "$f" \
		&& say "clip: ${f#out/} made ${f%.avi}.mp4 ($(stat -c %s "${f%.avi}.mp4") bytes)"
	[ -n "$SCALE" ] && [ -f "${f%.avi}.mp4" ] && nice -n 10 ffmpeg -loglevel error -y -i "${f%.avi}.mp4" -vf "scale=$SCALE:flags=lanczos" \
		-c:v libx264 -pix_fmt yuv420p "${f%.avi}_$SIZE.mp4" < /dev/null && say "clip: beside it $(basename "${f%.avi}")_$SIZE.mp4"
done
# A sheet beside each clip (TASK 109 (1)): 16 of its frames, evenly spaced, 4 by 4 at 480 wide,
# so a gait or a stop reads without playing it.
frames="$(grep -m1 -o '[0-9]* frames at' out/godot.log | cut -d' ' -f1)"
step=1; [ -n "$frames" ] && [ "$frames" -gt 16 ] && step=$(( frames / 16 ))
for f in $(find out -name '*.mp4' ! -name 'watch.mp4' ! -name "*_$SIZE.mp4"); do
	nice -n 10 ffmpeg -loglevel error -y -i "$f" -vf "select=not(mod(n\\,$step)),scale=480:-2,tile=4x4" -frames:v 1 -fps_mode vfr \
		"${f%.mp4}_sheet.png" < /dev/null && say "sheet: ${f#out/} made ${f%.mp4}_sheet.png (every ${step}th of ${frames:-its} frames)"
done
# The movie maker's frames go on every way out: an .avi that did not become an .mp4 is removed, never
# sent back, and voids the run (TASK 109 (1)).
for f in $(find out -name '*.avi'); do
	rm -f "$f"; say "clip: ${f#out/} did not encode: its frames removed"; void="$void a clip did not encode;"
done
say "SCRIPT ERROR: $(grep -c 'SCRIPT ERROR' out/godot.log); ERROR: $(grep -c '^ERROR' out/godot.log)"
say "a landing ran during: $([ -e "$R/yielded" ] && echo yes || echo no)"
rm -rf tree git data config server_data server_config
( cd out && find . -type f -printf '%s %P\n' | sort -k2 > ../manifest.txt )
if [ -n "$void" ]; then say "VOID:$void"; exit 6; fi
say "RUN OK"
exit "$code"
