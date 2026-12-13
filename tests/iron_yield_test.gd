extends Node
## Iron from Hollowfell's yield on the laid world (835; TASK 63 step (a), the coordinator's): with the
## workings forced on for this run alone (economy.json's "on" stays false on main), Umbrage's ore wanted
## from boot, day by day, and again after one trip's ore is set in its store, with its smith's drain; the
## sacks each period wakes against it; what one newcomer's trip can carry (his load band for each sack
## beside the pick); and where the full sacks lie against Hollowfell's guards: each seam's steps from the
## way in and the monsters within GUARD_CELLS of its shortest way, for the near half and the deep half,
## and the pools deep_share 0.25 to 1 would draw from (near_share's sacks among the nearer seams, 835
## amended (2)). Figures are printed; the rows check the yield's
## rule on the laid world (never 45 of 10). SHOW true prints the figures as FAIL lines and fails the run,
## so a run on saturn (which returns only FAIL lines) brings them back; false for the suite.

const SHOW := false
const DAYS := 7
const TRIP_DAY := 3
const GUARD_CELLS := 4
const GENERATIONS := 4
const HF := "hollowfell"
const UMBRAGE := "wilds/store"

var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok and not SHOW else "FAIL" if not ok else "FAIL  ROW PASSED", what])
	if not ok:
		_failed += 1


func _say(text: String) -> void:
	if SHOW:
		print("  FAIL  FIGURES " + text)
		_failed += 1
	else:
		print("  " + text)


