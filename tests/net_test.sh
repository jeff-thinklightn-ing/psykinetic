#!/usr/bin/env sh
# Network test: one headless --server and two headless --client instances on
# localhost. Each client orders its player to move; the server's log must show
# both players moving with a consistent occupancy map.
# Exit code 0 = all assertions passed, 1 = any failed.
# Godot is taken from $GODOT_PATH, or `godot` on PATH.
set -u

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
LOGS="$(mktemp -d)"
. tests/test_ports.sh
# The phases run at once (decision 279), each group on ports of its own:
# phases 1 and 2 (2 reads 1's snapshot) on PORT, 3 on PORT + 1, 4 on PORT + 2,
# 5 on PORT + 3 with its console on PORT + 4, 6 on PORT + 7, 7 on PORT + 8,
# 8 on PORT + 5 (PORT + 6 is free).
PORT=$((17760 + PORT_OFFSET))
ADMIN=$((PORT + 4))
TOKEN=test-secret
STATE="$LOGS/world.json"
# Fixed identities for the players whose return we check.
ID_C=c0ffee00-0000-4000-8000-00000000000c
ID_D=d0d0d0d0-0000-4000-8000-00000000000d
ID_R=5e5e5e5e-0000-4000-8000-00000000000e
ID_L=1a1a1a1a-0000-4000-8000-00000000001f

# Every instance quits when the script makes its file ($LOGS/<name>.done),
# once what the phase waits for is in the logs; nothing waits a fixed time,
# so a loaded machine only makes it slower.
# A client in the game sees 20 more ticks before it reports. --test-exit-after
# is only a backstop for a run that hangs.
start() {
	name="$1"
	shift
	"$GODOT" --log-file "$(godot_log "net_$name")" --headless --path . "$@" "--port=$P" "--test-exit-on=$LOGS/$name.done" \
		</dev/null >"$LOGS/$name.log" 2>"$LOGS/$name.err" &
	eval "pid_$name=$! started_$name=$SECONDS"
}
# The phase's server, which quits last. Its world is test_room, not the
# world's start zone (levels/world_map.json, decision 300).
server() {
	SERVER="$1"
	start "$@" --map=test_room --test-exit-after=300
}
# A client of this phase.
client() {
	CLIENTS="$CLIENTS $1"
	start "$@" --test-exit-after=240
}
# Tells one instance to report and quit, and waits until it has. One that
# died on a signal (exit 128 or more: a segfault is 139) is noted in the
# gate's log with its role and crash block (crash_note); one that never got
# past the banner, too (banner_note).
quit() {
	touch "$LOGS/$1.done" "$LOGS/$1.done.quit"
	code=0
	eval "wait \$pid_$1" || code=$?
	if [ "$code" -ge 128 ]; then
		crash_note "$1" "$code"
	elif ! cat "$LOGS/$1.log" "$LOGS/$1.err" 2>/dev/null | grep -v -q -E '^Godot Engine v|^[[:space:]]*$'; then
		banner_note "$1" "$code"
	fi
	return 0
}
# An instance <name> that exited, <code>, with nothing in its log but the
# banner (decision 530 amended (3), observability only: nothing is retried;
# enemy-ai's net_test of 2026-10-20 lost Gus so in phase 3). Checked once it
# has exited, so one merely slow to start when quit() came early is not
# taken for it: main.gd arms both test exits only after the level is loaded
# and printed, so any instance that quits through them has written more.
banner_note() {
	eval "lived=\$((SECONDS - started_$1))"
	detail="net_test $1 never got past the banner by quit (exit $2, ${lived} s after launch)"
	noted="$(python -B tools/heavy_job.py note "$(basename "$(pwd)")" launch "$detail" 2>/dev/null || echo "$detail")"
	echo "  ($noted)"
}
# An instance <name> that died on a signal, exit <code> (decision 530
# amended (2), observability only: nothing is retried): its role, and from
# its log the crash, top frame and whole backtrace, as tests/run.sh notes a
# scene's, so heavy_job summary groups net_test's crashes by top frame with
# the suite's.
crash_note() {
	detail="net_test $1 exit $2, killed by a signal"
	if cat "$LOGS/$1.log" "$LOGS/$1.err" 2>/dev/null | grep -q '^CrashHandlerException:'; then
		frames="$(cat "$LOGS/$1.log" "$LOGS/$1.err" | grep -E '^\[[0-9]+\] ' | sed -E 's/^\[[0-9]+\] [0-9a-fx]+ \(([^)]*)\).*/\1/' | tr '\n' ' ')"
		detail="$detail; crashed ($(cat "$LOGS/$1.log" "$LOGS/$1.err" | grep -m 1 '^CrashHandlerException:' | sed 's/^CrashHandlerException: //')) at ${frames%% *}; backtrace: ${frames% }"
	fi
	noted="$(python -B tools/heavy_job.py note "$(basename "$(pwd)")" launch "$detail" 2>/dev/null || echo "$detail")"
	echo "  (crashed: ${noted%%; backtrace:*})"
}
# The end of a phase: the clients report, and once all have (each one's last
# view still has the others) they quit; then the server.
finish() {
	for name in $CLIENTS; do touch "$LOGS/$name.done"; done
	for name in $CLIENTS; do wait_for "$name" '\[test\] slots: '; done
	for name in $CLIENTS; do quit "$name"; done
	quit "$SERVER"
	CLIENTS=""
}
# Waits until <name>.log has <count> (default 1) lines matching <regex>,
# for WAIT_LIMIT seconds at most; giving up only shows in the checks.
WAIT_LIMIT="${NET_TEST_WAIT:-120}"
wait_for() {
	waited=0
	# A log not made yet counts 0 (grep -c prints nothing for a missing file).
	until n="$(grep -cE "$2" "$LOGS/$1.log" 2>/dev/null)"; [ "${n:-0}" -ge "${3:-1}" ]; do
		waited=$((waited + 1))
		if [ "$waited" -gt $((WAIT_LIMIT * 4)) ]; then
			echo "  (gave up waiting for /$2/ in $1.log)"
			return 1
		fi
		sleep 0.25
	done
}
# The same, in any one of several logs: wait_any <regex> <name>...
wait_any() {
	regex="$1"
	shift
	waited=0
	while :; do
		for name in "$@"; do
			grep -qE "$regex" "$LOGS/$name.log" 2>/dev/null && return 0
		done
		waited=$((waited + 1))
		if [ "$waited" -gt $((WAIT_LIMIT * 4)) ]; then
			echo "  (gave up waiting for /$regex/ in $*)"
			return 1
		fi
		sleep 0.25
	done
}
# A line to the restart phase's console, its reply printed.
admin() {
	exec 3<>"/dev/tcp/127.0.0.1/$ADMIN"
	printf '%s\n' "$*" >&3
	cat <&3
	exec 3<&-
}
CLIENTS=""
GOOD="--client --address=127.0.0.1 --token=$TOKEN"

