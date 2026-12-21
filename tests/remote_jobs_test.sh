#!/usr/bin/env bash
# tools/remote_jobs.sh (decision 978, G1 of TASK 14's saturn design): a scene run on saturn from
# a snapshot of the checkout as it stands. Its saturn is a scratch folder here
# (PSYKINETIC_REMOTE_HERE as its HOME) with a stand-in Godot; its PC a scratch repo of a few
# files (the runner, run.sh and what run.sh sources), never this checkout. No ssh.
#   bash tests/remote_jobs_test.sh     ends "RESULT: PASS" or "RESULT: FAIL (n)"
set -u
cd "$(dirname "$0")/.." || exit 1
src="$(pwd)"
tmp="$(mktemp -d -t remote_jobs.XXXXXX)"
bg=""
trap 'for p in $bg; do kill "$p" 2>/dev/null; done; rm -rf "$tmp"' EXIT
home="$tmp/saturn"
pc="$tmp/pc"
failed=0
check() { if [ "$1" = 0 ]; then echo "  PASS  $2"; else echo "  FAIL  $2"; failed=$((failed + 1)); fi; }

# The PC: a repo of its own (its store the one the snapshot must leave as it was).
mkdir -p "$pc/tests" "$pc/tools" "$pc/scripts"
cp tests/run.sh tests/jobs.sh tests/godot_log.sh tests/test_ports.gd tests/port_offsets.txt "$pc/tests/"
cp tools/remote_jobs.sh "$pc/tools/"
printf '* text=auto eol=lf\n*.png binary\n' >"$pc/.gitattributes"
printf '.godot/\nbuild/\n' >"$pc/.gitignore"
printf '[application]\nconfig/name="t"\n' >"$pc/project.godot"
for s in a b fail free_net; do printf '[gd_scene format=3]\n' >"$pc/tests/${s}_test.tscn"; done
printf 'extends Node\nclass_name Alpha\n' >"$pc/scripts/alpha.gd"
printf 'one\n' >"$pc/scripts/keep.txt"
printf 'gone\n' >"$pc/scripts/gone.txt"
# A file HEAD has that holds what reads as a token (as main.gd and net.gd do on main).
printf 'extends Node\nvar token := ""\n' >"$pc/scripts/main.gd"
(
	cd "$pc" && git init -q -b main && git config user.email t@t && git config user.name t \
		&& git config core.autocrlf false && git add -A && git commit -qm base
) || { echo "RESULT: FAIL (the scratch repo)"; exit 1; }

# Saturn: its clone, and a stand-in Godot that logs what it was run with.
mkdir -p "$home/godot" "$home/land"
git clone -q "$pc" "$home/psykinetic" || { echo "RESULT: FAIL (the clone)"; exit 1; }
G="$home/godot/Godot_v4.7.2-stable_linux.x86_64"
cat >"$G" <<'GODOT'
#!/usr/bin/env bash
case " $* " in
*" --import "*)
	echo "import $(pwd)" >>"$HOME/imports.log"
	mkdir -p .godot && touch .godot/global_script_class_cache.cfg
	if [ -f "$HOME/import_makes" ]; then
		while IFS= read -r f; do mkdir -p "$(dirname "$f")"; printf 'made on saturn\n' >"$f"; done <"$HOME/import_makes"
	fi
	sleep "$(cat "$HOME/import_sleep" 2>/dev/null || echo 0)"
	[ -f "$HOME/import_fail" ] && exit 1
	exit 0 ;;
*" --script res://tools/load_check.gd "*)
	log=""; prev=""
	for a in "$@"; do [ "$prev" = "--log-file" ] && log="$a"; prev="$a"; done
	echo "load_check $*" >>"$HOME/loads.log"
	sleep "$(cat "$HOME/lc_sleep" 2>/dev/null || echo 0)"
	{
		for a in "$@"; do
			case "$a" in res://tools/load_check.gd) ;; res://*.gd) echo "LOAD $a $([ -f "${a#res://}" ] && echo ok || echo missing)" ;; esac
		done
		case " $* " in
		*bad*) echo "SCRIPT ERROR: Parse Error: stand-in"; echo "LOAD_CHECK: FAIL (1 failed)" ;;
		*) echo "LOAD_CHECK: PASS" ;;
		esac
	} >"$log"
	exit 0 ;;
esac
scene=""; prev=""
for a in "$@"; do [ "$prev" = "--scene" ] && scene="$a"; prev="$a"; done
{
	echo "scene $scene"
	echo "xdg $XDG_DATA_HOME"
	echo "llm $PSYKINETIC_LLM_URL"
	echo "port $PSYKINETIC_TEST_PORT_OFFSET"
	echo "keep $(cat scripts/keep.txt 2>/dev/null)"
	echo "new $(cat scripts/new.txt 2>/dev/null)"
	echo "gone $([ -e scripts/gone.txt ] && echo there || echo absent)"
	echo "override $([ -e override.cfg ] && echo there || echo absent)"
} >>"$HOME/scenes.log"
sleep "$(cat "$HOME/sleep" 2>/dev/null || echo 0)"
case "$scene" in *fail*) echo "RESULT: FAIL"; exit 1 ;; esac
echo "RESULT: PASS"
GODOT
chmod +x "$G"

export PSYKINETIC_REMOTE_HERE="$home" PSYKINETIC_TREE=jobtest
export PSYKINETIC_JOBS_TEST_MEM_GB=64 PSYKINETIC_JOBS_TEST_FLOOR_GB=0 PSYKINETIC_JOBS_TEST_WAIT=15
unset LAND_LOCAL PSYKINETIC_LOCAL
run() { out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh scene -- "$@" 2>&1)"; code=$?; }
store_state() {
	(cd "$pc" && git count-objects -v | grep -E '^(count|in-pack|size-pack):' | tr '\n' ' '; git for-each-ref | md5sum; git stash list | wc -l)
}
imports() { grep -c "" "$home/imports.log" 2>/dev/null || echo 0; }
in_files() { ls "$home/jobs/.in" 2>/dev/null | wc -l | tr -d ' '; }

