extends Node
## Townsfolk keep moving (853; Jeff 2026-11-10: "townspeople frozen staring at the wall all day"):
## the wilds town as town_soak sets it up (its folk), a player in the square, run through the
## waking day (06:00 to 22:00), every resident body within sight of a player read each game minute.
## No awake body stands on one cell and facing longer than STAY_MINUTES with no clip but the stand,
## and none stands idle facing shut ground longer than SHUT_MINUTES. A body at a task's work, or at its
## work spot showing a trade the client draws, in a pose of a spot, asleep, sick, hiding, led or
## addressing a player is not standing idle. At every tenth sample, no body stands beside its goal while
## another that chose that cell too stands on it, two samples running (853 amended (16)). Between 12:00 and 14:00
## someone sits at the square's fire facing it, and before 17:00 never more than Resident.FIRE_SITTERS hold its seats
## (853 amended (18)). The hunter at work stands at his two spots by the cook shed's woodpile and dresses there, never on
## the store square's 3x3 (Main._open_work) by the merchant's shoulder (853, maps' side, the hunter's dressing spot).

const TOWN := "wilds/store"
const HOUR := 2250
const MINUTE := 37
## The longest an awake body may stand idle on one cell (game minutes): a stroll comes every 12 to 32.
const STAY_MINUTES := 35
## The longest an idle body may face shut ground (game minutes).
const SHUT_MINUTES := 3
const FROM_HOUR := 6
const HOURS := 16
const FOLK := [["smith_1", "Odo", "smith"], ["cook_1", "Mags", "cook"], ["carp_1", "Pell", "carpenter"],
	["hunt_1", "Hob", "hunter"], ["tan_1", "Hew", "tanner"], ["farm_1", "Tam", "farmer"],
	["hand_1", "Ash", "hauler"], ["hand_2", "Bea", "hauler"], ["guard_1", "Gar", "guard"], ["hand_3", "Nix", "hauler"]]