phase_1_2() {
	P=$PORT
	# Phase 1. The server's sim waits until both players are in, so its ticks
	# count from the same start whenever each process got going. Client 1 joins
	# first, as Player1 at (11, 2); three tiles west is Crate1, so its move ends
	# by pushing the crate to (7, 2). Client 2 joins as Player2 on the next start
	# tile, (12, 1), and walks to (10, 1). Both are then one step from (9, 1), and
	# at server tick 70 both click it; the server holds tick 70 until both
	# are in, so they set off on one tick. Both walk free (703): the server
	# lets only one of them have the tile, and the other stops beside it.
	server server --server --still-monsters --no-companions "--token=$TOKEN" "--state=$STATE" \
		--test-wait-players=2 --test-hold=70,2 --test-update
	wait_for server 'listening on port'
	client client1 $GOOD --test-move=-3,0 --test-contest=9,1,70
	wait_for server 'joined as Player1 '
	client client2 $GOOD --test-move=-2,0 --test-contest=9,1,70
	wait_any 'reached the contested tile \(9, 1\)' client1 client2
	# A third client with the wrong token must be rejected and never get a player.
	client client3 --client --address=127.0.0.1 --token=wrong-secret --test-move=0,1
	# A fourth joins with no mode argument, from a settings file like an exported
	# client: once the contest is over, so it is Player3 on (11, 2), which client 1
	# left, and walks to (11, 3).
	printf 'address=127.0.0.1\nport=%s\ntoken=%s\nplayer_id=%s\nname=Casey\n' "$PORT" "$TOKEN" "$ID_C" >"$LOGS/settings.cfg"
	client client4 "--settings=$LOGS/settings.cfg" --test-move=0,1
	# A fifth has the right token but is an older build with another protocol:
	# turned away as out of date (decision 239: only the protocol decides).
	client client5 $GOOD --test-version=0.0.1 --test-protocol=old-build
	# A sixth has the right token and version number but is a different build.
	client client6 $GOOD --test-protocol=stale-build
	# A seventh is a newer build with another protocol: the server is the one out of date.
	client client7 $GOOD --test-version=99.0.0 --test-protocol=new-build
	wait_for client4 '\[test\] Player[0-9]+ arrived'
	wait_for client3 'authentication failed'
	wait_for client5 'client out of date'
	wait_for client6 'build mismatch'
	wait_for client7 'server out of date'
	# An eighth is an older build with the server's protocol and no `stay` of its
	# own (--test-update; this server turns older clients away even on loopback,
	# as the box does): turned away as out of date (430 amended (1)), and not an
	# exported game, so it joins again once with `stay`, as it is, and plays.
	client client8 $GOOD --test-version=0.0.1 --test-update
	wait_for client8 'client out of date'
	# A ninth is older with ANOTHER protocol too, and no `stay` of its own: turned
	# away, it joins again once with `stay` (the cancel's way), is turned away
	# again, and that is final: not a second fetch, never a player.
	client client9 $GOOD --test-version=0.0.3 --test-protocol=old-build --test-update
	wait_for client9 'client out of date' 2
	wait_for server 'peer [0-9]+ is v0\.0\.1, the server v[0-9.]+: the same protocol'
	finish

	# Phase 2: the server restarts from its snapshot. Casey (client 4's id) must
	# come back where she left; a second Casey joining while she is on takes
	# her place (721: the newest wins), and the first is told so and stays
	# off; and Dana is new.
	server server2 --server --still-monsters --no-companions "--token=$TOKEN" "--state=$STATE"
	wait_for server2 'listening on port'
	client clientC "--settings=$LOGS/settings.cfg"
	wait_for server2 'Casey \(#[0-9]+\) joined'
	client clientE $GOOD "--player-id=$ID_C" --name=Impostor
	wait_for clientC 'you joined from elsewhere'
	wait_for server2 'Impostor \(#[0-9]+\) joined'
	client clientD $GOOD "--player-id=$ID_D" --name=Dana
	wait_for server2 'Dana \(#[0-9]+\) joined'
	finish
}