echo "== a commit saturn lacks, a change, a new file, a deletion and override.cfg =="
(cd "$pc" && printf 'two\n' >scripts/head.txt && git add -A && git commit -qm second)
printf 'changed\n' >"$pc/scripts/keep.txt"
printf 'fresh\n' >"$pc/scripts/new.txt"
rm "$pc/scripts/gone.txt"
printf '[display]\nwindow/size/no_focus=true\n' >"$pc/override.cfg"
before="$(store_state)"
sha="$(cd "$pc" && git rev-parse HEAD)"
run tests/a_test.tscn tests/b_test.tscn
after="$(store_state)"
line="$(printf '%s\n' "$out" | grep '^REMOTE scene:' | tail -1)"
check $([ $code = 0 ] && printf '%s' "$line" | grep -qE "^REMOTE scene: PASS tree=[0-9a-f]{40} sha=$sha "; echo $?) "passed on saturn, its own line ($code: $line)"
check $([ "$before" = "$after" ]; echo $?) "the PC's store, refs and stash as they were ($after)"
log="$(cat "$home/scenes.log" 2>/dev/null)"
check $(printf '%s\n' "$log" | grep -qx "keep changed" && printf '%s\n' "$log" | grep -qx "new fresh" \
	&& printf '%s\n' "$log" | grep -qx "gone absent" && printf '%s\n' "$log" | grep -qx "override absent"; echo $?) \
	"saturn's checkout is the PC's: changed, new and deleted files laid on, override.cfg never sent"
treesha="$(printf '%s' "$line" | sed -E 's/.*tree=([0-9a-f]{40}).*/\1/')"
newblob="$(cd "$pc" && git hash-object scripts/new.txt)"
check $(cd "$home/psykinetic" && ! git cat-file -e "$treesha" 2>/dev/null && ! git cat-file -e "$newblob" 2>/dev/null \
	&& git cat-file -e "$sha^{commit}"; echo $?) "saturn's store holds HEAD's commit, and neither the snapshot's tree nor its new file"
check $(cd "$pc" && ! git cat-file -e "$treesha" 2>/dev/null && ! git cat-file -e "$newblob" 2>/dev/null; echo $?) \
	"nor does the PC's"
check $(printf '%s\n' "$log" | grep -qx "xdg $home/jobs/.data/jobtest" && printf '%s\n' "$log" | grep -qx "llm http://127.0.0.1:9/api/chat"; echo $?) \
	"its own user:// (~/jobs/.data/jobtest) and the game's mind at nothing"
# Above the listed offsets and the hashed range (5600 + 200 x 100): its ledger slot's, 0.
check $(printf '%s\n' "$log" | grep -qx "port 25600"; echo $?) "its test ports at its slot's offset, 25600 ($(printf '%s\n' "$log" | grep '^port' | sort -u | tr '\n' ' '))"
check $([ "$(imports)" = 2 ] && [ "$(in_files)" = 0 ] && [ -z "$(ls "$home/jobs/.ledger" 2>/dev/null)" ]; echo $?) \
	"first use imported twice; nothing left in .in or the ledger ($(imports), $(in_files))"

echo "== again: no bundle, no import; a new class_name: one =="
run tests/a_test.tscn
check $([ $code = 0 ] && [ "$(imports)" = 2 ] && ! printf '%s' "$out" | grep -q '(bundled)'; echo $?) "nothing changed: no import, nothing bundled ($code, $(imports))"
printf 'extends Node\nclass_name Beta\n' >"$pc/scripts/beta.gd"
run tests/a_test.tscn
check $([ $code = 0 ] && [ "$(imports)" = 3 ]; echo $?) "a new class_name: imported once ($code, $(imports))"
rm "$pc/scripts/beta.gd"
run tests/fail_test.tscn
check $([ $code = 1 ] && printf '%s' "$out" | grep -q '^REMOTE scene: FAIL'; echo $?) "a failing scene fails ($code)"
cp "$pc/tests/run.sh" "$tmp/run.sh.kept"
printf '#!/usr/bin/env bash\nexit 7\n' >"$pc/tests/run.sh"
run tests/a_test.tscn
check $([ $code = 1 ] && printf '%s' "$out" | grep -q '^REMOTE scene: FAIL'; echo $?) "run.sh's own exit 7 on saturn is a fail, never \"run it here\" ($code)"
cp "$tmp/run.sh.kept" "$pc/tests/run.sh"

echo "== refused by the filter: nothing sent, run here =="
: >"$home/scenes.log"
for case in "scripts/my_token.txt:plain" "project.godot:changed" "scripts/conf.txt:api_key = x" "scripts/pw.txt:password: hunter"; do
	file="${case%%:*}"
	cp "$pc/$file" "$tmp/kept" 2>/dev/null || rm -f "$tmp/kept"
	printf '%s\n' "${case#*:}" >"$pc/$file"
	run tests/a_test.tscn
	check $([ $code = 7 ] && printf '%s' "$out" | grep -q "here: $file is refused" && [ "$(in_files)" = 0 ] && [ ! -s "$home/scenes.log" ]; echo $?) \
		"$file refused, named, nothing sent ($code: $(printf '%s' "$out" | tail -1))"
	if [ -f "$tmp/kept" ]; then cp "$tmp/kept" "$pc/$file"; else rm -f "$pc/$file"; fi
done
printf 'func f():\n\tpass\n' >>"$pc/scripts/main.gd"
run tests/a_test.tscn
check $([ $code = 0 ]; echo $?) "an edit to a file whose HEAD holds a token-like line: sent, only its added lines read ($code: $(printf '%s' "$out" | grep '^here' | tail -1))"
printf 'var secret = "x"\n' >>"$pc/scripts/main.gd"
: >"$home/scenes.log"
run tests/a_test.tscn
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "here: scripts/main.gd is refused (it holds what reads as a key or a token, in a line it adds over HEAD)" \
	&& [ "$(in_files)" = 0 ] && [ ! -s "$home/scenes.log" ]; echo $?) "a token-like line added to it: refused, named, nothing sent ($code)"
(cd "$pc" && git checkout -q -- scripts/main.gd)
head -c 3000000 /dev/urandom >"$pc/scripts/big.png"
PSYKINETIC_JOBS_TEST_CAP_KB=1024 run tests/a_test.tscn
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "over its cap of 1024 KB" && [ "$(in_files)" = 0 ]; echo $?) "over the snapshot's cap: run here ($code: $(printf '%s' "$out" | tail -1))"
rm "$pc/scripts/big.png"

echo "== a usage fault =="
for bad in "tests/../x_test.tscn" "tests/net_test.tscn" "x.tscn" "tests/nothere_test.tscn"; do
	run "$bad"
	check $([ $code = 2 ]; echo $?) "'$bad' refused ($code)"
