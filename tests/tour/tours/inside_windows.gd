extends "res://tests/tour/tours/inside_ground.gd"
## The insides' windows by day (TASK 46; Jeff's report of 11-15, "the inside reminds me a of a dungeon, no natural
## light"): which of an inside's windows draw their shutters shut. Client3D._dress_window rolls each window's leaves by
## its wall edge (_roll(cell, 50 + side) at or over SHUTTERS_OPEN shut; a leaf with no room to swing, _leaf_room, shut
## too), inside as out. A joined client on a local server, the local test player standing in the place, on each inside
## there is: the Mughouse's ground floor, upstairs and attic, and the smithy; at 12:00 with the lantern out and at 21:00
## with it lit (as a player arrives at night), the same stills at each hour (_h12, _h21).
##
## On each floor, before any still, one WINDOWS line and a WINDOW line a window (Client3D._inside_windows, its edge
## keys): the edge, its floor cell, the roll and whether the roll shuts it, each leaf's turn (degrees; open past 45, as
## window_open_share reads them) and whether it has room, its open share (0, 0.5 or 1), and the piece's distance from
## the edge's middle (the piece is found by its pane, Client3D._inside_panes). Then at each window, standing on its floor
## cell (the console's move, the nearest walkable cell if that one is not): the low view at its nearest zoom (0.4) at
## yaw 0 and yaw 180 (_y0, _y180: one of the two faces the window's wall from inside), and the inside view (_inside, W
## pressed, 671), each still's line as inside_day's and a WINDOW AT line: the window's floor cell and the cell outside
## it on the screen (bot.screen_point, "-" off it). The attic has no windows (its spec's list is empty): logged, no still.
## Headless (no Client3D) nothing is read: the floors are visited and logged.
##
## Section "after" (TOUR_ONLY or remote_shot.sh's --tour-only; 946 amended (6), run on main and on the build): the
## near-wall stands AFTER_STANDS and inside_ground's four rooms by the hour (_after).

const WTAG := "INSIDE_WINDOWS"
## [floor tag, level, a cell to arrive on].
const INSIDES := [
	["ground", "umbrage_tavern", Vector2i(6, 8)],
	["up", "umbrage_tavern_up", Vector2i(8, 7)],
	["attic", "umbrage_tavern_attic", Vector2i(16, 2)],
	["smithy", "umbrage_smithy", Vector2i(3, 7)],
]
## Noon with the lantern out; 21:00 with it lit, as a player arrives at night.
const HOURS_SEEN := [12, 21]


## The after-run's stands (section "after"): [floor tag, level, stand, cell, the window it looks at].
const AFTER_STANDS := [
	["ground", "umbrage_tavern", "north3", Vector2i(11, 3), Vector3i(11, -1, 1)],
	["ground", "umbrage_tavern", "west3", Vector2i(3, 1), Vector3i(-1, 1, 0)],
	["ground", "umbrage_tavern", "keeper", Vector2i(14, 8), Vector3i(17, 9, 0)],
	["up", "umbrage_tavern_up", "north3", Vector2i(11, 3), Vector3i(11, -1, 1)],
	["up", "umbrage_tavern_up", "west3", Vector2i(3, 1), Vector3i(-1, 1, 0)],
]


