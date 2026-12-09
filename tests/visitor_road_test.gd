extends Node
## Visitors come and go by a road (711 amended (3); maps' Mughouse landing, 11-15: Edda, a traveller going on,
## stood half an hour north of the temple's pews). Main._town_edge took the nearest way out of the area of any
## kind, and from Umbrage's store that was the crypt's stair in the temple: every visitor going on walked into
## the temple, and every one come was made there. Now only an open way to an outdoor level (Main.road_way).
## Umbrage, a player in the square: the way picked, a traveller come (made at it), and two going on from the
## square, one with a player walking beside her and one with the player left in the square; how and where each
## leaves the world, never standing.
## 711 amended (5) (the coordinator's read of playtest's pedlar711 on v0.1.244): the walk out went west from the
## square over the grass and then one diagonal over the meadow to the way, through the burrow cell of maps' first
## den; now in and out keep to the road (Resident.via, Main._road_to_way): every cell of a walk from where it
## first meets the road to where it leaves it lies within a cell of a road cell (or of the walk in, going out),
## and no cell of either lies within Resident.SIGHT_RANGE + 3 of a den's burrow (maps-dens' two, by cell).

const TOWN := "wilds/store"
const STAIR := Vector2i(199, 199)
const MINUTE := 37
## The most game minutes a body going on may stand on one cell.
const STAND_MOST := 3
## Ticks a going-on walk is read for at most (its time is VISITOR_WALK_OUT_SECONDS).
const WATCH_TICKS := 3000
## The burrow cells of maps' two dens in the wilds (package "a first fight", maps-dens), and how near a walk may come.
const DENS: Array[Vector2i] = [Vector2i(156, 216), Vector2i(121, 196)]
const DEN_CLEAR := Resident.SIGHT_RANGE + 3
## Ticks a walk in is read for.
const WALK_IN_TICKS := 1200

