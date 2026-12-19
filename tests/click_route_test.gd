extends Node
## A player's click route is bounded (decision 935): World.walk_path's
## max_tiles, World.CLICK_SEARCH_TILES from Main's click-born callers. A cell
## walkable but walled off (a body in a doorway: the healer standing on his
## hut's door cell, perf_folk4) gives up after the bound, not after the whole
## zone; and no route a click can ask for, in any zone the game loads, needs
## as much as half the bound, so the bound never cuts one that exists.
## Run it with tests/run.sh. Prints PASS/FAIL per assertion and quits with
## exit code 1 if any assertion failed, 0 otherwise.
##
## Two scenes (the row runs long): this one, the doorway and every zone but
## the three largest open lands; click_route_far_test (this script's
## subclass, a port of its own) the hills, foothills and forest (FAR_ZONES).

## A click's cell is at most this far off the player (Chebyshev): the view's
## widest reach from the camera's aim (World.NEAR_TILES, ZOOM_MAX's rule,
## decision 238) and the middle drag's slide of the aim (Client3D.PAN_MAX).
var CLICK_REACH := World.NEAR_TILES + int(Client3D.PAN_MAX)
## The healer's hut in the wilds: his door's cell, a cell outside it a click
## came from (perf_folk4's stall), and the cell past the door.
const HUT_DOOR := Vector2i(152, 232)
const OUTSIDE := Vector2i(149, 231)
const PAST := Vector2i(152, 233)
## The lattice the agree row reads: starts every START_STRIDE cells (with
## each level's starts and link cells), targets every TARGET_STRIDE within
## CLICK_REACH in a zone of WIDE_FLOOR floor cells or more (where every worst
## route lives: the hills, foothills, wilds, held, castle_halls' generations),
## every SMALL_STRIDE in a smaller one (its whole floor under the bound, so no
## route of it can be cut at all).
const START_STRIDE := 24
const TARGET_STRIDE := 3
const SMALL_STRIDE := 6
const WIDE_FLOOR := 2000
## The far scene's zones (click_route_far_test).
const FAR_ZONES: Array[String] = ["hills", "foothills", "forest"]
## The zone whose level lays the draugr's throne (Main.THRONE_WAYS).
const THRONE_ZONE := "barrow_deep"

var _failures := 0
var _main: Node