phase_3() {
	P=$((PORT + 1))
	# Phase 3: Fay and Gus walk to opposite ends of the two-wide passage along
	# the bottom of the room, both on its row 12, then at tick 120 cross it
	# toward each other along that row: head-on, whatever the timing (decision
	# 724; physics: after a stall both met face to face and stayed). Tick 120,
	# not 70: each walk is 10 or 11 cells (about 33 ticks), but a loaded
	# client walks no faster than its frames (FreeNet.Own.hold counts at most
	# 0.1 s of a frame), and on 2026-11-08 Gus was a cell short at tick 70
	# (10 cells in 70 ticks), so the contest took him off before he arrived
	# (the arrived check, 10 for 11). Fay is
	# Player1 from (11, 2), Gus Player2 from (12, 1), the sim waiting for both.
	server server3 --server --still-monsters --no-companions "--token=$TOKEN" \
		--test-wait-players=2 --test-hold=120,2
	wait_for server3 'listening on port'
	# Fay is another build with the same protocol: she plays (decision 239), and
	# with no `stay` of her own (--test-update), as this server's own machine's
	# (a run's own build and server, a laptop's tour): this server does not
	# turn older clients away on loopback (430 amended (1)).
	client clientF $GOOD --name=Fay --test-version=0.0.2 --test-update --test-move=-6,10 --test-contest=12,12,120
	wait_for server3 'Fay \(#[0-9]+\) joined as Player1 '
	client clientG $GOOD --name=Gus --test-move=0,11 --test-contest=5,12,120
	wait_for clientF 'reached the contested tile'
	wait_for clientG 'reached the contested tile'
	finish
}

phase_4() {
	P=$((PORT + 2))
	# Phase 4: any player may reset the room. Hal pushes Crate1 west as client 1
	# did; at tick 70 Ivy asks for a reset, as her R key would.
	server server4 --server --still-monsters --no-companions "--token=$TOKEN" --test-wait-players=2
	wait_for server4 'listening on port'
	client clientH $GOOD --name=Hal --test-move=-3,0
	wait_for server4 'Hal \(#[0-9]+\) joined as Player1 '
	client clientI $GOOD --name=Ivy --test-reset=70
	wait_for server4 '\[world\] Ivy reset the room'
	wait_for server4 '\[net\] (Hal|Ivy) \(#[0-9]+\) joined as Player' 4
	finish
	# Phase 4b: a player dies and is brought back in another zone in the same
	# frame, as the at-once return from near death does (587). Her client must
	# have her old body's despawn before the new zone's map (playtest: an
	# ERR_UNAUTHORIZED a revival from the barrow; its .err is checked below).
	server server8 --server --still-monsters --no-companions "--token=$TOKEN" --test-wait-players=1 --test-die-travel=40,sample
	wait_for server8 'listening on port'
	client clientV $GOOD --name=Vale
	wait_for server8 '\[test\] Player[0-9]+ died and was brought back in sample'
	wait_for clientV '\[zone\] now in sample'
	finish
}

phase_5() {
	P=$((PORT + 3))
	# Phase 5: the console's restart (decision 240). Rex walks two tiles west;
	# the server is told to restart in 3 s: it tells him, saves, and exits 75,
	# which systemd would start again: here the script starts it again from the
	# same snapshot. Rex's client reconnects by itself and is put back where he
	# stood.
	server server5 --server --still-monsters --no-companions "--token=$TOKEN" "--state=$LOGS/restart.json" "--admin-port=$ADMIN"
	wait_for server5 'console on'
	client clientR $GOOD --name=Rex "--player-id=$ID_R" --test-move=-2,0
	wait_for clientR '\[test\] Player[0-9]+ arrived'
	# It holds three zones when it goes, as the box does (decision 299).
	admin zone reset sample >/dev/null 2>&1
	admin zone reset castle >/dev/null 2>&1
	admin restart 3 a test >"$LOGS/admin.txt" 2>&1
	restart_code=0
	eval "wait \$pid_server5" || restart_code=$?
	echo "$restart_code" >"$LOGS/restart_code"
	server server6 --server --still-monsters --no-companions "--token=$TOKEN" "--state=$LOGS/restart.json" "--admin-port=$ADMIN"
	wait_for server6 'Rex \(#[0-9]+\) joined'
	wait_for clientR '\[net\] reconnected'
	finish
	# A server stopped the moment its console is up (its stdin thread still
	# waiting out stdin's end) must exit cleanly too (decision 299).
	server server7 --server --still-monsters --no-companions "--token=$TOKEN" "--admin-port=$ADMIN"
	wait_for server7 'console on'
	admin stop 0 at once >/dev/null 2>&1
	quick_code=0
	eval "wait \$pid_server7" || quick_code=$?
	echo "$quick_code" >"$LOGS/quick_code"
}

phase_6() {
	P=$((PORT + 7))
	# Phase 6: a foe's told lunge reaches a joined client (the coordinator's
	# gap, 2026-11-12: playtest's joined crypt run recorded 0 of 26 robber
	# lunge tells, and no test on main read a tell off the wire). Tess joins
	# alone; the server lays a robber 3 cells east of her (--test-foe) and,
	# with --test-tells, prints each tell it sends and whether its zone's
	# peers (World.peers_in) hold her; her client prints each "telegraph"
	# message it gets (cells, lands tick, its own tick) and each end.
	server server9 --server --no-companions "--token=$TOKEN" --test-wait-players=1 --test-foe=robber,sword --test-tells
	wait_for server9 'listening on port'
	client clientT $GOOD --name=Tess --test-tells
	wait_for server9 '\[test\] tell [0-9]+ lunge '
	wait_for clientT '\[test\] tell got [0-9]+ lunge '
	wait_for clientT '\[test\] tell end '
	finish
	# Phase 6b: a player's face (decision 911). Lark never picked a look: his
	# settings name none. The server seeds his record once; his client keeps
	# that look (its settings file) and prints his face at each build of him
	# and the face Options shows. From tick 40 the server takes him within
	# his zone, to sample and back, and lets him die and come back where he
	# lay; then he leaves and joins again, asking with the seed he was given.
	printf 'address=127.0.0.1\nport=%s\ntoken=%s\nplayer_id=%s\nname=Lark\n' "$P" "$TOKEN" "$ID_L" >"$LOGS/face.cfg"
	server serverL --server --still-monsters --no-companions "--token=$TOKEN" --test-wait-players=1 --test-face-trips=40
	wait_for serverL 'listening on port'
	client clientL "--settings=$LOGS/face.cfg" --test-face
	wait_for serverL '\[test\] face trips done'
	wait_for clientL '\[test\] face Player[0-9]+: ' 5
	quit clientL
	CLIENTS=""
	client clientM "--settings=$LOGS/face.cfg" --test-face
	wait_for clientM '\[test\] face Player[0-9]+: '
	finish
}

