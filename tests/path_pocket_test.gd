extends Node
## 985's pocket check (World._goal_walled, WALLED_CHECK_AT; the coordinator's TASK 55): a search whose
## goal is walled in ends at WALLED_CHECK_AT closed tiles, and gives every search the same answer it
## gave without the check. Moved out of tests/path_bound_test (TASK 81), which ran past land.sh's
## 220 s warning once these rows came: 3000 searches both ways on each of the wilds, the castle and
## the barrow, then 985's named rows.
## Run it with tests/run.ps1 or tests/run.sh.

var _failures := 0
var _main: Node


func _ready() -> void:
	World.set_process(false)
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(17913)
	Net.companions = false
	Net.map_name = "wilds"
	Net.state_path = ""
	Level.overlay_dir = ports.scratch("path_pocket_overlay/")
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	for map in ["wilds", "castle", "barrow"]:
		_main.load_map(map)
		World.enter_named(map)
		_test_pocket_same(map)
	_test_pocket_rows()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## 985's pocket check (World._goal_walled, WALLED_CHECK_AT): the same searches with it on and off
## (World.pocket_check) give the same answer, cell for cell, on [param map]: random starts and goals, near and
## far, bodies at random and rings of them round goals (all of a goal's neighbours but none, one or two),
## with and without ignore (a body, a player), doors opened or not, bounded (300, 1000, Heel's 24000) and
## unbounded (near goals: a walled one unbounded closes the whole zone without the check).
func _test_pocket_same(map: String) -> void:
	print("== %s: the pocket check changes no search's answer ==" % map)
	var cells: Array[Vector2i] = []
	for cell in World.floor_cells():
		if World.is_walkable(cell) and not World._occupancy.has(cell):
			cells.append(cell)
	cells.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map) + 55
	var body := GridEntity.new()
	var other := GridEntity.new()
	var him := Player.new()
	var doors := World.get_doors().size()
	var links := World.fields.link_cells.size()
	var one_way := 0
	var heights := 0
	for cell in cells:
		for way in 4:
			var n: Vector2i = cell + World.DIRECTIONS[way]
			if World.is_walkable(n) and World.elevation_at(n) != World.elevation_at(cell):
				heights += 1
		for way in 8:
			var d: Vector2i = World.DIRECTIONS[way]
			if World._path_step(cell, way) != World.PATH_STEP_BLOCKED and World.is_walkable(cell + d) \
					and World._path_step(cell + d, (way + 2) % 4 if way < 4 else 4 + (way - 4 + 2) % 4) == World.PATH_STEP_BLOCKED:
				one_way += 1
	var pairs := 0
	var differ := 0
	var found := 0
	var ended := 0
	var placed: Array[Vector2i] = []
	var tries := 0
	while pairs < 3000 and tries < 30000:
		tries += 1
		var from: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var to: Vector2i
		if rng.randf() < 0.6:
			to = from + Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12))
		else:
			to = cells[rng.randi_range(0, cells.size() - 1)]
		if to == from or not World.is_walkable(to):
			continue
		for at in placed:
			World._occupancy.erase(at)
		placed.clear()
		# Bodies: a scatter round the goal, and often a ring with none, one or two gaps.
		for k in rng.randi_range(0, 12):
			var at := to + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-4, 4))
			if at != from and at != to and World.is_walkable(at) and not World._occupancy.has(at):
				World._occupancy[at] = body if rng.randf() < 0.8 else other
				placed.append(at)
		if rng.randf() < 0.5:
			var gaps := rng.randi_range(0, 2)
			var ring: Array[Vector2i] = []
			for d: Vector2i in World.DIRECTIONS:
				var at := to + d
				if at != from and World.is_walkable(at) and not World._occupancy.has(at):
					ring.append(at)
			for k in gaps:
				if not ring.is_empty():
					ring.remove_at(rng.randi_range(0, ring.size() - 1))
			for at in ring:
				World._occupancy[at] = body
				placed.append(at)
		var ignore: GridEntity = [null, null, body, other, him][rng.randi_range(0, 4)]
		var opens := rng.randf() < 0.75
		var near := World.distance(from, to) <= 16
		var bound: int = [300, 1000, Heel.STEP_SEARCH_TILES, 0][rng.randi_range(0, 3 if near else 2)]
		var occ_ok := rng.randf() < 0.5
		var fire := World.PATH_FIRE_AVOID if rng.randf() < 0.5 else World.PATH_FIRE_EXTRA
		var was := World.walled_ends
		World.pocket_check = true
		var on := World.find_path(from, to, occ_ok, ignore, bound, false, {}, opens, fire)
		ended += World.walled_ends - was
		World.pocket_check = false
		var off := World.find_path(from, to, occ_ok, ignore, bound, false, {}, opens, fire)
		World.pocket_check = true
		pairs += 1
		found += 0 if on.is_empty() else 1
		if on != off:
			differ += 1
			if differ <= 3:
				print("    %s to %s (ignore %s, doors %s, bound %d): on %d cells, off %d" % [from, to, ignore, opens, bound, on.size(), off.size()])
	for at in placed:
		World._occupancy.erase(at)
	body.free()
	other.free()
	him.free()
	_check(pairs >= 3000 and differ == 0 and ended >= 50 and found >= 500,
		"%d searches both ways (%d found, %d ended by the check), %d answers differ; the map's doors %d, link cells %d, height steps %d, one-way steps %d" % [
			pairs, found, ended, differ, doors, links, heights, one_way])


