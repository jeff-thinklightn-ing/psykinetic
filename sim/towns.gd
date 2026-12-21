class_name Towns
extends RefCounted
## How each town grows (economy, step 4): its experience, its residents and
## its buildings. A town is a stockpile place (by id). World keeps one
## (World.towns), made by Main at boot after Production; saved in the
## snapshot ("towns": to_dict). Server only.
##
## Experience comes in through hooks that whatever decides these things
## calls: add_xp (anything), note_rescue (a rescued person reaches the town
## alive, once freed), note_objective (a story objective done: the big
## reward). Nothing ever takes it; it goes only on what the town spends.
## A companion left in town is a resident too while it stays
## (note_companion_in / note_companion_out).
##
## A rescued person becomes a resident: a Production worker ("rescued:<who>")
## seated at a workshop of their trade, if the town has the building their
## trade works in (rules "buildings", each with the trade it houses, if
## any); until then they wait for it. A trade no building houses (the
## carpenter) works from the start. Buildings are unlocked with experience
## and then built as Production "build" jobs (materials from the stockpile,
## time on the world tick); each level costs and takes as much again as the
## first times the level. A workshop works only while its building stands
## (Production.workshop_open), and each level past the first makes it
## faster (Production.workshop_level). The town chooses what to build by
## itself (tick, from World's world tick). A building the map already has,
## linked to the town, stands at level 1 if the town has no record of it
## (seed_from, at boot and after a builder change).
##
## Raids (step 6, decision 295): a raiding group that reaches the town's
## stockpile ground, travelled there by maps on the world tick or walked
## there in a played zone, alike, calls raid_arrives. The town's defence
## (its walls by level, its residents in town) fights it; what gets past
## takes food and people only (rules' "raids" takes, never gold, materials,
## experience or buildings), may damage a building (repaired by a
## carpenter's "repair:<kind>" job, first of all) and carries residents off
## as captives, kept here (captives) until rescued (note_rescue). The
## report goes back to the caller and out on raided. threat is what maps'
## camps say of a town; Holdings' safety until they do.

## Building id ("forge") -> state: planned (unlocked, not yet built),
## building (being built or raised a level), standing, damaged; out of
## use for want of keep (disrepair, losing a level a season) and at last a
## ruin, kept a season and then gone (649).
const PLANNED := "planned"
const BUILDING := "building"
const STANDING := "standing"
const DAMAGED := "damaged"
const DISREPAIR := "disrepair"
const RUIN := "ruin"
const LOG_SIZE := 50
## A repair job's building id: REPAIR + the kind.
const REPAIR := "repair:"
## A stand-in's origin (522 amended (4)): seated at an away holder's bench while a build of
## the trade waits; keeps himself (Production.outside), takes no room, never strays or wanders.
const STAND_IN := "stand_in"
## The build progress at which the views are told again (decision 566: a
## building drawn in stages; buildings' composer reads them): the frame, the
## walls (BUILD_STAGES[1]: from it they stand and block, walls_up, the
## coordinator's ruling), the walls' steps, the rafters, the covering.
const BUILD_STAGES: Array[float] = [0.1, 0.35, 0.45, 0.55, 0.65, 0.75, 0.9]
## A roof's build job's id prefix: "roof:<index>" (decision 426).
const ROOF := "roof:"

## A raid reached [param town]: raid_arrives' report.
signal raided(town: String, report: Dictionary)
## [param who_id] came home to [param town] rescued ([param by]: the
## faction that had taken them, "" if none did): for npc's cards.
signal rescued(town: String, who_id: String, by: String)
## Resident [param who_id] ([param name]) of [param town] died by npc's word
## (Towns.died, decision 501): for their card and kin.
signal resident_died(town: String, who_id: String, name: String, why: String)
## A building of [param town]'s changed state or level (unlocked, built,
## raised, damaged, repaired): the views redraw it (buildings_of).
signal building_changed(town: String, kind: String)
## [param town]'s sought entry [param id] was made, placed, freed, lost or
## came home (decision 613): npc's bodies and maps' holders read sought().
signal sought_changed(town: String, id: String)
## Resident [param id] of [param town] wandered off, low too long (613
## amended): sought again at their story's place; npc's officials say so.
signal wandered(town: String, id: String)
## [param town] rose a stage toward a city (591): Towns.stage.
signal stage_changed(town: String)
## [param town]'s ruined [param kind] is gone (649): its record dropped, its
## [param cells] in [param zone] (placed's) for the forest to take back.
signal ruined(town: String, kind: String, zone: String, cells: Array[Vector2i])
## [param town] builds its gone [param kind] again (649 amended): its
## [param cells] in [param zone] (placed's) to be cleared and built over.
signal reclaimed(town: String, kind: String, zone: String, cells: Array[Vector2i])

var rules := {}
var production: Production
## boot_lines' counts, by town, till _retell has told a change once.
var _told := {}
## The day line's (the coordinator's ask, 11-12): the game day last told, and each
## town's deaths since.
var _day_told := -1
## The benches told (915), by workshop id: each at its first turn after a boot, again when the audit acts in its town.
var _bench_told := {}
var _dead_today := {}
## () -> int: the World's steps.
var clock := Callable()
## (town) -> float 0..1: how threatened [param town] is (maps' camps set
## it); by default from Holdings' safety (rules' raids threat_default).
var threat := Callable()
## Companions as captives (decision 314; Main sets these): (town) -> bool,
## whether [param town]'s zone is in play (its raiders are real there and
## take a companion by beating her down, not here); (player_id, group) ->
## bool, Main.companion_taken; (player_id, town) -> bool,
## Main.companion_freed; (player_id) -> {name, trade}, her record's.
var in_play := Callable()
## () -> Array of the names of everyone living outside Towns' records (552 amended (2); Main sets
## it): residents and companions in the world by label and person (the stall's keeper, the settled,
## a healer, Wren). A newcomer never takes one of them.
var names_taken := Callable()
var companion_taken := Callable()
var companion_freed := Callable()
var companion_of := Callable()
## Wells and roofs (decision 426; Main sets them, tests stand in):
## (town) -> int, the wells in its area; (town, from, to) -> float, the
## rain that fell on it between two steps in days of full rain
## (Weather.rain_between); (town) -> [{index, cells}], its level's damaged
## roofs; (town, index) -> bool, mends one (World.repair_roof).
## Rescues (decision 428; Main sets them): () -> the hostile camps
## ({id, area, cell, faction}: Holdings.camps); (camp id) -> the town its
## freed go home to (the nearest held store by routes).
var camps := Callable()
var home_of := Callable()
## The sought (decision 613; maps sets it from Main): (town, trade, the
## story's variant {place, where, holder, story}, id) -> {place, where}
## for the variant's place key in the levels now, or "" while it isn't
## laid. Unset, a town's newcomers walk in as before.
var place_sought := Callable()
## Main's: whether [param town] seats gatherers (767: a stockpile place the
## town faction holds). Unset, the town turn seats none (tests, tools).
var gatherers_here := Callable()
## A sought newcomer nobody found, come in by themselves (767 amended; voice's words).
const OWN_WAY := "%s the %s, sent for, finds the way to %s alone"
var wells := Callable()
## (town, from, to) -> [{id, strength}]: the storms over the town between
## two steps that count (strength at least its climate's storm_min; Main:
## Weather.storms_between), for its crop (decision 449).
var storms := Callable()
var rain := Callable()
## (town, site id, wanted) -> int: the trees maps' Clearing.fell takes at a
## woodlot's edge nearest the town (591; Main sets it); unset, a cut brings
## its wood as before.
var fell := Callable()
var roofs := Callable()
var mend_roof := Callable()
## (town, herder id, count, food) -> int: the sheep [param town] buys of a
## herder's drove (640; Main: Economy.buy_drove); unset, no drove is sold.
var drove := Callable()
## (town, kind) -> {zone, cells: Array[Vector2i], distance} (649; Main, from
## the world map's building of that use): where it stands and how far from
## its store; {} unknown (as near as can be, nothing to give back).
var placed := Callable()
## A herder's fold changed its count (640): [param place_id]'s sheep, for
## the "folds" message the views draw it by.
signal folds_changed(place_id: String)
## Healer's hut [param place_id]'s state changed (733): Towns.hut.
signal hut_changed(place_id: String)
## (place_id) -> String: who keeps healer's hut [param place_id] (733), ""
## for nobody. Unset: its workshop's worker, while alive, not away and not
## held at a camp.
var hut_keeper := Callable()
## The taught fisher (916; Main sets them from Economy and the residents' day, tests stand in):
## (water, share) -> void, Economy.pond_teach; (water, wanted) -> int, Economy.pond_take, the fish
## she may take (none while unset); (who, from, to) -> bool, whether her day has her at work at
## both steps (Resident.doing_at, the clock her body keeps; at work while unset); (town, who,
## site) -> bool, whether her water is safe to go to as she sets out (safe while unset).
var fish_teach := Callable()
var fish_take := Callable()
var at_work := Callable()
var water_safe := Callable()
## (hut_id, keeper_id, needs) -> bool: the keeper buys a mend's supplies
## from the store of the hut's town, brought to the hut (733; Main, through
## Economy.hut_supplies). Nothing bought, no mend, while unset.
var hut_supplies := Callable()
## (hut_id) -> String: the town a hut buys its mend from ("" for none; Main's
## _hut_town, by world route), for the woodcutter its wood calls (918 amended (1)).
var hut_town := Callable()
## Healer's huts (733): Holdings place id -> {state (STANDING, DISREPAIR,
## RUIN), level, job, empty_since, decay, ruin (days)}. Saved beside the
## towns (huts_to_dict).
var _huts: Dictionary = {}
## A visitor came to [param town] or left it (711): its Towns.visitors
## entry by [param id], for npc's bodies.
signal visitor_came(town: String, id: String)
signal visitor_left(town: String, id: String)
## A player's regard with [param town] rose by [param halves] (after the
## day's cap) for [param why]; [param word] is the ladder word after it,
## [param was] the word before (804, economy's side: Main shows the rise).
signal regard_rose(town: String, player_id: String, halves: int, why: String, word: String, was: String)
## [param kind] stands in [param town] (built a level, or [param repaired]),
## [param by] who gave toward it {player_id: {what: count}} (804 amended).
signal stood(town: String, kind: String, by: Dictionary, repaired: bool)
## (town) -> Array of place names a visitor to it may come from (711; Main,
## from the world plane); "the road" while unset.
var visitor_from := Callable()
## (town, entry) -> String: what a visitor does as they come (711;
## Economy.visitor_arrives, set by Main): words for the log, "" for nothing.
var visitor_arrives := Callable()
## (town, entry, player_id, item) -> {ok, say, gold}: a pedlar's sale's gold
## (711; Economy.visitor_sale, set by Main). No sale while unset.
var visitor_sale := Callable()

## Town -> {xp, spent, residents: Array[String] (worker ids), buildings:
## {kind: {kind, level, state, since, job}}, objectives (done, by id),
## captives: Array[{id, name, trade, origin, purse, taken_at, by,
## held_by}], log: Array[{step, what}]}.
var _towns: Dictionary[String, Dictionary] = {}
## Town id -> {map building code: awake} (set_awake; not saved).
var _awake: Dictionary = {}
## Herder place id -> {since (first seen, for the herder's coming), season
## (the last seen), lambs (the part-lamb), next (the step of his next
## drove), back (the step they are home), unsold (sheep walking home with
## them)} (640). Saved beside the towns (herders_to_dict).
var _herders: Dictionary = {}


func _init(saved := {}, with_production: Production = null, with_rules := {}, with_clock := Callable()) -> void:
	production = with_production if with_production != null else Production.new()
	rules = with_rules if not with_rules.is_empty() else production.rules
	clock = with_clock if with_clock.is_valid() else production.clock
	production.workshop_open = allows
	production.workshop_level = level_for
	production.on_built = _built
	production.town_has = has_for_make
	production.keep_for = upkeep_due
	production.official_paid = official_paid
	production.larder_for = larder_for
	production.work_rate = _work_rate
	production.hunted.connect(_on_hunted)
	production.work_done.connect(_on_work_done)
	from_dict(saved)


func now() -> int:
	return int(clock.call()) if clock.is_valid() else 0


## The kinds of threat a town can be under (decision 762).
const THREAT_KINDS: Array[String] = ["wolves", "raid"]


# --- Reading -------------------------------------------------------------------------

## Experience [param town] has to spend.
func xp(town: String) -> int:
	var record: Dictionary = _towns.get(town, {})
	return int(record.get("xp", 0)) - int(record.get("spent", 0))


## Experience [param town] has earned, all told.
func xp_earned(town: String) -> int:
	return int(_towns.get(town, {}).get("xp", 0))


## Every town's id (its store's place key), sorted.
func ids() -> Array[String]:
	var out: Array[String] = []
	out.assign(_towns.keys())
	out.sort()
	return out


func residents(town: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_towns.get(town, {}).get("residents", []))
	return out


## [param town]'s building [param kind]: {kind, level, state, since, job};
## {} if it has none.
func building(town: String, kind: String) -> Dictionary:
	return _towns.get(town, {}).get("buildings", {}).get(kind, {}).duplicate(true)


## Every building of [param town]: kind -> {state, level, walls
## (walls_up)}, for the views; "progress" (build_progress) while a job
## builds, raises or repairs it (decision 566).
func buildings_of(town: String) -> Dictionary:
	var out := {}
	var houses: Dictionary = _towns.get(town, {}).get("buildings", {})
	for kind: String in houses:
		out[kind] = {"state": houses[kind]["state"], "level": houses[kind]["level"]}
		var progress := build_progress(town, kind)
		if progress >= 0.0:
			out[kind]["progress"] = progress
		out[kind]["walls"] = walls_up(town, kind)  # Whether its walls block (566; maps' open_walls).
	for kind: Variant in _towns.get(town, {}).get("gone", []):
		out[str(kind)] = {"state": "gone", "level": 0, "walls": false}  # A ruin gone (649): the map's piece no more.
	if out.has("field"):
		out["field"]["crop"] = crop_look(town)  # The field's look (decision 457).
	return out


## How far [param town]'s [param kind] is built (decision 566: visible
## work): its job's worked / needed steps, 0..1, while one builds it (a
## planned one, a raise: "building", a repair: "damaged"); -1 with no job,
## or a job only queued (566 amended: an order nobody has taken up read
## "Building: the field, begun" on the Ledger, and Umbrage's waiting repairs
## "being mended" for three weeks).
func build_progress(town: String, kind: String) -> float:
	var job_id := int(_towns.get(town, {}).get("buildings", {}).get(kind, {}).get("job", 0))
	var job := production.job(job_id) if job_id != 0 else {}
	if job.is_empty() or job.get("state") != "working":
		return -1.0
	return clampf(float(job.get("worked", 0)) / maxf(float(job.get("needed", 0)), 1.0), 0.0, 1.0)


## Whether [param town]'s [param kind] has walls that block (566, the
## coordinator's ruling: from the walls stage): standing or damaged, or a
## level already up (a raise), or built to BUILD_STAGES[1].
func walls_up(town: String, kind: String) -> bool:
	var house := building(town, kind)
	if house.is_empty():
		return false
	if house["state"] in [STANDING, DAMAGED] or int(house["level"]) >= 1:
		return true
	return build_progress(town, kind) >= BUILD_STAGES[1]


## Every town's _stages (566 amended (11), the coordinator's approval of 2026-11-16 after ui-design's repair2: the
## Ledger read "Damaged: the kitchen." for half a minute with the carpenter already hammering): World.world_tick
## calls it right after production.tick, so a build taken up this tick is told this tick, not at the towns' next
## turn. It only tells: _stages writes nothing but its own note of the stage last told ("stage" on the building's
## record), the very value the towns' next turn would write; with nothing crossed since, it sends nothing.
func tell_stages() -> void:
	for town: String in _towns:
		if is_town(town):
			_stages(town)


## Each building of [param town] whose build crossed one of BUILD_STAGES since
## the views were last told: told again (building_changed).
func _stages(town: String) -> void:
	var houses: Dictionary = _towns.get(town, {}).get("buildings", {})
	for kind: String in houses:
		var progress := build_progress(town, kind)
		var stage := BUILD_STAGES.filter(func(at: float) -> bool: return progress >= at).size() if progress >= 0.0 else -1
		var was := int(houses[kind].get("stage", -1))
		if stage != was:
			houses[kind]["stage"] = stage
			# Told as it starts and at each stage; and (566 amended) when its build goes back to the queue.
			if progress >= 0.0 or was >= 0:
				building_changed.emit(town, kind)


## Whether the people of map building [param code] (its decision 537 code,
## "H3") of [param town] are awake (decision 566: npc's bodies set it, the
## window light reads it). Not saved: the bodies set it again.
func set_awake(town: String, code: String, awake: bool) -> void:
	var told: Dictionary = _awake.get_or_add(town, {})
	if told.get(code) == awake:
		return
	told[code] = awake
	building_changed.emit(town, "")


## [param town]'s map buildings as set_awake left them: code -> bool.
func awake_of(town: String) -> Dictionary:
	return _awake.get(town, {}).duplicate()


## How many times worker [param worker_id] has been carried off by
## raiders, from any town (rescued or not): for residents' voices.
func taken_before(worker_id: String) -> int:
	var count := 0
	for town: String in _towns:
		count += int(_towns[town].get("taken", {}).get(worker_id, 0))
	return count


## How many residents [param town] has room for: rules' residents base,
## and per_inn more for each level of a standing inn.
func room(town: String) -> int:
	var per: Dictionary = rules.get("residents", {})
	var inn := building(town, "inn")
	var inn_levels := int(inn.get("level", 0)) if inn.get("state") in [STANDING, BUILDING] else 0
	return int(per.get("base", 3)) + int(per.get("per_inn", 3)) * inn_levels


## [param town] at the server's boot, for the box's journal (the coordinator, 11-12:
## "a count of its residents", read without the world file): its key, stage, residents
## by their first trade as counts ("none" for no trade), visitors as a count, and room
## used of room(). Counts and trades only: never a name, an id or a player. Its words
## are release's grep: "town <key>: <stage>; residents N (<trade> n, ...); visitors N;
## room N of N". Then (613 amended (5), the coordinator's before the first rescue's
## flip: what the town holds, read from the journal with nobody joining) its
## buildings, each "<kind> <state> <level>"; the kinds the wild took back ("gone");
## and its sought as a count by trade: "; buildings <kind> <state> <level>, ...;
## gone <kind>, ...; sought N (<trade> n, ...)", "none" for an empty list.
func boot_line(town: String) -> String:
	var record: Dictionary = _towns.get(town, {})
	var people: Array = record.get("residents", [])
	var trades := {}
	for id: Variant in people:
		var list: Array = production.worker(str(id)).get("trades", []) if production != null else []
		var trade := str(list[0]) if not list.is_empty() else "none"
		trades[trade] = int(trades.get(trade, 0)) + 1
	var houses: Dictionary = record.get("buildings", {})
	var built := PackedStringArray()
	for kind: String in _sorted_keys(houses):
		built.append("%s %s %d" % [kind, str(houses[kind].get("state", "")), int(houses[kind].get("level", 0))])
	var gone: Array = (record.get("gone", []) as Array).duplicate()
	gone.sort()
	var sought_trades := {}
	for entry: Variant in (record.get("sought", {}) as Dictionary).values():
		var trade := str((entry as Dictionary).get("trade", "none"))
		sought_trades[trade] = int(sought_trades.get(trade, 0)) + 1
	var sought_count := (record.get("sought", {}) as Dictionary).size()
	return "town %s: %s; residents %d (%s); visitors %d; room %d of %d; buildings %s; gone %s; sought %s; %s" % [town,
		stage(town) if not stage(town).is_empty() else "none", people.size(), _counted(trades), (record.get("visitors", []) as Array).size(),
		people.size(), room(town), ", ".join(built) if not built.is_empty() else "none", ", ".join(PackedStringArray(gone)) if not gone.is_empty() else "none",
		"%d (%s)" % [sought_count, _counted(sought_trades)] if sought_count > 0 else "0", can_build_words(town, "field")]


## Whether [param town]'s experience pays for [param kind]'s next level,
## the build choose makes (613 amended (5), the boot line's: does a farmer
## brought home get a field): "can build <kind> yes (xp N of M)", "no (xp N
## of M)", or "no (at its top level)"; N the experience it has to spend, M
## the price. A sought one's homecoming adds rules' xp.rescue to N.
func can_build_words(town: String, kind: String) -> String:
	var spec: Dictionary = rules.get("buildings", {}).get(kind, {})
	var level := int(building(town, kind).get("level", 0)) + 1
	if level > int(spec.get("max_level", 3)):
		return "can build %s no (at its top level)" % kind
	var price := xp_price(town, kind)
	return "can build %s %s (xp %d of %d)" % [kind, "yes" if xp(town) >= price else "no", xp(town), price]


## The experience [param kind]'s next level costs [param town]: its rules' xp times that level. A
## town's first field (its level 1) costs none (613 amended (8), the coordinator's ruling, 11-13: a
## town feeds itself, no player's deed before its own farmer can plant): it is paid in the
## carpenter's time and wood as any build. The field's later levels and every other build keep
## their price.
func xp_price(town: String, kind: String) -> int:
	var level := int(building(town, kind).get("level", 0)) + 1
	if kind == "field" and level == 1:
		return 0
	return int(rules.get("buildings", {}).get(kind, {}).get("xp", 0)) * level


## boot_line's "<key> n, ..." of [param counts], sorted by key ("" for none).
static func _counted(counts: Dictionary) -> String:
	var out := PackedStringArray()
	for key: String in _sorted_keys(counts):
		out.append("%s %d" % [key, int(counts[key])])
	return ", ".join(out)