func _ready() -> void:
	World.set_process(false)
	Net.port = _port()
	Net.companions = false
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	if not _far():
		_test_doorway()
		_test_hut_sight()
		_test_rack_click()
		_test_go_in()
		_test_footprint_click()
		_test_way_in_over_person()
		_test_solid_goal()
		_test_walk_in()
		_test_solid_hold()
		_test_door_talk()
		_test_counter_front()
		_test_body_squeeze()
		_test_stand_cell_routes()
		_test_no_route()
		_test_first_click_reads_no_level()
	await _test_click_routes_agree()
	print("\nRESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _port() -> int:
	return preload("res://tests/test_ports.gd").of(17867)


## Whether this is the far scene (FAR_ZONES alone).
func _far() -> bool:
	return false


## The healer in his doorway (perf_folk4: Hob on (152, 232) at night, every
## cell a hand reaches him from past his body): a click route to the cell
## past him from outside. Uncapped it closes the zone's reach (the wilds'
## 49,777 cells, about 230 ms here, 450 on a laptop); capped, at most the
## bound; through Main's click (_free_route) too. The body gone, the route
## is found, the same capped as not. The cells closed decide; the ms is
## printed, never checked.
func _test_doorway() -> void:
	print("\n== a body in a doorway: a click past it gives up at the bound, not the zone (935) ==")
	_check(_main.load_map("wilds"), "the wilds load")
	_check(World.is_walkable(HUT_DOOR) and World.is_walkable(PAST) and World.is_walkable(OUTSIDE),
		"the healer's door %s, the cell past it %s and outside %s are floor" % [HUT_DOOR, PAST, OUTSIDE])
	var player := _player()
	_check(player != null, "a player")
	if player == null:
		return
	var held: GridEntity = World.get_entity_at(OUTSIDE)
	if held != null and held != player:
		World.despawn(held)
	World._relocate(player, OUTSIDE)
	var was: GridEntity = World._occupancy.get(HUT_DOOR)
	var body: GridEntity = was
	if body == null:
		for entity: GridEntity in World.get_entities():
			if entity != player and entity.spawned and not entity is Player:
				body = entity
				break
	_check(body != null, "a body to stand in the doorway")
	if body == null:
		return
	World._occupancy[HUT_DOOR] = body
	var free := World.free_cell(player, Vector2(player.tile))
	# The bound's own rows run with 985's pocket check off (World.pocket_check): with it on, a search not asking
	# nearest whose goal is walled in ends at WALLED_CHECK_AT, before its bound (the row after them).
	World.pocket_check = false
	var whole := _closed(func() -> Array[Vector2i]: return World.walk_path(free, PAST, player))
	var capped := _closed(func() -> Array[Vector2i]: return World.walk_path(free, PAST, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES))
	World.pocket_check = true
	var pocket := _closed(func() -> Array[Vector2i]: return World.walk_path(free, PAST, player))
	_check(pocket["path"].is_empty() and pocket["closed"] <= World.WALLED_CHECK_AT,
		"985: the hut walled by the body, the uncapped search ends at %d closed (%d; %.1f ms)" % [World.WALLED_CHECK_AT, pocket["closed"], pocket["ms"]])
	print("  uncapped: %d cells, %d closed, %.1f ms; capped: %d cells, %d closed, %.1f ms" % [
		whole["path"].size(), whole["closed"], whole["ms"], capped["path"].size(), capped["closed"], capped["ms"]])
	_check(whole["path"].is_empty() and whole["closed"] > World.CLICK_SEARCH_TILES,
		"uncapped, no way past the body, after the zone's reach (%d cells closed)" % whole["closed"])
	_check(capped["path"].is_empty() and capped["closed"] <= World.CLICK_SEARCH_TILES,
		"capped, no way, after at most %d cells closed (%d)" % [World.CLICK_SEARCH_TILES, capped["closed"]])
	_main._free_taken_over(player)
	var clicked := _closed(func() -> Array[Vector2i]:
		_main._free_route(player, PAST)
		var out: Array[Vector2i] = []
		out.assign(_main._free.get("path", []))
		return out)
	# 935 amended (ui's side): no way past the body, so the click walks to the cell that comes nearest it (find_path's nearest: the
	# same one search, the same cells closed), never through the body, and stops there.
	var nearest := _closed(func() -> Array[Vector2i]: return World.walk_path(free, PAST, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES, true))
	_check(not clicked["path"].is_empty() and clicked["path"].back() != PAST and not clicked["path"].has(HUT_DOOR) and clicked["path"] == nearest["path"]
			and clicked["closed"] <= World.CLICK_SEARCH_TILES and nearest["closed"] == capped["closed"],
		"Main's click route (_free_route) there: to the cell nearest it, %s, not through the body, on the one search (%d closed, as capped %d; %.1f ms)" % [
			clicked["path"].back() if not clicked["path"].is_empty() else "none", clicked["closed"], capped["closed"], clicked["ms"]])
	# The same click held past the hold (ui-design's first click: a long frame between its press and release), the body still in the door:
	# the steering must keep the walk to the door's step. Printed first, then checked.
	var own = _main._free_own(player)
	if own != null:
		var controls_was: String = Net.controls
		Net.controls = "mouse"
		_main._free_route(player, PAST)
		var planned: Array = (_main._free.get("path", []) as Array).duplicate()
		_main._free["held"] = true
		_main._free["at"] = Time.get_ticks_msec() - 1000
		_main._free.erase("goal")
		_main._free.erase("no_route")
		_main._test_holding = true
		_main._pick_grid = Vector2(PAST)
		var line_clear := World._line_clear(World.free_cell(player, own.shown(player)), PAST, PAST, player)
		var way: Vector2 = _main._free_intent(player, own)
		var kept: Array = _main._free.get("path", [])
		print("  (door: line clear %s, click planned %d cells, after the held steering %d cells, way %s)" % [line_clear, planned.size(), kept.size(), way])
		_check(not planned.is_empty() and not kept.is_empty(),
			"the click past a body in the door, held past the hold: the walk to the door's step is kept (%d cells planned, %d after)" % [planned.size(), kept.size()])
		_main._test_holding = false
		_main._free["held"] = false
		Net.controls = controls_was
	if was == null:
		World._occupancy.erase(HUT_DOOR)
	else:
		World._occupancy[HUT_DOOR] = was
	var open := _closed(func() -> Array[Vector2i]: return World.walk_path(free, PAST, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES))
	var open_whole := World.walk_path(free, PAST, player)
	_check(not open["path"].is_empty() and open["path"] == open_whole,
		"the doorway clear: the way through found capped, the same as uncapped (%s, %d closed)" % [open["path"], open["closed"]])
	_main._free["path"] = []


## 935 amended (4): a click on a way into a building with an inside (its front cells and its inside door cells) is a click to go in: the
## goal is the building's link behind the door. The wilds' Mughouse (I1): doors on the east side at y208 and y209, links (178,208) and
## (178,209). A hut with no inside and plain ground are the cell clicked.
func _test_go_in() -> void:
	print("
== a click on the way into a building with an inside goes in (935 amended (4)) ==")
	var player := _player()
	var wilds: Dictionary = _main.level
	var links: Array = []
	for link: Dictionary in wilds.get("links", []):
		if str(link.get("to_map", "")) == "umbrage_tavern":
			links.append(link["tile"])
	_check(links.has(Vector2i(178, 208)) and links.has(Vector2i(178, 209)), "the Mughouse's links to its inside: %s" % [links])
	for cell: Vector2i in [Vector2i(180, 208), Vector2i(180, 209), Vector2i(179, 208), Vector2i(179, 209)]:
		var goal: Vector2i = Main.go_in_goal(wilds, cell)
		_check(links.has(goal) and goal.y == cell.y, "a click on %s goes in: the goal is its link %s" % [cell, goal])
	_check(Main.go_in_goal(wilds, Vector2i(183, 208)) == Vector2i(183, 208) and Main.go_in_goal(wilds, Vector2i(152, 231)) == Vector2i(152, 231)
			and Main.go_in_goal(wilds, Vector2i(150, 233)) == Vector2i(150, 233), "the lane, the healer's hut's front cell and a cell inside it: as clicked (no inside, no link)")
	_check(Main.go_in_goal(wilds, Vector2i(152, 232)) == Vector2i(152, 232), "a walk-in hut's door cell stays plain ground")
	# 935 amended (5): anywhere on the footprint (170..179, 205..212) goes in by the nearest link; a cell just outside it does not.
	for cell: Vector2i in [Vector2i(170, 205), Vector2i(174, 208), Vector2i(179, 212), Vector2i(176, 211), Vector2i(171, 206)]:
		var goal_in: Vector2i = Main.go_in_goal(wilds, cell)
		_check(links.has(goal_in), "a click on %s, inside the inn's footprint, goes in: the goal is %s" % [cell, goal_in])
	for cell: Vector2i in [Vector2i(169, 205), Vector2i(175, 204), Vector2i(174, 204), Vector2i(175, 213), Vector2i(180, 206)]:
		_check(Main.go_in_goal(wilds, cell) == cell, "a click on %s, outside the footprint and not a door cell, is as clicked" % cell)
	# A building whose way in is shut: the click stays as it is (a closed link is no way in).
	var shut_level: Dictionary = wilds.duplicate(true)
	for link: Dictionary in shut_level["links"]:
		if str(link.get("to_map", "")) == "umbrage_tavern":
			link["closed"] = true
	_check(Main.go_in_goal(shut_level, Vector2i(174, 208)) == Vector2i(174, 208) and Main.go_in_goal(shut_level, Vector2i(180, 208)) == Vector2i(180, 208),
		"the inn's way in shut (a closed link): a click on its footprint or its front cell stays as clicked")
	if player != null:
		World._relocate(player, Vector2i(185, 208))
		_main._free_taken_over(player)
		_main._plain_left(player, null, Vector2i(180, 208), false)
		var path: Array = _main._free.get("path", [])
		_check(not path.is_empty() and path.back() == Vector2i(178, 208) and path.has(Vector2i(179, 208)),
			"a click on the front cell (180,208) from the lane: the route goes through the door cell to the link %s (%d cells)" % [path.back() if not path.is_empty() else "none", path.size()])
		_main._free["path"] = []


## 935 amended (6): ui-design's gate run on main 87b2f6017 (the Mughouse's shell solid, 811 amended (8)): 0 of 22 clicks on the footprint off
## the door went in. The click was taken to the ground beside the building (_snap_to_floor: (174,206) to (174,204)) or to nothing (no floor
## within SNAP_RANGE of (173,210)) before go_in_goal read it. These are main's own cells, the five targets of the run, on the shell as the
## level lays it (solid here, asserted): the click's cell is the way in, from the snap's own failure to the route's end at a link.
func _test_footprint_click() -> void:
	print("\n== a click on the Mughouse's solid footprint goes in (935 amended (6)) ==")
	var player := _player()
	var wilds: Dictionary = _main.level
	var links: Array[Vector2i] = []
	for link: Dictionary in wilds.get("links", []):
		if str(link.get("to_map", "")) == "umbrage_tavern":
			links.append(link["tile"])
	# Roof, wall and the shell's inside: the five targets of the run (the roof's picture and wall faces are footprint cells too).
	var targets: Array[Vector2i] = [Vector2i(174, 206), Vector2i(175, 205), Vector2i(179, 206), Vector2i(179, 211), Vector2i(173, 210),
			Vector2i(172, 207), Vector2i(173, 208), Vector2i(174, 208)]
	var solid := 0
	var snapped_off := 0
	for cell: Vector2i in targets:
		if not World.is_walkable(cell):
			solid += 1
		var old_way: Vector2i = _main._snap_to_floor(Vector2(cell))
		if old_way == Main.NONE or not Level.building_rect(_building_at(wilds, cell)).has_point(old_way):
			snapped_off += 1
	_check(solid == targets.size(), "the shell is solid at the targets as the level lays it (%d of %d not walkable): the row stands on what the run did" % [solid, targets.size()])
	_check(snapped_off >= 1, "the snap alone takes %d of the %d targets off the footprint or to nothing: the fault the run found" % [snapped_off, targets.size()])
	for cell: Vector2i in targets:
		var goal: Vector2i = _main._click_ground_cell(Vector2(cell))
		_check(links.has(goal), "a click on %s, solid footprint, means the way in: %s (a link of %s)" % [cell, goal, links])
		if player != null:
			World._relocate(player, Vector2i(185, 208))
			_main._free_taken_over(player)
			_main._plain_left(player, null, goal, false)
			var path: Array = _main._free.get("path", [])
			_check(not path.is_empty() and links.has(path.back()), "and the walk from the lane to it ends on a link: %s (%d cells)" % [path.back() if not path.is_empty() else "none", path.size()])
			_main._free["path"] = []
	# The same click with a bow in hand (never an attack: a move click, as without the bow): _click_with_bow takes the cell as the plain click does.
	if player != null:
		var controls_was: String = Net.controls
		Net.controls = "click"
		for cell: Vector2i in [Vector2i(174, 206), Vector2i(173, 210), Vector2i(179, 206)]:
			World._relocate(player, Vector2i(185, 208))
			_main._free_taken_over(player)
			_main._pick_grid = Vector2(cell)
			_main._click_with_bow(player)
			var bow_path: Array = _main._free.get("path", [])
			_check(not bow_path.is_empty() and links.has(bow_path.back()), "a left click on %s with a bow in hand walks to a link as without it: %s" % [cell, bow_path.back() if not bow_path.is_empty() else "none"])
			_main._free["path"] = []
		Net.controls = controls_was
	# Ground outside the footprint is the snap as before; the way in shut is the snap too.
	_check(_main._click_ground_cell(Vector2(185.2, 208.1)) == Vector2i(185, 208), "a click on the open lane is the cell clicked, as before")
	var shut_level: Dictionary = wilds.duplicate(true)
	for link: Dictionary in shut_level["links"]:
		if str(link.get("to_map", "")) == "umbrage_tavern":
			link["closed"] = true
	var kept: Dictionary = _main.level
	_main.level = shut_level
	var shut_goal: Vector2i = _main._click_ground_cell(Vector2(174, 206))
	_main.level = kept
	_check(shut_goal != Vector2i(174, 206) and not links.has(shut_goal), "the inn's way in shut: a click on its roof is the snap's cell %s, as before" % shut_goal)


## 935 amended (12): a press on a person drawn over a way in goes in when the pointer is on the way in's own picture (guidea6: a resident
## at (182,211), 4 cells before the Mughouse's door, took the press as a talk). Main.way_in_over_person says where, from the door edge the ray
## passes (null for none), the ground cell under the pointer and the person's cell; the view's own rows (view_test) say what a ray passes.
func _test_way_in_over_person() -> void:
	print("\n== a press on a person before a way in goes in on the way in's own picture only (935 amended (12)) ==")
	var wilds: Dictionary = _main.level
	var inn := _building_at(wilds, Vector2i(174, 208))
	var doors: Array = Level.entrances(inn) if not inn.is_empty() else []
	_check(not doors.is_empty() and doors[0] is Vector3i, "the Mughouse's door edges: %s" % [doors])
	if doors.is_empty() or not doors[0] is Vector3i:
		return
	var door: Vector3i = doors[0]
	var cells: Array[Vector2i] = Terrain.edge_cells(door)
	var links: Array[Vector2i] = []
	for link: Dictionary in wilds.get("links", []):
		if str(link.get("to_map", "")) == "umbrage_tavern":
			links.append(link["tile"])
	var inside := Vector2i(177, 209)
	# The look's own stand: the resident 4 cells off, the pointer on the door's opening above him (the ray's ground behind the door).
	var gone_in: Vector2i = Main.way_in_over_person(wilds, door, inside, Vector2i(182, 211))
	_check(links.has(gone_in), "the look's own stand: a person 4 cells off, the ray through the door's opening: the press goes in (%s)" % gone_in)
	_check(links.has(Main.way_in_over_person(wilds, door, inside, Vector2i(182, 206))), "a person 4 cells off on the other side: in")
	# One cell off the door's cells or its link is a talk, from every side of them.
	var near_hits := 0
	var tried := 0
	for off: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(0, 0)]:
		for base: Vector2i in [cells[0], cells[1], links[0]]:
			tried += 1
			if Main.way_in_over_person(wilds, door, inside, base + off) == Main.NONE:
				near_hits += 1
	_check(near_hits == tried, "a person within 1 cell of the door's cells or a link is talked to (%d of %d)" % [near_hits, tried])
	# The pointer on a person's own cell (the ray lands on the ground before the door: no door passed): a talk.
	_check(Main.way_in_over_person(wilds, null, Vector2i(182, 208), Vector2i(182, 208)) == Main.NONE, "the pointer at the person's own cell: no door passed, a talk")
	# A person 3 cells before the plain wall, the pointer on his chest with the footprint's ground behind it: a talk (the wider rule's fault).
	var wall_ground := Vector2i(174, 209)
	_check(Main.go_in_goal(wilds, wall_ground) != wall_ground, "the footprint's ground behind him would be a click to go in (go_in_goal %s)" % Main.go_in_goal(wilds, wall_ground))
	_check(Main.way_in_over_person(wilds, null, wall_ground, Vector2i(174, 215)) == Main.NONE, "a person 3 cells before the plain wall, the pointer on his chest: a talk")
	# A link cell's own ground under the pointer: in; the person within 1 of it: a talk.
	var link_cell: Vector2i = links[0]
	_check(Main.way_in_over_person(wilds, null, link_cell, Vector2i(link_cell.x + 4, link_cell.y + 2)) == link_cell, "the pointer on the link cell's own ground, a person 4 cells off: in")
	_check(Main.way_in_over_person(wilds, null, link_cell, Vector2i(link_cell.x + 1, link_cell.y + 1)) == Main.NONE, "and one beside it: a talk")
	# A way in that is shut: a link cell is no way in at all; a door's opening still walks to the door's own cell.
	var shut_level: Dictionary = wilds.duplicate(true)
	for link: Dictionary in shut_level["links"]:
		if str(link.get("to_map", "")) == "umbrage_tavern":
			link["closed"] = true
	_check(Main.way_in_over_person(shut_level, null, link_cell, Vector2i(link_cell.x + 4, link_cell.y + 2)) == Main.NONE, "a shut link's ground: a talk")
	var shut_goal: Vector2i = Main.way_in_over_person(shut_level, door, inside, Vector2i(182, 211))
	_check(shut_goal in cells, "a shut inn's door opening: the walk is to the door's own cell (%s)" % shut_goal)


## 935 amended (13): what a press on a door as drawn or a building drawn whole means, over Umbrage's own level: every building with a usable way in is
## gone into by its link from every side and every place along the wall and by each of its door edges, wherever the ray would have landed past it;
## one with no way in (a walk-in hut, a shut link) is walked to at its door's cell, or the wall's foot.
func _test_solid_goal() -> void:
	print("\n== a press on a door as drawn or a building drawn whole goes in by its own way, never to the ground behind it (935 amended (13)) ==")
	var wilds: Dictionary = _main.level
	var counted := 0
	var tried := 0
	var wrong: Array[String] = []
	var inn_checked := false
	for building: Dictionary in wilds.get("buildings", []):
		var code := str(building.get("code", building.get("slot", "")))
		if code.is_empty():
			code = str(building.get("slot", ""))
		var mine: Array[Vector2i] = []
		for link: Dictionary in wilds.get("links", []):
			if str(link.get("building", "")) == code and Main.link_way_in(link):
				mine.append(link["tile"])
		if mine.is_empty():
			continue
		counted += 1
		var rect: Rect2i = Level.building_rect(building)
		var faces: Array[Vector2] = []
		for k in 3:
			var along_x := float(rect.position.x) + float(rect.size.x - 1) * (0.15 + 0.35 * k)
			var along_y := float(rect.position.y) + float(rect.size.y - 1) * (0.15 + 0.35 * k)
			faces.append_array([Vector2(rect.position.x - 0.75, along_y), Vector2(rect.end.x - 0.25, along_y), Vector2(along_x, rect.position.y - 0.75), Vector2(along_x, rect.end.y - 0.25)])
		for face: Vector2 in faces:
			tried += 1
			var goal: Vector2i = Main.solid_goal_of(wilds, {"index": 0, "rect": rect, "at": Vector3(face.x, 1.2, face.y)})
			if not mine.has(goal):
				wrong.append("%s wall at %s -> %s" % [code, face, goal])
		for door: Variant in Level.entrances(building):
			if door is Vector3i:
				tried += 1
				var middle := Client3D._edge_midpoint(door)
				var goal_door: Vector2i = Main.solid_goal_of(wilds, {"index": 0, "door": door, "at": Vector3(middle.x, 1.2, middle.z)})
				if not mine.has(goal_door):
					wrong.append("%s door %s -> %s" % [code, door, goal_door])
				if Level.building_rect(building).has_point(Vector2i(174, 208)):
					inn_checked = true
	_check(counted >= 1 and tried >= 12 and wrong.is_empty() and inn_checked,  # 935 amended (15): the chapel (a way down) no longer counts, the inn is the one.
			"every building with a usable way in (%d), from every side and place along its walls and by each door edge (%d presses): its own link%s" % [counted, tried, "" if wrong.is_empty() else "; WRONG: %s" % [wrong.slice(0, 6)]])
	_check(Main.solid_goal_of(wilds, {}) == Main.NONE, "nothing solid under the press: no goal (the ground is read as ever)")
	# A shut way in, and a building with none: no goal for its wall (the wall's foot), the door's own cell for its door.
	var shut_level: Dictionary = wilds.duplicate(true)
	for link: Dictionary in shut_level["links"]:
		if str(link.get("to_map", "")) == "umbrage_tavern":
			link["closed"] = true
	var inn := _building_at(wilds, Vector2i(174, 208))
	var inn_rect: Rect2i = Level.building_rect(inn)
	_check(Main.solid_goal_of(shut_level, {"index": 0, "rect": inn_rect, "at": Vector3(inn_rect.end.x - 0.25, 1.2, 208.0)}) == Main.NONE, "the inn's way in shut: its wall has no goal (the wall's foot)")
	var door_edge: Vector3i = Level.entrances(inn)[0]
	var door_cells := Terrain.edge_cells(door_edge)
	var door_middle := Client3D._edge_midpoint(door_edge)
	_check(Main.solid_goal_of(shut_level, {"index": 0, "door": door_edge, "at": Vector3(door_middle.x, 1.2, door_middle.z)}) in door_cells, "its door as drawn, the way in shut: the door's own cell")
	var hut := _building_at(wilds, Vector2i(150, 233))
	var hut_rect: Rect2i = Level.building_rect(hut)
	_check(not hut.is_empty() and Main.solid_goal_of(wilds, {"index": 0, "rect": hut_rect, "at": Vector3(hut_rect.end.x - 0.25, 1.2, hut_rect.position.y + 0.5)}) == Main.NONE,
			"the healer's walk-in hut's wall (no link): no goal, the wall's foot")
	# TASK 75 (935 amended (5), (13) after the coordinator's call): the chapel's stair is a way DOWN (cue "down"), never the goal of a press on
	# its building: the temple T1's walls, roof and footprint give the wall's foot (NONE here, a plain cell for a ground press), not (199, 199).
	var stair := Vector2i(199, 199)
	var chapel := _building_at(wilds, Vector2i(195, 201))
	var chapel_rect: Rect2i = Level.building_rect(chapel)
	_check(not chapel.is_empty() and chapel_rect.has_point(stair), "T1's footprint holds its stair cell (the premise: %s)" % chapel_rect)
	var stair_goals: Array[String] = []
	for face: Vector2 in [Vector2(chapel_rect.position.x - 0.75, 201.0), Vector2(chapel_rect.end.x - 0.25, 201.0), Vector2(195.0, chapel_rect.position.y - 0.75), Vector2(195.0, chapel_rect.end.y - 0.25), Vector2(193.0, 200.5), Vector2(196.0, 202.0)]:
		var chapel_goal: Vector2i = Main.solid_goal_of(wilds, {"index": 6, "rect": chapel_rect, "at": Vector3(face.x, 6.0, face.y)})
		if chapel_goal != Main.NONE:
			stair_goals.append("%s -> %s" % [face, chapel_goal])
	_check(stair_goals.is_empty(), "a press on the chapel's roof or walls (%d places): no goal, the wall's foot%s" % [6, "" if stair_goals.is_empty() else "; GOALS: %s" % [stair_goals]])
	var ground_goals: Array[String] = []
	for cell: Vector2i in [Vector2i(195, 201), Vector2i(198, 199), Vector2i(199, 200), Vector2i(190, 199), Vector2i(194, 203)]:
		if Main.go_in_goal(wilds, cell) != cell:
			ground_goals.append("%s -> %s" % [cell, Main.go_in_goal(wilds, cell)])
	_check(ground_goals.is_empty(), "a plain click on the chapel's footprint cells: as clicked, never its stair%s" % ["" if ground_goals.is_empty() else "; WRONG: %s" % [ground_goals]])
	_check(Main.go_in_goal(wilds, stair) == stair, "a press on the stair's own ground cell: the cell itself (the route goes to it, as before)")
	var chapel_door: Vector3i = Level.entrances(chapel)[0] if not Level.entrances(chapel).is_empty() and Level.entrances(chapel)[0] is Vector3i else Vector3i.ZERO
	if chapel_door != Vector3i.ZERO:
		var chapel_middle := Client3D._edge_midpoint(chapel_door)
		var door_goal: Vector2i = Main.solid_goal_of(wilds, {"index": 6, "door": chapel_door, "at": Vector3(chapel_middle.x, 1.2, chapel_middle.z)})
		_check(door_goal in Terrain.edge_cells(chapel_door) and door_goal != stair, "a press on the chapel's door as drawn: the door's own cell (%s: the door edge's step outside, never the stair)" % door_goal)
	var surface := wilds.duplicate(true)  # The same link not a way down (cue "none"): the building's own inside, gone in by as the inn is.
	for link: Dictionary in surface["links"]:
		if Vector2i(link["tile"]) == stair:
			link["cue"] = "none"
	_check(Main.solid_goal_of(surface, {"index": 6, "rect": chapel_rect, "at": Vector3(chapel_rect.end.x - 0.25, 6.0, 201.0)}) == stair,
			"the same link with cue none (a building's own inside): a press on its wall goes in by it (the cue is what tells)")
	# The foot: the walkable cell outside the wall on the camera's side, never inside it.
	var tried_foot := false
	for row in range(hut_rect.position.y, hut_rect.end.y):
		var outside := Vector2i(hut_rect.end.x, row)
		if World.is_walkable(outside):
			var foot: Vector2i = _main._wall_foot({"rect": hut_rect, "at": Vector3(hut_rect.end.x - 0.25, 1.2, float(row)), "back": Vector2(1.0, 0.0)})
			_check(foot == outside, "a press on the hut's east wall at row %d, the ray coming from the east: the foot is %s, outside it (%s)" % [row, outside, foot])
			tried_foot = true
			break
	_check(tried_foot, "a walkable cell outside the hut's east wall to try the foot on")
	# ui-design's H4 look: the entry inside the footprint's outline (a roof's bounds are wider than its walls, a corner is entered above it) is a foot
	# outside the footprint all the same, never a cell of the building, from every corner and from the middle of every side, the ray from any way round.
	var inside_feet := 0
	var bad_feet: Array[String] = []
	var corners: Array[Vector2] = [Vector2(hut_rect.position.x, hut_rect.position.y), Vector2(hut_rect.end.x - 1.0, hut_rect.position.y),
			Vector2(hut_rect.position.x, hut_rect.end.y - 1.0), Vector2(hut_rect.end.x - 1.0, hut_rect.end.y - 1.0),
			Vector2(hut_rect.get_center()), Vector2(hut_rect.position.x + 0.2, hut_rect.get_center().y)]
	for corner: Vector2 in corners:
		for way: Vector2 in [Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7), Vector2(1.0, 0.0), Vector2(0.0, -1.0)]:
			var kept: Vector2i = _main._wall_foot({"rect": hut_rect, "at": Vector3(corner.x, 7.0, corner.y), "back": way})
			inside_feet += 1
			if kept == Main.NONE or hut_rect.has_point(kept) or not World.is_walkable(kept) or Vector2(kept).distance_to(corner) > 3.5:
				bad_feet.append("%s way %s -> %s" % [corner, way, kept])
	_check(bad_feet.is_empty(), "an entry inside the footprint's outline (%d tried: corners, the middle, a side): a walkable cell outside the building within 3.5 cells%s" % [inside_feet, "" if bad_feet.is_empty() else "; BAD: %s" % [bad_feet.slice(0, 5)]])