func run(bot: Node) -> void:
	Client3D.inside_floor_knob.clear()
	Client3D.inside_day_knob.clear()
	var only := OS.get_environment("TOUR_ONLY")
	if only != "" and not bot.expect(only == "after", "a section this tour has (after)", only):
		return
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s section \"%s\"; a 3D view: %s%s; no knob (each level.json's own)" % [WTAG, only, view != null, "" if view != null else " (headless: floors visited and logged, nothing read)"])
	bot.log_line("%s console: %s" % [WTAG, await bot.admin("day_minutes 100000")])
	bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour 12")])
	if only == "after":
		await _after(bot)
		return
	for inside: Array in INSIDES:
		var level: String = inside[1]
		var arrive: Vector2i = inside[2]
		bot.log_line("%s to %s (%s) by the console: %s" % [WTAG, inside[0], level, await bot.admin("move Tourbot %d %d %s" % [arrive.x, arrive.y, level])])
		await bot.until(func() -> bool: return bot.zone() == level, 20.0)
		await bot.settled()
		if not bot.expect(bot.zone() == level, "%s on %s (%s)" % [WTAG, inside[0], level], "me %s in %s" % [bot.cell(), bot.zone()]):
			continue
		await bot.seconds(2.0)
		view = bot.main.get("_client3d")
		if view == null:
			continue
		var windows := _windows(bot, view, inside[0])
		for hour: int in HOURS_SEEN:
			bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour %d" % hour)])
			await bot.seconds(2.0)
			await _lantern(bot, hour != 12)
			for w: Dictionary in windows:
				var key: Vector3i = w["key"]
				var cell: Vector2i = w["inner"]
				bot.log_line("%s %s: to the window %s's floor cell %s: %s" % [WTAG, inside[0], key, cell, await bot.admin("move Tourbot %d %d %s" % [cell.x, cell.y, level])])
				await bot.until(func() -> bool: return bot.cell() == cell, 5.0)
				await bot.settled()
				var base := "win_%s_%d_%d_%s_h%d" % [inside[0], key.x, key.y, "e" if key.z == Terrain.EAST else "s", hour]
				await _zoom(bot, _low_nearest(view))
				for yaw: float in [0.0, 180.0]:
					var name := "%s_y%d" % [base, int(yaw)]
					await _still(bot, name, yaw)
					_window_at(bot, name, w)
				await _overhead(bot, true)
				await _still(bot, base + "_inside", NAN)
				_window_at(bot, base + "_inside", w)
				await _overhead(bot, false)
		bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour 12")])
	bot.log_line("%s done: server script errors %d" % [WTAG, bot.server_lines("SCRIPT ERROR").size()])


## The after-run (946 amended (6), the coordinator's terms 2 and 3): at noon, the lantern out, each AFTER_STANDS stand
## (the console's move) in the low view at its nearest zoom, yaw 0 and yaw 180 (one of the two sees the window's wall
## from outside, a near wall), after the floor's WINDOWS lines; then inside_ground's four rooms at 12:00, 18:00 and
## 21:00 (its stills and CELLS lines, the level's own day floor), for the floor means beside main's.
func _after(bot: Node) -> void:
	var logged := {}
	await _lantern(bot, false)
	for stand: Array in AFTER_STANDS:
		var level: String = stand[1]
		var cell: Vector2i = stand[3]
		bot.log_line("%s %s: to %s %s: %s" % [WTAG, stand[0], stand[2], cell, await bot.admin("move Tourbot %d %d %s" % [cell.x, cell.y, level])])
		await bot.until(func() -> bool: return bot.zone() == level and bot.cell() == cell, 20.0)
		await bot.settled()
		if not bot.expect(bot.zone() == level, "%s on %s (%s)" % [WTAG, stand[0], level], "me %s in %s" % [bot.cell(), bot.zone()]):
			continue
		await bot.seconds(2.0)
		var view: Node = bot.main.get("_client3d")
		if view == null:
			continue
		if not logged.has(level):
			logged[level] = _windows(bot, view, stand[0])
		var sides := Terrain.edge_cells(stand[4])
		var w := {"key": stand[4], "inner": sides[0], "outer": sides[1], "shut_by_roll": false, "open": "? (not an inside window)"}
		for each: Dictionary in logged[level]:
			if each["key"] == stand[4]:
				w = each
		await _zoom(bot, _low_nearest(view))
		for yaw: float in [0.0, 180.0]:
			var name := "after_%s_%s_y%d" % [stand[0], stand[2], int(yaw)]
			await _still(bot, name, yaw)
			_window_at(bot, name, w)
	bot.log_line("%s to the four rooms: %s" % [WTAG, await bot.admin("move Tourbot %d %d %s" % [MUG_DOOR.x, MUG_DOOR.y, GROUND])])
	await bot.until(func() -> bool: return bot.zone() == GROUND, 20.0)
	await bot.settled()
	for hour: int in HOURS:
		bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour %d" % hour)])
		await bot.seconds(2.0)
		for stand: Array in STANDS:
			await _to_stand(bot, GROUND, stand[0], stand[1])
			bot.expect(bot.cell() == stand[1], "%s at the %s stand %s" % [GTAG, stand[0], stand[1]], "me %s" % [bot.cell()])
			await _ground_stills(bot, stand[0], hour)
	bot.log_line("%s done: server script errors %d" % [WTAG, bot.server_lines("SCRIPT ERROR").size()])


