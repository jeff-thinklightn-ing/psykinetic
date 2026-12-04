extends Node
## Free movement's wire (decision 689; physics' free body, 688): the
## commands and the state packed and read back, what the server takes from
## a client (its own body only, the right shape, each seq once, at most
## World.FREE_COMMANDS_PER_SECOND, an intent at most a unit long, the bank
## the only speed), and the own body's view by replay (FreeNet.Own) agreeing
## with the server under lag and loss. World stepped by hand, a frame a
## sixtieth of a second, a tick every six.

const FreeNet := preload("res://net/free_net.gd")

const OPEN: Array[String] = [
	". . . . . . . . . . . .",
	"                       ",
	". . . . . . . . . . . .",
	"                       ",
	". . . . . . . . . . . .",
	"                       ",
	". . . . . . . . . . . .",
	"                       ",
	". . . . . . . . . . . .",
]
## A wall along the south edges of (2, 1) to (5, 1).
const WALLED: Array[String] = [
	". . . . . . . . .",
	"                 ",
	". . . . . . . . .",
	"    # # # #      ",
	". . . . . . . . .",
	"                 ",
	". . . . . . . . .",
]
const FRAME := 1.0 / 60.0

var _failures := 0
var _room: Node2D
var _frame := 0


func _ready() -> void:
	World.set_process(false)
	_test_packing()
	_test_hostile()
	_test_allowance()
	_test_bank()
	_test_own_view()
	_test_own_way_kept()
	_test_lag_and_loss()
	_test_lag_across_fords()
	_test_kick_under_lag()
	_test_stunned_free_body()
	_test_hand_back_line()
	_test_companion_on_a_client()
	_test_rebuilt_body()
	_test_resend()
	_test_throttle_steady()
	_test_blow_stands()
	_test_hitch_eased()
	_test_count_across_a_placement()
	_test_count_wraps_in_a_walk()
	_test_count_wraps_across_a_placement()
	_test_count_host_and_new_connection()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_packing() -> void:
	print("\n== the wire: commands and state packed and read back ==")
	var commands: Array[Dictionary] = [
		{"seq": 65535, "intent": Vector2(1, 0), "ticks": 0.33},
		{"seq": 0, "intent": FreeNet.quantise(Vector2(-0.6, 0.8)), "ticks": 0.5}]
	var back := FreeNet.unpack_commands(FreeNet.pack_commands(commands))
	_check(back.size() == 2 and int(back[0]["seq"]) == 65535 and int(back[1]["seq"]) == 0, "seqs kept, wrapping")
	_check((back[1]["intent"] as Vector2).distance_to(commands[1]["intent"]) < 0.01, "the intent kept to 1/127")
	_check(absf(float(back[0]["ticks"]) - 0.33) < 0.011, "its time kept to a millisecond (%.3f ticks)" % back[0]["ticks"])
	_check(FreeNet.seq_after(0, 65535) and FreeNet.seq_after(5, 1) and not FreeNet.seq_after(1, 5) and not FreeNet.seq_after(3, 3),
			"seq order wraps at 65536")
	var odd := FreeNet.pack_commands(commands)
	odd.resize(odd.size() - 1)
	_check(FreeNet.unpack_commands(odd).is_empty(), "a packet of the wrong size is nothing")
	var many: Array[Dictionary] = []
	for i in FreeNet.SEND_REPEAT + 1:
		many.append({"seq": i, "intent": Vector2.RIGHT, "ticks": 0.3})
	_check(FreeNet.unpack_commands(FreeNet.pack_commands(many)).is_empty(), "more than %d commands in a packet is nothing" % FreeNet.SEND_REPEAT)
	var raw := PackedByteArray([1, 0, 127, 127, 30])
	var long: Vector2 = FreeNet.unpack_commands(raw)[0]["intent"]
	_check(long.length() <= 1.0001, "an intent read back at most a unit long (%.3f)" % long.length())
	var state := FreeNet.unpack_state(FreeNet.pack_state(Vector2(1234.567, -3.25), 65534, 0.4, 70000, Vector2i(1235, -3)), 70003)
	_check(state["pos"].distance_to(Vector2(1234.567, -3.25)) < 0.001 and int(state["acked"]) == 65534
			and absf(float(state["used"]) - 0.4) < 0.02 and int(state["tick"]) == 70000 and state["held"] == Vector2i(1235, -3), "the state read back: %s" % state)
	_check(FreeNet.unpack_state(PackedByteArray([1, 2, 3]), 0).is_empty(), "a state of the wrong size is nothing")


func _test_hostile() -> void:
	print("\n== what the server takes: its own body, the right shape, each seq once ==")
	var player := _build(OPEN, Vector2i(2, 2))
	var other := _spawn("res://sim/player.gd", "Player2", Vector2i(6, 2)) as Player
	other.owner_peer = 9999
	var one := _packet([[1, Vector2.RIGHT, 30]])
	_check(not World.free_from(Net.local_id, other.get_path(), one), "a command for another's body is refused")
	_check(other.free_inputs.is_empty(), "(and nothing queued on it)")
	_check(not World.free_from(Net.local_id, NodePath("/root/Nobody"), one), "a command for no body is refused")
	_check(not World.free_from(Net.local_id, player.get_path(), PackedByteArray([1, 2, 3])), "a packet of the wrong size is refused")
	_check(World.free_from(Net.local_id, player.get_path(), one), "its own body's command is taken")
	_check(player.free_inputs.size() == 1, "one command queued")
	World.free_from(Net.local_id, player.get_path(), _packet([[1, Vector2.RIGHT, 30], [2, Vector2.RIGHT, 30]]))
	_check(player.free_inputs.size() == 2, "a seq sent again is taken once (%d queued)" % player.free_inputs.size())
	World.free_from(Net.local_id, player.get_path(), _packet([[1, Vector2.RIGHT, 30]]))
	_check(player.free_inputs.size() == 2, "an old seq is nothing")


func _test_allowance() -> void:
	print("\n== at most %d commands a second ==" % World.FREE_COMMANDS_PER_SECOND)
	var player := _build(OPEN, Vector2i(2, 2))
	player.free_allowance_at = Time.get_ticks_msec()
	player.free_allowance = World.FREE_COMMANDS_PER_SECOND
	var taken := 0
	for seq in range(1, 201, 4):
		World.free_from(Net.local_id, player.get_path(), _packet([[seq, Vector2.RIGHT, 1], [seq + 1, Vector2.RIGHT, 1],
			[seq + 2, Vector2.RIGHT, 1], [seq + 3, Vector2.RIGHT, 1]]))
	taken = player.free_inputs.size()
	_check(taken <= int(World.FREE_COMMANDS_PER_SECOND) + 1, "200 at once: %d taken" % taken)
	_check(taken >= int(World.FREE_COMMANDS_PER_SECOND) - 1, "(the allowance itself taken: %d)" % taken)