## 985's named rows (TASK 55): on the wilds, her HOLD cell's ring at the pond (221,227) walled by a body on its one
## way in, (220,227): the search ends empty within WALLED_CHECK_AT + POCKET_TILES closed, as the unbounded
## search; a goal reached only round a detour of more than WALLED_CHECK_AT closed tiles is found, the same
## path; and a one-way step (forward open, backward blocked) on each side: a goal entered by it is found, a goal
## left only by it is walled.
func _test_pocket_rows() -> void:
	print("== 985: a walled goal ends early; a long detour is still found; one-way steps by the forward rule ==")
	_main.load_map("wilds")
	World.enter_named("wilds")
	var body := GridEntity.new()
	var her := Vector2i(220, 228)
	var goal := Vector2i(221, 227)
	World._occupancy[Vector2i(222, 227)] = body  # He.
	World._occupancy[Vector2i(220, 227)] = body  # The boar, on its one way in.
	var closed := World.path_closed
	var t0 := Time.get_ticks_usec()
	var on := World.find_path(her, goal, true, null, Heel.STEP_SEARCH_TILES, false, {}, true, World.PATH_FIRE_AVOID)
	var on_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var on_closed := World.path_closed - closed
	World.pocket_check = false
	closed = World.path_closed
	t0 = Time.get_ticks_usec()
	var off := World.find_path(her, goal, true, null, Heel.STEP_SEARCH_TILES, false, {}, true, World.PATH_FIRE_AVOID)
	var off_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var off_closed := World.path_closed - closed
	World.pocket_check = true
	_check(on.is_empty() and off.is_empty() and on_closed <= World.WALLED_CHECK_AT + World.POCKET_TILES,
		"her HOLD cell (221,227) walled (he east, a body on (220,227)): none either way; closed %d (%.1f ms) with the check, %d (%.1f ms) without" % [
			on_closed, on_ms, off_closed, off_ms])
	World._occupancy.erase(Vector2i(220, 227))
	var open := World.find_path(her, goal, true, null, Heel.STEP_SEARCH_TILES, false, {}, true, World.PATH_FIRE_AVOID)
	_check(open.size() == 2, "(220,227) clear: her way in, two cells (%s)" % [open])
	World._occupancy.erase(Vector2i(222, 227))
	# A detour: from the bank's west side to its east, round the water, more than WALLED_CHECK_AT closed.
	var detour_from := Vector2i.ZERO
	var detour_to := Vector2i.ZERO
	var detour_closed := 0
	var same := false
	for cell in World.floor_cells():
		if detour_closed > World.WALLED_CHECK_AT + World.POCKET_TILES or not World.is_walkable(cell) or cell.x % 3 != 0 or cell.y % 3 != 0:
			continue
		for d: Vector2i in [Vector2i(6, 0), Vector2i(0, 6), Vector2i(6, 6)]:
			var to := cell + d
			if not World.is_walkable(to) or World._occupancy.has(to) or World._occupancy.has(cell):
				continue
			closed = World.path_closed
			var a := World.find_path(cell, to, true, null, 0, false, {}, true, World.PATH_FIRE_AVOID)
			var c := World.path_closed - closed
			if not a.is_empty() and c > World.WALLED_CHECK_AT + World.POCKET_TILES and a.size() > 12:
				World.pocket_check = false
				var b := World.find_path(cell, to, true, null, 0, false, {}, true, World.PATH_FIRE_AVOID)
				World.pocket_check = true
				detour_from = cell
				detour_to = to
				detour_closed = c
				same = a == b
				break
	_check(detour_closed > World.WALLED_CHECK_AT + World.POCKET_TILES and same,
		"a goal 6 cells off reached only round a detour (%s to %s, %d tiles closed): found, the same path both ways" % [detour_from, detour_to, detour_closed])
	# One-way steps (none on the wilds, the castle or the barrow: each step open one way is open the other):
	# one made here in the search's own step cache (World._grid_steps, what find_path reads), the step from b
	# back into a closed, a into b open; every other way into each walled by bodies.
	var a := Vector2i(196, 214)
	var b := a + Vector2i(1, 0)
	var at_b := ((b.y - World._grid_rect.position.y) * World._grid_rect.size.x + b.x - World._grid_rect.position.x) * 8
	World._path_step(b, 2)
	var kept: int = World._grid_steps[at_b + 2]
	World._grid_steps[at_b + 2] = World.PATH_STEP_BLOCKED + 1  # b -> a (west) closed.
	var ring: Array[Vector2i] = []
	for e: Vector2i in World.DIRECTIONS:
		for at: Vector2i in [a + e, b + e]:
			if at != a and at != b and World.is_walkable(at) and not World._occupancy.has(at) and not ring.has(at):
				ring.append(at)
	for at in ring:
		World._occupancy[at] = body
	var ins: Array = []
	for check: bool in [true, false]:
		World.pocket_check = check
		ins.append(World.find_path(a, b, false, null, Heel.STEP_SEARCH_TILES, false, {}, true))
		ins.append(World.find_path(b, a, false, null, Heel.STEP_SEARCH_TILES, false, {}, true))
	World.pocket_check = true
	var into_b := World._goal_walled(a, b, null, true, {}, 0, World.fields.link_cells, false)
	var into_a := World._goal_walled(b, a, null, true, {}, 0, World.fields.link_cells, false)
	# The step out of the goal reversed (the rule not kept): b's own step west, closed, would wall b off from a.
	var reversed_says := World._path_step(b, 2) == World.PATH_STEP_BLOCKED
	for at in ring:
		World._occupancy.erase(at)
	World._grid_steps[at_b + 2] = kept
	_check(World._path_step(a, 0) != World.PATH_STEP_BLOCKED and ins[0] == [b] and ins[2] == [b] and not into_b and reversed_says,
		"a one-way step %s -> %s: into %s found both ways (%s), not walled by the forward rule, where the step out reversed would say walled" % [a, b, b, ins[0]])
	_check(ins[1].is_empty() and ins[3].is_empty() and into_a,
		"and %s, entered only by the closed step from %s: walled by the forward rule, none both ways" % [a, b])
	body.free()