## This floor's windows as drawn, logged: [{key, inner, outer, shut_by_roll, open}], sorted by edge.
func _windows(bot: Node, view: Node, ftag: String) -> Array[Dictionary]:
	var keys: Array[Vector3i] = []
	keys.assign((view.get("_inside_windows") as Dictionary).keys())
	keys.sort()
	var terrain: Dictionary = view.get("_terrain")
	var floor: Dictionary = {}
	for c: Vector2i in terrain.get("floor", []):
		floor[c] = true
	# Each pane's window piece and where it stands (x, z).
	var pieces: Array[Node3D] = []
	for pane: MeshInstance3D in view.get("_inside_panes"):
		var at: Node = pane
		while at != null and not String(at.name).begins_with("Piece_"):
			at = at.get_parent()
		if at is Node3D and is_instance_valid(at):
			pieces.append(at as Node3D)
	bot.log_line("%s WINDOWS %s: %s %d (%s), %d panes; SHUTTERS_OPEN %s" % [WTAG, ftag, terrain.get("level", ""), keys.size(),
			"marked" if bool(terrain.get("windows_marked", false)) else "by rule", pieces.size(),
			(view.get_script() as Script).get_script_constant_map().get("SHUTTERS_OPEN", "?")])
	var out: Array[Dictionary] = []
	for key in keys:
		var sides := Terrain.edge_cells(key)
		var inner: Vector2i = sides[0] if floor.has(sides[0]) else sides[1]
		var outer: Vector2i = sides[1] if inner == sides[0] else sides[0]
		var middle := (Vector2(sides[0]) + Vector2(sides[1])) * 0.5
		var piece: Node3D = null
		var gap := INF
		for p in pieces:
			var d := Vector2(p.global_position.x, p.global_position.z).distance_to(middle)
			if d < gap:
				gap = d
				piece = p
		var roll := Client3D._roll(Vector2i(key.x, key.y), 50 + key.z)
		var shut_by_roll := roll >= float((view.get_script() as Script).get_script_constant_map().get("SHUTTERS_OPEN", 0.66))
		var leaves: Array[String] = []
		var open := 0
		var count := 0
		for leaf_name: String in ["shutter_a", "shutter_b"]:
			var leaf := piece.find_child(leaf_name, true, false) as Node3D if piece != null and gap < 0.75 else null
			if leaf == null:
				leaves.append("%s none" % leaf_name)
				continue
			count += 1
			if absf(leaf.rotation_degrees.y) > 45.0:
				open += 1
			leaves.append("%s %.1f" % [leaf_name, leaf.rotation_degrees.y])
		var room := "room -1 %s, +1 %s" % [view.call("_leaf_room", key, -1), view.call("_leaf_room", key, 1)]
		var share := "-" if count == 0 else "%.2f" % (float(open) / count)
		bot.log_line("%s WINDOW %s %s: floor cell %s, outside %s, the %s wall; roll %.4f (%s); %s; %s; open share %s; %s" % [
			WTAG, ftag, key, inner, outer, _wall_side(key, inner), roll, "SHUT by the roll" if shut_by_roll else "open by the roll",
			", ".join(leaves), room, share, "piece %.2f from the edge's middle" % gap if piece != null else "NO PIECE found"])
		out.append({"key": key, "inner": inner, "outer": outer, "shut_by_roll": shut_by_roll, "open": share})
	return out


## Which wall of its floor cell [param key] is (north, south, east or west).
func _wall_side(key: Vector3i, inner: Vector2i) -> String:
	var sides := Terrain.edge_cells(key)
	var outer: Vector2i = sides[1] if inner == sides[0] else sides[0]
	var d := outer - inner
	return "east" if d.x > 0 else "west" if d.x < 0 else "south" if d.y > 0 else "north"


## Where the window of [param w] stands in still [param name]: its floor cell and the cell outside on the screen.
func _window_at(bot: Node, name: String, w: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var parts: Array[String] = []
	for c: Vector2i in [w["inner"], w["outer"]]:
		var at: Vector2 = bot.screen_point(c)
		parts.append("%s=%s" % [c, "-" if is_nan(at.x) else "%d,%d" % [roundi(at.x), roundi(at.y)]])
	var size: Vector2 = bot.get_viewport().get_visible_rect().size
	bot.log_line("%s WINDOW AT %s: the window %s (%s by the roll, open share %s), me %s, viewport %dx%d; %s" % [
		WTAG, name, w["key"], "shut" if w["shut_by_roll"] else "open", w["open"], bot.cell(), int(size.x), int(size.y), " ".join(parts)])