var _main: Node
var _failed := 0
var _runs := {}  # worker id -> {tile, facing, since, shut_since}
var _worst := {}  # person -> the longest idle stay seen (minutes)
## 853 amended (16): every TAKEN_EVERY samples (ten game minutes), each body beside its goal while another
## that chose that cell too stands on it; two such samples running is a fail (Pell beside Nix's well spot).
const TAKEN_EVERY := 10
var _samples := 0
var _taken := {}  # worker id -> the ten-minute samples running it was found so
var _taken_seen := 0
var _keeper := {"missing": [], "astray": [], "cells": {}, "doings": {}}  # 333 amended (4): Rolf, sample by sample
## 853 amended (18): the square's fire by day, sample by sample: who sat at it at noon, the most holding its seats
## at once before the evening, and any sitter not facing it.
const FIRE_NOON := Vector2(12.0, 14.0)
const FIRE_DAY_END := 17.0
var _hurt: Array[String] = []  # 707 amended (3): a townsperson hurt, or on a burning cell, at a sample.
var _fire := {"noon": [], "most": 0, "most_at": "", "askew": [], "keepers": [], "keeper_work": 0, "healer_work": 0}
## The hunter's dressing spot (853, maps' side): his two work spots by the cook shed's woodpile W3 (182, 194), and the
## store square (the store (192, 195), radius 4), where his open 3x3 stood by Snagfin's counter before them.
const HUNTER_SPOTS: Array[Vector2i] = [Vector2i(183, 195), Vector2i(181, 195)]
const STORE_SQUARE := Rect2i(188, 191, 9, 9)
var _hunter := {"work": 0, "spot": 0, "dress": 0, "square": [], "cells": {}}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	World.set_process(false)
	var ports := preload("res://tests/test_ports.gd")
	Net.port = preload("res://tests/test_ports.gd").of(17944)
	Net.companions = false
	Net.map_name = "wilds"
	Net.lawspeaker = "off"
	Net.state_path = ports.scratch_path("town_day_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_main = preload("res://main.tscn").instantiate()
	_seat_the_fire(_main)
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	# 949: the server's boot builds every area's herd ground and seeds a new world before its first tick.
	var herds_at_boot: Dictionary = World.herds.progress()
	var unbuilt := herds_at_boot.keys().filter(func(area: String) -> bool:
		return not herds_at_boot[area]["seeded"] or not herds_at_boot[area]["built"])
	_check(World.steps_now() < World.WORLD_TICK_STEPS and unbuilt.is_empty() and World.herds.groups_in("wilds").size() > 0,
		"949: a fresh world's boot, before its first world tick (step %d): every area's herd ground built and seeded (not: %s), the wilds' groups there (%d)" % [
		World.steps_now(), unbuilt, World.herds.groups_in("wilds").size()])
	for each: Array in FOLK:
		World.towns.note_rescue(TOWN, each[0], each[1], each[2])
	await get_tree().process_frame
	var player: Player = null
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			player = entity
	var store: Dictionary = World.holdings.place(TOWN)
	World._relocate(player, _main._nearest_free(store.get("cell", Vector2i.ZERO) + Vector2i(0, 3)))
	_fire_path_row()  # 707 amended (3).
	for at: Vector2i in HUNTER_SPOTS:
		_check(World.is_walkable(at) and not World.is_walkable(Vector2i(182, 194)) and World.distance(at, Vector2i(182, 194)) == 1,
			"the hunter's spot %s is open ground beside the woodpile (182, 194), which is not (%s, %s)" % [at, World.is_walkable(at), World.is_walkable(Vector2i(182, 194))])
	print("== townsfolk keep moving (853): %d hours from %d:00 in Umbrage, a player in the square ==" % [HOURS, FROM_HOUR])
	while int(DayNight.hour(DayNight.now())) != FROM_HOUR:
		World.step()
	var t0 := Time.get_ticks_msec()
	for s in HOURS * HOUR:
		World.step()
		if s % MINUTE == 0:
			_sample()
		if s % HOUR == 0:
			await get_tree().process_frame
	_check(not _worst.is_empty(), "bodies were read (%d)" % _worst.size())
	_trip_roads_row()  # 999: after the day, the town's bodies about.
	_check(_hurt.is_empty(), "707 amended (3): no townsperson is hurt through the day, none on a burning cell at a sample (%s)" % [_hurt.slice(0, 5)])
	# 853 amended (15): a run whose body is gone at a sample ends there, so one despawned and spawned again
	# on its own tile and facing starts a new run, never counting the time it had no body.
	_runs["absent:probe"] = {"tile": Vector2i(1, 1), "facing": Vector2i(0, 1), "since": 0, "told": false, "shut_told": false}
	_sample()
	_check(not _runs.has("absent:probe"), "a body with none at a sample ends its idle run (despawned and back on its tile is not idle)")
	_check(_samples >= HOURS * 60,
		"(%d samples; at the ten-minute ones, %d found beside a spot another chose too and stands on, none two running unless told above)" % [_samples, _taken_seen])
	_check(int(_keeper.get("due", 0)) >= 60 and (_keeper["missing"] as Array).is_empty() and (_keeper["astray"] as Array).is_empty(),
		"Rolf under the cap: from his first work spell to his sleep (with the Mughouse open, from his walk out of it to its taking him in), a body at his stand at work in every one of %d samples (cells %s, doings %s; %d samples before work or asleep; missing %s; astray %s)" % [
			int(_keeper.get("due", 0)), (_keeper["cells"] as Dictionary).keys(), (_keeper["doings"] as Dictionary).keys(), int(_keeper.get("off", 0)),
			(_keeper["missing"] as Array).slice(0, 5), (_keeper["astray"] as Array).slice(0, 5)])
	_check(not (_fire["noon"] as Array).is_empty(), "853am18: someone sits at the square's fire at midday, %d:00 to %d:00 (first %s; %d samples)" % [
		int(FIRE_NOON.x), int(FIRE_NOON.y), (_fire["noon"] as Array).slice(0, 1), (_fire["noon"] as Array).size()])
	_check(int(_fire["most"]) <= Resident.FIRE_SITTERS, "853am18: by day never more than %d of the square's people hold the fire's seats at once (most %d%s)" % [
		Resident.FIRE_SITTERS, int(_fire["most"]), (" at " + str(_fire["most_at"])) if not str(_fire["most_at"]).is_empty() else ""])
	_check((_fire["askew"] as Array).is_empty(), "853am18: a sitter at the fire faces it (%s)" % [(_fire["askew"] as Array).slice(0, 3)])
	_check(int(_fire["keeper_work"]) > 0 and int(_fire["healer_work"]) > 0 and (_fire["keepers"] as Array).is_empty(),
		"853am18: the stall's keeper and the healer never hold a fire seat in a work spell (%d and %d work samples; %s)" % [
			int(_fire["keeper_work"]), int(_fire["healer_work"]), (_fire["keepers"] as Array).slice(0, 3)])
	_check(int(_hunter["spot"]) >= 40 and int(_hunter["dress"]) > 0 and (_hunter["square"] as Array).is_empty(),
		"the hunter's dressing spot: of %d samples a hunter at work stood still, %d on his spots %s (%d dressing); none on the store square %s (%s; cells %s)" % [
			int(_hunter["work"]), int(_hunter["spot"]), HUNTER_SPOTS, int(_hunter["dress"]), STORE_SQUARE, (_hunter["square"] as Array).slice(0, 5),
			(_hunter["cells"] as Dictionary).keys().slice(0, 8)])
	var names: Array = _worst.keys()
	names.sort()
	print("  longest idle stay each, game minutes: %s" % ", ".join(names.map(func(n: String) -> String: return "%s %d" % [n, _worst[n]])))
	print("  %d game hours in %.0f s" % [HOURS, (Time.get_ticks_msec() - t0) / 1000.0])
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	Net.state_path = ""
	get_tree().quit(0 if _failed == 0 else 1)


func _idle(body: Resident) -> bool:
	if body.activity == "sleep" or not body.task.is_empty() or not body.addressing.is_empty():
		return false
	if body.doing in [Resident.Doing.BED, Resident.Doing.HIDE, Resident.Doing.ESCORT, Resident.Doing.STRAYED, Resident.Doing.VISIT]:
		return false
	# At its work spot (853 amended (8), maps' people work) showing a trade the client draws: the
	# show in bouts, the rests between facing the same work (the hunter's at the woodpile). A trade
	# with no word, or one the client doesn't draw, stands there idle as far as a player sees (npc).
	if body.doing == Resident.Doing.WORK and str(body._spot.get("use", "")) == "work" and body.tile == body._spot.get("cell") \
			and Client3D.ACTIVITIES.has(Resident.show_word(str(body._spot.get("trade", "")))):
		return false
	return not (body.activity in Resident.POSES and Client3D.ACTIVITIES.has(body.activity))


func _sample() -> void:
	var now := World.steps
	var seen := {}
	_samples += 1
	for entity in World.townsfolk():
		var hurt := entity as Resident
		if hurt != null and hurt.spawned and (hurt.hp < hurt.max_hp or World.is_burning(hurt.tile)) and _hurt.size() < 20:
			_hurt.append("%s %d/%d at %s%s, %.2f" % [hurt.person, hurt.hp, hurt.max_hp, hurt.tile, " (burning)" if World.is_burning(hurt.tile) else "", DayNight.hour(DayNight.now())])
	if _samples % TAKEN_EVERY == 0:
		_sample_taken()
	for entity in World.townsfolk():
		var body := entity as Resident
		if body == null or not body.spawned or body._far():
			_runs.erase(body.worker_id if body != null else "")
			continue
		seen[body.worker_id] = true
		var run: Dictionary = _runs.get(body.worker_id, {})
		var idle := _idle(body)
		if run.is_empty() or run["tile"] != body.tile or run["facing"] != body.facing or not idle:
			_runs[body.worker_id] = {"tile": body.tile, "facing": body.facing, "since": now, "told": false, "shut_told": false}
			continue
		var minutes := (now - int(run["since"])) / MINUTE
		_worst[body.person] = maxi(int(_worst.get(body.person, 0)), minutes)
		if minutes > STAY_MINUTES and not run["told"]:
			run["told"] = true
			_check(false, "%s stood idle on %s facing %s for %d game minutes from %.2f (%s; goal %s, next stroll in %d ticks, route %d, retry %d, strolls %s, spot %s)" % [
				body.person, body.tile, body.facing, minutes, DayNight.hour(DayNight.now()) - minutes / 60.0, Resident.Doing.keys()[body.doing],
				body._goal, body._wander_at - World.tick, body._route.size(), body._retry_at - World.tick, body._strolls(), body._spot])
		if minutes > SHUT_MINUTES and not run["shut_told"] and not World.is_walkable(body.tile + body.facing):
			run["shut_told"] = true
			_check(false, "%s stood idle facing shut ground at %s for %d game minutes" % [body.person, body.tile + body.facing, minutes])
	# A body not here at this sample (despawned under Main's RESIDENTS_MAX, gone indoors, away) ends its run
	# (853 amended (15)): the stall's keeper, given no body from 13.83 to 17.33 and spawned again on his own
	# tile and facing, read as 236 minutes stood idle.
	for who: String in _runs.keys():
		if not seen.has(who):
			_runs.erase(who)
	_sample_keeper()
	_sample_fire()
	_sample_hunter()


## Each hunter at work standing at his goal (no task: a load carried to the store is no stand): on his spots, or on the store square.
func _sample_hunter() -> void:
	for entity in World.townsfolk():
		var body := entity as Resident
		if body == null or not body.spawned or body.trade != "hunter" or body.doing != Resident.Doing.WORK or not body.task.is_empty() \
				or body.tile != body._goal:
			continue
		_hunter["work"] = int(_hunter["work"]) + 1
		(_hunter["cells"] as Dictionary)[body.tile] = true
		if body.tile in HUNTER_SPOTS:
			_hunter["spot"] = int(_hunter["spot"]) + 1
			if body.activity == "dress":
				_hunter["dress"] = int(_hunter["dress"]) + 1
		elif STORE_SQUARE.has_point(body.tile) and (_hunter["square"] as Array).size() < 20:
			(_hunter["square"] as Array).append("%s at %s, %.2f" % [body.person, body.tile, DayNight.hour(DayNight.now())])


## The square's fire (853 amended (18)): who sits at a seat of it, facing in, and how many hold its seats before evening.
## 707 amended (3): a wall of standing bodies with the square's fire its only gap (bodies as cells never
## stepped into), a walk from one side to the other. At World.PATH_FIRE_EXTRA, a resident's old price, the
## way runs through the burning cell (printed: whether the case was reachable); at Resident.FIRE_COST,
## theirs now, it goes round.
func _fire_path_row() -> void:
	var fire := Vector2i(194, 211)
	var core: Array[Vector2i] = []
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var at := fire + Vector2i(dx, dy)
			if World.is_burning(at) and World.is_walkable(at):
				core.append(at)
	_check(not core.is_empty(), "707 amended (3): (the square's fire burns on a walkable cell about %s)" % fire)
	if core.is_empty():
		return
	var gap := core[0]
	var walls := {}
	for dy in range(-8, 9):
		var at := Vector2i(gap.x, gap.y + dy)
		if not World.is_burning(at):
			walls[at] = true
	var from: Vector2i = _main._nearest_free(gap + Vector2i(-4, 0))
	var to: Vector2i = _main._nearest_free(gap + Vector2i(4, 0))
	var crosses := func(path: Array[Vector2i]) -> bool: return path.any(func(at: Vector2i) -> bool: return World.is_burning(at))
	var cheap := World.find_path(from, to, false, null, Resident.RESIDENT_SEARCH_TILES, false, walls, true, World.PATH_FIRE_EXTRA, Resident.RESIDENT_BODIES_WITHIN)
	var dear := World.find_path(from, to, false, null, Resident.RESIDENT_SEARCH_TILES, false, walls, true, Resident.FIRE_COST, Resident.RESIDENT_BODIES_WITHIN)
	print("  707 amended (3): %s to %s past a wall with the fire %s its gap: at the old price %d steps%s; at the companion's %d steps%s" % [
		from, to, gap, cheap.size(), " THROUGH THE FIRE (reachable)" if crosses.call(cheap) else " round it", dear.size(), " through the fire" if crosses.call(dear) else " round it"])
	_check(Resident.FIRE_COST == World.PATH_FIRE_AVOID and not dear.is_empty() and not crosses.call(dear),
		"707 amended (3): a resident's walk goes round the fire at the companion's price (%d steps)" % dear.size())


## 999 (TASK 98, the coordinator's ruling: the roads carry people): on today's wilds, the woodcutter's, the hunter's
## and the farmer's trips from the store to their site's spot and home again, walked by a body's own steps with the
## via Main's tick gives a task's new cell (Main._trip_road). Where a road joins the two, the walk crosses its cells
## and none of it cuts the grass between: every cell walked over Main.ROAD_FROM_REACH from either end (the ends' own
## straight legs to and from the road, as a visitor's) lies on a road cell or beside one. Each trip's cost, its
## steps against the straight path's, printed.
func _trip_roads_row() -> void:
	var store: Vector2i = World.holdings.place(TOWN).get("cell", Vector2i.ZERO)
	var roads: Dictionary = _main._zone_road_cells()
	var body: Resident = null
	for entity: GridEntity in World.townsfolk():
		if entity is Resident and (entity as Resident).spawned and (entity as Resident).town == TOWN:
			body = entity
			break
	_check(body != null and not roads.is_empty(), "999: (a body of the town, and the wilds' roads: %d cells)" % roads.size())
	if body == null:
		return
	var was := {"tile": body.tile, "task": body.task, "goal": body._goal}
	var home: Vector2i = _main._nearest_free(store + Vector2i(0, 2))
	var walked := 0
	var bad: Array[String] = []
	for trade: String in ["woodcutter", "hunter", "farmer"]:
		var site: Dictionary = World.production.site_of(TOWN, trade)
		var spot: Vector2i = _main._nearest_free(site.get("cell", store))
		if site.is_empty() or str(site.get("area", "")) != "wilds":
			# Today's wilds lays the woodlot alone (the hunting ground and the farm are another area's): a stand-in
			# site out along a road, 40 to 60 cells off the store, the way maps' re-lay puts it (the hunter east, the
			# farmer north).
			var best := Resident.NO_CELL
			for cell: Vector2i in roads:
				var off := World.distance(cell, store)
				if off < 40 or off > 60:
					continue
				if best == Resident.NO_CELL or (cell.x > best.x if trade == "hunter" else cell.y < best.y):
					best = cell
			print("  999: %s: no site in the wilds today; a stand-in at %s" % [trade, best])
			if best == Resident.NO_CELL:
				continue
			spot = _main._nearest_free(best)
		for leg: Array in [[home, spot, "out"], [spot, home, "home"]]:
			var from: Vector2i = leg[0]
			var to: Vector2i = leg[1]
			World._relocate(body, from)
			body.via.clear()
			body.task = {}
			var old := body.task
			body.task = {"kind": "", "cell": to, "face": Resident.NO_CELL, "walking": true}
			_main._trip_road(body, old)
			var via: Array[Vector2i] = body.via.duplicate()
			body._aim(to)
			body.next_move_tick = World.tick
			var cells: Array[Vector2i] = [from]
			for i in 6000:
				if body.tile == to:
					break
				World.tick += 1
				body._step()
				if body.tile != cells.back():
					cells.append(body.tile)
			var straight := World.find_path(from, to, true).size()
			var off: Array[Vector2i] = []
			var on := 0
			for at: Vector2i in cells:
				on += 1 if roads.has(at) else 0
				if World.distance(at, from) <= Main.ROAD_FROM_REACH or World.distance(at, to) <= Main.ROAD_FROM_REACH:
					continue
				var near := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						near = near or roads.has(at + Vector2i(dx, dy))
				if not near:
					off.append(at)
			print("  999: the %s's trip %s, %s to %s: %s, %d steps (the straight path %d: %+d), %d on road cells, %d via cells, %d cells off the road between%s" % [
				trade, leg[2], from, to, "arrived" if body.tile == to else "SHORT at %s" % [body.tile], cells.size() - 1, straight, cells.size() - 1 - straight,
				on, via.size(), off.size(), (" " + str(off.slice(0, 4))) if not off.is_empty() else ""])
			if via.is_empty():
				continue  # No road joins the two: it walks straight, as before.
			walked += 1
			if body.tile != to or on == 0 or not off.is_empty():
				bad.append("%s %s" % [trade, leg[2]])
	World._relocate(body, was["tile"])
	body.via.clear()
	body.task = was["task"]
	body._aim(was["goal"])
	_check(walked > 0 and bad.is_empty(),
		"999: a trip to work and home by the road where one joins them: each crosses road cells and none cuts the grass between (%d legs by road; not so: %s)" % [walked, bad])


func _sample_fire() -> void:
	var hour := DayNight.hour(DayNight.now())
	var holding := 0
	for entity in World.townsfolk():
		var body := entity as Resident
		# The keepers (the coordinator's row): the stall's and the healer, near or far, never at a fire seat at work.
		if body != null and (body.worker_id == Offers.VENDOR + TOWN or body.town.begins_with("wilds/healers_hut")) and body.doing == Resident.Doing.WORK:
			_fire["keeper_work" if body.worker_id == Offers.VENDOR + TOWN else "healer_work"] += 1
			if str(body._spot.get("use", "")) == "fire":
				(_fire["keepers"] as Array).append("%s at %s, %.2f" % [body.person, body._spot.get("cell"), hour])
		if body == null or not body.spawned or body.town != TOWN or str(body._spot.get("use", "")) != "fire":
			continue
		holding += 1
		if body.tile != body._spot.get("cell") or body.activity != "sit":
			continue
		if body.facing != body._toward(body._spot["face"]):
			(_fire["askew"] as Array).append("%s at %s facing %s, %.2f" % [body.person, body.tile, body.facing, hour])
		if hour >= FIRE_NOON.x and hour < FIRE_NOON.y:
			(_fire["noon"] as Array).append("%s %s at %.2f (%s)" % [body.person, body.tile, hour, Resident.Doing.keys()[body.doing]])
	if hour < FIRE_DAY_END and holding > int(_fire["most"]):
		_fire["most"] = holding
		_fire["most_at"] = "%.2f" % hour


## The stall's keeper under the cap (333 amended (4): keepers are never cut): from his clock's first work spell to his
## sleep spell, a body at every sample, on his stand, at work (his inn spell there read as work, 875 amended (4)).
## With the Mughouse open (spots on its floor, 875 maps' side), it takes him in from INN_TRADERS_DAY's end
## (_inn_town_side) and he walks out of its door to his stand at its start: his due runs from his first sample on
## his stand, within KEEPER_WALK of the start, to the end.
const KEEPER_WALK := 0.25
func _sample_keeper() -> void:
	var id := Offers.VENDOR + TOWN
	var now := DayNight.now()
	var hour := DayNight.hour(now)
	var clock := Resident.doing_at("", hour, Season.name_at(int(now)), "", id, Townsfolk.day_of(now), Townsfolk.mood_of(World.production, id))
	if clock == Resident.Doing.WORK:
		_keeper["worked"] = true
	if not bool(_keeper.get("worked", false)) or clock == Resident.Doing.HOME:
		_keeper["off"] = int(_keeper.get("off", 0)) + 1
		return
	var body: Resident = null
	for entity in World.townsfolk():
		if (entity as Resident).worker_id == id and entity.spawned:
			body = entity
	var stand: Rect2i = _main._vendor_spot(TOWN, World.holdings.place(TOWN).get("cell", Vector2i.ZERO))
	if not _main._inn_spots(TOWN).is_empty():
		var day: Vector2 = _main.INN_TRADERS_DAY
		var there := body != null and stand.has_point(body.tile) and body.doing == Resident.Doing.WORK
		if hour < day.x or hour >= day.y or (hour < day.x + KEEPER_WALK and not there and not bool(_keeper.get("arrived", false))):
			_keeper["off"] = int(_keeper.get("off", 0)) + 1  # In the Mughouse, or on his way out of it to his stand.
			return
		_keeper["arrived"] = true
	_keeper["due"] = int(_keeper.get("due", 0)) + 1
	var line := "%.2f clock %s" % [hour, Resident.Doing.keys()[clock]]
	if body == null:
		(_keeper["missing"] as Array).append(line)
		return
	(_keeper["cells"] as Dictionary)[body.tile] = true
	(_keeper["doings"] as Dictionary)[Resident.Doing.keys()[body.doing]] = true
	if not stand.has_point(body.tile) or body.doing != Resident.Doing.WORK:
		(_keeper["astray"] as Array).append("%s: %s %s" % [line, body.tile, Resident.Doing.keys()[body.doing]])


## Each body beside its goal while the body on it chose that cell too and stays there (853 amended (16)).
func _sample_taken() -> void:
	var found := {}
	for entity in World.townsfolk():
		var body := entity as Resident
		if body == null or not body.spawned or body._far() or body.tile == body._goal or World.distance(body.tile, body._goal) > 1:
			continue
		var holder := World.get_entity_at(body._goal) as Resident
		if holder == null or holder == body or holder._goal != body._goal:
			continue
		found[body.worker_id] = int(_taken.get(body.worker_id, 0)) + 1
		_taken_seen += 1
		if int(found[body.worker_id]) == 2:
			_check(false, "%s stood beside %s, taken by %s who chose it too, for two ten-minute samples running (at %.2f, %s)" % [
				body.person, body._goal, holder.person, DayNight.hour(DayNight.now()), Resident.Doing.keys()[body.doing]])
	_taken = found


## The square's fire's seats (853 amended (18): Main sits nobody where no seat decor is, Main.seat_cells_of): the
## level's own, maps' four log seats on the pit's diagonals (774 amended (5)), nothing added for the run. Set before
## Main boots: a body's spots are read as it is made.
static func _seat_the_fire(main: Node) -> void:
	var loaded := Level.load_level("wilds")
	main._seat_decor["wilds"] = Main.seat_cells_of(loaded.get("terrain", {}).get("decor", []), Level.DECOR_KINDS)


func _check(ok: bool, label: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + label)
	if not ok:
		_failed += 1