# The companions the server placed or moved, by name, one a line: its test
# run's line (--test-exit-after; a released server's names none, 279
# amended (1)), test players' companions only.
pets_in() {
	grep -oE "^\[test\] a companion [A-Za-z]+ is at" "$LOGS/$1.log" 2>/dev/null | awk '{print $4}' | sort -u
}

phase_7() {
	P=$((PORT + 8))
	# Phase 7: companions on two joined clients, the one phase with companions
	# on (the coordinator, 11-14: net_test.ps1's phase 5 brought here, as no
	# landing ran the .ps1). Jo walks onto the test room's link at (1, 1) and
	# goes to the sample with her companion; Kim stays with hers. Each client
	# must be sent its own zone's entities, its own companion among them and not
	# the other's. Only lines naming no player are read: the server's test-run
	# companion line (279 amended (1)), each client's own zone, slot and tiles lines.
	server server10 --server --still-monsters "--token=$TOKEN"
	wait_for server10 'listening on port'
	client clientJ $GOOD --name=Jo --test-move=-10,-1
	wait_for server10 "^\[test\] a companion [A-Za-z]+ is at"
	client clientK $GOOD --name=Kim
	wait_for clientK '\[net\] connected as peer'
	# Two companions by name: the line comes again as one travels with her player.
	waited=0
	until [ "$(pets_in server10 | wc -l)" -ge 2 ] || [ "$waited" -gt $((WAIT_LIMIT * 4)) ]; do
		waited=$((waited + 1))
		sleep 0.25
	done
	wait_for clientJ '\[zone\] now in sample'
	finish
}

phase_8() {
	P=$((PORT + 5))
	# Phase 8: the chest (net_test.ps1's phase 6, brought here as no landing
	# ran the .ps1). Max joins first at the room's first start (11, 2) and steps
	# to (12, 3), off the way to Chest1 at (10, 3): the .ps1 left him where he
	# joined and Lee, at the start beside him, was boxed in and never reached
	# it. Lee then joins, walks to the chest and drags the bandaging kit into
	# Lee's slots. Both clients must show the chest empty and Lee holding the
	# kit; Max reports and leaves first, so Lee's last view has only Lee in it.
	server serverC --server --still-monsters --no-companions "--token=$TOKEN"
	wait_for serverC 'listening on port'
	client clientMa $GOOD --name=Max --test-move=1,1
	wait_for clientMa '\[test\] Player1 arrived at '
	client clientLe $GOOD --name=Lee --test-chest=take
	wait_for serverC 'slots: Player2 moved bandaging_kit'
	quit clientMa
	CLIENTS=" clientLe"
	wait_for serverC 'Max \(#[0-9]+\) left'
	finish
}

# All the groups at once, each in a shell of its own (its instances and
# helpers' state its own); what each printed (a wait given up) after. With
# NET_TEST_SERIAL (a lean landing, 394 amended (12)) one after another: the
# groups at once are fourteen Godots, a lean landing's peak.
# NET_TEST_GROUPS (by hand only, never in a landing): just those groups,
# e.g. "phase_3"; the checks of the others then fail.
for group in ${NET_TEST_GROUPS:-phase_1_2 phase_3 phase_4 phase_5 phase_6 phase_7 phase_8}; do
	if [ -n "${NET_TEST_SERIAL:-}" ]; then
		( "$group" ) >"$LOGS/$group.out" 2>&1
	else
		( "$group" ) >"$LOGS/$group.out" 2>&1 &
	fi
done
wait
cat "$LOGS"/phase_*.out
restart_code="$(cat "$LOGS/restart_code" 2>/dev/null || echo none)"
quick_code="$(cat "$LOGS/quick_code" 2>/dev/null || echo none)"

failures=0
check() {
	if [ "$1" = "$2" ]; then
		echo "  PASS  $3"
	else
		echo "  FAIL  $3 (got $1, want $2)"
		failures=$((failures + 1))
	fi
}
count() { grep -cE "$1" "$2" 2>/dev/null || true; }

joined=$(count '\[net\] .+ \(#[0-9]+\) joined as Player' "$LOGS/server.log")
movers=$(grep -oE '\[net\] Player[12] \(peer [0-9]+\) moved' "$LOGS/server.log" 2>/dev/null |
	grep -oE 'Player[0-9]+' | sort -u | wc -l | tr -d ' ')
