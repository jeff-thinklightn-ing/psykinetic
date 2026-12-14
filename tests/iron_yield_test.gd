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
const DAYS := 10
## A trip's day in each workings period (its first day + 1): what the period's sacks hold, no more than wanted.
const TRIP_AT := 1
## Days with the workings off after DAYS, then days with a smith home (835 amended (3)'s upkeep beside him).
const OFF_DAYS := 3
const SMITH_DAYS := 6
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
	_laid_at_open(hf)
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


## 835 amended (5), playtest's TASK 64 run: Hollowfell as it opens, before any world tick, is already laid
## for the period (each seam's spec names it, the period's sacks full and the rest rubble), so the spawn a
## client entering then is sent carries each seam's spent as the server has it (Seam replicates spent from its
## spawn on); the world tick after lays nothing again. On main's code the zone opened with every seam full
## till the next world tick: the newcomer drew 5 full where 2 were, and struck rubble.
func _laid_at_open(hf: Zone) -> void:
	var plan := World.economy.workings_plan(HF)
	var seams := _seams(hf)
	var laid := seams.filter(func(seam: Seam) -> bool: return int(seam.spawn_spec.get("props", {}).get("period", -1)) == int(plan["period"])).size()
	var want := clampi(int(plan["quota"]) - int(plan["mined"]), 0, seams.size())
	var spent := seams.filter(func(seam: Seam) -> bool: return seam.spent).size()
	var sent := seams.filter(func(seam: Seam) -> bool:
		var path := NodePath(".:spent")
		return seam.sync.replication_config.has_property(path) and seam.sync.replication_config.property_get_spawn(path)).size()
	_check(not seams.is_empty() and laid == seams.size() and _full(hf) == want and spent == seams.size() - want and sent == seams.size(),
		"Hollowfell laid as it opens, before any tick: %d of %d seams laid for period %d, %d full (the period's %d), %d rubble; spent sent at each one's spawn %d of %d"
		% [laid, seams.size(), int(plan["period"]), _full(hf), want, spent, sent, seams.size()])
	_check(World.refill_seams() == 0 and _full(hf) == want, "the world tick after lays nothing again (%d full)" % _full(hf))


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