done
run tests/net_test.tscn
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "net_test runs alone as the net kind"; echo $?) "net_test refused by its own name ($code)"
: >"$home/scenes.log"
run tests/free_net_test.tscn
check $([ $code = 0 ] && grep -q "^scene .*tests/free_net_test.tscn" "$home/scenes.log"; echo $?) "free_net_test, a name with net_test inside it: run on saturn ($code: $(printf '%s' "$out" | tail -1))"
out="$(cd "$pc" && timeout 60 bash tools/remote_jobs.sh scene --tree .. -- tests/a_test.tscn 2>&1)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "its first a letter or digit"; echo $?) "tree '..' refused ($code)"

echo "== saturn's side alone (its script, run here as saturn's) =="
(cd "$pc" && bash tools/remote_jobs.sh script) >"$tmp/saturn.sh"
headsha="$(cd "$pc" && git rev-parse HEAD)"
# A job of [tree] with [tree sha], its tar in .in, run in the background (stderr to [where]).
job_tar() {
	mkdir -p "$tmp/send" "$home/jobs/.in"; rm -rf "$tmp/send"/*
	: >"$tmp/send/deleted"
	tar -cf "$home/jobs/.in/$1.tar" -C "$tmp/send" .
}
saturn() {  # tree treesha said scenes...
	t="$1"; ts="$2"; said="$3"; shift 3
	job_tar "$t"
	HOME="$home" bash "$tmp/saturn.sh" scene "$t" "$headsha" "$ts" 600 "$said" "$t.tar" "$@"
}
headtree="$(cd "$pc" && git rev-parse 'HEAD^{tree}')"
# The checkout is laid from HEAD alone here, but scripts/keep.txt and new.txt are no longer HEAD's.
(cd "$pc" && git checkout -q -- scripts/keep.txt && rm -f scripts/new.txt override.cfg && git checkout -q -- scripts/gone.txt)
out="$(saturn mismatch 0123456789012345678901234567890123456789 "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "not the snapshot's"; echo $?) "a checkout that is not the snapshot: run here ($code)"
out="$(saturn same "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "HEAD's own tree passes ($code: $(printf '%s' "$out" | tail -1))"
out="$(HOME="$home" bash "$tmp/saturn.sh" scene .. "$headsha" "$headtree" 600 "floor=0;mem=64" "dots.tar" tests/a_test.tscn 2>&1)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "a malformed job line" && [ ! -e "$home/jobs/j-.." ]; echo $?) "saturn's side: tree '..' refused, nothing under ~/jobs made ($code)"
out="$(saturn net "$headtree" "floor=0;mem=64" tests/net_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "net_test is no scene"; echo $?) "saturn's side: net_test refused by its own name ($code)"
out="$(saturn freenet "$headtree" "floor=0;mem=64" tests/free_net_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "saturn's side: free_net_test passes ($code: $(printf '%s' "$out" | tail -1))"
out="$(saturn disk "$headtree" "floor=999999;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "saturn's disk has"; echo $?) "under saturn's disk floor: run here ($code)"
out="$(saturn cap "$headtree" "floor=0;mem=64;cap=1" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "over its cap"; echo $?) "~/jobs over its cap: run here ($code)"

echo "== job folders no job has used in CLEAR_DAYS days (978 amended (8)) =="
R="$home/psykinetic"
old_folder() {  # tree [days ago]: a job folder as a job makes it, its user:// beside it
	git -C "$R" worktree add -q --force --detach "$home/jobs/j-$1" HEAD && mkdir -p "$home/jobs/.data/$1/x"
	[ -n "${2:-}" ] && touch -d "$2 days ago" "$home/jobs/j-$1"
	return 0
}
sleep 600 & held=$!; bg="$bg $held"
old_folder old1 10; old_folder old2 9; old_folder oldpid 12; old_folder oldlive 11; old_folder recent; old_folder oldmine 20
mkdir -p "$home/jobs/.pids" "$home/jobs/.ledger"
echo "1 1 1" >"$home/jobs/.pids/oldpid"
echo "run 1.8 $(date +%s) 0 scene" >"$home/jobs/.ledger/0000000000000000001-oldlive-$held"
out="$(saturn oldmine "$headtree" "floor=0;mem=64;clear=7;clearmost=1" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && [ ! -e "$home/jobs/j-old1" ] && [ -d "$home/jobs/j-old2" ] && printf '%s' "$out" | grep -q "remote: cleared ~/jobs/j-old1: no job in 10 days, [0-9]* MB" \
	&& ! printf '%s' "$out" | grep -q "j-old2"; echo $?) "the oldest unused folder cleared, one at a time at clearmost=1 ($code: $(printf '%s' "$out" | grep cleared))"
out="$(saturn oldmine "$headtree" "floor=0;mem=64;clear=7" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && [ ! -e "$home/jobs/j-old2" ] && [ ! -e "$home/jobs/.data/old1" ] && [ ! -e "$home/jobs/.data/old2" ] \
	&& ! git -C "$R" worktree list | grep -q "j-old[12]" && [ -z "$(ls "$home/jobs/.clearing" 2>/dev/null)" ]; echo $?) \
	"the next: the second cleared, both user:// folders and git registrations gone, nothing left aside ($code)"
check $([ -d "$home/jobs/j-oldpid" ] && [ -d "$home/jobs/j-oldlive" ] && [ -d "$home/jobs/j-recent" ] && [ -d "$home/jobs/.data/oldpid/x" ] \
	&& ! printf '%s' "$out" | grep -q "j-old\(pid\|live\|mine\)\|j-recent"; echo $?) \
	"kept: a tree with a pid file, a tree with a live ticket, a folder used today, the asker's own"
check $([ -n "$(find "$home/jobs" -maxdepth 1 -name j-oldmine -mmin -5)" ]; echo $?) "the asker's folder touched by its job: its time is its last job's"
check $([ "$(grep -c "cleared ~/jobs/j-old[12]: no job in" "$home/jobs/.clears.log")" = 2 ] && grep -q "(at oldmine's scene)" "$home/jobs/.clears.log"; echo $?) \
	"each removal in ~/jobs/.clears.log"
rm -f "$home/jobs/.ledger/"* "$home/jobs/.pids/oldpid"
touch -d "30 days ago" "$home/jobs/j-recent"
out="$(saturn same "$headtree" "floor=0;mem=64;cap=1" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && [ ! -e "$home/jobs/j-recent" ] && printf '%s' "$out" | grep -q "cleared ~/jobs/j-recent" && printf '%s' "$out" | grep -q "over its cap"; echo $?) \
	"cleared before the cap is read; still over it: run here ($code)"
kill "$held" 2>/dev/null

echo "== the ledger =="
mkdir -p "$home/land/.busy"; echo "physics 2b928b9f7" >"$home/land/.busy/holder"
out="$(saturn busy "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "it yields to a landing, which holds saturn's slot (physics 2b928b9f7)" \
	&& printf '%s' "$out" | grep -q "queue waited out"; echo $?) "a landing's slot: the job yields and says so, then run here ($code)"
rm -rf "$home/land/.busy"
sleep 600 & alive=$!; bg="$bg $alive"
L="$home/jobs/.ledger"
now=$(date +%s)
echo "run 1.8 $now" >"$L/0000000000000000001-other-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn tests/b_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "one other job: admitted ($code)"
echo "run 1.8 $now" >"$L/0000000000000000002-third-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "2 jobs run, 2 at most"; echo $?) "two running: waits ($code)"
rm -f "$L/0000000000000000002-third-$alive"
echo "run 1.8 $now" >"$L/0000000000000000002-mine-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "mine's own other job runs"; echo $?) "its own tree's job running: waits ($code)"
rm -f "$L/0000000000000000002-mine-$alive"
echo "wait 1.8 0" >"$L/0000000000000000003-early-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "behind early's job"; echo $?) "a job waiting ahead: first come ($code)"
rm -f "$L/0000000000000000003-early-$alive"
# Its start owed only in its first minute: the rows above can take more than that on a busy PC (12-20: 24 minutes a run).
now=$(date +%s)
echo "run 1.8 $now" >"$L/0000000000000000001-other-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=11;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "11 GB free less 1.8 owed is under 1.8 + 8"; echo $?) "short of memory, a start's estimate owed: waits ($code: $(printf '%s' "$out" | grep waits))"
rm -f "$L/"*
echo "wait 1.8 0" >"$L/0000000000000000003-dead-999999"
echo "run 1.8 $now" >"$L/0000000000000000004-dead2-999998"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && [ -z "$(ls "$L")" ]; echo $?) "tickets of shells that are gone: dropped, admitted ($code: $(ls "$L"))"

echo "== a load check's own line, outside the two at once (TASK 109 3a) =="
saturn_check() {  # tree said
	job_tar "$1"
	HOME="$home" bash "$tmp/saturn.sh" load_check "$1" "$headsha" "$headtree" 600 "$2" "$1.tar" res://scripts/alpha.gd
}
rm -f "$L/"*
now=$(date +%s)
echo "run 1.8 $now 0 scene" >"$L/0000000000000000001-other-$alive"
echo "run 1.8 $now 1 scene" >"$L/0000000000000000002-third-$alive"
out="$(saturn_check lca "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 0 ] && ! printf '%s' "$out" | grep -q "jobs run"; echo $?) "two jobs running: a load check admitted beside them ($code: $(printf '%s' "$out" | grep waits))"
rm -f "$L/"*
# The coordinator's read: a load check holds neither of the two slots (their test ports' offsets).
# A scene runs in slot 0; a load check is admitted beside it and runs (its ticket read meanwhile);
# then a second scene is admitted: slot 1, never 2.
echo "run 1.8 $now 0 scene" >"$L/0000000000000000001-other-$alive"
echo 20 >"$home/lc_sleep"
( saturn_check lcslot "floor=0;mem=64;wait=6" >"$tmp/lcslot.out" 2>/dev/null ) &
lcslot=$!; bg="$bg $lcslot"
lc_ticket=""
for i in $(seq 1 60); do lc_ticket="$(cat "$L"/*-lcslot-* 2>/dev/null)"; case "$lc_ticket" in run*) break ;; esac; sleep 1; done
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
wait "$lcslot"; lc_code=$?
rm -f "$home/lc_sleep"
check $(printf '%s' "$lc_ticket" | grep -qE "^run 1.8 [0-9]+ 2 load_check$"; echo $?) "a load check admitted beside a scene: its ticket names its verb and a slot of its own, 2 ($lc_ticket)"
check $([ $code = 0 ] && [ $lc_code = 0 ] && printf '%s' "$out" | grep -q "(slot 1)$"; echo $?) \
	"a scene, then a load check, then a second scene: the second scene's slot is 1 ($code $lc_code: $(printf '%s' "$out" | grep 'test ports'))"
rm -f "$L/"*
echo "run 1.8 $now 0 scene" >"$L/0000000000000000001-other-$alive"
echo "run 1.8 $now 1 scene" >"$L/0000000000000000002-third-$alive"
echo "run 1.8 $now 2 load_check" >"$L/0000000000000000003-lcb-$alive"
out="$(saturn_check lca "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "a load check runs, one at a time"; echo $?) "a load check running: the next waits, one at a time ($code)"
rm -f "$L/"*
echo "wait 1.8 0 - load_check" >"$L/0000000000000000001-lcearly-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && ! printf '%s' "$out" | grep -q "behind lcearly's job"; echo $?) "a load check waiting ahead: a scene never waits on it ($code)"
out="$(saturn_check lca "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "behind lcearly's job"; echo $?) "a load check waiting ahead: first come among load checks ($code)"
rm -f "$L/"*
echo "wait 1.8 0 - scene" >"$L/0000000000000000001-early-$alive"
out="$(saturn_check lca "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "a scene waiting ahead: the load check passes it ($code)"
# 9 GB free and nothing owed: under its 1.8 and the 8 GB margin.
out="$(saturn_check lca "floor=0;mem=9;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "9 GB free less 0 owed is under 1.8 + 8"; echo $?) "its estimate and the margin still checked ($code: $(printf '%s' "$out" | grep waits))"
rm -f "$L/"*

echo "== two jobs at once: an offset each =="
rm -f "$L/"*
echo 6 >"$home/sleep"
: >"$home/scenes.log"
( saturn duo1 "$headtree" "floor=0;mem=64;wait=30" tests/a_test.tscn >"$tmp/duo1.out" 2>/dev/null ) &
duo1=$!; bg="$bg $duo1"
sleep 2
out="$(saturn duo2 "$headtree" "floor=0;mem=64;wait=30" tests/a_test.tscn 2>/dev/null)"; code=$?
wait "$duo1"; code1=$?
ports="$(grep '^port ' "$home/scenes.log" | sort -u | tr '\n' ' ')"
check $([ $code = 0 ] && [ $code1 = 0 ] && [ "$ports" = "port 25600 port 25800 " ] && ! printf '%s' "$out" | grep -q 'waits' \
	&& grep -q "offset 25600 (slot 0)" "$tmp/duo1.out" && printf '%s' "$out" | grep -q "offset 25800 (slot 1)"; echo $?) \
	"both ran together, each at its slot's offset ($code $code1: $ports)"
rm -f "$home/sleep" "$L/"*

echo "== the connection lost: its own ticket given back, only its own =="
echo 25 >"$home/sleep"
echo "run 1.8 $now" >"$L/0000000000000000001-other-$alive"
job_tar lost
( HOME="$home" exec bash "$tmp/saturn.sh" scene lost "$headsha" "$headtree" 600 "floor=0;mem=64" lost.tar tests/a_test.tscn >/dev/null 2>&- ) &
lost=$!; bg="$bg $lost"
sleep 3
during="$(ls "$L" | grep -c -- '-lost-')"
sleep 12
after="$(ls "$L" | grep -c -- '-lost-')"
check $([ "$during" = 1 ] && [ "$after" = 0 ] && [ -e "$L/0000000000000000001-other-$alive" ]; echo $?) \
	"its ticket given back within the watcher's ten seconds (held $during, then $after), the other's kept"
wait "$lost" 2>/dev/null
rm -f "$home/sleep" "$L/"*

echo "== what an earlier job left: only its own session's, from its start, in its checkout =="
# /proc/<pid>/stat's session and start, as the saturn script reads them (Cygwin's has both).
sid_start() { s="$(cat "/proc/$1/stat" 2>/dev/null)" || return 1; s="${s##*) }"; set -- $s; printf '%s %s' "$4" "${20}"; }
out="$(saturn left "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && [ -d "$home/jobs/j-left" ] && [ ! -e "$home/jobs/.pids/left" ]; echo $?) "a job that ends: its pid file gone with it ($code)"
WL="$home/jobs/j-left"
( cd "$WL" && exec sleep 600 ) & person=$!; bg="$bg $person"
sleep 1.5
sleep 600 & marker=$!; bg="$bg $marker"
read -r msid mstart <<<"$(sid_start "$marker")"
read -r _ mlead <<<"$(sid_start "$msid")"
sleep 1.5
( cd "$WL" && exec sleep 600 ) & leftover=$!; bg="$bg $leftover"
( cd "$tmp" && exec sleep 600 ) & outside=$!; bg="$bg $outside"
sleep 0.5
mkdir -p "$home/jobs/.pids"
echo "$msid ${mlead:-0} $mstart" >"$home/jobs/.pids/left"
out="$(saturn left "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
gone() { ! kill -0 "$1" 2>/dev/null; }
check $([ $code = 0 ] && gone "$leftover" && ! gone "$person" && ! gone "$outside" && ! gone "$marker" \
	&& printf '%s' "$out" | grep -q "stopping what left's earlier job (session $msid) left in .*: $leftover\$"; echo $?) \
	"the earlier job's own process in its checkout stopped; one older than the job and one outside the checkout kept ($code: $(printf '%s' "$out" | grep stopping))"
( cd "$WL" && exec sleep 600 ) & late=$!; bg="$bg $late"
sleep 0.5
echo "424242 1 $mstart" >"$home/jobs/.pids/left"
out="$(saturn left "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && ! gone "$late" && ! gone "$person" && ! printf '%s' "$out" | grep -q stopping; echo $?) "a session not its own: nothing stopped ($code)"
if [ -e "/proc/$msid" ]; then
	echo "$msid $(( ${mlead:-0} + 1 )) $mstart" >"$home/jobs/.pids/left"
	out="$(saturn left "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
	check $([ $code = 0 ] && ! gone "$late" && printf '%s' "$out" | grep -q "is a new one since left's earlier job: nothing stopped"; echo $?) \
		"its session's number given to a new leader since: nothing stopped ($code)"
fi
kill "$late" 2>/dev/null; wait "$late" 2>/dev/null
( cd "$WL" && exec sleep 600 ) & left2=$!; bg="$bg $left2"
sleep 0.5
read -r _ mlead <<<"$(sid_start "$msid")"
echo "$msid ${mlead:-0} $mstart" >"$home/jobs/.pids/left"
job_tar left
out="$(HOME="$home" bash "$tmp/saturn.sh" scene left 0123456789012345678901234567890123456789 "$headtree" 600 "floor=0;mem=64" left.tar tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 1 ] && printf '%s' "$out" | grep -q "saturn does not have" && [ -s "$home/jobs/.pids/left" ] && ! gone "$left2"; echo $?) \
	"a job that ends early (a sha saturn lacks): the earlier job's pid file left in place, its leftover untouched ($code)"
out="$(saturn left "$headtree" "floor=0;mem=64" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && gone "$left2" && ! gone "$person" && [ ! -e "$home/jobs/.pids/left" ] \
	&& printf '%s' "$out" | grep -q "stopping what left's earlier job (session $msid) left in .*: $left2\$"; echo $?) \
	"the next good job still stops that leftover, and its own file goes at its end ($code)"
kill "$person" "$late" "$outside" "$marker" 2>/dev/null

echo "== a load check on saturn (TASK 29) =="
(cd "$pc" && git checkout -q -- . && git clean -fdq)
printf 'extends Node\n' >"$pc/scripts/beta.gd"
out="$(cd "$pc" && PSYKINETIC_REMOTE_SAID="$tmp/said.txt" timeout 300 bash tools/remote_jobs.sh load_check -- res://scripts/alpha.gd res://scripts/beta.gd 2>&1)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -q "^LOAD res://scripts/alpha.gd ok" && printf '%s' "$out" | grep -q "^LOAD res://scripts/beta.gd ok" \
	&& printf '%s' "$out" | grep -q "^LOAD_CHECK: PASS" && printf '%s' "$out" | grep -q "^REMOTE load_check: PASS"; echo $?) \
	"its scripts loaded there, the snapshot's new one with them; its LOAD lines and verdict here ($code)"
check $(grep -q "^REMOTE load_check: PASS" "$tmp/said.txt" 2>/dev/null; echo $?) "saturn's lines teed to the gate's said file too (TASK 109 3c)"
printf 'extends Node\nfunc x(\n' >"$pc/scripts/bad.gd"
out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh load_check -- res://scripts/bad.gd 2>&1)"; code=$?
check $([ $code = 1 ] && printf '%s' "$out" | grep -q "^SCRIPT ERROR" && printf '%s' "$out" | grep -q "^LOAD_CHECK: FAIL" \
	&& printf '%s' "$out" | grep -q "^REMOTE load_check: FAIL"; echo $?) "a script that fails: its lines and FAIL, exit 1, never run here ($code)"
rm -f "$pc/scripts/bad.gd"
for bad in "res://../x.gd" "tests/a_test.tscn" "res://scripts/none.gd" ""; do
	out="$(cd "$pc" && timeout 60 bash tools/remote_jobs.sh load_check -- $bad 2>&1)"; code=$?
	check $([ $code = 2 ]; echo $?) "load_check '$bad': a usage fault, exit 2 ($code)"
done

echo "== an import on saturn, its files written here (TASK 29, term (4)) =="
(cd "$pc" && mkdir -p art && printf 'PNG' >art/pic.png && printf 'committed\n' >art/pic.png.import && git add -A && git commit -qm art)
printf 'edited here\n' >"$pc/art/pic.png.import"
printf 'PNG2' >"$pc/art/new.png"
printf 'art/pic.png.import\nart/new.png.import\nscripts/alpha.gd.uid\nscripts/other.txt\n' >"$home/import_makes"
n0="$(imports)"
out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh import 2>&1)"; code=$?
status="$(cd "$pc" && git status --porcelain --untracked-files=all | sort | tr '\n' ';')"
check $([ $code = 0 ] && [ "$(imports)" -gt "$n0" ] && printf '%s' "$out" | grep -q "^REMOTE import: PASS .* back=3$"; echo $?) \
	"imported there (asked, though nothing in its key changed), three files back ($code)"
check $(printf '%s' "$out" | grep -q "the import also made A scripts/other.txt: never sent back" && [ ! -e "$pc/scripts/other.txt" ]; echo $?) \
	"a file not *.import nor *.uid: named there, never written here"
check $(printf '%s' "$out" | grep -q "the import writes 3 file(s) here:" && printf '%s' "$out" | grep -qE "^  adds +art/new.png.import$" \
	&& printf '%s' "$out" | grep -qE "^  adds +scripts/alpha.gd.uid$" \
	&& printf '%s' "$out" | grep -qE "^  changes art/pic.png.import \(its copy here differs from HEAD's committed copy\)$"; echo $?) \
	"listed before writing: two adds, and a change named for its copy differing from HEAD's"
check $([ "$(cat "$pc/art/new.png.import")" = "made on saturn" ] && [ "$(cat "$pc/art/pic.png.import")" = "made on saturn" ] \
	&& [ "$(cat "$pc/scripts/alpha.gd.uid")" = "made on saturn" ]; echo $?) "the three written as saturn's import made them"
check $([ "$status" = " M art/pic.png.import;?? art/new.png;?? art/new.png.import;?? scripts/alpha.gd.uid;" ]; echo $?) \
	"git status: what it showed before and the files written, nothing else ($status)"
check $([ -z "$(ls "$home/jobs/.out" 2>/dev/null)" ]; echo $?) "its files' tar gone from saturn once fetched"
check $(printf '%s' "$out" | grep -q "an import on saturn does not refresh this checkout's .godot" \
	&& grep -qE "^[0-9a-f]{40} [0-9a-f]{40} " "$pc/.godot/imported_on_saturn"; echo $?) "it says the .godot here is not refreshed, and marks it (the guard)"
printf 'art/pic.png.import\n' >"$home/import_makes"; echo 8 >"$home/import_sleep"
printf 'edited again\n' >"$pc/art/pic.png.import"
( cd "$pc" && timeout 300 bash tools/remote_jobs.sh import >"$tmp/import_kept.out" 2>&1; echo $? >"$tmp/import_kept.code" ) &
importer=$!
sleep 5
printf 'edited during the run\n' >"$pc/art/pic.png.import"
wait "$importer"; out="$(cat "$tmp/import_kept.out")"; code="$(cat "$tmp/import_kept.code")"
check $([ "$code" = 0 ] && printf '%s' "$out" | grep -qE "^  kept +art/pic.png.import \(it changed here since the snapshot: not written\)$" \
	&& [ "$(cat "$pc/art/pic.png.import")" = "edited during the run" ]; echo $?) "a file changed here during the run: kept, named, not written ($code)"
rm -f "$home/import_sleep"
printf 'art/secret.png.import\n' >"$home/import_makes"
out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh import 2>&1)"; code=$?
check $([ $code = 1 ] && printf '%s' "$out" | grep -q "art/secret.png.import is refused by name: nothing written" && [ ! -e "$pc/art/secret.png.import" ] \
	&& printf '%s' "$out" | grep -q "^REMOTE import: FAIL"; echo $?) "a file the filter refuses: nothing written, exit 1 ($code)"
rm -f "$home/import_makes"
out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh import 2>&1)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -q "^REMOTE import: PASS .* back=0$" && ! printf '%s' "$out" | grep -q "writes"; echo $?) \
	"nothing changed by the import: nothing fetched or written ($code)"
touch "$home/import_fail"
out="$(cd "$pc" && timeout 300 bash tools/remote_jobs.sh import 2>&1)"; code=$?
check $([ $code = 1 ] && printf '%s' "$out" | grep -q "^REMOTE import: FAIL .*(the import, exit 1)"; echo $?) "an import that fails there: FAIL, exit 1 ($code)"
rm -f "$home/import_fail"
out="$(cd "$pc" && timeout 60 bash tools/remote_jobs.sh import -- x 2>&1)"; code=$?
check $([ $code = 2 ]; echo $?) "import with an argument: a usage fault ($code)"
(cd "$pc" && git checkout -q -- . && git clean -fdq)

echo "== a picture run (TASK 70): its ticket, then its run.sh =="
# A run laid as tools/remote_shot_saturn.sh lays it: ~/shots/<name>/in/run.sh, which says where and
# with what it ran, and what the ledger held meanwhile, and ends as $HOME/shot_exit says.
lay_shot() {
	mkdir -p "$home/shots/$1/in"
	cat >"$home/shots/$1/in/run.sh" <<'RUN'
echo "ran in $(pwd) with:$(printf ' [%s]' "$@")"
echo "ledger: $(ls "$HOME/jobs/.ledger" | sed 's/^[0-9]*-//; s/-[0-9]*$//' | tr '\n' ' ')$(cat "$HOME"/jobs/.ledger/*-shot-* 2>/dev/null | cut -d' ' -f1,2)"
sleep "$(cat "$HOME/shot_sleep" 2>/dev/null || echo 0)"
exit "$(cat "$HOME/shot_exit" 2>/dev/null || echo 0)"
RUN
}
shot() {  # name said args...
	n="$1"; said="$2"; shift 2
	HOME="$home" bash "$tmp/saturn.sh" shot mytree "$n" 600 "$said" -- "$@"
}
rm -f "$L/"*
lay_shot pic
out="$(shot pic "floor=0;mem=64;wait=6" --size 1920x1080 "a b" 2>/dev/null)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -qx "ran in $home/shots/pic with: \[--size\] \[1920x1080\] \[a b\]" \
	&& printf '%s' "$out" | grep -qx "ledger: shot run 4" && printf '%s' "$out" | grep -q "mytree's picture run pic holds the ledger's slot 10" \
	&& [ -z "$(ls "$L")" ] && [ ! -e "$home/jobs/.pids/shot-10" ]; echo $?) \
	"run in its folder with its args, under a ticket of its own (shot, 4 GB, slot 10), given back with its pid file ($code: $(printf '%s' "$out" | tr '\n' '|'))"
echo 6 >"$home/shot_exit"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 6 ] && [ -z "$(ls "$L")" ]; echo $?) "its run's own exit (6, void) comes back, its ticket given back ($code)"
rm -f "$home/shot_exit"
out="$(shot nowhere "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "no picture run laid in ~/shots/nowhere" && [ -z "$(ls "$L")" ]; echo $?) "no run laid: refused, no ticket ($code)"
out="$(shot ../pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "a malformed shot line"; echo $?) "a name out of ~/shots: refused ($code)"
mkdir -p "$home/land/.busy"; echo "physics 2b928b9f7" >"$home/land/.busy/holder"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "it yields to a landing" && ! printf '%s' "$out" | grep -q "ran in"; echo $?) \
	"a landing's slot: never started, refused after its wait ($code)"
rm -rf "$home/land/.busy"
now=$(date +%s)
# TASK 109 C: two picture runs at once, each in a slot of its own (10, 11), with its own pid file.
echo "run 4 $now 10 shot" >"$L/0000000000000000001-shot-$alive"
mkdir -p "$home/jobs/.pids"; echo "$$ 1 1" >"$home/jobs/.pids/shot-10"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -q "mytree's picture run pic holds the ledger's slot 11" && printf '%s' "$out" | grep -q "^ran in" \
	&& [ -f "$home/jobs/.pids/shot-10" ] && ! printf '%s' "$out" | grep -q "stopping what"; echo $?) \
	"another picture run runs: the second runs beside it in slot 11, the first's pid file never read as a dead run's ($code: $(printf '%s' "$out" | grep -E 'slot|waits'))"
rm -f "$home/jobs/.pids/shot-10"
echo "run 4 $now 11 shot" >"$L/0000000000000000001-shot2-$alive"
mv "$L/0000000000000000001-shot2-$alive" "$L/0000000000000000002-shot-$alive"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "2 picture runs run, 2 at most" && ! printf '%s' "$out" | grep -q "ran in"; echo $?) \
	"two picture runs run: a third waits ($code)"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -q "(slot 0)$"; echo $?) "two picture runs run: a scene keeps its slot, slot 0 ($code: $(printf '%s' "$out" | grep -E 'waits|test ports'))"
echo "run 1.8 $now 0 scene" >"$L/0000000000000000003-other-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "3 jobs run with the picture runs, 3 at most"; echo $?) "two picture runs and a scene: a second scene waits, three in all ($code)"
rm -f "$L/0000000000000000003-other-$alive" "$L/0000000000000000002-shot-$alive"
# TASK 109 A, with C's two: a picture run waiting on two picture runs holds nobody behind it, and keeps its place.
echo "run 4 $now 11 shot" >"$L/0000000000000000002-shot-$alive"
echo "wait 4 0" >"$L/0000000000000000003-shot-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ] && ! printf '%s' "$out" | grep -q "behind shot's job" && [ -f "$L/0000000000000000002-shot-$alive" ]; echo $?) \
	"a picture run waiting on a picture run: the scene behind it passes it ($code: $(printf '%s' "$out" | grep waits))"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "2 picture runs run, 2 at most" && ! printf '%s' "$out" | grep -q "ran in"; echo $?) \
	"a picture run behind it still waits, two at most ($code)"
rm -f "$L/0000000000000000001-shot-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "behind shot's job"; echo $?) \
	"one picture run running: the waiting one could start, it keeps its place, first come ($code)"
rm -f "$L/0000000000000000002-shot-$alive" "$L/0000000000000000003-shot-$alive"
now=$(date +%s)
echo "run 4 $now" >"$L/0000000000000000001-shot-$alive"
echo "run 1.8 $now" >"$L/0000000000000000002-other-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "a picture run and a scene: a second scene runs, the scenes keep their two (TASK 109 C) ($code)"
rm -f "$L/0000000000000000002-other-$alive"
out="$(saturn mine "$headtree" "floor=0;mem=13;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "13 GB free less 4 owed is under 1.8 + 8"; echo $?) "a picture run's start owes its 4 GB to a scene ($code: $(printf '%s' "$out" | grep waits))"
rm -f "$L/"*
echo "wait 1.8 0" >"$L/0000000000000000003-early-$alive"
out="$(shot pic "floor=0;mem=64;wait=6" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "behind early's job"; echo $?) "a scene waiting ahead: first come, a picture run too ($code)"
rm -f "$L/"*
head -c 200000 /dev/zero >"$home/shots/pic/in/bulk"
out="$(shot pic "floor=0;mem=64;wait=6;shots=100" 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "~/shots holds .* over its cap"; echo $?) "~/shots over its cap: refused ($code)"
rm -f "$home/shots/pic/in/bulk"
echo 25 >"$home/shot_sleep"
( HOME="$home" exec bash "$tmp/saturn.sh" shot mytree pic 600 "floor=0;mem=64" -- >/dev/null 2>&- ) &
lost=$!; bg="$bg $lost"
sleep 3
during="$(ls "$L" | grep -c -- '-shot-')"
sleep 12
after="$(ls "$L" | grep -c -- '-shot-')"
check $([ "$during" = 1 ] && [ "$after" = 0 ]; echo $?) "the connection lost: its ticket given back within ten seconds (held $during, then $after)"
wait "$lost" 2>/dev/null
rm -f "$home/shot_sleep" "$L/"*
out="$(cd "$pc" && timeout 120 bash tools/remote_jobs.sh shot -- pic --tour verify 2>&1)"; code=$?
check $([ $code = 0 ] && printf '%s' "$out" | grep -qx "ran in $home/shots/pic with: \[--tour\] \[verify\]" \
	&& printf '%s' "$out" | grep -q "jobtest's picture run pic"; echo $?) "from the PC: remote_jobs.sh shot -- <name> <args> ($code)"
out="$(cd "$pc" && timeout 60 bash tools/remote_jobs.sh shot -- 'Bad Name' 2>&1)"; code=$?
check $([ $code = 2 ]; echo $?) "from the PC: a bad name is a usage fault ($code)"
out="$(saturn shot "$headtree" "floor=0;mem=64;wait=6" tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "the tree name shot is the picture runs' own" && [ ! -e "$home/jobs/j-shot" ] && [ -z "$(ls "$L")" ]; echo $?) \
	"saturn's side: a scene of a tree named shot refused, no ticket ($code)"
out="$(cd "$pc" && PSYKINETIC_TREE=shot timeout 60 bash tools/remote_jobs.sh scene -- tests/a_test.tscn 2>&1)"; code=$?
check $([ $code = 2 ] && printf '%s' "$out" | grep -q "the tree name shot is the picture runs' own"; echo $?) "from the PC: --tree shot on a scene is a usage fault ($code)"
out="$(cd "$pc" && timeout 60 bash tools/remote_jobs.sh load_check --tree shot -- res://scripts/alpha.gd 2>&1)"; code=$?
check $([ $code = 2 ]; echo $?) "from the PC: --tree shot on a load check too ($code)"

echo "== saturn's quiet window (394 amended (73)) =="
# The window as the gate's heavy_job.py says it, in the script sent; the test's clock its own (quietnow=HHMM).
cp tools/heavy_job.py "$pc/tools/"
(cd "$pc" && bash tools/remote_jobs.sh script) >"$tmp/saturn_q.sh"
check $([ "$(head -1 "$tmp/saturn_q.sh")" = 'QUIET_WINDOW=0205\ 0305' ] && [ "$(head -1 "$tmp/saturn.sh")" = "QUIET_WINDOW=''" ]; echo $?) \
	"the script sent carries the gate's window ($(head -1 "$tmp/saturn_q.sh")); none where the gate's file is not there"
rm -f "$L/"*
out="$(HOME="$home" bash "$tmp/saturn_q.sh" shot mytree pic 600 "floor=0;mem=64;wait=6;quietnow=0230" -- 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "saturn's quiet window 02:05-03:05 .*not a fault; a picture run never starts there: resend after it" \
	&& ! printf '%s' "$out" | grep -q "^ran in" && [ -z "$(ls "$L")" ]; echo $?) "inside the window saturn refuses a picture run, exit 7, nothing run, no ticket left ($code)"
job_tar quietlc
out="$(HOME="$home" bash "$tmp/saturn_q.sh" load_check quietlc "$headsha" "$headtree" 600 "floor=0;mem=64;quietnow=0230" quietlc.tar res://scripts/alpha.gd 2>/dev/null)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "a load check runs here" && [ -z "$(ls "$L")" ]; echo $?) "a load check: here at once, exit 7 ($code)"
job_tar quietsc
out="$(HOME="$home" timeout 12 bash "$tmp/saturn_q.sh" scene quietsc "$headsha" "$headtree" 600 "floor=0;mem=64;wait=6;quietnow=0230" quietsc.tar tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 124 ] && printf '%s' "$out" | grep -q "^remote: quietsc's job waits: saturn's quiet window 02:05-03:05 .*on at its end" \
	&& ! printf '%s' "$out" | grep -q "RESULT" && [ -z "$(ls "$L")" ]; echo $?) \
	"a scene waits there, never sent back here, its wait not counted (past wait=6: still waiting at 12 s, then stopped: its ticket given back, $code)"
rm -f "$L/"*
job_tar quietsc
out="$(HOME="$home" bash "$tmp/saturn_q.sh" scene quietsc "$headsha" "$headtree" 600 "floor=0;mem=64;quietnow=0305" quietsc.tar tests/a_test.tscn 2>/dev/null)"; code=$?
check $([ $code = 0 ]; echo $?) "at 03:05 the same scene runs ($code: $(printf '%s' "$out" | tail -1))"
out="$(cd "$pc" && HEAVY_JOBS_DIR="$tmp/gate" HEAVY_JOB_TEST_QUIET_NOW=02:30 timeout 120 bash tools/remote_jobs.sh shot -- pic 2>&1)"; code=$?
check $([ $code = 7 ] && printf '%s' "$out" | grep -q "^here: saturn's quiet window 02:05-03:05 .*resend after it" && ! printf '%s' "$out" | grep -q "^ran in"; echo $?) \
	"from the PC inside the window: a picture run refused before anything is sent, exit 7 ($code)"
rm -f "$pc/tools/heavy_job.py" "$L/"*
rm -rf "$home/shots"

echo "== saturn does not answer =="
out="$(cd "$pc" && PSYKINETIC_REMOTE_HERE="$tmp/nowhere" timeout 60 bash tools/remote_jobs.sh scene -- tests/a_test.tscn 2>&1)"; code=$?
check $([ $code = 8 ] && printf '%s' "$out" | grep -q "saturn does not answer"; echo $?) "no saturn: exit 8 ($code)"
(cd "$pc" && PSYKINETIC_REMOTE_HERE="$tmp/nowhere" timeout 60 bash tools/remote_jobs.sh available); code=$?
check $([ $code = 8 ]; echo $?) "available: 8 ($code)"
(cd "$pc" && timeout 60 bash tools/remote_jobs.sh available); code=$?
check $([ $code = 0 ]; echo $?) "available, saturn set up: 0 ($code)"

kill "$alive" 2>/dev/null
if [ "$failed" = 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL ($failed)"; exit 1; fi
