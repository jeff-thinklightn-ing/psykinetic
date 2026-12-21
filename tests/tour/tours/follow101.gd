extends RefCounted
## Her follow behind a walking player (physics, TASK 101, 12-20; Jeff 11-11 "when a companion follows they don't follow smoothly",
## 11-17 "companion trails you still in a zig zag"). Joined, on the wilds at noon:
##   tools/remote_shot.sh --runner saturn --tour follow101 --server-args "--hour=12 --map=wilds" <sha> <name>
## About 100 s of walking from the road at (207, 201): clicks and held keys, straight legs, turns of 45, 90 and 180 degrees mid-walk,
## stops of 0.5 to 2 s and starts. Each leg's length is cut to the walkable cells ahead (the client's World), so it never walks into
## a wall. Every frame one row in follow101.tsv (beside report.md): the leg, the frame's time, his drawn place and cell, hers, her
## clip on top and his (the rig's playing()), her move_ticks. tools-free figures from it: count_follow101.py. After the measured walk,
## one look: a leg filmed from his camera, a still every 5th frame for 6 s (look_NNN.jpg, 960 wide). Nothing of a player's id in a line.

const TAG := "FOLLOW101"
const TOWN := Vector2i(207, 201)
## The open ground's half-width: the walk keeps within this of its middle (Chebyshev), every cell walkable.
const ROOM := 11
const DIRS := {"E": Vector2i(1, 0), "W": Vector2i(-1, 0), "N": Vector2i(0, -1), "S": Vector2i(0, 1),
	"NE": Vector2i(1, -1), "NW": Vector2i(-1, -1), "SE": Vector2i(1, 1), "SW": Vector2i(-1, 1)}
## The programme: [kind, dir, amount]. click: cells; keys: seconds; stop: seconds; turnclick: cells, clicked mid-walk 1.2 s into
## the leg before it (a turn without a stop).
const PROGRAMME := [
	["click", "E", 14], ["stop", "", 2.0],
	["click", "W", 8], ["stop", "", 1.0],
	["keys", "N", 2.5], ["keys", "NE", 1.5], ["keys", "E", 2.5], ["stop", "", 1.5],
	["keys", "S", 2.0], ["keys", "W", 3.5], ["stop", "", 2.0],
	["click", "NE", 8], ["click", "E", 8], ["stop", "", 2.0],
	["keys", "W", 3.0], ["stop", "", 0.5], ["keys", "W", 2.0], ["keys", "SW", 1.5], ["stop", "", 2.0],
	["click", "E", 12], ["turnclick", "SE", 6], ["stop", "", 2.0],
	["keys", "E", 3.0], ["keys", "W", 2.0], ["stop", "", 1.0],
	["keys", "N", 2.0], ["stop", "", 0.5], ["keys", "N", 1.5], ["keys", "NW", 2.0], ["stop", "", 2.0],
	["click", "S", 8], ["click", "SW", 6], ["stop", "", 1.5],
	["keys", "E", 4.0], ["keys", "SE", 1.5], ["stop", "", 2.0],
	["click", "W", 12], ["stop", "", 2.0],
]
const WALK_SECONDS := 100.0

var _bot: Node
var _file: FileAccess
var _leg := ""
var _frame := 0
var _walked := 0.0
var _controls0 := ""
var START := TOWN


func run(bot: Node) -> void:
	_bot = bot
	_controls0 = Net.controls
	await bot.admin("hour 12")
	await bot.settled()
	START = _open_ground()
	bot.log_line("%s: the open ground's middle %s (every cell within %d walkable)" % [TAG, START, ROOM])
	await _go(START)
	var her: GridEntity = bot.companion()
	bot.log_line("%s: at %s, her %s; the view's yaw %.1f" % [TAG, bot.cell(), her.tile if her != null else "none", bot.main._view_yaw()])
	if not bot.expect(her != null, "a companion follows"):
		return
	await bot.seconds(3.0)
	DirAccess.make_dir_recursive_absolute(bot.own_dir())
	_file = FileAccess.open(bot.own_dir().path_join("follow101.tsv"), FileAccess.WRITE)
	_file.store_line("leg\tframe\tusec\this_x\this_y\this_cell\ther_x\ther_y\ther_cell\ther_clip\this_clip\ther_ticks")
	bot.get_tree().process_frame.connect(_row)
	var t0: int = bot.now_msec()
	var laps := 0
	while (bot.now_msec() - t0) / 1000.0 < WALK_SECONDS and laps < 3:
		for k in PROGRAMME.size():
			if (bot.now_msec() - t0) / 1000.0 >= WALK_SECONDS:
				break
			var step: Array = PROGRAMME[k]
			await _do(laps, k, step)
		laps += 1
		_leg = "home"
		await _go_walking(START)
	_leg = "end"
	await bot.seconds(2.0)
	bot.get_tree().process_frame.disconnect(_row)
	_file.close()
	bot.log_line("%s: measured walk done, %.1f s, %d frames logged" % [TAG, (bot.now_msec() - t0) / 1000.0, _frame])
	await _look()
	_keys("")
	Net.controls = _controls0
	bot.log_line("%s verdict: server script errors %d" % [TAG, bot.server_lines("SCRIPT ERROR").size()])


