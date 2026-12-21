#!/usr/bin/env bash
# tools/remote_shot.sh --runner saturn (TASK 70): tools/remote_shot_saturn.sh, its run script and
# tools/remote_jobs.sh's shot verb. Its saturn is a scratch folder here (PSYKINETIC_REMOTE_HERE as its
# HOME) with a stand-in Godot and stand-in ss, python3, ffmpeg, nice, renice and taskset; its PC a
# scratch repo of the runner's files, never this checkout; its review folder a scratch one. No ssh.
#   bash tests/remote_shot_saturn_test.sh     ends "RESULT: PASS" or "RESULT: FAIL (n)"
set -u
cd "$(dirname "$0")/.." || exit 1
tmp="$(mktemp -d -t remote_shot_saturn.XXXXXX)"
trap 'rm -rf "$tmp"' EXIT
home="$tmp/saturn"; pc="$tmp/pc"; stubs="$tmp/stubs"
failed=0
check() { if [ "$1" = 0 ]; then echo "  PASS  $2"; else echo "  FAIL  $2"; failed=$((failed + 1)); fi; }

# The PC: the runner's files and a tour, committed.
mkdir -p "$pc/tools" "$pc/tests/tour/tours" "$pc/scenes"
cp tools/remote_shot.sh tools/remote_shot_saturn.sh tools/remote_shot_saturn_run.sh tools/remote_jobs.sh "$pc/tools/"
printf 'extends Node\n' >"$pc/tests/tour/tours/look.gd"
printf '[gd_scene format=3]\n' >"$pc/scenes/look.tscn"
printf 'extends Node\nvar token := "abc"\n' >"$pc/scenes/keyed.gd"
printf 'one\n' >"$pc/scenes/shot_extra.txt"
(
	cd "$pc" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false \
		&& git add -A && git commit -qm base
) || { echo "RESULT: FAIL (the scratch repo)"; exit 1; }
base="$(cd "$pc" && git rev-parse HEAD)"

# Saturn: its clone (at base), and a stand-in Godot.
mkdir -p "$home/godot" "$home/land" "$home/shots/seeds/seedone"
git clone -q "$pc" "$home/psykinetic" || { echo "RESULT: FAIL (the clone)"; exit 1; }
mkdir -p "$tmp/seedsrc/godot/app_userdata/Psykinetic"
printf '{"players":{"70a70000-0000-4000-8000-000000000904":{}}}\n' >"$tmp/seedsrc/godot/app_userdata/Psykinetic/tour_state.json"
tar -C "$tmp/seedsrc" -cf "$home/shots/seeds/seedone/seed.tar" .
G="$home/godot/Godot_v4.7.2-stable_linux.x86_64"
cat >"$G" <<'GODOT'
#!/usr/bin/env bash
# A PNG of [w] [h]: its signature and IHDR, enough for the runner's header read.
png() {
	printf '\211PNG\r\n\032\n\0\0\0\rIHDR'
	for v in "$1" "$2"; do
		printf "\\$(printf %03o $((v >> 24 & 255)))\\$(printf %03o $((v >> 16 & 255)))\\$(printf %03o $((v >> 8 & 255)))\\$(printf %03o $((v & 255)))"
	done
	printf '\010\002\0\0\0'
}
case " $* " in
*" --import "*)
	prev=""; for a in "$@"; do [ "$prev" = --log-file ] && echo "import done" >"$a"; prev="$a"; done
	echo "import" >>"$HOME/imports.log"; exit 0 ;;
*" --server "*)
	log=""; port=""; admin=""; prev=""
	for a in "$@"; do
		[ "$prev" = --log-file ] && log="$a"
		case "$a" in --port=*) port="${a#--port=}" ;; --admin-port=*) admin="${a#--admin-port=}" ;; esac
		prev="$a"
	done
	printf '%s\n' "$@" >"$HOME/server_args"
	echo "$$ $PPID" >"$HOME/server_pids"
	env | grep -q '^PSYKINETIC_TOKEN=.' && echo "token in env" >>"$HOME/server_args"
	{ echo "[net] server listening on port $port"; [ -n "$admin" ] && echo "[admin] console on 127.0.0.1:$admin"; } >"$log"
	[ -f "$HOME/server_says" ] && cat "$HOME/server_says" >>"$log"
	[ -f "$HOME/leak_token" ] && echo "token $PSYKINETIC_TOKEN" >>"$log"
	while :; do sleep 1; done ;;
