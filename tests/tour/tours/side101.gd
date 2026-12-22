extends RefCounted
## Her walk to one side of his line (physics, the coordinator's TASK 101 (1), 655 amended (5)), joined on the wilds at noon:
##   tools/remote_shot.sh --runner saturn --tour side101 --server-args "--hour=12 --map=wilds" <sha> <name>
## Run on main for today and on the take for the side, the same tour (--with it and tests/tour/bot.gd on main). Its parts:
## 1. The companions' route (tools/walkreel.md, the clip's: from (192, 198), each leg then its pause) four times, the camera held at
##    zoom 1.0 and 0.4 (its nearest), yaw 45 (the lens along the route's long legs) and 0: a still every RATE s (pass_<z>_<y>_NNN.jpg,
##    960 wide); the sheets are made after, 16 evenly over each pass, as the clip's. Its legs are walked by held keys as a player
##    steers: the game's own route for a player (World.walk_path) asked at the leg's start, again off it or after a stall, the keys
##    each frame the one of the eight ways toward its next cell (a click's cell toward the lens is behind it, and the bot presses only
##    what is on the screen).
## 2. Three places, zoom 1.0: the gap between Rolf's stall (the weapon stall, 203, 196) and the temple (190, 199), walked east and back
##    by keys at yaw 45; the temple's door, walked in and out by keys, each way away from the lens (in at yaw 225, out at 45); the
##    wilds' bridge (95, 130) over the river, walked across and back by keys at yaw 45.
## 3. A stop at zoom 0.4, yaw 45, walking west by keys from (210, 198), away from the lens: every frame for STOP_SECONDS from the keys'
##    release (stop_NNN.jpg). --tour-only stop runs it alone (--tour-only presses, the presses alone).
## 4. Presses (the bot's own, at the screen points; Net.test_click_log on, the [click] lines in godot.log), on open ground (_open_ground),
##    zoom 1.0, yaw 45, mid-walk by keys away from the lens with her drawn out to her side (the keys let go at the press): a press
##    on her drawn body picks her; a press on the
##    ground of the cell she is drawn over but does not stand in picks what is drawn at that point: the ground (a walk there, as before)
##    unless her drawn body stands over it.
## Every frame one row in side101.tsv: the part, frame, time, his drawn place and cell, hers, her side drawn (_side_out; - on main), her
## ride. Nothing of a player's id in a line.
const TAG := "side101"
const START := Vector2i(192, 198)
## The clip's route, "x,y,pause_s".
const ROUTE := [[Vector2i(181, 196), 0.0], [Vector2i(180, 196), 0.0], [Vector2i(179, 196), 0.0], [Vector2i(183, 196), 2.0],
	[Vector2i(212, 198), 1.5], [Vector2i(212, 208), 0.6], [Vector2i(181, 196), 0.0]]
const PASSES := [[1.0, 45.0], [0.4, 45.0], [1.0, 0.0], [0.4, 0.0]]
const RATE := 0.2
const STOP_SECONDS := 5.0  # Past Heel.BESIDE_TICKS (2.5 s, 485 amended (10)): her step to his shoulder and her settling.
const TEMPLE := Vector2i(190, 199)
const BRIDGE := Vector2i(95, 130)
## The presses' open ground: a square of side 2 ROOM + 1, every cell walkable.
const PRESS_GROUND := Vector2i(200, 190)
const ROOM := 5

var _bot: Node
var _file: FileAccess
var _part := "start"
var _frame := 0
var _yaw := NAN
var _zoom := 1.0
var _controls0 := ""