static func _sorted_keys(of: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: Variant in of:
		out.append(str(key))
	out.sort()
	return out


## Every town's boot_line, sorted by key: holdings with workers of their own
## (folds, huts) are not towns and print nothing.
func boot_lines() -> Array[String]:
	var out: Array[String] = []
	for town: String in ids():
		if is_town(town):
			out.append(boot_line(town))
			_told[town] = residents(town).size()
	return out


## Each town's day line once a game day, for the day just ended (the coordinator's
## ask, 11-12, beside the boot line: so a hunger on the box is never silent): "day N
## town <key>: food F; fed by the town D, hungry H; sick S", and "; dead D" for a day
## someone died. Its residents only, counts only: never a name, an id or a player.
func day_line(town: String, day: int) -> String:
	var fed := 0
	var hungry := 0
	var sick := 0
	for id: String in residents(town):
		var who := production.worker(id)
		if who.is_empty():
			continue
		if not bool(who.get("away", false)):
			fed += 1 if str(who.get("fed", "")) == "dole" else 0
			hungry += 1 if str(who.get("fed", "")) == "hungry" else 0
		sick += 1 if Townsfolk.is_sick(production, id) else 0
	var dead := int(_dead_today.get(town, 0))
	var repairs := repairs_words(town)
	return "day %d town %s: food %d; fed by the town %d, hungry %d; sick %d%s%s" % [day, town, production.stockpile.count(town, "food"),
		fed, hungry, sick, "; dead %d" % dead if dead > 0 else "", "; repairs " + repairs if not repairs.is_empty() else ""]


## Why each of [param town]'s damaged or disrepair buildings is not yet mended, for its day line (958, the
## coordinator's approval, 2026-11-16: on the box after v0.1.224 a repair wanted and not started printed
## nothing, so a stuck repair read the same as a slow one): "<kind> <why>, ..." in name order, "" for none.
## <why>: "not ordered (a build in hand)" or "not ordered yet"; "waits a carpenter (none)" (no resident of its
## builder's trade); "behind (short N wood)" (gone behind the town's other builds, 522 amended (3)); "waits its
## wood (short N wood)"; "waits a carpenter (the carpenter busy)"; "being worked P%". Kinds and counts only.
func repairs_words(town: String) -> String:
	var houses: Dictionary = _towns.get(town, {}).get("buildings", {})
	var out := PackedStringArray()
	for kind: String in _sorted_keys(houses):
		var entry: Dictionary = houses[kind]
		if not str(entry.get("state", "")) in [DAMAGED, DISREPAIR]:
			continue
		var job := production.job(int(entry.get("job", 0))) if int(entry.get("job", 0)) != 0 else {}
		var why := ""
		if job.is_empty():
			why = "not ordered (a build in hand)" if production.building_in(town) and not production.builds_stalled(town) else "not ordered yet"
		elif str(job.get("state", "")) == "working":
			why = "being worked %d%%" % roundi(100.0 * float(job.get("worked", 0)) / maxf(float(job.get("needed", 0)), 1.0))
		else:
			var short := _short_words(town, job.get("cost", {}))
			var by := str(rules.get("buildings", {}).get(kind, {}).get("built_by", ""))
			if not by.is_empty() and not has_resident(town, by):
				why = "waits a %s (none)" % by
			elif job.has("behind"):
				why = "behind (short %s)" % short if not short.is_empty() else "behind"
			elif not short.is_empty():
				why = "waits its wood (short %s)" % short if (job.get("cost", {}) as Dictionary).keys() == ["wood"] else "waits its materials (short %s)" % short
			else:
				why = "waits a %s (the %s %s)" % [by, by, _builder_state(town, by)]
		out.append("%s %s" % [kind, why])
	return ", ".join(out)


## What [param town]'s store lacks of [param cost]: "3 wood, 2 hide", "" for nothing short.
func _short_words(town: String, cost: Dictionary) -> String:
	var short := PackedStringArray()
	for what: String in cost:
		var lacking := int(cost[what]) - production.stockpile.count(town, what)
		if lacking > 0:
			short.append("%d %s" % [lacking, what])
	return ", ".join(short)


## Each healer's hut not standing, for the day lines (958): "the healer's hut <id>: <state>; <why>". <why>:
## "no keeper, one comes in D days" (733's healers.vacant_days from its empty_since; "one comes today" at 0);
## "the keeper can't buy its supplies (short N wood)" from the hut's town store, or "(can't pay)" when
## the store has them; "mend ordered"; "being mended P%". Place ids and counts only, never a name.
func hut_day_words(id: String) -> String:
	var entry: Dictionary = _huts.get(id, {})
	if entry.is_empty() or str(entry.get("state", "")) == STANDING:
		return ""
	var state := str(entry["state"])
	var why := ""
	var job := production.job(int(entry.get("job", 0))) if int(entry.get("job", 0)) != 0 else {}
	if not job.is_empty():
		why = "being mended %d%%" % roundi(100.0 * float(job.get("worked", 0)) / maxf(float(job.get("needed", 0)), 1.0)) \
			if str(job.get("state", "")) == "working" else "mend ordered"
	elif _keeper_of(id).is_empty():
		if entry.has("empty_since"):
			var vacant := int(rules.get("healers", {}).get("vacant_days", 21))
			var today := now() / maxi(DayNight.day_steps, 1)
			var left := maxi(vacant - (today - int(entry["empty_since"])), 0)
			if entry.has("rack_full"):
				left = clampi(int(entry["rack_full"]) + 1 - today, 0, left)  # 733 amended (2): a full rack brings one the next day.
			why = "no keeper, one comes today" if left == 0 else "no keeper, one comes in %d day%s" % [left, "" if left == 1 else "s"]
		else:
			why = "no keeper"
	else:
		var needs: Dictionary = rules.get("healers", {}).get("repair", {}).get("ruin" if state == RUIN else "disrepair", {}).get("needs", {})
		var town := str(hut_town.call(id)) if hut_town.is_valid() else ""
		var short := _short_words(town, needs) if not town.is_empty() else ""
		why = "the keeper can't buy its supplies (%s)" % ("short " + short if not short.is_empty() else "can't pay")
	return "the healer's hut %s: %s; %s" % [id, state, why]


## The day lines, when the game day turns.
func _tell_day() -> void:
	var day := Townsfolk.day_of(now())
	if day == _day_told:
		return
	if _day_told >= 0:
		for town: String in ids():
			if is_town(town):
				print("[towns] " + day_line(town, _day_told))
		var huts: Array = _huts.keys()
		huts.sort()
		for id: String in huts:
			var words := hut_day_words(id)
			if not words.is_empty():
				print("[towns] day %d %s" % [_day_told, words])  # 958: a hut not standing, once a day.
	_dead_today.clear()
	_day_told = day


## boot_line once more for each town whose residents changed since boot_lines
## (a fresh world's first ticks seat its priest and taverner): printed once a
## town, so the journal shows the count as it settles.
func _retell() -> void:
	for town: String in _told.keys():
		if residents(town).size() != int(_told[town]):
			print("[towns] " + boot_line(town))
			_told.erase(town)

## The town's log, oldest first: [{step, what}].
func log_of(town: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_towns.get(town, {}).get("log", []))
	return out


## The building kind that houses [param trade] ("" if none: it works anywhere).
func kind_for(trade: String) -> String:
	var kinds: Dictionary = rules.get("buildings", {})
	var names: Array = kinds.keys()
	names.sort()
	for kind: String in names:
		if str(kinds[kind].get("trade", "")) == trade:
			return kind
	return ""


## Production.workshop_open: whether [param shop] may work: its trade needs
## no building, or the town's stands (and has been built at least once:
## raising a level doesn't stop the work).
func allows(shop: Dictionary) -> bool:
	var kind := kind_for(str(shop.get("trade", "")))
	if kind.is_empty():
		return true
	var house := building(str(shop.get("town", "")), kind)
	return int(house.get("level", 0)) >= 1 and house.get("state") in [STANDING, BUILDING]


## Production.workshop_level: the level of [param shop]'s building (1 if none).
func level_for(shop: Dictionary) -> int:
	var kind := kind_for(str(shop.get("trade", "")))
	return maxi(int(building(str(shop.get("town", "")), kind).get("level", 1)), 1) if not kind.is_empty() else 1


# --- The hooks -----------------------------------------------------------------------

## [param town] gains [param amount] experience for [param reason]. Its
## experience to spend after.
func add_xp(town: String, amount: int, reason: String) -> int:
	if amount <= 0:
		return xp(town)
	var record := _town(town)
	record["xp"] = int(record["xp"]) + amount
	_note(town, "+%d experience: %s" % [amount, reason])
	return xp(town)


## Captive [param who_id] let go from every town's captives (672 amended,
## the admin's quest reset): no rescue, no experience, nobody told (the
## caller frees her). False if no town held it.
func drop_captive(who_id: String) -> bool:
	var dropped := false
	for town: String in _towns:
		var held: Array = _towns[town].get("captives", [])
		for each: Dictionary in held.duplicate():
			if str(each.get("id", "")) == who_id:
				held.erase(each)
				dropped = true
	return dropped


## [param name] ([param who_id]), rescued, has reached [param town]: a
## resident, of [param trade], working if the town has the building for it,
## waiting for it if not. Experience for the rescue. False if they are a
## resident already.
func note_rescue(town: String, who_id: String, name: String, trade: String, origin := "") -> bool:
	var record := _town(town)
	if who_id in record["residents"]:
		return false
	if record.get("sought", {}).has(who_id):
		return sought_home(who_id)  # Sought, held at a camp that fell (613).
	var held: Array = record["captives"].filter(func(each: Dictionary) -> bool: return each["id"] == who_id)
	if not held.is_empty() and who_id.begins_with("companion:"):
		# A companion (decision 314): Main frees her into this town, a
		# resident working her trade till her player comes.
		record["captives"].erase(held[0])
		_note(town, "%s, taken by %s, is rescued and home" % [held[0]["name"], faction_name(str(held[0]["by"]))])
		add_xp(town, int(rules.get("xp", {}).get("rescue", 10)), "%s rescued" % held[0]["name"])
		if companion_freed.is_valid():
			companion_freed.call(who_id.trim_prefix("companion:"), town)
		rescued.emit(town, who_id, str(held[0]["by"]))
		return true
	if not held.is_empty() and not production.worker(who_id).is_empty():
		# Taken in a raid: back as themselves, their work where it was.
		record["captives"].erase(held[0])
		record["residents"].append(who_id)
		production.set_away(who_id, false)
		_note(town, "%s the %s, taken by %s, is rescued and home" % [held[0]["name"], str(held[0]["trade"]).replace("_", " "), faction_name(str(held[0]["by"]))])
		add_xp(town, int(rules.get("xp", {}).get("rescue", 10)), "%s rescued" % held[0]["name"])
		_seat(town)
		rescued.emit(town, who_id, str(held[0]["by"]))
		return true
	if not production.add_worker(who_id, name, [trade], town, "rescued:%s" % (origin if not origin.is_empty() else who_id)):
		return false
	record["residents"].append(who_id)
	_note(town, "%s the %s, rescued, is a resident" % [name, trade.replace("_", " ")])
	if _housed(town) > room(town):
		_note(town, "%d residents, room for %d: the town is crowded" % [_housed(town), room(town)])
	add_xp(town, int(rules.get("xp", {}).get("rescue", 10)), "%s rescued" % name)
	_seat(town)
	rescued.emit(town, who_id, "")
	return true


## Resident [param who_id] of [param town] dies of [param why] (npc's
## sickness, decision 501): out of the residents and the workers, their
## workshop freed, the house given up (_seat), "<Name> died of <why>" in the
## log. Their gold is not lost: their purse pays any loan to the bank, the
## rest to the treasury; what the town owed them is cleared. Not a
## companion (hers is her own death and revival). False for no such
## resident.
func died(town: String, who_id: String, why: String) -> bool:
	var record := _town(town)
	if who_id.begins_with("companion:") or who_id not in record["residents"]:
		return false
	var worker := production.worker(who_id)
	if worker.is_empty():
		return false
	var name := str(worker["name"])
	var purse := int(worker["purse"])
	var loan := ceili(float(worker["loan"]))
	if purse > 0 and production.spend(who_id, purse, "left to the town at their death"):
		var to_bank := mini(purse, loan)
		if to_bank > 0:
			production.stockpile.deposit(town, "gold", to_bank, "repay:%s" % who_id, "%s's loan, paid from what they left" % name)
		if purse - to_bank > 0:
			production.stockpile.deposit(town, "gold", purse - to_bank, "estate:%s" % who_id, "what %s left" % name)
	record["residents"].erase(who_id)
	production.remove_worker(who_id)
	# Remembered, so no newcomer takes their name (552 amended).
	var dead: Array = record.get("dead_names", [])
	dead.append(name)
	record["dead_names"] = dead.slice(-DEAD_NAMES)
	_note(town, "%s died of %s" % [name, why])
	_dead_today[town] = int(_dead_today.get(town, 0)) + 1  # Counted on the day line.
	_seat(town)
	resident_died.emit(town, who_id, name, why)
	return true


## Someone the town remembers moves in (decisions 460 and 471): false when
## [param town]'s residents are at its room (the growth rescued captives
## use, so the town's talk never crowds them out; not for [param origin]
## "settled", 471's Snagfin, who brings his own stall and is not the
## town's growth, nor "placed", a level's placed captive (npc's, decision
## 518), counted out the moment its camp takes them) or [param who_id] is a worker already; else a resident of [param origin] working [param trade]
## (a [param type] like a thief's, 461, when given), seated, with no
## founding gold, no rescue xp and no rescued signal.
func move_in(town: String, who_id: String, name: String, trade: String, origin := "remembered", type := "") -> bool:
	var record := _town(town)
	if who_id in record["residents"] or (origin != "settled" and origin != "placed" and _housed(town) >= room(town)):
		return false
	if not production.add_worker(who_id, name, [trade], town, origin, type):
		return false
	record["residents"].append(who_id)
	_note(town, "%s is found to have lived here all along" % name)
	_seat(town)
	return true


## A story objective [param objective_id] was completed for [param town]
## ("the smith brought home"): the big reward, [param worth] times rules'
## objective, once per objective. Its experience to spend after.
func note_objective(town: String, objective_id: String, worth := 1) -> int:
	var record := _town(town)
	if objective_id in record["objectives"]:
		return xp(town)
	record["objectives"].append(objective_id)
	return add_xp(town, int(rules.get("xp", {}).get("objective", 50)) * maxi(worth, 1), "objective %s" % objective_id)


## Companion [param companion_name] is in [param town], away from its
## player: a resident working [param trade] (from its record's traits,
## levels/companion_traits.json), seated as a rescued person is. Back to work where it
## left off if it was here before. [param player_id], her player's, is
## her origin ("companion:<player id>"), by which a raid takes her.
func note_companion_in(town: String, companion_name: String, trade: String, player_id := "") -> void:
	var who := "companion:%s" % companion_name
	var record := _town(town)
	if production.worker(who).is_empty():
		production.add_worker(who, companion_name, [trade], town, who)
	if not player_id.is_empty():
		production.set_origin(who, "companion:%s" % player_id)
	production.set_away(who, false)
	if who not in record["residents"]:
		record["residents"].append(who)
		_note(town, "%s comes to stay, and works as a %s" % [companion_name, trade])
	_seat(town)


## Companion [param companion_name] has left [param town] with its player:
## its job waits (its materials kept) until it comes back.
func note_companion_out(town: String, companion_name: String) -> void:
	var who := "companion:%s" % companion_name
	if production.worker(who).is_empty():
		return
	production.set_away(who, true)
	_note(town, "%s goes adventuring; its work waits" % companion_name)


## Companion worker [param companion_id] out of every town's residents and
## gone (686, companions' side): she is to settle in another town, one
## with none of her name, so is seated there afresh. Each town she left is
## seated again (as died does). Her purse, which goes with her worker:
## the caller pays it to the worker she becomes. 0, and nothing done, for
## no such worker or one not a companion's.
func drop_companion(companion_id: String) -> int:
	if not companion_id.begins_with("companion:") or production.worker(companion_id).is_empty():
		return 0
	var purse := int(production.worker(companion_id).get("purse", 0))
	var left: Array[String] = []
	for town: String in _towns:
		if (_towns[town]["residents"] as Array).has(companion_id):
			(_towns[town]["residents"] as Array).erase(companion_id)
			left.append(town)
	production.remove_worker(companion_id)
	for town in left:
		_seat(town)
	return purse


## Companion worker [param companion_id] handed back for good (686, npc's
## side; Townsfolk.settle): a resident of her town as [param new_id],
## origin "settled" (room-exempt, as move_in has it; no old-age death),
## working her trades, in her place among the residents; the companion
## worker gone. False when she is no worker or [param new_id] is one.
func settle_companion(companion_id: String, new_id: String) -> bool:
	var who := production.worker(companion_id)
	if who.is_empty() or not production.worker(new_id).is_empty():
		return false
	var town := str(who.get("town", ""))
	var name := str(who.get("name", new_id))
	if not production.add_worker(new_id, name, who.get("trades", []), town, "settled"):
		return false
	# Her purse, what the town owes her and any loan go with her (not earned anew).
	production.pay(new_id, int(who.get("purse", 0)), "what the town owed: %s's own purse, settling" % name)
	production.set_owed(new_id, int(who.get("owed", 0)))
	production.set_loan(new_id, float(who.get("loan", 0.0)), bool(who.get("working_off", false)))
	var record := _town(town)
	var at: int = record["residents"].find(companion_id)
	if at >= 0:
		record["residents"][at] = new_id
	else:
		record["residents"].append(new_id)
	production.remove_worker(companion_id)
	_note(town, "%s settles in the town for good" % name)
	_seat(town)
	return true


# --- Choosing upgrades ---------------------------------------------------------------

## The world tick (after Production's): each town with experience to spend
## and nothing being built chooses its next building by itself, from its
## state: walls when threatened, the building a resident waits for, an inn
## when crowded, else the lowest building that houses a trade. Nothing if
## it can't afford it.
func tick() -> void:
	# Each piece timed into World.town_parts (785 amended (2)): a slow tick's line names the costliest.
	var piece := Time.get_ticks_usec()
	_retell()  # A count changed since boot (or the last tick): told once.
	_tell_day()
	piece = World.town_part("towns: told", piece)
	_stock_camps()
	piece = World.town_part("towns: camps", piece)
	_herders_turn()
	piece = World.town_part("towns: herders", piece)
	_huts_turn()
	piece = World.town_part("towns: huts", piece)
	var towns: Array[String] = []
	towns.assign(_towns.keys().filter(is_town))
	towns.sort()
	for town in towns:
		piece = _town_turn(town, piece)


## [param town]'s own turn in tick, each piece timed from [param piece] (785 amended (2)); the time now.
func _town_turn(town: String, piece: int) -> int:
	_spread(town)
	_appoint(town)
	# Only the reseat (767 amended): the first seating stays Main's, at boot.
	if bool(_towns[town].get("gatherers_seated", false)) and gatherers_here.is_valid() and bool(gatherers_here.call(town)):
		var seated := seat_gatherers(town)
		if not seated.is_empty():
			print("[towns] %s seats its gatherers: %s" % [town, ", ".join(seated)])
	thriving(town)  # Looked at each turn, so its hold is steady (768).
	piece = World.town_part("towns: people", piece)
	_water(town)
	_crop(town)
	_crop_shown(town)
	_stages(town)
	piece = World.town_part("towns: fields and water", piece)
	_farmer_comes(town)
	_flock_turn(town)
	_shepherd_comes(town)
	_weaver_comes(town)
	_butcher_comes(town)
	_butcher(town)
	_woodcut(town)
	_woodcutter_comes(town)
	_fish(town)
	piece = World.town_part("towns: trades", piece)
	_stage_turn(town)
	_decline(town)
	piece = World.town_part("towns: stage", piece)
	_maker_comes(town)
	piece = World.town_part("towns: trades", piece)
	_sought_turn(town)
	piece = World.town_part("towns: sought", piece)
	_visitors_turn(town)
	piece = World.town_part("towns: visitors", piece)
	_stand_in(town)
	_bench_audit(town)
	piece = World.town_part("towns: stand-ins and benches", piece)
	_behind(town)
	if _field_first(town):
		return World.town_part("towns: builds", piece)
	# One build at a time, unless the one in hand has stalled on its
	# materials (decision 522).
	if production.building_in(town) and not production.builds_stalled(town):
		return World.town_part("towns: builds", piece)
	if _repair(town) or _roof(town):
		return World.town_part("towns: builds", piece)
	var kind := choose(town)
	if not kind.is_empty():
		unlock(town, kind)
	return World.town_part("towns: builds", piece)


## 522 amended (3): [param town]'s head build, short of its materials at the head for
## build_wait.behind_days, goes behind its other queued builds (Production.rotate_head),
## so what the builder takes, what players are asked for ("for the new X") and what the
## town's account makes move to the next. Never dropped: the damage stays, its repair a
## task a player can do, back at the head in turn. Whatever a player gave stays in the
## store for whichever build next takes it: nothing given is lost and nobody is owed. The
## journal's line names the town and the building only.
func _behind(town: String) -> void:
	var moved := production.rotate_head(town)
	if moved == 0:
		return
	var job := production.job(moved)
	var short := PackedStringArray()
	var cost: Dictionary = job.get("cost", {})
	for what: String in cost:
		var lacking := int(cost[what]) - production.stockpile.count(town, what)
		if lacking > 0:
			short.append("%d %s" % [lacking, what])
	print("[towns] %s: %s goes behind the town's other builds, short %s, step %d" % [town, str(job.get("recipe", "")), ", ".join(short), now()])


## The town's first field before all (613 amended (6), food first; a case read from the
## code, not one seen in play: a build in hand ended the turn before choose, so a town
## with its inn under way kept a farmer home with no field until the inn stood). While no
## field stands at level 1 or more, none is being built and a resident farmer waits
## unseated for one, it is ordered (unlock: its xp price as ever) past one build at a
## time, repair and roof, and put at the head of the queued builds (Production.put_first).
## A build already being worked is not stopped: its carpenter finishes it, then takes the
## field. True if it ordered the field.
func _field_first(town: String) -> bool:
	var field := building(town, "field")
	if not rules.get("buildings", {}).has("field") or int(field.get("level", 0)) >= 1 or int(field.get("job", 0)) != 0:
		return false
	var waits := residents(town).any(func(who: String) -> bool:  # Trades first: no record copied for the rest (each tick).
		var trades := production.trades_of(who)
		return not trades.is_empty() and kind_for(str(trades[0])) == "field" and not _seated(who) and not Production.off_work(production.worker(who)))
	if not waits or not unlock(town, "field"):
		return false
	production.put_first(int(building(town, "field").get("job", 0)))
	return true


## Each place the fallen come back at that is [param town]'s building
## (rules' return.places, not "outside": the temple) given its official
## (its trade: the priest) once it stands, if the town has none: a resident
## named from the place's names by the town, seated there (decision 396).
func _appoint(town: String) -> void:
	var places: Dictionary = rules.get("return", {}).get("places", {}).duplicate()
	# A building's keeper (its "keeper": the inn's taverner), seated the same way.
	for kind: String in rules.get("buildings", {}):
		if rules["buildings"][kind].get("keeper") is Dictionary:
			places[kind] = rules["buildings"][kind]["keeper"]
	var record := _town(town)
	for kind: String in places:
		var rule: Dictionary = places[kind]
		var trade := str(rule.get("trade", ""))
		if bool(rule.get("outside", false)) or trade.is_empty() or building(town, kind).get("state") != STANDING:
			continue
		if record["residents"].any(func(who: String) -> bool: return trade in production.worker(who).get("trades", [])):
			continue
		var who := "%s:%s" % [trade, town]
		var names: Array = rule.get("names", [])
		var name := str(names[absi(hash(town)) % names.size()]) if not names.is_empty() else trade.capitalize()
		if not production.add_worker(who, name, [trade], town, "appointed"):
			continue
		record["residents"].append(who)
		_note(town, "%s comes to be the town's %s" % [name, trade.replace("_", " ")])
		_seat(town)
	# An official the town grows into (rules' official "appoint", at its
	# "stage", and "from": residents of its own; the lawspeaker, npc's 459,
	# with the town stage since 652): one, named from its names, with no
	# building (their work place is npc's: the square).
	var official: Dictionary = rules.get("official", {})
	var names_of: Array = official.keys()
	names_of.sort()
	for trade: String in names_of:
		var rule: Dictionary = official[trade]
		if not rule.has("from") and not bool(rule.get("appoint", false)) or not reached(town, str(rule.get("stage", ""))):
			continue
		var own: Array = record["residents"].filter(func(who: String) -> bool:
			return not who.begins_with("companion:") and not str(production.worker(who).get("origin", "")).begins_with("companion:"))
		if own.size() < int(rule.get("from", 0)) or record["residents"].any(func(who: String) -> bool: return trade in production.worker(who).get("trades", [])):
			continue
		var who := "%s:%s" % [trade, town]
		var names: Array = rule.get("names", [])
		var name := str(names[absi(hash(town + trade)) % names.size()]) if not names.is_empty() else trade.capitalize()
		if not production.add_worker(who, name, [trade], town, "appointed"):
			continue
		record["residents"].append(who)
		_note(town, "%s comes to be the town's %s" % [name, trade.replace("_", " ")])
		_seat(town)


## The building [param town] wants next ("" for none it can afford).
func choose(town: String) -> String:
	var kinds: Dictionary = rules.get("buildings", {})
	var wants: Array[String] = []
	if kinds.has("walls") and (production.tier(town) == Production.DEFEND
			or threat_of(town) >= float(rules.get("raids", {}).get("walls_from", 1.0))):
		wants.append("walls")
	for who in residents(town):
		var worker := production.worker(who)
		if not worker.is_empty() and not _seated(who) and not Production.off_work(worker):
			var kind := kind_for(worker["trades"][0])
			if not kind.is_empty() and kind not in wants:
				wants.append(kind)
	if _housed(town) >= room(town) and kinds.has("inn"):
		wants.append("inn")
	# A pasture once a field is farmed, a loom once the store holds wool
	# (decision 500): built first, their newcomer comes to it.
	if kinds.has("pasture") and int(building(town, "pasture").get("level", 0)) < 1 and _farmed(town):
		wants.append("pasture")
	if kinds.has("butchery") and int(building(town, "butchery").get("level", 0)) < 1 \
			and float(_town(town).get("flock", {}).get("count", 0.0)) >= float(rules.get("butcher", {}).get("from", 8)):
		wants.append("butchery")  # Decision 590: a butcher's block once the flock can feed one.
	if kinds.has("loom") and int(building(town, "loom").get("level", 0)) < 1 			and production.stockpile.count(town, "wool") >= int(rules.get("flock", {}).get("weaver", {}).get("wool", 6)):
		wants.append("loom")
	var housing: Array = kinds.keys().filter(func(kind: String) -> bool:
		return not str(kinds[kind].get("trade", "")).is_empty() and int(building(town, kind).get("level", 0)) >= 1)
	housing.sort_custom(func(a: String, b: String) -> bool:
		var la := int(building(town, a)["level"])
		var lb := int(building(town, b)["level"])
		return la < lb or la == lb and a < b)
	wants.append_array(housing)
	# Food first (613 amended (3), the first rescue): while no field stands, a wanted field
	# comes before every other want, so the farmer's own homecoming plants it. Not "food low":
	# once a field stands the rest take their turn.
	if "field" in wants and int(building(town, "field").get("level", 0)) < 1:
		wants.erase("field")
		wants.push_front("field")
	for kind in wants:
		if int(building(town, kind).get("job", 0)) != 0:
			continue  # Being built already (a stalled one, decision 522).
		var level := int(building(town, kind).get("level", 0)) + 1
		var top := int(kinds[kind].get("max_level", 3))
		if level <= top and xp(town) >= xp_price(town, kind):
			return kind
	return ""


# --- Building ------------------------------------------------------------------------

## What [param town]'s next build lacks (decision 499, for players'
## contributions): {kind (the job's building id, "repair:walls" for a
## repair), job, steps, needs: {resource: how many the store lacks}} for
## the first build job still queued (its materials not yet taken), {} for
## none. Walls are the town's defences.
func shortfall(town: String) -> Dictionary:
	var found := production.queued_build(town)  # Not a copy of every job (802 amended (7)).
	var id := int(found[0])
	var each: Dictionary = found[1]
	if each.is_empty():
		return {}
	var needs := {}
	for what: String in each.get("cost", {}):
		var lacking := int(each["cost"][what]) - production.stockpile.count(town, what)
		if lacking > 0:
			needs[what] = lacking
	return {"kind": str(each["recipe"]), "job": id, "steps": int(each.get("steps", 0)), "needs": needs}


## What [param town] wants now that a newcomer with an empty pack can answer in the first hour (931,
## economy's side; voice's greeting, the coordinator's ruling on Jeff's report of 11-14: "still dont know
## where am i going or why"): {good, words, short (0..1), worker, person, trade}, or {} for none.
## Only economy.json newcomer_wants' rows are asked (things to eat, firewood, a sought newcomer to bring
## home): never a build's materials (shortfall) or a trade's own stock. A good's row is short by how far
## the store's count of its goods ("counts") is under its comfort ("enough", Production.comfort); the
## sought row by its "short" while the town seeks anyone not yet led home. The shortest wins, rows in
## their order breaking ties; nothing under "least" counts. The asker: the first of the town's residents
## by id whose first trade is one of the row's "trades", not away and not sick ("" for none, and for the
## sought row); "trade" is that worker's trade id, voice's to word. Records only: the same town state
## gives the same answer, nothing goes on the wire, and no player is named.
func newcomer_want(town: String) -> Dictionary:
	var rows: Array = rules.get("newcomer_wants", [])
	var least := float(rules.get("newcomer_wants_least", 0.0))
	var best := {}
	for row: Dictionary in rows:
		var short := 0.0
		if str(row.get("good", "")) == "sought":
			var open := sought(town).filter(func(entry: Dictionary) -> bool: return str(entry.get("freed_by", "")).is_empty())
			short = float(row.get("short", 0.0)) if not open.is_empty() else 0.0
		else:
			var enough := production.comfort(town, str(row.get("enough", row.get("good", ""))))
			var have := 0
			for what: String in row.get("counts", [row.get("good", "")]):
				have += production.stockpile.count(town, what)
			short = clampf(1.0 - float(have) / enough, 0.0, 1.0) if enough > 0 else 0.0
		if short > least and (best.is_empty() or short > float(best["short"])):
			best = {"good": str(row.get("good", "")), "words": str(row.get("words", "")), "short": short, "trades": row.get("trades", [])}
	if best.is_empty():
		return {}
	best["worker"] = ""
	best["person"] = ""
	best["trade"] = ""
	var trades: Array = best["trades"]
	best.erase("trades")
	if trades.is_empty():
		return best
	var ids := residents(town)
	ids.sort()
	for id: String in ids:
		var worker := production.worker(id)
		var theirs: Array = worker.get("trades", [])
		if id.begins_with(Townsfolk.COMPANION) or theirs.is_empty() or not str(theirs[0]) in trades \
				or bool(worker.get("away", false)) or Townsfolk.is_sick(production, id):
			continue
		best["worker"] = id
		best["person"] = str(worker.get("name", ""))
		best["trade"] = str(theirs[0])
		break
	return best


## [param town] spends experience on [param kind]'s next level: a build job
## for it (its cost and steps times the level). False, and nothing spent,
## for no such kind, not enough experience, or one already being built.
func unlock(town: String, kind: String) -> bool:
	var kinds: Dictionary = rules.get("buildings", {})
	if not kinds.has(kind):
		return false
	var spec: Dictionary = kinds[kind]
	var house := building(town, kind)
	if house.get("state") in [PLANNED, BUILDING] and int(house.get("job", 0)) != 0:
		return false
	var level := int(house.get("level", 0)) + 1
	var price := xp_price(town, kind)
	if xp(town) < price:
		return false
	var record := _town(town)
	record["spent"] = int(record["spent"]) + price
	var cost := {}
	for what: String in spec.get("cost", {}):
		cost[what] = int(spec["cost"][what]) * level
	var entry: Dictionary = record["buildings"].get(kind, {"kind": kind, "level": 0, "state": PLANNED, "since": now(), "job": 0})
	entry["state"] = BUILDING if int(entry["level"]) >= 1 else PLANNED
	entry["by"] = {}  # Who gives toward this level (804 amended: credit_build).
	record["buildings"][kind] = entry
	if kind in record.get("gone", []):  # Built again (649): its ground taken back from the forest.
		record["gone"].erase(kind)
		var where: Dictionary = placed.call(town, kind) if placed.is_valid() else {}
		var cells: Array[Vector2i] = []
		cells.assign(where.get("cells", []))
		if not cells.is_empty():
			reclaimed.emit(town, kind, str(where.get("zone", "")), cells)
	_note(town, ("the town sets about building a %s" % _said(kind)) if level <= 1 else "the town raises its %s to the %s stage" % [_said(kind), _stage(level)])
	building_changed.emit(town, kind)
	var by := str(spec.get("built_by", ""))
	if by.is_empty():
		_built(town, kind)
	else:
		entry["job"] = production.order_build(town, kind, by, cost, int(spec.get("steps", 1)) * level)
	return true


## The buildings the map already has (decision 306): each of
## [param world_map]'s buildings linked to a town ("use" one of rules'
## buildings, "town" a stockpile place: Level._link) stands in that town at
## level 1 if the town has no record of that kind yet; one it has a record
## of is left as it is (never lowered, nor its damage undone). Main calls it
## at boot and after a builder change. The "town/kind" ids seeded, sorted.
func seed_from(world_map: WorldMap) -> Array[String]:
	var out: Array[String] = []
	var kinds: Dictionary = rules.get("buildings", {})
	var names: Array = world_map.areas.keys()
	names.sort()
	for area_name: String in names:
		var places: Dictionary = world_map.areas[area_name].get("places", {})
		var keys: Array = places.keys()
		keys.sort()
		for key: String in keys:
			if places[key].get("kind") == "stockpile" and places[key].get("holder") == Stockpile.TOWN:
				_found("%s/%s" % [area_name, key])
	# A world that starts at tents (649: rules' start "tents") seeds no
	# building: each is built up from the settlement.
	if str(rules.get("start", "")) == "tents":
		return out
	for area_name: String in world_map.areas:
		for house: Dictionary in world_map.areas[area_name].get("buildings", []):
			var kind := str(house.get("use", ""))
			if kind.is_empty() or str(house.get("town", "")).is_empty() or not kinds.has(kind):
				continue
			var town := "%s/%s" % [area_name, house["town"]]
			var record := _town(town)
			if record["buildings"].has(kind) or kind in record.get("gone", []):
				continue
			record["buildings"][kind] = {"kind": kind, "level": 1, "state": STANDING, "since": now(), "job": 0}
			_note(town, "the %s stands, as it was built" % _said(kind))
			building_changed.emit(town, kind)
			_seat(town)
			out.append("%s/%s" % [town, kind])
	out.sort()
	for town: String in _towns:
		if stage(town).is_empty() and not _towns[town]["buildings"].is_empty():
			_seeded_stage(town)
	return out


## A town given the map's buildings with no stage yet (649): not a
## settlement of tents, but at least the second stage (a hamlet), and as
## far up as it meets each next stage's needs. A saved stage is kept.
func _seeded_stage(town: String) -> void:
	var stages: Array = rules.get("stages", [])
	var names: Array = stages.map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	if names.size() < 2:
		return
	var at := 1
	while at + 1 < stages.size() and stages[at + 1] is Dictionary and _meets(town, stages[at + 1]):
		at += 1
	_town(town)["stage"] = names[at]
	_note(town, "%s is a %s, as the map has it" % [town, names[at]])
	stage_changed.emit(town)


## A town is founded once, the first time its store is seen (a save from
## before decision 353 too): "founded" on its record. Its treasury starts
## empty; rules' start_gold is its people's, spread evenly over its
## residents' purses (Jeff, 353 amended), the first when there are any
## ("to_spread" waits till then). Residents who come later get none.
func _found(town: String) -> void:
	var record := _town(town)
	if record["founded"]:
		return
	record["founded"] = true
	record["to_spread"] = maxi(int(rules.get("start_gold", 0)), 0)
	# Its first stores: enough to reach its first harvest (decision 449
	# amended), rules' start_food or its people's food to the first autumn
	# it can sow for (652), whichever is more.
	var food := maxi(int(rules.get("start_food", 0)), founding_food(town))
	if food > 0:
		production.stockpile.deposit(town, "food", food, "founding", "the town's first stores")
	record["larder"] = food  # Topped up for its people once they are here (_larder).
	_found_shelf(town)
	_note(town, "founded")
	_spread(town)


## [param town]'s founding shelf (993, TASK 104, the coordinator's ruling):
## rules' founding.shelf, item id -> count, made once as the town is founded,
## from the raws its recipe takes from the store (the ration's food from the
## first stores), each put in the shop as an ordinary unit with no maker (none
## is paid when it sells), up to the shop's cap for that kind (shop_cap, or
## the recipe's own "stock"). A kind the store hasn't the raws for is left.
func _found_shelf(town: String) -> void:
	var shelf: Variant = rules.get("founding", {}).get("shelf", {})
	if not shelf is Dictionary:
		return
	var cat := Production.items_catalog()
	var stock := production.stockpile
	for id: String in shelf:
		var made: Dictionary = cat.get(id, {}).get("made", {})
		var from: Variant = made.get("from", {})
		if made.is_empty() or not from is Dictionary:
			continue
		var cap := int(made.get("stock", rules.get("shop_cap", 6)))
		var on := stock.shop(town).filter(func(uid: int) -> bool: return production.book().id_of(uid) == id).size()
		for i in mini(int(shelf[id]), cap - on):
			if not (from as Dictionary).keys().all(func(raw: String) -> bool: return stock.has(town, raw, int(from[raw]))):
				break
			for raw: String in from:
				stock.take(town, raw, int(from[raw]), "the founding shelf")
			stock.stock_shop(town, production.book().mint(id, "made", town), "the town's founding")


## The food [param town]'s people eat before its first crop (652 amended,
## the coordinator's ruling): rules' founding.per_head_day x its residents
## (at least founding.heads) x the days from now to the first crop of any
## kind it can reap, counted from when its field can stand (now if it
## stands, else founding.field_days on): the autumn harvest if spring has
## more than a day left then (else next year's), or the winter's roots,
## whichever comes first, and founding.margin_days more (a late crop, a
## mouth more). 0 without a founding rule.
func founding_food(town: String) -> int:
	var rule: Dictionary = rules.get("founding", {})
	if rule.is_empty():
		return 0
	var heads := maxi(residents(town).size(), int(rule.get("heads", 0)))
	var days := float(maxi(Season.season_days, 1))
	var place := Season.year_fraction(float(now())) * 4.0  # Seasons into the year: spring 0, autumn 2, winter 3.
	var field := place if _stands(town, "field") else place + float(rule.get("field_days", 0)) / days
	var year := floorf(field / 4.0) * 4.0
	var harvest := year + 2.0 if field - year < 1.0 - 1.0 / days else year + 6.0
	var roots := year + 3.0 if field - year < 3.0 else field
	return ceili(float(rule.get("per_head_day", 1)) * heads * ((minf(harvest, roots) - place) * days + float(rule.get("margin_days", 0))))


## The food [param town]'s store keeps from its workshops (652 amended (2),
## the coordinator's ruling: the cook draws on the founding larder only
## above what its people eat till the first crop): founding_food from now
## before its first harvest, 0 after (Production.larder_for).
func larder_for(town: String) -> int:
	return founding_food(town) if before_harvest(town) else 0


## Whether [param town]'s first crop (a harvest or the winter's roots) is
## still to come (652:
## Economy.before_harvest, its caravans keep its food till then).
func before_harvest(town: String) -> bool:
	return int(_towns.get(town, {}).get("harvests", 0)) == 0


## A founded town's first stores topped up, once, the first time it has
## residents (652 amended: founded before its people are counted, it was
## stocked for founding.heads): to founding_food for them, if more.
func _larder(town: String) -> void:
	var record := _town(town)
	if not record.has("larder") or residents(town).is_empty():
		return
	var more := founding_food(town) - int(record["larder"])
	record.erase("larder")
	if more > 0:
		production.stockpile.deposit(town, "food", more, "founding", "the first stores, for its people")


## [param town]'s founding gold, if it waits and the town has residents of
## its own (not companions): split evenly, the first by id a coin more
## for what doesn't divide.
func _spread(town: String) -> void:
	var record := _town(town)
	_larder(town)
	var gold := int(record["to_spread"])
	if gold <= 0:
		return
	var folk: Array[String] = []
	for who: String in record["residents"]:
		if not who.begins_with("companion:") and not str(production.worker(who).get("origin", "")).begins_with("companion:"):
			folk.append(who)
	if folk.is_empty():
		return
	folk.sort()
	record["to_spread"] = 0
	for i in folk.size():
		var share := gold / folk.size() + (1 if i < gold % folk.size() else 0)
		production.pay(folk[i], share, "the town's founding gold")
	_note(town, "its founding gold, %d, spread over %d residents" % [gold, folk.size()])


## Production.on_built: [param kind] in [param town] is up a level and
## standing; its trade's workshop opens and waiting residents are seated.
func _built(town: String, kind: String) -> void:
	if kind.begins_with(HUT_REPAIR):
		_hut_mended(kind.trim_prefix(HUT_REPAIR))
		return
	var record := _town(town)
	if kind.begins_with(ROOF):
		var index := int(kind.trim_prefix(ROOF))
		var mended := mend_roof.is_valid() and bool(mend_roof.call(town, index))
		_note(town, "a roof is mended" if mended else "a roof the carpenter came to was whole already")
		return
	if kind.begins_with(REPAIR):
		var repaired: Dictionary = record["buildings"].get(kind.trim_prefix(REPAIR), {})
		if not repaired.is_empty():
			repaired["state"] = STANDING
			repaired["since"] = now()
			repaired["job"] = 0
			_note(town, "the %s is repaired, at its %s stage" % [_said(str(repaired["kind"])), _stage(int(repaired["level"]))])
			building_changed.emit(town, str(repaired["kind"]))
			_stood(town, repaired, true)
			_seat(town)
		return
	var entry: Dictionary = record["buildings"].get(kind, {"kind": kind, "level": 0, "job": 0})
	entry["level"] = int(entry["level"]) + 1
	entry["state"] = STANDING
	entry["since"] = now()
	entry["job"] = 0
	record["buildings"][kind] = entry
	_note(town, "the %s stands at its %s stage" % [_said(kind), _stage(int(entry["level"]))])
	building_changed.emit(town, kind)
	_stood(town, entry, false)
	_seat(town)


## [param entry]'s level stands: those who gave toward it (its "by") are
## told (stood), and it keeps them as "built_by" for residents' talk (804
## amended, npc's facts) till its next level is begun.
func _stood(town: String, entry: Dictionary, repaired: bool) -> void:
	var by: Dictionary = entry.get("by", {})
	entry.erase("by")
	if by.is_empty():
		return
	entry["built_by"] = by
	stood.emit(town, str(entry["kind"]), by.duplicate(true), repaired)


## Credits [param player_id] with [param count] of [param what] (a raw, or
## "gold") given toward [param town]'s build [param kind] (a building
## kind, or REPAIR + one): kept on the building's entry as "by" {player_id:
## {what: count}} until it stands (804 amended, the build credit).
func credit_build(town: String, kind: String, player_id: String, what: String, count: int) -> void:
	if player_id.is_empty() or count <= 0 or not _towns.has(town):
		return
	var entry: Dictionary = _towns[town]["buildings"].get(kind.trim_prefix(REPAIR), {})
	if entry.is_empty():
		return
	var theirs: Dictionary = entry.get_or_add("by", {}).get_or_add(player_id, {})
	theirs[what] = int(theirs.get(what, 0)) + count


## Seats [param town]'s residents who have no workshop at one of their
## trade: a free one if there is, a new one if their trade's building
## stands (or needs none); otherwise they wait, and say so once.
func _seat(town: String) -> void:
	var record := _town(town)
	for who: String in record["residents"]:
		var worker := production.worker(who)
		if worker.is_empty() or _seated(who):
			continue
		var trade: String = worker["trades"][0]
		var kind := kind_for(trade)
		if not kind.is_empty() and not allows({"trade": trade, "town": town}):
			var waiting := "%s the %s waits for a %s" % [worker["name"], trade.replace("_", " "), kind]
			if not log_of(town).any(func(line: Dictionary) -> bool: return line["what"] == waiting):
				_note(town, waiting)
			continue
		var shop_id := "%s:%s" % [town, kind if not kind.is_empty() else trade]
		if production.workshop(shop_id).is_empty():
			production.add_workshop(shop_id, trade, town)
		# 915: a bench whose holder is away (not sick) goes to one of its trade who is here; the holder,
		# back, is seated when a bench is free.
		var holder := str(production.workshop(shop_id)["worker"])
		if not holder.is_empty() and holder != who and not Production.off_work(worker) and _away_well(holder):
			production.unseat(shop_id)
			print("[towns] %s bench %s: its holder away, it goes to another of the trade" % [town, trade])
		if production.workshop(shop_id)["worker"] == "" and production.assign(shop_id, who):
			_note(town, "%s the %s works at %s" % [worker["name"], trade.replace("_", " "), shop_id])


## The bench audit (915, the coordinator's (a)), each town's turn. A companion resident's sick mark
## follows her sickness (Townsfolk.sickness_of: before 915 her sickness was never stored, so the mark
## never ended, and Umbrage's carpenter, in town, never bid from 10-20 to 11-13). Since 915 amended
## (1) every resident's mark follows their sickness, companions away or not (hers read from her
## player's card while she is out): a companion taken out sick whose sickness ended in the party kept
## the town's mark, and a resident's mark left by an older build had nothing to end it (Umbrage's cook
## read sick at every boot of 11-14 with no case behind it); a sick holder keeps the bench, so its trade
## did no work for nothing. A mark with nothing behind it is cleared with a journal line (the town, the
## trade, the step; no name). A bench whose
## holder is no worker is cleared; a bench's job that is not a job being worked there by its own
## worker is cleared; a bench whose holder is away (not sick) while one of its trade here sits
## unseated passes to them (_seat). Each bench's line, no names, at its first turn after a boot, and
## the town's benches again whenever the audit acts there.
func _bench_audit(town: String) -> void:
	var record := _town(town)
	var acted := false
	for who: String in record["residents"]:
		var worker := production.worker(who)
		if worker.is_empty():
			continue
		var sick := not Townsfolk.sickness_of(production, who).is_empty()
		if bool(worker.get("sick", false)) == sick:
			continue
		production.set_sick(who, sick)
		acted = true
		if not sick:
			print("[towns] %s bench %s: a sick mark with no sickness behind it cleared, step %d" % [town, str((worker.get("trades", ["none"]) as Array).front()), now()])
		elif who.begins_with(Townsfolk.COMPANION):
			print("[towns] %s: a companion's sick mark set, as her sickness" % town)
		else:
			print("[towns] %s bench %s: a sick mark set, as the sickness, step %d" % [town, str((worker.get("trades", ["none"]) as Array).front()), now()])
	var reseat := false
	for shop_id: String in production.workshop_ids(town):
		var shop := production.workshop(shop_id)
		var holder := str(shop["worker"])
		if not holder.is_empty() and production.worker(holder).is_empty():
			production.unseat(shop_id)
			acted = true
			print("[towns] %s bench %s: its holder is gone; cleared" % [town, shop["trade"]])
		if production.clear_stale_job(shop_id):
			acted = true
			print("[towns] %s bench %s: its job was not being worked there; cleared" % [town, shop["trade"]])
		holder = str(production.workshop(shop_id)["worker"])
		if not holder.is_empty() and _away_well(holder) and _unseated_of(town, str(shop["trade"])) > 0:
			reseat = true
	if reseat:
		_seat(town)
		acted = true
	for shop_id: String in production.workshop_ids(town):
		if acted or not _bench_told.has(shop_id):
			_bench_told[shop_id] = true
			print(_bench_line(town, shop_id))


## Whether worker [param who] is away and not sick (915: a sick holder keeps the bench).
func _away_well(who: String) -> bool:
	var worker := production.worker(who)
	return bool(worker.get("away", false)) and not bool(worker.get("sick", false))


## How [param town]'s residents of [param trade] stand, for the day line's repair words (522
## amended (4)): "busy" if one is at work (away and sick none of them), else "away" if one is
## away and well, else "sick". Before, a queued repair with its wood in read "busy" whatever
## kept it: Umbrage's pasture read so for every day its carpenter was away.
func _builder_state(town: String, trade: String) -> String:
	var away := false
	for who: String in residents(town):
		var worker := production.worker(who)
		if worker.is_empty() or not trade in worker.get("trades", []):
			continue
		if not Production.off_work(worker):
			return "busy"
		away = away or _away_well(who)
	return "away" if away else "sick"


## How many of [param town]'s residents take a room: all but a stand-in (522 amended (4)).
func _housed(town: String) -> int:
	return residents(town).filter(func(who: String) -> bool: return not _town(town).get("stand_ins", {}).has(who)).size()


## 522 amended (4) (TASK 30: Umbrage's pasture, its repair queued with its wood in, waited from
## 11-19 to 12-08 on a carpenter away at his bench): a bench whose holder has been away, not
## sick, for build_wait.days while a build of its trade is queued in its town gets a stand-in, a
## worker of that trade named from the trade's names (else rescue.names) and seated by the bench
## audit as 915 seats one of the trade here; he keeps himself (Production.outside: nothing from
## the store, no rent) and takes no room (_housed). The holder back (away no longer), the stand-in
## takes no new work and goes once his job in hand is done, his purse left to the town's store,
## and the holder is seated again (_seat). A holder no longer the town's resident (gone for good)
## leaves the stand-in as its own: he stays, a newcomer of the town (origin "growth"). An away
## holder loaded with no since-step (a save from before this) counts as away since build_wait.days
## before the first look (the coordinator's ruling), so the first turn after the deploy seats one.
## The journal's lines name no one: the town, the trade, "a stand-in", the step.
func _stand_in(town: String) -> void:
	var wait := int(float(rules.get("build_wait", {}).get("days", 0)) * maxi(DayNight.day_steps, 1))
	var record := _town(town)
	var stands: Dictionary = record.get("stand_ins", {})
	if wait <= 0 and stands.is_empty():
		return
	for sid: String in _sorted_keys(stands):
		var holder := str(stands[sid])
		var trade := str((production.trades_of(sid) + [""])[0])
		if production.worker(sid).is_empty():
			stands.erase(sid)
			record["residents"].erase(sid)
			continue
		if not holder in record["residents"]:
			stands.erase(sid)
			production.set_origin(sid, "growth")
			production.set_leaving(sid, false)
			_log_only(town, "%s stays on as the town's %s" % [production.worker(sid)["name"], trade.replace("_", " ")])
			print("[towns] %s: a stand-in %s stays on, the holder gone, step %d" % [town, trade, now()])
			continue
		if _away_well(holder):
			production.set_leaving(sid, false)
			continue
		production.set_leaving(sid, true)
		var shop := production.workshop_of(sid)
		if not shop.is_empty() and int(production.workshop(shop)["job"]) != 0:
			continue
		var purse := int(production.worker(sid).get("purse", 0))
		if purse > 0:
			production.stockpile.deposit(town, "gold", purse, STAND_IN, "a stand-in's pay left to the town")
		_log_only(town, "%s, who stood in for the town's %s, moves on" % [production.worker(sid)["name"], trade.replace("_", " ")])
		production.remove_worker(sid)
		record["residents"].erase(sid)
		stands.erase(sid)
		print("[towns] %s: a stand-in %s goes, the holder back, step %d" % [town, trade, now()])
		# The holder back at the bench, said in the log only: he may have been out as a player's companion
		# (284 amended (2): no print names him).
		if not shop.is_empty() and str(production.workshop(shop)["worker"]).is_empty() and not _seated(holder) \
				and production.assign(shop, holder):
			_log_only(town, "%s the %s works at %s" % [production.worker(holder)["name"], trade.replace("_", " "), shop])
		_seat(town)
	if stands.is_empty():
		record.erase("stand_ins")
	else:
		record["stand_ins"] = stands
	# build_wait.stand_in false: none comes (a test world whose residents are parked away, resident_test).
	if wait <= 0 or not bool(rules.get("build_wait", {}).get("stand_in", true)):
		return
	for shop_id: String in production.workshop_ids(town):
		var shop := production.workshop(shop_id)
		var holder := str(shop["worker"])
		var trade := str(shop["trade"])
		if holder.is_empty() or not _away_well(holder) or holder in stands.values() or _unseated_of(town, trade) > 0 \
				or not _build_queued(town, trade):
			continue
		var since := production.away_since(holder)
		if since < 0:
			since = now() - wait  # Away with no since-step (a save from before 522 amended (4)): due at once.
			production.set_away_since(holder, since)
		if now() - since < wait:
			continue
		var names: Array = rules.get(trade, {}).get("names", rules.get("rescue", {}).get("names", ["Bran"]))
		var name := _free_name(town, names, absi(hash("%s/%s/stand_in" % [town, trade])))
		var sid := "%s_%s_stand_in" % [trade, town.replace("/", "_")]
		if not production.worker(sid).is_empty():
			sid = "%s_%d" % [sid, now()]
		if not production.add_worker(sid, name, [trade], town, STAND_IN):
			continue
		record["residents"].append(sid)
		stands[sid] = holder
		record["stand_ins"] = stands
		_log_only(town, "%s comes to stand in for the town's %s" % [name, trade.replace("_", " ")])
		print("[towns] %s: a stand-in %s comes, the holder away %d days, step %d" % [town, trade, (now() - since) / maxi(DayNight.day_steps, 1), now()])


## Whether a build of [param trade] is queued in [param town] (522 amended (4)).
func _build_queued(town: String, trade: String) -> bool:
	for id: int in production.jobs():
		var each := production.job(id)
		if str(each.get("kind", "")) == "build" and str(each.get("town", "")) == town and str(each.get("trade", "")) == trade \
				and str(each.get("state", "")) == "queued":
			return true
	return false


## A line in [param town]'s log with no journal print of it (522 amended (4): the log names the
## stand-in for the town's players; the journal's own line names nobody).
func _log_only(town: String, what: String) -> void:
	var record := _town(town)
	record["log"].append({"step": now(), "what": what})
	if record["log"].size() > LOG_SIZE:
		record["log"].pop_front()


## How many of [param town]'s residents of [param trade], here (not away or sick), have no bench (915).
func _unseated_of(town: String, trade: String) -> int:
	return _town(town)["residents"].filter(func(who: String) -> bool:
		var worker := production.worker(who)
		return not worker.is_empty() and str(worker["trades"][0]) == trade and not Production.off_work(worker) and not _seated(who)).size()


## A bench's state, no names (915): "[towns] <town> bench <trade>: holder present|away|sick|sick,
## away|none, job <n> <state>, unseated of the trade <k>" ("sick, away" both, 915 amended (1)).
func _bench_line(town: String, shop_id: String) -> String:
	var shop := production.workshop(shop_id)
	var worker := production.worker(str(shop["worker"]))
	var away := bool(worker.get("away", false))
	var holder := "none" if worker.is_empty() else ("sick, away" if away else "sick") if bool(worker.get("sick", false)) else "away" if away else "present"
	var job := int(shop["job"])
	return "[towns] %s bench %s: holder %s, job %d %s, unseated of the trade %d" % [town, shop["trade"], holder, job,
		str(production.job(job).get("state", "none")) if job != 0 else "-", _unseated_of(town, str(shop["trade"]))]


## Orders a repair of [param town]'s first damaged building with none
## ordered (rules' raids repair share of its cost and time at its level, no
## experience): true if it did.
func _repair(town: String) -> bool:
	var kinds: Dictionary = rules.get("buildings", {})
	var share := float(rules.get("raids", {}).get("repair", {}).get("share", 0.5))
	var record := _town(town)
	var names: Array = record["buildings"].keys()
	names.sort()
	for kind: String in names:
		var entry: Dictionary = record["buildings"][kind]
		if not entry["state"] in [DAMAGED, DISREPAIR] or int(entry["job"]) != 0 or not kinds.has(kind):
			continue
		var spec: Dictionary = kinds[kind]
		var level := maxi(int(entry["level"]), 1)
		var cost := {}
		for what: String in spec.get("cost", {}):
			var amount := ceili(int(spec["cost"][what]) * level * share)
			if amount > 0:
				cost[what] = amount
		var by := str(spec.get("built_by", ""))
		if by.is_empty():
			_built(town, REPAIR + kind)
			return true
		entry["job"] = production.order_build(town, REPAIR + kind, by, cost, maxi(ceili(int(spec.get("steps", 1)) * level * share), 1))
		_note(town, "the %s is to be repaired" % kind)
		return true
	return false


# --- The town's memory, npc's lawspeaker (npc's decision, economy's side) ------------

## [param town]'s memory: npc's log, kept as it is ({id, tier, text,
## said_by, holders, spread, tags, ruling...}); a deep copy, [] for none.
func memory(town: String) -> Array:
	return (_towns.get(town, {}).get("memory", []) as Array).duplicate(true)


## [param town]'s memory set to [param log], saved with the town as it is.
func set_memory(town: String, log: Array) -> void:
	_town(town)["memory"] = log.duplicate(true)


## [param town]'s lawspeaker ({name, last_round, rulings}: npc's); {} for none.
func lawspeaker(town: String) -> Dictionary:
	return (_towns.get(town, {}).get("lawspeaker", {}) as Dictionary).duplicate(true)


func set_lawspeaker(town: String, record: Dictionary) -> void:
	_town(town)["lawspeaker"] = record.duplicate(true)


# --- Held for their owners (decision 434) ------------------------------------------

## The things [param town] holds for [param owner] (a carrier key) at its
## temple: blessed, waiting to be collected. Uids, oldest first.
func held(town: String, owner: String) -> Array[int]:
	var out: Array[int] = []
	out.assign(_towns.get(town, {}).get("held_for", {}).get(owner, []))
	return out


## Every owner [param town] holds something for.
func held_owners(town: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_towns.get(town, {}).get("held_for", {}).keys())
	out.sort()
	return out


## [param uid] is no longer held for [param owner] at [param town] (they
## took it). Whether it was.
func release_held(town: String, owner: String, uid: int) -> bool:
	var held_for: Dictionary = _towns.get(town, {}).get("held_for", {})
	if not uid in held_for.get(owner, []):
		return false
	held_for[owner].erase(uid)
	if held_for[owner].is_empty():
		held_for.erase(owner)
	return true


## A thing handed in is done (Production.work_done): held at the town's
## temple for whoever it was done for, however long they are away.
func _on_work_done(job: Dictionary) -> void:
	var town := str(job.get("town", ""))
	var owner := str(job.get("for", ""))
	var uid := int(job.get("worked_on", 0))
	if town.is_empty() or owner.is_empty() or uid == 0:
		return
	var record := _town(town)
	record["held_for"] = record.get("held_for", {})
	if not record["held_for"].has(owner):
		record["held_for"][owner] = []
	record["held_for"][owner].append(uid)
	var where := "temple" if job.get("effect") == "bless" else "forge"
	production.book().place(uid, "%s:%s" % [where, town])
	production.book().note(uid, "held", "at %s's %s for %s, %s by %s" % [town, where, owner, job.get("effect", ""), job.get("by", "")])
	# Voice's words (the store window calls the service "Remaking").
	var done: String = {"bless": "blessed", "reforge": "remade"}.get(str(job.get("effect", "")), "worked on")
	if bool(job.get("failed", false)):
		done = "could not remake"
	_note(town, "%s %s a %s; it waits to be fetched" % [job.get("by", "someone"), done, Items.name_of(production.book().id_of(uid))])


# --- Rescues (decision 428) ---------------------------------------------

## Camp [param camp] (a Holdings place) went from [param from] to
## [param to] (Holdings.place_taken): taken by the town or freed of its
## holder, everyone it held comes home (each town's captives held there,
## through note_rescue) and so do the strangers it held, to the town
## home_of names, each a resident of their trade. Taken by another
## hostile faction: nothing yet.
func camp_taken(camp: String, _from: String, to: String) -> void:
	if to != Stockpile.TOWN and to != Factions.NOBODY:
		return
	free_held(camp)
	var names: Array[String] = []
	names.assign(_towns.keys())
	names.sort()
	for town in names:
		var record := _town(town)
		var strangers: Dictionary = record.get("strangers", {})
		if not strangers.has(camp):
			continue
		var home := str(home_of.call(camp)) if home_of.is_valid() else town
		for each: Dictionary in strangers[camp]:
			if note_rescue(home if not home.is_empty() else town, str(each["id"]), str(each["name"]), str(each["trade"]), "camp:%s" % camp):
				_note(home if not home.is_empty() else town, "%s the %s was held at %s" % [each["name"], str(each["trade"]).replace("_", " "), camp])
		strangers.erase(camp)
		record["restock"] = record.get("restock", {})
		record["restock"][camp] = now() + int(float(rules.get("rescue", {}).get("restock_days", 5)) * maxi(DayNight.day_steps, 1))


## Every captive held by [param holder] (a camp's place id, or a raid
## group's id while it carries them) freed home to their town, through
## note_rescue: maps calls it for a group that breaks up on the way. The
## ids freed.
func free_held(holder: String) -> Array[String]:
	var out: Array[String] = []
	var names: Array[String] = []
	names.assign(_towns.keys())
	names.sort()
	for town in names:
		for held: Dictionary in _town(town)["captives"].duplicate():
			if str(held.get("held_by", "")) == holder 					and note_rescue(town, str(held["id"]), str(held["name"]), str(held["trade"]), str(held.get("origin", ""))):
				out.append(str(held["id"]))
	return out


## [param town]'s strangers held at camps, {camp id: [{id, name, trade}]}.
func strangers(town: String) -> Dictionary:
	return _towns.get(town, {}).get("strangers", {}).duplicate(true)


## Each hostile camp with nobody held for its home town gets rules'
## rescue.per_camp strangers once its restock time is past: a trade drawn
## by the camp and how many it has held, by rescue.trades' weights, times
## rescue.lacking for a trade the town has nobody of yet.
func _stock_camps() -> void:
	if not camps.is_valid():
		return
	var rule: Dictionary = rules.get("rescue", {})
	for camp: Dictionary in camps.call():
		var id := str(camp["id"])
		var town := str(home_of.call(id)) if home_of.is_valid() else ""
		if town.is_empty():
			continue
		var record := _town(town)
		var held: Dictionary = record.get("strangers", {})
		if held.has(id) or now() < int(record.get("restock", {}).get(id, 0)):
			continue
		var made: Array = []
		var count := int(record.get("strangers_made", 0))
		for i in int(rule.get("per_camp", 1)):
			count += 1
			var draw := RandomNumberGenerator.new()
			draw.seed = hash("%s/%s/%d" % [town, id, count])
			var trade := _draw_trade(town, draw)
			var names_list: Array = rule.get("names", ["Someone"])
			var name := str(names_list[draw.randi_range(0, names_list.size() - 1)])
			made.append({"id": "%s_%s_%d" % [trade, town.replace("/", "_"), count], "name": name, "trade": trade})
		record["strangers_made"] = count
		held[id] = made
		record["strangers"] = held


func _draw_trade(town: String, draw: RandomNumberGenerator) -> String:
	var rule: Dictionary = rules.get("rescue", {})
	var weights: Dictionary = rule.get("trades", {"carpenter": 1})
	var have := {}
	for who in residents(town):
		for trade: String in production.worker(who).get("trades", []):
			have[trade] = true
	var names: Array = weights.keys()
	names.sort()
	var total := 0.0
	var each_weight: Array[float] = []
	for trade: String in names:
		var weight := float(weights[trade]) * (1.0 if have.has(trade) else float(rule.get("lacking", 3)))
		each_weight.append(weight)
		total += weight
	var roll := draw.randf() * total
	for i in names.size():
		roll -= each_weight[i]
		if roll < 0.0:
			return str(names[i])
	return str(names[-1])


# --- Farms (decision 449) -------------------------------------------------------------

## The season length economy.json's season-bound yields are set for (533).
const SEASON_DAYS_RULED := 7.0

## What a season's yields are scaled by (decision 533, environment's
## longer seasons): the season's days over the 7 economy.json's crop.harvest,
## crop.roots and flock.wool are set for, so a day's food and wool stay
## the same whatever the season's length (7 days: 1; 14: 2).
static func season_scale() -> float:
	return float(maxi(Season.season_days, 1)) / SEASON_DAYS_RULED


## [param town]'s crop this year ({} with no field): {stage ("" | "sown" |
## "harvested" | "rotted"), growth, worked (steps sowing or harvesting),
## season (the last seen), roots (dug this winter), at}.
func crop(town: String) -> Dictionary:
	return _towns.get(town, {}).get("crop", {}).duplicate()


## How [param town]'s field looks (decision 457; art-kit's state
## parts): "sown" in spring once sown, "growing" in summer ("flattened" for
## a day after a storm flattened it), "ripe" in autumn till brought in, ""
## otherwise (unsown, harvested, rotted, winter, no field).
func crop_look(town: String) -> String:
	var crop_now: Dictionary = _towns.get(town, {}).get("crop", {})
	if crop_now.get("stage") != "sown":
		return ""
	match str(crop_now.get("season", "")):
		"spring":
			return "sown"
		"summer":
			var flattened := int(crop_now.get("flattened", -1))
			return "flattened" if flattened >= 0 and now() - flattened < maxi(DayNight.day_steps, 1) else "growing"
		"autumn":
			return "ripe"
	return ""


## Whether [param town]'s farmer's work counts toward its crop now (566
## amended, npc's hoe): its field standing (or building), the farm manned
## and its site held, and spring or summer with the crop unsown (449 amended
## (1)) or autumn with it sown, as _crop works it.
func field_work(town: String) -> bool:
	if int(building(town, "field").get("level", 0)) < 1 or building(town, "field").get("state") not in [STANDING, BUILDING]:
		return false
	if not production.manned("%s:field" % town) or not production.site_works(town, "farmer"):
		return false
	var crop_now: Dictionary = _towns.get(town, {}).get("crop", {})
	var season := Season.name_at(now())
	var stage := str(crop_now.get("stage", ""))
	match season:
		"spring":
			return stage == "" or str(crop_now.get("season", "")) != season  # A new year's, before _crop clears last year's.
		"summer":
			return stage == ""  # 449 amended (1): sown late, while it is unsown.
		"autumn":
			return stage == "sown"
	return false


## The year's crop moved on to now (Season.name_at): sown in spring by the
## farmer's sow_steps of work, or in summer while unsown (449 amended (1), Jeff
## 11-13: "the later it's sown the smaller the crop", from the growth alone: a
## summer-sown crop grows only the summer days left); in summer growth a day, clamp(base + rain x
## the day's rain, least, most) / season_days, each storm flattening it
## (by half) with chance flatten; in autumn brought in by his
## harvest_steps of work as harvest x the field's level x growth food,
## rotting if not by winter; in winter roots x level food, dug once. A
## season passed by with no farmer leaves the crop as it is.
func _crop(town: String) -> void:
	var level := int(building(town, "field").get("level", 0))
	if level < 1 or building(town, "field").get("state") not in [STANDING, BUILDING]:
		return
	var rule: Dictionary = rules.get("crop", {})
	var record := _town(town)
	var at := now()
	var crop_now: Dictionary = record.get("crop", {"stage": "", "growth": 0.0, "worked": 0, "season": "", "roots": false, "at": at, "flattened": -1})
	record["crop"] = crop_now
	var since := maxi(at - int(crop_now["at"]), 0)
	crop_now["at"] = at
	var season := Season.name_at(at)
	if season != crop_now["season"]:
		_crop_turn(town, crop_now, str(crop_now["season"]), season)
		crop_now["season"] = season
	# Only while the town holds its farm, if it has one (decision 521).
	var farming := production.manned("%s:field" % town) and production.site_works(town, "farmer")
	match season:
		"spring":
			if crop_now["stage"] == "" and farming:
				crop_now["worked"] = int(crop_now["worked"]) + since
				if int(crop_now["worked"]) >= int(rule.get("sow_steps", 3000)):
					crop_now["stage"] = "sown"
					crop_now["worked"] = 0
					_note(town, "the field is sown")
		"summer":
			# 449 amended (1): a field not sown in spring may be sown in summer; it grows from the
			# next step on, the summer days left (no sowing in autumn).
			if crop_now["stage"] == "" and farming:
				crop_now["worked"] = int(crop_now["worked"]) + since
				if int(crop_now["worked"]) >= int(rule.get("sow_steps", 3000)):
					crop_now["stage"] = "sown"
					crop_now["worked"] = 0
					_note(town, "the field is sown")
				since = 0
			if crop_now["stage"] == "sown" and since > 0:
				var days := float(since) / maxi(DayNight.day_steps, 1)
				var fell := float(rain.call(town, float(at - since), float(at))) if rain.is_valid() else 0.0
				var growth: Dictionary = rule.get("growth", {})
				var per_day := clampf(float(growth.get("base", 0.7)) + float(growth.get("rain", 3.0)) * fell / maxf(days, 0.0001),
					float(growth.get("least", 0.4)), float(growth.get("most", 1.3)))
				crop_now["growth"] = float(crop_now["growth"]) + per_day * days / maxi(Season.season_days, 1)
				if storms.is_valid():
					for storm: Dictionary in storms.call(town, float(at - since), float(at)):
						if Weather._unit("%s:%s:crop" % [storm["id"], town]) < float(rule.get("flatten", 0.5)):
							crop_now["growth"] = float(crop_now["growth"]) * 0.5
							crop_now["flattened"] = at  # For the field's look later: "flattened".
							_note(town, "a storm flattened half the crop")
		"autumn":
			if crop_now["stage"] == "sown" and farming:
				crop_now["worked"] = int(crop_now["worked"]) + since
				if int(crop_now["worked"]) >= int(rule.get("harvest_steps", 3000)):
					var food := roundi(float(rule.get("harvest", 150)) * season_scale() * level * float(crop_now["growth"]))
					# Only what the store took is in (449 amended (2), the box's 120 roots of 11-15: a refused
					# delivery was printed as stored): refused, the crop stays in the field for the next turn.
					if production.deliver_to(town, production.worker_at("%s:field" % town), "food", food, "harvest", "the harvest"):
						crop_now["stage"] = "harvested"
						crop_now["worked"] = 0
						crop_now.erase("refused")
						_note(town, "the harvest is in: %d food" % food)
						record["harvests"] = int(record.get("harvests", 0)) + 1
					elif not bool(crop_now.get("refused", false)):
						crop_now["refused"] = true
						_note(town, "the store could not take the harvest: %d food left in the field" % food)
		"winter":
			if not bool(crop_now["roots"]) and farming:
				var roots := roundi(float(rule.get("roots", 20)) * season_scale()) * level
				# 449 amended (2): dug only once the store took them; refused, they wait in the ground for the next turn.
				if production.deliver_to(town, production.worker_at("%s:field" % town), "food", roots, "roots", "roots dug in winter"):
					crop_now["roots"] = true
					crop_now.erase("refused")
					_note(town, "roots dug: %d food" % roots)
					record["harvests"] = int(record.get("harvests", 0)) + 1  # A crop too (652 amended): the first may be the roots.
				elif not bool(crop_now.get("refused", false)):
					crop_now["refused"] = true
					_note(town, "the store could not take the roots: %d food left in the ground" % roots)


## When [param town]'s field's look changed, building_changed for it: Main
## sends the town's buildings ("town"), the look with them.
func _crop_shown(town: String) -> void:
	var record: Dictionary = _towns.get(town, {})
	if not record.has("crop"):
		return
	var look := crop_look(town)
	if look != str(record["crop"].get("look", "")):
		record["crop"]["look"] = look
		building_changed.emit(town, "field")


## A season ended for [param town]'s crop: a crop not brought in by winter
## rots; a new year's spring starts bare.
func _crop_turn(town: String, crop_now: Dictionary, was: String, now_season: String) -> void:
	if now_season == "winter" and crop_now["stage"] == "sown" and was != "":
		crop_now["stage"] = "rotted"
		_note(town, "the crop rotted in the field")
	if now_season == "spring":
		crop_now["stage"] = ""
		crop_now["growth"] = 0.0
		crop_now["worked"] = 0
		crop_now["roots"] = false


## A town's own farmer (WALKIN; Jeff 11-13: "first farmer doesnt need a rescue at all,
## just farmhands or further farmers as the town grows"): never sought, he walks in.
## A town with no field standing (613 amended (5): planned, half-built, damaged, in
## disrepair, a ruin or gone to the wild count as none) and no farmer gets one at once;
## home, he is an unseated resident and the town plans its field for him (choose), its
## first field costing no experience (xp_price). A town whose field stands with no farmer (his death)
## gets the next once it has stood growth_days without one. crop.walks_in false (a test
## world watching fixed bodies) leaves only the second.
func _farmer_comes(town: String) -> void:
	var house := building(town, "field")
	var rule: Dictionary = rules.get("crop", {})
	# A field not STANDING is none here, one being raised included (613 amended (5)'s ruling; not _stands).
	if rules.get("buildings", {}).has("field") and not (int(house.get("level", 0)) >= 1 and house.get("state") == STANDING) and not _has_trade(town, WALKS_IN) \
			and bool(rule.get("walks_in", true)):
		_farmer_walks_in(town, rule)
		return
	if int(house.get("level", 0)) < 1 or house.get("state") != STANDING:
		return
	if _has_trade(town, "farmer"):
		return
	var record := _town(town)
	var waiting_since := int(record.get("farmer_wanted", -1))
	if waiting_since < 0:
		record["farmer_wanted"] = now()
		return
	if now() - waiting_since < int(float(rule.get("growth_days", 5)) * maxi(DayNight.day_steps, 1)):
		return
	record.erase("farmer_wanted")
	_farmer_walks_in(town, rule)


## The trade a town never seeks (WALKIN): its own farmer walks in (_farmer_comes). One
## sought in a world saved before, word out for him, comes in at once (_own_way_in).
const WALKS_IN := "farmer"


## [param town]'s next farmer, named by the town and the count come (crop
## names), moved in by growth (WALKIN: never sought, whatever sought.trades says).
func _farmer_walks_in(town: String, rule: Dictionary) -> void:
	var record := _town(town)
	var count := int(record.get("farmers_came", 0)) + 1
	record["farmers_came"] = count
	var names: Array = rule.get("names", ["Tam"])
	var name := _free_name(town, names, absi(hash("%s/%d" % [town, count])))
	var id := "farmer_%s_%d" % [town.replace("/", "_"), count]
	_move_in(town, id, name, WALKS_IN, "%s the farmer comes to work the field" % name)


# --- Sheep and wool (decision 500) ---------------------------------------------------

## The hill herders (decision 640, economy's side; Jeff: "herders exist as
## people"): each Holdings place whose key is one of rules' herder.places
## (the hills' refuges) is a herder's holding of its own, as a healer's hut
## is. One with no herder gets one, "<trade>:<place>", once it has stood
## herder.growth_days, with herder.start sheep of their own (the place's
## "sheep" in the stockpile, held by nobody). Each spring their drove lambs
## as the town's flock does, toward herder.most. Every herder.every days,
## home, the herder walks all but herder.keep down to the town they sell to
## (drove_town): the fold's count drops at once, they are away
## herder.walk_steps, and what the town didn't buy (drove: its treasury
## pays, never owes) comes home with them.
func _herders_turn() -> void:
	var rule: Dictionary = rules.get("herder", {})
	if rule.is_empty() or production.holdings == null:
		return
	var at := now()
	var day := maxi(DayNight.day_steps, 1)
	var trade := str(rule.get("trade", "herder"))
	var stock := production.stockpile
	for id in production.holdings.all_places():
		var place := production.holdings.place(id)
		if str(place.get("key", "")) not in rule.get("places", []):
			continue
		if not _herders.has(id):
			_herders[id] = {"since": at, "season": "", "lambs": 0.0, "next": 0, "back": 0, "unsold": 0}
		var herd: Dictionary = _herders[id]
		var who := "%s:%s" % [trade, id]
		if production.worker(who).is_empty():
			if at - int(herd["since"]) < float(rule.get("growth_days", 3)) * day:
				continue
			var names: Array = rule.get("names", [])
			var name := str(names[absi(hash(id)) % names.size()]) if not names.is_empty() else trade.capitalize()
			production.add_worker(who, name, [trade], id, str(place.get("area", "")))
			stock.deposit(id, "sheep", int(rule.get("start", 4)), name, "a drove of their own")
			herd["next"] = at + int(float(rule.get("every", 3)) * day)
			print(World.masked("[towns] %s the %s keeps %s, %d sheep" % [name, trade, id, stock.count(id, "sheep")]))
			folds_changed.emit(id)
			continue
		if bool(production.worker(who).get("away", false)):
			if at < int(herd["back"]):
				continue
			production.set_away(who, false)
			herd.erase("buyer")
			if int(herd["unsold"]) > 0:
				stock.deposit(id, "sheep", int(herd["unsold"]), str(production.worker(who)["name"]), "home unsold")
				herd["unsold"] = 0
			folds_changed.emit(id)
		var season := Season.name_at(at)
		if season != str(herd["season"]):
			if season == "spring" and not str(herd["season"]).is_empty():
				var count := float(stock.count(id, "sheep"))
				var lambs := float(herd["lambs"]) + maxf(count * float(rule.get("lambs", 0.6)) * (1.0 - count / maxf(float(rule.get("most", 8)), 1.0)), 0.0)
				var born := floori(lambs)
				herd["lambs"] = lambs - born
				if born > 0:
					stock.deposit(id, "sheep", born, str(production.worker(who)["name"]), "lambs")
					folds_changed.emit(id)
			herd["season"] = season
		if at < int(herd["next"]):
			continue
		herd["next"] = at + int(float(rule.get("every", 3)) * day)
		var count := stock.count(id, "sheep") - int(rule.get("keep", 2))
		var buyer := drove_town(id)
		if count < 1 or buyer.is_empty() or not drove.is_valid():
			continue
		stock.take(id, "sheep", count, "driven to %s" % buyer)
		var sold := int(drove.call(buyer, who, count, int(rule.get("food", 2))))
		herd["unsold"] = count - sold
		herd["buyer"] = buyer  # Where they are while away (npc's body stands at its store).
		herd["back"] = at + int(rule.get("walk_steps", 3000))
		production.set_away(who, true)
		print(World.masked("[towns] %s drives %d sheep to %s, sells %d" % [production.worker(who)["name"], count, buyer, sold]))
		folds_changed.emit(id)


## Whether [param id] is a town and not a holding with workers of its own
## (a herder's fold, a healer's hut: their workers' "town" is the place,
## so a record may be made for it): any id Holdings doesn't know (a test's
## town), or one it knows as a stockpile.
func is_town(id: String) -> bool:
	if production.holdings == null:
		return true
	var place := production.holdings.place(id)
	return place.is_empty() or str(place.get("kind", "")) == "stockpile"


## The town herder place [param id]'s drove goes to: one whose butchery
## stands and whose store holds under butcher.from sheep, in the place's
## own area first, then by id; "" for none.
func drove_town(id: String) -> String:
	var area := str(production.holdings.place(id).get("area", "")) if production.holdings != null else ""
	var under := int(rules.get("butcher", {}).get("from", 8))
	var towns: Array = _towns.keys().filter(func(town: String) -> bool:
		return is_town(town) and _stands(town, "butchery") and production.stockpile.count(town, "sheep") < under)
	towns.sort_custom(func(a: String, b: String) -> bool:
		var near_a := str(production.holdings.place(a).get("area", "")) == area if production.holdings != null else false
		var near_b := str(production.holdings.place(b).get("area", "")) == area if production.holdings != null else false
		return near_a and not near_b or near_a == near_b and a < b)
	return str(towns[0]) if not towns.is_empty() else ""


## The town herder place [param id] answers to (decision 761: the keep-the-
## balance quest's town, the one its wolves come to): its drove's
## (drove_town), else the town store nearest it ([param routes] as
## Holdings.nearest walks them; none, its own area's by the crow), else the
## first town by id; "" only in a world with no town.
func fold_town(id: String, routes: WorldRoutes = null) -> String:
	var town := drove_town(id)
	if not town.is_empty() or production.holdings == null:
		return town
	var place := production.holdings.place(id)
	for near: String in production.holdings.ranked(["stockpile"] as Array[String], str(place.get("area", "")),
			place.get("cell", Vector2i.ZERO), routes):
		if is_town(near):
			return near
	var ids: Array = _towns.keys().filter(func(each: String) -> bool: return each != id and is_town(each))
	ids.sort()
	return str(ids[0]) if not ids.is_empty() else ""


## The herders' folds in [param area_name] (every area: ""): place id ->
## its sheep at home (640, the "folds" message).
func folds(area_name := "") -> Dictionary:
	var out := {}
	for id: String in _herders:
		if area_name.is_empty() or production.holdings != null and str(production.holdings.place(id).get("area", "")) == area_name:
			out[id] = production.stockpile.count(id, "sheep")
	return out


## [param town]'s flock ({} for none; Jeff: "sheep and wool yes"): {count
## (a float: lambs come in parts), season (the last seen), sheared (this
## season), worked (steps shearing)}. The count is the sheep there are, the
## source for drawn sheep at the pasture.
func flock(town: String) -> Dictionary:
	return _towns.get(town, {}).get("flock", {}).duplicate()


## The flock moved on to now: each spring lambs, count x flock.lambs x (1 -
## count / room), room flock.per_level a level of a standing pasture (the
## shepherd's own start with none); in spring and in autumn, once each, the
## shepherd at the pasture works shear_steps and the flock's wool (count x
## flock.wool) goes to the store, bought from him (Production.deliver_to).
## A season passed by with nobody at the pasture is not sheared.
func _flock_turn(town: String) -> void:
	var record := _town(town)
	if not record.has("flock"):
		return
	var rule: Dictionary = rules.get("flock", {})
	var flock_now: Dictionary = record["flock"]
	var at := now()
	var since := maxi(at - int(flock_now.get("at", at)), 0)
	flock_now["at"] = at
	var season := Season.name_at(at)
	if season != str(flock_now.get("season", "")):
		if season == "spring" and str(flock_now.get("season", "")) != "":
			var house := building(town, "pasture")
			var levels := int(house.get("level", 0)) if house.get("state") in [STANDING, BUILDING] else 0
			var room := float(rule.get("per_level", 12)) * levels if levels > 0 else float(rule.get("start", 6))
			var count := float(flock_now["count"])
			var lambs := maxf(count * float(rule.get("lambs", 0.5)) * (1.0 - count / maxf(room, 1.0)), 0.0)
			flock_now["count"] = count + lambs
			if floori(count + lambs) > floori(count):
				var born := floori(count + lambs) - floori(count)
				_note(town, "%s in the flock, %d sheep now" % ["a lamb" if born == 1 else "%d lambs" % born, floori(count + lambs)])
		flock_now["season"] = season
		flock_now["sheared"] = false
		flock_now["worked"] = 0
	if season not in ["spring", "autumn"] or bool(flock_now.get("sheared", false)) or not production.manned("%s:pasture" % town):
		return
	flock_now["worked"] = int(flock_now.get("worked", 0)) + since
	if int(flock_now["worked"]) < int(rule.get("shear_steps", 2000)):
		return
	var wool := floori(float(flock_now["count"]) * float(rule.get("wool", 1)) * season_scale())
	flock_now["sheared"] = true
	flock_now["worked"] = 0
	if wool > 0:
		production.deliver_to(town, production.worker_at("%s:pasture" % town), "wool", wool, "shearing", "the %s shearing" % season)
		_note(town, "the flock is sheared: %d wool" % wool)
	if season == "autumn":
		_cull(town, flock_now)


## The autumn cull (decision 590: Jeff's "the herder, the butcher, the cook
## - its a supply chain"): with a butcher in town, the shepherd drives the
## flock down to butcher.keep of the pasture's room, the culled sheep into
## the store live ("sheep"), delivered at its price.
func _cull(town: String, flock_now: Dictionary) -> void:
	var rule: Dictionary = rules.get("butcher", {})
	var trade := str(rule.get("trade", "butcher"))
	if rule.is_empty() or not residents(town).any(func(who: String) -> bool: return trade in production.worker(who).get("trades", [])):
		return
	var house := building(town, "pasture")
	var levels := int(house.get("level", 0)) if house.get("state") in [STANDING, BUILDING] else 0
	var room := float(rules.get("flock", {}).get("per_level", 12)) * levels if levels > 0 else float(rules.get("flock", {}).get("start", 6))
	var culled := floori(float(flock_now["count"]) - room * float(rule.get("keep", 0.5)))
	if culled < 1:
		return
	flock_now["count"] = float(flock_now["count"]) - culled
	production.deliver_to(town, production.worker_at("%s:pasture" % town), "sheep", culled, "culling", "the autumn cull")
	_note(town, "the shepherd culls %d sheep for the butcher, %d left in the flock" % [culled, floori(float(flock_now["count"]))])


## A town whose butchery stands (built once its flock reaches butcher.from:
## choose) with no butcher gets one, a newcomer, once it has stood
## butcher.growth_days without (decision 590).
func _butcher_comes(town: String) -> void:
	var rule: Dictionary = rules.get("butcher", {})
	var wanted: bool = not rule.is_empty() and _kept_for_trade(town, "butchery")
	_comes(town, str(rule.get("trade", "butcher")), wanted, float(rule.get("growth_days", 3)), rule.get("names", ["Hew"]), "butcher")


## The butcher at his manned butchery works the store's sheep: each
## butcher.steps of work one sheep becomes butcher.meat meat and
## butcher.hide hide, delivered into the store at their price (decision
## 590); the meat joins the hunter's in the one pool.
func _butcher(town: String) -> void:
	var rule: Dictionary = rules.get("butcher", {})
	var record := _town(town)
	var at := now()
	var since := maxi(at - int(record.get("butcher_at", at)), 0)
	record["butcher_at"] = at
	var shop := "%s:butchery" % town
	if rule.is_empty() or production.stockpile.count(town, "sheep") < 1 or not production.manned(shop):
		record["butcher_worked"] = 0
		return
	record["butcher_worked"] = int(record.get("butcher_worked", 0)) + since
	var steps := maxi(int(rule.get("steps", 900)), 1)
	var who := production.worker_at(shop)
	while int(record["butcher_worked"]) >= steps and production.stockpile.count(town, "sheep") >= 1:
		record["butcher_worked"] = int(record["butcher_worked"]) - steps
		production.stockpile.take(town, "sheep", 1, "butchered by %s" % production.worker(who).get("name", who))
		production.deliver_to(town, who, "meat", int(rule.get("meat", 3)), "butchering", "a sheep butchered")
		production.deliver_to(town, who, "hide", int(rule.get("hide", 1)), "butchering", "a sheep butchered")
		_note(town, "the butcher dresses a sheep: %d meat, %d hide" % [int(rule.get("meat", 3)), int(rule.get("hide", 1))])


## Whether [param town]'s field stands and has its farmer.
func _farmed(town: String) -> bool:
	var field := building(town, "field")
	return int(field.get("level", 0)) >= 1 and field.get("state") in [STANDING, BUILDING] 			and residents(town).any(func(who: String) -> bool: return "farmer" in production.worker(who).get("trades", []))


## Whether [param town]'s [param kind] stands (at least level 1), as allows reads it: one being
## raised to its next level (BUILDING) still stands at the level it has (522 amended (3): with the
## stall uncapped a town raises its buildings while a repair waits on ore, and a loom under its
## second stage turned its weaver away; a field under its second its farmer's crop and its farmer).
## Whether [param town]'s [param kind] is there for its trade to come to (566 amended (9), the coordinator's ruling
## 11-15: the trade comes back first, the walls after): built to a level and standing, being raised, damaged or in
## disrepair. A pasture that fell into disrepair for want of a shepherd (Umbrage's, the box, 11-15) still brings one,
## so "no shepherd, so it fell, so no shepherd" cannot close on itself; a ruin is none.
func _kept_for_trade(town: String, kind: String) -> bool:
	var house := building(town, kind)
	return int(house.get("level", 0)) >= 1 and house.get("state") in [STANDING, BUILDING, DAMAGED, DISREPAIR]


func _stands(town: String, kind: String) -> bool:
	var house := building(town, kind)
	return int(house.get("level", 0)) >= 1 and house.get("state") in [STANDING, BUILDING]


## A town whose pasture stands (built once its field is farmed: choose)
## with no shepherd gets one, a newcomer with flock.start sheep of their own
## (the town's flock from then), once it has stood flock.growth_days without
## (as a field gets its farmer).
func _shepherd_comes(town: String) -> void:
	var rule: Dictionary = rules.get("flock", {})
	var wanted: bool = not rule.is_empty() and _kept_for_trade(town, "pasture")
	_comes(town, str(rule.get("trade", "shepherd")), wanted, float(rule.get("growth_days", 3)), rule.get("names", ["Wat"]), "shepherd")


## A town whose loom stands (built once the store holds flock.weaver.wool
## wool: choose) with no weaver gets one, a newcomer, once it has stood
## flock.weaver.growth_days without; the weaver makes the bolt of cloth
## from wool (items' 500).
func _weaver_comes(town: String) -> void:
	var rule: Dictionary = rules.get("flock", {}).get("weaver", {})
	var wanted: bool = not rule.is_empty() and _kept_for_trade(town, "loom")
	_comes(town, str(rule.get("trade", "weaver")), wanted, float(rule.get("growth_days", 3)), rule.get("names", ["Joan"]), "weaver")


## A newcomer of [param trade] to [param town] while [param wanted] and the
## town has none, once it has been wanted [param days] days: named from
## [param names] by the town and the count come, moved in by growth. True
## the tick one comes.
func _comes(town: String, trade: String, wanted: bool, days: float, names: Array, key: String) -> bool:
	var record := _town(town)
	if not wanted or _has_trade(town, trade):
		record.erase("%s_wanted" % key)
		return false
	var waiting_since := int(record.get("%s_wanted" % key, -1))
	if waiting_since < 0:
		record["%s_wanted" % key] = now()
		return false
	if now() - waiting_since < int(days * maxi(DayNight.day_steps, 1)):
		return false
	var count := int(record.get("%ss_came" % key, 0)) + 1
	record["%ss_came" % key] = count
	record.erase("%s_wanted" % key)
	var name := _free_name(town, names, absi(hash("%s/%s/%d" % [town, key, count]))) if not names.is_empty() else trade.capitalize()
	var id := "%s_%s_%d" % [key, town.replace("/", "_"), count]
	return _arrive(town, id, name, trade, "%s the %s comes to %s" % [name, trade, town])


## A town with a workshop of a maker's trade (Items.TRADES) or of a
## building's built_by trade (the carpenter, who builds everything) and no
## resident of that trade (died, or turned to other work: npc's Pip, made
## Aldous's acolyte) gets one, a newcomer, once it has gone maker_comes.
## growth_days without (decision 552). Not while one of the trade is held
## captive: they may come back. One trade at a time, by name.
func _maker_comes(town: String) -> void:
	var rule: Dictionary = rules.get("maker_comes", {})
	if rule.is_empty():
		return
	var builders := {}
	for kind: String in rules.get("buildings", {}):
		builders[str(rules["buildings"][kind].get("built_by", ""))] = true
	var held: Array = _town(town).get("captives", []).map(func(each: Dictionary) -> String: return str(each.get("trade", "")))
	var trades := {}
	for id in production.workshop_ids(town):
		var trade := str(production.workshop(id)["trade"])
		if (trade in Items.TRADES or builders.has(trade)) and trade not in held:
			trades[trade] = true
	var names: Array = trades.keys()
	names.sort()
	for trade: String in names:
		# _comes forgets the wait once one of the trade is there.
		_comes(town, trade, true, float(rule.get("growth_days", 3)), rule.get("names", []), "%s_newcomer" % trade)


# --- The sought (decision 613) -------------------------------------------------------

## Whether [param town] has someone of [param trade]: a resident, or one
## sought for it (613: the town waits for them to be found).
func _has_trade(town: String, trade: String) -> bool:
	for each: Dictionary in _town(town).get("sought", {}).values():
		if str(each["trade"]) == trade:
			return true
	return has_resident(town, trade)


## Whether [param town] has a resident of [param trade] now: seated, not
## one still sought (npc's and buildings' ask: Umbrage's smithy lit only
## while it has a smith; one who dies leaves it cold, a town that starts
## with one is lit). Away on an errand still counts. The client reads it
## from Main's "town" message, which carries resident_trades.
func has_resident(town: String, trade: String) -> bool:
	return residents(town).any(func(who: String) -> bool: return trade in production.trades_of(who))


## The trades of [param town]'s residents, each once, sorted (the "town"
## message's "trades": the client's Main.town_has_trade).
func resident_trades(town: String) -> Array[String]:
	var out: Array[String] = []
	for who: String in residents(town):
		for trade: Variant in production.trades_of(who):
			if not str(trade) in out:
				out.append(str(trade))
	out.sort()
	return out


## [param trade]'s story (613 amended, Jeff: "every npc has their own
## place and story of how they got there"): rules' sought.trades row
## {place (maps' or dungeon's place key, or "camp"), where, holder (a
## faction, "" lost), band (enemy-ai's), story (lore's id), alt (a second
## variant, the same keys)}; {} for a trade lore has no story for yet.
func _story(trade: String) -> Dictionary:
	return rules.get("sought", {}).get("trades", {}).get(trade, {})


## Whether a newcomer of [param trade] is found rather than walks in (613,
## Jeff: "npcs for the town are found in the wilds, the hills, or forest,
## or under the castle in the dungeons. rescue and return to town"): maps'
## place_sought set and the trade has a story. A trade without one walks
## in meanwhile (the coordinator: an interim only).
func _seeking(trade: String) -> bool:
	return place_sought.is_valid() and not _story(trade).is_empty()


## A newcomer [param id] ([param name], of [param trade]) for
## [param town]: sought (613) when the trade's newcomers are found, else
## moved in by growth as before, the log saying [param line]. True when
## they are in town now.
func _arrive(town: String, id: String, name: String, trade: String, line: String) -> bool:
	if _seeking(trade):
		_seek(town, id, name, trade)
		return false
	return _move_in(town, id, name, trade, line)


## Newcomer [param id] ([param name], of [param trade]) moved into [param town] by
## growth, the log saying [param line]: a resident at once, seated if there is room.
## False if no worker could be made.
func _move_in(town: String, id: String, name: String, trade: String, line: String) -> bool:
	if not production.add_worker(id, name, [trade], town, "growth"):
		return false
	_town(town)["residents"].append(id)
	_note(town, line)
	_seat(town)
	_arrived(town, trade)
	return true


## What a newcomer of [param trade] brings to [param town] on coming:
## the shepherd his flock (500).
func _arrived(town: String, trade: String) -> void:
	var rule: Dictionary = rules.get("flock", {})
	var record := _town(town)
	if not rule.is_empty() and trade == str(rule.get("trade", "shepherd")) and not record.has("flock"):
		record["flock"] = {"count": float(rule.get("start", 6)), "season": Season.name_at(now()), "sheared": false, "worked": 0, "at": now()}
		_note(town, "the shepherd brings a flock of %d" % int(rule.get("start", 6)))


## [param town] wants one of [param trade]: [param id] ([param name]) is
## made a worker of the town away from day one (origin "sought": no work,
## meals, rent or wage, not a resident) and an entry kept until they are
## found and brought home (sought_home). A resident who wandered off
## ([param wandered], 613 amended) is the same worker made away again, their
## card, memory and purse kept, and "door" where they leave their note
## (Jeff: "a small note saying where they went" on their "door or shop"):
## the workshop they kept, else "inn" (their bed's); "" for one who never
## came. Placed by _sought_turn.
func _seek(town: String, id: String, name: String, trade: String, wandered := false) -> void:
	var record := _town(town)
	var door := ""
	if wandered:
		door = production.workshop_of(id)
		door = door if not door.is_empty() else "inn"
		record["residents"].erase(id)
	elif not production.add_worker(id, name, [trade], town, "sought"):
		return
	production.set_away(id, true)
	record["sought"] = record.get("sought", {})
	record["sought"][id] = {"id": id, "name": name, "trade": trade, "place": "", "where": "", "holder": "", "story": "",
		"since": now(), "next_try": now(), "freed_by": "", "tries": int(record.get("sought_tries", {}).get(trade, 0)), "wandered": wandered, "door": door}
	if not wandered:
		_note(town, "%s has no %s: word goes out for one" % [town, trade.replace("_", " ")])
	sought_changed.emit(town, id)


## [param town]'s sought entries: [{id, name, trade, place ("" not yet
## placed), where (the place's where-word: wilds, hills, forest,
## castle_dungeon, camp), holder (the faction holding them, "" lost),
## story (lore's id for this time out), since, next_try, freed_by (the
## player leading them home, ""), tries (times the trade was placed
## before), wandered (a resident who left, 613 amended)}].
func sought(town: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var record: Dictionary = _towns.get(town, {}).get("sought", {})
	var ids: Array = record.keys()
	ids.sort()
	for id: String in ids:
		out.append((record[id] as Dictionary).duplicate())
	return out


## Each sought one placed at a place [param exists] (entry -> bool) says is
## no longer there (613 amended (5), the coordinator's before the first
## rescue's flip: an entry from an older build whose refuge the map has
## lost can never be found): let go of where it was held and placed again
## by its story on its town's next turn, the word about it renewed then.
## One already being led home is left be. The count placed again (Main
## prints it at boot, a count, never a name).
func place_again(exists: Callable) -> int:
	var count := 0
	for town: String in _sorted_keys(_towns):
		var record: Dictionary = _towns[town].get("sought", {})
		for id: String in _sorted_keys(record):
			var entry: Dictionary = record[id]
			if str(entry.get("place", "")).is_empty() or not str(entry.get("freed_by", "")).is_empty() or bool(exists.call(entry)):
				continue
			_unhold(town, id)
			for key: String in ["place", "where", "holder", "story", "named"]:
				entry[key] = ""
			entry["next_try"] = now()
			count += 1
			sought_changed.emit(town, id)
	return count


## The sought entry [param id] with its "town", {} if none.
func sought_entry(id: String) -> Dictionary:
	for town: String in _towns:
		var record: Dictionary = _towns[town].get("sought", {})
		if record.has(id):
			var out: Dictionary = (record[id] as Dictionary).duplicate()
			out["town"] = town
			return out
	return {}


## Each turn for [param town]: a resident low too long wanders off
## (_wander_turn); an entry whose trade a resident now has (a stranger freed
## from a camp, say) and nobody leads home is dropped; an unplaced one past
## its next_try is placed by its trade's story: the first time out its own
## place, then its variants in turn (lore: "a second time out draws a
## different variant from the last where it can"). A place key is maps' or
## dungeon's (place_sought: {place, where}, or "" while it isn't laid:
## tried again a day on); "camp" is a hostile camp whose freed go home here
## (518's path: a captive held there, freed with the camp).
func _sought_turn(town: String) -> void:
	_wander_turn(town)
	var record := _town(town)
	if not record.has("sought"):
		return
	var ids: Array = record["sought"].keys()
	ids.sort()
	for id: String in ids:
		var entry: Dictionary = record["sought"][id]
		var trade := str(entry["trade"])
		if str(entry["freed_by"]).is_empty() and residents(town).any(func(who: String) -> bool: return trade in production.worker(who).get("trades", [])):
			_unhold(town, id)
			record["sought"].erase(id)
			if bool(entry.get("wandered", false)):
				production.set_away(id, false)  # Theirs is taken: back at the town, out of work, as a worker of it.
				record["residents"].append(id)
				_seat(town)
			else:
				production.remove_worker(id)
			_note(town, "%s has a %s again: the word for one is called off" % [town, trade.replace("_", " ")])
			sought_changed.emit(town, id)
			continue
		if _own_way_in(town, id, entry):
			continue
		if not str(entry["place"]).is_empty() or now() < int(entry["next_try"]):
			continue
		var story := _story(trade)
		var variants: Array = [story]
		if story.get("alt") is Dictionary and not (story["alt"] as Dictionary).is_empty():
			variants.append(story["alt"])
		var variant := {}
		# This time out's variant first; one that can't be placed now (no
		# camp holds for the town, a place not laid yet) gives way to the next.
		for k in (variants.size() if not story.is_empty() else 0):
			variant = variants[(int(entry.get("tries", 0)) + k) % variants.size()]
			if _place_variant(town, id, entry, variant):
				break
		if str(entry["place"]).is_empty():
			entry["holder"] = ""
			entry["next_try"] = now() + maxi(DayNight.day_steps, 1)
			continue
		entry["story"] = str(variant.get("story", ""))
		var tries: Dictionary = record.get("sought_tries", {})
		tries[trade] = int(tries.get(trade, 0)) + 1
		record["sought_tries"] = tries
		entry["tries"] = int(tries[trade])
		_note(town, "word is %s the %s was seen %s" % [entry["name"], trade.replace("_", " "), sought_where(entry, rules.get("sought", {}).get("joins", {}))])
		sought_changed.emit(town, id)


## Sought [param id] ([param entry]) of [param town] placed by the story's
## [param variant]: "camp" a hostile camp whose freed go home here, held
## there as a captive (518's path); else maps' or dungeon's place for its
## key (place_sought), held by its holder. False if it can't be now.
func _place_variant(town: String, id: String, entry: Dictionary, variant: Dictionary) -> bool:
	if str(variant.get("place", "")) == "camp":
		if not camps.is_valid():
			return false
		for camp: Dictionary in camps.call():
			var id_camp := str(camp["id"])
			if home_of.is_valid() and str(home_of.call(id_camp)) != town:
				continue
			entry["place"] = id_camp
			entry["where"] = "camp"
			entry["holder"] = str(camp["faction"])
			_town(town)["captives"].append({"id": id, "name": entry["name"], "trade": entry["trade"], "origin": "sought:%s" % id_camp,
				"purse": 0, "taken_at": now(), "by": entry["holder"], "held_by": id_camp})
			return true
		return false
	if not place_sought.is_valid():
		return false
	var found: Variant = place_sought.call(town, str(entry["trade"]), variant, id)
	if found is Dictionary and not str(found.get("place", "")).is_empty():
		entry["place"] = str(found["place"])
		entry["where"] = str(found.get("where", variant.get("where", "")))
		entry["named"] = str(found.get("named", ""))  # The refuge's map name (613 amended (3)): sought_where.
		entry["secret"] = bool(variant.get("secret", false))  # Lore's: its place never told (the smith's forge).
	elif found is String and not found.is_empty():
		entry["place"] = found
		entry["where"] = str(variant.get("where", ""))
		entry["named"] = ""
		entry["secret"] = bool(variant.get("secret", false))
	else:
		return false
	entry["holder"] = str(variant.get("holder", ""))
	return true


## Wandering off (613 amended; Jeff: "for replayablity sake they may wander
## off (get re-captured) if they run low on resources or funds"): a
## resident of a trade with a story is low while hungry (not on the dole),
## owed wages the town hasn't paid, or seated with work queued at their
## workshop and none going (waiting on stock); low past rules'
## sought.leave_days, they go back to their story's place, sought again as
## themselves (_seek wandered), the log saying so and the wandered signal
## for the words. Never a companion or one away (a captive, one being led
## home); one a town each sought.wander_every_days.
func _wander_turn(town: String) -> void:
	var rule: Dictionary = rules.get("sought", {})
	if not place_sought.is_valid() or rule.is_empty():
		return
	var record := _town(town)
	var low: Dictionary = record.get("low", {})
	record["low"] = low
	var day := maxi(DayNight.day_steps, 1)
	var due := int(float(rule.get("leave_days", 5)) * day)
	var leaving := ""
	for id: String in residents(town):
		var worker := production.worker(id)
		var trades: Array = worker.get("trades", [])
		if trades.is_empty() or _story(str(trades[0])).is_empty() or str(worker.get("origin", "")).begins_with("companion:") \
				or str(worker.get("origin", "")) == STAND_IN \
				or bool(worker.get("away", false)) or not _low(id, worker):
			low.erase(id)
			continue
		if not low.has(id):
			low[id] = now()
		elif now() - int(low[id]) >= due and leaving.is_empty():
			leaving = id
	var every := int(float(rule.get("wander_every_days", 1)) * day)
	if leaving.is_empty() or record.has("wandered_at") and now() - int(record["wandered_at"]) < every:
		return
	low.erase(leaving)
	record["wandered_at"] = now()
	var worker := production.worker(leaving)
	var trade := str(worker["trades"][0])
	_note(town, "%s the %s has gone, low too long; they say back where they were found" % [worker["name"], trade.replace("_", " ")])
	_seek(town, leaving, str(worker["name"]), trade, true)
	# Why they went (918): idle at a bench; never hunger, never wages now (918 amended (1)).
	_town(town)["sought"][leaving]["why"] = "bench"
	# For the box's journal only, never the town's log (release's ask, 11-14: a line that names why): the worker's
	# name as every [towns] line has it, no player's.
	print(World.masked("[towns] %s: %s the %s left for %s (owed %d), step %d" % [town, worker["name"], trade.replace("_", " "),
		_town(town)["sought"][leaving]["why"], int(worker.get("owed", 0)), now()]))
	_seat(town)
	wandered.emit(town, leaving)


## Whether worker [param id] ([param worker]) is low (613 amended): seated
## with work queued at their workshop and none of it going. Not hunger (918,
## Jeff 11-14: "dont punish town people for being hungry"): a hungry resident
## stays; nor owed wages (918 amended (1), the coordinator's ruling on the same
## words, 11-15): one the town owes stays and works, paid first as gold comes.
func _low(id: String, _worker: Dictionary) -> bool:
	var shop := production.workshop_of(id)
	if shop.is_empty():
		return false
	var queued := false
	for job_id: int in production.jobs():
		var job := production.job(job_id)
		if str(job.get("workshop", "")) != shop:
			continue
		if job.get("state") == "working":
			return false
		if job.get("state") == "queued":
			queued = true
	return queued


## The words for a sought's [param where] ("in the hills", "under the
## castle"), for the log and npc's officials.
static var _joins := {}  # sought.joins, read once (sought_where).


## Where sought [param entry] waits, as a rumour says it (613 amended (3), the
## coordinator's rulings, lore's and voice's check): placed at a refuge the map
## names, its shown name joined by sought.joins (rules: the name's first words
## -> the word before it, "at" else): "at the old farmstead", "on the path to
## the hunters' camps", "in the thick of the forest". Held (a holder), at a
## camp, a secret place (the row's "secret", lore's: the smith's forge) or
## unplaced: where_words of its where-word, as before. [param joins] for a
## test; the rules' by default.
static func sought_where(entry: Dictionary, joins := {}) -> String:
	var named := str(entry.get("named", ""))
	if str(entry.get("place", "")).is_empty() or named.is_empty() or str(entry.get("where", "")) == "camp" 			or not str(entry.get("holder", "")).is_empty() or bool(entry.get("secret", false)):
		return where_words(str(entry.get("where", "")))
	if joins.is_empty():
		if _joins.is_empty():
			_joins = Production.read_rules().get("sought", {}).get("joins", {"_": ""})
		joins = _joins
	var by := "at"
	var lead := ""
	for start: Variant in joins:
		if not str(start).begins_with("_") and named.begins_with(str(start)) and str(start).length() > lead.length():
			lead = str(start)
			by = str(joins[start])
	return named if by.is_empty() else "%s %s" % [by, named]


static func where_words(where: String) -> String:
	match where:
		"camp":
			return "held at a camp"
		"castle_dungeon":
			return "under the castle"
		"wilds":
			return "in the wilds"
		"":
			return "somewhere out there"
	return "in the %s" % where.replace("_", " ")


## Sought [param id] is freed by player [param by] (npc: a word to the
## lost, or to the held when no holder sees them) and follows them home:
## out of a camp's held so its fall doesn't bring them too. False if not
## placed or led already.
func free_sought(id: String, by: String) -> bool:
	var entry := sought_entry(id)
	if entry.is_empty() or str(entry["place"]).is_empty() or not str(entry["freed_by"]).is_empty():
		return false
	var town := str(entry["town"])
	_unhold(town, id)
	_town(town)["sought"][id]["freed_by"] = by
	_note(town, "%s the %s is found, and on the way home" % [entry["name"], str(entry["trade"]).replace("_", " ")])  # 613 amended (6), voice's: home only on arrival.
	sought_changed.emit(town, id)
	return true


## Sought [param id] lost on the way (left, or downed and not roused, by
## npc's word): back to unplaced, tried again after rules'
## sought.restock_days, somewhere else. False for no such entry.
func sought_lost(id: String) -> bool:
	var entry := sought_entry(id)
	if entry.is_empty():
		return false
	var town := str(entry["town"])
	_unhold(town, id)
	var kept: Dictionary = _town(town)["sought"][id]
	kept["place"] = ""
	kept["where"] = ""
	kept["named"] = ""
	kept["holder"] = ""
	kept["freed_by"] = ""
	kept["next_try"] = now() + int(float(rules.get("sought", {}).get("restock_days", 5)) * maxi(DayNight.day_steps, 1))
	_note(town, "%s the %s was lost on the way" % [entry["name"], str(entry["trade"]).replace("_", " ")])
	sought_changed.emit(town, id)
	return true


## Sought [param id] reached their town (npc's came_home): a resident of
## their trade from now, at work if the town has the building, rescue
## experience, the rescued signal with by "sought:<place>", and what their
## trade brings (the shepherd's flock). Also how a camp's fall brings a
## held one (note_rescue). False for no such entry.
func sought_home(id: String) -> bool:
	var entry := sought_entry(id)
	if entry.is_empty():
		return false
	var town := str(entry["town"])
	var record := _town(town)
	_unhold(town, id)
	record["sought"].erase(id)
	production.set_away(id, false)
	if id not in record["residents"]:
		record["residents"].append(id)
	_note(town, "%s the %s, found %s, comes home to %s" % [entry["name"], str(entry["trade"]).replace("_", " "), where_words(str(entry["where"])), town])
	add_xp(town, int(rules.get("xp", {}).get("rescue", 10)), "%s found" % entry["name"])
	_seat(town)
	_arrived(town, str(entry["trade"]))
	rescued.emit(town, id, "sought:%s" % entry["place"])
	sought_changed.emit(town, id)
	return true


## Sought [param id] of a gatherer trade (rules' gatherers, 767) nobody has
## led home for rules' gatherers_days comes in by themselves (767
## amended, the coordinator: a quiet server's town isn't stalled for ever):
## home as sought_home brings them, but no rescue experience and no rescued
## signal (nobody found them). True if they came.
## WALKIN: one of the trade never sought (WALKS_IN, the farmer), in a world saved with
## word out for him, comes in the same way at the town's next turn, at once, led or not
## (his body, any hold on him and the rumour of him are the entry's, so they go with it).
func _own_way_in(town: String, id: String, entry: Dictionary) -> bool:
	if _gone_for_hunger(entry) and str(entry.get("freed_by", "")).is_empty():
		# 918: home at the town's next turn, nobody needing to fetch them. The box's journal only (release's ask).
		print(World.masked("[towns] %s: %s comes home, gone for %s, step %d" % [town, entry["name"],
			"hunger" if str(entry.get("why", "")) == "hunger" else "a reason no save kept (left before 918)", now()]))
	elif bool(entry.get("wandered", false)) and str(entry.get("why", "")) == "wages" and str(entry.get("freed_by", "")).is_empty():
		# 918 amended (1), the coordinator: owed is no reason to leave now, so one gone for it comes home at the town's
		# next turn, his debt still owed and paid first. The box's journal only: the trade and the town.
		print(World.masked("[towns] %s: %s the %s comes home, gone for wages (owed %d), step %d" % [town, entry["name"], str(entry["trade"]).replace("_", " "),
			int(production.worker(id).get("owed", 0)), now()]))
	elif str(entry["trade"]) != WALKS_IN:
		var days := float(rules.get("gatherers_days", 0))
		if days <= 0.0 or not str(entry.get("freed_by", "")).is_empty() or not rules.get("gatherers", {}).has(str(entry["trade"])):
			return false
		if now() < int(entry.get("since", 0)) + int(days * maxi(DayNight.day_steps, 1)):
			return false
	var record := _town(town)
	_unhold(town, id)
	record["sought"].erase(id)
	production.set_away(id, false)
	if id not in record["residents"]:
		record["residents"].append(id)
	_note(town, OWN_WAY % [entry["name"], str(entry["trade"]).replace("_", " "), town])
	_seat(town)
	_arrived(town, str(entry["trade"]))
	sought_changed.emit(town, id)
	return true


## Whether sought [param entry] is a resident who left for hunger (918): a
## wandered entry whose "why" is "hunger", or none at all (every one who
## left before 918 recorded why; on the box, hunger). Since 918 nobody
## leaves for hunger, so these are the old saves' alone.
static func _gone_for_hunger(entry: Dictionary) -> bool:
	return bool(entry.get("wandered", false)) and str(entry.get("why", "")) in ["", "hunger"]


## Sought [param id] no longer a captive held at a camp (518's path).
func _unhold(town: String, id: String) -> void:
	var record := _town(town)
	for held: Dictionary in record["captives"].duplicate():
		if held["id"] == id:
			record["captives"].erase(held)


# --- Woodcutters (decision 497) --------------------------------------------------

## Each woodcutter of [param town] (rules' woodcutter.trade, a resident in
## town and not away) every woodcutter.every steps brings wood into the
## store: wood, and per_level more for each level of a standing woodshed.
## Wood is what every building costs: without it a town builds nothing
## (npc's soak, 2026-10-18).
func _woodcut(town: String) -> void:
	var rule: Dictionary = rules.get("woodcutter", {})
	var trade := str(rule.get("trade", ""))
	if trade.is_empty():
		return
	var record := _town(town)
	var due: Dictionary = record.get("cut_due", {})
	record["cut_due"] = due
	var every := maxi(int(rule.get("every", 3000)), 1)
	var shed := building(town, "woodshed")
	var levels := int(shed.get("level", 0)) if shed.get("state") in [STANDING, BUILDING] else 0
	for who in residents(town):
		var worker := production.worker(who)
		if worker.is_empty() or trade not in worker.get("trades", []) or Production.off_work(worker):
			continue
		if not due.has(who):
			due[who] = now() + every
			continue
		if now() < int(due[who]):
			continue
		# At the town's woodlot, if it has one (decision 521).
		var trip := production.site_turn(town, who, trade)
		if trip == Production.WALKING:
			continue
		if trip == Production.NO_SITE and production.outside(who):
			continue
		due[who] = now() + every
		if trip == Production.BLOCKED:
			continue
		var wood := int(rule.get("wood", 2)) + int(rule.get("per_level", 1)) * levels
		var site := production.site_of(town, trade)
		if fell.is_valid() and not site.is_empty():
			wood = _felled(town, site, wood, worker)
		production.deliver_to(town, who, "wood", wood, "woodcutter:%s" % who, "%s's cutting" % worker["name"])


## The wood a cut at [param site] brings once the forest is real (591,
## economy's side; Held's growth): the trees maps' fell takes at the lot's
## edge nearest the town, woodcutter.wood_per_tree each, for the
## [param wood] a cut would bring. A lot cut bare brings
## woodcutter.deadwood, never none, so the town never starves of wood while
## the lot steps out and the forest regrows; the log says so, and says when
## the walk to the lot grows.
func _felled(town: String, site: Dictionary, wood: int, worker: Dictionary) -> int:
	var rule: Dictionary = rules.get("woodcutter", {})
	var per_tree := maxi(int(rule.get("wood_per_tree", 2)), 1)
	var trees := int(fell.call(town, str(site.get("id", "")), ceili(float(wood) / per_tree)))
	var record := _town(town)
	var walk := production.site_walk(town, site)
	if walk > int(record.get("lot_walk", walk)):
		_note(town, "the woodlot has moved out: %s walks %d steps there and back now" % [worker["name"], walk])
	record["lot_walk"] = walk
	if trees > 0:
		record.erase("lot_bare")
		return trees * per_tree
	if not bool(record.get("lot_bare", false)):
		_note(town, "the woodlot is cut bare: %s brings deadwood till it moves on or grows back" % worker["name"])
	record["lot_bare"] = true
	return int(rule.get("deadwood", 1))


## The fisherman at the river (594; Jeff: "town can have fisherman that go
## to river and back with fish"): every fisherman.every steps he walks to
## the town's fishing place on the bank and back (Production.site_turn, as
## the woodcutter) and brings fisherman.catch fish, the season's scale of
## it, into the store at its price. A bank the town doesn't hold yields
## nothing; no fishing place, no fishing. A taught fisher (916) goes to her
## own water's spot instead, and only as _taught_sets_out and _taught_catch
## allow. Since 594 amended (1) no fisherman comes on his own: a town has one
## only by a player teaching one of its residents.
func _fish(town: String) -> void:
	var rule: Dictionary = rules.get("fisherman", {})
	var trade := str(rule.get("trade", ""))
	if trade.is_empty():
		return
	var record := _town(town)
	var due: Dictionary = record.get("fish_due", {})
	record["fish_due"] = due
	var every := maxi(int(rule.get("every", 3000)), 1)
	for who in residents(town):
		var worker := production.worker(who)
		if worker.is_empty() or trade not in worker.get("trades", []) or Production.off_work(worker):
			continue
		var site := production.site_for(town, who, trade)
		if site.is_empty():
			continue
		var own := bool(site.get("own", false))
		if not due.has(who):
			due[who] = now() + every
			continue
		if now() < int(due[who]):
			continue
		var setting_out := own and production.trip(who).is_empty()
		if setting_out and not _taught_sets_out(town, who, site):
			continue
		var trip := production.site_turn(town, who, trade)
		if trip == Production.WALKING:
			if setting_out:
				_taught_sets_catch(town, who, site)
			continue
		due[who] = now() + every
		if trip != Production.BACK:
			continue
		if own:
			_taught_catch(town, who, worker, site)
			continue
		var fish := floori(int(rule.get("catch", 2)) * season_scale())
		if fish > 0:
			production.deliver_to(town, who, "fish", fish, "fisherman:%s" % who, "%s's catch" % worker["name"])


## Whether [param town]'s taught fisher [param who] sets out for her water
## [param site] now (916): today's share not yet brought in, her day at work
## from now until she is home (at_work, the clock her body keeps, so the trip
## never runs into her rest), and the water safe (water_safe).
func _taught_sets_out(town: String, who: String, site: Dictionary) -> bool:
	if _fish_left(town, who) <= 0:
		return false
	var span := production.site_walk(town, site)
	if at_work.is_valid() and not bool(at_work.call(who, now(), now() + span)):
		return false
	return not water_safe.is_valid() or bool(water_safe.call(town, who, site))


## The fish [param town]'s taught fisher [param who] may still bring in
## today: taught_fisher.share a game day, less what she has.
func _fish_left(town: String, who: String) -> int:
	var today: Dictionary = _town(town).get("fish_today", {})
	var day := now() / maxi(DayNight.day_steps, 1)
	var had: Array = today.get(who, [day, 0])
	return int(rules.get("taught_fisher", {}).get("share", 6)) - (int(had[1]) if int(had[0]) == day else 0)


## A taught fisher setting out for her water (916): her trip's catch is
## decided now, so her body's show at the water (npc's) lands a fish only on a
## trip that yields: taught_fisher.catch fish, the season's scale, within the
## day's share, taken from the water's stock (fish_take: only what it holds
## above its count without her) and carried as the trip's "fish"
## (Production.trip).
func _taught_sets_catch(town: String, who: String, site: Dictionary) -> void:
	var wanted := mini(floori(int(rules.get("taught_fisher", {}).get("catch", 2)) * season_scale()), _fish_left(town, who))
	var got := int(fish_take.call(str(site["id"]), wanted)) if fish_take.is_valid() and wanted > 0 else 0
	production.set_trip_fish(who, got)
	var record := _town(town)
	var today: Dictionary = record.get("fish_today", {})
	record["fish_today"] = today
	var day := now() / maxi(DayNight.day_steps, 1)
	var had: Array = today.get(who, [day, 0])
	today[who] = [day, (int(had[1]) if int(had[0]) == day else 0) + got]


## A taught fisher home from her water (916): the fish her trip took, banked as
## she comes in; a trip that took none is a walk home with nothing.
func _taught_catch(town: String, who: String, worker: Dictionary, _site: Dictionary) -> void:
	var got := production.take_trip_fish(who)
	if got > 0:
		production.deliver_to(town, who, "fish", got, "fisherman:%s" % who, "%s's catch" % worker["name"])
	else:
		print(World.masked("[towns] %s: %s home from the water with nothing, step %d" % [town, worker["name"], now()]))


## Whether resident [param who] holds a bench of their trade (916: npc's
## offer to teach goes only to one who doesn't).
func seated(who: String) -> bool:
	return _seated(who)


## Whether [param town] has a fisherman among its residents (916: npc's
## offer to teach goes only to a town without one).
func has_fisher(town: String) -> bool:
	var trade := str(rules.get("fisherman", {}).get("trade", "fisherman"))
	return residents(town).any(func(who: String) -> bool: return trade in production.worker(who).get("trades", []))


## [param town]'s resident [param who] is taught to fish (916, the taught
## fisher; npc's teach calls it at the third catch): their trade is
## fisherman for good (Production.retrain: a bench they held and its job
## left for the town to fill again), their own site the spot [param spot]
## (a cell of the town's area) at the water whose stock is [param water]
## (Economy's pond id, World.pond_at), and the water holds and refills
## taught_fisher.share more a game day (fish_teach). Her day takes her there
## after. False (nothing changed) for one not of the town, already a
## fisherman, or no water.
func teach_fisher(town: String, who: String, water: String, spot: Vector2i) -> bool:
	var trade := str(rules.get("fisherman", {}).get("trade", "fisherman"))
	var worker := production.worker(who)
	if water.is_empty() or worker.is_empty() or who not in residents(town) or trade in worker.get("trades", []):
		return false
	var trades: Array = worker.get("trades", [])
	var was := str(trades[0]) if not trades.is_empty() else ""
	production.retrain(who, trade)
	production.set_own_site(who, {"id": water, "kind": "fishing", "area": town.get_slice("/", 0), "cell": spot})
	if fish_teach.is_valid():
		fish_teach.call(water, int(rules.get("taught_fisher", {}).get("share", 6)))
	var due: Dictionary = _town(town).get("fish_due", {})
	due[who] = now() + DayNight.day_steps / 4  # Not out again the hour she is taught; her day decides after.
	_town(town)["fish_due"] = due
	_note(town, "%s, the %s, is taught to fish" % [worker["name"], was if not was.is_empty() else "hand"])
	return true


## Whether [param town] has reached stage [param name] of rules' "stages"
## (or one past it); "" or a name not among them is reached by any town.
func reached(town: String, name: String) -> bool:
	var names: Array = rules.get("stages", []).map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	return name.is_empty() or name not in names or names.find(stage(town)) >= names.find(name)


## Whether [param town] pays its [param trade] official yet (652, the
## coordinator's ruling: "the officials come with the stages"; a
## settlement has none, the guard with the hamlet, the priest with the
## village, the lawspeaker with the town): rules' official.<trade>.stage
## reached (Production.official_paid).
func official_paid(town: String, trade: String) -> bool:
	return reached(town, str(rules.get("official", {}).get(trade, {}).get("stage", "")))


## [param town]'s stage toward a city (591, economy's side): the name of the
## highest of rules' "stages" it has reached, "" for none. Raised by
## _stage_turn, one step at a time; lowered by _decline (649).
func stage(town: String) -> String:
	return str(_towns.get(town, {}).get("stage", ""))


## Raises [param town] to the next of rules' "stages" when it meets all of
## that stage's needs: residents, standing kinds, trades counted among its
## residents, gold in the treasury, wood in the store; after a fall, only
## once it has settled (649 amended (3)). Logged.
func _stage_turn(town: String) -> void:
	var stages: Array = rules.get("stages", [])
	var record := _town(town)
	var names: Array = stages.map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	var at := names.find(stage(town))
	if at + 1 >= stages.size() or not stages[at + 1] is Dictionary or not _meets(town, stages[at + 1]):
		return
	# A town that fell rises only after decline.rise_after_days calm days in a
	# row (649 amended (3), the coordinator's: no fall and rise ticks apart).
	if record.has("settling") and int(record["settling"]) < int(rules.get("decline", {}).get("rise_after_days", 0)):
		return
	record.erase("settling")
	record["stage"] = names[at + 1]
	_note(town, "%s is a %s now" % [town, names[at + 1]])
	stage_changed.emit(town)


# --- Decline (649: towns fall as well as rise) ----------------------------------------

## Once a day: each building's keep (_upkeep_turn, _neglect_turn), then the
## town's strain toward falling a stage (_strain_turn). rules' "decline".
func _decline(town: String) -> void:
	var rule: Dictionary = rules.get("decline", {})
	if rule.is_empty():
		return
	var record := _town(town)
	var day := now() / maxi(DayNight.day_steps, 1)
	if record.has("decline_day") and int(record["decline_day"]) >= day:
		return
	record["decline_day"] = day
	_upkeep_turn(town, rule, day)
	_neglect_turn(town, rule, day)
	_strain_turn(town, rule)


## Each decline.upkeep.every days (the first that many after the town is
## first seen, so a fresh world pays nothing before its first gathering) a
## building in use or out of it pays its keep from the store (a kind's own "upkeep", else decline.upkeep.cost,
## times its level; {} for none: a camp wants none, 649), the nearest to
## the store first, so the edge goes short first: one that can't is
## "owed" from that day till it pays.
func _upkeep_turn(town: String, rule: Dictionary, day: int) -> void:
	var upkeep: Dictionary = rule.get("upkeep", {})
	var record := _town(town)
	var every := maxi(int(upkeep.get("every", 7)), 1)
	if not record.has("upkeep_day"):
		record["upkeep_day"] = day + every
	if day < int(record["upkeep_day"]):
		return
	record["upkeep_day"] = day + every
	var houses: Dictionary = record["buildings"]
	var kinds: Dictionary = rules.get("buildings", {})
	for kind: String in _inner_first(town):
		var entry: Dictionary = houses[kind]
		if not entry["state"] in [STANDING, DAMAGED, DISREPAIR] or int(entry["level"]) < 1:
			continue
		var cost: Dictionary = kinds.get(kind, {}).get("upkeep", upkeep.get("cost", {}))
		var paid := true
		for what: String in cost:
			if production.stockpile.count(town, what) < int(cost[what]) * int(entry["level"]):
				paid = false
		if paid:
			for what: String in cost:
				if int(cost[what]) > 0:
					production.stockpile.take(town, what, int(cost[what]) * int(entry["level"]), "the %s's upkeep" % kind)
			entry.erase("owed")
		elif not entry.has("owed"):
			entry["owed"] = day


## A round of [param town]'s upkeep (649; Production.keep_for, kept back
## from a new build): each building in use or out of it, its cost times its
## level; {} without decline.
func upkeep_due(town: String) -> Dictionary:
	var upkeep: Dictionary = rules.get("decline", {}).get("upkeep", {})
	var kinds: Dictionary = rules.get("buildings", {})
	var out := {}
	if upkeep.is_empty():
		return out
	var houses: Dictionary = _towns.get(town, {}).get("buildings", {})
	for kind: String in houses:
		var entry: Dictionary = houses[kind]
		if not entry["state"] in [STANDING, DAMAGED, DISREPAIR] or int(entry["level"]) < 1:
			continue
		var cost: Dictionary = kinds.get(kind, {}).get("upkeep", upkeep.get("cost", {}))
		for what: String in cost:
			out[what] = int(out.get(what, 0)) + int(cost[what]) * int(entry["level"])
	return out


## [param town]'s building kinds, the nearest its store first (placed's
## distance; unknown ones nearest), then by name.
func _inner_first(town: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_town(town)["buildings"].keys())
	var far := {}
	for kind in out:
		far[kind] = float(placed.call(town, kind).get("distance", 0.0)) if placed.is_valid() else 0.0
	out.sort_custom(func(a: String, b: String) -> bool: return far[a] < far[b] or far[a] == far[b] and a < b)
	return out


## A building neglected (its keep owed, damaged, or none of its trade among
## the residents) decline.unkept_days days running falls into disrepair: out
## of use (not standing; repaired as a damaged one is). In disrepair it
## loses a level each season (Season.season_days), and at none it is a
## ruin; a ruin is kept a season, then its record goes and ruined is told.
func _neglect_turn(town: String, rule: Dictionary, day: int) -> void:
	var record := _town(town)
	var houses: Dictionary = record["buildings"]
	var kinds: Dictionary = rules.get("buildings", {})
	var season := maxi(Season.season_days, 1)
	var trades := {}
	for who: String in record["residents"]:
		for trade: Variant in production.worker(who).get("trades", []):
			trades[str(trade)] = true
	var names: Array = houses.keys()
	names.sort()
	for kind: String in names:
		var entry: Dictionary = houses[kind]
		if entry["state"] == RUIN:
			if day - int(entry.get("ruin", day)) >= season:
				var where: Dictionary = placed.call(town, kind) if placed.is_valid() else {}
				houses.erase(kind)
				if not kind in record.get_or_add("gone", []):
					record["gone"].append(kind)  # The map's piece is not seeded again.
				_note(town, "the ruin of the %s is gone; the wild takes the ground back" % kind)
				building_changed.emit(town, kind)
				var cells: Array[Vector2i] = []
				cells.assign(where.get("cells", []))
				ruined.emit(town, kind, str(where.get("zone", "")), cells)
			continue
		if not entry["state"] in [STANDING, DAMAGED, DISREPAIR] or int(entry["level"]) < 1:
			continue
		if entry["state"] == DISREPAIR:
			if int(entry["job"]) != 0 or day - int(entry.get("decay", day)) < season:
				continue
			entry["decay"] = day
			entry["level"] = int(entry["level"]) - 1
			if int(entry["level"]) <= 0:
				entry["state"] = RUIN
				entry["ruin"] = day
				entry.erase("decay")
				_note(town, "the %s is a ruin" % kind)
			else:
				_note(town, "the %s, in disrepair, crumbles back to its %s stage" % [_said(kind), _stage(int(entry["level"]))])
			building_changed.emit(town, kind)
			continue
		var trade := str(kinds.get(kind, {}).get("trade", ""))
		var neglected: bool = entry.has("owed") or entry["state"] == DAMAGED or not trade.is_empty() and not trades.has(trade)
		if not neglected:
			entry.erase("neglect")
			continue
		if not entry.has("neglect"):
			entry["neglect"] = day
		if day - int(entry["neglect"]) >= int(rule.get("unkept_days", 14)) and int(entry["job"]) == 0:
			entry["state"] = DISREPAIR
			entry["decay"] = day
			entry.erase("neglect")
			_note(town, "the %s has fallen into disrepair" % kind)
			building_changed.emit(town, kind)


## A day's strain on [param town] (649, Jeff's list: the people fall, the
## resources can't keep up, raids and captives): its stage short of the
## residents it needs, a standing kind it needs out of use (disrepair, a
## ruin) adds a day (hunger no longer does, 918; decline.hungry_share is
## unread); a day with none takes one off. At decline.strain_days it falls a
## stage (never below the first) and starts again.
func _strain_turn(town: String, rule: Dictionary) -> void:
	var record := _town(town)
	var stages: Array = rules.get("stages", [])
	var names: Array = stages.map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	var at := names.find(stage(town))
	# After a fall, its calm days in a row toward rising again (649 amended (3)).
	if record.has("settling"):
		var calm: bool = at < 0 or not stages[at] is Dictionary or _falling(town, stages[at], rule).is_empty()
		record["settling"] = int(record["settling"]) + 1 if calm else 0
	if at <= 0 or not stages[at] is Dictionary:
		record.erase("strain")
		record.erase("falling")
		return
	var why := _falling(town, stages[at], rule)
	if why.is_empty():
		record["strain"] = maxi(int(record.get("strain", 0)) - 1, 0)
		if int(record["strain"]) == 0:
			record.erase("falling")
		return
	record["falling"] = why
	record["strain"] = int(record.get("strain", 0)) + 1
	if int(record["strain"]) < int(rule.get("strain_days", 10)):
		return
	record["stage"] = names[at - 1]
	record["strain"] = 0
	record["settling"] = 0
	_note(town, "%s falls back to a %s: %s" % [town, names[at - 1], why])
	stage_changed.emit(town)


## What strains [param town] at stage [param need] today, "" for nothing:
## the first of too few residents, a needed kind out of use. A needed kind
## never built doesn't count: a stage is lost for what goes, not for a need
## added after it was reached. Hunger is no strain (918, Jeff 11-14: "dont
## punish town people for being hungry"; a stage lost stops its officials'
## wages): a hungry town shows it instead (hungry_now).
func _falling(town: String, need: Dictionary, _rule: Dictionary) -> String:
	var people := residents(town)
	if people.size() < int(need.get("residents", 0)):
		return "too few people (%d of %d)" % [people.size(), int(need["residents"])]
	for kind: Variant in need.get("standing", []):
		if building(town, str(kind)).get("state") in [DISREPAIR, RUIN]:
			return "the %s out of use" % kind
	return ""


## How many of [param town]'s residents here went without at their last
## meal (918: what was the "hunger" strain, kept readable for the page's
## states; it drops no stage).
func hungry_now(town: String) -> int:
	return residents(town).filter(func(who: String) -> bool:
		var worker := production.worker(who)
		return str(worker.get("fed", "")) == "hungry" and not bool(worker.get("away", false))).size()


## A resident carried off adds decline.captive_strain days of strain (649).
func _captive_strain(record: Dictionary) -> void:
	var add := int(rules.get("decline", {}).get("captive_strain", 0))
	if add > 0 and not str(record.get("stage", "")).is_empty():
		record["strain"] = int(record.get("strain", 0)) + add


## [param town]'s strain toward falling (the town sheet, 649): {days, of,
## why}; days 0 and why "" when nothing strains it. Since a fall, also
## settling: {days (calm in a row), of (decline.rise_after_days)} till it
## rises again (649 amended (3)).
func strain(town: String) -> Dictionary:
	var record: Dictionary = _towns.get(town, {})
	var out := {"days": int(record.get("strain", 0)), "of": int(rules.get("decline", {}).get("strain_days", 10)), "why": str(record.get("falling", ""))}
	if record.has("settling"):  # Since a fall: calm days toward rising again (649 amended (3)).
		out["settling"] = {"days": int(record["settling"]), "of": int(rules.get("decline", {}).get("rise_after_days", 0))}
	return out


## Whether [param town] has what a recipe's made.needs asks (622, economy's
## side; Production.town_has): its building [param needs] kind standing,
## and the town at or past its stage (rules' "stages" order).
func has_for_make(town: String, needs: Dictionary) -> bool:
	var names: Array = rules.get("stages", []).map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	var wanted := names.find(str(needs.get("stage", "")))
	return _stands(town, str(needs.get("kind", ""))) and (str(needs.get("stage", "")).is_empty() or wanted >= 0 and names.find(stage(town)) >= wanted)


## Whether [param town] meets stage [param need]'s needs.
func _meets(town: String, need: Dictionary) -> bool:
	return stage_short(town, need).is_empty()


## What [param town] lacks of stage [param need]'s needs: [{what, have,
## need}], what "residents", a standing kind, a trade, "gold" or "wood"
## (have and need counts, a kind's 0 or 1), in the rule's order.
func stage_short(town: String, need: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var people := residents(town)
	if people.size() < int(need.get("residents", 0)):
		out.append({"what": "residents", "have": people.size(), "need": int(need["residents"])})
	for kind: Variant in need.get("standing", []):
		if not _stands(town, str(kind)):
			out.append({"what": str(kind), "have": 0, "need": 1})
	var trades: Variant = need.get("trades", {})
	if trades is Dictionary:
		for trade: String in trades:
			var have := people.filter(func(who: String) -> bool: return trade in production.worker(who).get("trades", [])).size()
			if have < int(trades[trade]):
				out.append({"what": trade, "have": have, "need": int(trades[trade])})
	for what: String in ["gold", "wood"]:
		var have := production.stockpile.count(town, what)
		if have < int(need.get(what, 0)):
			out.append({"what": what, "have": have, "need": int(need[what])})
	return out


## [param town]'s next stage and what it lacks of it (the town sheet, 624):
## {stage, needs: stage_short}; {} at the last stage.
func next_stage(town: String) -> Dictionary:
	var stages: Array = rules.get("stages", [])
	var names: Array = stages.map(func(each: Variant) -> String: return str(each.get("name", "")) if each is Dictionary else "")
	var at := names.find(stage(town))
	if at + 1 >= stages.size() or not stages[at + 1] is Dictionary:
		return {}
	return {"stage": names[at + 1], "needs": stage_short(town, stages[at + 1])}


## [param town]'s gatherers (767, Jeff: "yes add gatherers to each town"):
## once ever, one of each of rules' gatherers trades it has none of (a
## sought one counts), moved in and seated, named from the trade's names
## (else rescue.names), said in its log. The trades seated; [] once it has
## been done (the mark is saved, so a restart seats nobody twice).
func seat_gatherers(town: String) -> Array[String]:
	var out: Array[String] = []
	var record := _town(town)
	# The first time, every trade lacking at once (767); after, one lacking
	# for rules' gatherers_days (767 amended: a companion called home, a
	# trade sought and never found) is seated then. A sought one is
	# _own_way_in's, not counted as lacking.
	var first := not bool(record.get("gatherers_seated", false))
	record["gatherers_seated"] = true
	var lacking: Dictionary = record.get("gatherers_lacking", {})
	record["gatherers_lacking"] = lacking
	var wait := int(float(rules.get("gatherers_days", 7)) * maxi(DayNight.day_steps, 1))
	var rule: Dictionary = rules.get("gatherers", {})
	var trades: Array = rule.keys().filter(func(key: Variant) -> bool: return not str(key).begins_with("_"))
	trades.sort()
	for trade: String in trades:
		if _has_trade(town, trade):
			lacking.erase(trade)
			continue
		if not first:
			if not lacking.has(trade):
				lacking[trade] = now()
			if now() < int(lacking[trade]) + wait:
				continue
		lacking.erase(trade)
		var names: Array = rules.get(trade, {}).get("names", rules.get("rescue", {}).get("names", ["Bran"]))
		var name := _free_name(town, names, absi(hash("%s/%s/gather" % [town, trade])))
		var id := "%s_%s_gatherer" % [trade, town.replace("/", "_")]
		if not production.worker(id).is_empty():
			id = "%s_%d" % [id, now()]  # The first one's record still kept (away, say): a new id.
		if not production.add_worker(id, name, [trade], town, "growth"):
			continue
		record["residents"].append(id)
		_note(town, str(rule[trade]) % name)
		out.append(trade)
	if not out.is_empty():
		_seat(town)
	return out


## A town with a building waiting on wood and no woodcutter gets one, a
## newcomer, once it has waited woodcutter.growth_days (a rescue may bring
## one first), as a field gets its farmer (449). Waiting on wood: a planned
## building's job, a repair's queued job (918 amended (1): a ruin never waits
## on a trade nobody sends for), or a kept healer's hut this town supplies
## whose mend lacks it (_hut_wood_short). One away (sought) still counts.
func _woodcutter_comes(town: String) -> void:
	var rule: Dictionary = rules.get("woodcutter", {})
	var trade := str(rule.get("trade", ""))
	var record := _town(town)
	var wood := production.stockpile.count(town, "wood")
	var short := false
	for kind: String in record["buildings"]:
		var house: Dictionary = record["buildings"][kind]
		var job := production.job(int(house.get("job", 0))) if int(house.get("job", 0)) != 0 else {}
		var waits: bool = house.get("state") == PLANNED or house.get("state") in [DAMAGED, DISREPAIR] and str(job.get("state", "")) == "queued"
		if waits and int(job.get("cost", {}).get("wood", 0)) > wood:
			short = true
	if not short and not trade.is_empty() and not _has_trade(town, trade):
		short = _hut_wood_short(town, wood)
	if trade.is_empty() or not short or _has_trade(town, trade):
		record.erase("woodcutter_wanted")
		return
	var waiting_since := int(record.get("woodcutter_wanted", -1))
	if waiting_since < 0:
		record["woodcutter_wanted"] = now()
		return
	if now() - waiting_since < int(float(rule.get("growth_days", 2)) * maxi(DayNight.day_steps, 1)):
		return
	var count := int(record.get("woodcutters_came", 0)) + 1
	record["woodcutters_came"] = count
	record.erase("woodcutter_wanted")
	var names: Array = rule.get("names", ["Bran"])
	var name := _free_name(town, names, absi(hash("%s/wood/%d" % [town, count])))
	var id := "woodcutter_%s_%d" % [town.replace("/", "_"), count]
	_arrive(town, id, name, trade, "%s the woodcutter comes: the town has building to do and no wood" % name)


## Whether a kept healer's hut that [param town] supplies (hut_town) waits on
## a mend whose wood is more than the town's [param wood] (918 amended (1)).
func _hut_wood_short(town: String, wood: int) -> bool:
	if not hut_town.is_valid():
		return false
	var repair: Dictionary = rules.get("healers", {}).get("repair", {})
	for id: String in _huts:
		var entry: Dictionary = _huts[id]
		if entry["state"] == STANDING or int(entry["job"]) != 0 or _keeper_of(id).is_empty():
			continue
		var needs: Dictionary = repair.get("ruin" if entry["state"] == RUIN else "disrepair", {}).get("needs", {})
		if int(needs.get("wood", 0)) > wood and str(hut_town.call(id)) == town:
			return true
	return false


# --- Wells and roofs (decision 426) -------------------------------------------------

## [param town]'s water now ({} with no well: nothing of this applies).
func water(town: String) -> float:
	return float(_towns.get(town, {}).get("water", 0.0))


## Whether [param town]'s wells are dry (it has some, and no water).
func dry(town: String) -> bool:
	return bool(_towns.get(town, {}).get("dry", false))


## [param town]'s water moved on to now: each well's spring a day and its
## catch of the rain that fell, up to cap a well; its residents' draw a
## day each. Dry and wet again said once each in the log.
func _water(town: String) -> void:
	var count := int(wells.call(town)) if wells.is_valid() else 0
	if count <= 0:
		return
	var rule: Dictionary = rules.get("water", {})
	var record := _town(town)
	var at := now()
	if not record.has("water_at"):
		record["water"] = float(rule.get("cap", 30)) * count
		record["water_at"] = at
		record["dry"] = false
		return
	var days := float(at - int(record["water_at"])) / maxi(DayNight.day_steps, 1)
	if days <= 0.0:
		return
	var fell := float(rain.call(town, float(record["water_at"]), float(at))) if rain.is_valid() else 0.0
	record["water_at"] = at
	var gained := (float(rule.get("spring", 4)) * days + float(rule.get("catch", 12)) * fell) * count
	var drawn := float(rule.get("draw", 1)) * days * residents(town).size()
	record["water"] = clampf(float(record["water"]) + gained - drawn, 0.0, float(rule.get("cap", 30)) * count)
	var now_dry := float(record["water"]) <= 0.0
	if now_dry != bool(record["dry"]):
		record["dry"] = now_dry
		_note(town, "the well is dry" if now_dry else "the well has water again")


## Production.work_rate: rules' water dry_slows trade (the cook) works at
## dry_rate while its town is dry. PROVISIONAL (decision 426): Jeff's to
## confirm what a dry well does.
func _work_rate(shop: Dictionary) -> float:
	var rule: Dictionary = rules.get("water", {})
	if str(shop.get("trade", "")) == str(rule.get("dry_slows", "")) and dry(str(shop.get("town", ""))):
		return float(rule.get("dry_rate", 0.5))
	return 1.0


## Orders the mending of [param town]'s first damaged roof, if no other
## is open: a build job by rules' roof.by, priced in wood by its size.
## True if it did.
func _roof(town: String) -> bool:
	if not roofs.is_valid():
		return false
	var rule: Dictionary = rules.get("roof", {})
	for roof: Dictionary in roofs.call(town):
		var wood := int(rule.get("wood_base", 1)) + int(int(roof.get("cells", 0)) / maxi(int(rule.get("wood_cells", 8)), 1))
		production.order_build(town, ROOF + str(roof["index"]), str(rule.get("by", "carpenter")), {"wood": wood}, int(rule.get("steps", 1200)))
		_note(town, "a roof broken by the storm is to be mended (%d wood)" % wood)
		return true
	return false


# --- Raids ---------------------------------------------------------------------------

## How threatened [param town] is, 0..1: threat's, else from its safety
## (rules' raids threat_default, by Production's safety).
func threat_of(town: String) -> float:
	if threat.is_valid():
		return clampf(float(threat.call(town)), 0.0, 1.0)
	var safety := str(production.signals_of(town, production.catalog.call())["safety"])
	return clampf(float(rules.get("raids", {}).get("threat_default", {}).get(safety, 0.0)), 0.0, 1.0)


## Why resident [param worker_id] of [param town] can't be spared to follow
## a player (companions' recruiting, the coordinator's): "the only <trade>"
## when they are its only resident not away of a trade it needs (a standing
## or building kind's trade, one its stage counts, a build's while one is
## open); "" when they can go.
func sole_needed(town: String, worker_id: String) -> String:
	var who := production.worker(worker_id)
	if who.is_empty() or worker_id not in residents(town):
		return ""
	var needed := {}
	var kinds: Dictionary = rules.get("buildings", {})
	for kind: String in kinds:
		var trade := str(kinds[kind].get("trade", "")) if kinds[kind] is Dictionary else ""
		if not trade.is_empty() and building(town, kind).get("state") in [STANDING, BUILDING]:
			needed[trade] = true
	for each: Variant in rules.get("stages", []):
		if each is Dictionary and str(each.get("name", "")) == stage(town):
			for trade: String in each.get("trades", {}):
				needed[trade] = true
	for id in production.jobs():
		var job := production.job(id)
		if job["kind"] == "build" and job["town"] == town and not str(job.get("trade", "")).is_empty():
			needed[str(job["trade"])] = true
	var trades: Array = who.get("trades", [])
	for trade: String in trades:
		if not needed.has(trade):
			continue
		var others := residents(town).filter(func(other: String) -> bool:
			var them := production.worker(other)
			return other != worker_id and not them.is_empty() and trade in them.get("trades", []) and not bool(them.get("away", false)))
		if others.is_empty():
			return "the only %s" % trade.replace("_", " ")
	return ""


## [param town]'s defence against a raid now: its walls (standing, by
## level) and its residents in town, at rules' raids defence.
func defence(town: String) -> float:
	var per: Dictionary = rules.get("raids", {}).get("defence", {})
	var walls := building(town, "walls")
	var levels := int(walls.get("level", 0)) if walls.get("state") in [STANDING, BUILDING] else 0
	var present := residents(town).filter(func(who: String) -> bool:
		return not production.worker(who).is_empty() and not Production.off_work(production.worker(who))).size()
	return levels * float(per.get("per_wall_level", 0)) + present * float(per.get("per_resident", 0))


## The people taken from [param town] and not yet rescued, oldest first:
## [{id, name, trade, origin, purse, taken_at, by, held_by}].
func captives(town: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_towns.get(town, {}).get("captives", []).duplicate(true))
	return out


## Captive [param who_id] is held by [param holder] now (a camp's place
## id once the group is home, another group...): maps says so. False for
## no such captive.
func captive_held(who_id: String, holder: String) -> bool:
	for town: String in _towns:
		for each: Dictionary in _towns[town]["captives"]:
			if each["id"] == who_id:
				each["held_by"] = holder
				return true
	return false


## Raid group [param group_id] of [param faction] is home with
## [param captives] (the ids it carries, as Raids and raid_arrives name
## them) from its raid on [param town], held by [param holder] (its camp's
## place): each is a captive held there. A companion it took in play
## ("companion:<player id>", beaten down: decision 314) has no entry yet;
## she gets one in [param town], her name and trade from companion_of.
## The ids now held, in order.
func carried_home(town: String, group_id: String, faction: String, captives: Array, holder: String) -> Array[String]:
	var out: Array[String] = []
	for each: Variant in captives:
		var who := str(each)
		if captive_held(who, holder):
			out.append(who)
			continue
		if not who.begins_with("companion:"):
			continue
		var her: Dictionary = companion_of.call(who.trim_prefix("companion:")) if companion_of.is_valid() else {}
		var her_name := str(her.get("name", who))
		_town(town)["captives"].append({"id": who, "name": her_name, "trade": str(her.get("trade", "")), "origin": who,
			"purse": 0, "taken_at": now(), "by": faction, "held_by": holder})
		_note(town, "%s is held by %s" % [her_name, faction_name(faction)])
		print("[towns] raid group %s holds a companion of %s at %s" % [group_id, town, holder])  # The group's id for the log, not the town's voice.
		out.append(who)
	return out


## A raiding [param group] ({id, faction, strength, from}: its strength
## after anything done to it on the way) has reached [param town]'s ground,
## travelled there or walked there in play, alike. Its strength less the
## town's defence is what gets past (margin); none, and it is fought off.
## Else it takes rules' raids takes in order (a group's "want" in rules'
## raids wants, decision 409: a hungry camp's "food" its own takes and no
## captives), each scaled by margin /
## strength (only food, the hunt's meat with it, decision 405: never gold,
## materials, experience or buildings),
## damages one building past damage.margin and carries off up to
## captives.count residents (the newest first; a companion by her player's
## id, "companion:<player id>", Main told: companion_taken) past
## captives.margin, only when the town is not in play (in play the
## raiders' blows take people: resident_taken). The report, also emitted on raided: {town, group,
## faction, repelled, margin, want (the group's, if the rules know it),
## took: {resource: count, items: [uids]},
## damaged (a kind or ""), captives: [{id, name, trade}]}: what the group
## carries off is maps' to move home with it.
func raid_arrives(town: String, group: Dictionary) -> Dictionary:
	var raids: Dictionary = rules.get("raids", {})
	var faction := str(group.get("faction", raids.get("raiders", "")))
	var group_id := str(group.get("id", ""))
	var strength := maxf(float(group.get("strength", 0.0)), 0.0)
	var margin := strength - defence(town)
	var report := {"town": town, "group": group_id, "faction": faction, "repelled": margin <= 0.0,
		"margin": margin, "took": {"items": []}, "damaged": "", "captives": []}
	var by := "raid:%s" % faction
	if margin <= 0.0:
		_note(town, "a raid by %s (%.1f) is fought off (defence %.1f)" % [faction_name(faction), strength, defence(town)])
		raided.emit(town, report)
		return report
	var scale := clampf(margin / strength, 0.0, 1.0)
	var stock := production.stockpile
	var book := production.book()
	# What the group came for (maps' hungry camps: "food"): its own takes,
	# and captives or not; unknown or "", the raid as ever.
	var wanting: Dictionary = raids.get("wants", {}).get(str(group.get("want", "")), {})
	report["want"] = str(group.get("want", "")) if not wanting.is_empty() else ""
	for take: Variant in wanting.get("takes", raids.get("takes", [])):
		if not take is Dictionary:
			continue
		var what := str(take.get("what", ""))
		if what in Stockpile.RESOURCES:
			var amount := floori(stock.count(town, what) * float(take.get("share", 0.0)) * scale)
			if amount > 0 and stock.take(town, what, amount, by):
				report["took"][what] = int(report["took"].get(what, 0)) + amount
		elif take.has("tag"):
			var count := roundi(int(take.get("count", 0)) * scale)
			var tag := str(take["tag"])
			var uids := stock.shop(town)
			uids.append_array(stock.items(town))
			for uid in uids:
				if count <= 0:
					break
				if tag not in production.tags_of(book.id_of(uid)):
					continue
				var taken := stock.take_from_shop(town, uid, by) if uid in stock.shop(town) else stock.take_item(town, uid, by)
				if taken:
					book.place(uid, "raid:%s" % group_id)
					book.note(uid, "taken", "by %s (%s) from %s" % [faction, group_id, town])
					report["took"]["items"].append(uid)
					count -= 1
	var damage: Dictionary = raids.get("damage", {})
	if margin >= float(damage.get("margin", INF)):
		var record := _town(town)
		for kind: Variant in damage.get("prefer", []):
			if damage(town, str(kind)):
				report["damaged"] = str(kind)
				break
	var taking: Dictionary = raids.get("captives", {})
	# In play the raiders' blows decide who is taken (resident_taken, Main's
	# companion_taken): nobody is carried off by the numbers as well.
	if margin >= float(taking.get("margin", INF)) and not (in_play.is_valid() and in_play.call(town)) 			and bool(wanting.get("captives", true)):
		var record := _town(town)
		var people: Array = record["residents"].duplicate()
		people.reverse()
		for who: String in people:
			if report["captives"].size() >= int(taking.get("count", 0)):
				break
			var worker := production.worker(who)
			if worker.is_empty() or Production.off_work(worker):
				continue
			# A companion only by her player's id (decision 331).
			if who.begins_with("companion:") and not _take_companion(town, who, faction, group_id):
				continue
			if not who.begins_with("companion:"):
				_take(town, who, faction, group_id)
			var taken: Dictionary = record["captives"].back()
			report["captives"].append({"id": taken["id"], "name": taken["name"], "trade": taken["trade"]})
	_note(town, "a raid by %s (%.1f against %.1f) took %s%s%s" % [faction_name(faction), strength, strength - margin,
		report["took"], ", damaged the %s" % report["damaged"] if report["damaged"] != "" else "",
		", carried off %s" % ", ".join(report["captives"].map(func(each: Dictionary) -> String: return each["name"]))
			if not report["captives"].is_empty() else ""])
	raided.emit(town, report)
	return report


## [param town]'s [param kind] damaged, as a raid damages it (566 amended (8): the raid's own
## steps, and the test-only "damage" verb's): a STANDING building goes DAMAGED from now, its level
## kept, building_changed told once; its repair is the town's next turn's (_repair). Nothing else:
## no one harmed, no stock taken. False, nothing done, for a building not STANDING or none.
func damage(town: String, kind: String) -> bool:
	var entry: Dictionary = _towns.get(town, {}).get("buildings", {}).get(kind, {})
	if entry.get("state") != STANDING:
		return false
	entry["state"] = DAMAGED
	entry["since"] = now()
	building_changed.emit(town, kind)
	return true


## Resident [param who] of [param town] beaten down by raiders in play
## (World.entity_taken on a Resident body, decision 331): taken as
## raid_arrives takes one, a captive of [param faction] (rules' raiders if
## none) held by group [param by]. False if no such resident (or a
## companion: her own body goes through Main.companion_taken).
func resident_taken(town: String, who: String, by: String, faction := "") -> bool:
	if who.begins_with("companion:") or who not in _towns.get(town, {}).get("residents", []) or production.worker(who).is_empty():
		return false
	var taker := faction if not faction.is_empty() else str(rules.get("raids", {}).get("raiders", "raiders"))
	_take(town, who, taker, by)
	_note(town, "%s is beaten down and carried off by %s (%s)" % [production.worker(who)["name"], faction_name(taker), by])
	return true


## [param who] of [param town] a captive of [param faction], held by group
## [param by]: no resident now, the work waits.
func _take(town: String, who: String, faction: String, by: String) -> void:
	var record := _town(town)
	var worker := production.worker(who)
	record["residents"].erase(who)
	production.set_away(who, true)
	record["captives"].append({"id": who, "name": worker["name"], "trade": worker["trades"][0],
		"origin": worker["origin"], "purse": worker["purse"], "taken_at": now(), "by": faction, "held_by": by})
	record["taken"][who] = int(record["taken"].get(who, 0)) + 1
	_captive_strain(record)


## Companion resident [param who] taken by her player's id, Main told;
## false if her player isn't known.
func _take_companion(town: String, who: String, faction: String, by: String) -> bool:
	var worker := production.worker(who)
	var origin := str(worker["origin"])
	if origin == who or not origin.begins_with("companion:"):
		return false
	var record := _town(town)
	record["residents"].erase(who)
	production.set_away(who, true)
	record["captives"].append({"id": origin, "name": worker["name"], "trade": worker["trades"][0],
		"origin": origin, "purse": 0, "taken_at": now(), "by": faction, "held_by": by})
	record["taken"][who] = int(record["taken"].get(who, 0)) + 1
	_captive_strain(record)
	if companion_taken.is_valid():
		companion_taken.call(origin.trim_prefix("companion:"), by)
	return true


## A hunter came home (Production.hunted, decision 407): the town log says
## what with, or that there was no game, the first time only after a catch
## (most tries in a day find the day's game taken: npc's soak, 484 lines a
## month).
func _on_hunted(town: String, who: String, kind: String) -> void:
	var name := str(production.worker(who).get("name", who))
	var missed: Dictionary = _town(town).get("hunter_missed", {})
	_town(town)["hunter_missed"] = missed
	if kind.is_empty():
		if not missed.has(who):
			missed[who] = true
			_note(town, "%s the hunter found no game" % name)
		return
	missed.erase(who)
	_note(town, "%s the hunter brought home a %s" % [name, kind])


## Faction [param id] as the town's log names it (Factions.display_name:
## "the Blood Rot"); the id itself with no holdings (tests). Records keep
## the id.
func faction_name(id: String) -> String:
	if production.holdings != null and production.holdings.factions != null:
		return production.holdings.factions.display_name(id)
	return id


## How many of a town's dead it remembers by name (552 amended).
const DEAD_NAMES := 40


## A newcomer's name for [param town] from [param names], [param pick]
## first (552 amended, the two Bryns): the first from there on that no
## resident, captive, sought or visitor (613 amended (6)) of any town, nor remembered dead of this one, already has, nor
## anyone living outside Towns (552 amended (2): a sought farmer was named Rolf beside Rolf at the
## stall; the stall's keeper by rules.vendor.name, the rest by names_taken); [param pick]'s own
## when every one is taken.
func _free_name(town: String, names: Array, pick: int) -> String:
	var used := {}
	for each_town: String in _towns:
		var record := _towns[each_town]
		for who: Variant in record.get("residents", []):
			used[str(production.worker(str(who)).get("name", ""))] = true
		for each: Dictionary in record.get("captives", []):
			used[str(each.get("name", ""))] = true
		for each: Dictionary in record.get("sought", {}).values():
			used[str(each.get("name", ""))] = true
		for each: Dictionary in record.get("visitors", []):  # 613 amended (6): Edda the trader beside Edda the farmer.
			used[str(each.get("name", ""))] = true
	for name: Variant in _town(town).get("dead_names", []):
		used[str(name)] = true
	var vendor: Dictionary = rules.get("vendor", {})
	if not str(vendor.get("name", "")).is_empty():
		used[str(vendor["name"])] = true
	if names_taken.is_valid():
		for name: Variant in names_taken.call():
			used[str(name)] = true
	for i in names.size():
		var name := str(names[(pick + i) % names.size()])
		if not used.has(name):
			return name
	return str(names[pick % names.size()])


func _seated(who: String) -> bool:
	return production.workshop_of(who) != ""


# --- Healer's huts (decision 733) ------------------------------------------------------

## The job recipe of a hut's mend: HUT_REPAIR + its place id.
const HUT_REPAIR := "hut_repair:"


## Healer's hut [param place_id] (733): {state, level, empty_since (the day
## nobody has kept it since, while nobody does)}; {} for a place with no
## record.
func hut(place_id: String) -> Dictionary:
	if not _huts.has(place_id):
		return {}
	var entry: Dictionary = _huts[place_id]
	var out := {"state": str(entry["state"]), "level": int(entry["level"])}
	for key: String in ["empty_since", "rack_full"]:  # rack_full: the day its rack filled (733 amended (2)); never its givers.
		if entry.has(key):
			out[key] = int(entry[key])
	return out


func huts_to_dict() -> Dictionary:
	return _huts.duplicate(true)


## huts_to_dict's [param saved] over what is here.
func huts_from_dict(saved: Dictionary) -> void:
	for id: Variant in saved:
		var each: Variant = saved[id]
		if not each is Dictionary or not str(each.get("state", "")) in [STANDING, DISREPAIR, RUIN]:
			continue
		var entry := {"state": str(each["state"]), "level": maxi(int(each.get("level", 1)), 0), "job": int(each.get("job", 0))}
		for key: String in ["empty_since", "decay", "ruin", "turn", "rack_full", "laid"]:  # "turn" the day last stepped (758: twice a day after a restart without it).
			if each.has(key):
				entry[key] = int(each[key])
		for key: String in ["by", "free"]:  # The rack's givers and their free care, by player id (733 amended (2)).
			if each.get(key) is Dictionary:
				var kept := {}
				for player_id: Variant in each[key]:
					kept[str(player_id)] = int(each[key][player_id])
				entry[key] = kept
		_huts[str(id)] = entry


## Whether hut [param id] has a keeper now (733 amended (1): a kept hut gives
## care and brings the fallen back whatever its walls).
func hut_kept(id: String) -> bool:
	return not _keeper_of(id).is_empty()


## Who keeps hut [param id]: hut_keeper's, else its workshop's worker while
## alive, not away and not held; "" for nobody.
func _keeper_of(id: String) -> String:
	if hut_keeper.is_valid():
		return str(hut_keeper.call(id))
	var who := str(production.workshop(id).get("worker", ""))
	var worker := production.worker(who)
	if who.is_empty() or worker.is_empty() or bool(worker.get("away", false)):
		return ""
	for town: String in _towns:
		for held: Dictionary in _towns[town].get("captives", []):
			if str(held["id"]) == who:
				return ""
	return who


## Once a day, each healer's hut (733; Jeff: "it decays when nobody lives in
## it, and the healer rebuilds it with supplies"): nobody keeping it
## decline.unkept_days days running, it falls into disrepair; in disrepair
## it loses a level a season while nobody keeps it (733 amended (1): a kept
## hut never decays, its mend waiting for the supplies and his gold), at none
## a ruin, never gone (it can always be built again). Kept again, its keeper
## mends it: healers.repair's supplies
## for its state bought from the hut's town (hut_supplies), then a "build"
## job of his own workshop; standing again when it is done. Who comes to
## keep an empty hut is npc's (after healers.vacant_days, from
## empty_since).
func _huts_turn() -> void:
	var rule: Dictionary = rules.get("healers", {})
	if rule.is_empty() or production.holdings == null:
		return
	var day := now() / maxi(DayNight.day_steps, 1)
	var season := maxi(Season.season_days, 1)
	var unkept := int(rules.get("decline", {}).get("unkept_days", 14))
	var ids := production.holdings.all_places()
	ids.sort()
	for id: String in ids:
		if str(production.holdings.place(id).get("kind", "")) != "healers_hut":
			continue
		if not _huts.has(id):
			_huts[id] = {"state": STANDING, "level": 1, "job": 0}
		var entry: Dictionary = _huts[id]
		if int(entry.get("turn", -1)) == day:
			continue
		entry["turn"] = day
		if int(entry["job"]) != 0 and production.job(int(entry["job"])).is_empty():
			entry["job"] = 0  # A mend given up: free to be ordered again.
		var keeper := _keeper_of(id)
		if keeper.is_empty():
			entry["empty_since"] = int(entry.get("empty_since", day))
		else:
			entry.erase("empty_since")
		var was := "%s/%d" % [entry["state"], entry["level"]]
		if entry["state"] == STANDING and keeper.is_empty() and day - int(entry["empty_since"]) >= unkept:
			entry["state"] = DISREPAIR
			entry["decay"] = day
			print("[towns] the healer's hut %s, empty %d days, has fallen into disrepair, step %d" % [id, day - int(entry["empty_since"]), now()])
		elif entry["state"] == DISREPAIR and keeper.is_empty() and int(entry["job"]) == 0 and day - int(entry.get("decay", day)) >= season:
			# 733 amended (1): only an unkept hut decays; a kept one waits for its mend (read live, his first turn too).
			entry["decay"] = day
			entry["level"] = int(entry["level"]) - 1
			if int(entry["level"]) <= 0:
				entry["state"] = RUIN
				entry["ruin"] = day
				entry.erase("decay")
				print("[towns] the healer's hut %s is a ruin, step %d" % [id, now()])
		if entry["state"] != STANDING and not keeper.is_empty() and int(entry["job"]) == 0:
			_hut_mend(id, entry, keeper, rule)
		if "%s/%d" % [entry["state"], entry["level"]] != was:
			hut_changed.emit(id)


## Keeper [param keeper] of hut [param id] buys its mend's supplies and
## orders the mend of his own workshop: healers.repair.disrepair or .ruin
## ({needs, steps}). Nothing if the supplies can't be had yet.
func _hut_mend(id: String, entry: Dictionary, keeper: String, rule: Dictionary) -> void:
	var mend: Dictionary = rule.get("repair", {}).get("ruin" if entry["state"] == RUIN else "disrepair", {})
	var needs: Dictionary = mend.get("needs", {})
	# 733 amended (2): with the rack on, what lies at the hut (wood laid in its rack) is used, and only the rest bought.
	var buy := _hut_lacking(id, needs) if rack_on() else needs
	if not buy.is_empty() and (not hut_supplies.is_valid() or not bool(hut_supplies.call(id, keeper, buy))):
		return
	var trade := str(production.worker(keeper).get("trades", ["medicine_man"])[0])
	entry["job"] = production.order_build(id, HUT_REPAIR + id, trade, needs, int(mend.get("steps", 1500)))
	print(World.masked("[towns] %s sets about mending the healer's hut %s (%s), step %d" % [production.worker(keeper).get("name", keeper), id, entry["state"], now()]))
	_rack_thanks(id, entry)


## Hut [param id]'s mend done: standing again, a ruin at level 1.
func _hut_mended(id: String) -> void:
	if not _huts.has(id):
		return
	var entry: Dictionary = _huts[id]
	entry["state"] = STANDING
	entry["level"] = maxi(int(entry["level"]), 1)
	entry["job"] = 0
	entry.erase("decay")
	entry.erase("ruin")
	print("[towns] the healer's hut %s is mended, step %d" % [id, now()])
	hut_changed.emit(id)


# --- The log rack at a healer's hut's door (733 amended (2)) ----------------------------

## The rack's word in a town's regard (voice's).
const REGARD_HUT := "brought wood to mend the healer's hut"
## What a rack takes (the coordinator: counted in what a player lays, a bundle).
const RACK_ITEM := "wood_bundle"


## Whether the rack is on (economy.json healers.rack.on; package "wood at the
## hut's door"): off, no rack is shown, none taken, and a mend buys all it
## needs, as before.
func rack_on() -> bool:
	return bool(rules.get("healers", {}).get("rack", {}).get("on", false))


## Hut [param id]'s rack (733 amended (2)): [laid, need] in bundles (the
## coordinator: the unit a player lays, never a sum that doesn't add up), need
## the mend's wood for its state (healers.repair) over a bundle's (RACK_ITEM's
## yield), rounded up (disrepair 1, ruin 2), laid the bundles laid this fall,
## at most need; [] while it is off, the hut stands, its mend is under way, or
## the mend wants no wood. Shown only then (the coordinator: it never points
## at nothing).
func rack(id: String) -> Array:
	var entry: Dictionary = _huts.get(id, {})
	if not rack_on() or entry.is_empty() or str(entry["state"]) == STANDING or int(entry.get("job", 0)) != 0:
		return []
	var need := _rack_need(entry)
	if need <= 0:
		return []
	return [mini(int(entry.get("laid", 0)), need), need]


func _rack_need(entry: Dictionary) -> int:
	var wood := int(rules.get("healers", {}).get("repair", {}).get("ruin" if str(entry["state"]) == RUIN else "disrepair", {}).get("needs", {}).get("wood", 0))
	var each := maxi(int(Items.yield_of(RACK_ITEM).get("wood", 5)), 1)
	return ceili(float(wood) / each) if wood > 0 else 0


## A bundle of [param wood] laid in hut [param id]'s rack by player [param
## player_id] (733 amended (2)): its wood banked at the hut's own store, where
## its mend takes its supplies (a short bundle's less: the mend buys the rest),
## one more laid, and the player counted among this fall's givers (by id,
## beside the hut as a town's regard is kept). Its day noted when it fills;
## kept, its keeper sets about the mend at once. False, and nothing moved,
## when there is no rack or it is full.
func rack_lay(id: String, player_id: String, wood: int) -> bool:
	var shown := rack(id)
	if shown.is_empty() or int(shown[0]) >= int(shown[1]) or wood <= 0 or player_id.is_empty():
		return false
	var entry: Dictionary = _huts[id]
	production.stockpile.deposit(id, "wood", wood, "the rack", "wood laid at the healer's hut")
	entry["laid"] = int(entry.get("laid", 0)) + 1
	var by: Dictionary = entry.get_or_add("by", {})
	by[player_id] = int(by.get(player_id, 0)) + 1
	if int(entry["laid"]) >= int(shown[1]) and not entry.has("rack_full"):
		entry["rack_full"] = now() / maxi(DayNight.day_steps, 1)
		var keeper := _keeper_of(id)
		if not keeper.is_empty():
			_hut_mend(id, entry, keeper, rules.get("healers", {}))  # Kept: he sets about it at once, with what lies there.
	return true


## [param needs] less what hut [param id]'s own store holds: what its mend
## must still buy ({} for nothing).
func _hut_lacking(id: String, needs: Dictionary) -> Dictionary:
	var out := {}
	for what: String in needs:
		var lacking := int(needs[what]) - production.stockpile.count(id, what)
		if lacking > 0:
			out[what] = lacking
	return out


## Hut [param id]'s mend ordered (733 amended (2); the coordinator: the bonus to
## each who laid wood, never only the last): every giver of this fall gets one
## free care there (kept until used) and healers.rack.regard halves with the
## hut's town; then the givers and the rack's full day are cleared. Wood
## given is given: nothing comes back if the hut falls again.
func _rack_thanks(id: String, entry: Dictionary) -> void:
	var by: Dictionary = entry.get("by", {})
	entry.erase("by")
	entry.erase("rack_full")
	entry.erase("laid")
	if by.is_empty():
		return
	var free: Dictionary = entry.get_or_add("free", {})
	var town := str(hut_town.call(id)) if hut_town.is_valid() else ""
	var halves := int(rules.get("healers", {}).get("rack", {}).get("regard", 2))
	var players: Array = by.keys()
	players.sort()
	for player_id: String in players:
		free[player_id] = 1
		if not town.is_empty():
			regard_move(town, player_id, halves, REGARD_HUT)
	print("[towns] the healer's hut %s: %d who laid wood thanked, step %d" % [id, players.size(), now()])


## Whether player [param player_id] has a free care waiting at hut [param id]
## (733 amended (2)).
func care_free(id: String, player_id: String) -> bool:
	return int(_huts.get(id, {}).get("free", {}).get(player_id, 0)) > 0


## A keeper just seated at hut [param id] (main's _seat_healers, 733 amended
## (2)): its rack full, he sets about the mend at once with the wood laid.
func keeper_came(id: String) -> void:
	var entry: Dictionary = _huts.get(id, {})
	if entry.is_empty() or str(entry["state"]) == STANDING or int(entry.get("job", 0)) != 0 or not entry.has("rack_full"):
		return
	var keeper := _keeper_of(id)
	if not keeper.is_empty():
		_hut_mend(id, entry, keeper, rules.get("healers", {}))


## Test-only (main's hut verb, 733 amended (2)): hut [param id] set to
## [param state] (level 1, 0 for a ruin), a mend in hand given up, the day's
## turn kept. Whether it was.
func set_hut(id: String, state: String) -> bool:
	if not _huts.has(id) or state not in [STANDING, DISREPAIR, RUIN]:
		return false
	var entry: Dictionary = _huts[id]
	if int(entry.get("job", 0)) != 0:
		production.cancel(int(entry["job"]))
	entry["job"] = 0
	entry["state"] = state
	entry["level"] = 0 if state == RUIN else 1
	for key: String in ["decay", "ruin"]:
		entry.erase(key)
	if state == DISREPAIR:
		entry["decay"] = now() / maxi(DayNight.day_steps, 1)
	elif state == RUIN:
		entry["ruin"] = now() / maxi(DayNight.day_steps, 1)
	hut_changed.emit(id)
	return true


## Player [param player_id]'s free care at hut [param id] used. Whether one was.
func use_care_free(id: String, player_id: String) -> bool:
	if not care_free(id, player_id):
		return false
	(_huts[id]["free"] as Dictionary).erase(player_id)
	return true


# --- Visitors (decision 711) -----------------------------------------------------------

## [param town]'s visitors (711; Jeff: strangers come and go, the town never
## grows by them): [{id, kind, name, from, came, leaves (steps), stock (item
## id -> count, a pedlar's), news (npc's, set_visitor_news)}]. Never
## residents: no worker, no rent, no needs, not counted for a stage.
func visitors(town: String) -> Array:
	return (_towns.get(town, {}).get("visitors", []) as Array).duplicate(true)


## npc's news for visitor [param id] of [param town], set once as they come.
func set_visitor_news(town: String, id: String, news: Array) -> void:
	for entry: Dictionary in _towns.get(town, {}).get("visitors", []):
		if str(entry["id"]) == id:
			entry["news"] = news.duplicate(true)


## Player [param player_id] buys one [param item] from pedlar [param
## visitor_id] (711): {ok, say, gold (paid)}; the gold through
## visitor_sale, one off the pedlar's stock.
func visitor_sell(visitor_id: String, player_id: String, item: String) -> Dictionary:
	for town: String in _towns:
		for entry: Dictionary in _towns[town].get("visitors", []):
			if str(entry["id"]) != visitor_id:
				continue
			var stock: Dictionary = entry.get("stock", {})
			if int(stock.get(item, 0)) <= 0:
				return {"ok": false, "say": "I've none of that left.", "gold": 0}
			if not visitor_sale.is_valid():
				return {"ok": false, "say": "Not today.", "gold": 0}
			var done: Dictionary = visitor_sale.call(town, entry, player_id, item)
			if bool(done.get("ok", false)):
				stock[item] = int(stock[item]) - 1
				if int(stock[item]) <= 0:
					stock.erase(item)
			return done
	return {"ok": false, "say": "", "gold": 0}


## [param town]'s visitors' day (711): those whose time is up go on; then
## once a day, with fewer than rules' visitors.most and people of its own,
## one comes at visitors.chance: a kind drawn by weight among those whose
## "needs" building stands, staying visitors.days (a range) days, a
## pedlar's wares drawn from the lines no trade of the town's makes (each
## line's "unless").
func _visitors_turn(town: String) -> void:
	var rule: Dictionary = rules.get("visitors", {})
	if rule.is_empty():
		return
	var record := _town(town)
	var here: Array = record.get("visitors", [])
	for entry: Dictionary in here.duplicate():
		if now() >= int(entry["leaves"]):
			here.erase(entry)
			_note(town, "%s the %s goes on from %s" % [entry["name"], entry["kind"], town])
			visitor_left.emit(town, str(entry["id"]))
	var day := now() / maxi(DayNight.day_steps, 1)
	if int(record.get("visitor_day", -1)) == day:
		return
	record["visitor_day"] = day
	if residents(town).is_empty():
		return
	var kinds: Dictionary = rule.get("kinds", {})
	# The scheduled kinds (770: the market's trader): every "every" days,
	# besides the day's chance and never counted against "most".
	var due: Dictionary = record.get("visitor_due", {})
	var names_due: Array = kinds.keys()
	names_due.sort()
	for kind: String in names_due:
		var every := int(kinds[kind].get("every", 0))
		if every <= 0 or here.any(func(each: Dictionary) -> bool: return str(each["kind"]) == kind):
			continue
		if day - int(due.get(kind, -every)) >= every:
			due[kind] = day
			record["visitor_due"] = due
			var timed := RandomNumberGenerator.new()
			timed.seed = hash("%s/%s/%d" % [town, kind, day])
			_visitor_comes(town, kind, timed)
	if here.filter(func(each: Dictionary) -> bool: return int(kinds.get(str(each["kind"]), {}).get("every", 0)) <= 0).size() >= int(rule.get("most", 2)):
		return
	var draw := RandomNumberGenerator.new()
	draw.seed = hash("%s/visitor/%d" % [town, day])
	if draw.randf() >= float(rule.get("chance", 0.35)):
		return
	var open: Array[String] = []
	var total := 0.0
	for kind: String in kinds:
		var needs := str(kinds[kind].get("needs", ""))
		if float(kinds[kind].get("weight", 1)) > 0.0 and (needs.is_empty() or _stands(town, needs)):
			open.append(kind)
			total += float(kinds[kind].get("weight", 1))
	if open.is_empty() or total <= 0.0:
		return
	open.sort()
	var roll := draw.randf() * total
	var kind := open[-1]
	for each in open:
		roll -= float(kinds[each].get("weight", 1))
		if roll < 0.0:
			kind = each
			break
	_visitor_comes(town, kind, draw)


## A visitor of [param kind] comes to [param town] (711), drawn by
## [param draw]: their name, where from, their stay (the kind's own
## "days", else visitors.days), their wares; Economy's visitor_arrives
## does what they came for, said in the log.
func _visitor_comes(town: String, kind: String, draw: RandomNumberGenerator) -> void:
	var rule: Dictionary = rules.get("visitors", {})
	var record := _town(town)
	var here: Array = record.get("visitors", [])
	var kind_rule: Dictionary = rule.get("kinds", {}).get(kind, {})
	var names: Array = kind_rule.get("names", ["A stranger"])
	var places: Array = [str(kind_rule["market_from"])] if kind_rule.has("market_from") else visitor_from.call(town) if visitor_from.is_valid() else []
	var days: Array = kind_rule.get("days", rule.get("days", [1, 3]))
	var count := int(record.get("visitors_made", 0)) + 1
	record["visitors_made"] = count
	var entry := {"id": "visitor_%s_%d" % [town.replace("/", "_"), count], "kind": kind,
		"name": _free_name(town, names, draw.randi_range(0, names.size() - 1)),  # 613 amended (6): none the living hold, the draw first.
		"from": str(places[draw.randi_range(0, places.size() - 1)]) if not places.is_empty() else "the road",
		"came": now(), "leaves": now() + draw.randi_range(int(days[0]), int(days[-1])) * maxi(DayNight.day_steps, 1),
		"stock": {}, "news": []}
	var trades := {}
	for who in residents(town):
		for trade: Variant in production.worker(who).get("trades", []):
			trades[str(trade)] = true
	var wares: Array = (kind_rule.get("wares", []) as Array).filter(func(line: Variant) -> bool:
		return line is Dictionary and not trades.has(str(line.get("unless", ""))))
	var draws: Array = kind_rule.get("draw", [3, 5])
	for i in draw.randi_range(int(draws[0]), int(draws[-1])) if not wares.is_empty() else 0:
		var weight := 0.0
		for line: Dictionary in wares:
			weight += float(line.get("weight", 1))
		var pick := draw.randf() * weight
		for line: Dictionary in wares:
			pick -= float(line.get("weight", 1))
			if pick < 0.0:
				var item := str(line["item"])
				entry["stock"][item] = int(entry["stock"].get(item, 0)) + int(line.get("count", 1))
				break
	here.append(entry)
	record["visitors"] = here
	var did := str(visitor_arrives.call(town, entry)) if visitor_arrives.is_valid() else ""
	_note(town, "%s the %s from %s comes to %s%s" % [entry["name"], kind, entry["from"], town, ("; " if did.begins_with("the town ") else ": ") + did if not did.is_empty() else ""])
	visitor_came.emit(town, str(entry["id"]))


## A building kind as the town says it (748 amended (4)): "healers_hut" -> "healers hut".
static func _said(kind: String) -> String:
	return kind.replace("_", " ")


## A building's level as the town says it (748 amended (4); voice: no game
## words in the town's voice): 1 -> "first", 2 -> "second", ...
static func _stage(level: int) -> String:
	var words := ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
	return words[level - 1] if level >= 1 and level <= words.size() else "%dth" % level


func _note(town: String, what: String) -> void:
	var record := _town(town)
	record["log"].append({"step": now(), "what": what})
	if record["log"].size() > LOG_SIZE:
		record["log"].pop_front()
	print(World.masked("[towns] %s: %s, step %d" % [town, what, now()]))


## Threat in town (decision 762): the kind a threat over [param town] is
## ("wolves" or "raid"), "" for none. While it holds its folk shelter
## indoors and its shops are shut (Main).
func threatened(town: String) -> String:
	return str(_towns.get(town, {}).get("threat", {}).get("kind", ""))


## [param town]'s threat (762): {kind, since, seen, held: [who holds it]},
## {} for none.
func threat_of_town(town: String) -> Dictionary:
	return (_towns.get(town, {}).get("threat", {}) as Dictionary).duplicate(true)


## A threat over [param town] seen now (762): raised if there was none (true
## then), else its "seen" now; a raid outranks wolves. [param holder] (say
## economy's balance ending) holds it up until release_threat, whatever is
## seen.
func raise_threat(town: String, kind: String, holder := "") -> bool:
	if town.is_empty() or kind not in THREAT_KINDS:
		return false
	var record := _town(town)
	var threat: Dictionary = record.get("threat", {})
	var raised := threat.is_empty()
	if raised:
		threat = {"kind": kind, "since": now(), "seen": now(), "held": []}
	threat["seen"] = now()
	if kind == "raid":
		threat["kind"] = "raid"
	if not holder.is_empty() and holder not in threat["held"]:
		(threat["held"] as Array).append(holder)
	record["threat"] = threat
	if raised:
		print("[towns] %s: threat raised (%s), step %d" % [town, kind, now()])
	return raised


## [param holder] no longer holds [param town]'s threat up (762); it lifts
## once nothing has been seen for the clear time.
func release_threat(town: String, holder: String) -> void:
	var threat: Dictionary = _towns.get(town, {}).get("threat", {})
	if not threat.is_empty():
		(threat["held"] as Array).erase(holder)


## Every threat held by nobody and unseen for [param clear_steps] lifted
## (762): [{town, kind}] of those lifted.
func lift_stale(clear_steps: int) -> Array[Dictionary]:
	var lifted: Array[Dictionary] = []
	for town: String in _towns:
		var threat: Dictionary = _towns[town].get("threat", {})
		if threat.is_empty() or not (threat.get("held", []) as Array).is_empty() or now() - int(threat.get("seen", 0)) < clear_steps:
			continue
		lifted.append({"town": town, "kind": str(threat.get("kind", ""))})
	for each: Dictionary in lifted:
		lift_threat(each["town"])
	return lifted


## [param town]'s threat gone at once (762; a test, an admin).
func lift_threat(town: String) -> void:
	if _towns.has(town) and _towns[town].has("threat"):
		_towns[town].erase("threat")
		print("[towns] %s: threat lifted, step %d" % [town, now()])


func _town(town: String) -> Dictionary:
	if not _towns.has(town):
		_towns[town] = {"xp": 0, "spent": 0, "residents": [], "buildings": {}, "objectives": [], "captives": [], "taken": {}, "log": [], "founded": false, "to_spread": 0}
	return _towns[town]


# --- Saving --------------------------------------------------------------------------

# --- A town's regard of each player (768) ---------------------------------------------

## The regard's words (voice's): what moved it, name-free.
const REGARD_SHORT := "gave %s the town was short of"
const REGARD_BUILD := "gave gold toward the %s"
const REGARD_HOME := "brought meat home from the hill"
const REGARD_LEFT := "left meat to rot on the hill"
const REGARD_THANKS := "kept the wolves from the fold"
## A raw or a piece of gear handed in while the town holds under twice its
## enough (804, economy's side; voice's words).
const REGARD_USE := "brought %s the town can use"
## How many of a player's recent effects on a town are kept (768's "recent").
const RECENT_KEPT := 5


## [param town]'s regard of [param player_id] moved by [param halves] half
## points (economy.json town_regard: half the herder's weight is one half)
## for [param why] (a clause, no name), within the Standing ladder's most.
## Gains share town_regard.day_most halves a game day per player; losses are
## never capped. Kept on the town's record "regard" {player_id: {halves,
## since, last (-1/0/+1), why [newest last], day, gained}} (saved). The
## halves moved, said in a name-free "[regard]" line.
func regard_move(town: String, player_id: String, halves: int, why: String) -> int:
	if player_id.is_empty() or halves == 0 or not _towns.has(town):
		return 0
	var all: Dictionary = _towns[town].get_or_add("regard", {})
	var stranger := not all.has(player_id)  # The ladder's first step is from "" (a stranger) to known.
	var it: Dictionary = all.get_or_add(player_id, {"halves": 0, "since": now(), "last": 0, "why": [], "day": -1, "gained": 0})
	if halves > 0:
		var day := now() / maxi(DayNight.day_steps, 1)
		if int(it.get("day", -1)) != day:
			it["day"] = day
			it["gained"] = 0
		var room := int(rules.get("town_regard", {}).get("day_most", 4)) - int(it["gained"])
		halves = mini(halves, maxi(room, 0))
		if halves <= 0:
			return 0
		it["gained"] = int(it["gained"]) + halves
	var most := Standing.setting("most") * 2
	var before := int(it["halves"])
	var was := "" if stranger else regard_word(before)
	it["halves"] = clampi(before + halves, -most, most)
	var moved := int(it["halves"]) - before
	if moved == 0:
		return 0
	it["since"] = now()
	it["last"] = signi(moved)
	var reasons: Array = it["why"]
	reasons.append(why)
	while reasons.size() > Standing.setting("why_kept"):
		reasons.pop_front()
	print("[regard] town %s %+d halves: %s" % [town, moved, why])
	if moved > 0:
		regard_rose.emit(town, player_id, moved, why, regard_word(int(it["halves"])), was)
	return moved


## The residents' ladder word for [param halves] of a town's regard (768):
## "known", "trusted" or "wronged".
static func regard_word(halves: int) -> String:
	var points := halves / 2.0
	if points >= Standing.setting("trusted"):
		return "trusted"
	if points <= Standing.setting("wronged"):
		return "wronged"
	return "known"


## [param town]'s regard of [param player_id] for its window (768): {score
## -1..1 (its points over the ladder's top), word (the residents' ladder:
## "" for a stranger), last (-1/0/+1, the last change's way), why}.
func regard(town: String, player_id: String) -> Dictionary:
	var it: Dictionary = _towns.get(town, {}).get("regard", {}).get(player_id, {})
	if it.is_empty():
		return {"score": 0.0, "word": "", "last": 0, "why": []}
	var points := int(it.get("halves", 0)) / 2.0
	var word := regard_word(int(it.get("halves", 0)))
	return {"score": clampf(points / maxf(Standing.setting("top"), 1.0), -1.0, 1.0), "word": word,
		"last": int(it.get("last", 0)), "why": (it.get("why", []) as Array).duplicate()}


## Player [param player_id]'s effect on [param town] (768's "recent":
## donated, sold, gave_gold, brought_home, left_lying) of [param amount]
## [param id], newest last, RECENT_KEPT kept (saved).
func note_recent(town: String, player_id: String, kind: String, id: String, amount: int) -> void:
	if player_id.is_empty() or not _towns.has(town):
		return
	var all: Dictionary = _towns[town].get_or_add("recent", {})
	var mine: Array = all.get_or_add(player_id, [])
	mine.append({"kind": kind, "id": id, "amount": amount})
	while mine.size() > RECENT_KEPT:
		mine.pop_front()


func recent(town: String, player_id: String) -> Array:
	return (_towns.get(town, {}).get("recent", {}).get(player_id, []) as Array).duplicate(true)


## Whether [param town] is thriving (768, the coordinator: its stores at
## comfort and nobody on the dole), held steady: it starts with every raw at
## comfort and stops only below town_regard.thriving_off of it, or with
## anyone on the dole. Kept on the record ("thriving", saved); Towns.tick
## looks each turn.
func thriving(town: String) -> bool:
	if not _towns.has(town):
		return false
	var record: Dictionary = _towns[town]
	var was := bool(record.get("thriving", false))
	var off := float(rules.get("town_regard", {}).get("thriving_off", 0.75))
	var all_full := true
	var none_low := true
	for what: String in rules.get("comfort", {}):
		var want := production.comfort(town, what)
		if what == "gold" or want <= 0:
			continue
		var have := production.stockpile.count(town, what)
		all_full = all_full and have >= want
		none_low = none_low and have >= want * off
	var now_thriving := production.on_dole(town) == 0 and (all_full or was and none_low)
	record["thriving"] = now_thriving
	return now_thriving


## For the snapshot: town -> {xp, spent, residents, buildings, objectives,
## captives, taken (worker id -> times carried off), log, founded,
## to_spread}.
func to_dict() -> Dictionary:
	return _towns.duplicate(true)


## The hill herders' records (640), saved beside the towns ("herders").
func herders_to_dict() -> Dictionary:
	return _herders.duplicate(true)


## herders_to_dict's [param saved] over what is here.
func herders_from_dict(saved: Dictionary) -> void:
	for id: Variant in saved:
		if saved[id] is Dictionary:
			var herd: Dictionary = saved[id]
			_herders[str(id)] = {"since": int(herd.get("since", 0)), "season": str(herd.get("season", "")),
				"lambs": float(herd.get("lambs", 0.0)), "next": int(herd.get("next", 0)), "back": int(herd.get("back", 0)),
				"unsold": maxi(int(herd.get("unsold", 0)), 0)}
			if herd.has("buyer"):
				_herders[str(id)]["buyer"] = str(herd["buyer"])


## to_dict's [param saved] over what is here (after Production). Anything
## that makes no sense is left out with a word.
func from_dict(saved: Dictionary) -> void:
	for town: Variant in saved:
		var entry: Variant = saved[town]
		if not entry is Dictionary:
			print("[towns] the snapshot's town %s makes no sense; left out" % [town])
			continue
		var record := _town(str(town))
		record["xp"] = maxi(int(entry.get("xp", 0)), 0)
		record["founded"] = bool(entry.get("founded", false))
		if entry.has("larder"):
			record["larder"] = int(entry["larder"])
		# Its harvests in (652); a town founded before has had its first.
		record["harvests"] = maxi(int(entry.get("harvests", 1 if record["founded"] else 0)), 0)
		record["to_spread"] = maxi(int(entry.get("to_spread", 0)), 0)
		# A threat over it (762) survives a restart; it lifts by its clear time as before.
		var threat: Variant = entry.get("threat")
		if threat is Dictionary and str((threat as Dictionary).get("kind", "")) in THREAT_KINDS:
			var held: Array = []
			for who: Variant in (threat as Dictionary).get("held", []):
				held.append(str(who))
			record["threat"] = {"kind": str(threat["kind"]), "since": int(threat.get("since", 0)), "seen": int(threat.get("seen", 0)), "held": held}
		record["spent"] = clampi(int(entry.get("spent", 0)), 0, record["xp"])
		for who: Variant in entry.get("residents", []):
			if not production.worker(str(who)).is_empty():
				record["residents"].append(str(who))
		var buildings: Variant = entry.get("buildings", {})
		if buildings is Dictionary:
			for kind: String in buildings:
				var house: Variant = buildings[kind]
				if house is Dictionary and str(house.get("state", "")) in [PLANNED, BUILDING, STANDING, DAMAGED, DISREPAIR, RUIN]:
					record["buildings"][kind] = {"kind": kind, "level": maxi(int(house.get("level", 0)), 0),
						"state": str(house["state"]), "since": int(house.get("since", 0)), "job": int(house.get("job", 0))}
					for day_key: String in ["owed", "neglect", "decay", "ruin"]:  # Its keep (649).
						if house.has(day_key):
							record["buildings"][kind][day_key] = int(house[day_key])
		for done: Variant in entry.get("objectives", []):
			record["objectives"].append(str(done))
		var taken: Variant = entry.get("taken", {})
		if taken is Dictionary:
			for who: Variant in taken:
				record["taken"][str(who)] = maxi(int(taken[who]), 0)
		for each: Variant in entry.get("captives", []):
			# A companion captive is her player's (no worker by that id).
			if each is Dictionary and (not production.worker(str(each.get("id", ""))).is_empty() or str(each.get("id", "")).begins_with("companion:")):
				record["captives"].append({"id": str(each["id"]), "name": str(each.get("name", "")),
					"trade": str(each.get("trade", "")), "origin": str(each.get("origin", "")),
					"purse": int(each.get("purse", 0)), "taken_at": int(each.get("taken_at", 0)),
					"by": str(each.get("by", "")), "held_by": str(each.get("held_by", ""))})
		for line: Variant in entry.get("log", []):
			if line is Dictionary:
				record["log"].append({"step": int(line.get("step", 0)), "what": str(line.get("what", ""))})
		var held_at: Variant = entry.get("strangers", {})
		if held_at is Dictionary:
			for camp: Variant in held_at:
				if held_at[camp] is Array:
					record["strangers"] = record.get("strangers", {})
					record["strangers"][str(camp)] = (held_at[camp] as Array).filter(func(each: Variant) -> bool:
						return each is Dictionary and str(each.get("id", "")) != "" and str(each.get("trade", "")) != "")
		# npc's memory and lawspeaker, kept as they are.
		if entry.get("memory") is Array:
			record["memory"] = (entry["memory"] as Array).duplicate(true)
		if entry.get("lawspeaker") is Dictionary:
			record["lawspeaker"] = (entry["lawspeaker"] as Dictionary).duplicate(true)
		if entry.has("stage"):
			record["stage"] = str(entry["stage"])
		for key: String in ["strain", "decline_day", "upkeep_day", "settling"]:  # Its decline (649; settling, 649 amended (3)).
			if entry.has(key):
				record[key] = int(entry[key])
		if entry.has("falling"):
			record["falling"] = str(entry["falling"])
		if entry.get("gone") is Array:
			record["gone"] = (entry["gone"] as Array).map(func(kind: Variant) -> String: return str(kind))
		if entry.has("lot_walk"):
			record["lot_walk"] = int(entry["lot_walk"])
		record["lot_bare"] = bool(entry.get("lot_bare", false))
		var held_for: Variant = entry.get("held_for", {})
		if held_for is Dictionary:
			for owner: Variant in held_for:
				var uids: Array = []
				for uid: Variant in held_for[owner] if held_for[owner] is Array else []:
					if (uid is int or uid is float) and production.book().has(int(uid)):
						uids.append(int(uid))
				if not uids.is_empty():
					record["held_for"] = record.get("held_for", {})
					record["held_for"][str(owner)] = uids
		var restock: Variant = entry.get("restock", {})
		if restock is Dictionary:
			record["restock"] = {}
			for camp: Variant in restock:
				record["restock"][str(camp)] = int(restock[camp])
		record["strangers_made"] = maxi(int(entry.get("strangers_made", 0)), 0)
		# Its visitors (711), as they are; one without an id or a kind dropped.
		if entry.get("visitors") is Array:
			record["visitors"] = (entry["visitors"] as Array).filter(func(each: Variant) -> bool:
				return each is Dictionary and str(each.get("id", "")) != "" and str(each.get("kind", "")) != "").duplicate(true)
		for key: String in ["visitors_made", "visitor_day"]:
			if entry.has(key):
				record[key] = int(entry[key])
		var due_saved: Variant = entry.get("visitor_due", {})
		if due_saved is Dictionary:
			for kind: Variant in due_saved:
				record.get_or_add("visitor_due", {})[str(kind)] = int(due_saved[kind])  # The trader's last day (770).
		var sought_saved: Variant = entry.get("sought", {})
		if sought_saved is Dictionary:
			for id: Variant in sought_saved:
				var each: Variant = sought_saved[id]
				# A sought is a worker (613): one whose worker is gone is dropped.
				if each is Dictionary and not production.worker(str(id)).is_empty():
					record["sought"] = record.get("sought", {})
					record["sought"][str(id)] = {"id": str(id), "name": str(each.get("name", "")), "trade": str(each.get("trade", "")),
						"place": str(each.get("place", "")), "where": str(each.get("where", "")), "holder": str(each.get("holder", "")),
						"since": int(each.get("since", 0)), "next_try": int(each.get("next_try", 0)), "freed_by": str(each.get("freed_by", "")),
						"story": str(each.get("story", "")), "tries": maxi(int(each.get("tries", 0)), 0), "wandered": bool(each.get("wandered", false)), "door": str(each.get("door", ""))}
					if each.has("why"):
						record["sought"][str(id)]["why"] = str(each["why"])  # 918: why a resident left, kept (a save from before has none: hunger).
		# The trade's times out (613 amended: its variants in turn), the low and when one last wandered off.
		for key: String in ["sought_tries", "low"]:
			if entry.get(key) is Dictionary:
				record[key] = {}
				for each: Variant in entry[key]:
					record[key][str(each)] = int(entry[key][each])
		if entry.has("wandered_at"):
			record["wandered_at"] = int(entry["wandered_at"])
		var crop_saved: Variant = entry.get("crop", {})
		if crop_saved is Dictionary and not crop_saved.is_empty():
			record["crop"] = {"stage": str(crop_saved.get("stage", "")), "growth": maxf(float(crop_saved.get("growth", 0.0)), 0.0),
				"worked": maxi(int(crop_saved.get("worked", 0)), 0), "season": str(crop_saved.get("season", "")),
				"roots": bool(crop_saved.get("roots", false)), "at": int(crop_saved.get("at", 0)), "flattened": int(crop_saved.get("flattened", -1)),
				"look": str(crop_saved.get("look", ""))}
		if entry.has("farmer_wanted"):
			record["farmer_wanted"] = int(entry["farmer_wanted"])
		record["farmers_came"] = maxi(int(entry.get("farmers_came", 0)), 0)
		var cut_due: Variant = entry.get("cut_due", {})
		if cut_due is Dictionary:
			record["cut_due"] = {}
			for who: Variant in cut_due:
				record["cut_due"][str(who)] = int(cut_due[who])
		if entry.has("woodcutter_wanted"):
			record["woodcutter_wanted"] = int(entry["woodcutter_wanted"])
		record["woodcutters_came"] = maxi(int(entry.get("woodcutters_came", 0)), 0)
		if bool(entry.get("gatherers_seated", false)):
			record["gatherers_seated"] = true  # Seated once (767): never again all at once after a restart.
		# Its stand-ins (522 amended (4)): stand-in id to the holder he stands in for, only for a stand-in
		# who is still a worker and its resident; a holder gone by then is _stand_in's to settle (he stays on).
		var stands_saved: Variant = entry.get("stand_ins", {})
		if stands_saved is Dictionary:
			for sid: Variant in stands_saved:
				if not production.worker(str(sid)).is_empty() and str(sid) in record["residents"]:
					record.get_or_add("stand_ins", {})[str(sid)] = str(stands_saved[sid])
		var lacking_saved: Variant = entry.get("gatherers_lacking", {})
		if lacking_saved is Dictionary and not lacking_saved.is_empty():
			record["gatherers_lacking"] = {}
			for trade: Variant in lacking_saved:
				record["gatherers_lacking"][str(trade)] = int(lacking_saved[trade])
		# Its regard of each player and their recent effects (768); a save from
		# before has none: every player a stranger to it, nothing recent.
		var regard_saved: Variant = entry.get("regard", {})
		if regard_saved is Dictionary:
			for who: Variant in regard_saved:
				var it: Variant = regard_saved[who]
				if it is Dictionary:
					var why: Array = []
					for clause: Variant in (it as Dictionary).get("why", []):
						why.append(str(clause))
					record.get_or_add("regard", {})[str(who)] = {"halves": int(it.get("halves", 0)), "since": int(it.get("since", 0)),
						"last": clampi(int(it.get("last", 0)), -1, 1), "why": why, "day": int(it.get("day", -1)), "gained": maxi(int(it.get("gained", 0)), 0)}
		var recent_saved: Variant = entry.get("recent", {})
		if recent_saved is Dictionary:
			for who: Variant in recent_saved:
				if recent_saved[who] is Array:
					var mine: Array = []
					for each: Variant in recent_saved[who]:
						if each is Dictionary:
							mine.append({"kind": str(each.get("kind", "")), "id": str(each.get("id", "")), "amount": int(each.get("amount", 0))})
					record.get_or_add("recent", {})[str(who)] = mine.slice(-RECENT_KEPT)
		if entry.has("thriving"):
			record["thriving"] = bool(entry["thriving"])
		var flock_saved: Variant = entry.get("flock", {})
		if flock_saved is Dictionary and not flock_saved.is_empty():
			record["flock"] = {"count": maxf(float(flock_saved.get("count", 0.0)), 0.0), "season": str(flock_saved.get("season", "")),
				"sheared": bool(flock_saved.get("sheared", false)), "worked": maxi(int(flock_saved.get("worked", 0)), 0), "at": int(flock_saved.get("at", 0))}
		if entry.has("butcher_at"):
			record["butcher_at"] = int(entry["butcher_at"])
			record["butcher_worked"] = maxi(int(entry.get("butcher_worked", 0)), 0)
		if entry.get("fish_due") is Dictionary:
			record["fish_due"] = {}
			for who: Variant in entry["fish_due"]:
				record["fish_due"][str(who)] = int(entry["fish_due"][who])
		for key: String in ["shepherd", "weaver", "butcher", "fisherman"]:
			if entry.has("%s_wanted" % key):
				record["%s_wanted" % key] = int(entry["%s_wanted" % key])
			record["%ss_came" % key] = maxi(int(entry.get("%ss_came" % key, 0)), 0)
		if entry.has("water_at"):
			record["water"] = maxf(float(entry.get("water", 0.0)), 0.0)
			record["water_at"] = int(entry["water_at"])
			record["dry"] = bool(entry.get("dry", false))