func _test_bank() -> void:
	print("\n== the bank is the only speed: many long commands move a tick's walk a tick ==")
	var player := _build(OPEN, Vector2i(1, 2))
	var pace := 1.0 / World.step_ticks(player, Vector2i.RIGHT)
	for i in 4:
		World.step()  # The bank full.
	var seq := 1
	for i in 10:
		World.free_from(Net.local_id, player.get_path(), _packet([[seq, Vector2(5, 0), 255]]))
		seq += 1
	var from := player.free_pos
	World.step()
	var went := player.free_pos.x - from.x
	_check(went <= pace * World.FREE_BANK_TICKS + 0.001, "one tick moved %.2f cells, the bank's most %.2f" % [went, pace * World.FREE_BANK_TICKS])
	from = player.free_pos
	World.step()
	_check(player.free_pos.x - from.x <= pace + 0.001, "and the next %.2f, a tick's walk %.2f" % [player.free_pos.x - from.x, pace])


func _test_own_view() -> void:
	print("\n== the own body's view: shown at once, the server's state agreeing ==")
	var player := _build(OPEN, Vector2i(1, 2))
	player.owner_peer = Net.local_id
	var own := FreeNet.Own.new()
	player.free_view = own
	var from := own.shown(player)
	own.hold(player, Vector2.RIGHT, FRAME)
	_check(own.shown(player).x > from.x, "a frame's input shown that frame (%.3f cells)" % (own.shown(player).x - from.x))
	# A start's pace before its way is known (the view's gait at a start, GridEntity.step_pace; ui-design's hops3:
	# the player's start read all but nothing and walked a median 0.2 s at 4 m/s): its first frame's open_pace.
	var way_at_start := own.way
	var start_pace := own.open_pace(player)
	var shown_start := player._start_pace()
	# A way known but shorter than a step's (hops3_after_7f78c899d's low_hop4: its first frame drawn moving, the gait
	# a walk 219 ms): under GridEntity's stepping line it reads no step, so the held way's pace stands in for it too.
	own.way = Vector2(0.01, 0.0)
	var nearly_pace := own.open_pace(player)
	own.way = Vector2(0.2, 0.0)
	var stepping_pace := own.open_pace(player)
	own.way = way_at_start
	_frames(player, own, Vector2.RIGHT, 60)
	var going_pace := own.going().length() / World.TICK_DT
	_check(is_equal_approx(nearly_pace, start_pace) and stepping_pace == 0.0,
			"a way known but shorter than a step's (0.01 cells a tick): the held way's pace too (%.2f); a step's (0.2): none (%.2f)" % [nearly_pace, stepping_pace])
	_check(way_at_start == Vector2.ZERO and start_pace > 1.0 and absf(start_pace - going_pace) < 0.05 and is_equal_approx(shown_start, start_pace)
			and own.open_pace(player) == 0.0,
			"a start's first frame, nothing glided yet: its pace %.2f cells/s, as it goes once its way is known (%.2f; its view's %.2f), and 0 once it is (%.2f)" % [
			start_pace, going_pace, shown_start, own.open_pace(player)])
	_check(own.corrections == 0, "a second's walk east: no corrections (%d)" % own.corrections)
	var ahead := own.shown(player).x - player.free_pos.x
	_check(ahead >= 0.0 and ahead < 0.6, "the view ahead of the server by what it has not applied (%.2f)" % ahead)
	_frames(player, own, Vector2.ZERO, 30)
	_check(own.shown(player).distance_to(player.free_pos) < 0.01, "let go: the view and the server agree (%s, %s)" % [own.shown(player), player.free_pos])
	_check(own.pending.is_empty(), "every command applied")
	_frames(player, own, Vector2.DOWN, 40)
	_frames(player, own, Vector2.ZERO, 30)
	_check(own.corrections == 0 and own.shown(player).distance_to(player.free_pos) < 0.01, "a turn and a stop: still none (%d)" % own.corrections)
	_frames(player, own, Vector2.LEFT, 4)
	World._relocate(player, Vector2i(8, 4))
	player._world_place(player.id, Vector2i(8, 4))  # A respawn: the server's count starts again.
	player.pack_free()
	_check(own.pending.is_empty() and own.shown(player).distance_to(Vector2(8, 4)) < 0.01,
			"placed again: what was sent before is dropped, the view on its new cell (%s)" % own.shown(player))


## 689 amended (10) (the coordinator's order after the stall landing, from
## physics' drawn walk: stepping toggled 151 times a minute walking steadily
## at lag 0): a server state that has applied every command leaves nothing
## to replay; the view kept no way, so between it and the next command's
## close going() was all but nothing and the body was drawn standing, its
## legs and its facing (to its aim) flicking each tick. Held on, it keeps
## the last glide's way; let go, it has none.
func _test_own_way_kept() -> void:
	print("\n== the own body's way through a server state with nothing left to replay ==")
	var player := _build(OPEN, Vector2i(1, 2))
	player.owner_peer = Net.local_id
	var own := FreeNet.Own.new()
	player.free_view = own
	_frames(player, own, Vector2.RIGHT, 12)  # Under way: two commands closed and applied.
	var standing := 0
	var emptied := 0
	for i in 90:
		_frames(player, own, Vector2.RIGHT, 1)
		if own.going().length() <= 0.05:
			standing += 1
		if own.pending.is_empty():
			emptied += 1
	_check(emptied > 0 and standing == 0,
			"held east 1.5 s, every command applied at %d frames: drawn going on every frame (standing on %d)" % [emptied, standing])
	_frames(player, own, Vector2.ZERO, 30)
	_check(own.going() == Vector2.ZERO, "let go: no way, drawn standing (%s)" % own.going())


func _test_lag_and_loss() -> void:
	print("\n== under lag and loss: the view ends where the server does ==")
	var player := _build(WALLED, Vector2i(1, 2))
	# North-east along the wall's south side, then up past its end.
	var own := _lagged(player, [[Vector2(1, -1).normalized(), 150], [Vector2.UP, 40], [Vector2.ZERO, 80]])
	_check(own.shown(player).distance_to(player.free_pos) < 0.02, "the view ends on the server's centre (%s, %s)" % [own.shown(player), player.free_pos])
	_check(player.free_pos.y < 1.0, "the body slid along the wall and went up past its end (%s)" % player.free_pos)
	_check(own.corrections <= 2, "corrections under a third lost: %d" % own.corrections)