esac
printf '%s\n' "$@" >"$HOME/client_args"
env | grep -q '^PSYKINETIC_TOKEN=' && echo "token in env" >>"$HOME/client_args"
echo "display $DISPLAY xdg $XDG_DATA_HOME llm $PSYKINETIC_LLM_URL" >>"$HOME/client_args"
echo "Vulkan 1.4 - Forward+ - Using Device #0: $(cat "$HOME/device" 2>/dev/null || echo "NVIDIA - NVIDIA GeForce RTX 3080 Ti")"
case " $* " in *" --client "*) echo "[net] connected to 127.0.0.1" ;; esac
size="$(cat "$HOME/draw_size" 2>/dev/null || echo 1920x1080)"
out=""; movie=""; quit=""; prev=""
for a in "$@"; do
	[ "$prev" = --write-movie ] && movie="$a"
	[ "$prev" = --quit-after ] && quit="$a"
	prev="$a"
	case "$a" in
		--shot-out=*) mkdir -p "$(dirname "${a#--shot-out=}")"; png "${size%x*}" "${size#*x}" >"${a#--shot-out=}" ;;
		--settings=*) cp "${a#--settings=}" "$HOME/settings_seen" ;;
		--tour-out=*) out="${a#--tour-out=}" ;;
	esac
done
if [ -n "$movie" ]; then
	# The movie maker's lines as Godot prints them, and its file (an .avi, or a .png a frame).
	echo "Movie Maker mode enabled, recording movie in ${size%x*}×${size#*x}."
	mkdir -p "$(dirname "$movie")"
	case "$movie" in *.png) png "${size%x*}" "${size#*x}" >"${movie%.png}00000000.png" ;; *) printf 'RIFF stand-in frames\n' >"$movie" ;; esac
	echo "Done recording movie at path: $movie"
	echo "$quit frames at 30 FPS (movie length: 00:00:30:00), recorded in 00:00:40 (75% of real-time speed)."
fi
[ -n "$out" ] && { echo "# Tour look: PASS (1 checks, 0 failed)" >"$out/report.md"; png "${size%x*}" "${size#*x}" >"$out/t_still.png"; }
sleep "$(cat "$HOME/client_sleep" 2>/dev/null || echo 0)"
exit 0
GODOT
chmod +x "$G"
mkdir -p "$stubs"
cat >"$stubs/ss" <<'SS'
#!/usr/bin/env bash
# The server's sockets, as ss -H prints them (-u: a UDP one; -t: the admin console's TCP one).
read -r a b <"$HOME/server_pids" 2>/dev/null || exit 0
at="127.0.0.1"; [ -f "$HOME/ss_wide" ] && at="0.0.0.0"
for p in $a $b; do
	case " $* " in *" -lnup "*) echo "UNCONN 0 0 $at:40000 0.0.0.0:* users:((\"Godot\",pid=$p,fd=9))" ;; *) echo "LISTEN 0 4 127.0.0.1:40001 0.0.0.0:* users:((\"Godot\",pid=$p,fd=10))" ;; esac
