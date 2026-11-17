extends Node
## Farms (decision 449), on a clock of their own with the real rules
## (levels/economy.json "crop", buildings.field) and Season's year from
## the first day of spring: a field's crop sown by its farmer in spring,
## grown in summer by the rain (a normal year about one, a drought less), a
## summer storm flattening half, brought in in autumn as harvest x level x
## growth food, roots in winter; no farmer in spring: no crop; away in
## autumn: it rots; a field at level 2 gives twice; a field with no farmer
## gets a newcomer after growth_days; the crop saved and loaded. A
## woodcutter's wood, more with a woodshed, and one coming to a town with
## a building waiting on wood. The sought (613): a farmer wanted is sought,
## placed, freed, lost, found again and brought home; held at a camp, home
## with its fall; answered by another; saved.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const TOWN := "fm/store"
const DAY := 54000

var _failures := 0
var _now := 0
var _rules := {}
## The rules with decline (649); _rules has none, so the other tests' towns
## never fall into disrepair for want of wood.
var _full := {}
var _rain := 0.11
var _storm := false


func _ready() -> void:
	World.set_process(false)
	DayNight.day_steps = DAY
	Season.season_days = 7
	Season.year_phase = 0.0
	Season.year_anchor = 0
	_full = Production.read_rules()
	_rules = _full.duplicate(true)
	_rules.erase("decline")
	# No day's visitor roll in the crop's rows (711 amended (4)): a year of strangers' notes outran the town's log
	# (Towns.LOG_SIZE) and took "the field is sown" with it; the trader's and the visitors' rows set their own chance.
	_rules["visitors"]["chance"] = 0.0
	_test_years()
	_test_field_work()
	_test_missed()
	_test_refused()
	_test_late_sow()
	_test_farmer_comes()
	_test_free_name()
	_test_look()
	_test_woodcutter()
	_test_gatherers()
	_test_gatherers_lacking()
	_test_town_regard()
	_test_felling()
	_test_stages()
	_test_decline()
	_test_settle()
	_test_hunger_harms_none()
	_test_recruit()
	_test_ruin_regrows()
	_test_flock()
	_test_butcher()
	_test_season_scale()
	_test_maker_comes()
	_test_sought()
	_test_sought_first()
	_test_herders()
	_test_visitors()
	_test_trader()
	_test_benches()
	_test_progress_queued()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## A newcomer's name (552 amended (2)): never a living one's. The stall's keeper (rules.vendor.name,
## Rolf, once also a farmer's name), anyone Main names living outside Towns (names_taken: the
## settled, a healer, Wren), and a resident of another town are all skipped; the farmer list no
## longer holds Rolf.
func _test_free_name() -> void:
	var towns := _towns()
	_check(not "Rolf" in towns.rules["crop"]["names"], "Rolf, the stall's keeper, no longer a farmer's name")
	var names: Array = ["Rolf", "Wilf", "Tam", "Wren", "Hilde"]
	_check(towns._free_name(TOWN, names, 0) == "Wilf", "the stall's keeper skipped: Rolf -> %s" % towns._free_name(TOWN, names, 0))
	_check(towns._free_name(TOWN, names, 2) == "Wren", "this town's Tam skipped: %s" % towns._free_name(TOWN, names, 2))
	towns.names_taken = func() -> Array: return ["Wren", "Snagfin"]
	_check(towns._free_name(TOWN, names, 3) == "Hilde", "a companion named Wren skipped: %s" % towns._free_name(TOWN, names, 3))
	towns.note_rescue("fm/other", "o1", "Hilde", "farmer")
	_check(towns._free_name(TOWN, names, 3) == "Wilf" and towns._free_name(TOWN, ["Hilde", "Bert"], 0) == "Bert",
		"another town's Hilde skipped: %s" % towns._free_name(TOWN, names, 3))
	_check(towns._free_name(TOWN, ["Tam", "Wren"], 1) == "Wren", "every name taken: the pick's own, as before")
	# 613 amended (6), the two Eddas (playtest's rescue walk): a trader named Edda came the step the
	# word went out of Edda the farmer. Both ways: a visitor's name skips the sought, and a sought
	# one's (any newcomer's) skips the visitors of every town.
	var kinds: Dictionary = towns.rules["visitors"]["kinds"]
	var kept_names: Array = kinds["trader"]["names"]
	kinds["trader"]["names"] = ["Edda", "Maud"]
	towns._seek(TOWN, "fm_sought_edda", "Edda", "farmer")
	var draw := RandomNumberGenerator.new()
	var came: Array[String] = []
	for seed in 4:  # Whichever the draw picks, the sought Edda's name is skipped.
		draw.seed = seed
		towns._town(TOWN)["visitors"] = []  # One at a time: a Maud already here would take the last free name.
		towns._visitor_comes(TOWN, "trader", draw)
		came.append(str((towns._town(TOWN)["visitors"] as Array).back()["name"]))
	_check(came == ["Maud", "Maud", "Maud", "Maud"], "a visitor never takes a sought one's name (%s)" % [came])
	kinds["trader"]["names"] = kept_names
	towns._town(TOWN)["sought"].erase("fm_sought_edda")
	towns._town("fm/other")["visitors"] = [{"id": "visitor_fm_other_1", "name": "Bert", "kind": "trader"}]
	_check(towns._free_name(TOWN, ["Bert", "Cole"], 0) == "Cole", "a newcomer never takes a visitor's name, another town's too: %s" % towns._free_name(TOWN, ["Bert", "Cole"], 0))
	towns._town("fm/other")["visitors"] = []


func _towns(level := 1, with_farmer := true, rules := _rules) -> Towns:
	_now = 0
	var clock := func() -> int: return _now
	var work := Production.new({}, Stockpile.new({}, clock, ItemBook.new(clock)), null, clock, rules)
	var towns := Towns.new({}, work, rules, clock)
	towns.rain = func(_town: String, from: float, to: float) -> float: return _rain * (to - from) / DAY
	towns.storms = func(_town: String, from: float, to: float) -> Array:
		# One full storm late in summer (day 13), if wanted.
		var at := 13.0 * DAY + 100.0
		return [{"id": "storm:test:1", "strength": 1.0}] if _storm and at >= from and at < to else []
	towns._town(TOWN)["buildings"]["field"] = {"kind": "field", "level": level, "state": Towns.STANDING, "since": 0, "job": 0}
	if with_farmer:
		towns.note_rescue(TOWN, "f1", "Tam", "farmer")
	return towns


## A year of [param towns] from now; the food it brought in.
func _year(towns: Towns, days := 28) -> int:
	var before := towns.production.stockpile.count(TOWN, "food")
	var until := _now + days * DAY
	while _now < until:
		_now += World.WORLD_TICK_STEPS
		towns.tick()
		towns.production.tick()
	return towns.production.stockpile.count(TOWN, "food") - before


## The farmer's work window (566 amended, npc's hoe): Towns.field_work true
## exactly while the work counts toward the crop, spring unsown and autumn
## sown with the farm manned; never with no farmer.
func _test_field_work() -> void:
	print("
== the field's work window ==")
	_rain = 0.11
	_storm = false
	var towns := _towns()
	var seen := {}
	var wrong: Array = []
	var until := _now + 28 * DAY
	while _now < until:
		_now += World.WORLD_TICK_STEPS
		towns.tick()
		towns.production.tick()
		var season := Season.name_at(_now)
		var stage := str(towns.crop(TOWN).get("stage", ""))
		var working := towns.field_work(TOWN)
		var counts := (season in ["spring", "summer"] and stage == "" or season == "autumn" and stage == "sown") and towns.production.manned("%s:field" % TOWN)
		if working != counts and wrong.size() < 3:
			wrong.append([_now, season, stage, working])
		seen["%s %s" % [season, working]] = true
	_check(wrong.is_empty(), "true exactly while the farmer's work counts (%s)" % [wrong])
	_check(seen.has("spring true") and seen.has("spring false") and seen.has("autumn true") and seen.has("autumn false")
		and not seen.has("summer true") and not seen.has("winter true"), "sowing in spring, harvest in autumn, then done (%s)" % [seen.keys()])
	var idle := _towns(1, false)
	_now += World.WORLD_TICK_STEPS
	idle.tick()
	_check(not idle.field_work(TOWN), "no farmer: no field work")


func _test_years() -> void:
	print("\n== a year of the crop ==")
	var rule: Dictionary = _rules["crop"]
	var harvest := float(rule["harvest"])
	var roots := int(rule["roots"])
	_rain = 0.11
	_storm = false
	var towns := _towns()
	var normal := _year(towns)
	_check(towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the field is sown"), "sown in spring")
	_check(normal >= roundi(harvest * 0.9) + roots and normal <= roundi(harvest * 1.15) + roots,
		"a normal year (rain %.2f a day): about harvest + roots (%d food)" % [_rain, normal])
	_rain = 0.0
	var dry := _year(_towns())
	_check(dry == roundi(harvest * float(rule["growth"]["base"])) + roots, "a drought: base growth only (%d food)" % dry)
	_rain = 0.11
	_storm = true
	var rules := _rules.duplicate(true)
	rules["crop"]["flatten"] = 1.0
	var storm_town := _towns(1, true, rules)
	var flattened := _year(storm_town)
	_check(flattened < normal - roundi(harvest * 0.3) and storm_town.crop(TOWN)["flattened"] >= 0
		and storm_town.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "a storm flattened half the crop"),
		"a summer storm flattens it (%d food)" % flattened)
	_storm = false
	var twice := _year(_towns(2))
	_check(absi(twice - 2 * normal) <= 2, "a field at level 2 gives twice (%d)" % twice)
	towns = _towns()
	_year(towns, 12)
	var saved := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _rules, func() -> int: return _now)
	_check(saved.crop(TOWN)["stage"] == "sown" and is_equal_approx(float(saved.crop(TOWN)["growth"]), float(towns.crop(TOWN)["growth"])),
		"the growing crop saved and loaded (%s)" % [saved.crop(TOWN)])


func _test_missed() -> void:
	print("\n== a farmer away ==")
	var rule: Dictionary = _rules["crop"]
	_rain = 0.11
	var towns := _towns()
	towns.production.set_away("f1", true)
	var spring := _year(towns, 14)
	towns.production.set_away("f1", false)
	var rest := _year(towns, 14)
	_check(spring + rest == int(rule["roots"]) and towns.crop(TOWN)["stage"] == "", "away all spring and summer: nothing sown, none in autumn (449 amended (1)), only the roots (%d)" % (spring + rest))
	towns = _towns()
	_year(towns, 13)
	towns.production.set_away("f1", true)
	_year(towns, 8)  # Through all of autumn (days 14 to 21).
	_check(not towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return str(line["what"]).begins_with("the harvest is in")), "away all autumn: not brought in")
	towns.production.set_away("f1", false)
	_year(towns, 2)
	_check(towns.crop(TOWN)["stage"] == "rotted" and towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the crop rotted in the field"),
		"not brought in by winter: it rots")


## 449 amended (2) (the box's 120 roots of 11-15, "roots dug" in the town log with nothing banked): a
## harvest or roots the store refuses (Production.deliver false, as Economy.deliver at the owed cap
## was) are not counted in: the town log says so once, the crop stays in the field (the roots in the
## ground), and the next turn tries again; taken, they are in as before.
func _test_refused() -> void:
	print("\n== a harvest the store refuses ==")
	_rain = 0.11
	_storm = false
	var towns := _towns()
	var gate := {"refuse": true}
	var store := towns.production.stockpile
	towns.production.deliver = func(town: String, worker_id: String, what: String, count: int, why: String) -> bool:
		return false if gate["refuse"] else store.deposit(town, what, count, worker_id, why, worker_id)
	var said := func(prefix: String) -> int:
		return towns.log_of(TOWN).filter(func(line: Dictionary) -> bool: return str(line["what"]).begins_with(prefix)).size()
	var before := store.count(TOWN, "food")
	_year(towns, 19)  # Into autumn's sixth day (14 to 20; winter at 21): the work done, the store refusing.
	_check(said.call("the harvest is in") == 0 and towns.crop(TOWN)["stage"] == "sown" and store.count(TOWN, "food") == before,
		"refused: not in, the crop still in the field, nothing banked (%s, food %d)" % [towns.crop(TOWN)["stage"], store.count(TOWN, "food") - before])
	_check(said.call("the store could not take the harvest") == 1, "the refusal said once in the town log, not every turn (%d)" % said.call("the store could not take the harvest"))
	gate["refuse"] = false
	_year(towns, 1)  # To day 20, still autumn: the roots not yet due.
	_check(said.call("the harvest is in") == 1 and towns.crop(TOWN)["stage"] == "harvested" and store.count(TOWN, "food") > before,
		"taken on a later turn: in, and banked (%d food)" % (store.count(TOWN, "food") - before))
	var harvested := store.count(TOWN, "food")
	gate["refuse"] = true
	_year(towns, 3)  # Into winter (day 21): the roots refused.
	_check(said.call("roots dug") == 0 and not bool(towns.crop(TOWN)["roots"]) and store.count(TOWN, "food") == harvested,
		"roots refused: not dug, nothing banked")
	_check(said.call("the store could not take the roots") == 1, "the roots' refusal said once (%d)" % said.call("the store could not take the roots"))
	gate["refuse"] = false
	_year(towns, 1)
	_check(said.call("roots dug") == 1 and bool(towns.crop(TOWN)["roots"]) and store.count(TOWN, "food") == harvested + int(_rules["crop"]["roots"]),
		"roots taken on a later turn: dug and banked (%d food)" % (store.count(TOWN, "food") - harvested))