## Across fords (688 amended (3)): the replay carries the server's held cell,
## so a command crossing from slow ground to open goes as the server's did.
func _test_lag_across_fords() -> void:
	print("
== under lag and loss across fords: no corrections ==")
	var player := _build(OPEN, Vector2i(0, 0))
	for x in [1, 3, 5, 7]:
		for y in 5:
			World._fords[Vector2i(x, y)] = true
	var own := _lagged(player, [[Vector2(1, 0.5).normalized(), 90], [Vector2(1, -0.3).normalized(), 60], [Vector2.ZERO, 80]])
	World._fords.clear()
	_check(player.free_pos.x > 4.0, "it crossed the fords (%s)" % player.free_pos)
	_check(own.shown(player).distance_to(player.free_pos) < 0.02 and own.corrections == 0,
			"the view ends on the server's centre, never corrected (%d, %s)" % [own.corrections, own.shown(player)])


## Walks [param player] by [param plan] ([intent, frames]) through an Own,
## 150 ms each way, every third packet lost; returns the Own.
func _lagged(player: Player, plan: Array) -> FreeNet.Own:
	player.owner_peer = 4242  # Not this peer's: its states come to `own` by hand, late.
	var own := FreeNet.Own.new()
	var to_server: Array[Array] = []  # [due frame, commands]
	var to_client: Array[Array] = []  # [due frame, state]
	var lag := 9  # Frames each way: 150 ms.
	var frame := 0
	var sent := 0
	for leg: Array in plan:
		for i in int(leg[1]):
			frame += 1
			var commands := own.hold(player, leg[0], FRAME)
			if not commands.is_empty():
				sent += 1
				if sent % 3 != 0:  # Every third packet lost.
					to_server.append([frame + lag, FreeNet.pack_commands(commands)])
			while not to_server.is_empty() and int(to_server[0][0]) <= frame:
				player.free_allowance = World.FREE_COMMANDS_PER_SECOND  # The test runs faster than the clock.
				World.take_free(player, FreeNet.unpack_commands(to_server.pop_front()[1]))
			if frame % 6 == 0:
				World.step()
				player.pack_free()
				to_client.append([frame + lag, player.free_state.duplicate()])
			while not to_client.is_empty() and int(to_client[0][0]) <= frame:
				own.confirm(player, FreeNet.unpack_state(to_client.pop_front()[1], World.tick))
	return own


## A push on the own body under lag (688 amended (2), physics' with ui): the
## server decides the slide at once and drops what the client had sent, so
## the replay drops it too, and the view ends on the server's centre with
## the walk taken up again after.
func _test_kick_under_lag() -> void:
	print("\n== pushed while walking, under lag and loss: the commands the slide overrode are dropped ==")
	var player := _build(OPEN, Vector2i(3, 2))
	player.owner_peer = 4242
	var pusher := _spawn("res://sim/monster.gd", "Pusher", Vector2i(0, 0)) as Monster
	pusher.acts = false
	pusher.sight_range = 0
	var own := FreeNet.Own.new()
	var to_server: Array[Array] = []
	var to_client: Array[Array] = []
	var lag := 9
	var frame := 0
	var sent := 0
	var pushed_at := Vector2.INF
	var slid_to := Vector2.INF
	var tiles := 0
	# What is drawn from the push on: its moves along x, east (+1) or west
	# (-1), and the times it turns (a rubber band: back with the key held,
	# then with the slide again).
	var drawn_was := Vector2.INF
	var drawn_way := 0
	var turns := 0
	# On past the slide's stun (688 amended (10): the moves held down through
	# a stun are spent standing, so the walk east again comes after it).
	var plan: Array[Array] = [[Vector2.RIGHT, 40], [Vector2.RIGHT, 140], [Vector2.ZERO, 80]]
	for leg in plan:
		for i in int(leg[1]):
			frame += 1
			var commands := own.hold(player, leg[0], FRAME)
			if not commands.is_empty():
				sent += 1
				if sent % 3 != 0:
					to_server.append([frame + lag, FreeNet.pack_commands(commands)])
			while not to_server.is_empty() and int(to_server[0][0]) <= frame:
				player.free_allowance = World.FREE_COMMANDS_PER_SECOND
				World.take_free(player, FreeNet.unpack_commands(to_server.pop_front()[1]))
			if frame == 42:
				pushed_at = player.free_pos
				World._push(pusher, player, Vector2(-1, 0.5), 2.0)
				slid_to = player.free_kick_path[player.free_kick_path.size() - 1]
				tiles = roundi(pushed_at.distance_to(slid_to))
			if frame == 42 + lag:
				own.pushed(tiles)  # The body's `pushed`, as a client hears it.
			if frame % 6 == 0:
				World.step()
				player.pack_free()
				to_client.append([frame + lag, player.free_state.duplicate()])
			while not to_client.is_empty() and int(to_client[0][0]) <= frame:
				own.confirm(player, FreeNet.unpack_state(to_client.pop_front()[1], World.tick))
			if frame >= 42:
				var drawn := own.shown(player)
				if drawn_was != Vector2.INF and absf(drawn.x - drawn_was.x) > 0.002:
					var way := 1 if drawn.x > drawn_was.x else -1
					if drawn_way != 0 and way != drawn_way:
						turns += 1
					drawn_way = way
				drawn_was = drawn
	# The slide west, then east again once let go: a turn, two at most.
	_check(turns <= 2, "drawn: the slide back and the walk on, no rubber band (%d turns)" % turns)
	_check(slid_to.x < pushed_at.x - 1.5, "pushed west-south-west at 2 from %s: slid to %s" % [pushed_at, slid_to])
	_check(player.free_pos.x > slid_to.x + 0.5, "walked east again after the slide (%s)" % player.free_pos)
	_check(own.pending.is_empty() and own.shown(player).distance_to(player.free_pos) < 0.02,
			"the view ends on the server's centre, nothing left to replay (%s, %s)" % [own.shown(player), player.free_pos])


## 688 amended (10), the post-knock stall (playtest's bear runs: a jump of
## 2-3 cells shown at once some ticks after a swipe's push, 16 moves
## pending): a stunned player's turn is skipped, but not its free body,
## whose moves are spent standing and acknowledged and whose state goes out
## each tick of the stun. Walking west, then a knock 2 tiles (World._push:
## the slide and knockback_stun_ticks) or a stun with no slide (a bash's,
## World._stun_for), its commands a lag late as --test-lag holds them (0
## and 150 ms), and a player stunned standing. One world serves both, so the
## client's calls see only what a client is told: no free_halt_until,
## stunned_until_tick or free_kick_path, and _reel_until as _net_stunned
## sets it (its own tick on arrival, plus the stun's length).
func _test_stunned_free_body() -> void:
	print("
== a stunned free body: its moves spent standing, its state sent (688 amended (10)) ==")
	for case: Array in [["knocked", 0], ["knocked", 9], ["stunned, no slide", 0], ["stunned, no slide", 9], ["stunned standing", 9]]:
		var how: String = case[0]
		var up: int = case[1]
		var player := _build(OPEN, Vector2i(8, 2))
		player.owner_peer = 4242
		var pusher := _spawn("res://sim/monster.gd", "Pusher", Vector2i(11, 2)) as Monster
		pusher.acts = false
		pusher.sight_range = 0
		var own := FreeNet.Own.new()
		var to_server: Array[Array] = []
		var to_client: Array[Array] = []
		var told: Array[Array] = []  # [frame, ticks]: _net_stunned, as the client hears it.
		var pushes: Array[Array] = []  # [frame, tiles]: the body's `pushed`.
		var client_reel := 0.0
		var stun_was := 0
		var struck := -1
		var most_pending := 0
		var moved_stunned := 0.0
		var fixes := 0
		var at_once := 0
		var largest := 0.0
		for frame in range(1, 301):
			var hidden := [player.free_halt_until, player.stunned_until_tick, player.free_kick_path, player._reel_until]
			player.free_halt_until = 0
			player.stunned_until_tick = 0
			player.free_kick_path = PackedVector2Array()
			player._reel_until = client_reel
			while not pushes.is_empty() and int(pushes[0][0]) <= frame:
				own.pushed(int(pushes.pop_front()[1]))
			while not told.is_empty() and int(told[0][0]) <= frame:
				client_reel = World.tick + int(told.pop_front()[1])
				player._reel_until = client_reel
			var intent := Vector2.ZERO if how == "stunned standing" or frame > 240 else Vector2(-1, 0)
			var commands := own.hold(player, intent, FRAME)
			if not commands.is_empty():
				to_server.append([frame + up, FreeNet.pack_commands(commands)])
			while not to_client.is_empty() and int(to_client[0][0]) <= frame:
				var drawn := own.shown(player)
				var was := own.base
				own.confirm(player, FreeNet.unpack_state(to_client.pop_front()[1], World.tick))
				var fresh := was.distance_to(own.base) if was != Vector2.INF else 0.0
				if struck >= 0 and fresh > 0.02 and not own.held_by_server(player):
					fixes += 1
					largest = maxf(largest, fresh)
					if drawn.distance_to(own.shown(player)) > 0.25:
						at_once += 1
			if struck >= 0:
				most_pending = maxi(most_pending, own.pending.size())
			player.free_halt_until = hidden[0]
			player.stunned_until_tick = hidden[1]
			player.free_kick_path = hidden[2]
			player._reel_until = hidden[3]
			while not to_server.is_empty() and int(to_server[0][0]) <= frame:
				player.free_allowance = World.FREE_COMMANDS_PER_SECOND
				World.take_free(player, FreeNet.unpack_commands(to_server.pop_front()[1]))
			if frame == 60:
				struck = World.tick
				if how == "knocked":
					var from := player.free_pos
					World._push(pusher, player, Vector2(-1, 0), 1.61)
					var path := player.free_kick_path
					pushes.append([frame, roundi(from.distance_to(path[path.size() - 1])) if not path.is_empty() else 0])
				else:
					World._stun_for(player, 11)
			if player.stunned_until_tick != stun_was:
				stun_was = player.stunned_until_tick
				if stun_was > World.tick:
					told.append([frame + 1, stun_was - World.tick])
			if frame % 6 == 0:
				var before := player.free_pos
				var sliding := not player.free_kick_path.is_empty()
				var stunned := World.is_stunned(player)
				World.step()
				player.pack_free()
				to_client.append([frame, player.free_state.duplicate()])
				if stunned and World.is_stunned(player) and not sliding and player.free_kick_path.is_empty():
					moved_stunned = maxf(moved_stunned, before.distance_to(player.free_pos))
		var lag := "%d ms" % roundi(up * FRAME * 1000.0)
		print("  measured: %s, %s: stunned to tick %d (struck %d); the most pending after %d; %d corrections after, the largest %.2f cells, %d shown at once" % [
				how, lag, stun_was, struck, most_pending, fixes, largest, at_once])
		_check(stun_was > struck + 5, "%s, %s: stunned (to %d, struck at %d)" % [how, lag, stun_was, struck])
		_check(moved_stunned < 0.001, "%s, %s: never moved by its own moves while stunned, only by the slide (%.3f cells)" % [how, lag, moved_stunned])
		_check(most_pending < 16, "%s, %s: its moves acknowledged through the stun (at most %d pending)" % [how, lag, most_pending])
		_check(at_once == 0, "%s, %s: nothing shown at once after it (%d)" % [how, lag, at_once])
		if how == "stunned standing":
			_check(fixes == 0, "stunned standing: no correction at all when it ends (%d)" % fixes)
		_check(own.shown(player).distance_to(player.free_pos) < 0.02 and own.pending.is_empty(),
				"%s, %s: the view ends on the server's centre (%s, %s)" % [how, lag, own.shown(player), player.free_pos])


## The hold's hand-back (688 amended (10), the coordinator's condition): the
## first state after a stun or a push is blended up to HELD_BLEND_MAX only
## along a line the body could be drawn; across a wall's corner, or through
## another's body, it is shown at once. A knock that ends beside the corner
## of WALLED's wall (its east end, between (5, 1) and (5, 2)), the
## correction across it, against the same correction clear of it.
func _test_hand_back_line() -> void:
	print("
== the hold's hand-back blended only along a clear line (688 amended (10)) ==")
	for case: Array in [["clear", Vector2(6.0, 1.4), false], ["across the wall's corner", Vector2(5.0, 1.4), false], ["through a body", Vector2(6.0, 1.4), true]]:
		var how: String = case[0]
		var held_at: Vector2 = case[1]
		var handed := held_at + Vector2(1.0, 0.6)  # 1.17 cells: over BLEND_MAX, under HELD_BLEND_MAX.
		var player := _build(WALLED, Vector2i(0, 3))
		if case[2]:
			var other := _spawn("res://sim/monster.gd", "Other", Vector2i(6, 2)) as Monster
			other.acts = false
		var own := FreeNet.Own.new()
		player._reel_until = World.tick + 10  # Stunned, as the client was told.
		own.confirm(player, FreeNet.unpack_state(FreeNet.pack_state(held_at, 0, 0.0, World.tick, Vector2i(held_at.round())), World.tick))
		player._reel_until = 0.0  # The stun over: the next state is the hand-back.
		own.confirm(player, FreeNet.unpack_state(FreeNet.pack_state(handed, 0, 0.0, World.tick, Vector2i(handed.round())), World.tick))
		var drawn := own.shown(player)
		if how == "clear":
			_check(drawn.distance_to(held_at) < 0.02, "%s: the hand-back blended from where it was drawn (%s)" % [how, drawn])
		else:
			_check(drawn.distance_to(handed) < 0.02, "%s: the hand-back shown at once, never drawn through (%s)" % [how, drawn])
		var _sent := own.hold(player, Vector2.ZERO, 0.2)  # Past BLEND_SECONDS: the blend run out.
		_check(own.shown(player).distance_to(handed) < 0.02, "%s: the view ends on the server's centre (%s)" % [how, own.shown(player)])


## Jeff's freeze after a room reset (689 amended (4)): the rebuilt body's
## spawn can bring its state before it is known for one's own.
func _test_rebuilt_body() -> void:
	print("
== a body rebuilt with its state in its spawn: one's own replay, a hold of a stale clock none, grid orders logged ==")
	var player := _build(OPEN, Vector2i(2, 2))
	World.free_input(player, Vector2.RIGHT, World.TICK_DT)
	World.step()
	player.pack_free()
	var spec := {"script": "res://sim/player.gd", "shape": "capsule", "name": "Rebuilt", "peer": Net.local_id,
			"props": {"free_state": player.free_state.duplicate()}}
	var rebuilt := EntityFactory.build(spec) as Player
	_check(rebuilt.free_view is FreeNet.Own, "its peer set before its props: the state heard as its own, its replay made (%s)" % rebuilt.free_view)
	rebuilt.free()
	var own := FreeNet.Own.new()
	own.hold_until = World.tick + 5
	_check(own.held_by_server(player), "a push's hold a few ticks on: held")
	own.hold_until = World.tick + FreeNet.HOLD_MAX_TICKS + 5000
	_check(not own.held_by_server(player), "a hold far past any (a clock begun again): not held")


func _test_companion_on_a_client() -> void:
	print("
== the replay passes through its own companion as the server does, her keeper unknown on a client ==")
	var player := _build(OPEN, Vector2i(1, 2))
	var pet := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow", "props": {"max_hp": 10}}) as Companion
	pet.acts = false
	_room.add_child(pet)
	World.spawn(pet, Vector2i(3, 2))
	pet.keeper = null  # As a client has her: only her keeper's peer.
	pet.keeper_peer = player.owner_peer
	var glided: Array = World.free_glide(player, Vector2(1, 2), Vector2.RIGHT, 10.0)
	_check((glided[0] as Vector2).is_equal_approx(Vector2(5, 2)), "10 ticks east through her: at (5, 2) (%s)" % glided[0])
	pet.keeper_peer = player.owner_peer + 1
	glided = World.free_glide(player, Vector2(1, 2), Vector2.RIGHT, 10.0)
	_check((glided[0] as Vector2).x < 2.25, "another's companion stops it (%s)" % glided[0])


## A body standing still has its state written again (689 amended (2),
## Jeff's freeze in the barrow): a client whose first state of a body placed
## again came before it knew the body its own (no view made), or was lost,
## hears it within FreeNet.STATE_RESEND_TICKS and walks.
func _test_resend() -> void:
	print("
== standing still, its state written again every second: a client that missed the first walks ==")
	var player := _build(OPEN, Vector2i(2, 2))
	player.owner_peer = 4242  # Not yet known as its own: the first state makes no own view.
	World.step()
	player.pack_free()
	var first := player.free_state.duplicate()
	_check(not first.is_empty() and not player.free_view is FreeNet.Own, "the first state heard before the body was its own: no own view")
	player.owner_peer = Net.local_id
	var writes := 0
	var heard_at := -1
	for i in FreeNet.STATE_RESEND_TICKS + 1:
		var was := player.free_state.duplicate()
		World.step()
		player.pack_free()
		if player.free_state != was:
			writes += 1
			if heard_at < 0:
				heard_at = i + 1
	_check(writes == 1 and heard_at == FreeNet.STATE_RESEND_TICKS, "standing %d ticks: written again once, after %d" % [
			FreeNet.STATE_RESEND_TICKS + 1, heard_at])
	_check(player.free_view is FreeNet.Own, "and its own view made from it: the client walks")
	var unchanged := FreeNet.unpack_state(player.free_state, World.tick)
	_check((unchanged["pos"] as Vector2) == player.free_pos and int(unchanged["acked"]) == player.free_acked & 0xFFFF,
			"the same centre and ack, only its tick new")


## 688 amended (15) (task 4: on the road, joined, one 532 ms frame made on purpose drew the player 0.399
## of a cell in the next frame against a median 0.067): a frame over HITCH_RATIO times the one before is
## drawn moving the frame before's share, the rest blended out as a small correction; the server is
## sent the whole time.
func _test_hitch_eased() -> void:
	print("
== a long frame's walk drawn eased in, not in one frame (688 amended (15)) ==")
	var player := _build(OPEN, Vector2i(1, 2))
	player.owner_peer = Net.local_id
	var own := FreeNet.Own.new()
	player.free_view = own
	_frames(player, own, Vector2.RIGHT, 30)
	var steps: Array[float] = []
	var last: Array[Vector2] = [own.shown(player)]  # A lambda keeps its own copy of a local: the last drawn place held in an array.
	var step_at := func() -> void:
		var now := own.shown(player)
		steps.append(now.distance_to(last[0]))
		last[0] = now
	for i in 10:
		_frames(player, own, Vector2.RIGHT, 1)
		step_at.call()
	var commands := own.hold(player, Vector2.RIGHT, 0.1)  # The hitch: Main's capped 0.1 s of a long frame.
	if not commands.is_empty():
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		World.take_free(player, commands)
	step_at.call()
	for i in 20:
		_frames(player, own, Vector2.RIGHT, 1)
		step_at.call()
	var largest := 0.0
	for i in range(10, steps.size()):
		largest = maxf(largest, steps[i])
	var sorted := steps.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2]
	_check(largest <= median * 2.0 and median > 0.04,
			"after a 0.1 s frame his largest drawn step %.3f of a cell, his median %.3f (at most twice it)" % [largest, median])
	_frames(player, own, Vector2.ZERO, 60)
	_check(own.lag.length() < 0.02 and own.error.length() < 0.02,
			"and the long frame's walk is drawn out within 80 frames (%.3f left)" % (own.lag + own.error).length())
	var walked := player.free_pos.x - 1.0
	var agrees := own.shown(player).distance_to(player.free_pos) < 0.01
	var pace := own_pace(player)
	# The same walk with no long frame in it: its 60 short frames alike.
	player = _build(OPEN, Vector2i(1, 2))
	player.owner_peer = Net.local_id
	own = FreeNet.Own.new()
	player.free_view = own
	_frames(player, own, Vector2.RIGHT, 60)
	_frames(player, own, Vector2.ZERO, 30)
	var more := walked - (player.free_pos.x - 1.0)
	_check(absf(more - 0.1 * pace) < 0.05 and agrees,
			"the server walked the long frame's 0.1 s too (%.2f cells more than the same walk without it, at %.2f a second), and the view agrees" % [more, pace])
	# ui-design's laptop (atlas, hc_road): frames of 11 and 30 ms by turns, a still saved every third. Judged
	# against the frame before alone, every 30 ms one was eased: his steps ran longest on the short frames,
	# and the frames after a stall (one of them a save's 30 ms) read 0.19 to 0.23 against 0.10 on even ones.
	player = _build(OPEN, Vector2i(1, 2))
	player.owner_peer = Net.local_id
	own = FreeNet.Own.new()
	player.free_view = own
	var clock := [0.0]
	var uneven := func(delta: float) -> float:
		var before := own.shown(player)
		var sent := own.hold(player, Vector2.RIGHT, delta)
		if not sent.is_empty():
			player.free_allowance = World.FREE_COMMANDS_PER_SECOND
			World.take_free(player, sent)
		clock[0] += delta
		while clock[0] >= World.TICK_DT:
			clock[0] -= World.TICK_DT
			World.step()
			player.pack_free()
		return own.shown(player).distance_to(before) / delta
	for i in 40:  # Its first frames (judged against fewer than HITCH_FRAMES) may leave a little lag, drawn out.
		uneven.call(0.011 if i % 3 != 2 else 0.030)
	var most_lag := 0.0
	var speeds: Array[float] = []
	for i in 60:
		speeds.append(uneven.call(0.011 if i % 3 != 2 else 0.030))
		most_lag = maxf(most_lag, own.lag.length())
	speeds.sort()
	_check(most_lag < 0.01 and speeds[speeds.size() - 3] <= speeds[2] * 1.25,
			"frames of 11 and 30 ms by turns are none of them a hitch (lag at most %.4f), his drawn speed alike on each (%.2f to %.2f cells a second)" % [most_lag, speeds[2], speeds[speeds.size() - 3]])
	uneven.call(0.1)
	var eased := own.lag.length() > 0.01
	var after := 0.0
	for i in 6:
		after = maxf(after, uneven.call(0.011 if i % 3 != 2 else 0.030))
	_check(eased and after <= pace * 1.5,
			"a 0.1 s frame among them is eased (%s), his drawn speed the frames after at most %.2f cells a second against his pace %.2f" % [eased, after, pace])


## Cells a second a player walks the open room east at (its free glide's pace).
func own_pace(player: Player) -> float:
	return (World.free_glide(player, Vector2(1, 2), Vector2.RIGHT, 1.0, Vector2i(1, 2))[1] as Vector2).length() / World.TICK_DT


## World stepped [param frames] frames with [param own] holding [param intent], a host's way.
## 689 amended (14), TASK 23 (physics' fallwalk tour, 12-04: after the near-death return with the keys held, the server held
## the body 11.13 s and 10.87 s; a room rebuilt under a walking body, 1.01 s and 1.26 s): a body placed again (a re-join
## at the same path) took its old body's last commands still in flight, so its count stood at the old one, and the new
## body's replay, counted from 1, was dropped as taken (World.take_free) till it passed it. Walking, the old body's last
## few commands held back as in flight; the body re-joined at once on another cell; the held commands delivered after it
## (as World.free_from finds them at the same path), then the new body's replay walks the other way. The control: the
## same commands delivered before the re-join.
func _test_count_across_a_placement() -> void:
	print("\n== 689 amended (14): a body placed again while its old commands are in flight: the new ones taken, the old not walked ==")
	for late: bool in [true, false]:
		var run := _placed_again(Vector2i(1, 1), Vector2i(8, 3), late)
		var what := "in flight, delivered after the re-join" if late else "the control: delivered before it"
		_check(run["taken"], "%s: every command of the new body's taken (the server's acked %d, the new replay's last %d, from %d)" % [
				what, run["acked"], run["last"], run["first"]])
		_check(run["moved"] >= 0.3, "%s: the new body walks its way within 0.3 s (%.2f of a cell west)" % [what, run["moved"]])
		_check(run["old_walked"] < 0.01, "%s: the old body's commands walked nowhere on the new one (%.3f of a cell)" % [what, run["old_walked"]])


## 689 amended (14): the counts are u16 and wrap. A walk whose count runs past 65535 is acknowledged as it goes: the
## server's free_acked by the wrapping order, not the larger number (else it stood at 65535 and the replay was never let
## go; a client's count goes on across its bodies now, so it wraps after 64 re-joins, not 36 minutes' walking).
func _test_count_wraps_in_a_walk() -> void:
	print("\n== 689 amended (14): the count wrapping at 65536 within a walk ==")
	var player := _build(OPEN, Vector2i(1, 1))
	var own := FreeNet.Own.new()
	own.next_seq = 65533
	player.free_view = own
	var first := own.next_seq
	_frames(player, own, Vector2.RIGHT, 24)
	_frames(player, own, Vector2.ZERO, 30)
	_check(first == 65533 and own.next_seq < 100 and player.free_acked == (own.next_seq - 1) & 0xFFFF and own.pending.is_empty(),
			"a walk counted from %d through 65535 to %d: the server's acked %d, the replay let go (%d unapplied)" % [
			first, (own.next_seq - 1) & 0xFFFF, player.free_acked, own.pending.size()])


## 689 amended (14): a re-join whose floor and new start both run past 65535 takes the new and drops the old.
func _test_count_wraps_across_a_placement() -> void:
	print("\n== 689 amended (14): the count wrapping at 65536 across a placement ==")
	var run := _placed_again(Vector2i(1, 1), Vector2i(8, 3), true, 65200)
	_check(run["floor"] < 65200 - 65536 + World.FREE_FLOOR_GAP + 50 and run["first"] < 65200 - 65536 + FreeNet.Own.COUNT_GAP + 50,
			"the old count near 65200: the floor (%d) and the new start (%d) both past 65535" % [run["floor"], run["first"]])
	_check(run["taken"] and run["moved"] >= 0.3 and run["old_walked"] < 0.01,
			"across it: the new taken (acked %d, last %d), walking (%.2f), the old in flight walked nowhere (%.3f)" % [
			run["acked"], run["last"], run["moved"], run["old_walked"]])


## 689 amended (14): a host's own body (its commands to World.take_free at once, none in flight) placed again walks at
## once; a connection the server has not seen, or forgotten (its peer gone, World.reset), takes any count, and a client on
## a new connection counts from 1 again.
func _test_count_host_and_new_connection() -> void:
	print("\n== 689 amended (14): a host's own body placed again; a new connection's count ==")
	var player := _build(OPEN, Vector2i(1, 1))
	var own := FreeNet.Own.new()
	player.free_view = own
	_frames(player, own, Vector2.RIGHT, 24)
	var again := _respawned(player, Vector2i(8, 3))
	var own2 := FreeNet.Own.new()
	again.free_view = own2
	var from := again.free_pos
	_frames(again, own2, Vector2.LEFT, 18)
	var moved := from.x - again.free_pos.x
	_frames(again, own2, Vector2.ZERO, 18)
	_check(moved >= 0.3 and again.free_acked == (own2.next_seq - 1) & 0xFFFF,
			"the host's own body placed again: walks at once (%.2f of a cell), every command taken (acked %d, last %d)" % [
			moved, again.free_acked, (own2.next_seq - 1) & 0xFFFF])
	World.free_forget(Net.local_id)
	var third := _respawned(again, Vector2i(5, 1))
	_check(third.free_seen == -1 and not World.free_last.has(Net.local_id), "its peer gone (free_forget): a body placed for it takes any count (%d)" % third.free_seen)
	_frames(third, FreeNet.Own.new(), Vector2.RIGHT, 6)
	_check(World.free_last.has(Net.local_id), "its count kept again once it sends")
	World.reset()
	_check(World.free_last.is_empty(), "World.reset: no connection's count kept")
	FreeNet.Own._count_peer = Net.local_id + 1
	_check(FreeNet.Own.new().next_seq == 1, "a client on a new connection (another peer id): counts from 1")


## _test_count_across_a_placement's run: a body walking from [param at] east (its replay's count from [param start] if
## given), its last commands held as in flight, placed again at [param to] at once; the held ones delivered after the re-join ([param late]) or before it; then its new
## replay walks west 0.3 s. Whether each new command was taken, how far west it went, how far the held ones moved it.
func _placed_again(at: Vector2i, to: Vector2i, late: bool, start := -1) -> Dictionary:
	var player := _build(OPEN, at)
	var own := FreeNet.Own.new()
	if start >= 0:
		own.next_seq = start
	player.free_view = own
	_frames(player, own, Vector2.RIGHT, 24)
	var held: Array[Dictionary] = []
	for i in 6:
		held.append_array(own.hold(player, Vector2.RIGHT, FRAME))
	if not late:
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		World.take_free(player, held)
	var again := _respawned(player, to)
	var floor_at := again.free_seen
	if late:
		again.free_allowance = World.FREE_COMMANDS_PER_SECOND
		World.take_free(again, held)
	for i in 3:
		World.step()
	var old_walked := again.free_pos.distance_to(Vector2(to))
	var own2 := FreeNet.Own.new()
	again.free_view = own2
	var first := own2.next_seq
	var from := again.free_pos
	_frames(again, own2, Vector2.LEFT, 18)
	var moved := from.x - again.free_pos.x
	_frames(again, own2, Vector2.ZERO, 18)  # Let go: what is queued applied, each command acknowledged.
	var last := (own2.next_seq - 1) & 0xFFFF
	return {"taken": again.free_acked == last, "acked": again.free_acked, "last": last, "first": first, "floor": floor_at,
			"moved": moved, "old_walked": old_walked}


## [param old] gone and the same peer's body placed at [param to] at once (Main._join_player's spawn: its peer in its spec,
## so World.spawn knows it), as the near-death return and a room rebuilt re-join one.
func _respawned(old: Player, to: Vector2i) -> Player:
	World.despawn(old)
	var again := EntityFactory.build({"script": "res://sim/player.gd", "shape": "capsule", "name": "Again%d" % _frame, "tile": to,
			"peer": Net.local_id}) as Player
	_room.add_child(again)
	World.spawn(again, to)
	again.free_allowance = World.FREE_COMMANDS_PER_SECOND
	again.free_allowance_at = Time.get_ticks_msec()
	return again


func _frames(player: Player, own: FreeNet.Own, intent: Vector2, frames: int) -> void:
	for i in frames:
		var commands := own.hold(player, intent, FRAME)
		if not commands.is_empty():
			player.free_allowance = World.FREE_COMMANDS_PER_SECOND  # The test runs faster than the clock.
			World.take_free(player, commands)
		_frame += 1
		if _frame % 6 == 0:
			World.step()
			player.pack_free()  # Heard by its own view (Player._free_heard).


func _packet(commands: Array) -> PackedByteArray:
	var list: Array[Dictionary] = []
	for each: Array in commands:
		list.append({"seq": each[0], "intent": each[1], "ticks": float(each[2]) / 1000.0 * World.TICK_RATE})
	return FreeNet.pack_commands(list)


func _build(rows: Array[String], at: Vector2i) -> Player:
	World.reset()
	if _room != null:
		_room.free()
	_room = Node2D.new()
	add_child(_room)
	World.load_terrain(Terrain.parse(rows))
	var player := _spawn("res://sim/player.gd", "Player1", at) as Player
	player.owner_peer = Net.local_id
	player.free_allowance = World.FREE_COMMANDS_PER_SECOND
	player.free_allowance_at = Time.get_ticks_msec()
	return player


func _spawn(script: String, entity_name: String, at: Vector2i) -> GridEntity:
	var entity := EntityFactory.build({"script": script, "shape": "capsule", "name": entity_name, "tile": at})
	_room.add_child(entity)
	World.spawn(entity, at)
	return entity


## 847, the walking jump: ENet's packet throttle drops unreliable sends (the moves,
## World.request_free) and, by its default, falls on slow acks; Net.steady_throttle holds it at
## its top. A real ENet pair on loopback: one end not serviced for STALL_MS, as a slow server
## tick (or a slow client frame) stalls it, while the other sends reliably, so its acks come
## back late. Unconfigured, the waiting end's throttle may fall (printed only); held, it reads
## the top on both ends after a stall of either end, and again on a link connected anew (Net
## makes the call on every connect).
const THROTTLE_STALL_MS := 900
const THROTTLE_TOP := ENetPacketPeer.PACKET_THROTTLE_SCALE


func _test_throttle_steady() -> void:
	print("\n== 847: ENet's throttle held at its top through a stall ==")
	var port: int = preload("res://tests/test_ports.gd").of(17930)
	var pair := _enet_pair(port, false)
	if pair.is_empty():
		_check(false, "an ENet pair on port %d" % port)
		return
	# The unconfigured control, printed, not checked: ENet puts a link's throttle back at its top
	# on any ack while its last round trip is within its variance (enet_peer_throttle's first
	# branch), and on loopback, with round trips of 0-1 ms, a loaded machine's jitter makes it so
	# (sound's lean take beside a full machine read 32 of 32 after a stall, 11-10). The held checks
	# below are the fix's, the readback of deceleration 0 among them.
	_enet_stall(pair, true)
	print("  (unconfigured, a stalled server's late acks: the client's throttle %d of %d)" % [_throttle(pair[2]), THROTTLE_TOP])
	_enet_stall(pair, false)
	print("  (unconfigured, a stalled client's late acks: the server's throttle %d of %d)" % [_throttle(pair[3]), THROTTLE_TOP])
	_enet_close(pair)
	pair = _enet_pair(port, true)
	if pair.is_empty():
		_check(false, "a held ENet pair on port %d" % port)
		return
	var client: ENetPacketPeer = pair[2]
	var far: ENetPacketPeer = pair[3]
	_check(client.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_DECELERATION) == 0
			and client.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_ACCELERATION) == THROTTLE_TOP
			and far.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_DECELERATION) == 0,
			"held: deceleration 0 and acceleration %d read back on both ends (throttle_configure's order)" % THROTTLE_TOP)
	_check(_throttle(client) == THROTTLE_TOP and _throttle(far) == THROTTLE_TOP, "held: both at the top once connected")
	_enet_stall(pair, true)
	_check(_throttle(client) == THROTTLE_TOP and _throttle(far) == THROTTLE_TOP,
			"held: the server stalled, both still at the top (client %d, server %d)" % [_throttle(client), _throttle(far)])
	_enet_stall(pair, false)
	_check(_throttle(client) == THROTTLE_TOP and _throttle(far) == THROTTLE_TOP,
			"held: the client stalled, both still at the top (client %d, server %d)" % [_throttle(client), _throttle(far)])
	# A reconnect, as Net.reconnect makes one: the old link dropped, a new client host
	# connected to the same server, held again by the connect's call.
	client.peer_disconnect_now()
	(pair[1] as ENetConnection).destroy()
	var fresh := ENetConnection.new()
	var again := _enet_connect([pair[0], fresh], port, true) if fresh.create_host(2, 1) == OK else []
	if again.is_empty():
		_check(false, "connected anew on port %d" % port)  # (_enet_connect closed both hosts.)
		return
	_enet_stall(again, true)
	_check(_throttle(again[2]) == THROTTLE_TOP and _throttle(again[3]) == THROTTLE_TOP,
			"held: connected anew and the server stalled, both at the top (client %d, server %d)" % [_throttle(again[2]), _throttle(again[3])])
	_enet_close(again)


## [server host, client host, client's link, server's link], connected (each held by
## Net.steady_throttle as Net's handlers do when [param held]), or [] when it never connects.
func _enet_pair(port: int, held: bool) -> Array:
	var server := ENetConnection.new()
	if server.create_host_bound("127.0.0.1", port, 4, 1) != OK:
		return []
	var client := ENetConnection.new()
	if client.create_host(2, 1) != OK:
		server.destroy()
		return []
	return _enet_connect([server, client], port, held)


## The pair's client host connected (again) to its server host.
func _enet_connect(pair: Array, port: int, held: bool) -> Array:
	var server: ENetConnection = pair[0]
	var client: ENetConnection = pair[1]
	var link := client.connect_to_host("127.0.0.1", port, 1)
	var far: ENetPacketPeer = null
	var until := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and (far == null or link.get_state() != ENetPacketPeer.STATE_CONNECTED):
		var event := server.service(5)
		if event[0] == ENetConnection.EVENT_CONNECT:
			far = event[1]
		client.service(5)
	if far == null or link.get_state() != ENetPacketPeer.STATE_CONNECTED:
		server.destroy()
		client.destroy()
		return []
	if held:
		Net.steady_throttle(link)
		Net.steady_throttle(far)
	_enet_pump([server, client], [link, far], 300)  # The configure commands across, acked.
	return [server, client, link, far]


## One end not serviced for THROTTLE_STALL_MS (the server's when [param server_stalls], else the
## client's) while the other sends reliably, then both serviced a while.
func _enet_stall(pair: Array, server_stalls: bool) -> void:
	var waiting: ENetConnection = pair[1] if server_stalls else pair[0]
	var sender: ENetPacketPeer = pair[2] if server_stalls else pair[3]
	_enet_pump([waiting], [sender], THROTTLE_STALL_MS)
	_enet_pump([pair[0], pair[1]], [pair[2], pair[3]], 500)


## [param hosts] serviced for [param ms], each of [param senders] sending a small reliable
## packet every 30 ms.
func _enet_pump(hosts: Array, senders: Array, ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	var next := 0
	while Time.get_ticks_msec() < until:
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + 30
			for sender: ENetPacketPeer in senders:
				sender.send(0, PackedByteArray([1, 2, 3, 4, 5]), ENetPacketPeer.FLAG_RELIABLE)
		for host: ENetConnection in hosts:
			var event := host.service(0)
			while event[0] != ENetConnection.EVENT_NONE and event[0] != ENetConnection.EVENT_ERROR:
				event = host.service(0)
		OS.delay_msec(2)


func _throttle(link: ENetPacketPeer) -> int:
	return roundi(link.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))


func _enet_close(pair: Array) -> void:
	if pair.is_empty():
		return
	(pair[1] as ENetConnection).destroy()
	(pair[0] as ENetConnection).destroy()


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


## 688 amended (13): a blow's stand as World reckons it (World.blow_of, World.blow_stand) is
## what the server stands, tick for tick, for every verb in items.json held in the right hand
## (a bash's shield in the left) and every player order that fires one: an attack, a shove, a
## swing at a foe and at nothing, and a signature that is a bash. At lag 0, on the server
## alone, a bear beside him; the ticks his free body is held from the blow's fire. And what
## ends it: a heavy wind-up walked off its way is given up at once, a lead never is. A change
## to any stand (combat's) fails here until blow_stand_ticks says it.
func _test_blow_stands() -> void:
	print("\n== a blow's stand: what World reckons is what the server stands ==")
	var checked := 0
	var wrong: Array[String] = []
	var ids: Array = Items.all().keys()
	ids.sort()
	for id: String in [""] + ids:
		if id != "" and Items.verb_of(id).is_empty():
			continue
		for order: GridEntity.Order in [GridEntity.Order.ATTACK, GridEntity.Order.SHOVE, GridEntity.Order.SWING, GridEntity.Order.SIGNATURE]:
			for at_nothing: bool in ([false, true] if order == GridEntity.Order.SWING else [false]):
				for walk_off: bool in [false, true]:
					var r := _blow_stand_run(id, order, at_nothing, walk_off)
					if r.is_empty():
						continue
					checked += 1
					if int(r["served"]) != int(r["predicted"]):
						wrong.append("%s %s%s%s: predicted %d, served %d" % [id if id != "" else "bare hands", GridEntity.Order.keys()[order],
								" at nothing" if at_nothing else "", " walked off" if walk_off else "", r["predicted"], r["served"]])
	print("  %d blows checked (%d items with a verb, bare hands, each order)" % [checked, ids.filter(func(i: String) -> bool: return not Items.verb_of(i).is_empty()).size()])
	for line in wrong.slice(0, 12):
		print("    " + line)
	_check(checked > 0 and wrong.is_empty(), "every blow's stand as World reckons it is the server's, tick for tick (%d wrong)" % wrong.size())


## One of _test_blow_stands's: [param id] in his right hand, the bear beside him east, the
## order given; {} if it fires nothing. With [param walk_off], a move straight away from the
## bear sent the tick it fires.
func _blow_stand_run(id: String, order: GridEntity.Order, at_nothing: bool, walk_off: bool) -> Dictionary:
	var player := _build(OPEN, Vector2i(2, 2))
	player.owner_peer = 4242
	if id != "":
		# A signature's bash is a shield's in the left hand (World.signature_of, bash_verb).
		var hands := ["", "", "", "", "", id] if order == GridEntity.Order.SIGNATURE else ["", "", "", "", id, ""]
		World.set_slots(player, Items.tidy(hands, Items.CARRIED))
	var foe := _spawn("res://sim/monster.gd", "Bear", Vector2i(3, 2)) as Monster
	foe.acts = false
	foe.sight_range = 0
	foe.max_hp = 100000
	foe.hp = 100000
	var direction := Vector2i.LEFT if at_nothing else Vector2i.RIGHT
	var kind := World.blow_of(player, order, null if at_nothing else foe, direction)
	if kind == &"":
		return {}
	var stand := World.blow_stand(player, kind)
	match order:
		GridEntity.Order.ATTACK: World.order_attack(player, foe)
		GridEntity.Order.SHOVE: World.order_shove(player, foe)
		GridEntity.Order.SWING: World.order_swing(player, direction)
		GridEntity.Order.SIGNATURE: World.order_signature(player, foe)
	var fired := -1
	var held := 0
	for i in 40:
		World.step()
		if fired < 0 and World.free_held(player):
			fired = World.tick
			if walk_off:
				player.free_allowance = World.FREE_COMMANDS_PER_SECOND
				World.free_input(player, Vector2.LEFT, World.TICK_DT)
		if fired >= 0:
			if not World.free_held(player):
				break
			held += 1
	if fired < 0:
		return {"predicted": int(stand["ticks"]), "served": -1}
	# Walked off its way, a heavy's wind-up is given up there and then (World._free_give_up_wind_up).
	var predicted := 0 if walk_off and bool(stand["walked_off"]) else int(stand["ticks"])
	return {"predicted": predicted, "served": held}