done
SS
printf '#!/usr/bin/env bash\necho $(( 20000 + RANDOM %% 20000 ))\n' >"$stubs/python3"
# ffmpeg: the scaled copy is the input as it is (the test reads that it was made, not its pixels).
printf '#!/usr/bin/env bash\nin=""; prev=""; for a in "$@"; do [ "$prev" = -i ] && in="$a"; prev="$a"; last="$a"; done\ncase "$in" in *.avi) [ -f "$HOME/ffmpeg_fail" ] && exit 1 ;; esac\necho "$*" >>"$HOME/ffmpeg.log"\n[ -f "$in" ] && cp "$in" "$last"\nexit 0\n' >"$stubs/ffmpeg"
printf '#!/usr/bin/env bash\n[ "$1" = -n ] && shift 2\nexec "$@"\n' >"$stubs/nice"
printf '#!/usr/bin/env bash\nexit 0\n' >"$stubs/renice"
printf '#!/usr/bin/env bash\nexit 0\n' >"$stubs/taskset"
chmod +x "$stubs"/*
export PATH="$stubs:$PATH"
export PSYKINETIC_REMOTE_HERE="$home" PSYKINETIC_SHOT_REVIEW="$tmp/review" PSYKINETIC_TREE=shottest
export PSYKINETIC_JOBS_TEST_MEM_GB=64 PSYKINETIC_JOBS_TEST_FLOOR_GB=0 PSYKINETIC_JOBS_TEST_WAIT=6 KEEP_AFTER=1 PSYKINETIC_SHOT_TEST_FLOOR_GB=0
mkdir -p "$tmp/review"
shoot() { out="$(cd "$pc" && timeout 300 bash tools/remote_shot.sh --runner saturn "$@" 2>&1)"; code=$?; }
L="$home/jobs/.ledger"
quiet_after() { [ -z "$(ls "$L" 2>/dev/null)" ] && [ ! -e "$home/shots/$1" ]; }

echo "== a still, no mode named =="
shoot --watch off "$base" one -- --shot-out={out}/look.png
R="$tmp/review/one"
check $([ $code = 0 ] && grep -q "RUN OK" "$R/runner.log" && [ -f "$R/out/look.png" ] && [ -f "$R/out/godot.log" ] && [ -f "$R/out/import2.log" ]; echo $?) \
	"run ok: its still, its logs and runner.log back ($code: $(printf '%s' "$out" | tail -3 | tr '\n' '|'))"
args="$(cat "$home/client_args")"
check $(printf '%s\n' "$args" | grep -qx -- "--display-driver" && printf '%s\n' "$args" | grep -qx -- "x11" && printf '%s\n' "$args" | grep -qx -- "--disable-vsync" \
	&& printf '%s\n' "$args" | grep -qx -- "--audio-driver" && printf '%s\n' "$args" | grep -qx -- "Dummy" && printf '%s\n' "$args" | grep -qx -- "--host" \
	&& printf '%s\n' "$args" | grep -qx -- "--bind=127.0.0.1" && printf '%s\n' "$args" | grep -qx -- "--shot-out=$home/shots/one/out/look.png" \
	&& printf '%s\n' "$args" | grep -q "^display :99 xdg $home/shots/one/data llm http://127.0.0.1:9/api/chat$"; echo $?) \
	"on :99 with x11, vulkan, no vsync, silent; {out} its folder; no mode: --host on 127.0.0.1; its own user data, the mind at nothing"
check $(grep -qx "window_width=1920" "$home/settings_seen" && grep -qx "window_height=1080" "$home/settings_seen" && ! grep -q camera "$home/settings_seen"; echo $?) \
	"the run's own settings file: 1920x1080 by default, the low camera"
check $(grep -q "^remote: shottest's picture run one holds the ledger's slot" <<<"$out" && quiet_after one && [ "$(grep -c "" "$home/imports.log")" = 2 ]; echo $?) \
	"under a ledger ticket; saturn's folder and ticket gone after; imported twice"
check $(grep -q "a landing ran during: no" "$R/runner.log" && grep -q "device: Using Device #0: NVIDIA - NVIDIA GeForce RTX 3080 Ti" "$R/runner.log" \
	&& grep -q "still: look.png 1920x1080$" "$R/runner.log" && [ "$(sed -n 's/.*runner: sha256 //p' "$R/runner.log")" = "$(sha256sum tools/remote_shot_saturn_run.sh | cut -c1-64)" ]; echo $?) \
	"runner.log: the landing line, the device, the still's size, the script's sha256"

echo "== sizes =="
shoot --watch off --size 1280x720 --camera high "$base" scaled -- res://scenes/look.tscn -- --shot-out={out}/look.png
R="$tmp/review/scaled"
check $([ $code = 0 ] && [ -f "$R/out/look.png" ] && [ -f "$R/out/look_1280x720.png" ] && grep -q "drawn at 1920x1080: a scaled copy at 1280x720" "$R/runner.log" \
	&& grep -qx "window_width=1280" "$home/settings_seen" && grep -qx "camera=high" "$home/settings_seen"; echo $?) \
	"asked 1280x720, drawn 1920x1080: kept as drawn, a scaled copy beside it; the settings file asks 1280x720 and the high camera ($code)"
echo 1920x1080 >"$home/draw_size"
shoot --watch off --size 1000x1000 "$base" aspect -- res://scenes/look.tscn -- --shot-out={out}/look.png
check $([ $code = 6 ] && grep -q "VOID: drawn at 1920x1080, another aspect than 1000x1000" "$tmp/review/aspect/runner.log"; echo $?) "another aspect: void, exit 6 ($code)"
echo 1280x720 >"$home/draw_size"
shoot --watch off --size 1280x720 "$base" exact -- res://scenes/look.tscn -- --shot-out={out}/look.png
check $([ $code = 0 ] && [ ! -e "$tmp/review/exact/out/look_1280x720.png" ] && ! grep -q "scaled copy" "$tmp/review/exact/runner.log"; echo $?) "drawn at the size asked: no scaled copy ($code)"
rm -f "$home/draw_size"
echo "AMD - llvmpipe" >"$home/device"
shoot --watch off "$base" cpu -- res://scenes/look.tscn -- --shot-out={out}/look.png
check $([ $code = 6 ] && grep -q "VOID: not drawn on the 3080 Ti" "$tmp/review/cpu/runner.log" && quiet_after cpu; echo $?) "not drawn on the 3080 Ti: void ($code)"
rm -f "$home/device"

echo "== joined, a tour, a seed =="
shoot --watch off --joined --server-args "--hour=21 --map=wilds" "$base" joined -- res://scenes/look.tscn -- --shot-out={out}/look.png
R="$tmp/review/joined"
check $([ $code = 0 ] && grep -q "joined: the client joined the server" "$R/runner.log" && grep -q "sockets: 127.0.0.1:40000 127.0.0.1:40001$" "$R/runner.log" \
	&& grep -qx -- "--client" "$home/client_args" && grep -qx -- "--address=127.0.0.1" "$home/client_args" && grep -qx -- "--hour=21" "$home/server_args" \
	&& grep -qx -- "--bind=127.0.0.1" "$home/server_args" && grep -q "token in env" "$home/server_args" && [ -f "$R/out/server.log" ]; echo $?) \
	"its own server on loopback, its args, the token in its environment; the client joins it ($code: $(grep -E 'joined|VOID' "$R/runner.log" | tr '\n' '|'))"
check $(! grep -r -q -a -E "PSYKINETIC_TOKEN|[0-9a-f]{64}" "$R/out" "$R/runner.log" 2>/dev/null || ! grep -r -a -o -E "[0-9a-f]{64}" "$R/out" | grep -v "$(sha256sum tools/remote_shot_saturn_run.sh | cut -c1-64)" | grep -q .; echo $?) \
	"no token in a file that came back"
touch "$home/ss_wide"
shoot --watch off --joined "$base" wide -- res://scenes/look.tscn
check $([ $code = 6 ] && grep -q "VOID: the server listened beyond loopback" "$tmp/review/wide/runner.log" && quiet_after wide; echo $?) "a server socket beyond loopback: void, stopped ($code)"
rm -f "$home/ss_wide"
shoot --watch off --tour look --tour-only part --tour-minutes 2 --seed-kept seedone "$base" tour
R="$tmp/review/tour"
check $([ $code = 0 ] && grep -q "tour verdict: Tour look: PASS" "$R/runner.log" && [ -f "$R/out/report.md" ] && grep -qx -- "--tour=look" "$home/client_args" \
	&& grep -qx -- "res://tests/tour/tour.tscn" "$home/client_args" && grep -qx -- "--regenerate" "$home/server_args" && grep -qx -- "--state=user://tour_state.json" "$home/server_args" \
	&& grep -q "server state: user://tour_state.json, from the seed" "$R/runner.log" && grep -q "tour: look, section part, 2 min" "$R/runner.log"; echo $?) \
	"a tour from a kept seed: tour.tscn as the test player, the server regenerating with its state file ($code: $(grep -E 'tour|seed|VOID' "$R/runner.log" | tr '\n' '|'))"
echo 'named: a sword' >"$home/server_says"; echo 9 >"$home/client_sleep"
shoot --watch off --joined --keep-seed seedtwo "named: a sword" "$base" keep -- res://scenes/look.tscn
check $([ $code = 0 ] && [ -f "$home/shots/seeds/seedtwo/seed.tar" ] && grep -q "seed: kept in ~/shots/seeds/seedtwo" "$tmp/review/keep/runner.log"; echo $?) \
	"a seed kept once its line is in the server's log ($code: $(grep seed "$tmp/review/keep/runner.log" | tr '\n' '|'))"
rm -f "$home/server_says" "$home/client_sleep"

touch "$home/leak_token"
shoot --watch off --joined "$base" leak -- res://scenes/look.tscn
check $([ $code = 6 ] && grep -q "VOID:.*a returned file holds the run's token" "$tmp/review/leak/runner.log"; echo $?) \
	"a returned file holding the run's token (read from the environment, TASK 109 (1)): void ($code)"
rm -f "$home/leak_token"

echo "== a clip (TASK 109 (1)) =="
shoot --watch off "$base" clip -- --write-movie {out}/walk.avi --fixed-fps 30 --quit-after 900 res://scenes/look.tscn
R="$tmp/review/clip"
check $([ $code = 0 ] && [ -f "$R/out/walk.mp4" ] && [ -f "$R/out/walk_sheet.png" ] && [ -z "$(find "$R" -name '*.avi')" ] \
	&& grep -q "clip: walk.avi made out/walk.mp4" "$R/runner.log" && grep -q "sheet: walk.mp4 made out/walk_sheet.png (every 56th of 900 frames)" "$R/runner.log" \
	&& grep -q "select=not(mod(n\\\\,56)),scale=480:-2,tile=4x4" "$home/ffmpeg.log" && quiet_after clip; echo $?) \
	"a clip: its .mp4 and a 4 by 4 sheet of 16 frames back, the .avi never ($code: $(grep -E 'clip|sheet|VOID' "$R/runner.log" | tr '\n' '|'))"
touch "$home/ffmpeg_fail"
shoot --watch off "$base" noencode -- --write-movie {out}/walk.avi --fixed-fps 30 --quit-after 30 res://scenes/look.tscn
check $([ $code = 6 ] && grep -q "clip: walk.avi did not encode: its frames removed" "$tmp/review/noencode/runner.log" \
	&& grep -q "VOID:.*a clip did not encode" "$tmp/review/noencode/runner.log" && [ -z "$(find "$tmp/review/noencode" -name '*.avi')" ]; echo $?) \
	"a clip that did not encode: its frames removed, not sent back, void ($code)"
rm -f "$home/ffmpeg_fail"
for row in "--write-movie {out}/w.avi --fixed-fps 30|needs --quit-after" "--write-movie {out}/w.avi --quit-after 1801|at most 1800 frames" \
		"--write-movie {out}/w.png --quit-after 121|at most 120 frames" "--write-movie {out}/w.ogv --quit-after 10|.avi (a clip) or .png" \
		"--write-movie={out}/w.avi --quit-after 10|give it as two words"; do
	shoot --watch off "$base" capped -- ${row%%|*} res://scenes/look.tscn
	check $([ $code = 2 ] && grep -q -F -- "${row#*|}" <<<"$out" && [ ! -e "$home/shots/capped" ]; echo $?) "${row%%|*}: refused before saturn is touched ($code)"
done
shoot --watch off "$base" frames -- --write-movie {out}/f.png --quit-after 120 res://scenes/look.tscn
check $([ $code = 0 ] && [ -f "$tmp/review/frames/out/f00000000.png" ] && [ -z "$(find "$tmp/review/frames" -name '*_sheet.png')" ]; echo $?) "a .png movie of 120 frames: its frames back, no sheet ($code)"
PSYKINETIC_SHOT_TEST_FLOOR_GB=99999999 shoot --watch off "$base" diskfull -- res://scenes/look.tscn
check $([ $code = 7 ] && grep -q "saturn's disk has .* GB free, under 99999999: not run" <<<"$out" && [ ! -e "$home/shots/diskfull" ] && [ ! -e "$tmp/review/diskfull" ]; echo $?) \
	"saturn's disk under its floor: not run (7), nothing laid ($code)"
check $(grep -qx 'SHOT_WAIT_S=2700' tools/remote_jobs.sh && grep -q '\[ "\$verb" = shot \] && wait_most="\$SHOT_WAIT_S"' tools/remote_jobs.sh; echo $?) \
	"a picture run waits 45 minutes in saturn's ledger (SHOT_WAIT_S; TASK 109 B), a scene 15"

echo "== two picture runs at once (TASK 109 C) =="
sleep 600 & other_shot=$!
mkdir -p "$L"; echo "run 4 $(date +%s) 10 shot" >"$L/0000000000000000001-shot-$other_shot"
shoot "$base" beside -- res://scenes/look.tscn -- --shot-out={out}/look.png
check $([ $code = 0 ] && grep -q "holds the ledger's slot 11" <<<"$out" && grep -q "watch: off (another picture run on :99 at the start)" "$tmp/review/beside/runner.log" \
	&& [ ! -e "$tmp/review/beside/out/watch.mp4" ] && [ -f "$L/0000000000000000001-shot-$other_shot" ]; echo $?) \
	"another picture run on :99: this one runs beside it in slot 11, its watch off ($code: $(grep -E 'watch|VOID' "$tmp/review/beside/runner.log" | tr '\n' '|'))"
kill "$other_shot" 2>/dev/null; wait "$other_shot" 2>/dev/null; rm -f "$L/"*
# The first run, its watch on, when a second picture run is admitted during it: its watch stops there
# and its runner.log says when (the coordinator's read of TASK 109 C).
echo 12 >"$home/client_sleep"
sleep 600 & other_shot2=$!
( until [ -f "$home/shots/first/out/godot.log" ]; do sleep 1; done; sleep 6
  echo "run 4 $(date +%s) 11 shot" >"$L/0000000000000000009-shot-$other_shot2" ) & writer=$!
shoot "$base" first -- res://scenes/look.tscn -- --shot-out={out}/look.png
wait "$writer" 2>/dev/null
check $([ $code = 0 ] && grep -q "holds the ledger's slot 10" <<<"$out" && grep -q "watch on" "$tmp/review/first/runner.log" \
	&& grep -Eq "watch: another picture run began on :99 at [0-9:]+, [0-9]+ s into this run: the watch stopped there and holds this run's window alone; the stills and the clip are this run's own" "$tmp/review/first/runner.log" \
	&& [ -f "$tmp/review/first/out/look.png" ] && [ ! -e "$home/shots/first/beside_began" ] && [ ! -e "$tmp/review/first/beside_began" ]; echo $?) \
	"a second picture run admitted during the first: the first's watch stops and its log says when ($code: $(grep -E 'watch|VOID' "$tmp/review/first/runner.log" | tr '\n' '|'))"
kill "$other_shot2" 2>/dev/null; wait "$other_shot2" 2>/dev/null; rm -f "$L/"* "$home/client_sleep"

echo "== what saturn lacks, and --with =="
(cd "$pc" && printf 'two\n' >scenes/later.txt && git add -A && git commit -qm later)
later="$(cd "$pc" && git rev-parse HEAD)"
printf 'not committed\n' >"$pc/scenes/loose.txt"
shoot --watch off --with scenes/loose.txt "$later" bundled -- res://scenes/look.tscn
printf '%s\n' "$out" >"$tmp/bundled.out"
check $([ $code = 0 ] && grep -q "(bundled)" <<<"$out" && grep -q "with: scenes/loose.txt" "$tmp/review/bundled/runner.log" \
	&& [ -z "$(cd "$pc" && git for-each-ref refs/shots)" ] && ! (cd "$home/psykinetic" && git cat-file -e "$later^{commit}" 2>/dev/null); echo $?) \
	"a commit saturn lacks goes as a bundle into the run's own store (the clone untouched), its ref gone here; the --with file laid ($code)"
shoot --watch off --with scenes/keyed.gd "$base" keyed -- res://scenes/look.tscn
check $([ $code = 2 ] && grep -q "reads as a key or a token" <<<"$out" && [ ! -e "$home/shots/keyed" ]; echo $?) "a --with file holding a token: refused, saturn untouched ($code)"
shoot --watch off --with ../outside.txt "$base" outside -- res://scenes/look.tscn
check $([ $code = 2 ] && grep -q "never out of it" <<<"$out"; echo $?) "a --with path out of its folder: refused ($code)"

echo "== refused or not run =="
for row in "--repeat 2|--repeat" "--gpu-sample|--gpu-sample" "--tour-bots 2|--tour-bots" "--screen desk|--screen"; do
	shoot ${row%%|*} "$base" r1 -- res://scenes/look.tscn
	check $([ $code = 2 ] && grep -q -- "${row#*|}" <<<"$out" && [ ! -e "$home/shots/r1" ]; echo $?) "${row%%|*}: not on saturn ($code)"
done
shoot "$base" r2 -- res://scenes/look.tscn --resolution 800x600
check $([ $code = 2 ] && grep -q "refused (the runner sets the screen" <<<"$out"; echo $?) "a window flag: refused ($code)"
shoot --joined --server-args "--state=/var/lib/psykinetic/world.json" "$base" r3
check $([ $code = 2 ] && grep -q "refused (the laptops' list" <<<"$out"; echo $?) "a server arg off the list: refused ($code)"
shoot "$base" Bad -- res://scenes/look.tscn
check $([ $code = 2 ]; echo $?) "a name with a capital: refused ($code)"
shoot "$base" one -- res://scenes/look.tscn
check $([ $code = 2 ] && grep -q "exists: pick another name" <<<"$out"; echo $?) "a review folder of that name: refused ($code)"
mkdir -p "$home/shots/taken"
shoot "$base" taken -- res://scenes/look.tscn
check $([ $code = 2 ] && grep -q "is on saturn already" <<<"$out" && [ -d "$home/shots/taken" ]; echo $?) "a folder of that name on saturn: refused, it is left as it was ($code)"
rmdir "$home/shots/taken"
mkdir -p "$home/shots/.busy"; echo "ui-design t73 1765000000 40" >"$home/shots/.busy/by.txt"
shoot "$base" handrun -- res://scenes/look.tscn
check $([ $code = 7 ] && grep -q "a hand run holds ~/shots/.busy (ui-design t73" <<<"$out" && [ -f "$home/shots/.busy/by.txt" ] && [ ! -e "$home/shots/handrun" ]; echo $?) \
	"a hand run's ~/shots/.busy: not run (7), the mark left as it was ($code)"
rm -rf "$home/shots/.busy"
mkdir -p "$home/land/.busy"; echo "physics 2b928b9f7" >"$home/land/.busy/holder"
shoot --watch off "$base" landing -- res://scenes/look.tscn
check $([ $code = 7 ] && grep -q "yields to a landing" <<<"$out" && grep -q "saturn busy: not run" <<<"$out" && quiet_after landing && [ ! -e "$tmp/review/landing" ]; echo $?) \
	"a landing holds saturn: never started, not run after the wait (7), nothing left there or here ($code)"
rm -rf "$home/land/.busy"
[ "$failed" = 0 ] || { echo "-- debug: client_args"; cat "$home/client_args"; echo "-- one runner.log"; cat "$tmp/review/one/runner.log"; echo "-- bundled out"; cat "$tmp/bundled.out" 2>/dev/null; }

if [ "$failed" = 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL ($failed)"; exit 1; fi