## 449 amended (1) (Jeff 11-13, pick 2 A): a field may be sown in summer while unsown, and the later
## it is sown the smaller the crop, from the growth already there: a summer-sown crop grows the summer
## days left. A farmer home on summer's day k (of the season's days) sows that day; his crop is about
## (days - k) / days of a spring-sown one's. In autumn nothing is sown.
func _test_late_sow() -> void:
	print("
== sown late, in summer (449 amended (1)) ==")
	_rain = 0.0  # Base growth only: the crop is base x the summer days it grows.
	_storm = false
	var days := Season.season_days
	var base := float(_rules["crop"]["growth"]["base"])
	var spring_sown := _towns()
	_year(spring_sown, 2 * days)  # Spring and summer.
	var full := float(spring_sown.crop(TOWN)["growth"])
	_check(is_equal_approx(full, base) or absf(full - base) < 0.01, "sown in spring: a whole summer's growth (%.3f)" % full)
	var shares: Array[String] = []
	for k: int in [0, 2, 4, 6]:
		var late := _towns()
		late.production.set_away("f1", true)
		_year(late, days + k)  # All spring, and k days of summer.
		late.production.set_away("f1", false)
		_year(late, days - k)  # The rest of summer.
		var got := float(late.crop(TOWN)["growth"])
		var want := base * float(days - k) / days
		shares.append("day %d: %.3f of %.3f" % [k, got, want])
		_check(late.crop(TOWN)["stage"] == "sown" and absf(got - want) < 0.02 and late.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the field is sown"),
			"home on summer's day %d of %d: sown that day, %.2f of a whole summer's growth (%.3f, wanted %.3f)" % [k, days, float(days - k) / days, got, want])
	print("  (%s)" % ", ".join(shares))
	var autumn := _towns()
	autumn.production.set_away("f1", true)
	_year(autumn, 2 * days)
	autumn.production.set_away("f1", false)
	_year(autumn, days)
	_check(autumn.crop(TOWN)["stage"] == "" and not autumn.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the field is sown"),
		"home in autumn: nothing sown (%s)" % autumn.crop(TOWN)["stage"])
	_rain = 0.11


func _test_farmer_comes() -> void:
	print("\n== a field with no farmer ==")
	var towns := _towns(1, false)
	_year(towns, int(_rules["crop"]["growth_days"]) - 1)
	_check(towns.residents(TOWN).is_empty(), "not before growth_days")
	_year(towns, 2)
	var farmers := towns.residents(TOWN).filter(func(id: String) -> bool: return "farmer" in towns.production.worker(id)["trades"])
	_check(farmers.size() == 1 and towns.production.worker(farmers[0])["origin"] == "growth", "then a farmer comes (%s)" % [farmers])
	_year(towns, 7)
	_check(towns.residents(TOWN).filter(func(id: String) -> bool: return "farmer" in towns.production.worker(id)["trades"]).size() == 1, "and only one")


## The field's look through a year (decision 457), each change told once.
func _test_look() -> void:
	print("
== the field's look ==")
	_rain = 0.11
	_storm = true
	var rules := _rules.duplicate(true)
	rules["crop"]["flatten"] = 1.0
	var towns := _towns(1, true, rules)
	var told: Array[String] = []
	var tell := func(_town: String, kind: String) -> void:
		if kind == "field":
			told.append(towns.buildings_of(TOWN)["field"]["crop"])
	towns.building_changed.connect(tell)
	var seen: Array[String] = []
	var until := _now + 28 * DAY
	while _now < until:
		_now += World.WORLD_TICK_STEPS
		towns.tick()
		towns.production.tick()
		var look := towns.crop_look(TOWN)
		if seen.is_empty() or seen.back() != look:
			seen.append(look)
	# The storm is late in summer (day 13): its day of "flattened" runs into autumn.
	_check(seen == ["", "sown", "growing", "flattened", "ripe", ""], "bare, sown, growing, flattened, ripe, bare (%s)" % [seen])
	_check(told == ["sown", "growing", "flattened", "ripe", ""], "each change told once, with the town's buildings (%s)" % [told])
	_check(not towns.buildings_of(TOWN)["field"].is_empty() and towns.buildings_of(TOWN)["field"].has("crop"), "the field's entry carries it")
	towns.building_changed.disconnect(tell)  # It holds the town: let both go.
	_storm = false


## The woodcutter (decision 497): wood every woodcutter.every steps,
## per_level more for a standing woodshed; a newcomer to a town whose
## building waits on wood with nobody to cut it.
func _test_woodcutter() -> void:
	print("
== the woodcutter ==")
	var rule: Dictionary = _rules["woodcutter"]
	var cuts := DAY / int(rule["every"]) - 1  # The first due one every after joining.
	var towns := _towns(1, false)
	towns.note_rescue(TOWN, "w1", "Bran", "woodcutter")
	var stock := towns.production.stockpile
	_year(towns, 1)
	_check(stock.count(TOWN, "wood") == int(rule["wood"]) * cuts, "a day's cutting: %d wood (%d cuts)" % [stock.count(TOWN, "wood"), cuts])
	towns._town(TOWN)["buildings"]["woodshed"] = {"kind": "woodshed", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	var before := stock.count(TOWN, "wood")
	_year(towns, 1)
	_check(stock.count(TOWN, "wood") - before == (int(rule["wood"]) + int(rule["per_level"])) * (cuts + 1), "with a woodshed: %d more a cut" % int(rule["per_level"]))
	towns.production.set_away("w1", true)
	before = stock.count(TOWN, "wood")
	_year(towns, 1)
	_check(stock.count(TOWN, "wood") == before, "away: none")
	var bare := _towns(1, false)
	_year(bare, int(ceilf(float(rule["growth_days"]))) + 1)
	_check(bare.residents(TOWN).is_empty(), "nothing waiting on wood: nobody comes")
	bare.add_xp(TOWN, 100, "test")
	_check(bare.unlock(TOWN, "tannery") and bare.building(TOWN, "tannery")["state"] == Towns.PLANNED, "a tannery planned, no wood for it")
	_year(bare, int(ceilf(float(rule["growth_days"]))) + 1)
	var cutters := bare.residents(TOWN).filter(func(id: String) -> bool: return "woodcutter" in bare.production.worker(id)["trades"])
	_check(cutters.size() == 1 and bare.production.worker(cutters[0])["origin"] == "growth", "a woodcutter comes (%s)" % [cutters])
	_year(bare, 3)
	_check(bare.residents(TOWN).filter(func(id: String) -> bool: return "woodcutter" in bare.production.worker(id)["trades"]).size() == 1, "and only one")


## Every town's gatherers (767): a woodcutter and a hunter seated once,
## only of a trade it lacks, said in its log in voice's words; the woodcutter
## cuts with no woodshed; never twice.
func _test_gatherers() -> void:
	print("\n== every town's gatherers, seated once (767) ==")
	var rule: Dictionary = _rules["gatherers"]
	var towns := _towns(1, false)
	var seated := towns.seat_gatherers(TOWN)
	var of := func(trade: String) -> Array: return towns.residents(TOWN).filter(func(id: String) -> bool: return trade in towns.production.worker(id)["trades"])
	_check(seated == ["carpenter", "hunter", "woodcutter"] and of.call("hunter").size() == 1 and of.call("woodcutter").size() == 1 and of.call("carpenter").size() == 1,
		"a woodcutter, a hunter and a carpenter move in (%s)" % [seated])
	var said := func(line: String) -> bool:
		return towns.log_of(TOWN).any(func(each: Dictionary) -> bool: return str(each["what"]).ends_with(line.trim_prefix("%s")))
	_check(said.call(str(rule["woodcutter"])) and said.call(str(rule["hunter"])) and said.call(str(rule["carpenter"])), "each said in the town's log, voice's words")
	_check(towns.seat_gatherers(TOWN).is_empty() and towns.residents(TOWN).size() == 3, "a second time: nobody")
	_year(towns, 1)
	_check(towns.production.stockpile.count(TOWN, "wood") > 0, "the woodcutter cuts with no woodshed: %d wood a day" % towns.production.stockpile.count(TOWN, "wood"))
	var kept := _towns(1, false)
	kept.note_rescue(TOWN, "w1", "Bran", "woodcutter")
	_check(kept.seat_gatherers(TOWN) == ["carpenter", "hunter"], "a town with its woodcutter: no second one")
	var saved := _towns(1, false)
	saved.from_dict(towns.to_dict())
	_check(saved.seat_gatherers(TOWN).is_empty(), "saved and loaded: never seated twice")


## A town's regard of a player (768): moved in half points, a day's gains
## capped and losses not, the residents' ladder for its word; kept through a
## save, a save from before loading every player a stranger; the recent
## effects kept to RECENT_KEPT; thriving held steady.
func _test_town_regard() -> void:
	print("
== a town's regard of a player (768) ==")
	var towns := _towns(1, false)
	var most := int(_rules["town_regard"]["day_most"])
	_check(towns.regard(TOWN, "p1") == {"score": 0.0, "word": "", "last": 0, "why": []}, "a stranger at first")
	towns.regard_move(TOWN, "p1", 2, Towns.REGARD_SHORT % "wood")
	_check(towns.regard(TOWN, "p1")["word"] == "known" and towns.regard(TOWN, "p1")["last"] == 1, "known once it moves, rising")
	_check(towns.regard_move(TOWN, "p1", most, Towns.REGARD_HOME) == most - 2, "the day's gains capped at day_most halves")
	_check(towns.regard_move(TOWN, "p1", 1, Towns.REGARD_HOME) == 0, "nothing more that day")
	_check(towns.regard_move(TOWN, "p1", -3, Towns.REGARD_LEFT) == -3 and towns.regard(TOWN, "p1")["last"] == -1, "a loss never capped, falling")
	_now += DAY
	_check(towns.regard_move(TOWN, "p1", 2, Towns.REGARD_THANKS) == 2, "a new day: gains again")
	for i in 3:
		_now += DAY
		towns.regard_move(TOWN, "p1", most, Towns.REGARD_BUILD % "inn")
	var it := towns.regard(TOWN, "p1")
	_check(it["word"] == "trusted" and it["score"] > 0.0 and it["score"] <= 1.0 and it["why"].size() == Standing.setting("why_kept"),
		"trusted past the ladder's mark; its reasons kept to why_kept (%s)" % [it])
	for i in Towns.RECENT_KEPT + 2:
		towns.note_recent(TOWN, "p1", "sold", "wood", i)
	_check(towns.recent(TOWN, "p1").size() == Towns.RECENT_KEPT and towns.recent(TOWN, "p1").back()["amount"] == Towns.RECENT_KEPT + 1, "recent kept to its last few")
	var saved := _towns(1, false)
	saved.from_dict(towns.to_dict())
	_check(saved.regard(TOWN, "p1") == it and saved.recent(TOWN, "p1") == towns.recent(TOWN, "p1"), "regard and recent through a save")
	var old := _towns(1, false)
	var before: Dictionary = towns.to_dict()
	before[TOWN].erase("regard")
	before[TOWN].erase("recent")
	old.from_dict(before)
	_check(old.regard(TOWN, "p1")["word"] == "" and old.recent(TOWN, "p1").is_empty(), "a save from before: a stranger, nothing recent")
	# Thriving: all at comfort to start, held till one falls under thriving_off of it.
	var stock := towns.production.stockpile
	for what: String in _rules["comfort"]:
		if what != "gold":
			stock.deposit(TOWN, what, towns.production.comfort(TOWN, what))
	_check(towns.thriving(TOWN), "every raw at comfort, nobody on the dole: thriving")
	var wood := towns.production.comfort(TOWN, "wood")
	stock.take(TOWN, "wood", wood / 10, "test")
	_check(towns.thriving(TOWN), "a little under comfort: still thriving")
	stock.take(TOWN, "wood", wood / 2, "test")
	_check(not towns.thriving(TOWN), "well under: no longer")
	stock.deposit(TOWN, "wood", wood / 2)
	_check(not towns.thriving(TOWN), "back near comfort but not at it: not yet again")


## A gatherer trade lacking after the first seating (767 amended, the
## coordinator: a companion called home, a newcomer sought and never found):
## seated once the town has lacked it for gatherers_days, through a save; a
## sought one comes in alone after those days, in voice's words.
func _test_gatherers_lacking() -> void:
	print("\n== a gatherer trade lacking: seated after its days (767 amended) ==")
	var days := int(_rules.get("gatherers_days", 0))
	_check(days == 7, "gatherers_days 7 (economy.json; %d)" % days)
	var towns := _towns(1, false)
	towns.gatherers_here = func(_town: String) -> bool: return true
	towns.tick()
	_check(not towns._town(TOWN).get("gatherers_seated", false),
		"never seated: the tick seats nobody (the first seating is Main's, at boot)")
	towns.seat_gatherers(TOWN)
	var carpenter: String = towns.residents(TOWN).filter(func(id: String) -> bool: return "carpenter" in towns.production.worker(id)["trades"])[0]
	towns._town(TOWN)["residents"].erase(carpenter)  # Gone, as a companion called home leaves.
	towns.production.remove_worker(carpenter)
	_now += DAY
	_check(towns.seat_gatherers(TOWN).is_empty() and towns._town(TOWN)["gatherers_lacking"].has("carpenter"), "lacking a day: noted, nobody yet")
	var saved := _towns(1, false)
	saved.from_dict(towns.to_dict())
	_now = DAY + days * DAY
	_check(saved.seat_gatherers(TOWN) == ["carpenter"] and not saved._town(TOWN)["gatherers_lacking"].has("carpenter"),
		"lacking %d days, through a save: a carpenter seated" % days)
	# A sought carpenter: not lacking (the rescue's), then in alone after the days.
	var sought := _towns(1, false)
	sought.seat_gatherers(TOWN)
	var first: String = sought.residents(TOWN).filter(func(id: String) -> bool: return "carpenter" in sought.production.worker(id)["trades"])[0]
	sought._town(TOWN)["residents"].erase(first)
	sought.production.remove_worker(first)
	sought._seek(TOWN, "carpenter:sought", "Wat", "carpenter")
	_now += (days + 1) * DAY
	_check(sought.seat_gatherers(TOWN).is_empty(), "sought: no second carpenter seated")
	sought._sought_turn(TOWN)
	var came := sought.residents(TOWN).has("carpenter:sought") and sought.sought(TOWN).is_empty() and not Production.off_work(sought.production.worker("carpenter:sought"))
	_check(came and sought.log_of(TOWN).any(func(line: Dictionary) -> bool: return str(line["what"]) == Towns.OWN_WAY % ["Wat", "carpenter", TOWN]),
		"unfound %d days: comes in alone, at work, in voice's words" % days)


## The forest real (591, economy's side): a cut takes its trees from maps'
## fell, wood_per_tree each; a lot cut bare brings deadwood, said once; the
## walk growing is said.
func _test_felling() -> void:
	print("
== wood from the forest standing ==")
	var rule: Dictionary = _rules["woodcutter"]
	_check(int(rule["wood_per_tree"]) == 2 and int(rule["deadwood"]) == 1, "2 wood a tree, 1 of deadwood (economy.json)")
	var towns := _towns(1, false)
	towns.note_rescue(TOWN, "w1", "Bran", "woodcutter")
	var asked: Array = []
	var standing := [3]
	towns.fell = func(town: String, site_id: String, wanted: int) -> int:
		asked.append([town, site_id, wanted])
		var took := mini(wanted, standing[0])
		standing[0] -= took
		return took
	var worker := towns.production.worker("w1")
	var site := {"id": "fm/woodlot", "area": "fm", "cell": Vector2i(10, 10)}
	_check(towns._felled(TOWN, site, 3, worker) == 4 and asked.back() == [TOWN, "fm/woodlot", 2], "a cut of 3 asks for 2 trees and brings their 4 wood (%s)" % [asked])
	_check(towns._felled(TOWN, site, 3, worker) == 2 and standing[0] == 0, "the last tree: 2 wood")
	var said := func(text: String) -> int: return towns.log_of(TOWN).filter(func(line: Dictionary) -> bool: return str(line["what"]).begins_with(text)).size()
	_check(towns._felled(TOWN, site, 3, worker) == 1 and towns._felled(TOWN, site, 3, worker) == 1 and said.call("the woodlot is cut bare") == 1,
		"cut bare: deadwood, never none, and said once")
	standing[0] = 5
	_check(towns._felled(TOWN, site, 3, worker) == 4 and not bool(towns._town(TOWN).get("lot_bare", false)), "the lot moved on: trees again")
	towns._town(TOWN)["lot_walk"] = 100
	towns._felled(TOWN, site, 3, worker)
	_check(said.call("the woodlot has moved out") == 1, "the walk grown: said")
	var plain := _towns(1, false)
	plain.note_rescue(TOWN, "w1", "Bran", "woodcutter")
	_year(plain, 1)
	_check(plain.production.stockpile.count(TOWN, "wood") > 0, "no fell set: a cut brings its wood as before")


## Stages toward a city (591, economy's side; 649): a settlement from the
## start, a hamlet with 4 residents, a field and wood 20, a village with 8
## residents, a temple, an inn, a forge, a pasture and its priest; never
## lowered by _stage_turn (only decline lowers it).
func _test_stages() -> void:
	print("
== settlement, hamlet, village, town, city ==")
	var towns := _towns(1, false)
	var rose: Array = []
	towns.stage_changed.connect(func(town: String) -> void: rose.append(town))
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "settlement" and rose == [TOWN], "a settlement from the start")
	for i in 4:
		towns.production.add_worker("v%d" % i, "V%d" % i, ["hauler"], TOWN, "test")
		towns._town(TOWN)["residents"].append("v%d" % i)
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "settlement", "4 and a field, no wood: not yet a hamlet")
	towns.production.stockpile.deposit(TOWN, "wood", 20, "test")
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "hamlet" and rose.size() == 2, "wood 20: a hamlet (%s)" % towns.stage(TOWN))
	for i in range(4, 7):
		towns.production.add_worker("v%d" % i, "V%d" % i, ["hauler"], TOWN, "test")
		towns._town(TOWN)["residents"].append("v%d" % i)
	towns.production.add_worker("pr", "Osric", ["priest"], TOWN, "appointed")
	towns._town(TOWN)["residents"].append("pr")
	for kind: String in ["temple", "inn", "forge"]:
		towns._town(TOWN)["buildings"][kind] = {"kind": kind, "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "hamlet", "no pasture: not yet a village")
	towns._town(TOWN)["buildings"]["pasture"] = {"kind": "pasture", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "village" and rose.size() == 3, "8 residents, temple, inn, forge, pasture, priest: a village (%s)" % towns.stage(TOWN))
	towns._town(TOWN)["buildings"]["inn"]["state"] = Towns.DAMAGED
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "village", "the inn damaged: _stage_turn never lowers")
	var saved := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _rules, func() -> int: return _now)
	_check(saved.stage(TOWN) == "village", "the stage saved")


## Towns fall as well as rise (649): a hamlet short of residents gains a
## day of strain a day and falls back at strain_days; a captive adds
## captive_strain; a day with nothing short takes one off. Upkeep paid
## nearest the store first: a short store leaves the furthest owing, and
## unkept_days later it is in disrepair (out of use), a level lost a season,
## a ruin, then gone: ruined told with its cells, never seeded again; all
## saved.
## After a fall a town settles before it rises (649 amended (3), the
## coordinator's: no fall and rise a tick apart): decline.rise_after_days
## calm days in a row, a strain day starting them again; on the sheet's
## strain as settling; saved.
## A resident a player would take along (companions' recruiting, the
## coordinator's): the town's only holder of a trade it needs can't be
## spared (Towns.sole_needed); one away pays no rent and is owed no wage
## floor while gone, and both run again when they're back.
func _test_recruit() -> void:
	print("\n== a resident who can't be spared, one away with a player ==")
	var towns := _towns(1, true)
	towns._town(TOWN)["buildings"]["forge"] = {"kind": "forge", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	towns.note_rescue(TOWN, "s1", "Bran", "smith")
	towns.note_rescue(TOWN, "h1", "Ash", "hauler")
	_check(towns.sole_needed(TOWN, "s1") == "the only smith" and towns.sole_needed(TOWN, "f1") == "the only farmer",
		"the only smith and the only farmer can't go (%s, %s)" % [towns.sole_needed(TOWN, "s1"), towns.sole_needed(TOWN, "f1")])
	_check(towns.sole_needed(TOWN, "h1") == "", "a hauler can (no kind of the town's needs one)")
	towns.note_rescue(TOWN, "s2", "Cuth", "smith")
	_check(towns.sole_needed(TOWN, "s1") == "", "a second smith: either may go")
	towns.production.set_away("s2", true)
	_check(towns.sole_needed(TOWN, "s1") == "the only smith", "the other smith away with a player: this one stays")
	var work := towns.production
	var economy := Economy.new({}, work.stockpile, work, func() -> int: return _now, _rules)
	work.pay("h1", 10, "test")
	work.set_away("h1", true)
	var purse := int(work.worker("h1")["purse"])
	var owed := int(work.worker("h1").get("owed", 0))
	economy._floor_turn()
	_now += 3 * DAY
	work._rent(_now + int(_rules["rent_every"]) * 3)
	economy._floor_turn()
	_check(int(work.worker("h1")["purse"]) == purse and int(work.worker("h1").get("owed", 0)) == owed,
		"away 3 days: no rent taken, no wage floor owed (purse %d, owed %d)" % [int(work.worker("h1")["purse"]), int(work.worker("h1").get("owed", 0))])
	work.set_away("h1", false)
	work._rent(_now + int(_rules["rent_every"]) * 6)
	_now += DAY
	economy._floor_turn()
	_check(int(work.worker("h1")["purse"]) < purse + int(_rules["wage_floor"]["gold"]) + 1 and
		(int(work.worker("h1")["purse"]) != purse or int(work.worker("h1").get("owed", 0)) != owed),
		"back: rent and the floor run again (purse %d, owed %d)" % [int(work.worker("h1")["purse"]), int(work.worker("h1").get("owed", 0))])


## Hunger harms nobody (918, Jeff 11-14: "dont punish town people for being
## hungry"): twenty hungry days in a hamlet, every resident of a trade with
## a story, the store bare: the same heads and the same stage at the end, no
## one gone; hunger adds no sickness (townsfolk.json sick.hungry 1). One who
## left before 918 (no "why") or for hunger comes home at the town's next
## turn by himself; one gone for unpaid wages waits to be found.
func _test_hunger_harms_none() -> void:
	print("\n== hunger harms nobody (918) ==")
	var towns := _towns(1, true, _full)
	towns.place_sought = func(_t: String, _tr: String, _v: Dictionary, _i: String) -> Variant: return {"place": "wilds/x", "where": "wilds"}
	towns._town(TOWN)["stage"] = "hamlet"
	for i in 4:
		towns.note_rescue(TOWN, "w%d" % i, "W%d" % i, "shepherd")
	var heads := towns.residents(TOWN).duplicate()
	heads.sort()
	var gone := []
	towns.wandered.connect(func(town: String, who: String) -> void: gone.append([town, who]))
	var store := towns.production.stockpile
	for day in 20:
		store.take(TOWN, "food", store.count(TOWN, "food"), "test")
		for id: String in towns.residents(TOWN):
			towns.production._workers[id]["fed"] = "hungry"
		_year(towns, 1)
	var after := towns.residents(TOWN).duplicate()
	after.sort()
	# (A gatherer the town seats on its own turn may join them; nobody leaves.)
	_check(gone.is_empty() and heads.all(func(h: String) -> bool: return h in after) and towns.stage(TOWN) == "hamlet" and towns.hungry_now(TOWN) >= heads.size(),
		"20 hungry days, the store bare: all %d heads still there, still a hamlet, nobody gone (%s, %s, gone %s)" % [heads.size(), after, towns.stage(TOWN), gone])
	# 918 amended (1): a town that can't pay keeps its people. Every one owed store.owed_cap for 30 days: nobody goes.
	heads = towns.residents(TOWN).duplicate()
	for id: String in heads:
		towns.production.set_owed(id, int(_full["store"]["owed_cap"]))
	_year(towns, 30)
	_check(gone.is_empty() and heads.all(func(h: String) -> bool: return h in towns.residents(TOWN)),
		"918 amended (1): all %d owed their cap for 30 days, every one still there (gone %s)" % [heads.size(), gone])
	for id: String in heads:
		towns.production.set_owed(id, 0)
	var sick: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/townsfolk.json"))["sick"]
	_check(float(sick.get("hungry", 0)) == 1.0, "going without adds no sickness (sick.hungry %s)" % sick.get("hungry"))

	# Gone before 918 (a save with no why) and gone for wages: both home at the next turn, alone (918 amended (1)).
	# (Sought under trades no resident has, so "the town has one again" doesn't call them in first.)
	towns._seek(TOWN, "w0", "W0", "weaver", true)
	towns._seek(TOWN, "w1", "W1", "smith", true)
	towns._town(TOWN)["sought"]["w1"]["why"] = "wages"
	towns.production.set_owed("w1", 7)
	var again := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _full, towns.clock)
	again.place_sought = towns.place_sought
	_check("w0" not in again.residents(TOWN) and again.sought_entry("w0").get("why", "") == "", "a save with one gone before 918, no why")
	_now += World.WORLD_TICK_STEPS
	again.tick()
	_check("w0" in again.residents(TOWN) and again.sought_entry("w0").is_empty() and not bool(again.production.worker("w0")["away"]),
		"the next turn: he comes home by himself")
	_check("w1" in again.residents(TOWN) and again.sought_entry("w1").is_empty() and not bool(again.production.worker("w1")["away"])
		and int(again.production.worker("w1")["owed"]) == 7,
		"918 amended (1): a smith gone for unpaid wages, home at the next turn too, his debt still owed (%s, owed %d)" % [again.residents(TOWN), int(again.production.worker("w1")["owed"])])
	# The box's save (the coordinator's question, 11-14): every entry there was saved before "why", so one who left
	# for wages comes home too. Still owed, he stays (918 amended (1): nobody leaves for being owed).
	again.production.set_owed("w2", 5)
	again._seek(TOWN, "w2", "W2", "tanner", true)  # As a leaving was saved before 918: no why (a trade no resident has, as above).
	var old_save: Dictionary = JSON.parse_string(JSON.stringify(again.to_dict()))
	(old_save[TOWN]["sought"]["w2"] as Dictionary).erase("why")
	var boxlike := Towns.new(old_save, again.production, _full, again.clock)
	boxlike.place_sought = towns.place_sought
	_check(not boxlike.sought_entry("w2").has("why") and "w2" not in boxlike.residents(TOWN), "a save from before 918: gone for wages, no why")
	_now += World.WORLD_TICK_STEPS
	boxlike.tick()
	_check("w2" in boxlike.residents(TOWN) and boxlike.sought_entry("w2").is_empty(), "the next turn: home with the rest, whatever he left for")
	boxlike._town(TOWN).erase("wandered_at")
	boxlike._wander_turn(TOWN)
	_now += int(float(_full["sought"]["leave_days"]) * DayNight.day_steps) + 1
	boxlike._wander_turn(TOWN)
	_check("w2" in boxlike.residents(TOWN) and boxlike.sought_entry("w2").is_empty(),
		"still owed, leave_days later he is still home (918 amended (1)) (%s)" % [boxlike.sought_entry("w2")])


func _test_settle() -> void:
	print("
== a fallen town settles before it rises ==")
	var rule: Dictionary = _full["decline"]
	var calm := int(rule["rise_after_days"])
	var towns := _towns(1, false, _full)
	towns._town(TOWN)["stage"] = "hamlet"
	for day in int(rule["strain_days"]):
		towns._strain_turn(TOWN, rule)
	_check(towns.stage(TOWN) == "settlement" and towns.strain(TOWN).get("settling") == {"days": 0, "of": calm},
		"fallen: settling, 0 of %d calm days (%s)" % [calm, towns.strain(TOWN)])
	for i in 4:
		towns.production.add_worker("s%d" % i, "S%d" % i, ["hauler"], TOWN, "test")
		towns._town(TOWN)["residents"].append("s%d" % i)
	var store := towns.production.stockpile
	store.deposit(TOWN, "wood", 20, "test")
	store.deposit(TOWN, "food", 50, "test")
	for day in 3:
		towns._strain_turn(TOWN, rule)
		towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "settlement" and towns.strain(TOWN)["settling"]["days"] == 3, "the hamlet's needs met, 3 calm days: still a settlement")
	for id: String in ["s0", "s1", "s2"]:
		towns.production._workers[id]["fed"] = "hungry"
	var food := store.count(TOWN, "food")
	store.take(TOWN, "food", food, "test")
	towns._strain_turn(TOWN, rule)
	_check(towns.strain(TOWN)["settling"]["days"] == 4 and towns.hungry_now(TOWN) == 3,
		"918: a hungry day is no strain, the calm days go on (%s)" % [towns.strain(TOWN)])
	for id: String in ["s0", "s1", "s2"]:
		towns.production._workers[id]["fed"] = ""
	store.deposit(TOWN, "food", food, "test")
	for day in calm - 5:
		towns._strain_turn(TOWN, rule)
		towns._stage_turn(TOWN)
	var again := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _full, func() -> int: return _now)
	_check(towns.stage(TOWN) == "settlement" and again.strain(TOWN).get("settling") == {"days": calm - 1, "of": calm},
		"%d calm days: still settling, and saved (%s)" % [calm - 1, again.strain(TOWN)])
	towns._strain_turn(TOWN, rule)
	towns._stage_turn(TOWN)
	_check(towns.stage(TOWN) == "hamlet" and not towns.strain(TOWN).has("settling"), "the %dth: a hamlet again, settled (%s)" % [calm, towns.stage(TOWN)])


func _test_decline() -> void:
	print("
== towns fall as well as rise ==")
	var rule: Dictionary = _full["decline"]
	var towns := _towns(1, false, _full)
	towns._town(TOWN)["stage"] = "hamlet"
	var fell: Array = []
	towns.stage_changed.connect(func(town: String) -> void: fell.append(town))
	var days := int(rule["strain_days"])
	for day in days - 1:
		towns._strain_turn(TOWN, rule)
	_check(towns.stage(TOWN) == "hamlet" and towns.strain(TOWN)["days"] == days - 1 and towns.strain(TOWN)["why"].begins_with("too few people"),
		"no people: %d days of strain, still a hamlet (%s)" % [days - 1, towns.strain(TOWN)])
	towns._strain_turn(TOWN, rule)
	_check(towns.stage(TOWN) == "settlement" and fell == [TOWN] and towns.strain(TOWN)["days"] == 0,
		"the %dth day: back to a settlement (%s)" % [days, towns.stage(TOWN)])
	towns._strain_turn(TOWN, rule)
	_check(towns.stage(TOWN) == "settlement" and towns.strain(TOWN)["days"] == 0, "a settlement never falls further")
	towns._town(TOWN)["stage"] = "hamlet"
	for i in 4:
		towns.production.add_worker("h%d" % i, "H%d" % i, ["hauler"], TOWN, "test")
		towns._town(TOWN)["residents"].append("h%d" % i)
	towns._town(TOWN)["strain"] = 2
	towns._strain_turn(TOWN, rule)
	_check(towns.strain(TOWN)["days"] == 1, "a day with nothing short: a day off")
	towns._take(TOWN, "h3", "goblins", "")
	_check(towns.strain(TOWN)["days"] == 1 + int(rule["captive_strain"]), "a captive: %d days more" % rule["captive_strain"])
	# Hunger: three of the four hungry; food in the store, a purse's problem.
	towns.note_rescue(TOWN, "h4", "H4", "hauler")
	for id: String in ["h0", "h1", "h2"]:
		towns.production._workers[id]["fed"] = "hungry"
	var larder := towns.production.stockpile
	larder.take(TOWN, "food", larder.count(TOWN, "food"), "test")
	larder.deposit(TOWN, "food", 3, "test")
	towns._town(TOWN)["strain"] = 0
	towns._strain_turn(TOWN, rule)
	_check(towns.strain(TOWN)["days"] == 0, "hungry with food in the store: no strain (%s)" % [towns.strain(TOWN)])
	larder.take(TOWN, "food", 1, "test")
	towns._strain_turn(TOWN, rule)
	_check(towns.strain(TOWN)["days"] == 0 and towns.hungry_now(TOWN) == 3, "918: the hungry more than the store's food: still no strain (%s)" % [towns.strain(TOWN)])
	towns.production.set_owed("h4", 5)
	for id: String in ["h0", "h1", "h2"]:
		towns.production._workers[id]["fed"] = ""
	towns._strain_turn(TOWN, rule)
	_check(towns.strain(TOWN)["days"] == 0, "fed again: a day off; an unpaid resident is no strain")
	# Upkeep: the field near, the inn far; wood for one of them.
	var far := {"field": 2.0, "inn": 30.0}
	var told: Array = []
	towns.placed = func(_town: String, kind: String) -> Dictionary: return {"zone": "fm", "cells": [Vector2i(1, 1), Vector2i(2, 1)], "distance": far.get(kind, 0.0)}
	towns.ruined.connect(func(town: String, kind: String, zone: String, cells: Array[Vector2i]) -> void: told.append([town, kind, zone, cells.size()]))
	towns._town(TOWN)["buildings"]["inn"] = {"kind": "inn", "level": 2, "state": Towns.STANDING, "since": 0, "job": 0}
	towns.note_rescue(TOWN, "f1", "Tam", "farmer")  # The field's trade at home.
	var store := towns.production.stockpile
	store.take(TOWN, "wood", store.count(TOWN, "wood"), "test")
	store.deposit(TOWN, "wood", int(rule["upkeep"]["cost"]["wood"]), "test")
	var every := int(rule["upkeep"]["every"])
	var round := int(rule["upkeep"]["cost"]["wood"]) * 3
	_check(towns.upkeep_due(TOWN) == {"wood": round}, "a round of upkeep: the field 1 and the inn 2 levels (%s)" % [towns.upkeep_due(TOWN)])
	store.deposit(TOWN, "wood", round + 3, "test")  # With the 1 there: a round and 4.
	_check(towns.production._keeps(TOWN, {"recipe": "forge", "cost": {"wood": 4}}) and not towns.production._keeps(TOWN, {"recipe": "forge", "cost": {"wood": 5}})
		and towns.production._keeps(TOWN, {"recipe": Towns.REPAIR + "inn", "cost": {"wood": 99}}),
		"a new build keeps a round of upkeep in the store; a repair may use it")
	store.take(TOWN, "wood", round + 3, "test")
	towns._upkeep_turn(TOWN, rule, 0)
	_check(not towns.building(TOWN, "inn").has("owed") and store.count(TOWN, "wood") == 1, "first seen: nothing paid yet, nothing owed")
	towns._upkeep_turn(TOWN, rule, every)
	_check(not towns.building(TOWN, "field").has("owed") and towns.building(TOWN, "inn").get("owed") == every and store.count(TOWN, "wood") == 0,
		"wood for one: the field (nearest) kept, the inn (the edge) owing")
	var unkept := int(rule["unkept_days"])
	for day in range(every, every + unkept + 1):
		towns._neglect_turn(TOWN, rule, day)
	_check(towns.building(TOWN, "inn")["state"] == Towns.DISREPAIR and not towns._stands(TOWN, "inn") and towns.building(TOWN, "field")["state"] == Towns.STANDING,
		"%d days owing: the inn in disrepair, the field standing" % unkept)
	var season := Season.season_days
	var day := every + unkept
	towns._neglect_turn(TOWN, rule, day + season)
	_check(towns.building(TOWN, "inn")["level"] == 1 and towns.building(TOWN, "inn")["state"] == Towns.DISREPAIR, "a season on: down a level")
	towns._neglect_turn(TOWN, rule, day + 2 * season)
	_check(towns.building(TOWN, "inn")["state"] == Towns.RUIN and not towns.walls_up(TOWN, "inn"), "another: a ruin, its walls down (walked over)")
	var again := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _full, func() -> int: return _now)
	_check(again.building(TOWN, "inn")["state"] == Towns.RUIN and again.building(TOWN, "inn").has("ruin") and again.strain(TOWN)["days"] == towns.strain(TOWN)["days"],
		"the ruin and the strain saved")
	towns._neglect_turn(TOWN, rule, day + 3 * season)
	_check(towns.building(TOWN, "inn").is_empty() and told == [[TOWN, "inn", "fm", 2]] and towns.buildings_of(TOWN).get("inn", {}).get("state") == "gone" and towns.buildings_of(TOWN)["inn"]["walls"] == false,
		"a season a ruin: gone, its cells given back (%s)" % [told])
	var world_map := WorldMap.new()
	world_map.areas["fm"] = {"places": {}, "buildings": [{"use": "inn", "town": "store"}]}
	towns.seed_from(world_map)
	_check(towns.building(TOWN, "inn").is_empty(), "gone: the map's inn not seeded again")
	# A fresh town given the map's buildings starts at a hamlet, not tents.
	var fresh := _towns(1, false, _full)
	fresh._town(TOWN)["buildings"].clear()
	var mapped := WorldMap.new()
	mapped.areas["fm"] = {"places": {}, "buildings": [{"use": "inn", "town": "store"}, {"use": "temple", "town": "store"}]}
	fresh.seed_from(mapped)
	_check(fresh.stage(TOWN) == "hamlet", "a town seeded with the map's inn and temple: a hamlet from the start (%s)" % fresh.stage(TOWN))
	fresh._stage_turn(TOWN)
	_check(fresh.stage(TOWN) == "hamlet", "and never back to a settlement by _stage_turn")
	var saved_stage := _towns(1, false, _full)
	saved_stage._town(TOWN)["stage"] = "village"
	saved_stage.seed_from(mapped)
	_check(saved_stage.stage(TOWN) == "village", "a saved stage kept")


## A ruin's ground through the real Clearing (649 amended): the town's ruin
## gone, Towns.ruined handed to Clearing.unbuild as Main does: its cells
## stumps from that day, grown back over seasons to kept trunks; the kind
## built again, Towns.reclaimed to Clearing.build: built over, never growing.
func _test_ruin_regrows() -> void:
	print("
== a ruin's ground back to the forest, and built again ==")
	var size := Vector2i(24, 14)
	var colour := func(meaning: String) -> Color: return Color(str(Level.LEGEND[meaning]))
	var image := Image.create_empty(size.x * 2 + 1, size.y * 2 + 1, false, Image.FORMAT_RGBA8)
	image.fill(colour.call("grass"))
	image.set_pixel(2, 2, colour.call("start"))
	const ZONE := "fm_ruin"
	Level.register(ZONE, image, null, {"name": "Ruin Farm", "outdoor": true})
	var day := [0]
	var clearing := Clearing.new()
	clearing.clock = func() -> int: return day[0]
	var rule: Dictionary = _full["decline"]
	var towns := _towns(1, false, _full)
	var cells: Array[Vector2i] = [Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 6)]
	towns.placed = func(_town: String, _kind: String) -> Dictionary: return {"zone": ZONE, "cells": cells, "distance": 5.0}
	# As Main._on_town_ruined and _on_town_reclaimed do.
	towns.ruined.connect(func(_town: String, _kind: String, zone: String, given: Array[Vector2i]) -> void: clearing.unbuild(zone, given, day[0]))
	towns.reclaimed.connect(func(_town: String, _kind: String, zone: String, taken: Array[Vector2i]) -> void: clearing.build(zone, taken))
	towns._town(TOWN)["buildings"]["inn"] = {"kind": "inn", "level": 0, "state": Towns.RUIN, "since": 0, "job": 0, "ruin": 0}
	day[0] = Season.season_days
	towns._neglect_turn(TOWN, rule, day[0])
	_check(towns.building(TOWN, "inn").is_empty() and cells.all(func(cell: Vector2i) -> bool: return clearing.felled.get(ZONE, {}).has(cell) and int(clearing.felled[ZONE][cell][0]) == 0),
		"the ruin gone: its cells stumps in the real Clearing")
	for season in range(2, 14):
		day[0] = Season.season_days * season
		clearing.daily(day[0])
	_check(cells.all(func(cell: Vector2i) -> bool: return clearing._kept(ZONE, cell)), "seasons on: the forest has it, kept trunks")
	towns._town(TOWN)["xp"] = 1000
	_check(towns.unlock(TOWN, "inn") and cells.all(func(cell: Vector2i) -> bool: return clearing.built_over.get(ZONE, {}).has(cell) and not clearing._kept(ZONE, cell)),
		"the inn built again: its ground cleared and built over")
	Level.unregister(ZONE)


## Visitors (711): one a day at most, never a resident, a pedlar's spare raws
## bought and wares sold (none a trade of the town makes), a pilgrim only
## with a temple, gone when their days are up, kept in the save.
func _test_trader() -> void:
	print("\n== the market's trader: every 4 days, buys the spare, sells what's short (770) ==")
	var towns := _towns(1, true)
	towns.note_rescue(TOWN, "s1", "Bran", "smith")
	var work := towns.production
	var rules := _rules.duplicate(true)
	rules["visitors"]["chance"] = 0.0  # Only the scheduled trader.
	towns.rules = rules
	var economy := Economy.new({}, work.stockpile, work, func() -> int: return _now, rules)
	towns.visitor_arrives = economy.visitor_arrives
	var stock := work.stockpile
	var gold := stock.count(TOWN, "gold")
	if gold > 30:
		stock.take(TOWN, "gold", gold - 30, "test")
	elif gold < 30:
		stock.deposit(TOWN, "gold", 30 - gold, "test")
	stock.deposit(TOWN, "hide", work.comfort(TOWN, "hide") + 6, "test")
	stock.deposit(TOWN, "leather", work.comfort(TOWN, "leather") + 2, "test")
	stock.deposit(TOWN, "herbs", 9, "test")
	var ore := stock.count(TOWN, "ore")
	_now = 2 * DAY
	towns._visitors_turn(TOWN)
	var here := towns.visitors(TOWN)
	_check(here.size() == 1 and str(here[0]["kind"]) == "trader", "the trader comes on his day, with no chance drawn (%s)" % [here])
	_check(stock.count(TOWN, "hide") == work.comfort(TOWN, "hide") and stock.count(TOWN, "leather") == work.comfort(TOWN, "leather"),
		"the spare hides and leather bought, down to comfort")
	_check(stock.count(TOWN, "herbs") == 9, "never the herbs (maker-only)")
	var said := str(towns.log_of(TOWN)[-1]["what"]) if not towns.log_of(TOWN).is_empty() else ""
	_check(said.contains("; the town sells ") and said.contains(" hides") and said.contains(" and buys ") and not said.ends_with("."),
		"voice's line, the town's side (%s)" % said)
	_check(stock.count(TOWN, "ore") > ore and stock.count(TOWN, "gold") >= int(rules["gold_floor"]),
		"ore sold to the short store, the treasury kept over its floor (%d ore, %d gold)" % [stock.count(TOWN, "ore"), stock.count(TOWN, "gold")])
	_now += DAY / 2
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).size() == 1, "one at a time")
	_now = 4 * DAY
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).is_empty(), "gone on after his day; not back before 4")
	var saved := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), work, rules, towns.clock)
	_check(int(saved._town(TOWN)["visitor_due"]["trader"]) == 2, "his day kept in the save")
	stock.deposit(TOWN, "hide", 40, "test")
	var most := int(rules["visitors"]["kinds"]["trader"]["town_gold_most"])
	stock.deposit(TOWN, "gold", most - 2 - economy.town_gold(TOWN), "test")
	_now = 6 * DAY
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).size() == 1 and economy.town_gold(TOWN) <= most,
		"back on day 6; the town's gold never bought past town_gold_most (%d)" % economy.town_gold(TOWN))
	# Never what the town eats (770 amended, the 56-day soak), and nothing taken for nothing (the 28-day soak).
	var trader_rule: Dictionary = rules["visitors"]["kinds"]["trader"]
	stock.take(TOWN, "gold", stock.count(TOWN, "gold") - 30, "test")
	stock.take(TOWN, "hide", stock.count(TOWN, "hide") - work.comfort(TOWN, "hide"), "test")
	stock.deposit(TOWN, "hide", 6, "test")
	stock.deposit(TOWN, "food", work.comfort(TOWN, "food") + 60 - stock.count(TOWN, "food"), "test")
	stock.deposit(TOWN, "meat", work.comfort(TOWN, "meat") + 30 - stock.count(TOWN, "meat"), "test")
	var food := stock.count(TOWN, "food")
	var meat := stock.count(TOWN, "meat")
	_now = 10 * DAY
	towns._visitors_turn(TOWN)
	_check("food" in trader_rule["never_buys"] and stock.count(TOWN, "food") == food and stock.count(TOWN, "meat") == meat
		and stock.count(TOWN, "hide") == work.comfort(TOWN, "hide"),
		"never the town's food or meat, however much it has; the spare hides bought (%d food, %d meat, %d hides)" % [stock.count(TOWN, "food"), meat, stock.count(TOWN, "hide")])
	stock.deposit(TOWN, "hide", 6, "test")
	economy._bought[str(trader_rule["market"])] = {"hide": 100000.0, "leather": 100000.0}
	var hides := stock.count(TOWN, "hide")
	_now = 14 * DAY
	towns._visitors_turn(TOWN)
	_check(stock.count(TOWN, "hide") == hides, "a market with its fill takes nothing for nothing (%d hides)" % stock.count(TOWN, "hide"))
	# 770 amended (2): the cap reads the residents' purses too. The treasury
	# 20 over its floor, the rest of town_gold_most in a purse, the market
	# wanting hides again: he buys none, and still sells the short store ore.
	economy._bought.erase(str(trader_rule["market"]))
	var ids := work.worker_ids(TOWN)
	_check(not ids.is_empty(), "a resident to hold the purse")
	if ids.is_empty():
		return
	stock.take(TOWN, "gold", stock.count(TOWN, "gold") - int(rules["gold_floor"]) - 20, "test")
	work.pay(ids[0], most - economy.town_gold(TOWN), "test")
	stock.deposit(TOWN, "hide", 6, "test")
	var capped_hides := stock.count(TOWN, "hide")
	var at_cap := economy.town_gold(TOWN)
	stock.take(TOWN, "ore", stock.count(TOWN, "ore"), "test")
	_now = 18 * DAY
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).size() == 1 and at_cap == most and stock.count(TOWN, "hide") == capped_hides,
		"the gold in a purse, the town at town_gold_most (%d): he buys none of its %d hides" % [at_cap, capped_hides])
	_check(stock.count(TOWN, "ore") > 0, "and still sells it ore (%d)" % stock.count(TOWN, "ore"))