func _do(lap: int, k: int, step: Array) -> void:
	var kind := String(step[0])
	var dir: Vector2i = DIRS.get(String(step[1]), Vector2i.ZERO)
	_leg = "%d.%02d %s %s" % [lap, k, kind, step[1]]
	match kind:
		"stop":
			_keys("")
			await _bot.until(func() -> bool: return _still(), 6.0)
			await _bot.seconds(float(step[2]))
		"keys":
			var cells := _clear(dir, int(ceil(float(step[2]) * 4.5)) + 2)
			if cells < 4 and _clear(-dir, int(ceil(float(step[2]) * 4.5)) + 2) > cells:
				dir = -dir
				_leg += " (turned)"
				cells = _clear(dir, int(ceil(float(step[2]) * 4.5)) + 2)
			if cells < 4:
				_bot.log_line("%s %s: %d cells clear; skipped" % [TAG, _leg, cells])
				return
			var keys := _keys_for(dir)
			_keys(keys)
			await _bot.seconds(minf(float(step[2]), float(cells - 2) / 4.5))
		"click", "turnclick":
			_keys("")
			if kind == "turnclick":
				pass  # The leg before was clicked; this one clicks over it.
			var n := _clear(dir, int(step[2]))
			if n < 4 and _clear(-dir, int(step[2])) > n:
				dir = -dir
				_leg += " (turned)"
				n = _clear(dir, int(step[2]))
			var to: Vector2i = _bot.cell() + dir * n
			while n >= 3 and is_nan(_bot.screen_point(to).x):
				n -= 1
				to = _bot.cell() + dir * n
			if n < 3:
				_bot.log_line("%s %s: %d cells clear on the screen; skipped" % [TAG, _leg, n])
				return
			await _bot.click(to)
			var next_turns := k + 1 < PROGRAMME.size() and String(PROGRAMME[k + 1][0]) == "turnclick"
			if next_turns:
				await _bot.seconds(1.2)
			else:
				var t1: int = _bot.now_msec()
				await _bot.until(func() -> bool: return _bot.now_msec() - t1 > 400 and _still(), 12.0)


## The walkable cells in a row from his cell along [param dir], at most [param most], each with its neighbours across the way walkable
## too (room for her beside his line).
func _clear(dir: Vector2i, most: int) -> int:
	var at: Vector2i = _bot.cell()
	var side := Vector2i(-dir.y, dir.x)
	for i in range(1, most + 1):
		var c := at + dir * i
		if maxi(absi(c.x - START.x), absi(c.y - START.y)) > ROOM:
			return i - 1
		if not World.is_walkable(c) or not World.is_walkable(c + side) or not World.is_walkable(c - side):
			return i - 1
		if World.get_entity_at(c) != null and World.get_entity_at(c) != _bot.companion():
			return i - 1
	return most


## The middle of the walkable square of side 2 ROOM + 1 nearest the town's road (TOWN), by the client's own floor; TOWN if none.
func _open_ground() -> Vector2i:
	var floor := {}
	for c: Vector2i in World.floor_cells():
		floor[c] = true
	var best := TOWN
	var best_d := INF
	for c: Vector2i in floor:
		if c.x % 3 != 0 or c.y % 3 != 0:
			continue
		var d := Vector2(c - TOWN).length()
		if d >= best_d or d > 90.0:
			continue
		var ok := true
		for y in range(-ROOM, ROOM + 1):
			for x in range(-ROOM, ROOM + 1):
				if not floor.has(c + Vector2i(x, y)):
					ok = false
					break
			if not ok:
				break
		if ok:
			best = c
			best_d = d
	return best


