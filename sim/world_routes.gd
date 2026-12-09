class_name WorldRoutes
extends RefCounted
## Routing between areas over the world map, for the world tick to move
## groups from one area to another along real walks.
##
## The graph's points are portals, not areas: each way (WorldMap.ways) has
## an exit in its area (a link's marker cell; for an edge link, the floor
## cell on that edge nearest its middle) and an arrival in the next (the
## link's spawn point, or its first start; across an edge, the matching
## cell, WorldMap.arrival, or the nearest floor along that edge). An exit
## leads to its arrival only, at a cost of one step (a link is one way; the
## way back is a way of its own). Inside an area every portal is joined to
## every other it can walk to, at the real length of the walk (walls, doors
## (a group opens them), corners, ledges and stairs as World's steps have
## them, a diagonal costing DIAGONAL). Costs are in steps, so a group's
## speed turns them into time.
##
## Held ground is physical (Holdings, decision 206): a group may not walk
## through cells another faction holds. So the routes are kept in layers,
## one per faction that moves (its obstacles: the cells it may not walk,
## each naming the place that holds it) and one with none (""). Each layer
## has its own graph (the crossings are the same; a crossing whose exit or
## arrival is in held ground is closed to it) and its own distance fields.
##
## A distance field is a portal's steps to every cell of its area, a
## PackedFloat32Array by cell (-1 where it cannot walk), made on a
## WorkerThreadPool task from copies of the areas and of that layer's
## obstacles, so the task touches nothing else. When a layer's obstacles in
## an area change (a place taken), that area's fields are made again on the
## pool; until they are in, a route through it walks the area there and
## then (correct, slow on a big map), so the world tick may rather wait for
## is_ready(). With the fields, a route's first and last legs are lookups;
## a route inside one area still walks from its start to its end.
##
## Marks (TASK 34): every place, start, spawn point and market of an area is
## a mark, and each has a field of its own in the open layer, walked IN to it
## (a cell's steps to the mark, as a walk from that cell pays them), made on
## the pool after the portals' fields. A walk inside an area to a mark reads
## its field (route()'s direct join, leg_cells' walk), so nothing on the
## tick floods an area. A goal that is no mark is walked by an A* that opens
## at most SEARCH_CAP cells; past that it is learned as a mark (LEARNED_MAX
## an area, the oldest let go) and is pending(), its walk waiting a step,
## until its field is in. A walk kept off the grounds (set_grounds: the
## squares round placed fighters' homes, every one walled but those holding
## the walk's start) is an A* aimed by the goal's open field, so it opens
## little more than the walk; past SEARCH_CAP its kept field is made on the
## pool (KEPT_MAX an area). The pool builds a field whole and swaps it in
## under the mutex; the tick never reads one half made.
##
## [member blocked] is asked of every way a route would take, each time one
## is found, so a closed gate can shut a way without the routes being made
## again.

## What a diagonal step costs (World.DIAGONAL_TICK_SCALE).
const DIAGONAL := 1.5
## What crossing a way costs, in steps.
const CROSSING := 1.0
## A step into a ford costs this many times a dry one (decision 505;
## World.FORD_TICK_SCALE).
const FORD_COST := 2
## A blocked way's cost: a route over one is no route.
const BLOCKED := 1.0e9
const STRAIGHTS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const DIAGONALS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
## The layer with no obstacles.
const OPEN := ""
## The most cells an A* on the tick may open where no field answers: 10 ms
## on saturn (2000 cells took 26 ms across the wilds, the hills and the
## forest; TASK 34's term (3)); past it the answer is pending().
const SEARCH_CAP := 750
## Learned marks (goals that are no place, start, spawn point or market) an
## area keeps, and kept walks (a goal's field with the grounds walled): the
## oldest let go past these.
const LEARNED_MAX := 16
const KEPT_MAX := 16
## Pool tasks making marks' and kept fields at once, and the most marks a
## boot job makes (a big area's split, so they build side by side).
const MARK_TASKS := 2
const MARKS_A_JOB := 6
## An A* past its cap (_a_star_to).
const OVER := -2
## _direct's answer for a walk waiting on its field.
const PENDING := -2.0
## No leg end to aim by (_direct).
const NO_AIM := Vector2i(-1, -1)

## (way: Dictionary, faction: String) -> bool: true closes that way to that
## faction's routes (faction "" for a route with no faction). Unset: every
## way is open.
var blocked := Callable()
## "<faction> <area>" -> how long making that layer's distance fields there
## took, in milliseconds (faction "" for the open layer), as tasks finish.
var build_ms: Dictionary[String, float]:
	get:
		return _shared.build_ms
## The cells an A* on the tick may open where no field answers (SEARCH_CAP;
## tests lower it to meet pending() on a small map).
var search_cap := SEARCH_CAP
## Ways the routes leave out, one line each: an edge with no floor along it,
## a link into an area or spawn point that is not there.
var gaps: Array[String] = []

## WorldMap's areas and ways (not the WorldMap, which holds these routes).
var _areas: Dictionary[String, Dictionary]
var _ways: Array[Dictionary]
## Area name -> a copy of what walking it needs, for the tasks (never changed).
var _copies: Dictionary[String, Dictionary] = {}
## The same with its fords, for the marks' and kept fields.
var _mark_copies: Dictionary[String, Dictionary] = {}
## Faction ("" for none) -> its Layer.
var _layers: Dictionary[String, Layer] = {}
## Portal id -> {area, cell}.
var _portals: Dictionary[int, Dictionary] = {}
## "area x y" -> portal id.
var _portal_at: Dictionary[String, int] = {}
## Area name -> its portals' ids.
var _in_area: Dictionary[String, Array] = {}
## Vector2i(exit id, arrival id) -> the index of its way in WorldMap.ways.
var _crossings: Dictionary[Vector2i, int] = {}
## What the tasks share with the routes: the tasks hold this, never the
## routes themselves.
var _shared := Shared.new()
var _mutex: Mutex = _shared.mutex
var _tasks: Array[int] = []
var _threaded := true
var _make_fields := true
## Area name -> its marks' keys (_key), the boot's: places, starts, spawn
## points, markets on its floor.
var _marks: Dictionary[String, Array] = {}
## Area name -> learned marks' keys, oldest first; kept walks' keys likewise.
var _learned: Dictionary[String, Array] = {}
var _kept: Dictionary[String, Array] = {}
## Mark and kept jobs not started yet, first first: each [{key, area (name),
## cell, obstacles, version}, ...]. A key is queued once (_shared.wanted).
var _queue: Array[Array] = []
var _mark_tasks: Array[int] = []
## Keys put ahead of the queue once already (a walk asking each step).
var _fronted: Dictionary[String, bool] = {}
## Area name -> {ground id: Rect2i} (set_grounds); its version, bumped on a
## change (a kept field made for an older one is dropped); obstacles per open
## set, "area|ids" -> {cell: ground id}.
var _grounds: Dictionary[String, Dictionary] = {}
var _ground_version: Dictionary[String, int] = {}
var _walls: Dictionary[String, Dictionary] = {}


## What a pool task touches of the routes: a task holding the routes (even
## through a weak reference, taken while they were being freed) could free
## them a second time, the exit's crash after PASS in raid_groups_test.
class Shared:
	## Set when the routes are freed: the tasks stop at their next portal.
	var stopping := false
	## Guards the layers' version, ready and fields, and build_ms.
	var mutex := Mutex.new()
	var build_ms: Dictionary[String, float] = {}
	## Mark and kept fields: key -> field, each swapped in whole; the keys
	## wanted (a task writes only a key still wanted, at the version wanted);
	## area -> its boot marks not in yet.
	var fields: Dictionary[String, PackedFloat32Array] = {}
	var wanted: Dictionary[String, int] = {}
	var marks_left: Dictionary[String, int] = {}
	var mark_ms: Dictionary[String, float] = {}


## One faction's routes: its graph, its obstacles, its fields.
class Layer:
	var faction := ""
	var graph := PortalGraph.new()
	## Vector2i(from id, to id) -> steps, inside an area.
	var costs: Dictionary[Vector2i, float] = {}
	## Areas whose portals are joined to each other in the graph.
	var joined: Dictionary[String, bool] = {}
	## Area name -> {cell: the place holding it}: what this faction may not walk.
	var obstacles: Dictionary[String, Dictionary] = {}
	## Under the routes' mutex: area -> its obstacles' version, and the
	## version its fields are in for (missing: none in yet); portal id -> field.
	var version: Dictionary[String, int] = {}
	var ready: Dictionary[String, int] = {}
	var fields: Dictionary[int, PackedFloat32Array] = {}


## The A* graph, its cost taken from the routes: per edge, not by distance
## (portals in different areas have no distance between them), and no
## estimate, so it finds the cheapest route.
class PortalGraph extends AStar2D:
	## The WorldRoutes it belongs to, weakly: it holds this graph.
	var routes: WeakRef
	var faction := ""

	func _compute_cost(from_id: int, to_id: int) -> float:
		return routes.get_ref()._cost(faction, from_id, to_id)

	func _estimate_cost(_from_id: int, _to_id: int) -> float:
		return 0.0