func _test_visitors() -> void:
	print("
== visitors come and go, the town never growing ==")
	var towns := _towns(1, true)
	towns.note_rescue(TOWN, "s1", "Bran", "smith")
	var work := towns.production
	var rules := _rules.duplicate(true)
	rules["visitors"]["chance"] = 1.0
	rules["visitors"]["kinds"] = {"pedlar": rules["visitors"]["kinds"]["pedlar"]}
	towns.rules = rules
	var economy := Economy.new({}, work.stockpile, work, func() -> int: return _now, rules)
	economy.building_stands = func(town: String, kind: String) -> bool: return str(towns.building(town, kind).get("state", "")) == Towns.STANDING
	towns.visitor_arrives = economy.visitor_arrives
	towns.visitor_sale = economy.visitor_sale
	var seen := {"came": 0, "left": 0}
	towns.visitor_came.connect(func(_town: String, _id: String) -> void: seen["came"] += 1)
	towns.visitor_left.connect(func(_town: String, _id: String) -> void: seen["left"] += 1)
	var folk := towns.residents(TOWN).size()
	work.stockpile.deposit(TOWN, "wood", work.comfort(TOWN, "wood") + 3, "test")
	work.stockpile.deposit(TOWN, "meat", work.comfort(TOWN, "meat") + 1, "test")  # Spare meat too (767 amended).
	var gold := work.stockpile.count(TOWN, "gold")
	_now = 2 * DAY
	towns._visitors_turn(TOWN)
	towns._visitors_turn(TOWN)
	var here := towns.visitors(TOWN)
	_check(here.size() == 1 and str(here[0]["kind"]) == "pedlar" and seen["came"] == 1, "a pedlar comes, one a day (%d)" % here.size())
	_check(towns.residents(TOWN).size() == folk and work.worker(str(here[0]["id"])).is_empty(), "not a resident, no worker")
	var stock: Dictionary = here[0]["stock"]
	_check(not stock.is_empty() and not stock.has("silver_ring"), "wares, none the smith makes (%s)" % [stock])
	_check(work.stockpile.count(TOWN, "wood") == work.comfort(TOWN, "wood") and work.stockpile.count(TOWN, "gold") > gold,
		"the spare wood bought into the treasury (%d gold)" % (work.stockpile.count(TOWN, "gold") - gold))
	_check(work.stockpile.count(TOWN, "meat") == work.comfort(TOWN, "meat"), "and the spare meat, up to his four (767 amended)")
	var item: String = stock.keys()[0]
	economy.add_gold("p1", 100, "test")
	gold = work.stockpile.count(TOWN, "gold")
	var sold := towns.visitor_sell(str(here[0]["id"]), "p1", item)
	_check(bool(sold["ok"]) and int(sold["gold"]) == economy.visitor_price(item) and economy.gold("p1") == 100 - int(sold["gold"]) and int(sold["gold"]) > 0, "a player buys %s for %d" % [item, int(sold["gold"])])
	_check(work.stockpile.count(TOWN, "gold") - gold == Economy.taxed(int(sold["gold"]), Economy.goods_class(item), rules)[0], "the town's tax on it")
	_check(int(towns.visitors(TOWN)[0]["stock"].get(item, 0)) == int(stock[item]) - 1, "one off the stock")
	_check(not bool(towns.visitor_sell(str(here[0]["id"]), "p2", item)["ok"]) and economy.gold("p2") == 0, "no gold, no sale")
	towns.set_visitor_news(TOWN, str(here[0]["id"]), [{"kind": "road", "text": "test"}])
	var again := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), work, rules, towns.clock)
	_check(again.visitors(TOWN) == JSON.parse_string(JSON.stringify(towns.visitors(TOWN))) and again.visitors(TOWN)[0]["news"].size() == 1, "kept in the save")
	_now = int(here[0]["leaves"])
	towns._visitors_turn(TOWN)
	_check(seen["left"] == 1 and towns.visitors(TOWN).size() <= 1 and towns.residents(TOWN).size() == folk, "gone on when their days are up")
	rules["visitors"]["days"] = [9, 9]
	for i in 5:
		_now += DAY
		towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).size() == 2, "never more than most (%d)" % towns.visitors(TOWN).size())
	print("
== a pilgrim only where a temple stands ==")
	towns = _towns(1, true)
	towns.rules = rules
	rules["visitors"]["kinds"] = {"pilgrim": _rules["visitors"]["kinds"]["pilgrim"]}
	economy = Economy.new({}, towns.production.stockpile, towns.production, func() -> int: return _now, rules)
	towns.visitor_arrives = economy.visitor_arrives
	_now = 2 * DAY
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).is_empty(), "no temple, no pilgrim")
	towns._town(TOWN)["buildings"]["temple"] = {"kind": "temple", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	_now += DAY
	towns._visitors_turn(TOWN)
	_check(towns.visitors(TOWN).size() == 1 and economy.alms(TOWN) > 0, "a pilgrim, an offering (%d)" % economy.alms(TOWN))


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


## Sheep and wool (decision 500): a farmed field has the town build a
## pasture, which brings a shepherd with a flock, sheared in spring and
## autumn, lambs each spring; wool in the store has it build a loom, which
## brings a weaver.
func _test_flock() -> void:
	print("
== sheep and wool ==")
	var rule: Dictionary = _rules["flock"]
	var towns := _towns()
	towns._town(TOWN)["xp"] = 1000
	_check(towns.choose(TOWN) == "pasture", "a farmed field: the town would build a pasture (%s)" % towns.choose(TOWN))
	_year(towns, 1)
	_check(towns.flock(TOWN).is_empty(), "no pasture: no shepherd")
	towns._town(TOWN)["buildings"]["pasture"] = {"kind": "pasture", "level": 1, "state": Towns.STANDING, "since": _now, "job": 0}
	_year(towns, int(rule["growth_days"]) - 1)
	_check(towns.flock(TOWN).is_empty(), "no shepherd before growth_days")
	_year(towns, 2)
	var shepherds := towns.residents(TOWN).filter(func(id: String) -> bool: return "shepherd" in towns.production.worker(id)["trades"])
	_check(shepherds.size() == 1 and int(towns.flock(TOWN)["count"]) == int(rule["start"]), "the pasture brings a shepherd and his flock of %d (%s)" % [int(rule["start"]), towns.flock(TOWN)])
	_year(towns, 1)
	var shorn := int(rule["start"]) * int(rule["wool"])
	_check(towns.production.stockpile.count(TOWN, "wool") == shorn, "sheared in spring, %d wool to the store" % shorn)
	_check(towns.choose(TOWN) == "loom", "wool in the store: the town would build a loom (%s)" % towns.choose(TOWN))
	towns._town(TOWN)["buildings"]["loom"] = {"kind": "loom", "level": 1, "state": Towns.STANDING, "since": _now, "job": 0}
	_year(towns, int(rule["weaver"]["growth_days"]) + 1)
	_check(towns.residents(TOWN).any(func(id: String) -> bool: return "weaver" in towns.production.worker(id)["trades"]), "the loom brings a weaver")
	_year(towns, 2)  # Day 12, summer.
	var shearings := func() -> int: return towns.log_of(TOWN).filter(func(line: Dictionary) -> bool: return str(line["what"]).begins_with("the flock is sheared")).size()
	_check(shearings.call() == 1 and towns.production.stockpile.count(TOWN, "cloth") > 0, "not sheared in summer; the weaver weaves the wool (%d cloth)" % towns.production.stockpile.count(TOWN, "cloth"))
	_year(towns, 8)  # Day 20, autumn.
	_check(shearings.call() == 2, "sheared again in autumn")
	_year(towns, 9)  # Day 29, spring again.
	var lambs := int(rule["start"]) * float(rule["lambs"]) * (1.0 - float(rule["start"]) / float(rule["per_level"]))
	_check(is_equal_approx(float(towns.flock(TOWN)["count"]), int(rule["start"]) + lambs), "lambs in spring: %.1f sheep" % float(towns.flock(TOWN)["count"]))
	var saved := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _rules, func() -> int: return _now)
	_check(is_equal_approx(float(saved.flock(TOWN)["count"]), float(towns.flock(TOWN)["count"])), "the flock saved and loaded")


## The meat chain (decision 590): a flock of butcher.from builds a
## butchery, which brings a butcher; the autumn cull drives the flock to
## butcher.keep of the pasture's room, live sheep into the store; the
## butcher makes each into meat and hide.
func _test_butcher() -> void:
	print("
== the herder, the butcher, the cook ==")
	var rule: Dictionary = _rules["butcher"]
	_check(int(rule["from"]) == 8 and float(rule["keep"]) == 0.5 and int(rule["meat"]) == 3 and int(rule["hide"]) == 1
		and int(_rules["value"]["sheep"]) == 5 and "sheep" in Stockpile.RESOURCES, "the rules are economy.json's (%s)" % [rule])
	var towns := _towns()
	towns._town(TOWN)["xp"] = 1000
	towns._town(TOWN)["buildings"]["pasture"] = {"kind": "pasture", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	towns.note_rescue(TOWN, "s1", "Wat", "shepherd")
	towns._town(TOWN)["flock"] = {"count": 7.0, "season": Season.name_at(_now), "sheared": false, "worked": 0, "at": _now}
	_check(towns.choose(TOWN) != "butchery", "a flock of 7: no butchery (%s)" % towns.choose(TOWN))
	towns._town(TOWN)["flock"]["count"] = 10.0
	_check(towns.choose(TOWN) == "butchery", "a flock of 10: the town would build a butchery (%s)" % towns.choose(TOWN))
	var flock: Dictionary = towns._town(TOWN)["flock"]
	towns._cull(TOWN, flock)
	_check(towns.production.stockpile.count(TOWN, "sheep") == 0 and float(flock["count"]) == 10.0, "no butcher: no cull")
	towns._town(TOWN)["xp"] = 0  # Nothing to spend on raising it while the butcher comes.
	towns._town(TOWN)["buildings"]["butchery"] = {"kind": "butchery", "level": 1, "state": Towns.STANDING, "since": _now, "job": 0}
	_year(towns, int(rule["growth_days"]) + 1)
	var butchers := towns.residents(TOWN).filter(func(id: String) -> bool: return "butcher" in towns.production.worker(id)["trades"])
	_check(butchers.size() == 1 and towns.production.manned(TOWN + ":butchery"), "the butchery brings a butcher, at his block (%s)" % [butchers])
	flock["count"] = 10.0
	towns._cull(TOWN, flock)
	_check(towns.production.stockpile.count(TOWN, "sheep") == 4 and float(flock["count"]) == 6.0,
		"the autumn cull: 10 down to 6 (half the pasture's 12), 4 sheep to the store (%d)" % towns.production.stockpile.count(TOWN, "sheep"))
	var meat := towns.production.stockpile.count(TOWN, "meat")
	var hide := towns.production.stockpile.count(TOWN, "hide")
	_year(towns, 1)
	_check(towns.production.stockpile.count(TOWN, "sheep") == 0 and towns.production.stockpile.count(TOWN, "meat") - meat == 12
		and towns.production.stockpile.count(TOWN, "hide") - hide == 4, "a day: the butcher dresses the 4, 12 meat and 4 hide (%d, %d)"
		% [towns.production.stockpile.count(TOWN, "meat") - meat, towns.production.stockpile.count(TOWN, "hide") - hide])
	var saved := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), towns.production, _rules, func() -> int: return _now)
	_check(saved.residents(TOWN).size() == towns.residents(TOWN).size() and int(saved._town(TOWN).get("butchers_came", 0)) == 1, "saved and loaded: his coming kept")


## Longer seasons (decision 533): a 14-day season's harvest is twice a
## 7-day one's, so the food a day stays the same.
func _test_season_scale() -> void:
	print("
== the season's length ==")
	_rain = 0.11
	_storm = false
	var short := _year(_towns())
	Season.season_days = 14
	var long := _year(_towns(), 56)
	Season.season_days = 7
	_check(absi(long - 2 * short) <= 4, "a 14-day year (56 days) brings in twice a 7-day one's food (%d, %d): the same a day" % [long, short])


## A maker's bench left with nobody of its trade (decision 552): a
## newcomer of it after maker_comes.growth_days, seated there; only one.
func _test_maker_comes() -> void:
	print("
== a carpenter's bench with nobody ==")
	var towns := _towns(1, false)
	towns.note_rescue(TOWN, "c1", "Pip", "carpenter")
	var shop := towns.production.workshop_of("c1")
	_check(not shop.is_empty(), "the carpenter is seated (%s)" % shop)
	var carpenters := func() -> Array:
		return towns.residents(TOWN).filter(func(id: String) -> bool: return "carpenter" in towns.production.worker(id)["trades"])
	_year(towns, 5)
	_check(carpenters.call().size() == 1, "none comes while he works")
	# Turned to other work (npc's acolyte): off his bench, another trade.
	towns.production.assign(shop, "")
	towns.production._workers["c1"]["trades"] = ["acolyte"]
	_year(towns, int(_rules["maker_comes"]["growth_days"]) - 1)
	_check(carpenters.call().is_empty(), "not before growth_days")
	_year(towns, 2)
	var came: Array = carpenters.call()
	_check(came.size() == 1 and towns.production.worker(came[0])["origin"] == "growth" and towns.production.workshop_of(came[0]) == shop,
		"then a carpenter comes, at his bench (%s)" % [came])
	_year(towns, 7)
	_check(carpenters.call().size() == 1, "and only one")
	# A newcomer's name is one the town doesn't have (552 amended).
	var names := ["Pip", "Wat", "Lise"]
	towns._town(TOWN)["dead_names"] = ["Wat"]
	_check(towns._free_name(TOWN, names, 0) == "Lise", "not a resident's name, nor a dead one's (%s)" % towns._free_name(TOWN, names, 0))
	_check(towns._free_name(TOWN, ["Pip"], 0) == "Pip", "every one taken: the first pick")



func _test_sought() -> void:
	print("
== the sought (613 amended): a trade's story (the shepherd's; the farmer walks in since WALKIN) ==")
	var towns := _towns(1, true)
	var laid := {}  # Place key -> {place, where}: what maps has laid.
	var asked := []
	towns.place_sought = func(town: String, trade: String, variant: Dictionary, id: String) -> Variant:
		asked.append([town, trade, variant, id])
		return laid.get(str(variant.get("place", "")), "")
	var trade := "shepherd"
	var keepers := func(of: Towns) -> Array:
		return of.residents(TOWN).filter(func(id: String) -> bool: return trade in of.production.worker(id)["trades"])
	var story: Dictionary = _rules["sought"]["trades"][trade]
	towns._seek(TOWN, "fm_shep", "Wat", trade)
	_year(towns, 1)
	var entries: Array = towns.sought(TOWN)
	_check(keepers.call(towns).is_empty() and entries.size() == 1 and str(entries[0]["trade"]) == trade and str(entries[0]["place"]) == "",
		"one sought, waiting while his place isn't laid (%s)" % [entries])
	var id := str(entries[0]["id"]) if not entries.is_empty() else ""
	var worker: Dictionary = towns.production.worker(id)
	_check(worker.get("origin") == "sought" and bool(worker.get("away")) and id not in towns.residents(TOWN),
		"a worker of the town, away, not a resident (%s)" % [worker])
	_check(not asked.is_empty() and asked[0][2] == story and asked[0][1] == trade, "maps asked with his story (%s)" % [asked.back() if not asked.is_empty() else []])
	var tries := asked.size()
	_year(towns, 1)
	_check(asked.size() - tries <= 2, "tried about once a day (%d)" % (asked.size() - tries))
	laid[str(story["place"])] = {"place": "wilds/%s" % story["place"], "where": "wilds"}
	_year(towns, 2)
	var entry: Dictionary = towns.sought_entry(id)
	_check(entry.get("place") == "wilds/%s" % story["place"] and entry.get("where") == "wilds" and entry.get("holder") == ""
		and entry.get("story") == str(story["story"]) and entry.get("town") == TOWN, "then at his place, lost, his story's (%s)" % [entry])
	_check(towns.sought(TOWN).size() == 1 and keepers.call(towns).is_empty(), "only one sought, and still none home")
	_check(towns.free_sought(id, "p1") and not towns.free_sought(id, "p2") and towns.sought_entry(id)["freed_by"] == "p1", "freed by p1, once")
	_check(towns.sought_lost(id) and towns.sought_entry(id)["place"] == "" and towns.sought_entry(id)["freed_by"] == "", "lost on the way: unplaced again")
	towns.camps = func() -> Array: return [{"id": "wilds/camp_1", "area": "wilds", "cell": Vector2i.ZERO, "faction": "goblins"}]
	towns.home_of = func(_camp: String) -> String: return TOWN
	_year(towns, int(_rules["sought"]["restock_days"]) - 1)
	_check(towns.sought_entry(id)["place"] == "", "not placed again before restock_days")
	_year(towns, 2)
	entry = towns.sought_entry(id)
	_check(entry["place"] == "wilds/camp_1" and entry["holder"] == "goblins" and entry["story"] == str(story["alt"]["story"]) and towns.captive_held(id, "wilds/camp_1"),
		"a second time out: his story's other variant, held at the goblins' camp (%s)" % [entry])
	# Saved and loaded.
	var again := Towns.new(towns.to_dict(), towns.production, _rules, towns.clock)
	_check(again.sought_entry(id).get("story") == str(story["alt"]["story"]) and int(again.sought_entry(id).get("tries", 0)) == 2, "saved and loaded")
	var xp := towns.xp(TOWN)
	towns.camp_taken("wilds/camp_1", "goblins", Factions.NOBODY)
	_check(keepers.call(towns) == [id] and not bool(towns.production.worker(id)["away"]) and towns.sought(TOWN).is_empty() and towns.xp(TOWN) > xp
		and towns.captives(TOWN).is_empty(), "the camp falls: home, a resident, rescue experience (%s)" % [keepers.call(towns)])

	print("
== wandering off, low too long ==")
	var gone := []
	towns.wandered.connect(func(town: String, who: String) -> void: gone.append([town, who]))
	towns.production.set_owed(id, 5)
	towns.note_rescue(TOWN, "h1", "Wat", "hunter")
	towns.production.set_owed("h1", 5)
	towns.production.set_owed("f1", 5)
	var leave := int(_rules["sought"]["leave_days"])
	_year(towns, leave + 2)
	_check(gone.is_empty() and id in towns.residents(TOWN),
		"918 amended (1): owed past leave_days, he stays and works (a town that can't pay keeps its people) (%s)" % [gone])
	# An idle bench still sends him off: work queued at his shop and none of it going. The job's recipe is no
	# catalog's, so the turns are driven by hand (_sought_turn, which wanders and places), production never ticked
	# while it stands.
	var shop := towns.production.workshop_of(id)
	if shop.is_empty():
		shop = "fold_test"
		towns.production.add_workshop(shop, trade, TOWN)
		towns.production.assign(shop, id)
	var idle := towns.production._new_job("make", "idle_test", towns.production.workshop(shop))
	var wander := func(days: float) -> void:
		towns._sought_turn(TOWN)
		_now += int(days * DAY) + 1
		towns._sought_turn(TOWN)
	towns._town(TOWN).erase("wandered_at")
	wander.call(leave)
	entry = towns.sought_entry(id)
	_check(gone == [[TOWN, id]] and id not in towns.residents(TOWN) and bool(entry.get("wandered")) and bool(towns.production.worker(id)["away"])
		and towns.sought(TOWN).filter(func(each: Dictionary) -> bool: return each["trade"] == trade).size() == 1,
		"idle at his bench too long: he wanders off, the same worker, sought again (%s %s)" % [entry, gone])
	_check(entry.get("door") == shop, "the note on the door of the shop they kept (%s, %s)" % [entry.get("door"), shop])
	_check(entry.get("why") == "bench", "918: why he went is kept, an idle bench, never wages (%s)" % entry.get("why"))
	_check(towns.sought(TOWN).all(func(each: Dictionary) -> bool: return each["door"] == "" or bool(each["wandered"])), "one who never came has no door")
	_check("h1" in towns.residents(TOWN), "a hunter (no story of his trade) stays")
	_check("f1" in towns.residents(TOWN) and towns.sought_entry("f1").is_empty(), "the farmer (never sought, WALKIN) stays, owed or not")
	_check(entry.get("place") == "wilds/%s" % story["place"] or entry.get("place") == "wilds/camp_1", "back to a place of his story (%s)" % entry.get("place"))
	_check(towns.free_sought(id, "p1") and towns.sought_home(id) and id in towns.residents(TOWN), "found again and home")
	# Low again at once: not within wander_every_days of the last (613 amended, tuned). Back at his bench, its work still
	# queued and none going.
	if towns.production.workshop_of(id) != shop:
		towns.production.assign(shop, id)
	var every := int(_rules["sought"]["wander_every_days"])
	gone.clear()
	towns._town(TOWN)["low"] = {id: _now - (leave + 1) * DAY}  # Low past leave_days already.
	towns._town(TOWN)["wandered_at"] = _now
	_now += (every - 1) * DAY
	towns._wander_turn(TOWN)
	_check(gone.is_empty(), "low past leave_days, but one went %d days ago: stays (%s)" % [every - 1, gone])
	_now += 2 * DAY
	towns._wander_turn(TOWN)
	_check(gone.size() == 1, "past wander_every_days: goes (%s)" % [gone])
	towns.production._jobs.erase(idle)

	print("
== the sought answered by another ==")
	towns = _towns(1, true)
	towns.place_sought = func(_t: String, _tr: String, _v: Dictionary, _i: String) -> String: return "wilds/x"
	towns._seek(TOWN, "fm_shep2", "Wat", trade)
	_year(towns, 1)
	towns.note_rescue(TOWN, "s9", "Ada", trade)
	_year(towns, 1)
	_check(towns.sought(TOWN).is_empty() and towns.production.worker("fm_shep2").is_empty() and keepers.call(towns) == ["s9"], "a shepherd came another way: the word called off, the sought gone")

	print("
== the smith under the castle, held by the goblins ==")
	towns = _towns(1, false)
	towns.place_sought = func(_t: String, _tr: String, variant: Dictionary, _i: String) -> Dictionary:
		return {"place": "castle/%s" % variant["place"], "where": variant["where"]}
	towns._seek(TOWN, "s1", "Bram", "smith")
	_year(towns, 1)
	entry = towns.sought_entry("s1")
	_check(entry.get("place") == "castle/dwarven_forge" and entry.get("holder") == "goblins" and entry.get("story") == "sought.smith",
		"at the great dwarven forge, held by the goblins (%s)" % [entry])
	_check(towns._story("medicine_man").is_empty(), "no story for the medicine man yet: he walks in")


## WALKIN (Jeff 11-13: "first farmer doesnt need a rescue at all, just farmhands or further
## farmers as the town grows"): a town's own farmer is never sought. No field standing and no
## farmer: one walks in at once and the town plans its field for him; a standing field with no
## farmer (his death): the next walks in after growth_days. Never sought, even where the rules
## give the farmer a story; a world saved with word out for him lets him come in at once, led or
## not, with no hold on him left. Then the sought's words and food first, as before.
func _test_sought_first() -> void:
	print("
== the town's own farmer walks in (WALKIN) ==")
	var farmers := func(of: Towns) -> Array:
		return of.residents(TOWN).filter(func(id: String) -> bool: return "farmer" in of.production.worker(id)["trades"])
	# The rules as an old save's level had them: the farmer with a story, the place laid.
	var storied := _rules.duplicate(true)
	storied["sought"]["trades"]["farmer"] = {"place": "old_farmstead", "where": "wilds", "holder": "", "story": "sought.farmer"}
	var place_of := func(_town: String, _trade: String, variant: Dictionary, _id: String) -> Variant:
		return {"place": "wilds/%s" % variant.get("place", ""), "where": "wilds", "named": "the old farmstead"} if str(variant.get("place", "")) == "old_farmstead" else ""
	_check(not _rules["sought"]["trades"].has("farmer") and not _rules["crop"].has("sought_first"), "economy.json: no farmer in sought.trades, no crop.sought_first")
	_check(bool(_rules["crop"].get("walks_in", true)), "economy.json never sets crop.walks_in false (a test world's switch only)")
	for rules: Dictionary in [_rules, storied]:
		var towns := _towns(1, false, rules)
		towns._town(TOWN)["buildings"].erase("field")
		towns.place_sought = place_of
		_year(towns, 1)
		var came: Array = farmers.call(towns)
		_check(came.size() == 1 and towns.sought(TOWN).is_empty() and not bool(towns.production.worker(str(came[0]))["away"]),
			"no field, no farmer: one walks in on day one, nothing sought (%s; a story in the rules: %s)" % [came, rules == storied])
		_check(towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return str(line["what"]).ends_with("the farmer comes to work the field"))
			and not towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return str(line["what"]).contains("word goes out")), "the town's log: he comes; no word goes out")
		# Planned the turn he came (free since the ruling), so by now it is ordered or built: choose has passed it.
		var field_now := towns.building(TOWN, "field")
		_check(towns.xp(TOWN) == 0 and towns.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the town sets about building a field")
			and (int(field_now.get("job", 0)) != 0 or field_now.get("state") == Towns.STANDING),
			"the town plans its field for him, with no experience (%s)" % [field_now])
		_year(towns, 2)
		_check(farmers.call(towns) == came, "and only the one")
	# A standing field whose farmer died: the next after growth_days, walking in.
	var widow := _towns(1, false, storied)
	widow.place_sought = place_of
	var grow := int(_rules["crop"]["growth_days"])
	_year(widow, grow - 1)
	_check(farmers.call(widow).is_empty() and widow.sought(TOWN).is_empty(), "a field standing, no farmer: none before growth_days, nothing sought")
	_year(widow, 2)
	_check(farmers.call(widow).size() == 1 and widow.sought(TOWN).is_empty(), "then one walks in (%s)" % [farmers.call(widow)])

	# A world saved with word out for its farmer (the first rescue, 613 amended (3)): placed at the
	# farmstead and held at a camp, or being led home. Loaded, he comes in at the town's next turn.
	for led: bool in [false, true]:
		var old := _towns(1, false, storied)
		old._town(TOWN)["buildings"].erase("field")
		old._seek(TOWN, "fm_old", "Edda", "farmer")
		var entry: Dictionary = old._town(TOWN)["sought"]["fm_old"]
		entry.merge({"place": "wilds/camp_1", "where": "camp", "named": "", "story": "sought.farmer.camp", "holder": "goblins",
			"freed_by": "p1" if led else ""}, true)
		old._town(TOWN)["captives"].append({"id": "fm_old", "name": "Edda", "trade": "farmer", "origin": "sought:wilds/camp_1", "purse": 0,
			"taken_at": 0, "by": "goblins", "held_by": "wilds/camp_1"})
		var loaded := Towns.new(old.to_dict(), old.production, _rules, old.clock)
		_check(loaded.sought(TOWN).size() == 1 and loaded.captives(TOWN).size() == 1, "(loaded mid-seek: the word and the hold as saved, led %s)" % led)
		loaded._sought_turn(TOWN)
		_check(loaded.sought(TOWN).is_empty() and loaded.captives(TOWN).is_empty() and "fm_old" in loaded.residents(TOWN)
			and not bool(loaded.production.worker("fm_old")["away"]), "led %s: he comes in at once, no word or hold left (%s)" % [led, loaded.sought(TOWN)])
		_check(loaded.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == Towns.OWN_WAY % ["Edda", "farmer", TOWN]), "the log: he finds the way alone")
		loaded.tick()
		_check(farmers.call(loaded) == ["fm_old"] and loaded.sought(TOWN).is_empty(), "and no second farmer walks in beside him (%s)" % [farmers.call(loaded)])

	# The sought's words, as before (voice's joining table, lore's names).
	_check(Towns.sought_where({"place": "forest/camp_1", "where": "camp", "named": "x"}) == "held at a camp" and Towns.sought_where({"place": "", "where": "", "named": ""}) == "somewhere out there"
		and Towns.sought_where({"place": "wilds/x", "where": "wilds", "named": ""}) == "in the wilds", "a camp, unplaced and unnamed keep where_words")
	var said := func(named: String, where: String, holder: String, secret: bool) -> String:
		return Towns.sought_where({"place": "x/y", "where": where, "named": named, "holder": holder, "secret": secret})
	_check(said.call("the path to the hunters' camps", "forest", "", false) == "on the path to the hunters' camps" and said.call("the thick of the forest", "forest", "", false) == "in the thick of the forest"
		and said.call("the far bank", "wilds", "", false) == "at the far bank" and said.call("a hill cave", "hills", "", false) == "at a hill cave",
		"joined by sought.joins: on the path, in the thick, at the rest (%s, %s)" % [said.call("the path to the hunters' camps", "forest", "", false), said.call("the thick of the forest", "forest", "", false)])
	_check(said.call("the great dwarven forge", "castle_dungeon", "goblins", false) == "under the castle" and said.call("a place", "forest", "", true) == "in the forest",
		"held or secret: never the place's name")
	var smith: Dictionary = _rules["sought"]["trades"]["smith"]
	_check(bool(smith.get("secret", false)) and "taken below the castle" in str(Offers.sought_words("smith").get("town", "")),
		"the smith's row is lore's secret; his town line is his agreed one (%s)" % Offers.sought_words("smith").get("town", ""))

	# Food first: the field ahead of a woodshed wanted earlier, while no field stands; once it
	# stands, the woodshed takes its turn.
	var first := _towns(1, false)
	first._town(TOWN)["buildings"].erase("field")
	first.note_rescue(TOWN, "w1", "Hazel", "woodcutter")
	first.note_rescue(TOWN, "f1", "Edda", "farmer")
	first._town(TOWN)["spent"] = first.xp_earned(TOWN) - 10  # 10 to spend: one build.
	_check(first.xp(TOWN) == 10 and first.choose(TOWN) == "field", "food first: the farmer's field before Hazel's woodshed, wanted earlier (%s)" % first.choose(TOWN))
	first._town(TOWN)["buildings"]["field"] = {"kind": "field", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	_check(first.choose(TOWN) == "woodshed", "a field standing: the woodshed's turn (%s)" % first.choose(TOWN))

	# 613 amended (6), the first field before all (read from the code, not seen in play): an inn
	# being worked and a woodshed queued before the farmer came home; the field is ordered the
	# same turn, past one build at a time, and heads the queued builds; the inn's job untouched.
	var mid := _towns(1, false)
	mid._town(TOWN)["buildings"].erase("field")
	var inn_job := mid.production.order_build(TOWN, "inn", "carpenter", {"wood": 4}, 9000)
	mid.production._jobs[inn_job].merge({"state": "working", "worker": "c1", "workshop": "%s:carpentry" % TOWN, "needed": 9000, "worked": 4000}, true)
	mid._town(TOWN)["buildings"]["inn"] = {"kind": "inn", "level": 0, "state": Towns.PLANNED, "since": 0, "job": inn_job}
	var shed_job := mid.production.order_build(TOWN, "woodshed", "carpenter", {"wood": 2}, 1000)
	var inn_before: Dictionary = mid.production.job(inn_job)
	mid.note_rescue(TOWN, "f1", "Edda", "farmer")
	mid._town(TOWN)["spent"] = mid.xp_earned(TOWN) - 10
	_check(mid.production.building_in(TOWN) and mid._field_first(TOWN), "a build in hand, the farmer home: the field ordered all the same")
	var field_job := int(mid.building(TOWN, "field").get("job", 0))
	_check(field_job != 0 and mid.log_of(TOWN).any(func(line: Dictionary) -> bool: return line["what"] == "the town sets about building a field")
		and mid.xp(TOWN) == 10, "the field's job, the town's word, no experience spent on the first field (%d, xp %d)" % [field_job, mid.xp(TOWN)])
	_check(mid.production.job(inn_job) == inn_before, "the inn's job and progress untouched (%s)" % [mid.production.job(inn_job)])
	var order: Array[int] = mid.production.build_order()
	_check(order.find(field_job) < order.find(shed_job) and order.find(field_job) != -1, "the field heads the queued builds, the woodshed ordered earlier after it (%s)" % [order])
	_check(not mid._field_first(TOWN), "once ordered: not again")
	var standing := _towns(1, true)
	_check(not standing._field_first(TOWN), "a field standing: nothing put first")
	var reloaded := Production.new(JSON.parse_string(JSON.stringify(mid.production.to_dict())), mid.production.stockpile, null, func() -> int: return _now, _rules)
	# The inn's job names a workshop this test's world never had, so the load lets it go; the woodshed's id is
	# lower than the field's, so only a "first" read back keeps the field ahead of it.
	var again: Array[int] = reloaded.build_order()
	_check(bool(reloaded.job(field_job).get("first", false)) and again.find(field_job) != -1 and again.find(field_job) < again.find(shed_job),
		"saved and loaded: the field's \"first\" read back, still ahead of the woodshed (%s)" % [again])

	# 613 amended (5), as WALKIN keeps it: a field that doesn't stand is none (the box's town may hold
	# any of these), so a farmer walks in at once; one that stands is waited on by growth.
	for state: String in [Towns.PLANNED, Towns.BUILDING, Towns.DAMAGED, Towns.DISREPAIR, Towns.RUIN, "gone", Towns.STANDING]:
		var each := _towns(1, false, storied)
		each._town(TOWN)["buildings"].erase("field")
		if state == "gone":
			each._town(TOWN)["gone"] = ["field"]
		else:
			each._town(TOWN)["buildings"]["field"] = {"kind": "field", "level": 0 if state in [Towns.PLANNED, Towns.RUIN] else 1, "state": state, "since": 0, "job": 0}
		each.place_sought = place_of
		each._farmer_comes(TOWN)
		if state == Towns.STANDING:
			_check(farmers.call(each).is_empty() and each.sought(TOWN).is_empty(), "a standing field with no farmer: waited on by growth, not at once")
		else:
			_check(farmers.call(each).size() == 1 and each.sought(TOWN).is_empty(), "a field %s: none that stands, a farmer walks in at once (%s)" % [state, farmers.call(each)])

	# 613 amended (5): a sought one whose place the world has lost is placed again at boot, by count
	# (the shepherd's story here; the farmer is never sought).
	var lost := _towns(1, true)
	lost.place_sought = func(_town: String, _trade: String, variant: Dictionary, _id: String) -> Variant:
		return {"place": "hills/%s" % variant.get("place", ""), "where": "hills", "named": "a hill cave"} if str(variant.get("place", "")) == "hill_cave" else ""
	lost._seek(TOWN, "fm_lost", "Wat", "shepherd")
	_year(lost, 1)
	var held: Array = lost.sought(TOWN)
	_check(held.size() == 1 and str(held[0]["place"]) == "hills/hill_cave", "(placed at the hill cave: %s)" % [held])
	_check(lost.place_again(func(_entry: Dictionary) -> bool: return true) == 0, "every place there: none placed again")
	_check(lost.place_again(func(_entry: Dictionary) -> bool: return false) == 1 and str(lost.sought(TOWN)[0]["place"]).is_empty(),
		"its place gone: let go, to be placed again (%s)" % [lost.sought(TOWN)])
	lost._sought_turn(TOWN)
	_check(str(lost.sought(TOWN)[0]["place"]) == "hills/hill_cave", "placed again on the town's next turn (%s)" % [lost.sought(TOWN)])

	# A town with no experience still plans its first field (the coordinator's ruling, 11-13): only its
	# later levels ask experience. Short of wood or a carpenter is the only wait (the build's own).
	var poor := _towns(1, false)
	poor._town(TOWN)["buildings"].erase("field")
	var field_xp := int(_rules["buildings"]["field"]["xp"])
	poor._town(TOWN)["spent"] = poor.xp_earned(TOWN)
	_check(poor.xp(TOWN) == 0 and poor.can_build_words(TOWN, "field") == "can build field yes (xp 0 of 0)", "the boot line's word: yes, the first costs none (%s)" % poor.can_build_words(TOWN, "field"))
	poor._farmer_comes(TOWN)
	_check(farmers.call(poor).size() == 1 and poor.choose(TOWN) == "field" and poor.unlock(TOWN, "field") and poor.xp(TOWN) == 0,
		"he walks in; with no experience the town plans its field all the same, nothing spent (xp %d)" % poor.xp(TOWN))
	poor._town(TOWN)["buildings"]["field"] = {"kind": "field", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	_check(poor.can_build_words(TOWN, "field") == "can build field no (xp 0 of %d)" % (field_xp * 2) and poor.xp_price(TOWN, "inn") == int(_rules["buildings"]["inn"]["xp"]),
		"its second level, and every other build, at the price as before (%s)" % poor.can_build_words(TOWN, "field"))


## The hill herders (decision 640, economy's side): a herder comes to each
## hills refuge keyed in herder.places, with his start sheep; he lambs in
## spring, and every few days walks all but keep down to the town with a
## butchery, the fold's count dropping while he is away; the town buys
## what its treasury pays; what it doesn't comes home with him. No
## butchery: he stays home. Saved and loaded.
func _test_herders() -> void:
	print("
== the hill herders ==")
	var rule: Dictionary = _rules["herder"]
	_check(rule["places"] == ["herders_hut", "hill_shieling"] and int(rule["start"]) == 4 and int(rule["keep"]) == 2,
		"the rules are economy.json's (%s)" % [rule])
	var rows: Array[String] = []
	for y in 20:
		rows.append(".".repeat(40))
	Level.register("fh", Level.image_from_rows(rows), null, {"places": {
		"store": {"at": [4, 4], "kind": "stockpile", "radius": 3, "holder": "town"},
		"herders_hut": {"at": [30, 10], "kind": "other", "radius": 2, "holder": "nobody"}}})
	_now = 0
	var clock := func() -> int: return _now
	var holdings := Holdings.new(WorldMap.build(["fh"] as Array[String]), null, {}, clock)
	var stock := Stockpile.new({}, clock, ItemBook.new(clock))
	var work := Production.new({}, stock, holdings, clock, _rules)
	var towns := Towns.new({}, work, _rules, clock)
	const STORE := "fh/store"
	const HUT := "fh/herders_hut"
	var sold: Array = []
	var pays := [99]
	towns.drove = func(town: String, who: String, count: int, _food: int) -> int:
		var bought := mini(count, int(pays[0]))
		sold.append([town, who, count, bought])
		return bought
	towns._town(STORE)
	var day := DayNight.day_steps
	var tick_to := func(step: int) -> void:
		while _now < step:
			_now += World.WORLD_TICK_STEPS
			towns.tick()
	tick_to.call(int(rule["growth_days"]) * day - World.WORLD_TICK_STEPS)
	_check(work.worker("herder:" + HUT).is_empty(), "not before growth_days")
	tick_to.call(int(rule["growth_days"]) * day + World.WORLD_TICK_STEPS)
	var who := "herder:" + HUT
	_check(not work.worker(who).is_empty() and stock.count(HUT, "sheep") == 4 and towns.folds() == {HUT: 4} and work.outside(who),
		"a herder at the hut, with 4 sheep of his own; outside any town's purse (%s)" % [work.worker(who)])
	tick_to.call(_now + int(rule["every"]) * day + World.WORLD_TICK_STEPS)
	_check(sold.is_empty() and stock.count(HUT, "sheep") == 4, "no town with a butchery: no drove")
	_check(towns.drove_town(HUT) == "" and towns.fold_town(HUT) == STORE,
		"no butchery: the fold still answers to the nearest town (761's wolves) (%s)" % towns.fold_town(HUT))
	towns._town(STORE)["buildings"]["butchery"] = {"kind": "butchery", "level": 1, "state": Towns.STANDING, "since": _now, "job": 0}
	_check(towns.drove_town(HUT) == STORE, "the town with a butchery buys")
	pays[0] = 1
	tick_to.call(_now + int(rule["every"]) * day + World.WORLD_TICK_STEPS)
	_check(sold.size() == 1 and sold[0] == [STORE, who, 2, 1] and stock.count(HUT, "sheep") == 2 and bool(work.worker(who)["away"]),
		"he drives 2 down (all but 2), the town pays for 1, the fold shows 2 while he walks (%s)" % [sold])
	_check(towns.herders_to_dict()[HUT].get("buyer") == STORE, "away: the town he drove to kept (npc's body stands there)")
	tick_to.call(_now + int(rule["walk_steps"]) + World.WORLD_TICK_STEPS)
	_check(not bool(work.worker(who)["away"]) and stock.count(HUT, "sheep") == 3, "home with the unsold one: 3 (%d)" % stock.count(HUT, "sheep"))
	_check(not towns.herders_to_dict()[HUT].has("buyer"), "home: no buyer")
	_check(not towns.is_town(HUT) and towns.is_town(STORE) and towns.stage(HUT) == "" and not towns.drove_town(HUT) == HUT,
		"the fold is no town: never staged, never a buyer (%s)" % towns.stage(HUT))
	var saved := Towns.new({}, work, _rules, clock)
	saved.herders_from_dict(JSON.parse_string(JSON.stringify(towns.herders_to_dict())))
	_check(saved.herders_to_dict()[HUT]["next"] == towns.herders_to_dict()[HUT]["next"], "saved and loaded")
	Level.unregister("fh")


## Benches (915): Umbrage's carpenter, a player's companion, fell sick in town on 10-20; her sickness
## was stored nowhere (Main's hook looked her player up by her own name), so it never ended, the
## town's sick mark stayed, and her bench never bid again through three weeks and dozens of loads.
## The bench audit on each town's turn: a companion's mark follows her sickness; a bench whose holder
## is away (not sick) passes to one of its trade who is here; a bench's job not worked there by its
## own worker is cleared. The box's whole shape: three repairs queued, two wanting ore, the store
## bare, then 80 wood, the farmer walks in: the field planned, started and standing.
func _test_benches() -> void:
	print("\n== benches (915) ==")
	var bench := "%s:carpenter" % TOWN
	# The box's shape, through a load: her stale mark is cleared on the first turn and she bids.
	var towns := _bench_world()
	var work := towns.production
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	work.set_sick("companion:Wynn", true)  # What the hook that stored nothing left: a mark, no sickness.
	towns = _bench_loaded(towns)
	work = towns.production
	_check(work.workshop_of("companion:Wynn") == bench and bool(work.worker("companion:Wynn").get("sick", false)),
		"a save like the box's: her bench, her stale sick mark")
	_bench_ticks(towns, 1)
	_check(not bool(work.worker("companion:Wynn").get("sick", false)) and int(work.workshop(bench)["waited"]) > 0,
		"the first turn: the mark cleared, and she bids (short of ore and wood: waited %d)" % int(work.workshop(bench)["waited"]))
	work.stockpile.deposit(TOWN, "wood", 80, "test", "the woodcutter's trips")
	var steps := _bench_field(towns)
	_check(steps[0] >= 0 and steps[1] >= 0 and steps[2] >= 0 and steps[2] <= 2 * DAY,
		"80 wood, the farmer walks in: the field planned +%d, started +%d, stands +%d steps" % steps)

	# The real path on economy's side: Townsfolk's sickness on a companion resident, stored through
	# Offers.ctx by her worker's id, ends on its day, and the town's mark ends with it.
	var ctx_was := Offers.ctx
	var stored := {}
	Offers.ctx = {"companion_sick": func(id: String) -> Dictionary: return stored.get(id, {}).duplicate(true),
		"set_companion_sick": func(id: String, record: Dictionary) -> void:
			if record.is_empty():
				stored.erase(id)
			else:
				stored[id] = record.duplicate(true)}
	towns = _bench_world()
	work = towns.production
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	var rng := RandomNumberGenerator.new()
	Townsfolk._falls_sick(work, TOWN, "companion:Wynn", Townsfolk.day_of(_now), rng)
	_bench_ticks(towns, 1)
	_check(stored.has("companion:Wynn") and bool(work.worker("companion:Wynn").get("sick", false)),
		"she falls sick in town: her sickness stored, the mark kept while it lasts")
	var until := _now + (Townsfolk.sick_days() + 1) * DAY
	while _now < until and bool(work.worker("companion:Wynn").get("sick", false)):
		_bench_ticks(towns, 1)
		Townsfolk.sicken(work)
	_check(not stored.has("companion:Wynn") and not bool(work.worker("companion:Wynn").get("sick", false)),
		"after its days her sickness ends, and the mark with it")

	# 915 amended (1): taken out sick, her sickness ends in the party (Main ends it on her player's
	# card); the town's mark used to stay while she was away, so her bench was never handed on.
	towns = _bench_world()
	work = towns.production
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	Townsfolk._falls_sick(work, TOWN, "companion:Wynn", Townsfolk.day_of(_now), rng)
	_bench_ticks(towns, 1)
	towns.note_companion_out(TOWN, "Wynn")
	towns.note_rescue(TOWN, "dag", "Dag", "carpenter")
	_bench_ticks(towns, 1)
	_check(work.workshop_of("companion:Wynn") == bench and towns._bench_line(TOWN, bench).contains("holder sick, away"),
		"taken out sick: she keeps the bench, its line says both (%s)" % towns._bench_line(TOWN, bench))
	stored.erase("companion:Wynn")  # Her sickness over out of town, on her player's card.
	_bench_ticks(towns, 1)
	_check(not bool(work.worker("companion:Wynn").get("sick", false)) and work.workshop_of("dag") == bench,
		"her sickness over while she is away: the mark cleared at the town's turn, and the bench goes to the carpenter here (%s)" % towns._bench_line(TOWN, bench))
	Offers.ctx = ctx_was

	# 915 amended (1), the box's cook (11-14: holder sick at every boot, the town counting 0 sick): a save
	# carrying a resident's mark with no sickness on the card, an older build's leftover. Cleared at the
	# first turn after the load, with the journal line, and the trade works that turn.
	towns = _bench_world()
	work = towns.production
	towns.note_rescue(TOWN, "dag", "Dag", "carpenter")
	work.stockpile.deposit(TOWN, "wood", 80, "test", "")
	work.stockpile.deposit(TOWN, "ore", 20, "test", "")
	work.set_sick("dag", true)
	towns = _bench_loaded(towns)
	work = towns.production
	_check(work.workshop_of("dag") == bench and bool(work.worker("dag").get("sick", false)) and Townsfolk.sickness_of(work, "dag").is_empty(),
		"a save like the box's cook: his bench, a sick mark, no sickness on his card")
	_bench_ticks(towns, 1)
	var started := int(work.workshop(bench)["job"])
	_check(not bool(work.worker("dag").get("sick", false)) and started != 0 and work.job(started).get("state") == "working",
		"the first turn after the load: the mark cleared and he takes a repair that turn (%s)" % towns._bench_line(TOWN, bench))
	# A real sickness keeps its mark: the audit only follows the card.
	Townsfolk._falls_sick(work, TOWN, "dag", Townsfolk.day_of(_now), rng)
	_bench_ticks(towns, 2)
	_check(bool(work.worker("dag").get("sick", false)) and Townsfolk.is_sick(work, "dag") and towns._bench_line(TOWN, bench).contains("holder sick, job"),
		"a sickness on his card: the mark stays (%s)" % towns._bench_line(TOWN, bench))

	# An away holder (a first player's companion taken out for good): a second companion of the
	# trade takes the bench; the first, back, waits; the second away, the first takes it back.
	towns = _bench_world()
	work = towns.production
	towns.note_companion_in(TOWN, "Ada", "carpenter", "p0")
	towns.note_companion_out(TOWN, "Ada")
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	_check(work.workshop_of("companion:Wynn") == bench and work.workshop_of("companion:Ada") == "",
		"its holder away for good: the second companion takes the bench")
	towns.note_companion_in(TOWN, "Ada", "carpenter", "p0")
	_check(work.workshop_of("companion:Ada") == "" and work.workshop_of("companion:Wynn") == bench,
		"the first back: she waits, the bench stays with the one at it")
	towns.note_companion_out(TOWN, "Wynn")
	_bench_ticks(towns, 1)
	_check(work.workshop_of("companion:Ada") == bench, "the second away: the first takes it back at the town's turn")

	# A save shaped like the box's other silence: the holder away, a second of the trade unseated.
	towns = _bench_world()
	work = towns.production
	towns.note_companion_in(TOWN, "Ada", "carpenter", "p0")
	towns.note_companion_out(TOWN, "Ada")
	work.add_worker("companion:Wynn", "Wynn", ["carpenter"], TOWN, "companion:p1")
	towns._town(TOWN)["residents"].append("companion:Wynn")
	towns = _bench_loaded(towns)
	work = towns.production
	_bench_ticks(towns, 1)
	_check(work.workshop_of("companion:Wynn") == bench and int(work.workshop(bench)["waited"]) > 0,
		"a loaded save, its holder away and a second unseated: the second takes the bench on the first turn and bids")

	# The common case (84 times on the box): she holds the bench alone, is taken out and left again:
	# her bench and her job's progress are kept.
	towns = _bench_world()
	work = towns.production
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	work.stockpile.deposit(TOWN, "wood", 80, "test", "")
	work.stockpile.deposit(TOWN, "ore", 20, "test", "")
	var job := 0
	for k in 40:
		_bench_ticks(towns, 1)
		job = int(work.workshop(bench)["job"])
		if job != 0 and int(work.job(job).get("worked", 0)) > 0:
			break
	var worked := int(work.job(job).get("worked", 0))
	towns.note_companion_out(TOWN, "Wynn")
	_bench_ticks(towns, 20)
	_check(work.workshop_of("companion:Wynn") == bench and int(work.workshop(bench)["job"]) == job and work.job(job).get("state") == "working"
		and int(work.job(job)["worked"]) == worked, "taken out, nobody else of the trade: her bench and her job (#%d, %d worked) kept" % [job, worked])
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	_bench_ticks(towns, 2)
	_check(int(work.job(job).get("worked", 0)) > worked or work.job(job).is_empty(), "left again: she goes on with it")

	# Removed mid-job (died, or a companion handed back for good): the bench's job is cleared with her.
	var mid := int(work.workshop(bench)["job"])
	towns._town(TOWN)["residents"].erase("companion:Wynn")
	work.remove_worker("companion:Wynn")
	_check(mid == 0 or (int(work.workshop(bench)["job"]) == 0 and work.job(mid).get("state") == "queued"),
		"removed mid-job: the job back in the queue, the bench's job cleared")


## The box's Umbrage for the bench cases: temple, kitchen and forge damaged, their repairs queued
## (Towns._repair's half costs), the store bare.
func _bench_world() -> Towns:
	_now = 0
	var clock := func() -> int: return _now
	var work := Production.new({}, Stockpile.new({}, clock, ItemBook.new(clock)), null, clock, _rules)
	var towns := Towns.new({}, work, _rules, clock)
	towns.rain = func(_town: String, from: float, to: float) -> float: return 0.1 * (to - from) / DAY
	towns.storms = func(_town: String, _from: float, _to: float) -> Array: return []
	var record := towns._town(TOWN)
	for kind: String in ["temple", "kitchen", "forge"]:
		var spec: Dictionary = _rules["buildings"][kind]
		var cost := {}
		for what: String in spec.get("cost", {}):
			cost[what] = ceili(int(spec["cost"][what]) * 0.5)
		record["buildings"][kind] = {"kind": kind, "level": 1, "state": Towns.DAMAGED, "since": 0, "job": 0}
		record["buildings"][kind]["job"] = work.order_build(TOWN, Towns.REPAIR + kind, "carpenter", cost, maxi(ceili(int(spec.get("steps", 1)) * 0.5), 1))
	return towns


func _bench_loaded(towns: Towns) -> Towns:
	var clock := func() -> int: return _now
	var stock := Stockpile.new(JSON.parse_string(JSON.stringify(towns.production.stockpile.to_dict())), clock, ItemBook.new(clock))
	var work := Production.new(JSON.parse_string(JSON.stringify(towns.production.to_dict())), stock, null, clock, _rules)
	var again := Towns.new(JSON.parse_string(JSON.stringify(towns.to_dict())), work, _rules, clock)
	again.rain = towns.rain
	again.storms = towns.storms
	return again


func _bench_ticks(towns: Towns, ticks: int) -> void:
	for k in ticks:
		_now += World.WORLD_TICK_STEPS
		towns.tick()
		towns.production.tick()


## Steps from now until the town's field is planned, started and standing ([-1, ...] for never, 2 days at most).
func _bench_field(towns: Towns) -> Array:
	var from := _now
	var out := [-1, -1, -1]
	while _now < from + 2 * DAY and out[2] < 0:
		_bench_ticks(towns, 1)
		var field := towns.building(TOWN, "field")
		if out[0] < 0 and not field.is_empty():
			out[0] = _now - from
		if out[1] < 0 and towns.production.job(int(field.get("job", 0))).get("state") == "working":
			out[1] = _now - from
		if out[2] < 0 and int(field.get("level", 0)) >= 1 and field.get("state") == Towns.STANDING:
			out[2] = _now - from
	return out


## A build only queued shows no progress (566 amended, playtest's look_farmer2): the ordered field
## reads "Planned" on the Ledger until a carpenter takes it up, and a repair waiting on ore is not
## "being mended"; the start tells the views, and so does a build put back in the queue.
func _test_progress_queued() -> void:
	print("
== a queued build shows no progress (566 amended) ==")
	var towns := _bench_world()
	var work := towns.production
	_bench_ticks(towns, 1)  # The farmer walks in; the field is ordered at the head of the queue.
	var houses := towns.buildings_of(TOWN)
	_check(houses.has("field") and not houses["field"].has("progress") and not houses["temple"].has("progress"),
		"ordered, nobody at it: the field and the temple's repair have no progress (%s, %s)" % [houses.get("field", {}), houses["temple"]])
	_check(TownSheet.buildings_words(houses).contains("Planned: the field."), "the Ledger: \"%s\"" % TownSheet.buildings_words(houses))
	var told: Array[String] = []
	towns.building_changed.connect(func(_town: String, kind: String) -> void: told.append(kind))
	towns.note_companion_in(TOWN, "Wynn", "carpenter", "p1")
	work.stockpile.deposit(TOWN, "wood", 80, "test", "")
	for k in 3:
		_bench_ticks(towns, 1)
	houses = towns.buildings_of(TOWN)
	_check(is_equal_approx(float(houses["field"].get("progress", -1.0)), 0.0) or float(houses["field"].get("progress", -1.0)) > 0.0,
		"taken up: the field has its progress (%s)" % [houses["field"]])
	_check(told.has("field"), "the start told to the views (%s)" % [told])
	told.clear()
	towns.note_companion_out(TOWN, "Wynn")
	work.add_worker("carpenter_pg", "Pell", ["carpenter"], TOWN, "growth")
	towns._town(TOWN)["residents"].append("carpenter_pg")
	towns._seat(TOWN)  # Wynn away: Pell takes the bench (915), her field back in the queue.
	towns._stages(TOWN)  # The town's turn reads the stages first.
	houses = towns.buildings_of(TOWN)
	_check(work.workshop_of("carpenter_pg") != "" and told.has("field") and not houses["field"].has("progress")
		and TownSheet.buildings_words(houses).contains("Planned: the field."),
		"handed over (915's unseat): the field back in the queue, the views told, the Ledger \"%s\" (%s)" % [TownSheet.buildings_words(houses), told])
	_bench_ticks(towns, 2)
	_check(towns.buildings_of(TOWN)["field"].has("progress"), "the new holder takes it up: its progress again")