func run(bot: Node) -> void:
	_bot = bot
	_controls0 = Net.controls
	await bot.admin("hour 12")
	await bot.settled()
	await _go(START)
	var her: GridEntity = bot.companion()
	if not bot.expect(her != null, "a companion follows"):
		return
	bot.log_line("%s: at %s, her %s; her side drawn: %s" % [TAG, bot.cell(), her.tile, "yes" if her.get("_side_out") != null else "no (main)"])
	DirAccess.make_dir_recursive_absolute(bot.own_dir())
	_file = FileAccess.open(bot.own_dir().path_join("side101.tsv"), FileAccess.WRITE)
	_file.store_line("part\tframe\tusec\this_x\this_y\this_cell\ther_x\ther_y\ther_cell\tside\tride")
	bot.get_tree().process_frame.connect(_row)
	var only := OS.get_environment("TOUR_ONLY")  # "stop" or "presses": that part alone (--tour-only stop).
	if only == "":
		for p: Array in PASSES:
			await _pass(float(p[0]), float(p[1]))
		await _places()
	if only != "presses":
		await _stop()
	if only != "stop":
		await _presses()
	_part = "end"
	_keys("")
	bot.get_tree().process_frame.disconnect(_row)
	_file.close()
	_hold(NAN, 1.0)
	Net.controls = _controls0
	bot.log_line("%s verdict: server script errors %d" % [TAG, bot.server_lines("SCRIPT ERROR").size()])


## The camera held at [param zoom] and [param yaw] each frame (NaN: let go), as tools/clip.gd's walkreel holds it.
func _hold(yaw: float, zoom: float) -> void:
	_yaw = yaw
	_zoom = zoom
	_apply()


func _apply() -> void:
	var view: Node = _bot.main.get("_client3d")
	if view == null or is_nan(_yaw):
		return
	view.set("yaw", _yaw)
	view.set("_yaw_step", _yaw)
	view.set("_hand_yaw", _yaw)
	view.set("_zoom_to", _zoom)


func _pass(zoom: float, yaw: float) -> void:
	var name := "pass_%s_%d" % [str(zoom).replace(".", ""), int(yaw)]
	_part = name + " set"
	_hold(yaw, zoom)
	await _go(START)
	await _bot.seconds(3.0)
	_part = name
	var t0: int = _bot.now_msec()
	var shots := [0]
	var done := [false]
	_snap_every(name, shots, done)
	for leg: Array in ROUTE:
		if not await _key_walk(leg[0]):
			_bot.log_line("%s %s: leg to %s short, at %s" % [TAG, name, leg[0], _bot.cell()])
		await _bot.seconds(float(leg[1]))
	await _bot.seconds(1.0)
	done[0] = true
	_bot.log_line("%s %s: the route in %.1f s, %d stills" % [TAG, name, (_bot.now_msec() - t0) / 1000.0, shots[0]])


## Walks to [param to] by held keys, each frame the one of the eight ways nearest toward it, at most [param seconds]; the keys let go
## on it. True when there.
func _key_walk(to: Vector2i, seconds := 20.0, stop: Array = [false]) -> bool:
	var t0: int = _bot.now_msec()
	var route: Array[Vector2i] = []
	var was := Vector2i.MAX
	var moved: int = t0
	while (_bot.now_msec() - t0) / 1000.0 < seconds and not stop[0]:
		var at: Vector2i = _bot.cell()
		if at == to:
			break
		if at != was:
			was = at
			moved = _bot.now_msec()
		# His way as a player steers it: the game's own route for a player (World.walk_path), the keys toward its next cell; asked
		# again off it or after a stall (a body come into it).
		var i := route.find(at)
		if route.is_empty() or (i < 0 and route[0] != at + Vector2i(signi(route[0].x - at.x), signi(route[0].y - at.y))) \
				or _bot.now_msec() - moved > 600:
			route = World.walk_path(at, to, _bot.me())
			moved = _bot.now_msec()
			i = route.find(at)
		var next: Vector2i = to if route.is_empty() else route[mini(i + 1, route.size() - 1)]
		var d: Vector2i = next - at
		var keys := _keys_for(Vector2i(signi(d.x), signi(d.y)))
		if String(_bot.main.get("test_keys_held")) != keys:
			_keys(keys)
		await _bot.get_tree().process_frame
	_keys("")
	return _bot.cell() == to