## The routes over [param world_map], with a layer for each faction in
## [param obstacles] (faction -> area -> {cell: place id}, Holdings.obstacles)
## besides the open one. Their distance fields are made on WorkerThreadPool
## tasks, or, with [param threaded] false, here and now, or, with
## [param make_fields] false, never (every route walks: tests).
func _init(world_map: WorldMap, threaded := true, make_fields := true, obstacles := {}) -> void:
	_areas = world_map.areas
	_ways = world_map.ways
	_threaded = threaded
	_make_fields = make_fields
	for faction: String in [OPEN] + obstacles.keys():
		var layer := Layer.new()
		layer.faction = faction
		layer.graph.routes = weakref(self)
		layer.graph.faction = faction
		_layers[faction] = layer
	for index in _ways.size():
		if not _ways[index].get("closed", false):  # No way through a closed link (decision 463).
			_add_way(index)
	for area_name: String in _areas:
		var marks := _marks_of(area_name, _areas[area_name])
		# Its ways in and out too: a walk in one area to a way out is one leg.
		for id: int in _in_area.get(area_name, []):
			var key := _key(area_name, _portals[id]["cell"])
			if key not in marks and (_areas[area_name]["floor"] as Dictionary).has(_portals[id]["cell"]):
				marks.append(key)
		if not marks.is_empty():
			_marks[area_name] = marks
	for area_name: String in _areas:
		if not _in_area.has(area_name) and not _marks.has(area_name):
			continue
		var area: Dictionary = _areas[area_name]
		_copies[area_name] = {"size": area["size"], "floor": area["floor"].duplicate(), "edges": area["edges"].duplicate(),
			"heights": area["heights"].duplicate(), "stairs": area["stairs"].duplicate(),
			"relief": area.get("relief", PackedFloat32Array()), "relief_size": area.get("relief_size", area["size"])}
		# The marks' walks pay fords as the tick's A* does (the portals' copy
		# never had them: their fields are as they were, TASK 34's term (6)).
		var with_fords: Dictionary = _copies[area_name].duplicate()
		with_fords["fords"] = area.get("fords", {}).duplicate()
		_mark_copies[area_name] = with_fords
	var job: Array[Dictionary] = []
	for faction: String in _layers:
		var layer := _layers[faction]
		var given: Dictionary = obstacles.get(faction, {})
		for area_name: String in _in_area:
			layer.obstacles[area_name] = (given.get(area_name, {}) as Dictionary).duplicate()
			layer.version[area_name] = 0
			job.append(_job(layer, area_name))
	_start(job)
	if not _make_fields:
		return
	# The marks' fields, an area a job, after the portals' (the pool takes
	# them in order): until an area's are in, is_ready() says no.
	for area_name: String in _marks:
		var entries: Array[Dictionary] = []
		for key: String in _marks[area_name]:
			_shared.wanted[key] = 0
			entries.append(_entry(key, area_name, {}))
		_shared.marks_left[area_name] = entries.size()
		for at in range(0, entries.size(), MARKS_A_JOB):
			_queue.append(entries.slice(at, at + MARKS_A_JOB))
	if not _threaded:
		_run_queue()
	else:
		_pump()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_shared.stopping = true
		for task in _tasks + _mark_tasks:
			WorkerThreadPool.wait_for_task_completion(task)


## The factions with a layer of their own.
func factions() -> Array[String]:
	var out: Array[String] = []
	for faction: String in _layers:
		if faction != OPEN:
			out.append(faction)
	return out


## Sets what [param faction] may not walk in [param area_name]
## ({cell: place id}). If that changes it, the area's fields for that layer
## are made again on the pool, and its routes there walk until they are in.
func set_obstacles(faction: String, area_name: String, cells: Dictionary) -> void:
	var layer: Layer = _layers.get(faction)
	if layer == null or not _in_area.has(area_name) or layer.obstacles.get(area_name, {}) == cells:
		return
	layer.obstacles[area_name] = cells.duplicate()
	_mutex.lock()
	layer.version[area_name] = layer.version.get(area_name, 0) + 1
	_mutex.unlock()
	_unjoin(layer, area_name)
	_start([_job(layer, area_name)])


## Whether these routes make distance fields at all (some are made
## without: their walks are always the way they are).
func makes_fields() -> bool:
	return _make_fields


## Whether every layer's distance fields are in for every area (only
## [param faction]'s layer, if given): from then on no route walks an area
## to find a way through it.
func is_ready(faction: Variant = null) -> bool:
	_reap()
	if not marks_ready():
		return false  # Every layer's walks inside an area read its marks' fields (TASK 34).
	for each: String in _layers:
		if faction != null and each != faction:
			continue
		for area_name: String in _in_area:
			if not _area_ready(_layers[each], area_name):
				return false
	return true


## Let go of without waiting for its fields (465 amended; a level laid
## anew froze the box waiting for them): its tasks stop at their next
## portal. Its holder keeps it until busy() is false, then drops it (freeing
## routes waits for their tasks).
func retire() -> void:
	_shared.stopping = true
	_queue.clear()  # No marks' task starts after (_pump), and those running stop at their next mark.


## Whether [param area_name] is one of its areas (a route from or to one
## that is not finds nothing).
func has_area(area_name: String) -> bool:
	return _areas.has(area_name)


## Whether any of its tasks still runs, never waiting.
func busy() -> bool:
	_reap()
	_pump()
	return not _tasks.is_empty() or not _mark_tasks.is_empty()


## Waits for every distance field being made, the marks' and kept ones
## queued included (tests and tools; the world tick asks is_ready instead).
func wait() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	if not _threaded:
		_run_queue()
		return
	while not _queue.is_empty() or not _mark_tasks.is_empty():
		_pump()
		for task in _mark_tasks:
			WorkerThreadPool.wait_for_task_completion(task)
		_mark_tasks.clear()


## Whether every area's marks' fields are in (the boot's; learned ones and
## kept walks come as asked).
func marks_ready() -> bool:
	_pump()
	_mutex.lock()
	var left := 0
	for area_name: String in _shared.marks_left:
		left += _shared.marks_left[area_name]
	_mutex.unlock()
	return left == 0


## Whether a walk to [param cell] of [param area_name] (any layer, kept or
## not) is waiting on a field being made: its route or leg_cells said []
## for that, not for no way. Ask again a step later.
func pending(area_name: String, cell: Vector2i) -> bool:
	_pump()
	var key := _key(area_name, cell)
	_mutex.lock()
	var waiting := false
	if _shared.wanted.has(key) and not _shared.fields.has(key):
		waiting = true
	else:
		for kept: String in _kept.get(area_name, []):
			if kept.begins_with("k" + key.substr(1) + "|") and _shared.wanted.has(kept) and not _shared.fields.has(kept):
				waiting = true
				break
	_mutex.unlock()
	return waiting


## The marks' and kept fields held, in MB (TASK 34's measure): {area: MB,
## "all": MB}.
func marks_mb() -> Dictionary:
	var out := {"all": 0.0}
	_mutex.lock()
	for key: String in _shared.fields:
		var area_name := key.substr(2).rsplit(" ", true, 2)[0]
		var mb: float = _shared.fields[key].size() * 4 / 1048576.0
		out[area_name] = float(out.get(area_name, 0.0)) + mb
		out["all"] = float(out["all"]) + mb
	_mutex.unlock()
	return out


## The squares a guided walk keeps off in [param area_name] (980: round each
## placed fighter's home), {ground id: Rect2i}. Its kept walks made for the
## grounds before are let go.
func set_grounds(area_name: String, grounds: Dictionary) -> void:
	if _grounds.get(area_name, {}) == grounds:
		return
	_grounds[area_name] = grounds.duplicate()
	_ground_version[area_name] = _ground_version.get(area_name, 0) + 1
	for key: String in _walls.keys():
		if key.begins_with(area_name + "|"):
			_walls.erase(key)
	for key: String in _kept.get(area_name, []):
		_let_go(key)
	_kept[area_name] = []