rejected=$(count 'rejected order' "$LOGS/server.log")
inconsistent=$(cat "$LOGS"/*.log 2>/dev/null | grep -c 'occupancy_consistent=false' || true)
final=$(count '\[test\] final .*occupancy_consistent=true' "$LOGS/server.log")
arrived1=$(count '\[test\] Player[0-9]+ arrived' "$LOGS/client1.log")
arrived2=$(count '\[test\] Player[0-9]+ arrived' "$LOGS/client2.log")

check "$joined" 4 "server spawned a player for each client with the right token and version, and the older one that stayed"
check "$(count '\[net\] peer [0-9]+ authenticated' "$LOGS/server.log")" 4 "server authenticated the three good clients and the older one that stayed"
check "$(count '\[net\] rejected peer [0-9]+ from [^ ]+ \(client v0\.0\.1 protocol [0-9a-f]+, server v[0-9.]+ protocol [0-9a-f]+\)' "$LOGS/server.log")" 1 "an older client of the server's protocol and no stay was turned away, naming both builds (430 amended (1))"
check "$(count '\[net\] client out of date' "$LOGS/client8.log")$(count '\[update\] not updating itself: not an exported game' "$LOGS/client8.log")" 11 "it was told it is out of date and, not an exported game, did not fetch"
check "$(count '\[net\] client out of date' "$LOGS/client9.log")$(count '\[update\] not updating itself: not an exported game' "$LOGS/client9.log")$(count '\[update\] not updating itself: it already said it stays' "$LOGS/client9.log")$(count '\[test\] Player' "$LOGS/client9.log")" 2110 "an older client of another protocol that joined again with stay was turned away twice, declined the second time for having said it (never a second fetch), and never got a player"
check "$(count '\[net\] rejected peer [0-9]+ from [^ ]+ \(client v0\.0\.3 protocol old-build, server v[0-9.]+ protocol [0-9a-f]+\)' "$LOGS/server.log")" 2 "the server turned it away twice, and no third try"
check "$(count '\[net\] peer [0-9]+ is v0\.0\.1, the server v[0-9.]+: the same protocol [0-9a-f]+, so it plays' "$LOGS/server.log")" 1 "and joined again once, with stay, as it is (the line that counts the clients that chose to stay)"
check "$(count '\[net\] using .*settings\.cfg' "$LOGS/client4.log")$(count '\[test\] Player[0-9]+ arrived' "$LOGS/client4.log")" 11 "a client with no arguments joins from settings.cfg and plays"
check "$(count '\[net\] rejected peer [0-9]+ from [^ ]+ \(client v0\.0\.1 protocol old-build, server v[0-9.]+ protocol [0-9a-f]+\)' "$LOGS/server.log")" 1 "server rejected the out-of-date client, naming both builds and protocols"
check "$(count '\[net\] client out of date' "$LOGS/client5.log")" 1 "the out-of-date client was told so"
check "$(count '\[update\] not updating itself: not an exported game' "$LOGS/client5.log")$(count '\[update\]' "$LOGS/client7.log")" 10 "it would update itself if it were an exported game; the newer client, never (decision 241)"
check "$(count '\[net\] server out of date' "$LOGS/client7.log")$(count '\[test\] Player' "$LOGS/client7.log")" 10 "a newer client with another protocol is told the server is out of date, and gets no player"
check "$(count '\[net\] rejected peer [0-9]+ from [^ ]+ \(client v[0-9.]+ protocol stale-build, server v[0-9.]+ protocol [0-9a-f]+\)' "$LOGS/server.log")" 1 "server rejected the same-version, different-build client"
check "$(count '\[net\] build mismatch: this client and the server are different builds' "$LOGS/client6.log")$(count '\[test\] Player' "$LOGS/client6.log")" 10 "that client was told it is a build mismatch and never got a player"
check "$(count '\[net\] rejected peer [0-9]+ from [^ ]+ \(wrong token\)' "$LOGS/server.log")" 1 "server rejected the wrong-token client with its address"
check "$(count 'authentication failed' "$LOGS/client3.log")" 1 "the wrong-token client reports authentication failed"
check "$(count '\[test\] Player' "$LOGS/client3.log")" 0 "and never got a player to order around"
check "$movers" 2 "server log shows both players moved"
check "$rejected" 0 "server rejected no orders"
check "$inconsistent" 0 "occupancy was consistent at every logged move, on server and clients"
check "$final" 1 "server occupancy consistent at exit"
check "$arrived1" 1 "client 1 saw its own move replicated"
check "$arrived2" 1 "client 2 saw its own move replicated"
pushed=$(count 'push: Player1 -> Crate1' "$LOGS/server.log")
check "$pushed" 1 "server log shows Player1 pushing Crate1"
for name in server client1 client2; do
	crate=$(count '\[test\] tiles: .*Crate1=\(7, 2\)' "$LOGS/$name.log")
	check "$crate" 1 "$name has the pushed crate at (7, 2)"
done
clients="$LOGS/client1.log $LOGS/client2.log"
# Who holds it at the end: a free body may cross into it a moment before the
# other stops it, and give it back (703).
contest=$(grep -E '\[test\] tiles: ' "$LOGS/client1.log" | grep -oE 'Player[0-9]+=\(9, 1\)' | wc -l | tr -d ' ')
check "$contest" 1 "exactly one player holds the contested tile (9, 1) as the server sends it"
shown=$(cat $clients | grep -c 'display: .*server_tile=\(([^)]*)\) shown_tile=\1 ' || true)
check "$shown" 2 "both clients end up showing their player on the server's tile"
winner=$(cat $clients | grep -cE 'display: .*server_tile=\(9, 1\) ' || true)
check "$winner" 1 "the winner is on (9, 1)"
loser=$(cat $clients | grep -cE 'display: .*server_tile=\((8|9|10), (0|1|2)\) ' || true)
check "$loser" 2 "the loser stands beside it (703: a free body stops where the other is)"
check "$(count '\[net\] Casey \(#[0-9]+\) joined as Player3 at ' "$LOGS/server.log")" 1 "phase 1: Casey joined as Player3"
check "$(count '\[net\] Casey \(#[0-9]+\) left' "$LOGS/server.log")" 1 "phase 1: her leaving was logged with her name and her tag, never her id"
check "$(count '\[state\] loaded 10 entities and 4 player records' "$LOGS/server2.log")" 1 "phase 2: the restarted server loads four player records (430 amended (1): the older client that stayed is one)"
color_before=$(grep -oE 'display: Player3 .*color=[0-9a-f]+' "$LOGS/client4.log" | grep -oE 'color=[0-9a-f]+' | head -1)
color_after=$(grep -oE 'display: Player3 server_tile=\(11, 3\).*color=[0-9a-f]+' "$LOGS/clientE.log" | grep -oE 'color=[0-9a-f]+' | head -1)
check "$([ -n "$color_before" ] && echo "$color_after")" "$color_before" "phase 2: Casey is back on (11, 3) as Player3 in her colour"
check "$(count '\[net\] Casey \(#[0-9]+\) joined as Player3 at \(11, 3\) \(back\)' "$LOGS/server2.log")" 1 "phase 2: the server says she joined back"
check "$(count '\[net\] Dana \(#[0-9]+\) joined as Player5 at \([0-9]+, [0-9]+\)$' "$LOGS/server2.log")" 1 "phase 2: a new id gets a fresh spawn as Player5"
check "$(count '\[net\] replaced a stale peer' "$LOGS/server2.log")" 1 "phase 2: a second connection with an online id replaces the first (721)"
check "$(count '\[net\] Impostor \(#[0-9]+\) joined as Player3 at \(11, 3\) \(back\)' "$LOGS/server2.log")" 1 "phase 2: and comes in as her, where she stood"
# 284 amended (3): a player's id is logged as its per-boot tag, one id one tag: the impostor comes in under Casey's.
casey_tag=$(grep -oE '\[net\] Casey \(#[0-9]+\) joined' "$LOGS/server2.log" | grep -oE '#[0-9]+' | head -1)
impostor_tag=$(grep -oE '\[net\] Impostor \(#[0-9]+\) joined' "$LOGS/server2.log" | grep -oE '#[0-9]+' | head -1)
check "$([ -n "$casey_tag" ] && echo "$impostor_tag")" "$casey_tag" "phase 2: one id, one tag: the impostor is logged under Casey's"
check "$(count 'c0ffee00|d0d0d0d0' "$LOGS/server2.log")" 0 "phase 2: no line of the server's carries a player's id or its letters"
check "$(count '\[net\] you joined from elsewhere' "$LOGS/clientC.log")$(count 'reconnecting' "$LOGS/clientC.log")$(count 'Casey \(#[0-9]+\) joined' "$LOGS/server2.log")" 101 "phase 2: the first is told so and stays off"
# 724 amended (3): every phase whose sim waits for its players had them all in
# before it began. On a loaded machine a client joined after the server's 60 s
# players wait gave up, so the sim ran without it: phase 3's contest went off
# before Gus had walked, phase 1's "client 2 saw its own move" failed (economy,
# 11-10). The wait is Net.TEST_WAIT_PLAYERS_MS, now 180 s; a late join fails here
# as itself. When each got in (its server's ms since start) is printed for perf.
for waited in "server 2 phase 1" "server3 2 phase 3" "server4 2 phase 4" "server8 1 phase 4b"; do
	read -r log_name players word phase <<< "$waited"
	grep -E '\[test\] player [0-9]+ of [0-9]+ in at' "$LOGS/$log_name.log" 2>/dev/null | sed "s/^/  $word $phase join: /" || true
	check "$(count "\\[test\\] player $players of $players in at" "$LOGS/$log_name.log")$(count "\\[test\\] gave up waiting for $players players" "$LOGS/$log_name.log")" 10 \
		"$word $phase: all its players were in before the sim began"
done
check "$(count '\[test\] Player[0-9]+ arrived' "$LOGS/clientF.log")$(count '\[test\] Player[0-9]+ arrived' "$LOGS/clientG.log")" 11 "phase 3: both reached their ends of the passage"
check "$(count '\[test\] display: .*server_tile=\(12, 12\)' "$LOGS/clientF.log")" 1 "phase 3: Fay crossed to (12, 12)"
check "$(count '\[net\] peer [0-9]+ is v0\.0\.2, the server v[0-9.]+: the same protocol' "$LOGS/server3.log")" 1 "phase 3: Fay is another build with the same protocol, and the server let her play"
check "$(count '\[test\] display: .*server_tile=\(5, 12\)' "$LOGS/clientG.log")" 1 "phase 3: Gus crossed to (5, 12)"
check "$(cat "$LOGS/clientF.log" "$LOGS/clientG.log" | grep -cE '\[free\] (Fay|Gus|Player[0-9]+) steps right .* round (Fay|Gus|Player[0-9]+)' || true)$(cat "$LOGS/clientF.log" "$LOGS/clientG.log" | grep -c 'route given up' || true)" 10 "phase 3: head-on, one stepped to its right and neither gave up (724)"
check "$(count '\[update\] the server runs v[0-9.]+, newer than this v0\.0\.2: launch\.bat updates it' "$LOGS/clientF.log")$(count '\[update\]' "$LOGS/clientG.log")" 10 "phase 3: Fay is told once that a newer game is out; Gus, the same build, is not"
# Hal's walk goes on till the reset: on a slow machine it pushes the crate
# again before Ivy's reset arrives (two pushes at ticks 8 and 11, perf's
# landing 2026-10-27), so one push or more, the first before the reset.
first_push=$(grep -nE 'push: Player1 -> Crate1' "$LOGS/server4.log" 2>/dev/null | head -1 | cut -d: -f1)
reset_at=$(grep -nE '\[world\] Ivy reset the room' "$LOGS/server4.log" 2>/dev/null | head -1 | cut -d: -f1)
check "$([ -n "$first_push" ] && [ -n "$reset_at" ] && [ "$first_push" -lt "$reset_at" ] && echo 1)$(count '\[world\] Ivy reset the room' "$LOGS/server4.log")" 11 "phase 4: Hal pushed the crate, then Ivy's reset reached the server"
check "$(count '\[net\] (Hal|Ivy) \(#[0-9]+\) joined as Player' "$LOGS/server4.log")" 4 "phase 4: both players were put back into the rebuilt room"
# Hal stood on the crate's spawn tile, so he is put on the nearest free one.
check "$(count '\[test\] tiles: .*Crate1=\(8, 2\).*Player1=\(9, 2\) Player2=' "$LOGS/clientI.log")" 1 "phase 4: Ivy sees Crate1 back at (8, 2), Hal beside it and herself"
check "$(count '\[test\] tiles: .*Crate1=\(8, 2\).*Player1=\(9, 2\)' "$LOGS/clientH.log")" 1 "phase 4: Hal, who did not ask, sees the same room"
check "$(count '\[zone\] Vale went from test_room to sample' "$LOGS/server8.log")$(count '\[zone\] now in sample' "$LOGS/clientV.log")" 11 "phase 4b: Vale died and was brought back in another zone, her client there"
check "$(count 'ERROR' "$LOGS/clientV.err")$(count 'ERROR' "$LOGS/clientV.log")" 00 "phase 4b: her client printed no ERROR (its old body gone before the new map)"
check "$(count 'restarting in 3 s \(a test\), 1 connected' "$LOGS/admin.txt")" 1 "phase 5: the console says the restart is due"
check "$(count "\\[party\\] Notice: Restarting in 3 s \\(a test\\); you'll be reconnected\\." "$LOGS/clientR.log")$(count '\[party\] Notice:' "$LOGS/clientR.log")" 11 "phase 5: Rex is told once (a countdown of 3 s has no later warnings)"
check "$(count '\[admin\] restarting \(a test\): saving, letting 1 players go, exiting 75' "$LOGS/server5.log")" 1 "phase 5: the server saves and lets him go"
check "$restart_code" 75 "phase 5: and exits 75, for systemd to start it again"
check "$(cat "$LOGS/server5.log" "$LOGS/server5.err" | grep -c '^ERROR' || true)" 0 "phase 5: holding three zones, it went without an ERROR (decision 299)"
check "$quick_code" 0 "phase 5: a server stopped as soon as its console is up exits 0"
check "$(count '\[net\] lost the server; reconnecting' "$LOGS/clientR.log")$(count '\[net\] reconnected \(try [0-9]+\)' "$LOGS/clientR.log")" 11 "phase 5: Rex's client reconnects by itself"
check "$(count '\[net\] Rex \(#[0-9]+\) joined as Player1 at \(9, 2\) \(back\)' "$LOGS/server6.log")" 1 "phase 5: the restarted server puts him back on (9, 2)"
check "$(count '\[test\] display: Player1 server_tile=\(9, 2\) shown_tile=\(9, 2\)' "$LOGS/clientR.log")" 1 "phase 5: and his client shows him there"
check "$(count '\[test\] tiles: .*Crate1=\(8, 2\).*Player1=\(9, 2\)$' "$LOGS/clientR.log")" 1 "phase 5: and the room as it was, its entities sent again"
# Phase 6: the server told her zone a lunge with her in it, and her client got
# it, cells and all, at or before its lands tick, then its end. The first
# check says which side fails: the server's peers_in leaving her out, or the
# message lost on its way (no "tell got" with the server's line there).
check "$(count '\[test\] tell [0-9]+ lunge lands [0-9]+, sent at tick [0-9]+: zone [^ ]+ holds 1 of 1 joined peers' "$LOGS/server9.log" | sed 's/^[1-9][0-9]*$/1/')" 1 "phase 6: the server sent a robber's told lunge to her zone, her peer in it (World.peers_in)"
got_in_time=$(grep -oE '\[test\] tell got [0-9]+ lunge lands [0-9]+ with [0-9]+ cells at tick [0-9]+' "$LOGS/clientT.log" 2>/dev/null |
	awk '{ if ($9 > 0 && $13 <= $7) n++ } END { print (n > 0) ? 1 : 0 }')
check "$got_in_time" 1 "phase 6: her joined client got the lunge's telegraph, its cells, before its lands tick"
got_ids=$(grep -oE '\[test\] tell got [0-9]+ lunge' "$LOGS/clientT.log" 2>/dev/null | awk '{print $4}' | sort -u)
ended=0
for id in $got_ids; do
	grep -qE "\[test\] tell end $id landed=" "$LOGS/clientT.log" && ended=1
done
check "$ended" 1 "phase 6: and its end (landed or called off)"
check "$(count '\[test\] face trip: ' "$LOGS/serverL.log")$(count 'joined as Player[2-9]' "$LOGS/serverL.log")" 40 "phase 6b: Lark went within his zone, to sample and back, and died and came back, and was never another Player"
check "$(count '\[test\] face Player1: ' "$LOGS/clientL.log")" 5 "phase 6b: his client drew him five times, each as Player1"
faces=$(cat "$LOGS/clientL.log" "$LOGS/clientM.log" 2>/dev/null | grep -E '^\[test\] face (Player[0-9]+|options): ' | sed -E 's/^\[test\] face [^:]+: //' | sort -u | wc -l | tr -d ' ')
check "$faces" 1 "phase 6b: one face through his zone, a link, a death's return and a rejoin, and the face Options shows is it"
check "$(count '\[net\] look adopted' "$LOGS/clientL.log")$(count '\[net\] look adopted' "$LOGS/clientM.log")$(grep -cE '^look=seed=[0-9]+' "$LOGS/face.cfg" 2>/dev/null || echo 0)" 101 "phase 6b: his client kept the server's look once, in its settings, and asked with it when he came back"
# Phase 7: each joined client sees its own zone and its own companion, not
# the other's. The two companions are told apart by which client shows which,
# and the two players by each client's own slot (its display line), so no line
# naming a player is read.
pets=$(pets_in server10)
jo_tiles=$(grep -E '^\[test\] tiles: ' "$LOGS/clientJ.log" 2>/dev/null | tail -n 1)
kim_tiles=$(grep -E '^\[test\] tiles: ' "$LOGS/clientK.log" 2>/dev/null | tail -n 1)
jo_slot=$(grep -oE '^\[test\] display: Player[0-9]+ ' "$LOGS/clientJ.log" 2>/dev/null | awk '{print $3}' | tail -n 1)
kim_slot=$(grep -oE '^\[test\] display: Player[0-9]+ ' "$LOGS/clientK.log" 2>/dev/null | awk '{print $3}' | tail -n 1)
jo_pet=""
kim_pet=""
for pet in $pets; do
	case " $jo_tiles " in *" $pet="*) [ -z "$jo_pet" ] && jo_pet=$pet ;; esac
done
for pet in $pets; do
	[ "$pet" = "$jo_pet" ] && continue
	case " $kim_tiles " in *" $pet="*) [ -z "$kim_pet" ] && kim_pet=$pet ;; esac
done
check "$(echo "$pets" | grep -c . || true)" 2 "phase 7: the server placed a companion for each joined player"
check "$(count '\[zone\] now in sample' "$LOGS/clientJ.log")$(count '\[zone\] now in' "$LOGS/clientK.log")" 10 "phase 7: Jo's client switched to the sample; Kim's never left the test room"
sees() { case " $1 " in *" $2="*) echo 1 ;; *) echo 0 ;; esac; }
sees_kind() { echo "$1" | grep -qE "(^| )[A-Za-z_]*$2[0-9]*=" && echo 1 || echo 0; }
if [ -n "$jo_slot" ] && [ -n "$kim_slot" ] && [ "$jo_slot" != "$kim_slot" ] && [ -n "$jo_pet" ] && [ -n "$kim_pet" ]; then
	check "$(sees_kind "$jo_tiles" Sneak)$(sees "$jo_tiles" "$jo_slot")$(sees "$jo_tiles" "$jo_pet")$(sees_kind "$jo_tiles" CorridorImp)$(sees "$jo_tiles" "$kim_slot")$(sees "$jo_tiles" "$kim_pet")" 111000 		"phase 7: Jo sees the sample, herself and her companion $jo_pet, nothing of the test room ($jo_tiles)"
	check "$(sees_kind "$kim_tiles" CorridorImp)$(sees "$kim_tiles" "$kim_slot")$(sees "$kim_tiles" "$kim_pet")$(sees_kind "$kim_tiles" Sneak)$(sees "$kim_tiles" "$jo_slot")$(sees "$kim_tiles" "$jo_pet")" 111000 		"phase 7: Kim, who stayed, sees the test room and her companion $kim_pet, not Jo or $jo_pet ($kim_tiles)"
else
	check "slots ${jo_slot:-none}/${kim_slot:-none}, companions ${jo_pet:-none}/${kim_pet:-none}" "two of each" "phase 7: each client's slot and its own companion read ($jo_tiles | $kim_tiles)"
fi
check "$(cat "$LOGS/server10.log" "$LOGS/server10.err" 2>/dev/null | grep -c '^ERROR' || true)" 0 "phase 7: with companions on it went without an ERROR"
# Phase 8: the drag goes through the server, and both joined clients see it.
check "$(count '\[test\] Player1 arrived at \(12, 3\)' "$LOGS/clientMa.log")" 1 "phase 8: Max steps off the way to the chest before Lee joins"
check "$(count '\[test\] Player2 drags bandaging_kit from Chest1 0 to Player2 0' "$LOGS/clientLe.log")" 1 "phase 8: Lee walks to the chest and drags the kit to their slots"
check "$(count 'slots: Player2 moved bandaging_kit from Chest1 0 to Player2 0' "$LOGS/serverC.log")" 1 "phase 8: the server moves it"
check "$(count '\[test\] slots: Chest1=\[\] Player2=\[bandaging_kit\]$' "$LOGS/clientLe.log")" 1 "phase 8: Lee sees the chest empty and the kit in their slots (Max has gone by then)"
check "$(count '\[test\] slots: Chest1=\[\] Player1=\[\] Player2=\[bandaging_kit\]$' "$LOGS/clientMa.log")" 1 "phase 8: Max, who took nothing, sees the same"
errors=$(cat "$LOGS"/*.err 2>/dev/null | wc -l | tr -d ' ')
check "$errors" 0 "no instance printed errors"

# A failed run's logs, kept where they survive the run: .godot/test_failures
# (per checkout, never committed), the last ten. Prints where.
keep_failure() {
	kept=".godot/test_failures/$(date +%Y%m%d-%H%M%S)-$1"
	mkdir -p "$kept"
	shift
	cp -r "$@" "$kept"/ 2>/dev/null
	ls -1d .godot/test_failures/*/ 2>/dev/null | sort | head -n -10 | while read -r old; do rm -rf "$old"; done
	echo "kept in $kept"
}

echo
if [ "$failures" -gt 0 ]; then
	echo "--- server log ($LOGS) ---"
	cat "$LOGS/server.log"
	keep_failure net_test "$LOGS"/.
	echo "RESULT: FAIL ($failures failed)"
	exit 1
fi
echo "RESULT: PASS (logs in $LOGS)"
exit 0