## The ore wanted, the store's ore, the period's plan and the full seams, by day, over DAYS with a trip paid
## each period (bank_sale, as a player's hand-in) of what the period's sacks hold, no more than wanted; the
## workings' upkeep (835 amended (3)) turned at each period's start. Then OFF_DAYS with the workings off,
## then SMITH_DAYS with a smith home, his ore counted toward the upkeep.
func _days(hf: Zone) -> void:
	var economy: Economy = World.economy
	var sack := int(Items.yield_of(Seam.ORE).get("ore", 5))
	var meet := float(economy.workings_rule().get("meet", 0.8))
	var every := int(economy.workings_rule().get("every_days", 3))
	var upkeep: Dictionary = economy.workings_rule().get("upkeep", {})
	var floor_gold := int(economy.rules.get("gold_floor", 0))
	var lines := PackedStringArray()
	var checked := 0
	var back_at := 0
	var kept_turns := 0
	var low_gold := 1 << 30
	var paid_trips := 0
	var smith_turns := {}
	for day in DAYS + OFF_DAYS + SMITH_DAYS + 1:
		var stage := "on" if day <= DAYS else "off" if day <= DAYS + OFF_DAYS else "smith"
		if day == DAYS + 1:
			var rules := economy.rules.duplicate(true)
			rules["workings"]["on"] = false
			economy.rules = rules
		if day == DAYS + OFF_DAYS + 1:
			var rules := economy.rules.duplicate(true)
			rules["workings"]["on"] = true
			economy.rules = rules
			World.towns._move_in(UMBRAGE, "iron_yield_smith", "Hamar", "smith", "a smith comes (iron_yield_test)")
		var off_ore := World.stockpile.count(UMBRAGE, "ore")
		var trip := 0
		var paid := 0
		if stage != "off" and day % every == TRIP_AT:
			var plan := economy.workings_plan(HF)
			trip = mini(int(plan["quota"]) * sack, economy.ore_wanted(HF))
			if trip > 0:
				paid = economy.bank_sale(UMBRAGE, "iron_yield_trip", {"ore": trip})
				World.stockpile.deposit(UMBRAGE, "ore", trip, "a trip (iron_yield_test)")
				paid_trips += 1 if paid > 0 else 0
		var wanted := economy.ore_wanted(HF)
		var plan := economy.workings_plan(HF)
		var quota := int(plan["quota"])
		var full := _full(hf)
		var turned := economy.upkeep_of(UMBRAGE)
		var rate := World.production.tools_bonus(UMBRAGE)
		var gold := World.stockpile.count(UMBRAGE, "gold")
		if stage == "on" and day > 0:
			low_gold = mini(low_gold, gold)
		var smith_ore := World.production.taken(UMBRAGE, "smith", "ore")
		lines.append("day %d (%s): store ore %d, wanted %d, period %d quota %d mined %d, full seams %d of %d%s; upkeep %s, bonus %.2f; gold %d, the trade's credit %d and debt %d; smith's ore all told %d" % [day, stage,
			World.stockpile.count(UMBRAGE, "ore"), wanted, int(plan["period"]), quota, int(plan["mined"]), full, _seams(hf).size(),
			(", a trip of %d ore paid %d gold" % [trip, paid]) if trip > 0 else "", turned, rate, gold,
			int(economy._purse_of(UMBRAGE)["gold"]), int(economy._trade_debt.get(UMBRAGE, 0)), smith_ore])
		if stage != "off" and wanted > 0 and day % every == 0:
			checked += 1
			_check(quota * sack >= meet * wanted and quota * sack < wanted + sack and full == mini(quota - int(plan["mined"]), _seams(hf).size()),
				"day %d: %d ore wanted wakes %d sacks (%d ore): at least %.0f%% of it, under a sack past it (never 45 of 10)" % [day, wanted, quota, quota * sack, meet * 100.0])
		if stage == "on" and day % every == 0 and day > 0:
			# The period's turn ran at its first tick: the trip's 20 less the upkeep's ore (835 amended (6): 4).
			back_at += 1 if wanted == int(upkeep.get("ore", 0)) and int(turned.get("used", -1)) == int(upkeep.get("ore", 0)) else 0
			kept_turns += 1 if bool(turned.get("kept", false)) and is_equal_approx(rate, float(upkeep.get("bonus", 1.0))) else 0
		if stage == "on" and day == 1:
			_check(is_equal_approx(rate, 1.0), "day 1: before any period's upkeep the workshops at 1.0 (%.2f)" % rate)
		if stage == "smith" and not turned.is_empty():
			smith_turns[int(turned["period"])] = turned
		for turn in DayNight.day_steps / 300:
			World.steps = (World.steps / 300 + 1) * 300
			DayNight.update()
			World.world_tick(0)
			World.refill_seams()
			if stage == "smith" and not economy.upkeep_of(UMBRAGE).is_empty():
				smith_turns[int(economy.upkeep_of(UMBRAGE)["period"])] = economy.upkeep_of(UMBRAGE)
		if stage == "off" and day > DAYS:
			_check(economy.upkeep_of(UMBRAGE).is_empty() and is_equal_approx(World.production.tools_bonus(UMBRAGE), 1.0)
					and not World.stockpile.ledger(UMBRAGE).any(func(line: Dictionary) -> bool: return str(line["by"]).begins_with("upkeep") and int(line["step"]) > World.steps - DayNight.day_steps),
				"day %d, the workings off: no upkeep taken, the workshops at 1.0 (store ore %d before the day, %d after: what moved is the town's own work)" % [day, off_ore, World.stockpile.count(UMBRAGE, "ore")])
	var turns := int(DAYS / every)
	_check(checked > 0, "(a period checked with ore wanted)")
	_check(back_at == turns, "each period's turn over %d days: the upkeep used %d of the store and the want came back at %d (%d of %d turns)" % [DAYS, int(upkeep.get("ore", 0)), int(upkeep.get("ore", 0)), back_at, turns])
	_check(kept_turns == turns, "each period met: tools kept, the workshops at %.2f (%d of %d turns)" % [float(upkeep.get("bonus", 1.0)), kept_turns, turns])
	_check(paid_trips >= turns + 1 and low_gold >= floor_gold, "a trip paid each period (%d), Umbrage's gold never under its floor %d from the first trip (lowest %d)" % [paid_trips, floor_gold, low_gold])
	# His ore over a period: the change in his count between turns; the upkeep used no more than the rest.
	var periods: Array = smith_turns.keys()
	periods.sort()
	var smith_rows := PackedStringArray()
	var smith_ok := periods.size() >= 2
	for k in range(1, periods.size()):
		var was: Dictionary = smith_turns[periods[k - 1]]
		var now: Dictionary = smith_turns[periods[k]]
		var his := int(now["smith"]) - int(was["smith"])
		smith_ok = smith_ok and int(now.get("used", -1)) >= 0 and int(now["used"]) <= maxi(int(upkeep.get("ore", 0)) - his, 0)
		smith_rows.append("period %d: his ore %d, the upkeep used %d, kept %s" % [periods[k], his, int(now.get("used", -1)), now.get("kept")])
	_check(smith_ok, "a smith home: each period's upkeep used at most what his own ore left of %d, never the sum (%s)" % [int(upkeep.get("ore", 0)), "; ".join(smith_rows)])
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