func _keys_for(dir: Vector2i) -> String:
	var yaw: float = _bot.main._view_yaw()
	for keys: String in ["w", "a", "s", "d", "wa", "wd", "sa", "sd"]:
		if Main.grid_direction(Main.wasd_vector(Main.key_vector(keys), yaw)) == dir:
			return keys
	return ""


func _keys(keys: String) -> void:
	Net.controls = "wasd" if not keys.is_empty() else _controls0
	_bot.main.set("test_keys_held", keys)


func _still() -> bool:
	var me: Player = _bot.me()
	var own: Variant = me.get("free_view") if me != null else null
	return not own is Main.FreeNet.Own or ((own.pending as Array).is_empty() and own.open_intent == Vector2.ZERO)


func _go(at: Vector2i) -> void:
	await _bot.admin("move Tourbot %d %d wilds" % [at.x, at.y])
	await _bot.until(func() -> bool: return _bot.cell() == at, 10.0)
	await _bot.seconds(2.0)


## Back to the start by walking (she follows; the rows go on under the leg "home").
func _go_walking(at: Vector2i) -> void:
	_keys("")
	await _bot.until(func() -> bool: return _still(), 6.0)
	var got: bool = await _bot.walk_to(at, 0, 30.0)
	if not got:
		_bot.log_line("%s: walked home short, at %s" % [TAG, _bot.cell()])
	await _bot.seconds(2.0)


func _clip(who: GridEntity) -> String:
	var view: Node = _bot.main.get("_client3d")
	if view == null or who == null:
		return "-"
	var puppets: Dictionary = view.get("_puppets")
	var puppet: Node3D = puppets.get(who.get_instance_id()) as Node3D
	if puppet == null or not puppet.has_meta("rig"):
		return "-"
	var rig: Object = puppet.get_meta("rig")
	return str(rig.call("playing")) if rig != null and rig.has_method("playing") else "-"


func _place(who: GridEntity) -> String:
	if who == null or not is_instance_valid(who):
		return "-\t-\t-"
	var own: Variant = who.get("free_view")
	var at: Vector2 = own.shown(who) if own is Main.FreeNet.Own else Iso.local_to_grid(who.position)
	return "%.4f\t%.4f\t%d,%d" % [at.x, at.y, who.tile.x, who.tile.y]


func _row() -> void:
	if _file == null:
		return
	_frame += 1
	var me: Player = _bot.me()
	var her: GridEntity = _bot.companion()
	_file.store_line("%s\t%d\t%d\t%s\t%s\t%s\t%s\t%s" % [_leg, _frame, Time.get_ticks_usec(), _place(me), _place(her), _clip(her), _clip(me),
		str(her.get("move_ticks")) if her != null else "-"])


## The look: from the start, keys east 3 s, a turn north-east, a stop and a start back west; a still every 5th frame.
func _look() -> void:
	if DisplayServer.get_name() == "headless":
		_bot.log_line("%s look: skipped (headless)" % TAG)
		return
	_keys("")
	await _go(START)
	await _bot.seconds(3.0)
	var shots := 0
	var t0: int = _bot.now_msec()
	var plan := [["E", 2.5], ["NE", 1.2], ["", 1.0], ["W", 2.0]]
	var at := 0
	var leg_from := t0
	_keys(_keys_for(DIRS["E"]))
	var frame := 0
	while at < plan.size():
		await _bot.get_tree().process_frame
		frame += 1
		if (_bot.now_msec() - leg_from) / 1000.0 >= float(plan[at][1]):
			at += 1
			leg_from = _bot.now_msec()
			if at < plan.size():
				_keys(_keys_for(DIRS[plan[at][0]]) if String(plan[at][0]) != "" else "")
		if frame % 5 == 0:
			var image := _bot.get_viewport().get_texture().get_image()
			if image != null and not image.is_empty():
				image.resize(960, int(960.0 * image.get_height() / image.get_width()))
				image.save_jpg(_bot.own_dir().path_join("look_%03d.jpg" % shots), 0.85)
				shots += 1
	_keys("")
	_bot.log_line("%s look: %d stills over %.1f s (every 5th frame), from his camera" % [TAG, shots, (_bot.now_msec() - t0) / 1000.0])