## TASK 84: a building you can go into with no way in by a link is gone into by its door, from a press on its leaf, wall or roof. The wilds' walk-in
## buildings: Umbrage's temple T1 (its link is the stair down, cue "down"), the houses H1 and H4, the shed S1, the huts H2 and H3, and the healer's turf
## house T2, each with a door edge in the zone's terrain (door_edges_of; the probe's finding, a slot building's are not in its level entry).
func _test_walk_in() -> void:
	print("\n== a press on a walk-in building goes in by its door (TASK 84) ==")
	var wilds: Dictionary = _main.level
	var walk_in: Dictionary = {}
	for building: Dictionary in wilds.get("buildings", []):
		var code := str(building.get("code", ""))
		var way := false
		for link: Dictionary in wilds.get("links", []):
			if str(link.get("building", "")) == code and str(link.get("cue", "")) != "down":
				way = true
		if Level.has_inside(building) and str(building.get("inside", "")).is_empty() and not way:
			walk_in[code] = building
	var codes: Array = walk_in.keys()
	codes.sort()
	_check(codes == ["H1", "H2", "H3", "H4", "S1", "T1", "T2"], "the wilds' walk-in buildings: the temple, the houses, the huts, the shed, the turf house (%s)" % [codes])
	var links: Array[Vector2i] = []
	for link: Dictionary in wilds.get("links", []):
		links.append(Vector2i(link["tile"]))
	var tried := 0
	var wrong: Array[String] = []
	var no_door: Array[String] = []
	for code: String in codes:
		var building: Dictionary = walk_in[code]
		var rect: Rect2i = Level.building_rect(building)
		var cells := Level.building_cells(building)
		var doors: Array[Vector3i] = _main.door_edges_of(building)
		if doors.is_empty():
			no_door.append(code)
			continue
		var inners: Array[Vector2i] = []
		for door: Vector3i in doors:
			var sides := Terrain.edge_cells(door)
			inners.append(sides[0] if sides[0] in cells else sides[1])
		var presses: Array = []
		for k in 3:
			var along_x := float(rect.position.x) + float(rect.size.x - 1) * (0.15 + 0.35 * k)
			var along_y := float(rect.position.y) + float(rect.size.y - 1) * (0.15 + 0.35 * k)
			for face: Vector2 in [Vector2(rect.position.x - 0.75, along_y), Vector2(rect.end.x - 0.25, along_y), Vector2(along_x, rect.position.y - 0.75), Vector2(along_x, rect.end.y - 0.25)]:
				presses.append({"index": 0, "rect": rect, "at": Vector3(face.x, 1.2, face.y)})
		presses.append({"index": 0, "rect": rect, "at": Vector3(rect.get_center().x, 6.0, rect.get_center().y)})
		for solid: Dictionary in presses:
			tried += 1
			var goal: Vector2i = _main.walk_in_goal(solid)
			if not goal in inners or goal in links or not World.is_walkable(goal):
				wrong.append("%s wall/roof %s -> %s (inner %s)" % [code, solid["at"], goal, inners])
		for i in doors.size():
			tried += 1
			var middle := Client3D._edge_midpoint(doors[i])
			var goal_leaf: Vector2i = _main.walk_in_goal({"index": 0, "door": doors[i], "at": Vector3(middle.x, 1.2, middle.z)})
			if goal_leaf != inners[i]:
				wrong.append("%s leaf %s -> %s (inner %s)" % [code, doors[i], goal_leaf, inners[i]])
	_check(no_door.is_empty() and tried >= 80 and wrong.is_empty(), "each walk-in building (%d presses on walls, roofs and leaves): the inner cell of its nearest door, never a link, walkable%s%s" % [tried, "" if wrong.is_empty() else "; WRONG: %s" % [wrong.slice(0, 6)], "" if no_door.is_empty() else "; NO DOOR: %s" % [no_door]])
	# One single-door building, one press: exactly the inner cell; the temple's two doors: the one nearer the press.
	var hut_doors: Array[Vector3i] = _main.door_edges_of(walk_in["H3"])
	var hut_cells := Level.building_cells(walk_in["H3"])
	var hut_sides := Terrain.edge_cells(hut_doors[0])
	var hut_inner: Vector2i = hut_sides[0] if hut_sides[0] in hut_cells else hut_sides[1]
	var hut_rect: Rect2i = Level.building_rect(walk_in["H3"])
	_check(_main.walk_in_goal({"index": 0, "rect": hut_rect, "at": Vector3(hut_rect.end.x - 0.25, 1.2, hut_rect.position.y + 0.5)}) == hut_inner, "H3's east wall (its door is on the south): the door's inner cell %s" % hut_inner)
	var chapel_rect: Rect2i = Level.building_rect(walk_in["T1"])
	var stair := Vector2i(199, 199)
	var north: Vector2i = _main.walk_in_goal({"index": 6, "rect": chapel_rect, "at": Vector3(195.0, 1.2, chapel_rect.position.y - 0.75)})
	var south: Vector2i = _main.walk_in_goal({"index": 6, "rect": chapel_rect, "at": Vector3(195.0, 1.2, chapel_rect.end.y - 0.25)})
	_check(north == Vector2i(190, 201) and south == Vector2i(190, 202), "the temple's north wall: the north door's inner cell, its south wall the south one's (%s, %s), the door on its west" % [north, south])
	_check(north != stair and south != stair and _main.walk_in_goal({"index": 6, "rect": chapel_rect, "at": Vector3(196.0, 6.0, 201.0)}) != stair, "never the stair down, from a wall or the roof")
	# The routes: from the cell outside each door to its goal, bounded as a click's.
	var player := _player()
	var routed := 0
	var unrouted: Array[String] = []
	if player != null:
		for code: String in codes:
			var doors2: Array[Vector3i] = _main.door_edges_of(walk_in[code])
			var cells2 := Level.building_cells(walk_in[code])
			var sides2 := Terrain.edge_cells(doors2[0])
			var inside: Vector2i = sides2[0] if sides2[0] in cells2 else sides2[1]
			var outside: Vector2i = sides2[1] if inside == sides2[0] else sides2[0]
			var way: Array[Vector2i] = World.walk_path(outside, inside, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
			routed += 1
			if way.is_empty() or way[-1] != inside:
				unrouted.append("%s %s -> %s" % [code, outside, inside])
	_check(player != null and routed == codes.size() and unrouted.is_empty(), "a route from outside each door to its inner cell, within the click's bound%s" % ["" if unrouted.is_empty() else "; NONE: %s" % [unrouted]])
	# A door locked, the player with no key: the cell outside it, nothing more.
	var door_sides := Terrain.edge_cells(hut_doors[0])
	var shut: Door = World.door_across(door_sides[0], door_sides[1] - door_sides[0])
	_check(shut != null, "H3's door has its node")
	if shut != null:
		var was_open := shut.open
		var hut_outer: Vector2i = door_sides[1] if hut_inner == door_sides[0] else door_sides[0]
		shut.open = false
		shut.lock = "test_key"
		var press := {"index": 0, "rect": hut_rect, "at": Vector3(hut_rect.end.x - 0.25, 1.2, hut_rect.position.y + 0.5)}
		_check(_main.walk_in_goal(press) == hut_outer, "a door locked, no key: the cell outside it %s (%s)" % [hut_outer, _main.walk_in_goal(press)])
		shut.open = true
		_check(_main.walk_in_goal(press) == hut_inner, "the same door open: the inner cell again")
		shut.open = false
		shut.lock = ""
		_check(_main.walk_in_goal(press) == hut_inner, "shut, not locked: the inner cell (the walk opens it)")
		shut.open = was_open
	# What is not walked into: a ruin, the altar, the stalls, the stones, the Mughouse (a link: its own rule).
	var left_alone: Array[String] = []
	for building: Dictionary in wilds.get("buildings", []):
		var code2 := str(building.get("code", ""))
		if walk_in.has(code2):
			continue
		var rect2: Variant = Level.building_rect(building)
		if not rect2 is Rect2i:
			continue
		var entered: Vector2i = _main.walk_in_goal({"index": 0, "rect": rect2, "at": Vector3(rect2.end.x - 0.25, 1.2, rect2.position.y + 0.5)})
		if entered != Main.NONE:
			left_alone.append("%s -> %s" % [code2, entered])
	_check(left_alone.is_empty(), "every other building (ruins, altar, stalls, stones, the Mughouse): no door goal, as before%s" % ["" if left_alone.is_empty() else "; WRONG: %s" % [left_alone]])


## 935 amended (13), the coordinator's term 2: a press on a door or a building remembers the ground cell under the pointer as the cell it clicked
## (935 amended (1)'s "kept" test reads the pointer's ground), so a button still down over the pressed leaf is still the click and the route in is
## kept; a pointer moved off it steers to the ground it meets, as a hold always has, and never to the way in: steering past a house never pulls into it.
func _test_solid_hold() -> void:
	print("\n== a button held on a door or a building: the click is kept over it, a pointer moved off steers to the ground, never in (935 amended (13)) ==")
	var player := _player()
	var own = _main._free_own(player) if player != null else null
	_check(player != null and own != null, "a player with its own free body to hold a press with")
	if player == null or own == null:
		return
	var wilds: Dictionary = _main.level
	var behind := Vector2i(173, 209)  # The ground the ray runs on to past the Mughouse's east wall.
	var link: Vector2i = Main.go_in_goal(wilds, behind)
	var stand := Vector2i(-1, -1)
	for dx in range(5, 10):
		var cell := Vector2i(179 + dx, 208)
		if World.is_walkable(cell) and World.get_entity_at(cell) == null:
			stand = cell
			break
	_check(stand != Vector2i(-1, -1), "a free cell east of the Mughouse to stand on (%s)" % stand)
	if stand == Vector2i(-1, -1):
		return
	var controls_was: String = Net.controls
	Net.controls = "mouse"
	World._relocate(player, stand)
	_main._free_taken_over(player)
	_main._free_route(player, Main.go_in_goal(wilds, behind))
	_main._pick_grid = Vector2(behind)
	_check(_main._free.get("click", Main.NONE) == link, "the press's route is to the link, and its click cell is the link as _free_route has it (%s)" % _main._free.get("click", Main.NONE))
	var planned: int = (_main._free.get("path", []) as Array).size()
	_main._free["held"] = true
	_main._free["at"] = Time.get_ticks_msec() - 1000
	_main._test_holding = true
	_main._free_intent(player, own)
	_check((_main._free.get("path", []) as Array).is_empty(), "left as _free_route has it, a press held past the hold over the ground behind the wall is read as a steer: the route in is cleared (the hazard)")
	_main._free_route(player, Main.go_in_goal(wilds, behind))
	_main._keep_solid_click(link)
	_check(_main._free.get("click", Main.NONE) == behind, "_keep_solid_click: the click cell is the ground under the pointer (%s)" % _main._free.get("click", Main.NONE))
	_main._free["held"] = true
	_main._free["at"] = Time.get_ticks_msec() - 1000
	_main._free_intent(player, own)
	var kept: int = (_main._free.get("path", []) as Array).size()
	_check(planned > 0 and kept > 0, "the button still down over the pressed leaf: the route in is kept (not cleared into a steer) (%d cells planned, %d after)" % [planned, kept])
	_main._free["at"] = Time.get_ticks_msec() - 1000
	_main._pick_grid = Vector2(behind) + Vector2(0, 3)
	_main._free_intent(player, own)
	var path: Array = _main._free.get("path", [])
	_check(_main._free.get("goal", Main.NONE) == Vector2i(_main._pick_grid.round()) and not path.has(link),
			"the pointer moved off it, over the house: the hold steers to the ground it meets %s, the route not through the link (%s)" % [Vector2i(_main._pick_grid.round()), _main._free.get("goal", Main.NONE)])
	_main._test_holding = false
	_main._free["held"] = false
	Net.controls = controls_was


## The building of [param from_level] whose footprint holds [param cell] (an empty one: none).
func _building_at(from_level: Dictionary, cell: Vector2i) -> Dictionary:
	for building: Dictionary in from_level.get("buildings", []):
		if Level.building_rect(building).has_point(cell):
			return building
	return {}


## 935 amended (3): a click on one at work in the one cell inside his shut door (the healer by day, the wilds' (152, 233)): the cells
## beside him are walled in by his own body, so the stand cell has no route and the click did nothing; now the walk is at his own cell
## (a route to an occupied goal exists, a free body opens a door by walking at it). With a stand cell that has a route: unchanged.
## 765 amended (TASK 74): a press on a merchant at his shop counter, or on the counter, walks to the counter's front (the customers' side), never
## beside him behind it (perf's look5: a far press ended on (195, 195), his own row).
func _test_counter_front() -> void:
	print("\n== a press on the merchant at his counter walks to its front (765 amended, TASK 74) ==")
	var player := _player()
	if player == null:
		_check(false, "a player")
		return
	var counter: Chest = null
	var keeper: Resident = null
	for entity: GridEntity in World.get_entities():
		if entity is Chest and (entity as Chest).shop and entity.spawned and counter == null:
			counter = entity
		if entity is Resident and str(entity.trade) == "merchant" and entity.spawned and keeper == null:
			keeper = entity
	var square := Vector2i(193, 196)
	if counter == null:
		counter = _main._spawn({"script": "res://sim/chest.gd", "name": "CounterFront", "tile": square}) as Chest
		counter.shop = true
	if keeper == null:
		keeper = _main._spawn({"script": Main.RESIDENT, "name": "KeeperFront", "tile": square + Vector2i(0, -1)}) as Resident
		keeper.trade = "merchant"
	World._relocate(counter, square)
	World._relocate(keeper, square + Vector2i(0, -1))
	var front: Array[Vector2i] = [square + Vector2i(-1, 1), square + Vector2i(0, 1), square + Vector2i(1, 1)]
	var wrong: Array[String] = []
	for from: Vector2i in [Vector2i(187, 197), Vector2i(200, 199), Vector2i(193, 206), Vector2i(193, 190), Vector2i(195, 195), Vector2i(205, 198)]:
		var stand: Vector2i = _main._stand_to_talk(keeper, from)
		if not front.has(stand):
			wrong.append("%s -> %s" % [from, stand])
	_check(wrong.is_empty(), "a press on the merchant at (193, 195) from six places: the stand is the counter's front row %s, never his row or behind the counter%s" % [front, "" if wrong.is_empty() else "; WRONG: %s" % [wrong]])
	_check(not front.has(_main._beside(keeper.tile, Vector2i(205, 198))), "the premise: the plain cell beside him, which main gave, is %s from (205, 198), not the front row" % _main._beside(keeper.tile, Vector2i(205, 198)))
	var wrong_counter: Array[String] = []
	for from: Vector2i in [Vector2i(187, 197), Vector2i(193, 190), Vector2i(205, 198)]:
		var stand_at: Vector2i = _main._counter_stand(counter, from)
		if not front.has(stand_at):
			wrong_counter.append("%s -> %s" % [from, stand_at])
	_check(wrong_counter.is_empty(), "a press or E on the counter itself from three places: the same front row%s" % ["" if wrong_counter.is_empty() else "; WRONG: %s" % [wrong_counter]])
	# The front row held by bodies: the fallback is the plain cell beside him, as before.
	var holders: Array[GridEntity] = []
	for cell: Vector2i in front:
		var holder := _main._spawn({"script": Main.RESIDENT, "name": "Holder%d_%d" % [cell.x, cell.y], "tile": cell}) as GridEntity
		holders.append(holder)
	var held_stand: Vector2i = _main._stand_to_talk(keeper, Vector2i(193, 206))
	_check(held_stand != Main.NONE and not front.has(held_stand), "all three front cells held: the plain cell beside him, %s, as before" % held_stand)
	for holder: GridEntity in holders:
		World.despawn(holder)
	_main._free_taken_over(player)
	# The walk itself (ui-design's look: a press from the east ended at (195, 196), (195, 197), (195, 195), the window opening as the walk came
	# within earshot of him): from three places east the talk waits cell by cell for the walk and opens only once it is over, on the front row.
	for from: Vector2i in [Vector2i(196, 195), Vector2i(196, 194), Vector2i(197, 197)]:
		World._relocate(player, from)
		_main._free_taken_over(player)
		_main._talk_wanted = null
		_main._talk_to(player, keeper)
		var route: Array = (_main._free.get("path", []) as Array).duplicate()
		_check(_main._talk_wanted == keeper and not route.is_empty(), "from %s the press walks (%d cells) and the talk is wanted, not opened" % [from, route.size()])
		var early := -1
		for i in route.size():
			World._relocate(player, route[i])
			_main._free["path"] = route.slice(i + 1)
			_main._update_talk()
			if _main._talk_wanted == null and i < route.size() - 1 and early < 0:
				early = i
		_check(early < 0, "from %s: the talk never opened before the walk's last cell (opened at step %d of %d)" % [from, early, route.size()])
		_check(_main._talk_wanted == null and front.has(player.tile), "from %s: it opened at the walk's end, on the front row (stood at %s)" % [from, player.tile])
		_main.barter_panel.close()  # His window, opened by the talk, shut again: later rows read the hold with no window open.
		_main._free_taken_over(player)
	# Already on the front row: it opens at once, no walk.
	World._relocate(player, square + Vector2i(1, 1))
	_main._free_taken_over(player)
	_main._talk_wanted = null
	_main._talk_to(player, keeper)
	_check(_main._talk_wanted == null, "standing on the front row already: the talk opens at once")
	_main.barter_panel.close()
	_main._free_taken_over(player)


## 935 amended (17): a player's route takes no diagonal between two bodies. ui-design's joined look of the counter (a press on the
## merchant from behind him): the keeper on (193, 195) and a resident on (194, 194), the route's first step the diagonal between
## them, pressed on, ended by the headway rule after one cell.
func _test_body_squeeze() -> void:
	print("\n== a player's route takes no diagonal between two bodies (935 amended (17)) ==")
	var player := _player()
	if player == null:
		_check(false, "a player")
		return
	var keeper := Vector2i(193, 195)
	var corner := Vector2i(194, 194)
	var from := Vector2i(193, 193)
	var stand := Vector2i(194, 197)
	var held: Array[GridEntity] = []
	var moved: Array = []  # [entity, its cell] of whoever stood where a body is laid, put back at the end.
	var player_was := player.tile
	for cell: Vector2i in [keeper, corner]:
		var occupant := World.get_entity_at(cell)
		if occupant != null and occupant != player:
			moved.append([occupant, cell])
			World._relocate(occupant, cell + Vector2i(30, 0))
		held.append(_main._spawn({"script": Main.RESIDENT, "name": "Squeeze_%d_%d" % [cell.x, cell.y], "tile": cell}) as GridEntity)
	World._relocate(player, from)
	var squeezed := func(route: Array[Vector2i]) -> bool:
		var at := from
		for cell: Vector2i in route:
			var step := cell - at
			if step.x != 0 and step.y != 0 and World._occupancy.has(at + Vector2i(step.x, 0)) and World._occupancy.has(at + Vector2i(0, step.y)):
				return true
			at = cell
		return false
	World.body_corner_rule = false
	var before := World.walk_path(from, stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	World.body_corner_rule = true
	var after := World.walk_path(from, stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	_check(squeezed.call(before), "the premise: without the rule the route to %s from %s goes between the two bodies %s" % [stand, from, before])
	_check(not after.is_empty() and after.back() == stand and not squeezed.call(after), "with it, the route goes round (%s)" % [after])
	# A resident's own route (not a Player's) is as it was: it steps cell to cell.
	var other := held[1]
	var theirs := World.walk_path(from, stand, other, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	World.body_corner_rule = false
	var theirs_before := World.walk_path(from, stand, other, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	World.body_corner_rule = true
	_check(theirs == theirs_before, "a resident's route is the same with the rule on or off (%d cells)" % theirs.size())
	# The walk itself, stepped as the game steps it: it arrives, never pressing on the squeeze.
	player.free_pos = Vector2(from)
	World.free_drop(player)
	player.free_pos = Vector2(from)
	player.free_way = Vector2.ZERO
	player.free_seen = -1
	player.free_acked = -1
	player.pack_free()
	var saved: String = Net.controls
	Net.controls = "click"
	_main._free_taken_over(player)
	_main._free.erase("replanned")
	_main._move_click(player, stand, true, Main.TALK_STAND_SEARCH_TILES, false)
	var arrived := false
	for i in 900:
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		_main._free_drive(1.0 / 60.0)
		if i % 6 == 5:
			World.step()
			if player.tile == stand and player.free_pos.distance_to(Vector2(stand)) < 0.1:
				arrived = true
				break
	_check(arrived, "the walk from behind him reaches %s with a body on %s (stood at %s)" % [stand, corner, player.free_pos])
	_main._free["path"] = []
	Net.controls = saved
	# One body at the corner only (the keeper gone): not a squeeze, the free body slides along it; the route is the rule-off one.
	World._relocate(held[0], keeper + Vector2i(30, 0))
	var one_off := World.walk_path(from, stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	World.body_corner_rule = false
	var one_before := World.walk_path(from, stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	World.body_corner_rule = true
	_check(one_off == one_before and not one_off.is_empty(), "one body at a corner: the route is as without the rule (%s)" % [one_off])
	# Not stranded: a straight way between two bodies (orthogonal steps, never a squeeze) is found, and bodies on the goal's two corners
	# leave a way in.
	World._relocate(held[0], Vector2i(192, 191))
	World._relocate(held[1], Vector2i(194, 191))
	var between := World.walk_path(Vector2i(193, 189), Vector2i(193, 193), player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
	_check(not between.is_empty() and between.back() == Vector2i(193, 193), "a straight way between two bodies stays open (%d cells)" % between.size())
	for body: GridEntity in held:
		World.despawn(body)
	for each: Array in moved:
		World._relocate(each[0], each[1])
	World._relocate(player, player_was)
	# The walk's own state given up, as a rebuilt body's: later rows read a free body that has walked nothing.
	World.free_drop(player)
	player.free_pos = Vector2(player.tile)
	player.free_way = Vector2.ZERO
	player.free_seen = -1
	player.free_acked = -1
	player.free_view = null
	for key: String in ["headway", "replanned", "held", "at", "click", "goal", "planned", "no_route", "pressed"]:
		_main._free.erase(key)
	_main._free["path"] = []
	_main._free_taken_over(player)


func _test_door_talk() -> void:
	print("
== a click on one behind a shut door walks at him; with a way to the stand cell, as before (935 amended (3)) ==")
	var player := _player()
	var body: GridEntity = null
	for entity: GridEntity in World.get_entities():
		if entity != player and entity.spawned and not entity is Player:
			body = entity
			break
	if player == null or body == null:
		_check(false, "a player and a body")
		return
	var street := Vector2i(152, 230)
	var inside := Vector2i(152, 233)
	World._relocate(body, inside)
	World._relocate(player, street)
	_main._free_taken_over(player)
	var stand: Vector2i = _main._stand_to_talk(body, street)
	var routed := not World.walk_path(World.free_cell(player, Vector2(player.tile)), stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES).is_empty()
	_check(stand != Main.NONE and not routed, "the stand cell beside him inside the hut, %s, has no route (his body shuts the entry)" % stand)
	var closed0 := World.path_closed
	_main._talk_to(player, body)
	var closed_by := World.path_closed - closed0
	var path: Array = _main._free.get("path", [])
	_check(_main._talk_wanted == body and not path.is_empty() and path.back() == inside,
		"the click walks at his own cell %s (%d cells), and the talk is wanted on arrival" % [inside, path.size()])
	_check(closed_by <= Main.TALK_STAND_SEARCH_TILES + 300,
		"the stand cell's search ended at its own bound %d, not the zone's %d (the click closed %d cells in all)" % [Main.TALK_STAND_SEARCH_TILES, World.CLICK_SEARCH_TILES, closed_by])
	# The walk does not open a shut door; the step does (E's "door" command). Every walked talk: two cells off it waits, at the door's step
	# the door is opened, then the talk is let through; with him at the entry (the walk at his cell) and off it (a stand cell inside).
	for him: Vector2i in [inside, Vector2i(150, 233)]:
		World._relocate(body, him)
		var shut: Door = _main._shut_door_in_the_way(street + Vector2i(0, 1), him)
		_check(shut != null and not shut.is_open(), "him at %s: a shut door is in the way from the cell two off %s" % [him, street + Vector2i(0, 1)])
		_main._talk_wanted = body
		_main._talk_until = Time.get_ticks_msec() + 20000
		_main._talk_door_sent = 0
		_main._talk_door_tries = 0
		World._relocate(player, street + Vector2i(0, 1))
		_main._update_talk()
		_check(_main._talk_wanted == body and shut != null and not shut.is_open(), "two cells off, the door shut, the talk waits (not opened, the door not yet touched)")
		World._relocate(player, street + Vector2i(0, 2))
		player.next_move_tick = 0
		_main._talk_door_since = 0
		_main._update_talk()
		_check(shut != null and not shut.is_open(), "at the door's step the walk is given its moment to open the door itself: not yet touched")
		_main._talk_door_since = Time.get_ticks_msec() - Main.TALK_DOOR_WAIT_MSEC - 50
		_main._update_talk()
		_check(shut != null and shut.is_open(), "still shut after its moment (the route ended there): E's own command opens it")
		_main._update_talk()
		_check(_main._talk_wanted == null, "and the talk is let through once it is open")
		if shut != null:
			shut.open = false  # Shut again, as it was laid.
	# A door that will not open (locked, no key): tried three times, the want dropped, the door still shut, nothing more sent.
	World._relocate(body, inside)
	var locked: Door = _main._shut_door_in_the_way(street + Vector2i(0, 2), inside)
	if locked != null:
		locked.lock = "test_key"
		_main._talk_wanted = body
		_main._talk_until = Time.get_ticks_msec() + 20000
		_main._talk_door_tries = 0
		_main._talk_door_since = 0
		World._relocate(player, street + Vector2i(0, 2))
		_main._update_talk()
		_check(_main._talk_wanted == null and not locked.open and _main._talk_door_tries == 0,
			"a locked door he has no key for: the want dropped at once, the door still shut, nothing sent")
		locked.lock = ""
	# A walk of his own (a click elsewhere) drops the want.
	_main._talk_wanted = body
	_main._move_click(player, street)
	_check(_main._talk_wanted == null, "a click elsewhere drops the wanted talk")
	_main._talk_wanted = null
	_main._free["path"] = []
	# In the open, with a way to the stand cell: as before.
	var open_cell := Vector2i(-1, -1)
	for dx in range(-8, -3):
		for dy in range(-2, 3):
			var cell := street + Vector2i(dx, dy)
			if open_cell == Vector2i(-1, -1) and World.is_walkable(cell) and World.get_entity_at(cell) == null:
				open_cell = cell
	if open_cell == Vector2i(-1, -1):
		print("  (no open cell near the street: the unchanged row skipped)")
	else:
		World._relocate(body, open_cell)
		var stand_open: Vector2i = _main._stand_to_talk(body, street)
		_main._talk_to(player, body)
		var way: Array = _main._free.get("path", [])
		_check(stand_open != Main.NONE and not way.is_empty() and way.back() == stand_open and way.back() != open_cell,
			"in the open: the walk is to the stand cell %s beside him, as before (%s)" % [stand_open, way.back() if not way.is_empty() else "none"])
	# A stand cell whose real route needs more than its bound (a small one here): the search is cut, and the click still walks at him and
	# arrives: the bound only bounds the cost, never a click that does nothing.
	if open_cell != Vector2i(-1, -1):
		World._relocate(body, open_cell)
		World._relocate(player, street)
		_main._free_taken_over(player)
		var stand_far: Vector2i = _main._stand_to_talk(body, street)
		var whole := World.walk_path(World.free_cell(player, Vector2(player.tile)), stand_far, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
		var cut_closed0 := World.path_closed
		var cut := World.walk_path(World.free_cell(player, Vector2(player.tile)), stand_far, player, World.PATH_FIRE_EXTRA, 3)
		var needs := World.path_closed - cut_closed0
		_main.talk_stand_search_tiles = 3
		_main._talk_to(player, body)
		_main.talk_stand_search_tiles = Main.TALK_STAND_SEARCH_TILES
		var walk_at: Array = _main._free.get("path", [])
		_check(not whole.is_empty() and cut.is_empty() and not walk_at.is_empty() and walk_at.back() == open_cell,
			"a stand cell %s whose real route (%d cells) needs more than its bound (3): cut, and the click walks at him and arrives at %s" % [
				stand_far, whole.size(), walk_at.back() if not walk_at.is_empty() else "none"])
	_main._talk_wanted = null
	_main._free["path"] = []


## 935 amended (3): how many cells a real stand-cell route ever closes, for a cap on the stand cell's own search (perf's and ui's design).
## A talker at every fifth cell of Umbrage's room, a player starting from the eight ways at 4 and at 10 cells off: the stand cell
## Main._stand_to_talk gives, the route the click plans to it (World.walk_path as _free_route plans it), the cells closed; the worst is
## printed with its talker's cell and the start, and any stand cell with no route is counted (the healer in his entry is one).
func _test_stand_cell_routes() -> void:
	print("
== the cells a stand cell's route closes, Umbrage's lattice (935 amended (3)) ==")
	var player := _player()
	var body: GridEntity = null
	for entity: GridEntity in World.get_entities():
		if entity != player and entity.spawned and not entity is Player:
			body = entity
			break
	var room := Rect2i(140, 185, 96, 56)  # Umbrage's room (165, 185, 71, 56) and the west of it to Hob's hut (152, 233).
	if player == null or body == null:
		_check(false, "a player and a body")
		return
	var routes := 0
	var none := 0
	var worst := {"closed": -1, "talker": Vector2i.ZERO, "start": Vector2i.ZERO, "stand": Vector2i.ZERO, "length": 0}
	var over_cap := 0
	for y in range(room.position.y, room.end.y, 5):
		for x in range(room.position.x, room.end.x, 5):
			var talker := Vector2i(x, y)
			if not World.is_walkable(talker) or World.get_entity_at(talker) != null:
				continue
			World._relocate(body, talker)
			for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				for reach in [4, 10, 20, 32]:
					var start: Vector2i = talker + way * reach
					if not World.is_walkable(start) or World.get_entity_at(start) != null or World.distance(start, talker) <= Main.TALK_REACH:
						continue
					var stand: Vector2i = _main._stand_to_talk(body, start)
					if stand == Main.NONE or stand == start:
						continue
					var c0 := World.path_closed
					var path := World.walk_path(start, stand, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES)
					var closed := World.path_closed - c0
					if path.is_empty():
						none += 1
						continue
					routes += 1
					if closed > Main.TALK_STAND_SEARCH_TILES:
						over_cap += 1
					if closed > int(worst["closed"]):
						worst = {"closed": closed, "talker": talker, "start": start, "stand": stand, "length": path.size()}
	print("  %d stand-cell routes read, %d with no route; the worst closes %d cells (talker %s, from %s, stand cell %s, %d cells long); bound %d" % [
		routes, none, worst["closed"], worst["talker"], worst["start"], worst["stand"], worst["length"], World.CLICK_SEARCH_TILES])
	_check(routes > 100 and int(worst["closed"]) <= World.CLICK_SEARCH_TILES,
		"every stand-cell route that exists closes at most the zone's bound (%d of %d); over the stand bound %d: %d (each falls back to the walk at him)" % [
			worst["closed"], World.CLICK_SEARCH_TILES, Main.TALK_STAND_SEARCH_TILES, over_cap])
	World._relocate(body, Vector2i(152, 233))
	World._relocate(player, Vector2i(149, 231))


## 935 amended (ui's side): a click with no route walks to the cell that comes nearest it and stops, a chase of a target that cannot
## be reached likewise, and replans as it moves. A walkable cell with the eight round it blocked by chests is a pocket no route enters.
func _test_no_route() -> void:
	print("\n== a click with no route walks to the nearest cell and stops (935 amended, ui's side) ==")
	var player := _player()
	if player == null:
		_check(false, "a player")
		return
	var held: GridEntity = World.get_entity_at(OUTSIDE)
	if held != null and held != player:
		World.despawn(held)
	World._relocate(player, OUTSIDE)
	var rings: Array[Dictionary] = []
	var blocks: Array[Chest] = []
	for dx in range(-12, -5):
		for dy in range(-3, 4):
			var centre := OUTSIDE + Vector2i(dx, dy)
			var clear := true
			for ax in range(-1, 2):
				for ay in range(-1, 2):
					var cell := centre + Vector2i(ax, ay)
					if not World.is_walkable(cell) or World.get_entity_at(cell) != null:
						clear = false
			if clear and rings.size() < 2 and (rings.is_empty() or World.distance(rings[0]["centre"], centre) > 4):
				var made: Array[Chest] = []
				for ax in range(-1, 2):
					for ay in range(-1, 2):
						if ax != 0 or ay != 0:
							var chest := _main._spawn({"script": "res://sim/chest.gd", "name": "Ring%d_%d_%d" % [rings.size(), ax, ay], "tile": centre + Vector2i(ax, ay)}) as Chest
							if chest != null:
								made.append(chest)
				blocks.append_array(made)
				rings.append({"centre": centre})
	if rings.size() < 2:
		print("  (no two free pockets near the doorway: skipped)")
		for chest: Chest in blocks:
			World.despawn(chest)
		return
	var pocket: Vector2i = rings[0]["centre"]
	var free := World.free_cell(player, Vector2(player.tile))
	_check(World.walk_path(free, pocket, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES).is_empty(), "the pocket %s has no route in" % pocket)
	_main._free_taken_over(player)
	_main._free_route(player, pocket)
	var path: Array = _main._free.get("path", [])
	_check(not path.is_empty() and not path.has(pocket) and World.distance(path.back(), pocket) <= 2 and World.distance(path.back(), pocket) < World.distance(free, pocket),
		"a click on it walks nearer and stops at %s, two cells off, never in (%d cells)" % [path.back() if not path.is_empty() else "none", path.size()])
	# A click held past FREE_HOLD_SECONDS (ui-design's first click: a 930 ms frame between its press and its release) steers to the cursor
	# by the same plan: the walk the click planned to the cell nearest the pocket is kept, never emptied by a plan with no nearest.
	var own = _main._free_own(player)
	if own != null:
		var controls_was: String = Net.controls
		Net.controls = "mouse"
		_main._free_route(player, pocket)
		_main._free["held"] = true
		_main._free["at"] = Time.get_ticks_msec() - 1000
		_main._free.erase("goal")
		_main._free["click"] = Vector2i(-99999, -99999)  # The cursor has left the clicked cell: a steer.
		_main._test_holding = true
		_main._pick_grid = Vector2(pocket)
		_main._free_intent(player, own)
		var steered: Array = _main._free.get("path", [])
		_check(not steered.is_empty() and not steered.has(pocket) and World.distance(steered.back(), pocket) <= 2,
			"a click held past the hold (a long first frame): the steering plans to the cell nearest the cursor, the walk kept (%d cells, ends %s)" % [
				steered.size(), steered.back() if not steered.is_empty() else "none"])
		# The held replan from the cell that comes nearest finds no way on: it searches once, then not again within the memory.
		World._relocate(player, steered.back())
		_main._free.erase("goal")
		_main._free.erase("no_route")
		_main._free["planned"] = 0
		_main._free["click"] = Vector2i(-99999, -99999)
		var c0 := World.path_closed
		_main._free_intent(player, own)
		var first_closed := World.path_closed - c0
		_main._free["planned"] = 0
		var c1 := World.path_closed
		_main._free_intent(player, own)
		var again_closed := World.path_closed - c1
		_check(first_closed > 0 and again_closed == 0,
			"held over a pocket from the nearest cell: the first replan searches (%d closed), the next within the memory does not (%d closed)" % [first_closed, again_closed])
		# 935 amended (7): a route that only comes near the goal (the nearest cell, 935 amended (1)) is remembered as a plan with no way is: a button
		# held over the pocket from a cell with a way to near it searches once, then not again at the next replan within the memory (it
		# searched every 300 ms, to the bound each time, before this), and the walk is kept.
		World._relocate(player, free)
		_main._free_taken_over(player)
		_main._free["held"] = true
		_main._free["at"] = Time.get_ticks_msec() - 1000
		_main._free["click"] = Vector2i(-99999, -99999)
		_main._test_holding = true
		_main._pick_grid = Vector2(pocket)
		var n0 := World.path_closed
		_main._free_intent(player, own)
		var near_first := World.path_closed - n0
		var near_memory: Dictionary = _main._free.get("no_route", {})
		var near_path: Array = (_main._free.get("path", []) as Array).duplicate()
		_main._free.erase("goal")
		_main._free["planned"] = 0
		var n1 := World.path_closed
		_main._free_intent(player, own)
		var near_again := World.path_closed - n1
		_check(near_first > 0 and bool(near_memory.get("near", false)) and not near_path.is_empty() and near_again == 0 and not (_main._free.get("path", []) as Array).is_empty(),
			"held over the pocket from a cell with a way to near it: the first replan searches (%d closed) and remembers the near route, the next within the memory does not (%d closed), the walk kept (%d cells)" % [near_first, near_again, near_path.size()])
		# A button still down over the very cell clicked is still the click (a long frame or search between press and release): in the
		# open the click's route is kept, never cleared into a straight steer; a cursor moved off the cell is a steer, as ever.
		World._relocate(player, free)
		var open_to := Vector2i(-1, -1)
		for reach in [7, 6, 5, 8]:
			for way: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var cell: Vector2i = free + way * reach
				if open_to == Vector2i(-1, -1) and World.is_walkable(cell) and World.get_entity_at(cell) == null and World._line_clear(free, cell, cell, player):
					open_to = cell
		if open_to != Vector2i(-1, -1):
			_main._free_route(player, open_to)
			var planned_open: int = (_main._free.get("path", []) as Array).size()
			_main._free["held"] = true
			_main._free["at"] = Time.get_ticks_msec() - 1000
			_main._test_holding = true
			_main._pick_grid = Vector2(open_to)
			_main._free_intent(player, own)
			var kept_open: int = (_main._free.get("path", []) as Array).size()
			_check(planned_open > 0 and kept_open > 0, "held over the cell clicked: the click's route is kept (%d cells planned, %d after)" % [planned_open, kept_open])
			_main._free["at"] = Time.get_ticks_msec() - 1000
			_main._pick_grid = Vector2(open_to) + Vector2(3, 0)
			_main._free_intent(player, own)
			_check((_main._free.get("path", []) as Array).is_empty(), "the cursor moved off the clicked cell: the hold steers, the route cleared (straight at the cursor)")
		else:
			print("  (no open cell to try the held click on: skipped)")
		# A click whose search is slow (the pocket's: the zone's bound searched dry): its time is taken when its route is ready, so the
		# search is no hold; released 100 ms on it walks; held on over the same cell it still walks and does not steer.
		World._relocate(player, free)
		_main._test_holding = false
		_main._free["held"] = false
		var t_before := Time.get_ticks_msec()
		_main._free_route(player, pocket)
		var t_after := Time.get_ticks_msec()
		var stamped := int(_main._free["at"])
		_check(t_after - t_before >= 5 and t_after - stamped <= 15 and stamped - t_before >= (t_after - t_before) - 15,
			"the click's time is taken when its route is ready (a %d ms search: stamped %d ms after the press, %d ms before the end)" % [t_after - t_before, stamped - t_before, t_after - stamped])
		_main._free["held"] = true
		_main._test_holding = true
		_main._pick_grid = Vector2(pocket)
		OS.delay_msec(100)
		_main._test_holding = false
		var released_way: Vector2 = _main._free_intent(player, own)
		_check(not (_main._free.get("path", []) as Array).is_empty() and released_way != Vector2.ZERO, "released 100 ms on, the click walks (%d cells, way %s)" % [(_main._free.get("path", []) as Array).size(), released_way])
		_main._free_route(player, pocket)
		_main._free["held"] = true
		_main._free["at"] = Time.get_ticks_msec() - 600
		_main._test_holding = true
		_main._pick_grid = Vector2(pocket)
		var held_way: Vector2 = _main._free_intent(player, own)
		_check(not (_main._free.get("path", []) as Array).is_empty() and held_way != Vector2.ZERO, "held past the hold over the same cell, it still walks and does not steer (%d cells)" % (_main._free.get("path", []) as Array).size())
		_main._test_holding = false
		_main._free["held"] = false
		Net.controls = controls_was
	else:
		print("  (no own free body here: the held-click steering row skipped)")
	# A target that cannot be reached, then moves: its chase walks to the cell nearest it, and plans again as it moves.
	var foe := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "RouteImp", "tile": pocket}) as Monster
	if foe != null:
		foe.sight_range = 0
		_main._free["chase"] = foe
		_main._free["chase_tile"] = Vector2i(-99999, -99999)
		_main._free["chase_shove"] = false
		_main._free["chase_sent"] = Time.get_ticks_msec()  # (A chase as _free_chase_begin makes it: its order not resent here.)
		_main._free_chase(player, Vector2(free))
		var first: Array = (_main._free.get("path", []) as Array).duplicate()
		_check(not first.is_empty() and World.distance(first.back(), pocket) <= 2, "a chase of one in the pocket walks to the cell nearest it (%s)" % [first.back() if not first.is_empty() else "none"])
		var second_at: Vector2i = rings[1]["centre"]
		World._relocate(foe, second_at)
		_main._free_chase(player, Vector2(free))
		var second: Array = _main._free.get("path", [])
		_check(not second.is_empty() and World.distance(second.back(), second_at) <= 2 and second.back() != first.back(),
			"it moves to the other pocket: the route is planned again to the cell nearest that (%s)" % [second.back() if not second.is_empty() else "none"])
		_main._free["chase"] = null
		World.despawn(foe)
	# The cap ends the search early: "nearest" is then the nearest cell the search reached, so the walk goes toward the goal and stops
	# short of it, never away: a far goal under a tiny bound ends no farther from it than the start, and short of it.
	var far := Vector2i.ZERO
	for reach in [60, 50, 45, 40]:
		for way: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if far == Vector2i.ZERO and World.is_walkable(free + way * reach) and World.get_entity_at(free + way * reach) == null:
				far = free + way * reach
	if far == Vector2i.ZERO:
		print("  (no free far cell to try a short bound on: skipped)")
	else:
		var stopped := World.walk_path(free, far, player, World.PATH_FIRE_EXTRA, 150, true)
		_check(not stopped.is_empty() and stopped.back() != far and World.distance(stopped.back(), far) <= World.distance(free, far),
			"a bound that ends the search early: toward %s and stopped short at %s, no farther from it than the start (%d to %d)" % [
				far, stopped.back() if not stopped.is_empty() else "none", World.distance(free, far), World.distance(stopped.back(), far) if not stopped.is_empty() else -1])
	# Rolf's stand as Umbrage lays it (the wilds' M2, counter row 196): a click from the street on his own cell has a route (round the
	# counter to his side), so this is a walk-round, not a nearest: it ends at his cell, once, and never farther from it than it began.
	var rolf_cell := Vector2i(203, 196)
	var street := Vector2i(203, 201)
	if World.is_walkable(rolf_cell) and World.is_walkable(street) and World.get_entity_at(street) == null:
		World._relocate(player, street)
		var from_street := World.free_cell(player, Vector2(player.tile))
		_main._free_taken_over(player)
		_main._free_route(player, rolf_cell)
		var to_rolf: Array = _main._free.get("path", [])
		var routed := not World.walk_path(from_street, rolf_cell, player, World.PATH_FIRE_EXTRA, World.CLICK_SEARCH_TILES).is_empty()
		_check(routed and not to_rolf.is_empty() and to_rolf.back() == rolf_cell,
			"a click from the street (%s) on the cell behind Rolf's counter %s is a walk-round: a route exists and the walk ends at it (%d cells, from %d off)" % [
				street, rolf_cell, to_rolf.size(), World.distance(from_street, rolf_cell)])
	else:
		print("  (the wilds' M2 cells are not floor here: Rolf's counter row skipped)")
	_main._free["path"] = []
	for chest: Chest in blocks:
		World.despawn(chest)


## Every zone the game loads (Level.names(), and each regenerating level's
## generations 1-8), every route a click can ask for: from the level's
## starts, its link cells and a lattice of walkable cells, to every free
## walkable cell on a lattice within CLICK_REACH. Each route that exists
## closes at most half of CLICK_SEARCH_TILES (so the bound, which stops only
## at itself, never cuts one, with room for maps to change); past half, the
## row fails and names the route, and the bound is raised before a click is
## ever cut. The worst of each zone printed.
func _test_click_routes_agree() -> void:
	print("\n== every route a click can ask for, in every zone, closes under half the bound (935) ==")
	var half := World.CLICK_SEARCH_TILES / 2
	var zones: Array[Dictionary] = []
	for level_name: String in Level.names():
		if not Level.playable(level_name) or level_name in Level.DEV_LEVELS or (level_name in FAR_ZONES) != _far():
			continue
		if Regen.marked(level_name):
			for generation in range(1, 9):
				zones.append({"level": level_name, "generation": generation})
		else:
			zones.append({"level": level_name, "generation": 0})
	var routes := 0
	var over: Array[String] = []
	var worst := {"closed": -1}
	var started := Time.get_ticks_msec()
	for zone: Dictionary in zones:
		var level_name: String = zone["level"]
		if int(zone["generation"]) > 0:
			# A generation as the game lays it, registered in memory under a name
			# of its own (never the shared overlay).
			var made := Regen.generate(level_name, int(zone["generation"]))
			level_name = "click_%s_%d" % [zone["level"], int(zone["generation"])]
			Level.register(level_name, made["layout"], made["height"], made["config"])
		if not _main.load_map(level_name):
			over.append("%s did not load" % level_name)
			continue
		await get_tree().process_frame
		var floor := World.floor_cells()
		var row := _zone_worst(level_name, floor)
		routes += int(row["routes"])
		var named := "%s%s" % [zone["level"], (" generation %d" % int(zone["generation"])) if int(zone["generation"]) > 0 else ""]
		print("  %s: %d floor cells, %d routes from %d starts; worst %d closed (%s -> %s, %d cells, %.1f ms)%s" % [
			named, floor.size(), row["routes"], row["starts"], row["closed"], row["from"], row["to"], row["length"], row["ms"],
			"; its whole floor is under the bound" if floor.size() < World.CLICK_SEARCH_TILES else ""])
		if int(row["closed"]) > half:
			over.append("%s: %s -> %s closed %d" % [named, row["from"], row["to"], row["closed"]])
		if int(row["closed"]) > int(worst["closed"]):
			worst = row.duplicate()
			worst["zone"] = named
	_check(zones.size() >= (FAR_ZONES.size() if _far() else 5) and routes > 10000, "%d zones read, %d routes, in %.1f s" % [zones.size(), routes, (Time.get_ticks_msec() - started) / 1000.0])
	_check(over.is_empty(), "every route that exists closes at most %d (half the bound %d); the worst %d, %s %s -> %s (%s)" % [
		half, World.CLICK_SEARCH_TILES, worst.get("closed", -1), worst.get("zone", "-"), worst.get("from", "-"), worst.get("to", "-"), over])
	_main.load_map("test_room")


## One zone's worst route: the cells closed by the costliest route that
## exists from its starts to the lattice within CLICK_REACH (find_path
## uncapped: a capped search is the same search, stopped at the bound).
func _zone_worst(level_name: String, floor: Array[Vector2i]) -> Dictionary:
	var starts: Array[Vector2i] = []
	var level := Level.load_level(level_name)
	for start: Variant in level.get("starts", []):
		if start is Vector2i and World.is_walkable(start):
			starts.append(start)
	for link: Variant in level.get("terrain", {}).get("links_at", []):
		if link is Vector2i:
			for direction: Vector2i in World.DIRECTIONS:
				if World.is_walkable(link + direction) and World.is_free(link + direction):
					starts.append(link + direction)
					break
	for cell: Vector2i in floor:
		if posmod(cell.x, START_STRIDE) == 0 and posmod(cell.y, START_STRIDE) == 0 and World.is_free(cell):
			starts.append(cell)
	var out := {"routes": 0, "starts": starts.size(), "closed": 0, "from": "-", "to": "-", "length": 0, "ms": 0.0}
	var stride := TARGET_STRIDE if floor.size() >= WIDE_FLOOR else SMALL_STRIDE
	for start: Vector2i in starts:
		for dy in range(-CLICK_REACH, CLICK_REACH + 1, stride):
			for dx in range(-CLICK_REACH, CLICK_REACH + 1, stride):
				var goal := start + Vector2i(dx, dy)
				if goal == start or not World.is_walkable(goal) or not World.is_free(goal):
					continue
				var c0 := World.path_closed
				var t := Time.get_ticks_usec()
				var path := World.find_path(start, goal, true)
				if path.is_empty():
					continue
				out["routes"] += 1
				var closed := World.path_closed - c0
				if closed > int(out["closed"]):
					out["closed"] = closed
					out["from"] = start
					out["to"] = goal
					out["length"] = path.size()
					out["ms"] = (Time.get_ticks_usec() - t) / 1000.0
	return out


## What [param search] returns, the cells World's searches closed doing it
## (World.path_closed), and its ms.
func _closed(search: Callable) -> Dictionary:
	var c0 := World.path_closed
	var t := Time.get_ticks_usec()
	var path: Array[Vector2i] = search.call()
	return {"path": path, "closed": World.path_closed - c0, "ms": (Time.get_ticks_usec() - t) / 1000.0}


## Every level Level.load_level has read so far, all names together (Level.loads counts them by name, 853 amended (21)).
static func _level_reads() -> int:
	var total := 0
	for count: int in Level.loads.values():
		total += count
	return total


## A client's first press reads no level again (943; perf's click probe 2b on the Lenovo: a click on
## Rolf at his stall, _counters_of, and one on open ground, remains_at -> throne_at -> _zone_level,
## each read the wilds' whole level from its files once, ~400 ms). Asked as a client (Net.mode
## CLIENT; World.zone unnamed there), with the wilds the level in play: the stalls' counter cells
## as the level's own buildings give them, no throne, altar or remains on the street, the rooms the
## level's, and Level.loads unchanged. Across zones (wilds, then the throne's zone, then the wilds
## again) each answer is its own zone's, none left from the zone before. A builder's change while
## standing there (a terrain message with a stall taken out) shows at the next ask.
func _test_first_click_reads_no_level() -> void:
	print("
== a client's first press reads no level again (943) ==")
	var kept_mode: int = Net.mode
	_check(_main.load_map("wilds"), "the wilds load")
	var wilds_read := Level.load_level("wilds")
	var stalls := _counter_cells_of(wilds_read)
	_check(stalls.has(Vector2i(203, 197)), "the wilds' own buildings lay a counter at Rolf's stall (203, 197) (%d counter cells)" % stalls.size())
	_main._counter_cells.clear()
	_main._zone_levels.clear()
	_main._rooms_read.clear()
	Net.mode = Net.Mode.CLIENT
	var loads := _level_reads()
	var counters: Dictionary = _main._counters_of("wilds")
	var street := Vector2i(222, 223)
	_check(counters.keys().size() == stalls.size() and counters.keys().all(func(cell: Vector2i) -> bool: return stalls.has(cell)),
		"_counters_of(the wilds) from the level in play: the same %d cells" % stalls.size())
	_check(_main.throne_at("wilds", street).is_empty() and _main.remains_at(street) == null and _main.knights_altar("wilds") == Rect2i(),
		"on the street %s: no throne, no remains, no altar" % street)
	_check(_main._zone_level("wilds").is_empty(), "the wilds' _zone_level: {} outdoors, as the server's")
	_check(_main._rooms_of("wilds") == wilds_read.get("rooms", {}), "the wilds' rooms: the level's own")
	_check(_level_reads() == loads, "and no level read again for any of it (level reads %d -> %d)" % [loads, _level_reads()])
	Net.mode = kept_mode
	var throne_zone: String = THRONE_ZONE
	_check(_main.load_map(throne_zone), "%s loads (the throne's zone)" % throne_zone)
	var throne := Rect2i()
	for building: Dictionary in _main.level.get("buildings", []):
		if str(building.get("slot", "")) == _main.THRONE_SLOT:
			throne = building["rect"]
	_check(throne != Rect2i(), "%s's level lays a throne (%s)" % [throne_zone, throne])
	Net.mode = Net.Mode.CLIENT
	loads = _level_reads()
	_check(not _main.throne_at(throne_zone, throne.position).is_empty(), "standing in %s, throne_at finds its throne at %s" % [throne_zone, throne.position])
	_check(_main._zone_level(throne_zone) == _main.level, "its _zone_level is the level in play")
	_check(_level_reads() == loads, "and no level read again (level reads %d -> %d)" % [loads, _level_reads()])
	Net.mode = kept_mode
	_check(_main.load_map("wilds"), "back to the wilds")
	Net.mode = Net.Mode.CLIENT
	loads = _level_reads()
	counters = _main._counters_of("wilds")
	_check(counters.keys().size() == stalls.size() and _main.throne_at("wilds", throne.position).is_empty() and _main._zone_level("wilds").is_empty(),
		"back in the wilds: its own counters (%d cells), no throne at %s, {} for its _zone_level" % [counters.size(), throne.position])
	_check(_level_reads() == loads, "and no level read again (level reads %d -> %d)" % [loads, _level_reads()])
	# A builder's change, as a client gets it (_on_terrain): the wilds sent with Rolf's stall taken out.
	var was_registered: Dictionary = Level._registered.get("wilds", {})
	var made := Level.source("wilds")
	var config: Dictionary = (made["config"] as Dictionary).duplicate(true)
	var buildings: Array = config.get("buildings", [])
	config["buildings"] = buildings.filter(func(each: Variant) -> bool:
		return not (each is Dictionary and str(each.get("slot", "")) == "building.market_stall" and each.get("at") is Array
			and Vector2i(int(each["at"][0]), int(each["at"][1])) == Vector2i(203, 197)))  # JSON's numbers are floats.
	_check((config["buildings"] as Array).size() == buildings.size() - 1, "a terrain message for the wilds without the stall at (203, 197)")
	var message := {"name": "wilds", "layout": (made["layout"] as Image).save_png_to_buffer(), "config": config}
	if made.get("height") is Image:
		message["height"] = (made["height"] as Image).save_png_to_buffer()
	if made.get("relief") is Image:
		message["relief"] = (made["relief"] as Image).save_png_to_buffer()
	_main._on_terrain(message)
	counters = _main._counters_of("wilds")
	_check(not counters.has(Vector2i(203, 197)) and not counters.is_empty(),
		"the next ask after it: no counter at (203, 197), the other stall's still there (%d cells)" % counters.size())
	Net.mode = kept_mode
	Level.unregister("wilds")
	if not was_registered.is_empty():
		Level._registered["wilds"] = was_registered
	_main._counter_cells.clear()
	_check(_main._load_level("wilds") and _main._counters_of("wilds").has(Vector2i(203, 197)), "the message's level forgotten and read again: the stall is back")


## The counter cells (Main.COUNTERS) laid by [param read]'s buildings, as _counters_of reads them.
func _counter_cells_of(read: Dictionary) -> Dictionary:
	var cells := {}
	for each: Variant in read.get("buildings", []):
		if each is Dictionary and str(each.get("slot", "")) in _main.COUNTERS:
			var rect: Variant = Level.building_rect(each)
			if rect is Rect2i:
				for y in range((rect as Rect2i).position.y, (rect as Rect2i).end.y):
					for x in range((rect as Rect2i).position.x, (rect as Rect2i).end.x):
						cells[Vector2i(x, y)] = true
	return cells


func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			return entity
	return null


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  PASS  " + label)
	else:
		_failures += 1
		print("  FAIL  " + label)


## ui-design's joined run of the healer's window (11-16, ui-route's rows): "too far away" under Buy with the player one cell from Hob (150,233) inside
## his hut, 15 s on. The server's barter look is answered by World.in_person (PERSON_REACH 3 and line of sight from the player's cell as the SERVER holds
## it), and the client opens the window on its own cell, a step or two ahead. These are the sight lines into his bench cell from the cells the walk
## in passes: the door cell (152,232) and the street cell before it are out of sight of him, so a look sent as the window opens there is refused.
func _test_hut_sight() -> void:
	print("
== Hob's hut: from which cells of the walk in he is in person (the barter look's answer) ==")
	var hob := Vector2i(150, 233)
	var rows: Array[String] = []
	var seen_from: Dictionary = {}
	for cell: Vector2i in [Vector2i(152, 229), Vector2i(152, 230), Vector2i(152, 231), Vector2i(152, 232), Vector2i(152, 233), Vector2i(151, 233)]:
		var in_reach := World.distance(cell, hob) <= World.PERSON_REACH
		var sight := World.has_line_of_sight(cell, hob)
		seen_from[cell] = in_reach and sight
		rows.append("%s %s%s" % [cell, "reach" if in_reach else "far", " sight" if sight else " no sight"])
	print("  %s" % [rows])
	_check(bool(seen_from[Vector2i(151, 233)]) and bool(seen_from[Vector2i(152, 233)]), "inside the hut, beside him, he is in person (%s)" % [rows])
	var first_out := ""
	for cell: Vector2i in [Vector2i(152, 231), Vector2i(152, 232)]:
		if World.distance(cell, hob) <= World.PERSON_REACH and not bool(seen_from[cell]):
			first_out += "%s " % cell
	print("  in reach and out of his sight: %s" % ("none" if first_out.is_empty() else first_out))


## Wood at the hut's door (economy's package; the coordinator's ruling, 11-16): a healer's rack the "huts" message tells ("rack": [laid, need] in
## bundles, "rack_cell"), the click on its cell lays the wood he carries (the "hut_give" command, no count), at once within two cells, else on
## arrival; the count is "L of M" within two cells. Nothing, no click and no count, while the server tells no rack (the switch off, the hut
## standing, an older server). The cell here is the fixture's, as the server would send it.
func _test_rack_click() -> void:
	print("
== a click on a healer's rack lays the wood he carries (wood at the hut's door) ==")
	var player := _player()
	if player == null:
		return
	var hut := "wilds/healers_hut@152,232"
	var cell := Vector2i(151, 231)
	var beside := Vector2i(151, 229)
	var far := Vector2i(151, 226)
	var controls_was: String = Net.controls
	Net.controls = "click"
	var hut_was: Variant = _main.hut_states.get(hut)
	var stock: Array = player.slots.duplicate()
	var empty: Array = stock.duplicate()
	var carrying: Array = stock.duplicate()
	for slot: int in Items.CARRIED:
		empty[slot] = ""
	carrying.assign(empty)
	carrying[Items.CARRIED - 1] = Main.RACK_WOOD  # The pack's last square.
	_main._free_taken_over(player)
	_main.hut_states[hut] = {"state": "ruin", "level": 0, "rack": [0, 2], "rack_cell": [cell.x, cell.y]}
	World.set_slots(player, empty)
	World._relocate(player, beside)
	_main.rack_gives.clear()
	_check(not _main._rack_click(player, cell) and _main.rack_gives.is_empty(), "carrying nothing, the click on the rack is the ordinary one: nothing laid")
	World.set_slots(player, carrying)
	_check(_main._rack_click(player, cell) and _main.rack_gives == [hut], "carrying a bundle, two cells off: the click lays at once, once (%s)" % [_main.rack_gives])
	_check(not _main._rack_click(player, cell + Vector2i(1, 0)) and _main.rack_gives.size() == 1, "a click beside the rack's cell lays nothing")
	# From afar: it walks, and lays when the route is walked out and the rack still wants it.
	_main.rack_gives.clear()
	World._relocate(player, far)
	_main._free_taken_over(player)
	_check(_main._rack_click(player, cell) and _main.rack_gives.is_empty() and not _main._rack_wanted.is_empty() and not (_main._free.get("path", []) as Array).is_empty(),
		"five cells off: the click walks (%d cells) and lays nothing yet" % (_main._free.get("path", []) as Array).size())
	World._relocate(player, beside)
	_main._free["path"] = []
	_main._update_rack()
	_check(_main.rack_gives == [hut] and _main._rack_wanted.is_empty(), "walked out beside it, it lays once (%s)" % [_main.rack_gives])
	# A walk cut off short of reach, a rack filled or taken down on the way: nothing is laid.
	_main.rack_gives.clear()
	World._relocate(player, far)
	_main._free_taken_over(player)
	_main._rack_click(player, cell)
	_main._free["path"] = []
	_main._update_rack()
	_check(_main.rack_gives.is_empty() and _main._rack_wanted.is_empty(), "the walk ended out of reach (cut off): nothing laid")
	_main._free_taken_over(player)
	_main._rack_click(player, cell)
	_main.hut_states[hut] = {"state": "disrepair", "level": 0}
	World._relocate(player, beside)
	_main._free["path"] = []
	_main._update_rack()
	_check(_main.rack_gives.is_empty(), "the rack gone on the way (a mend begun: the field absent): nothing laid")
	_main.hut_states[hut] = {"state": "ruin", "level": 0, "rack": [0, 2], "rack_cell": [cell.x, cell.y]}
	World._relocate(player, far)
	_main._free_taken_over(player)
	_main.rack_gives.clear()
	_main._rack_click(player, cell)
	World.set_slots(player, empty)
	World._relocate(player, beside)
	_main._free["path"] = []
	_main._update_rack()
	_check(_main.rack_gives.is_empty(), "the wood gone from his hands on the way: nothing laid")
	World.set_slots(player, carrying)
	# The count: within two cells while the rack is told, "L of M" in bundles; none beyond, none with no rack told (an older server), none when full.
	_main.hut_states[hut] = {"state": "ruin", "level": 0, "rack": [1, 2], "rack_cell": [cell.x, cell.y]}
	World._relocate(player, beside)
	var view: Dictionary = _main.rack_count_view(player)
	_check(str(view.get("text", "")) == "1 of 2" and view.get("cell") == cell, "within two cells: the count reads '1 of 2' over the rack's cell (%s)" % [view])
	World._relocate(player, far)
	_check(_main.rack_count_view(player).is_empty(), "five cells off: no count")
	World._relocate(player, beside)
	_main.hut_states[hut] = {"state": "ruin", "level": 0}
	_main.rack_gives.clear()
	_check(_main.rack_count_view(player).is_empty() and _main.racks_told().is_empty() and not _main._rack_click(player, cell) and _main.rack_gives.is_empty(),
		"no rack told (an older server, the switch off, the hut standing): no count and the click is the ordinary one, nothing laid")
	_main.hut_states[hut] = {"state": "ruin", "level": 0, "rack": [2, 2], "rack_cell": [cell.x, cell.y]}
	_check(_main.racks_told().is_empty() and _main.rack_count_view(player).is_empty() and not _main._rack_click(player, cell), "a rack at its bundles (full) shows nothing and takes no click")
	if hut_was == null:
		_main.hut_states.erase(hut)
	else:
		_main.hut_states[hut] = hut_was
	World.set_slots(player, stock)
	_main._rack_wanted = {}
	_main._free["path"] = []
	Net.controls = controls_was