func _run() -> void:
	World.set_process(false)
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(18005)
	Net.companions = false
	Net.lawspeaker = "off"
	# Hollowfell as the box lays it (its generations, not the authored template), into a folder of this test's own.
	Net.regenerate = true
	Level.overlay_dir = ports.scratch("iron_yield_test/levels/")
	Net.state_path = ports.scratch_path("iron_yield_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	var main: Node = preload("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var economy: Economy = World.economy
	var rules := economy.rules.duplicate(true)
	rules["workings"]["on"] = true
	economy.rules = rules
	var hf: Zone = main._open_zone(HF)
	print("\n== Iron from Hollowfell, the yield on the laid world (835, forced on for this run) ==")
	_check(hf != null and economy.workings_on() and economy.workings_of_zone(HF) == HF, "(Hollowfell opened, the workings on for this run)")
	if hf == null:
		_end()
		return
	World.refill_seams()
	_guards(hf, rules["workings"], main.generation_of(HF))
	for again in GENERATIONS - 1:
		main._regenerate(HF, Regen.config_of(HF))
		hf = World.zones[HF]
		World.refill_seams()
		_guards(hf, rules["workings"], main.generation_of(HF))
	_carry(main)
	_days(hf)
	_end()


func _end() -> void:
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _seams(hf: Zone) -> Array[Seam]:
	var out: Array[Seam] = []
	for entity: GridEntity in hf.entities:
		if entity is Seam:
			out.append(entity)
	return out


func _full(hf: Zone) -> int:
	return _seams(hf).filter(func(seam: Seam) -> bool: return not seam.spent).size()


## The ore wanted, the store's ore, the period's plan and the full seams, by day; a trip's ore set in the
## store on TRIP_DAY (what the period's full sacks hold, no more than the store's room to comfort).
func _days(hf: Zone) -> void:
	var economy: Economy = World.economy
	var sack := int(Items.yield_of(Seam.ORE).get("ore", 5))
	var meet := float(economy.workings_rule().get("meet", 0.8))
	var lines := PackedStringArray()
	var turns := DayNight.day_steps / 300
	var trip := 0
	var checked := 0
	for day in DAYS + 1:
		if day == TRIP_DAY:
			var plan := economy.workings_plan(HF)
			var room := maxi(int(economy.rules.get("comfort", {}).get("ore", 20)) - World.stockpile.count(UMBRAGE, "ore"), 0)
			trip = mini(int(plan["quota"]) * sack, room)
			World.stockpile.deposit(UMBRAGE, "ore", trip, "test")
		var wanted := economy.ore_wanted(HF)
		var plan := economy.workings_plan(HF)
		var quota := int(plan["quota"])
		var full := _full(hf)
		var trades: Array = World.towns.residents(UMBRAGE).map(func(id: String) -> String: return ",".join(World.production.trades_of(id)))
		trades.sort()
		var shops: Array = World.production.workshop_ids(UMBRAGE).map(func(id: String) -> String: return str(World.production.workshop(id)["trade"]))
		shops.sort()
		var held: Array = World.towns._town(UMBRAGE).get("captives", []).map(func(each: Dictionary) -> String: return str(each.get("trade", "")))
		var queued := PackedStringArray()
		for id in World.production.jobs():
			var job := World.production.job(id)
			if job.get("town") == UMBRAGE and int((job.get("cost", {}) as Dictionary).get("ore", 0)) > 0:
				queued.append("%s %s %d ore" % [job.get("recipe", ""), job.get("state", ""), int(job["cost"]["ore"])])
		lines.append("day %d: store ore %d, wanted %d, period %d quota %d mined %d, full seams %d of %d%s; smith %s (workshops %s, captives %s); builds with ore [%s]" % [day,
			World.stockpile.count(UMBRAGE, "ore"), wanted, int(plan["period"]), quota, int(plan["mined"]), full, _seams(hf).size(),
			(", a trip's %d ore set in the store" % trip) if day == TRIP_DAY else "", "yes" if "smith" in trades else "no", ",".join(shops), held, ", ".join(queued)])
		if wanted > 0 and day % int(economy.workings_rule().get("every_days", 3)) == 0:
			checked += 1
			_check(quota * sack >= meet * wanted and quota * sack < wanted + sack and full == mini(quota - int(plan["mined"]), _seams(hf).size()),
				"day %d: %d ore wanted wakes %d sacks (%d ore): at least %.0f%% of it, under a sack past it (never 45 of 10)" % [day, wanted, quota, quota * sack, meet * 100.0])
		for turn in turns:
			World.steps = (World.steps / 300 + 1) * 300
			DayNight.update()
			World.world_tick(0)
			World.refill_seams()
	_check(checked > 0, "(a period checked with ore wanted)")
	for line in lines:
		_say(line)


## Each seam's steps from the way in and the monsters within GUARD_CELLS of its shortest way; by half, and by
## the pool deep_share would draw from.
func _guards(hf: Zone, rule: Dictionary, generation: int) -> void:
	var was := World.enter(hf)
	var from: Variant = Level.load_level(HF).get("spawn_points", {}).get(str(rule["places"][HF]["from"]))
	var start: Vector2i = from[0] if from is Array and not (from as Array).is_empty() and from[0] is Vector2i else (from if from is Vector2i else Vector2i(-1, -1))
	var parent := {start: start}
	var steps := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + way
			if steps.has(next) or not hf.floor.has(next):
				continue
			steps[next] = int(steps[cell]) + 1
			parent[next] = cell
			queue.append(next)
	var monsters: Array = hf.entities.filter(func(entity: GridEntity) -> bool: return entity is Monster)
	var kinds := {}
	for monster: GridEntity in monsters:
		var kind := String(monster.name).rstrip("0123456789")
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	_say("Hollowfell generation %d from %s: %d floor cells, %d seams, %d monsters %s; a newcomer's max_hp 20" % [generation, start, hf.floor.size(), _seams(hf).size(), monsters.size(), kinds])
	var rows: Array = []
	for seam: Seam in _seams(hf):
		var reach := seam.tile
		if not steps.has(reach):
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if steps.has(seam.tile + way) and (not steps.has(reach) or int(steps[seam.tile + way]) < int(steps[reach])):
					reach = seam.tile + way
		if not steps.has(reach):
			rows.append([9999, seam.tile, -1, "unreached"])
			continue
		var path: Array[Vector2i] = []
		var at := reach
		while at != start:
			path.append(at)
			at = parent[at]
		var near := {}
		for monster: GridEntity in monsters:
			for cell in path:
				if maxi(absi(cell.x - monster.tile.x), absi(cell.y - monster.tile.y)) <= GUARD_CELLS:
					near[String(monster.name).rstrip("0123456789")] = int(near.get(String(monster.name).rstrip("0123456789"), 0)) + 1
					break
		var count := 0
		for kind: String in near:
			count += int(near[kind])
		rows.append([int(steps[reach]), seam.tile, count, str(near), not seam.spent])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var listed := PackedStringArray()
	for row: Array in rows:
		listed.append("%s %d steps %d guards%s" % [row[1], row[0], row[2], " FULL" if row.size() > 4 and row[4] else ""])
	_say("g%d seams deepest first: %s" % [generation, "; ".join(listed)])
	var half := ceili(rows.size() * 0.5)
	for share: float in [0.25, 0.5, 0.75, 1.0]:
		var pool := rows.slice(0, ceili(rows.size() * share))
		_say("g%d deep_share %.2f: the pool %d seams, steps %s, guards between %s" % [generation, share, pool.size(), _spread(pool, 0), _spread(pool, 2)])
	_say("g%d the near half (%d seams): steps %s, guards between %s" % [generation, rows.size() - half, _spread(rows.slice(half), 0), _spread(rows.slice(half), 2)])
	_check(rows.all(func(row: Array) -> bool: return row[2] >= 0), "generation %d: every seam reached from the way in" % generation)
	# 835 amended (2): near_share of the period's sacks among the nearer seams (outside the deep_share pool), the rest in it.
	var pool := ceili(rows.size() * float(rule.get("deep_share", 0.5)))
	var full_rows := rows.filter(func(row: Array) -> bool: return row.size() > 4 and row[4])
	var near_full := full_rows.filter(func(row: Array) -> bool: return rows.find(row) >= pool)
	var deep_full := full_rows.filter(func(row: Array) -> bool: return rows.find(row) < pool)
	var near_want := floori(full_rows.size() * float(rule.get("near_share", 0.0)))
	var near_guards := near_full.map(func(row: Array) -> int: return int(row[2]))
	var deep_guards := deep_full.map(func(row: Array) -> int: return int(row[2]))
	_check(not full_rows.is_empty() and near_full.size() == near_want and deep_full.size() == full_rows.size() - near_want,
		"generation %d: of the period's %d full seams, %d among the nearer seams (guards by the way %s) and %d past them in the deep_share %.2f pool (%s)" % [
			generation, full_rows.size(), near_full.size(), near_guards, deep_full.size(), float(rule.get("deep_share", 0.5)), deep_guards])
	World.enter(was)


func _spread(rows: Array, at: int) -> String:
	if rows.is_empty():
		return "none"
	var values: Array = rows.map(func(row: Array) -> int: return int(row[at]))
	values.sort()
	var sum := 0
	for value: int in values:
		sum += value
	return "min %d mean %.1f max %d" % [values[0], float(sum) / values.size(), values[-1]]


## What one trip carries: a newcomer's load band with the pick and 1 to 6 sacks (decision 676's bands), and
## a companion's beside him.
func _carry(main: Node) -> void:
	var host: Player = main._players.get(Net.local_id)
	var pick := float(Items.def("pick").get("weight", 3.5))
	var sack := float(Items.def(Seam.ORE).get("weight", 10.0))
	var bands := PackedStringArray()
	var cap := World.load_capacity(host) if host != null else 80.0
	for n in range(1, 7):
		var share := (pick + n * sack) / cap
		bands.append("%d: %s" % [n, "light" if share < World.load_free else "burdened" if share < World.load_heavy else "heavy" if share < World.load_overloaded else "overloaded"])
	var her := Companion.new()
	var her_cap := World.load_capacity(her)
	her.free()
	_say("a trip's carry: a sack %.0f kg of %d ore, stack %d a slot, %d slots; his capacity %.0f kg, hers %.0f kg; his band with the pick and n sacks: %s" % [sack,
		int(Items.yield_of(Seam.ORE).get("ore", 5)), int(Items.def(Seam.ORE).get("stack", 1)), Items.CARRIED, cap, her_cap, ", ".join(bands)])