var _main: Node
var _failed := 0
var _player: Player = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	World.set_process(false)
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(17984)
	Net.companions = false
	Net.map_name = "wilds"
	Net.lawspeaker = "off"
	Net.state_path = ports.scratch_path("visitor_road_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			_player = entity
	var place: Dictionary = World.holdings.place(TOWN)
	var store: Vector2i = place.get("cell", Vector2i.ZERO)
	var square_at := _main._nearest_free(store + Vector2i(0, 3)) as Vector2i
	World._relocate(_player, square_at)
	DayNight.set_hour(10.0)
	for s in Main.RESIDENT_SYNC_TICKS * 3:
		World.step()
	print("== visitors come and go by a road (711 amended (3)) ==")
	var edge: Vector2i = _main._town_edge(place)
	var ways: Array[Dictionary] = _main._world_map.ways_from("wilds")
	var picked: Array = ways.filter(func(way: Dictionary) -> bool: return str(way["kind"]) == "link" and way["at"] == edge)
	var stair: Array = ways.filter(func(way: Dictionary) -> bool: return way["at"] == STAIR)
	_check(not stair.is_empty() and not Main.road_way(stair[0]), "the crypt's stair %s is a way out of the wilds (to %s) and no road" % [
		STAIR, str(stair[0]["to"]) if not stair.is_empty() else "none"])
	_check(edge != STAIR and not picked.is_empty() and Main.road_way(picked[0]),
		"Umbrage's road out: the way at %s to %s, %d cells from the store %s, %d from the town's nearest building" % [
			edge, str(picked[0]["to"]) if not picked.is_empty() else "?", World.distance(edge, store), store, _from_buildings(edge)])
	var ground: Array = []
	for dy in range(-2, 3):
		var row := ""
		for dx in range(-2, 3):
			var c := edge + Vector2i(dx, dy)
			row += "L" if World.is_link_cell(c) else ("." if World.is_free(c) else ("w" if World.is_walkable(c) else "#"))
		ground.append(row)
	print("  the ground about the way (L link, . free, w walkable not free, # shut): %s" % " / ".join(ground))
	# One come: walks in from the road (Main's enter_at, the body made there).
	var draw := RandomNumberGenerator.new()
	draw.seed = 711
	World.towns._visitor_comes(TOWN, "traveller", draw)
	var come: Dictionary = (World.towns.visitors(TOWN) as Array).back()
	var come_key := Offers.VISITOR + str(come["id"])
	var wanted: Array = _main._visitors_wanted(_main._world_map.areas.get("wilds", {}), TOWN, place).filter(
		func(each: Dictionary) -> bool: return each["key"] == come_key)
	_check(not wanted.is_empty() and wanted[0].get("enter_at") == edge,
		"a visitor come walks in from the road: enter_at %s (the way %s)" % [wanted[0].get("enter_at") if not wanted.is_empty() else "none", edge])
	var made: Resident = null
	var made_at := Vector2i(-1, -1)
	var walk_in: Array[Vector2i] = []
	for s in WALK_IN_TICKS:
		World.step()
		if made == null:
			made = _main._resident_body(come_key)
			if made != null:
				made_at = made.tile
		if made != null and is_instance_valid(made) and (walk_in.is_empty() or walk_in.back() != made.tile):
			walk_in.append(made.tile)
		if s % 600 == 0:
			await get_tree().process_frame
	_check(made != null and World.distance(made_at, edge) <= 2 and not _in_temple(made_at),
		"%s is made at the road (%s, the way %s), not in the temple" % [str(come["name"]), made_at, edge])
	# The road found only in the town's own zone (711 amended (5)): with another current, [] and nothing kept.
	_main._visitor_roads.erase(TOWN)
	var was_zone := World.enter(Zone.new())
	var elsewhere: Array[Vector2i] = _main._road_to_way(TOWN)
	World.enter(was_zone)
	_check(elsewhere.is_empty() and not _main._visitor_roads.has(TOWN), "another zone ticking: no road found for Umbrage, none kept")
	var road: Array[Vector2i] = _main._road_to_way(TOWN)
	_check(road.size() >= 2 and World.distance(road.back(), edge) <= Main.ROAD_REACH,
		"Umbrage's road out found: %d cells along it, %s to %s (the way %s)" % [road.size(), road.front() if not road.is_empty() else "-",
			road.back() if not road.is_empty() else "-", edge])
	print("  %s's walk in: %d cells, %s ... %s" % [str(come["name"]), walk_in.size(), walk_in.slice(0, 6), walk_in.slice(-4)])
	walk_in = _road_part(walk_in, road, true)
	var off_in := _off_road(walk_in, [])
	_check(walk_in.size() > 20 and off_in.is_empty(), "the walk in keeps to the road from the way to the square (%d cells off it: %s)" % [off_in.size(), off_in.slice(0, 8)])
	_check(_near_den(walk_in).is_empty(), "the walk in passes no den within %d cells (%s)" % [DEN_CLEAR, _near_den(walk_in).slice(0, 6)])
	# Two going on from the square: a player beside one, the player in the square for the other.
	var walk_out: Array[Vector2i] = await _going(come, true, square_at, edge)
	print("  %s's walk out: %d cells, %s ... %s" % [str(come["name"]), walk_out.size(), walk_out.slice(0, 6), walk_out.slice(-4)])
	walk_out = _road_part(walk_out, road, false)
	var off_out := _off_road(walk_out, walk_in)
	_check(walk_out.size() > 20 and off_out.is_empty(),
		"the walk out keeps to the road it came in by, the square to the way (%d cells off it: %s)" % [off_out.size(), off_out.slice(0, 8)])
	_check(_near_den(walk_out).is_empty(), "the walk out passes no den within %d cells (%s)" % [DEN_CLEAR, _near_den(walk_out).slice(0, 6)])
	World.towns._visitor_comes(TOWN, "traveller", draw)
	var second: Dictionary = (World.towns.visitors(TOWN) as Array).back()
	for s in Main.RESIDENT_SYNC_TICKS * 3:
		World.step()
	World._relocate(_player, square_at)
	var walk_second: Array[Vector2i] = await _going(second, false, square_at, edge, true)
	walk_second = _road_part(walk_second, _main._road_to_way(TOWN), false)
	var off_second := _off_road(walk_second, walk_in)
	_check(off_second.is_empty() and _near_den(walk_second).is_empty(),
		"%s's walk out, the player in the square: on the road (%d off: %s), no den near" % [str(second["name"]), off_second.size(), off_second.slice(0, 8)])
	# Every kind (the coordinator's widened term, 12-09: maps' two-day probe saw the inn's trader and traveller cross
	# den 1's burrow too): one of each comes and goes on, the player in the square; each walk on the road, no den near.
	var kinds: Array = (World.towns.rules.get("visitors", {}).get("kinds", {}) as Dictionary).keys()
	kinds.sort()
	for kind: String in kinds:
		World._relocate(_player, square_at)
		World.towns._visitor_comes(TOWN, kind, draw)
		var each: Dictionary = (World.towns.visitors(TOWN) as Array).back()
		var each_key := Offers.VISITOR + str(each["id"])
		var walked: Array[Vector2i] = []
		for s in WALK_IN_TICKS:
			World.step()
			var body := _main._resident_body(each_key) as Resident
			if body != null and is_instance_valid(body) and (walked.is_empty() or walked.back() != body.tile):
				walked.append(body.tile)
			if s % 600 == 0:
				await get_tree().process_frame
		var came_in := _road_part(walked, road, true)
		var went := await _going(each, false, square_at, edge)
		var went_out := _road_part(went, road, false)
		var off := _off_road(came_in, []) + _off_road(went_out, came_in)
		var dens := _near_den(walked) + _near_den(went)
		_check(walked.size() > 20 and went.size() > 20 and off.is_empty() and dens.is_empty(),
			"a %s (%s) walks in and out by the road: %d and %d cells, %d off it (%s), %d within %d of a den (%s)" % [kind, each["name"],
				walked.size(), went.size(), off.size(), off.slice(0, 6), dens.size(), DEN_CLEAR, dens.slice(0, 6)])
	await _struck_on_road(draw, square_at, edge)
	await _far_dead_cell(draw, square_at, edge)
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	Net.state_path = ""
	get_tree().quit(0 if _failed == 0 else 1)


## [param entry] goes on from the square: walked till its body is gone, the player beside it each game
## minute when [param beside], else left at [param square_at]. Where it was last, how long it stood at most.
func _going(entry: Dictionary, beside: bool, square_at: Vector2i, edge: Vector2i, other_zone := false) -> Array[Vector2i]:
	var key := Offers.VISITOR + str(entry["id"])
	var body := _main._resident_body(key) as Resident
	var cells: Array[Vector2i] = []
	if body == null:
		_check(false, "%s has a body in the square before going on" % entry["name"])
		return cells
	World._relocate(body, _main._nearest_free(square_at + Vector2i(2, 0)))
	(World.towns._town(TOWN)["visitors"] as Array).erase(entry)
	if other_zone:
		# Gone on in the towns' turn with another zone current (World.step's enter(was), 711 amended (5)): no body
		# found there, so its walk out waits for the town's zone.
		var was := World.enter(Zone.new())
		_main._on_visitor_left(TOWN, str(entry["id"]))
		World.enter(was)
		_check(_main._visitors_going.has(key) and not _main._visitors_leaving.has(key),
			"%s gone on with another zone current: the walk out waits for the town's zone" % entry["name"])
	else:
		_main._on_visitor_left(TOWN, str(entry["id"]))
	var from := World.tick
	var last := body.tile
	var stood_since := World.tick
	var stood_most := 0
	var moved_at := World.tick
	var behind := body.tile
	while World.tick - from < WATCH_TICKS:
		World.step()
		if body == null or not is_instance_valid(body) or not body.spawned or _main._resident_body(key) == null:
			break
		if body.tile != last:
			cells.append(body.tile)
			stood_most = maxi(stood_most, (World.tick - stood_since) / MINUTE)
			behind = last
			last = body.tile
			stood_since = World.tick
			moved_at = World.tick
		if beside and (World.tick - from) % MINUTE == 0 and World.distance(_player.tile, body.tile) > 2:
			World._relocate(_player, _main._nearest_free(behind))
		if (World.tick - from) % 2250 == 0:
			await get_tree().process_frame
	stood_most = maxi(stood_most, (World.tick - stood_since) / MINUTE)
	var ticks := World.tick - from
	var at_way := World.distance(last, edge) <= 1
	var walking := World.tick - moved_at <= 2 * MINUTE
	print("  %s going on (%s): gone after %d ticks (%.1f game minutes; her time %d ticks) at %s, %d cells from the way %s, %d from the town's nearest building, %d from the player; %s; stood at most %d game minutes" % [
		entry["name"], "a player beside her" if beside else "the player in the square", ticks, float(ticks) / MINUTE,
		Main.VISITOR_WALK_OUT_SECONDS * World.TICK_RATE, last, World.distance(last, edge), edge, _from_buildings(last),
		World.distance(last, _player.tile), "at the way" if at_way else ("walking" if walking else "standing"), stood_most])
	_check(ticks < WATCH_TICKS, "%s is gone within %d ticks (%d)" % [entry["name"], WATCH_TICKS, ticks])
	_check(at_way or (walking and not _in_temple(last) and _from_buildings(last) > 0),
		"%s leaves the world at the way, or walking on the road out of town, never standing or in the temple (%s)" % [entry["name"], last])
	_check(stood_most <= STAND_MOST, "%s never stands over %d game minutes going on (%d)" % [entry["name"], STAND_MOST, stood_most])
	if beside:
		_check(at_way, "with a player beside her %s walks out at the way %s (last %s)" % [entry["name"], edge, last])
	return cells


## Of [param walk], the part between the way and the road's end at the square ([param road]'s first cell, the
## square's paving no road): up to where it first comes within 2 of it walking in ([param coming]), from there
## on going out.
func _road_part(walk: Array[Vector2i], road: Array[Vector2i], coming: bool) -> Array[Vector2i]:
	if road.is_empty():
		return walk
	for i in walk.size():
		if World.distance(walk[i], road.front()) <= 2:
			return walk.slice(0, i + 1) if coming else walk.slice(i)
	return walk


## Of [param walk], the cells from where it first comes within a cell of a road cell to where it last is,
## that lie farther than a cell from every road cell and from every cell of [param also].
func _off_road(walk: Array[Vector2i], also: Array[Vector2i]) -> Array[Vector2i]:
	var roads: Dictionary = _main._zone_road_cells()
	var near := func(cell: Vector2i) -> bool:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if roads.has(cell + Vector2i(dx, dy)) or also.has(cell + Vector2i(dx, dy)):
					return true
		return false
	var first := -1
	var final := -1
	for i in walk.size():
		if near.call(walk[i]):
			if first == -1:
				first = i
			final = i
	var off: Array[Vector2i] = []
	for i in range(maxi(first, 0), final + 1):
		if not near.call(walk[i]):
			off.append(walk[i])
	return off


## The cells of [param walk] within DEN_CLEAR of a den's burrow.
func _near_den(walk: Array[Vector2i]) -> Array[Vector2i]:
	return walk.filter(func(cell: Vector2i) -> bool:
		return DENS.any(func(den: Vector2i) -> bool: return World.distance(cell, den) <= DEN_CLEAR))


## Cells from [param cell] to the nearest building of the town (its rect), 0 inside one.
func _from_buildings(cell: Vector2i) -> int:
	var best := 1 << 20
	for building: Dictionary in _main._world_map.areas.get("wilds", {}).get("buildings", []):
		if str(building.get("town", "")) != "store":
			continue
		var rect: Rect2i = building["rect"]
		var near := Vector2i(clampi(cell.x, rect.position.x, rect.end.x - 1), clampi(cell.y, rect.position.y, rect.end.y - 1))
		best = mini(best, World.distance(cell, near))
	return best


func _in_temple(cell: Vector2i) -> bool:
	for building: Dictionary in _main._world_map.areas.get("wilds", {}).get("buildings", []):
		if str(building.get("use", "")) == "temple" and (building["rect"] as Rect2i).has_point(cell):
			return true
	return false


func _check(ok: bool, label: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + label)
	if not ok:
		_failed += 1


## A visitor walking out on the road, struck (as raiders in sight make it hide, 853 amended (14)): its road is let
## go whole and it takes the goal one with no road takes (its hiding place), as before 711 amended (5).
func _struck_on_road(draw: RandomNumberGenerator, square_at: Vector2i, edge: Vector2i) -> void:
	World._relocate(_player, square_at)
	World.towns._visitor_comes(TOWN, "traveller", draw)
	var entry: Dictionary = (World.towns.visitors(TOWN) as Array).back()
	var key := Offers.VISITOR + str(entry["id"])
	for s in Main.RESIDENT_SYNC_TICKS * 3:
		World.step()
	var body := _main._resident_body(key) as Resident
	if body == null:
		_check(false, "a traveller to strike has a body")
		return
	World._relocate(body, _main._nearest_free(square_at + Vector2i(2, 0)))
	(World.towns._town(TOWN)["visitors"] as Array).erase(entry)
	_main._on_visitor_left(TOWN, str(entry["id"]))
	var on_road := false
	for s in 600:
		World.step()
		if World.distance(_player.tile, body.tile) > 3:
			World._relocate(_player, _main._nearest_free(body.tile + Vector2i(1, 1)))
		if body.via.size() >= 2 and _main._zone_road_cells().has(body.tile):
			on_road = true
			break
	var had := body.via.size()
	body.hurt_tick = World.tick
	for s in 3:
		World.step()
	var area: Rect2i = body.places.get("shelter", body.places.get("home", body.places.get("square", Rect2i())))
	_check(on_road and had >= 2 and body.via.is_empty() and body.doing == Resident.Doing.HIDE and area.has_point(body._goal),
		"%s struck on the road (%d road cells to go): the road let go, hiding at %s as one with no road would (in %s)" % [
			entry["name"], had, body._goal, area])
	World.towns._town(TOWN)["visitors"].erase(entry)


## A far visitor (no player within Resident.FAR_TILES) whose next road cell cannot be reached: the far walk makes no
## ground toward it and drops it (711 amended (5)), never standing there for good.
func _far_dead_cell(draw: RandomNumberGenerator, square_at: Vector2i, edge: Vector2i) -> void:
	World._relocate(_player, square_at)
	World.towns._visitor_comes(TOWN, "traveller", draw)
	var entry: Dictionary = (World.towns.visitors(TOWN) as Array).back()
	var key := Offers.VISITOR + str(entry["id"])
	for s in Main.RESIDENT_SYNC_TICKS * 3:
		World.step()
	var body := _main._resident_body(key) as Resident
	if body == null:
		_check(false, "a far traveller has a body")
		return
	World._relocate(body, _main._nearest_free(square_at + Vector2i(2, 0)))
	(World.towns._town(TOWN)["visitors"] as Array).erase(entry)
	_main._on_visitor_left(TOWN, str(entry["id"]))
	var dead := Vector2i(-1, -1)
	for r in range(3, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := body.tile + Vector2i(dx, dy)
				if dead.x < 0 and not World.is_walkable(c):
					dead = c
	World._relocate(_player, _main._nearest_free(edge + Vector2i(4, -4)))  # Far from the square.
	var road: Array[Vector2i] = body.via.duplicate()
	body.via = [dead] as Array[Vector2i]
	body.via.append_array(road)
	var dropped := -1
	for s in 400:
		World.step()
		if body.via.is_empty() or body.via[0] != dead:
			dropped = s
			break
	_check(dead.x >= 0 and World.distance(_player.tile, body.tile) > Resident.FAR_TILES and dropped >= 0,
		"far, a road cell it cannot reach (%s, no ground): dropped after %d ticks, never stood at for good" % [dead, dropped])