## The ids of the grounds of [param area_name] holding [param cell].
func grounds_at(area_name: String, cell: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var grounds: Dictionary = _grounds.get(area_name, {})
	for id: Variant in grounds:
		if (grounds[id] as Rect2i).has_point(cell):
			out.append(str(id))
	out.sort()
	return out


# --- Marks ---------------------------------------------------------------------------

## "m <area> <x> <y>": a mark's key (a kept walk's is "k <area> <x> <y>|<open ids>").
static func _key(area_name: String, cell: Vector2i) -> String:
	return "m %s %d %d" % [area_name, cell.x, cell.y]


## [param area]'s marks' keys: its places, starts, spawn points, markets and
## links' cells on its floor, each once.
static func _marks_of(area_name: String, area: Dictionary) -> Array[String]:
	var cells: Array[Vector2i] = []
	for place: Variant in (area.get("places", {}) as Dictionary).values():
		if place is Dictionary and (place as Dictionary).get("cell") is Vector2i:
			cells.append(place["cell"])
	for start: Variant in area.get("starts", []):
		if start is Vector2i:
			cells.append(start)
	for spawn: Variant in (area.get("spawn_points", {}) as Dictionary).values():
		if spawn is Vector2i:
			cells.append(spawn)
	for market: Variant in (area.get("markets", {}) as Dictionary).values():
		if market is Dictionary and (market as Dictionary).get("cell") is Vector2i:
			cells.append(market["cell"])
	for link: Variant in area.get("links", []):
		if link is Dictionary:
			for at: String in ["at", "tile"]:
				if (link as Dictionary).get(at) is Vector2i:
					cells.append(link[at])
	var out: Array[String] = []
	var floor_cells: Dictionary = area.get("floor", {})
	for cell in cells:
		var key := _key(area_name, cell)
		if floor_cells.has(cell) and key not in out:
			out.append(key)
	return out


func _entry(key: String, area_name: String, obstacles: Dictionary) -> Dictionary:
	var parts := key.split("|")[0].split(" ")
	return {"key": key, "area_name": area_name, "cell": Vector2i(int(parts[-2]), int(parts[-1])), "area": _mark_copies[area_name],
		"obstacles": obstacles, "version": _shared.wanted.get(key, 0)}


## Starts queued mark and kept jobs while fewer than MARK_TASKS run (the
## tick's calls pump it; a threaded routes only).
func _pump() -> void:
	for task in _mark_tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_mark_tasks.erase(task)
	if _shared.stopping:
		_queue.clear()
		return
	if not _threaded:
		return
	while _mark_tasks.size() < MARK_TASKS and not _queue.is_empty():
		var job: Array = _queue.pop_front()
		_mark_tasks.append(WorkerThreadPool.add_task(WorldRoutes._make_marks.bind(_shared, job), false, "world routes: marks' fields"))


## Every queued job here and now (unthreaded routes: tests).
func _run_queue() -> void:
	while not _queue.is_empty():
		_make_marks(_shared, _queue.pop_front())


## Queues [param entries] (each key once: one already wanted and in, or
## queued, is not queued again); [param first] puts them ahead of the rest.
func _ask(entries: Array[Dictionary], first: bool) -> void:
	if entries.is_empty():
		return
	if first:
		_queue.push_front(entries)
	else:
		_queue.append(entries)
	_pump()


## A task: each entry's field walked in to its cell, swapped in whole under
## [param shared]'s mutex if its key is still wanted at its version.
static func _make_marks(shared: Shared, entries: Array) -> void:
	for entry: Dictionary in entries:
		if shared.stopping:
			return
		var key: String = entry["key"]
		shared.mutex.lock()
		var skip: bool = not shared.wanted.has(key) or shared.wanted[key] != entry["version"] or shared.fields.has(key)
		shared.mutex.unlock()
		if skip:
			continue
		var started := Time.get_ticks_usec()
		var area: Dictionary = entry["area"]
		var size: Vector2i = area["size"]
		var field := PackedFloat32Array()
		field.resize(size.x * size.y)
		field.fill(-1.0)
		_flood_in(area, entry["cell"], field, entry["obstacles"])
		shared.mutex.lock()
		if shared.wanted.get(key, -1) == entry["version"] and not shared.fields.has(key):
			shared.fields[key] = field
			shared.mark_ms[key] = (Time.get_ticks_usec() - started) / 1000.0
			if key.begins_with("m ") and shared.marks_left.get(entry["area_name"], 0) > 0 and entry.get("boot", true):
				shared.marks_left[entry["area_name"]] -= 1
		shared.mutex.unlock()


## Lets [param key]'s field go: not wanted, out of the queue, not held.
func _let_go(key: String) -> void:
	_mutex.lock()
	_shared.wanted.erase(key)
	_shared.fields.erase(key)
	_mutex.unlock()
	_fronted.erase(key)
	_queue.assign(_queue.filter(func(job: Array) -> bool: return not (job.size() == 1 and job[0]["key"] == key)))


## The mark field (or kept field) under [param key], or empty if not in.
func _mark_field(key: String) -> PackedFloat32Array:
	_mutex.lock()
	var field: PackedFloat32Array = _shared.fields.get(key, PackedFloat32Array())
	_mutex.unlock()
	return field


## Learns [param cell] of [param area_name] as a mark, ahead of the queue:
## the oldest learned let go past LEARNED_MAX. Nothing if it is one already
## (in, or queued: then it moves ahead).
func _learn(area_name: String, cell: Vector2i) -> void:
	var key := _key(area_name, cell)
	if not _mark_copies.has(area_name) or not (_areas[area_name]["floor"] as Dictionary).has(cell):
		return
	_mutex.lock()
	var known := _shared.wanted.has(key)
	var made := _shared.fields.has(key)
	_mutex.unlock()
	if made:
		return
	var entry := _entry(key, area_name, {})
	entry["boot"] = _marks.get(area_name, []).has(key)
	if known:
		if not _fronted.has(key):
			_fronted[key] = true
			_ask([entry], true)  # A boot mark not made yet: ahead now, once (made once).
		return
	var learned: Array = _learned.get_or_add(area_name, [])
	if learned.size() >= LEARNED_MAX:
		_let_go(learned.pop_front())
	learned.append(key)
	_mutex.lock()
	_shared.wanted[key] = 0
	_mutex.unlock()
	entry["version"] = 0
	_fronted[key] = true  # Queued ahead now: asked again, not queued again.
	_ask([entry], true)


func _job(layer: Layer, area_name: String) -> Dictionary:
	var portals: Array[Array] = []
	for id: int in _in_area[area_name]:
		portals.append([id, _portals[id]["cell"]])
	return {"layer": layer, "name": area_name, "version": layer.version[area_name], "portals": portals,
		"area": _copies[area_name], "obstacles": layer.obstacles[area_name].duplicate()}


func _start(job: Array[Dictionary]) -> void:
	if job.is_empty() or not _make_fields:
		return
	_reap()
	if _threaded:
		# The task holds the shared part and the job's copies, not these
		# routes (Shared).
		_tasks.append(WorkerThreadPool.add_task(WorldRoutes._make.bind(_shared, job), false, "world routes: distance fields"))
	else:
		_make(_shared, job)


## Lets go of the tasks that are done.
func _reap() -> void:
	for task in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_tasks.erase(task)


## A task: a distance field per portal, area by area, from the copies in
## [param job] only, written under [param shared]'s mutex. An area whose
## obstacles changed meanwhile is dropped (a newer task makes it).
static func _make(shared: Shared, job: Array[Dictionary]) -> void:
	for entry in job:
		var started := Time.get_ticks_usec()
		var area: Dictionary = entry["area"]
		var size: Vector2i = area["size"]
		var made: Dictionary[int, PackedFloat32Array] = {}
		for portal: Array in entry["portals"]:
			if shared.stopping:
				return
			var field := PackedFloat32Array()
			field.resize(size.x * size.y)
			field.fill(-1.0)
			_flood(area, portal[1], {}, field, entry["obstacles"])
			made[portal[0]] = field
		var layer: Layer = entry["layer"]
		shared.mutex.lock()
		if layer.version.get(entry["name"], 0) == entry["version"]:
			layer.fields.merge(made, true)
			layer.ready[entry["name"]] = entry["version"]
			shared.build_ms["%s %s" % [layer.faction, entry["name"]]] = (Time.get_ticks_usec() - started) / 1000.0
		shared.mutex.unlock()


# --- Routes --------------------------------------------------------------------------

## The cheapest way from [param from_cell] in [param from_area] to
## [param to_cell] in [param to_area] for a group of [param faction] ("" for
## none: held ground stops nothing), as legs, one per area passed through:
## {area, from (cell), to (cell), steps, way (the way it leaves by,
## WorldMap.ways' entry; {} on the last leg)}.
##
## Held ground another faction holds is not walked: the route goes round it.
## If there is no way round, it is the cheapest route ignoring held ground,
## cut off at its first held cell: its last leg ends on the open cell before
## it and carries "meets", the id of the place holding that ground, for the
## world tick to make the encounter. A goal in held ground is reached the
## same way (to its edge, with "meets"); a group standing in held ground
## gets one leg going nowhere, with "meets". No last leg with "meets" means
## it gets there. [] when there is no route at all (no such area, a cell no
## floor reaches, a one-way dead end, every way blocked).
func route(from_area: String, from_cell: Vector2i, to_area: String, to_cell: Vector2i, faction := OPEN) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	if not _areas.has(from_area) or not _areas.has(to_area):
		return none
	var layer: Layer = _layers.get(faction)
	if layer == null:
		push_warning("[routes] no layer for %s: its route ignores held ground" % faction)
		layer = _layers[OPEN]
	var held: Variant = _held(layer, from_area, from_cell)
	if held != null:
		var stay: Array[Dictionary] = [{"area": from_area, "from": from_cell, "to": from_cell, "steps": 0.0, "way": {}, "meets": held}]
		return stay
	var legs := _route_in(layer, from_area, from_cell, to_area, to_cell)
	if not legs.is_empty() or layer.faction == OPEN:
		return legs
	return _cut_at_held(layer, from_area, from_cell, _route_in(_layers[OPEN], from_area, from_cell, to_area, to_cell))


## Where a group is after covering [param cells] steps of [param legs] (a
## route for [param faction]): {area, cell, leg (its index), done (at the
## end; at the edge of held ground, if the route meets it)}; {} for no
## route. Crossing a way takes CROSSING steps; a group partway through one
## is where it arrives. The cell is on a shortest walk where that layer's
## distance fields have it (a leg from or to a portal whose fields are in);
## otherwise it is the floor cell nearest the straight line's point.
func along(legs: Array[Dictionary], cells: float, faction := OPEN) -> Dictionary:
	if legs.is_empty():
		return {}
	var layer: Layer = _layers.get(faction, _layers[OPEN])
	var left := cells
	for index in legs.size():
		var leg: Dictionary = legs[index]
		var steps: float = leg["steps"]
		if left < steps:
			return {"area": leg["area"], "cell": _cell_along(layer, leg, maxf(left, 0.0)), "leg": index, "done": false}
		left -= steps
		if index + 1 < legs.size():
			left -= CROSSING
			if left < 0.0:
				var next: Dictionary = legs[index + 1]
				return {"area": next["area"], "cell": next["from"], "leg": index + 1, "done": false}
	var last: Dictionary = legs[-1]
	return {"area": last["area"], "cell": last["to"], "leg": legs.size() - 1, "done": true}


## along() at each of [param ats], the same answers in one pass (202
## amended): a leg's samples continue one descent down its field (towards its
## exit in order, back from its end in reverse) where along() starts each
## again from the leg's end, so sampling a whole route was quadratic in
## its length (TradeRoutes._exposed: 104 ms a route in the town soak).
func along_each(legs: Array[Dictionary], ats: Array[float], faction := OPEN) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.resize(ats.size())
	if legs.is_empty():
		return out
	var layer: Layer = _layers.get(faction, _layers[OPEN])
	var on_leg := {}  # Leg index -> [[sample index, covered], ...].
	for i in ats.size():
		var left := ats[i]
		var found := false
		for index in legs.size():
			var leg: Dictionary = legs[index]
			var steps: float = leg["steps"]
			if left < steps:
				if not on_leg.has(index):
					on_leg[index] = []
				on_leg[index].append([i, maxf(left, 0.0)])
				found = true
				break
			left -= steps
			if index + 1 < legs.size():
				left -= CROSSING
				if left < 0.0:
					var next: Dictionary = legs[index + 1]
					out[i] = {"area": next["area"], "cell": next["from"], "leg": index + 1, "done": false}
					found = true
					break
		if not found:
			var last: Dictionary = legs[-1]
			out[i] = {"area": last["area"], "cell": last["to"], "leg": legs.size() - 1, "done": true}
	for index: int in on_leg:
		var leg: Dictionary = legs[index]
		(on_leg[index] as Array).sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		var cells := _cells_along(layer, leg, on_leg[index])
		for k in cells.size():
			out[on_leg[index][k][0]] = {"area": leg["area"], "cell": cells[k], "leg": index, "done": false}
	return out


## _cell_along for each of [param samples] ([[sample index, covered], ...],
## in ascending covered, as along_each sorts them), in their order: one
## descent or walk for them all.
func _cells_along(layer: Layer, leg: Dictionary, samples: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(samples.size())
	var area_name: String = leg["area"]
	var area: Dictionary = _areas[area_name]
	var from: Vector2i = leg["from"]
	var to: Vector2i = leg["to"]
	if leg.has("cells"):
		var cells: Array[Vector2i] = leg["cells"]
		var i := 1
		var spent := 0.0
		var paid := false  # Whether the step into cells[i] is counted in spent.
		for k in samples.size():
			var covered: float = samples[k][1]
			var at := Vector2i(-1, -1)
			while i < cells.size():
				if not paid:
					var direction := cells[i] - cells[i - 1]
					spent += _step_halves(area, cells[i - 1], direction, 3 if direction.x != 0 and direction.y != 0 else 2) / 2.0
					paid = true
				if spent > covered + 0.001:
					at = cells[i - 1]
					break
				i += 1
				paid = false
			out[k] = at if i < cells.size() else cells[-1]
		return out
	var exit := _field(layer, _portal_id(area_name, to))
	if _at(exit, area_name, from) >= 0.0:
		var start := _at(exit, area_name, from)
		var here := from
		for k in samples.size():
			here = _descend(area, exit, here, start - float(samples[k][1]))
			out[k] = here
		return out
	var entry := _field(layer, _portal_id(area_name, from))
	if _at(entry, area_name, to) >= 0.0:
		var here := to
		for k in range(samples.size() - 1, -1, -1):
			here = _descend(area, entry, here, float(samples[k][1]))
			out[k] = here
		return out
	for k in samples.size():
		var point := Vector2(from).lerp(Vector2(to), float(samples[k][1]) / maxf(leg["steps"], 0.001)).round()
		out[k] = _nearest_floor(area, Vector2i(point), from)
	return out


## The cells of [param leg] (one of route()'s or route_round()'s, asked
## for [param faction]) from its "from" to its "to", both in, each one real
## step (can_step) from the one before, along a shortest walk: its own
## "cells" if it carries them, else as the distance fields have it (a walk
## made now where they are not in). For a guide walking her player there
## (decision 551). With [param grounds], kept off every ground of its area
## (set_grounds) but those holding its start: a goal in a walled ground has
## no walk ([], not pending). [] and pending() while its field is being made
## (TASK 34): ask again a step later.
func leg_cells(leg: Dictionary, faction := OPEN, grounds := false) -> Array[Vector2i]:
	if leg.has("cells"):
		var own: Array[Vector2i] = leg["cells"]
		return own.duplicate()
	var layer: Layer = _layers.get(faction, _layers[OPEN])
	if grounds and not (_grounds.get(leg["area"], {}) as Dictionary).is_empty() and leg["from"] != leg["to"]:
		return _kept_cells(layer, leg)
	return _walk_cells(layer, leg)


## route() for [param faction], each leg in an area of [param avoid] (area
## name -> {cell: true}: a camp a guide knows, decision 551) walked again
## round those cells as well as the faction's held ground, by A* there and
## then (no distance fields made); such a leg carries "cells" (its walk,
## leg_cells and along() follow it) and its own "steps". The crossings are
## route()'s: it never takes another way to keep clear. A leg's own start
## and end are never avoided (a portal inside the camp is passed through).
## [] if route() has no route or a leg cannot get round.
func route_round(from_area: String, from_cell: Vector2i, to_area: String, to_cell: Vector2i, avoid: Dictionary, faction := OPEN) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	var legs := route(from_area, from_cell, to_area, to_cell, faction)
	var layer: Layer = _layers.get(faction, _layers[OPEN])
	for leg in legs:
		var area_name: String = leg["area"]
		var extra: Dictionary = avoid.get(area_name, {})
		if extra.is_empty():
			continue
		var obstacles: Dictionary = layer.obstacles.get(area_name, {}).duplicate()
		obstacles.merge(extra)
		obstacles.erase(leg["from"])
		obstacles.erase(leg["to"])
		var came: Dictionary[Vector2i, Vector2i] = {}
		var halves := _a_star(_areas[area_name], leg["from"], leg["to"], obstacles, came)
		if halves < 0:
			return none
		var cells: Array[Vector2i] = [leg["to"]]
		while cells[-1] != leg["from"]:
			cells.append(came[cells[-1]])
		cells.reverse()
		leg["cells"] = cells
		leg["steps"] = halves / 2.0
	return legs


## The length in steps of the shortest walk from [param from] to each of
## [param targets] in [param area_name] (the ones it can reach), walking as
## World does: floor only, no wall edge (doors open), no corner cut past a
## wall or void, no ledge (stairs climb one level), a diagonal costing
## DIAGONAL; for [param faction], not through ground another faction holds.
## Stops once every target is found.
func steps_from(area_name: String, from: Vector2i, targets: Array[Vector2i], faction := OPEN) -> Dictionary[Vector2i, float]:
	var wanted := {}
	for cell in targets:
		wanted[cell] = true
	var layer: Layer = _layers.get(faction, _layers[OPEN])
	return _flood(_areas[area_name], from, wanted, PackedFloat32Array(), layer.obstacles.get(area_name, {}))


## Walking steps from the nearest of [param starts] ({area, cell}) to every
## cell of every area it reaches, across the ways (each CROSSING steps),
## held ground walked and no way blocked: area name -> PackedFloat32Array
## by cell (-1 where none reaches). For thinning by distance from a place
## (WorldRichness, decision 368). Reads only what never changes after the
## routes are made, so a WorkerThreadPool task may call it.
func distances_from(starts: Array[Dictionary]) -> Dictionary[String, PackedFloat32Array]:
	# Area -> exit cell -> [[area, arrival cell], ...].
	var leads: Dictionary[String, Dictionary] = {}
	for key: Vector2i in _crossings:
		var exit: Dictionary = _portals[key.x]
		var arrival: Dictionary = _portals[key.y]
		var from_area: Dictionary = leads.get_or_add(exit["area"], {})
		(from_area.get_or_add(exit["cell"], []) as Array).append([arrival["area"], arrival["cell"]])
	# Costs in half steps: a straight step 2, a diagonal 3, a crossing 2.
	# Area -> half steps by cell (an Array, not a packed one: written in
	# place, never copied).
	var best: Dictionary[String, Array] = {}
	var buckets: Array[Array] = [[]]
	for start: Dictionary in starts:
		_reach(str(start["area"]), start["cell"], 0, best, buckets)
	var cost := 0
	while cost < buckets.size():
		for entry: Array in buckets[cost]:
			var area_name: String = entry[0]
			var cell: Vector2i = entry[1]
			var area: Dictionary = _areas[area_name]
			if best[area_name][cell.y * area["size"].x + cell.x] != cost:
				continue
			for direction in STRAIGHTS:
				if can_step(area, cell, direction):
					_reach(area_name, cell + direction, cost + step_cost(area, cell + direction, 2) + climb_cost(area, cell, direction, 2), best, buckets)
			for direction in DIAGONALS:
				if can_step(area, cell, direction):
					_reach(area_name, cell + direction, cost + step_cost(area, cell + direction, 3) + climb_cost(area, cell, direction, 3), best, buckets)
			for lead: Array in leads.get(area_name, {}).get(cell, []):
				_reach(lead[0], lead[1], cost + roundi(CROSSING * 2.0), best, buckets)
		buckets[cost] = []
		cost += 1
	var out: Dictionary[String, PackedFloat32Array] = {}
	for area_name: String in best:
		var halves: Array = best[area_name]
		var steps := PackedFloat32Array()
		steps.resize(halves.size())
		for i in halves.size():
			steps[i] = halves[i] / 2.0 if halves[i] < 1 << 30 else -1.0
		out[area_name] = steps
	return out


func _reach(area_name: String, cell: Vector2i, cost: int, best: Dictionary[String, Array], buckets: Array[Array]) -> void:
	var area: Dictionary = _areas.get(area_name, {})
	if area.is_empty() or not area["floor"].has(cell):
		return
	var size: Vector2i = area["size"]
	if not best.has(area_name):
		var fresh := []
		fresh.resize(size.x * size.y)
		fresh.fill(1 << 30)
		best[area_name] = fresh
	var halves: Array = best[area_name]
	var index := cell.y * size.x + cell.x
	if halves[index] <= cost:
		return
	halves[index] = cost
	while buckets.size() <= cost:
		buckets.append([])
	buckets[cost].append([area_name, cell])


## The cheapest route in [param layer], ignoring nothing; [] if none.
func _route_in(layer: Layer, from_area: String, from_cell: Vector2i, to_area: String, to_cell: Vector2i, bounded := true, aim_end := NO_AIM) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	var reached := _areas_from(from_area)
	if to_area not in reached:
		return none  # No way there at all: nothing walked (decision 503).
	# The walk inside one area, start to end: its mark's field, else a bounded
	# A* (TASK 34; past its cap, none for now and pending()).
	var direct := -1.0
	if from_area == to_area:
		direct = _direct(layer, from_area, from_cell, to_cell, bounded, aim_end)
		if direct == PENDING:
			return none
	if from_area == to_area and not _area_ready(layer, from_area):
		# Until its fields are in, a walk inside one area is its walk there
		# alone, not every portal's walked to as well (seconds on the wilds).
		var steps := direct
		if steps < 0.0:
			return none
		# Its keys in the graph's legs' order, so the route reads the same
		# whether the fields were in or not.
		var alone: Array[Dictionary] = [{"area": from_area, "from": from_cell, "steps": steps, "to": to_cell, "way": {}}]
		return alone
	for area_name in reached:
		_join_area(layer, area_name)
	var graph := layer.graph
	var start := graph.get_available_point_id()
	graph.add_point(start, Vector2.ZERO)
	var finish := graph.get_available_point_id()
	graph.add_point(finish, Vector2.ZERO)
	_portals[start] = {"area": from_area, "cell": from_cell}
	_portals[finish] = {"area": to_area, "cell": to_cell}
	# Walking is the same length either way, so the walk from each portal
	# to the end is the walk from the end to each portal.
	var lengths := _to_portals(layer, from_area, from_cell)
	for id: int in lengths:
		_join(layer, start, id, lengths[id])
	lengths = _to_portals(layer, to_area, to_cell)
	for id: int in lengths:
		_join(layer, id, finish, lengths[id])
	if from_area == to_area and direct >= 0.0:
		_join(layer, start, finish, direct)
	var path := graph.get_id_path(start, finish)
	var legs: Array[Dictionary] = []
	var total := 0.0
	if not path.is_empty():
		var leg := {"area": from_area, "from": from_cell, "steps": 0.0}
		for i in range(1, path.size()):
			var step := _cost(layer.faction, path[i - 1], path[i])
			total += step
			var key := Vector2i(path[i - 1], path[i])
			if _crossings.has(key):
				leg["to"] = _portals[path[i - 1]]["cell"]
				leg["way"] = _ways[_crossings[key]]
				legs.append(leg)
				leg = {"area": _portals[path[i]]["area"], "from": _portals[path[i]]["cell"], "steps": 0.0}
			else:
				leg["steps"] += step
		leg["to"] = to_cell
		leg["way"] = {}
		legs.append(leg)
	for id in [start, finish]:
		graph.remove_point(id)
		_portals.erase(id)
	for key: Vector2i in layer.costs.keys():
		if key.x == start or key.y == start or key.x == finish or key.y == finish:
			layer.costs.erase(key)
	return legs if total < BLOCKED else none


## The steps of the shortest walk in [param area_name] from [param from] to
## [param to] for [param layer] (-1 for none; PENDING, the goal learned, when
## no field answers and a bounded A* ran past SEARCH_CAP): the goal's mark
## field read, or an A* aimed by it round the layer's held ground; with no
## field, today's A* (bounded unless [param bounded] is false: the held
## ground's own probes, _cut_at_held).
func _direct(layer: Layer, area_name: String, from: Vector2i, to: Vector2i, bounded: bool, aim_end := NO_AIM) -> float:
	var area: Dictionary = _areas[area_name]
	var obstacles: Dictionary = layer.obstacles.get(area_name, {})
	var field := _mark_field(_key(area_name, to))
	if not field.is_empty():
		if obstacles.is_empty():
			return _at(field, area_name, from)
		var came: Dictionary[Vector2i, Vector2i] = {}
		var halves := _a_star_to(area, from, to, obstacles, came, -1, field)
		return halves / 2.0 if halves >= 0 else -1.0
	# A cell on the open walk to [param aim_end] (a held ground's probe): that
	# end's field less its own steps there is never more than the walk to it.
	var end_field := _mark_field(_key(area_name, aim_end)) if aim_end != NO_AIM else PackedFloat32Array()
	if not end_field.is_empty() and _at(end_field, area_name, to) >= 0.0:
		var came: Dictionary[Vector2i, Vector2i] = {}
		var halves := _a_star_to(area, from, to, obstacles, came, -1, end_field, roundi(_at(end_field, area_name, to) * 2.0))
		return halves / 2.0 if halves >= 0 else -1.0
	if not bounded or not _make_fields:
		return _steps_between(area, from, to, obstacles)  # Routes made with no fields walk, as ever (tests).
	var came: Dictionary[Vector2i, Vector2i] = {}
	var halves := _a_star_to(area, from, to, obstacles, came, search_cap, PackedFloat32Array())
	if halves == OVER:
		_learn(area_name, to)
		return PENDING
	return halves / 2.0 if halves >= 0 else -1.0


## Where [param layer]'s faction meets held ground it cannot get round, on
## its way along [param legs] (the open route from [param from_area]'s
## [param from_cell]): held ground on that route it can get round (it can
## still reach the open cell past it) is passed; at the first it cannot, the
## faction's own route to the open cell before it, its last leg ending there
## with "meets" (the place holding it). [] if none stops it (what closed
## its way was not held ground: a blocked way).
func _cut_at_held(layer: Layer, from_area: String, from_cell: Vector2i, legs: Array[Dictionary]) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	# The open route cell by cell, [area, cell], crossings included.
	var walk: Array[Array] = []
	for leg in legs:
		for cell in _walk_cells(_layers[OPEN], leg):
			walk.append([leg["area"], cell, leg["to"]])  # Its leg's end: a mark, whose field aims the probes below.
	var i := 1
	while i < walk.size():
		var held: Variant = _held(layer, walk[i][0], walk[i][1])
		if held == null:
			i += 1
			continue
		var past := i
		while past < walk.size() and _held(layer, walk[past][0], walk[past][1]) != null:
			past += 1
		var before: Array = walk[i - 1]
		if past < walk.size() and not _route_in(layer, from_area, from_cell, walk[past][0], walk[past][1], false, walk[past][2]).is_empty():
			i = past
			continue
		var out := _route_in(layer, from_area, from_cell, before[0], before[1], false, before[2])
		if out.is_empty():
			return none
		out[-1]["meets"] = held
		return out
	return none


## The cells of [param leg], from its start to its end, along a shortest
## walk in [param layer]: down the field of the portal it leaves by, or
## back from its end down the field of the portal it started at, or down a
## field walked for it now.
func _walk_cells(layer: Layer, leg: Dictionary) -> Array[Vector2i]:
	var area_name: String = leg["area"]
	var area: Dictionary = _areas[area_name]
	var from: Vector2i = leg["from"]
	var to: Vector2i = leg["to"]
	if from == to:
		var here: Array[Vector2i] = [from]
		return here
	var exit := _field(layer, _portal_id(area_name, to))
	if _at(exit, area_name, from) >= 0.0:
		return _down(area, exit, from)
	var entry := _field(layer, _portal_id(area_name, from))
	if _at(entry, area_name, to) >= 0.0:
		var cells := _down(area, entry, to)
		cells.reverse()
		return cells
	# Neither end a portal whose field reaches the other: the goal's mark field
	# (walked in to it), never the area flooded here (TASK 34).
	var obstacles: Dictionary = layer.obstacles.get(area_name, {})
	if not _make_fields:
		# Routes made with no fields walk, as ever (tests): the area flooded from the goal.
		var size: Vector2i = area["size"]
		var walked := PackedFloat32Array()
		walked.resize(size.x * size.y)
		walked.fill(-1.0)
		_flood(area, to, {}, walked, obstacles)
		return _down(area, walked, from)
	var mark := _mark_field(_key(area_name, to))
	if not mark.is_empty() and obstacles.is_empty():
		if _at(mark, area_name, from) < 0.0:
			var none: Array[Vector2i] = []
			return none
		return _down_in(area, mark, from)
	return _searched(area_name, from, to, obstacles, mark, true)


## The walk from [param from] to [param to] in [param area_name] round
## [param obstacles] by an A* (aimed by [param aim], the goal's open field,
## where it is in): uncapped where aimed, else SEARCH_CAP cells, past which
## the goal is learned ([param learn]) and the answer is [] with pending().
func _searched(area_name: String, from: Vector2i, to: Vector2i, obstacles: Dictionary, aim: PackedFloat32Array, learn: bool) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var came: Dictionary[Vector2i, Vector2i] = {}
	var halves := _a_star_to(_areas[area_name], from, to, obstacles, came, -1 if not aim.is_empty() else search_cap, aim)
	if halves == OVER:
		if learn:
			_learn(area_name, to)
		return none
	if halves < 0:
		return none
	var cells: Array[Vector2i] = [to]
	while cells[-1] != from:
		cells.append(came[cells[-1]])
	cells.reverse()
	return cells


## [param leg] kept off its area's grounds but those holding its start: the
## kept field made for it if in; else an A* aimed by the goal's open field
## (SEARCH_CAP cells), past which the kept field is made on the pool and the
## answer is [] with pending(); with no open field yet, a bounded A* (the
## goal learned past it). A goal in a walled ground: [] at once.
func _kept_cells(layer: Layer, leg: Dictionary) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var area_name: String = leg["area"]
	var area: Dictionary = _areas[area_name]
	var from: Vector2i = leg["from"]
	var to: Vector2i = leg["to"]
	var open := grounds_at(area_name, from)
	var walls := _walls_for(area_name, open)
	if walls.has(to):
		return none  # In a ground she keeps off: no walk, not pending (her guide stops at its edge).
	var obstacles: Dictionary = layer.obstacles.get(area_name, {})
	if not obstacles.is_empty():
		obstacles = obstacles.duplicate()
		obstacles.merge(walls)
	else:
		obstacles = walls
	var key := "k%s|%s" % [_key(area_name, to).substr(1), ",".join(open)]
	var kept := _mark_field(key)
	if not kept.is_empty() and layer.obstacles.get(area_name, {}).is_empty():
		return _down_in(area, kept, from) if _at(kept, area_name, from) >= 0.0 else none
	var aim := _mark_field(_key(area_name, to))
	if aim.is_empty():
		return _searched(area_name, from, to, obstacles, aim, true)
	var came: Dictionary[Vector2i, Vector2i] = {}
	var halves := _a_star_to(area, from, to, obstacles, came, search_cap, aim)
	if halves == OVER:
		_keep(area_name, key, to, walls)
		return none
	if halves < 0:
		return none
	var cells: Array[Vector2i] = [to]
	while cells[-1] != from:
		cells.append(came[cells[-1]])
	cells.reverse()
	return cells


## The cells of [param area_name]'s grounds but [param open] ({cell: ground
## id}), made once per open set.
func _walls_for(area_name: String, open: Array[String]) -> Dictionary:
	var name := "%s|%s" % [area_name, ",".join(open)]
	if _walls.has(name):
		return _walls[name]
	var walls := {}
	var grounds: Dictionary = _grounds.get(area_name, {})
	for id: Variant in grounds:
		if str(id) in open:
			continue
		var rect: Rect2i = grounds[id]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				walls[Vector2i(x, y)] = str(id)
	_walls[name] = walls
	return walls


## Queues [param key]'s kept field (walked in to [param to] round
## [param walls]) ahead of the rest, once; the oldest kept let go past KEPT_MAX.
func _keep(area_name: String, key: String, to: Vector2i, walls: Dictionary) -> void:
	_mutex.lock()
	var known := _shared.wanted.has(key)
	_mutex.unlock()
	if known:
		return  # Queued or in already: once.
	var kept: Array = _kept.get_or_add(area_name, [])
	if kept.size() >= KEPT_MAX:
		_let_go(kept.pop_front())
	kept.append(key)
	var version: int = _ground_version.get(area_name, 0)
	_mutex.lock()
	_shared.wanted[key] = version
	_mutex.unlock()
	var entry := {"key": key, "area_name": area_name, "cell": to, "area": _mark_copies[area_name], "obstacles": walls.duplicate(),
		"version": version, "boot": false}
	_ask([entry], true)


## The cells from [param cell] down [param field] to its 0 (its portal or
## start), each one real step nearer.
func _down(area: Dictionary, field: PackedFloat32Array, cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [cell]
	var here := cell
	while true:
		var next: Variant = _step_down(area, field, here)
		if next == null:
			break
		here = next
		cells.append(here)
	return cells


# --- Using the fields ----------------------------------------------------------------

## The place holding [param cell] of [param area_name] against
## [param layer]'s faction, or null if it may walk there.
func _held(layer: Layer, area_name: String, cell: Vector2i) -> Variant:
	var cells: Dictionary = layer.obstacles.get(area_name, {})
	return cells.get(cell)


func _portal_id(area_name: String, cell: Vector2i) -> int:
	return _portal_at.get("%s %d %d" % [area_name, cell.x, cell.y], -1)


## [param id]'s distance field in [param layer], or an empty one if it is
## not in yet (or is out of date).
func _field(layer: Layer, id: int) -> PackedFloat32Array:
	if id < 0 or not _area_ready(layer, _portals[id]["area"]):
		return PackedFloat32Array()
	_mutex.lock()
	var field: PackedFloat32Array = layer.fields.get(id, PackedFloat32Array())
	_mutex.unlock()
	return field


func _area_ready(layer: Layer, area_name: String) -> bool:
	_mutex.lock()
	var ready: bool = layer.ready.has(area_name) and layer.ready[area_name] == layer.version.get(area_name, 0)
	_mutex.unlock()
	return ready


## [param field]'s steps at [param cell] of [param area_name]; -1 if it
## cannot walk there.
func _at(field: PackedFloat32Array, area_name: String, cell: Vector2i) -> float:
	var size: Vector2i = _areas[area_name]["size"]
	if field.is_empty() or not Rect2i(Vector2i.ZERO, size).has_point(cell):
		return -1.0
	return field[cell.y * size.x + cell.x]


## The steps from [param cell] to each portal of [param area_name] it can
## walk to in [param layer] (portal id -> steps): from the fields, or by
## walking the area.
func _to_portals(layer: Layer, area_name: String, cell: Vector2i) -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	var ids: Array = _in_area.get(area_name, [])
	if _area_ready(layer, area_name):
		for id: int in ids:
			var steps := _at(_field(layer, id), area_name, cell)
			if steps >= 0.0:
				out[id] = steps
		return out
	# Not in yet: each portal walked to (A*), not the area flooded till it
	# has them all (all of it, when one cannot be reached: decision 503).
	var obstacles: Dictionary = layer.obstacles.get(area_name, {})
	for id: int in ids:
		var steps := _steps_between(_areas[area_name], cell, _portals[id]["cell"], obstacles)
		if steps >= 0.0:
			out[id] = steps
	return out


## Joins [param area_name]'s portals to each other in [param layer]'s
## graph, once (until its obstacles change).
func _join_area(layer: Layer, area_name: String) -> void:
	if layer.joined.has(area_name) or not _in_area.has(area_name):
		return
	var started := Time.get_ticks_usec()
	var ids: Array = _in_area[area_name]
	if _area_ready(layer, area_name):
		for from_id: int in ids:
			var lengths := _to_portals(layer, area_name, _portals[from_id]["cell"])
			for to_id: int in lengths:
				if to_id != from_id:
					_join(layer, from_id, to_id, lengths[to_id])
	else:
		# Its fields not in yet: each pair walked towards each other (A*),
		# not the area flooded from every portal (decision 503).
		var obstacles: Dictionary = layer.obstacles.get(area_name, {})
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var steps := _steps_between(_areas[area_name], _portals[ids[i]]["cell"], _portals[ids[j]]["cell"], obstacles)
				if steps >= 0.0:
					_join(layer, ids[i], ids[j], steps)
					_join(layer, ids[j], ids[i], steps)
	layer.joined[area_name] = true
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	if ms > 50.0:
		print("[routes] %s walked for %s's routes in %.0f ms (its distance fields were not in yet)" % [area_name, layer.faction, ms])


## Takes [param area_name]'s portals' joins out of [param layer]'s graph.
func _unjoin(layer: Layer, area_name: String) -> void:
	layer.joined.erase(area_name)
	for from_id: int in _in_area.get(area_name, []):
		for to_id: int in _in_area[area_name]:
			var key := Vector2i(from_id, to_id)
			if layer.costs.has(key):
				layer.costs.erase(key)
				if not _crossings.has(key):
					layer.graph.disconnect_points(from_id, to_id, false)


## The areas [param from] leads to, itself included.
func _areas_from(from: String) -> Array[String]:
	var seen: Array[String] = [from]
	var next := 0
	while next < seen.size():
		var here := seen[next]
		next += 1
		for way: Dictionary in _ways:
			if way["from"] == here and _areas.has(way["to"]) and way["to"] not in seen:
				seen.append(way["to"])
	return seen


## The cell [param covered] steps along [param leg]: down the field of the
## portal it leaves by (towards it), or down the field of the portal it
## started at (back from its end), whichever is in; else the floor cell
## nearest the straight line's point.
func _cell_along(layer: Layer, leg: Dictionary, covered: float) -> Vector2i:
	var area_name: String = leg["area"]
	var area: Dictionary = _areas[area_name]
	var from: Vector2i = leg["from"]
	var to: Vector2i = leg["to"]
	if leg.has("cells"):
		# Walked for it (route_round): along its cells until covered is spent.
		var cells: Array[Vector2i] = leg["cells"]
		var spent := 0.0
		for i in range(1, cells.size()):
			var direction := cells[i] - cells[i - 1]
			spent += _step_halves(area, cells[i - 1], direction, 3 if direction.x != 0 and direction.y != 0 else 2) / 2.0
			if spent > covered + 0.001:
				return cells[i - 1]
		return cells[-1]
	var exit := _field(layer, _portal_id(area_name, to))
	if _at(exit, area_name, from) >= 0.0:
		# Towards the exit: down its field until covered steps are spent.
		return _descend(area, exit, from, _at(exit, area_name, from) - covered)
	var entry := _field(layer, _portal_id(area_name, from))
	if _at(entry, area_name, to) >= 0.0:
		# Back from the end, down the entry's field to covered steps from it.
		return _descend(area, entry, to, covered)
	var point := Vector2(from).lerp(Vector2(to), covered / maxf(leg["steps"], 0.001)).round()
	return _nearest_floor(area, Vector2i(point), from)


## From [param cell], step down [param field] until the field is at most
## [param down_to].
func _descend(area: Dictionary, field: PackedFloat32Array, cell: Vector2i, down_to: float) -> Vector2i:
	var size: Vector2i = area["size"]
	var here := cell
	while field[here.y * size.x + here.x] > down_to + 0.001:
		var next: Variant = _step_down(area, field, here)
		if next == null:
			break
		here = next
	return here


## The cell one real step from [param cell] down [param field] (one step
## nearer its 0), or null at the bottom. The field was walked out from its
## 0, so the step matched is the one from that cell to [param cell], at
## its climb and ford cost as _flood paid it (decision 551: matching a
## flat 1 or 1.5 stopped a walk at the first climb or ford).
func _step_down(area: Dictionary, field: PackedFloat32Array, cell: Vector2i) -> Variant:
	var size: Vector2i = area["size"]
	var value := field[cell.y * size.x + cell.x]
	if value <= 0.0:
		return null
	for direction in STRAIGHTS + DIAGONALS:
		var next := cell + direction
		if not Rect2i(Vector2i.ZERO, size).has_point(next):
			continue
		var there := field[next.y * size.x + next.x]
		if there < 0.0 or not can_step(area, next, -direction):
			continue
		var step := _step_halves(area, next, -direction, 3 if direction.x != 0 and direction.y != 0 else 2) / 2.0
		if absf(there + step - value) < 0.001:
			return next
	return null


## The floor cell nearest [param cell] (within 8), or [param fallback].
static func _nearest_floor(area: Dictionary, cell: Vector2i, fallback: Vector2i) -> Vector2i:
	var floor_cells: Dictionary = area["floor"]
	for radius in 9:
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) == radius and floor_cells.has(cell + Vector2i(dx, dy)):
					return cell + Vector2i(dx, dy)
	return fallback


# --- Walking -------------------------------------------------------------------------

## Dijkstra by buckets over [param area] from [param from], costs in half
## steps (2 straight, 3 diagonal), never into [param obstacles] (nor out of
## one: a start in them reaches nothing). Returns the steps to each cell of
## [param wanted] it reaches, stopping once it has them all, unless
## [param field] (one float per cell, by y * width + x) is to be filled, in
## which case it walks the whole area and writes every cell's steps there.
static func _flood(area: Dictionary, from: Vector2i, wanted: Dictionary, field: PackedFloat32Array, obstacles: Dictionary = {}) -> Dictionary[Vector2i, float]:
	var found: Dictionary[Vector2i, float] = {}
	var floor_cells: Dictionary = area["floor"]
	if not floor_cells.has(from) or obstacles.has(from):
		return found
	var width: int = area["size"].x
	var filling := not field.is_empty()
	var best: Dictionary[Vector2i, int] = {from: 0}
	var buckets: Array[Array] = [[from]]
	var cost := 0
	var left := wanted.size()
	while cost < buckets.size() and (left > 0 or filling):
		for cell: Vector2i in buckets[cost]:
			if best[cell] != cost:
				continue
			if filling:
				field[cell.y * width + cell.x] = cost / 2.0
			if wanted.has(cell) and not found.has(cell):
				found[cell] = cost / 2.0
				left -= 1
			for direction in STRAIGHTS:
				_relax(area, cell, direction, cost + 2, best, buckets, obstacles)
			for direction in DIAGONALS:
				_relax(area, cell, direction, cost + 3, best, buckets, obstacles)
		buckets[cost] = []
		cost += 1
	return found


## The steps of the shortest walk from [param from] to [param to] in
## [param area] (as _flood walks), or -1 if it cannot get there: A* by
## buckets, costs in half steps, aimed by the octile distance (never more
## than the walk, so the walk found is a shortest), so it looks at the cells
## towards [param to] and not the whole area round [param from] (a death's
## way to the nearest temple: decision 503).
static func _steps_between(area: Dictionary, from: Vector2i, to: Vector2i, obstacles: Dictionary = {}) -> float:
	var came: Dictionary[Vector2i, Vector2i] = {}
	var halves := _a_star(area, from, to, obstacles, came)
	return halves / 2.0 if halves >= 0 else -1.0


## _steps_between's walk in half steps (-1 if none), each cell reached
## noted in [param came] with the cell it was reached from.
static func _a_star(area: Dictionary, from: Vector2i, to: Vector2i, obstacles: Dictionary, came: Dictionary[Vector2i, Vector2i]) -> int:
	var floor_cells: Dictionary = area["floor"]
	if not floor_cells.has(from) or obstacles.has(from) or not floor_cells.has(to) or obstacles.has(to):
		return -1
	var best: Dictionary[Vector2i, int] = {from: 0}
	var buckets: Array[Array] = []
	var guess := _octile(from, to)
	while buckets.size() <= guess:
		buckets.append([])
	buckets[guess].append(from)
	while guess < buckets.size():
		var here: Array = buckets[guess]
		var i := 0
		while i < here.size():
			var cell: Vector2i = here[i]
			i += 1
			var cost := best[cell]
			if cost + _octile(cell, to) != guess:
				continue  # Reached again more cheaply since it was put here.
			if cell == to:
				return cost
			for pair: Array in [[STRAIGHTS, 2], [DIAGONALS, 3]]:
				for direction: Vector2i in pair[0]:
					var next := cell + direction
					var next_cost: int = cost + _step_halves(area, cell, direction, pair[1])
					if best.get(next, 1 << 30) <= next_cost or obstacles.has(next) or not can_step(area, cell, direction):
						continue
					best[next] = next_cost
					came[next] = cell
					var f: int = next_cost + _octile(next, to)
					while buckets.size() <= f:
						buckets.append([])
					buckets[f].append(next)
		buckets[guess] = []
		guess += 1
	return -1


## _a_star from [param from] to [param to], opening at most [param cap]
## cells (-1: no cap; OVER past it), aimed by [param aim] where given: the
## goal's open field walked in to it (_flood_in), its steps never more than
## the walk round [param obstacles], so the walk found is a shortest and the
## cells opened are little more than its own (TASK 34); or, with
## [param less] (half steps), the field of a cell further on the goal's open
## walk, less the goal's own steps to it (never more than the walk either);
## else by the octile distance. Half steps, -1 for none.
static func _a_star_to(area: Dictionary, from: Vector2i, to: Vector2i, obstacles: Dictionary, came: Dictionary[Vector2i, Vector2i], cap: int, aim: PackedFloat32Array, less := 0) -> int:
	var floor_cells: Dictionary = area["floor"]
	if not floor_cells.has(from) or obstacles.has(from) or not floor_cells.has(to) or obstacles.has(to):
		return -1
	var size: Vector2i = area["size"]
	var aimed := not aim.is_empty()
	if aimed and aim[from.y * size.x + from.x] < 0.0:
		return -1  # Not even the open area walks there.
	var best: Dictionary[Vector2i, int] = {from: 0}
	var buckets: Array[Array] = []
	var guess: int = maxi(roundi(aim[from.y * size.x + from.x] * 2.0) - less, 0) if aimed else _octile(from, to)
	while buckets.size() <= guess:
		buckets.append([])
	buckets[guess].append(from)
	var opened := 0
	while guess < buckets.size():
		var here: Array = buckets[guess]
		var i := 0
		while i < here.size():
			var cell: Vector2i = here[i]
			i += 1
			var cost := best[cell]
			if cost + (maxi(roundi(aim[cell.y * size.x + cell.x] * 2.0) - less, 0) if aimed else _octile(cell, to)) != guess:
				continue  # Reached again more cheaply since it was put here.
			if cell == to:
				return cost
			opened += 1
			if cap >= 0 and opened > cap:
				return OVER
			for pair: Array in [[STRAIGHTS, 2], [DIAGONALS, 3]]:
				for direction: Vector2i in pair[0]:
					var next := cell + direction
					var next_cost: int = cost + _step_halves(area, cell, direction, pair[1])
					if best.get(next, 1 << 30) <= next_cost or obstacles.has(next) or not can_step(area, cell, direction):
						continue
					if aimed and aim[next.y * size.x + next.x] < 0.0:
						continue
					best[next] = next_cost
					came[next] = cell
					var f: int = next_cost + (maxi(roundi(aim[next.y * size.x + next.x] * 2.0) - less, 0) if aimed else _octile(next, to))
					while buckets.size() <= f:
						buckets.append([])
					buckets[f].append(next)
		buckets[guess] = []
		guess += 1
	return -1


## Dijkstra by buckets over [param area] INTO [param to]: each cell's steps
## to it, as a walk from that cell pays them (_step_halves from the cell
## walking on), written to [param field]; never into or out of
## [param obstacles]. The marks' and kept fields (TASK 34).
static func _flood_in(area: Dictionary, to: Vector2i, field: PackedFloat32Array, obstacles: Dictionary = {}) -> void:
	var floor_cells: Dictionary = area["floor"]
	if not floor_cells.has(to) or obstacles.has(to):
		return
	var width: int = area["size"].x
	var best := PackedInt32Array()
	best.resize(field.size())
	best.fill(1 << 30)
	best[to.y * width + to.x] = 0
	var buckets: Array[Array] = [[to]]
	var cost := 0
	while cost < buckets.size():
		for cell: Vector2i in buckets[cost]:
			if best[cell.y * width + cell.x] != cost:
				continue
			field[cell.y * width + cell.x] = cost / 2.0
			# Each cell a step back, walking on by direction into this one.
			for direction: Vector2i in STRAIGHTS:
				var back: Vector2i = cell - direction
				if not floor_cells.has(back) or best[back.y * width + back.x] <= cost + 2 or obstacles.has(back) or not can_step(area, back, direction):
					continue  # (A step costs at least its flat halves: one reached as cheaply is done with.)
				var reached: int = cost + _step_halves(area, back, direction, 2)
				if best[back.y * width + back.x] <= reached:
					continue
				best[back.y * width + back.x] = reached
				while buckets.size() <= reached:
					buckets.append([])
				buckets[reached].append(back)
			for direction: Vector2i in DIAGONALS:
				var back: Vector2i = cell - direction
				if not floor_cells.has(back) or best[back.y * width + back.x] <= cost + 3 or obstacles.has(back) or not can_step(area, back, direction):
					continue
				var reached: int = cost + _step_halves(area, back, direction, 3)
				if best[back.y * width + back.x] <= reached:
					continue
				best[back.y * width + back.x] = reached
				while buckets.size() <= reached:
					buckets.append([])
				buckets[reached].append(back)
		buckets[cost] = []
		cost += 1


## The walk from [param cell] down [param field] (walked in to its 0:
## _flood_in) to its 0, each one real step on.
static func _down_in(area: Dictionary, field: PackedFloat32Array, cell: Vector2i) -> Array[Vector2i]:
	var size: Vector2i = area["size"]
	var cells: Array[Vector2i] = [cell]
	var here := cell
	while field[here.y * size.x + here.x] > 0.0:
		var value := field[here.y * size.x + here.x]
		var moved := false
		for pair: Array in [[STRAIGHTS, 2], [DIAGONALS, 3]]:
			for direction: Vector2i in pair[0]:
				var next: Vector2i = here + direction
				if not Rect2i(Vector2i.ZERO, size).has_point(next):
					continue
				var there := field[next.y * size.x + next.x]
				if there < 0.0 or not can_step(area, here, direction):
					continue
				if absf(there + _step_halves(area, here, direction, pair[1]) / 2.0 - value) < 0.001:
					here = next
					moved = true
					break
			if moved:
				break
		if not moved:
			break
		cells.append(here)
	return cells


## The octile distance in half steps (2 straight, 3 diagonal).
static func _octile(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return 3 * mini(dx, dy) + 2 * absi(dx - dy)


## A step into [param to] of [param area] costing [param half_steps]
## (2 straight, 3 diagonal) on dry ground: FORD_COST times as much into a
## ford (decision 505), as World.step_ticks paces it.
static func step_cost(area: Dictionary, to: Vector2i, half_steps: int) -> int:
	return half_steps * FORD_COST if area.get("fords", {}).has(to) else half_steps


## The half steps a climb adds to a step of [param half_steps] from
## [param from] by [param direction] (Relief.pace, decision 525: World's
## uphill pace), so routes take the valley and the saddle.
static func climb_cost(area: Dictionary, from: Vector2i, direction: Vector2i, half_steps: int) -> int:
	var field: PackedFloat32Array = area.get("relief", PackedFloat32Array())
	if field.is_empty():
		return 0
	var size: Vector2i = area["relief_size"]
	var rise := Relief.at(field, size, from + direction) - Relief.at(field, size, from)
	return roundi(half_steps * (Relief.pace(rise, direction.x != 0 and direction.y != 0) - 1.0))


## What a step from [param from] by [param direction] costs, in half
## steps, [param half_steps] on the flat (2 straight, 3 diagonal): its
## climb added, the whole FORD_COST times into a ford. Every walk here
## pays this, so a field's steps and a walk down it agree.
static func _step_halves(area: Dictionary, from: Vector2i, direction: Vector2i, half_steps: int) -> int:
	var cost := half_steps + climb_cost(area, from, direction, half_steps)
	return cost * FORD_COST if area.get("fords", {}).has(from + direction) else cost


static func _relax(area: Dictionary, cell: Vector2i, direction: Vector2i, cost: int, best: Dictionary[Vector2i, int], buckets: Array[Array], obstacles: Dictionary) -> void:
	var to := cell + direction
	cost = best[cell] + _step_halves(area, cell, direction, cost - best[cell])
	if best.get(to, 1 << 30) <= cost or obstacles.has(to) or not can_step(area, cell, direction):
		return
	best[to] = cost
	while buckets.size() <= cost:
		buckets.append([])
	buckets[cost].append(to)


## Whether a group can step from [param from] by [param direction] in an
## area of WorldMap.areas: World._terrain_blocks_step's rules, doors open.
static func can_step(area: Dictionary, from: Vector2i, direction: Vector2i) -> bool:
	var floor_cells: Dictionary = area["floor"]
	if not floor_cells.has(from + direction) or _height_step(area, from, direction) != 0:
		return false
	if direction.x == 0 or direction.y == 0:
		return not _wall(area, from, direction)
	var via_x := Vector2i(direction.x, 0)
	var via_y := Vector2i(0, direction.y)
	if not floor_cells.has(from + via_x) or not floor_cells.has(from + via_y):
		return false
	return not (_wall(area, from, via_x) or _wall(area, from + via_x, via_y)
			or _wall(area, from, via_y) or _wall(area, from + via_y, via_x))


static func _wall(area: Dictionary, from: Vector2i, direction: Vector2i) -> bool:
	return area["edges"].get(Terrain.edge_key(from, direction), Terrain.Edge.OPEN) == Terrain.Edge.WALL


## World.height_step on an area: 0 for a step that is level (or a stair).
static func _height_step(area: Dictionary, from: Vector2i, direction: Vector2i) -> int:
	var stairs: Dictionary = area["stairs"]
	var field: PackedFloat32Array = area.get("relief", PackedFloat32Array())
	if not field.is_empty():
		return Relief.step(field, area["relief_size"], stairs, from, direction)
	var heights: Dictionary = area["heights"]
	var here: int = heights.get(from, 0)
	var to := from + direction
	var rise: int = heights.get(to, 0) - here
	if direction.x != 0 and direction.y != 0:
		if rise == 0 and heights.get(from + Vector2i(direction.x, 0), 0) == here \
				and heights.get(from + Vector2i(0, direction.y), 0) == here:
			return 0
		return -rise if rise != 0 else -1
	if rise == 0:
		return 0
	if rise == 1 and stairs.get(from, Vector2i.ZERO) == direction:
		return 0
	if rise == -1 and stairs.get(to, Vector2i.ZERO) == -direction:
		return 0
	return -rise


# --- Building ------------------------------------------------------------------------

func _add_way(index: int) -> void:
	var way: Dictionary = _ways[index]
	var from: String = way["from"]
	var to: String = way["to"]
	var what := "%s's %s" % [from, "link at %s" % way["at"] if way["kind"] == "link" else "%s neighbour" % way["side"]]
	if not _areas.has(to):
		gaps.append("%s: %s is no level" % [what, to])
		return
	var target: Dictionary = _areas[to]
	var exit: Variant = null
	var arrival: Variant = null
	if way["kind"] == "link":
		exit = way["at"]
		var to_spawn: String = way["to_spawn"]
		if to_spawn.is_empty():
			arrival = target["starts"][0] if not target["starts"].is_empty() else null
		else:
			arrival = target["spawn_points"].get(to_spawn)
	else:
		var side: String = way["side"]
		exit = _edge_cell(_areas[from], side, -1)
		if exit != null:
			var landing := WorldMap.arrival(side, exit + Level.SIDES[side], target["size"])
			arrival = _edge_cell(target, Level.OPPOSITE[side], landing.y if side in ["east", "west"] else landing.x)
	if exit == null or arrival == null:
		gaps.append("%s: no floor to %s by it" % [what, "leave" if exit == null else "arrive"])
		return
	var exit_id := _portal(from, exit)
	var arrival_id := _portal(to, arrival)
	for faction: String in _layers:
		_layers[faction].graph.connect_points(exit_id, arrival_id, false)
	_crossings[Vector2i(exit_id, arrival_id)] = index


## The floor cell on [param side]'s edge of [param area] nearest
## [param near] (the row, for east and west; the column, for north and
## south; -1 for the middle of the edge), or null if that edge has no floor.
func _edge_cell(area: Dictionary, side: String, near: int) -> Variant:
	var size: Vector2i = area["size"]
	var across := side in ["east", "west"]
	var length := size.y if across else size.x
	var fixed := 0
	match side:
		"east":
			fixed = size.x - 1
		"south":
			fixed = size.y - 1
	var aim := near if near >= 0 else (length - 1) / 2
	var floor_cells: Dictionary = area["floor"]
	for offset in length:
		for at in [aim - offset, aim + offset]:
			if at < 0 or at >= length:
				continue
			var cell := Vector2i(fixed, at) if across else Vector2i(at, fixed)
			if floor_cells.has(cell):
				return cell
	return null


## The portal at [param cell] of [param area_name], made (in every layer's
## graph) if it is new.
func _portal(area_name: String, cell: Vector2i) -> int:
	var key := "%s %d %d" % [area_name, cell.x, cell.y]
	if _portal_at.has(key):
		return _portal_at[key]
	var id := _layers[OPEN].graph.get_available_point_id()
	for faction: String in _layers:
		_layers[faction].graph.add_point(id, Vector2.ZERO)
	_portals[id] = {"area": area_name, "cell": cell}
	_portal_at[key] = id
	if not _in_area.has(area_name):
		_in_area[area_name] = []
	_in_area[area_name].append(id)
	return id


func _join(layer: Layer, from_id: int, to_id: int, steps: float) -> void:
	layer.costs[Vector2i(from_id, to_id)] = steps
	layer.graph.connect_points(from_id, to_id, false)


func _cost(faction: String, from_id: int, to_id: int) -> float:
	var layer: Layer = _layers[faction]
	var key := Vector2i(from_id, to_id)
	if _crossings.has(key):
		var way: Dictionary = _ways[_crossings[key]]
		if blocked.is_valid() and blocked.call(way, faction):
			return BLOCKED
		if _held(layer, _portals[from_id]["area"], _portals[from_id]["cell"]) != null \
				or _held(layer, _portals[to_id]["area"], _portals[to_id]["cell"]) != null:
			return BLOCKED
		return CROSSING
	return layer.costs.get(key, BLOCKED)