## A still every RATE s named [param name]_NNN.jpg until [param done][0].
func _snap_every(name: String, shots: Array, done: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	while not done[0]:
		_snap("%s_%03d" % [name, shots[0]])
		shots[0] += 1
		await _bot.seconds(RATE)


func _snap(name: String) -> void:
	var image := _bot.get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		image.resize(960, int(960.0 * image.get_height() / image.get_width()))
		image.save_jpg(_bot.own_dir().path_join(name + ".jpg"), 0.85)


func _places() -> void:
	_hold(45.0, 1.0)
	# The gap between Rolf's stall and the temple: east past both (toward the lens), and back.
	await _walk_part("gap", START, [Vector2i(207, 198), START], true)
	# The temple's door: from outside it, in, and out again, each way away from the lens.
	var door := _door_near(TEMPLE)
	if _bot.expect(door != Vector3i.MAX, "the temple has a door near %s" % TEMPLE):
		var cells: Array = Terrain.edge_cells(door)
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[1]
		var inside := a if Vector2(a - TEMPLE).length() <= Vector2(b - TEMPLE).length() else b
		var outside := b if inside == a else a
		var way := outside - inside
		var out_far := _walkable_along(outside, way, 4)
		var in_far := _walkable_along(inside, -way, 3)
		_bot.log_line("%s door: edge %s, outside %s, inside %s; walked %s -> %s -> %s" % [TAG, door, outside, inside, out_far, in_far, out_far])
		var in_yaw := rad_to_deg(Vector2(-way).angle_to(Vector2(-1, 0))) + 45.0  # Looking along -way: yaw 45 looks along -x.
		_hold(in_yaw, 1.0)
		await _walk_part("door_in", out_far, [in_far], true)
		_hold(fposmod(in_yaw + 180.0, 360.0), 1.0)
		await _walk_part("door_out", in_far, [out_far], true, false)
		_hold(45.0, 1.0)
	# The bridge over the river: across and back.
	var west := _walkable_along(BRIDGE, Vector2i.LEFT, 6)
	var east := _walkable_along(BRIDGE, Vector2i.RIGHT, 6)
	_bot.log_line("%s bridge: %s walkable %s, water %s; walked %s -> %s -> %s" % [TAG, BRIDGE, World.is_walkable(BRIDGE), World.is_water(BRIDGE), west, east, west])
	await _walk_part("bridge", west, [east, west], true)


## Moved to [param from] (unless [param move] is false: walked on from where he stands), then walks each of [param to] in turn, by keys
## ([param keys]) or by the bot's clicks, a still every RATE s (<part>_NNN.jpg).
func _walk_part(part: String, from: Vector2i, to: Array, keys: bool, move := true) -> void:
	_part = part + " set"
	if move:
		await _go(from)
	await _bot.seconds(2.5)
	_part = part
	var shots := [0]
	var done := [false]
	_snap_every(part, shots, done)
	for cell: Vector2i in to:
		var got := false
		if keys:
			got = await _key_walk(cell)
		else:
			got = await _bot.walk_to(cell, 0, 25.0)
		if not got:
			_bot.log_line("%s %s: to %s short, at %s" % [TAG, part, cell, _bot.cell()])
		await _bot.seconds(0.8)
	done[0] = true
	_bot.log_line("%s %s: %d stills" % [TAG, part, shots[0]])


func _door_near(at: Vector2i) -> Vector3i:
	var best := Vector3i.MAX
	var best_d := INF
	for door: Door in World.get_doors():
		var d := Vector2(Vector2i(door.key.x, door.key.y) - at).length()
		if d < best_d and d <= 8.0:
			best = door.key
			best_d = d
	return best


## The farthest walkable cell from [param from] along [param way], at most [param most] cells, each one walkable in a row.
func _walkable_along(from: Vector2i, way: Vector2i, most: int) -> Vector2i:
	var at := from
	for i in range(1, most + 1):
		var c := from + way * i
		if not World.is_walkable(c) or World.is_water(c):
			break
		at = c
	return at


## His stop at zoom 0.4, yaw 45, walking west by keys away from the lens, she following between him and it: every frame for
## STOP_SECONDS from the keys' release. On the street's open stretch east of the temple (the gap's): walked east from (184, 198)
## toward the lens, the temple stood between the lens and them at the stop.
func _stop() -> void:
	_hold(45.0, 0.4)
	_part = "stop set"
	var from := START + Vector2i(18, 0)
	await _go(from)
	await _bot.seconds(2.5)
	_part = "stop walk"
	var stop := [false]
	_key_walk(START, 20.0, stop)  # His own route west toward START (a body or post on the street's row is walked round).
	await _bot.seconds(2.0)
	stop[0] = true
	_keys("")
	_part = "stop"
	var n := 0
	var t0: int = _bot.now_msec()
	while (_bot.now_msec() - t0) / 1000.0 < STOP_SECONDS:
		_snap("stop_%03d" % n)
		n += 1
		await _bot.get_tree().process_frame
	_bot.log_line("%s stop: %d frames over %.2f s from the keys' release, at %s" % [TAG, n, (_bot.now_msec() - t0) / 1000.0, _bot.cell()])


func _out() -> bool:
	var her: GridEntity = _bot.companion()
	if her == null:
		return false
	var side: Variant = her.get("_side_out")
	return her.get("_ride") != null and float(her.get("_ride")) >= 0.99 and (side == null or float(side) >= 0.55)


## Presses mid-walk with her drawn out to her side (on main: whenever she rides), on open ground, walking away from the lens.
func _presses() -> void:
	_hold(45.0, 1.0)
	Net.test_click_log = true
	# Pinned, so today and the take start the presses in one place (the coordinator, 12-21): today's own find.
	var ground := PRESS_GROUND
	if not _open_at(ground):
		ground = _open_ground()
	_bot.log_line("%s presses: open ground about %s%s" % [TAG, ground, "" if ground == PRESS_GROUND else " (the pinned one held a body)"])
	_part = "press set"
	await _go(ground + Vector2i(ROOM, 0))
	await _bot.seconds(2.5)
	_part = "press walk"
	var stop := [false]
	_key_walk(ground + Vector2i(-ROOM, 0), 20.0, stop)
	var ok: bool = await _bot.until(_out, 6.0)
	var her: GridEntity = _bot.companion()
	_bot.expect(ok, "she rides out to her side mid-walk", "side %s, ride %s" % [her.get("_side_out"), her.get("_ride")])
	var point: Vector2 = _bot.body_point(her)
	_lens_row("press her", her.tile)
	var picked: GridEntity = _bot.picked_at(point)
	_bot.expect(picked == her, "a press on her drawn body picks her", "at %s on the screen it picks %s" % [point, picked.name if picked != null else "the ground"])
	_part = "press her"
	_bot.log_line("%s press on her: drawn %s, her cell %s, side %s, the press at %s" % [TAG, Iso.local_to_grid(her.position), her.tile, her.get("_side_out"), point])
	stop[0] = true
	_keys("")
	await _bot.click_body(her)
	await _bot.seconds(1.5)
	# The ground of the cell she is drawn over but does not stand in.
	_part = "press cell walk"
	await _go(ground + Vector2i(ROOM, 0))
	await _bot.seconds(2.5)
	stop = [false]
	_key_walk(ground + Vector2i(-ROOM, 0), 20.0, stop)
	await _bot.until(_out, 6.0)
	stop[0] = true
	_keys("")
	her = _bot.companion()
	var drawn := Iso.local_to_grid(her.position)
	var over := Vector2i(roundi(drawn.x), roundi(drawn.y))
	if over == her.tile:
		_bot.log_line("%s press cell: she is drawn over her own cell %s (no cell beside to press)" % [TAG, over])
	else:
		var at: Vector2 = _bot.screen_point(over)
		_lens_row("press cell", over)
		var at_ground: GridEntity = _bot.picked_at(at)
		_bot.log_line("%s press cell: she stands in %s, drawn at %s over %s; that cell's ground point %s picks %s; nobody stands in it: %s"
				% [TAG, her.tile, drawn, over, at, at_ground.name if at_ground != null else "the ground", World.get_entity_at(over) == null])
		_part = "press cell"
		var was: Vector2i = _bot.cell()
		await _bot.click(over)
		if at_ground == null:
			var got: bool = await _bot.until(func() -> bool: return _bot.cell() == over, 5.0)
			_bot.expect(got, "a press on that cell's ground walks there, as before (from %s, now %s)" % [was, _bot.cell()])
		else:
			_bot.expect(at_ground == her, "her drawn body over that cell's ground point takes the press, as any drawn body does (935 amended (9))")
	await _bot.seconds(1.5)
	Net.test_click_log = false


## At each press (the coordinator's rows, 12-21): the lens's place (cells, and its height), his and hers drawn and the
## cell aimed at's ground point; for each, in front of the lens or behind it, and its raw screen point beside the
## visible rect (body_point and screen_point give NaN for either).
func _lens_row(what: String, aimed: Vector2i) -> void:
	var view: Node3D = _bot.main.get("_client3d") as Node3D
	var camera: Camera3D = view.get("_camera") if view != null else null
	var her: GridEntity = _bot.companion()
	if camera == null or her == null:
		_bot.log_line("%s lens %s: no camera or no her" % [TAG, what])
		return
	var puppets: Dictionary = view.get("_puppets")
	var rect := view.get_viewport().get_visible_rect()
	var row := "%s lens %s: lens at %s height %.2f, facing %s; rect %s" % [TAG, what, _grid3(view, camera.global_position),
			camera.global_position.y, Vector2(-camera.global_transform.basis.z.x, -camera.global_transform.basis.z.z).normalized(), rect.size]
	var points := {}
	var me: GridEntity = _bot.me()
	for who: GridEntity in [me, her]:
		var puppet: Node3D = puppets.get(who.get_instance_id()) as Node3D if who != null else null
		if puppet != null:
			points["him" if who == me else "her"] = puppet.global_position + Vector3.UP * float(puppet.get_meta("pick_height", 1.0)) * 0.5
	points["aimed %s" % aimed] = view.to_global(view.call("_tile_position", aimed))
	for name: String in points:
		var at: Vector3 = points[name]
		var behind := camera.is_position_behind(at)
		var raw := camera.unproject_position(at)
		row += "; %s at %s, %.2f from the lens, %s, screen %s%s" % [name, _grid3(view, at), camera.global_position.distance_to(at),
				"BEHIND the lens" if behind else "in front", raw, "" if rect.has_point(raw) else " OFF the rect"]
	_bot.log_line(row)


## A global place in the 3D view as grid cells (the view's local x and z are the grid's).
func _grid3(view: Node3D, at: Vector3) -> Vector2:
	var local := view.to_local(at)
	return Vector2(snappedf(local.x, 0.01), snappedf(local.z, 0.01))


## Whether the square of side 2 ROOM + 1 about [param c] is all floor with nobody in it.
func _open_at(c: Vector2i) -> bool:
	var floor := {}
	for cell: Vector2i in World.floor_cells():
		floor[cell] = true
	for y in range(-ROOM, ROOM + 1):
		for x in range(-ROOM, ROOM + 1):
			if not floor.has(c + Vector2i(x, y)) or World.get_entity_at(c + Vector2i(x, y)) != null:
				return false
	return true


## The middle of the walkable square of side 2 ROOM + 1 nearest START with nobody in it, by the client's own floor (follow101's).
func _open_ground() -> Vector2i:
	var floor := {}
	for c: Vector2i in World.floor_cells():
		floor[c] = true
	var best := START
	var best_d := INF
	for c: Vector2i in floor:
		var d := Vector2(c - START).length()
		if d >= best_d or d > 60.0:
			continue
		var ok := true
		for y in range(-ROOM, ROOM + 1):
			for x in range(-ROOM, ROOM + 1):
				var cell := c + Vector2i(x, y)
				if not floor.has(cell) or World.get_entity_at(cell) != null:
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


func _go(at: Vector2i) -> void:
	_keys("")
	await _bot.admin("move Tourbot %d %d wilds" % [at.x, at.y])
	await _bot.until(func() -> bool: return _bot.cell() == at, 10.0)
	await _bot.seconds(2.0)


func _place(who: GridEntity) -> String:
	if who == null or not is_instance_valid(who):
		return "-\t-\t-"
	var own: Variant = who.get("free_view")
	var at: Vector2 = own.shown(who) if own is Main.FreeNet.Own else Iso.local_to_grid(who.position)
	return "%.4f\t%.4f\t%d,%d" % [at.x, at.y, who.tile.x, who.tile.y]


func _row() -> void:
	_apply()
	if _file == null:
		return
	_frame += 1
	var her: GridEntity = _bot.companion()
	var side: Variant = her.get("_side_out") if her != null else null
	var ride: Variant = her.get("_ride") if her != null else null
	_file.store_line("%s\t%d\t%d\t%s\t%s\t%s\t%s" % [_part, _frame, Time.get_ticks_usec(), _place(_bot.me()), _place(her),
		"%.3f" % float(side) if side != null else "-", "%.3f" % float(ride) if ride != null else "-"])
