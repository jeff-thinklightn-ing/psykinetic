class_name Wanderers
extends RefCounted
## A beast drawn to someone fishing (decision 805 amended (2)). Economy
## says when (wanderer_due(pond, player_id, kind, at): a player fishing at a
## pond long enough, once a pond a game day); this brings it. "boar" is one
## boar, "wolf" a pair (WANDER_KINDS). It comes in out of every player's
## sight (just past World.VIEW_TILES from each, on ground with a way to the
## cast cell), walks to the cell they cast from (a march), and is drawn
## (Animal.drawn): a wolf bold whatever the hour, a boar charging what it
## finds instead of bolting, till it is driven off (under half its hp, it
## runs). It is gone, never saved (Snapshot skips an Animal.wanderer) and
## nothing to the herds or the balance:
## - beaten: every one dead, or running and out of everyone's sight;
## - after LINGER_TICKS (90 s) from its coming: any not fighting turn back
##   for the cell they came in at, and go once out of everyone's sight (or
##   there).
## Its drops are its kind's, as any (a boar's meat, hide and tusks).
## One who never strikes back is let be (805 amended (12)): a beast that has
## bitten a body UNANSWERED_BITES times, that body never having struck any
## of its wanderer's beasts, breaks off it and goes the way it came. A
## "wolf" pair comes only to an armed bank (the fisher and every companion
## with them holding or carrying a weapon); to any other, a boar.
## The bank boar (decision 983, package "the bank boar"; BANK_BOAR, every
## tree's piece of it reads that one flag): a pond wanderer's boar goes for
## the one fishing (Animal.drawn_to), turning on another only while that
## one has struck it; any beast of a pond wanderer breaks off a body it has
## put under half its hp, in place of UNANSWERED_BITES; heard tells each
## companion of the fisher's once that it is coming within her hearing, and
## overcome tells its end, driven off or brought down, when the fisher had a
## part in it (his blow on one of its beasts, or a bite on him). Off till
## companions' switch-on: then economy's due at the DUE_CATCHES catch and
## its bite-sooner, her warning, her after line and her bond feed come on
## with it. Since 983, too, on whatever the flag: one that cannot come
## (come's "" for a fisher who is here) tells Economy.wanderer_missed, so
## the visit is not spent.
## World holds one (World.wanderers), stepped after the raids. Server only.

## A pond wanderer of one in play came within a companion's hearing
## (Companion.HEARING_RANGE) of [param companion], one of its fisher's, for
## the first time this visit (983; with BANK_BOAR only). Companions' warning.
signal heard(companion: Companion, beast: Animal, id: String)
## Wanderer [param id] is over, [param how] "driven off" (one or more ran)
## or "brought down" (every beast of it killed), with [param fisher] a part
## in it (983; with BANK_BOAR only): economy's bite-sooner, her after line
## and her bond feed. Never for one that gave up or broke off unanswered.
signal overcome(id: String, fisher: Player, how: String)
## Wanderer [param id]'s visit is over, [param why] as its "ends:" line (983 amended (2), with BANK_BOAR only):
## "beaten" when every beast of it is dead, which may come after overcome told it "driven off" (a beast
## struck down as it fled); companions' line after reads it.
signal ended(id: String, why: String)

## The bank boar's one switch (983): on since companions' switch-on, the
## commit with voice's words and the bullet. Read by every piece: Animal's
## first target, the floor here, heard and overcome, economy's DUE_CATCHES
## and bite-sooner, companions' warning, after line and bond feed.
static var BANK_BOAR := true
## With BANK_BOAR, a visit's wanderer is due no sooner than its fisher's
## catch of this many there (983; economy's _angling reads it), as well as
## its wanderer.after.
const DUE_CATCHES := 3
## How often (ticks) heard is looked for: it walks every entity (983).
const HEARD_EVERY := 5

## Economy's kind -> how many come.
const WANDER_KINDS := {"boar": {"boar": 1}, "wolf": {"wolf": 2}}
## How far past every player's sight it comes in, at most (cells).
const OUT_TILES := 10
## Ticks (10 a second) after its coming before one not fighting gives up.
const LINGER_TICKS := 900
## Its way to the dry cell by the cast: searched this far at most.
const ROUTE_SEARCH_TILES := 6000
## _arrival_cell's searches spend this many tiles between them at most, each
## its bound what the ones before it left (805 amended (24)): a come with no
## way within it brings none (a third of ROUTE_SEARCH_TILES; a shut yard's
## twenty failed searches, 6320 tiles, took 18.8 ms on saturn).
const ARRIVAL_MISS_TILES := 2000
## Each come a pond missed turns _arrival_cell's drawn start this far round
## (805 amended (24); the golden angle, so the turns never repeat a side
## soon): the next cast tries another direction, not the one that failed.
const MISS_TURN := TAU * 0.381966
## A route's waypoints this many steps apart (as Raids' marches).
const WAYPOINT_EVERY := 6
## How far from the cast its dry goal is looked for (805 amended (12)).
const DRY_TILES := 8
## How many of the nearest dry cells are tried for a way from the one
## fishing (a river's far bank is nearer the cast than hers, at times).
const DRY_TRIES := 12
## Bites a beast lands on a body that has never struck back before it breaks
## off it (805 amended (12), the coordinator's ruling on the pond probe: a
## lone newcomer who stood and never struck back died to the one boar, 7
## bites, in every trial).
const UNANSWERED_BITES := 2
## How near the fisher a companion of theirs counts as at the bank (cells).
const BANK_TILES := 12

const NO_CELL := Vector2i(-99999, -99999)

## Whom economy names: player id -> the spawned Player, or null (Main's).
var player_of: Callable
## Each wanderer in play: id -> {area, pond, kind, beasts, arrival, at,
## start, leaving, back, fought, bites, broke}: fought, the bodies that struck
## one of its beasts (instance id -> true); bites, "beast/body" -> bites on a
## body that never struck back; broke, beast -> {body: true} it broke off.
var _in_play := {}
var _made := 0
## Pond -> comes in a row that found no arrival cell (805 amended (24)):
## turns the next one's draw (MISS_TURN); gone when one comes.
var _misses := {}


## Economy's wanderer_due: [param kind] at pond [param pond], for player
## [param player_id], who cast from [param at]. Its id, "" if none can come
## (an unknown kind, the player gone, no cell out of sight with a way in).
func come(pond: String, player_id: String, kind: String, at: Vector2i) -> String:
	if not Net.is_authority() or not WANDER_KINDS.has(kind) or not player_of.is_valid() or not World.spawn_spec.is_valid():
		return ""
	var player: Variant = player_of.call(player_id)
	if not player is Player or not (player as Player).spawned:
		return ""
	var area := (player as Player).zone
	var zone := _zone(area)
	if zone == null:
		_missed(pond, player_id)
		return ""
	if WANDER_KINDS[kind].has("wolf") and not _bank_armed(player as Player):
		# 805 amended (12): the pond probe's wolf pair left a bare companion
		# at 2 and 4 of 20 covering her player's walk away; a pair waits for
		# an armed bank. Economy's roll is unchanged.
		print("[wanderer] %s: a wolf pair waits for an armed bank (someone there bare); a boar comes" % pond)
		kind = "boar"
	if not World.entity_damaged.is_connected(_on_damaged):
		World.entity_damaged.connect(_on_damaged)
	var was := World.zone
	World.enter(zone)
	var id := _start(area, pond, kind, at, (player as Player).tile, player as Player)
	World.enter(was)
	if id.is_empty():
		_missed(pond, player_id)
	return id


## World.step, after the raids: each wanderer's end or its turning back.
func step() -> void:
	if _in_play.is_empty():
		return
	var was := World.zone
	for id: String in _in_play.keys():
		var record: Dictionary = _in_play[id]
		var zone := _zone(record["area"])
		if zone == null or not World.zone_awake(zone):
			_end(id, "its zone sleeps")
			continue
		World.enter(zone)
		_step_one(id, record)
	World.enter(was)


## The ids in play, sorted (tests).
func ids() -> Array[String]:
	var out: Array[String] = []
	out.assign(_in_play.keys())
	out.sort()
	return out


## Wanderer [param id]'s beasts still spawned.
func beasts(id: String) -> Array[Animal]:
	var out: Array[Animal] = []
	if _in_play.has(id):
		for each: Variant in _in_play[id]["beasts"]:
			if is_instance_valid(each) and (each as Animal).spawned:
				out.append(each)
	return out


## Every wanderer gone, no despawns (a test's fresh start).
func clear() -> void:
	_in_play.clear()
	_misses.clear()


# --- Inside -------------------------------------------------------------------------

func _start(area: String, pond: String, kind: String, cast: Vector2i, fisher := NO_CELL, body: Player = null) -> String:
	var at := _dry_by(cast, fisher, body)
	if at == NO_CELL:
		print("[wanderer] none comes to %s: no dry cell she could walk to by the cast at %s" % [pond, cast])
		return ""
	var arrival := _arrival_cell(at, body, int(_misses.get(pond, 0)))
	if arrival == NO_CELL:
		_misses[pond] = int(_misses.get(pond, 0)) + 1
		print("[wanderer] none comes to %s: no cell out of sight with a way to %s (missed %d)" % [pond, at, _misses[pond]])
		return ""
	_misses.erase(pond)
	_made += 1
	var id := "wanderer:%s:%d" % [pond, _made]
	var route := _route(arrival, at, body)
	var record := {"area": area, "pond": pond, "kind": kind, "beasts": [], "arrival": arrival, "at": at,
		"start": World.tick, "leaving": false, "fought": {}, "bites": {}, "broke": {},
		"fisher": body, "his_part": false, "heard": {}, "down": 0}
	var count := 0
	for each: String in WANDER_KINDS[kind]:
		for i in int(WANDER_KINDS[kind][each]):
			var cell := _free_near(arrival, record["beasts"].map(func(b: Animal) -> Vector2i: return b.tile))
			if cell == NO_CELL:
				continue
			count += 1
			var spec := Level._spec_for("monster_" + each, Level.MONSTER_TYPES)
			if spec.is_empty():
				continue
			spec["name"] = "Wanderer_%s_%d" % [id.validate_node_name(), count]
			spec["tile"] = cell
			spec["home"] = at
			spec["idle"] = {"mode": "march", "route": route.duplicate(), "loop": false}
			(spec["props"] as Dictionary)["wanderer"] = id
			Level.arm(spec)
			var made: Variant = World.spawn_spec.call(spec)
			if made is Animal:
				(made as Animal).drawn_to = body  # Its first target with BANK_BOAR (983).
				record["beasts"].append(made)
	if record["beasts"].is_empty():
		return ""
	_in_play[id] = record
	print("[wanderer] %s: %d %s come in at %s for %s (%s)" % [id, record["beasts"].size(), kind, arrival, at, pond])
	return id


func _step_one(id: String, record: Dictionary) -> void:
	var left := beasts(id)
	if left.is_empty():
		_tell_overcome(id, record)
		_end(id, "beaten")
		return
	if World.tick % HEARD_EVERY == 0:
		_tell_heard(id, record, left)  # Its walk over every entity, every HEARD_EVERY ticks only (the coordinator, 983).
	var lingered := World.tick - int(record["start"]) >= LINGER_TICKS
	if lingered and not record["leaving"]:
		record["leaving"] = true
		print("[wanderer] %s gives up and turns back" % id)
	for beast in left:
		if record["leaving"] and beast.drawn and beast.target == null:
			beast.drawn = false
		var broke: Dictionary = record["broke"].get(beast.get_instance_id(), {})
		if not broke.is_empty():
			beast._post = Monster.NO_TILE  # Let be wherever they stand (Monster._letting_be).
			if is_instance_valid(beast.target) and broke.has(beast.target.get_instance_id()) \
					and (str(broke[beast.target.get_instance_id()]) == "floor" or not record["fought"].has(beast.target.get_instance_id())):
				beast.target = null  # Never back to one it broke off this visit.
				beast._foe = null
				beast._calm()
		if beast.drawn:
			continue
		# Driven off or given up: back for the cell it came in at, gone once
		# out of everyone's sight or there. Its way back a march, as it came
		# (805 amended (12)): a walk home in one search (Monster._idle_tick's
		# return) failed from 30 cells on the wilds, and a hurt boar stood
		# 19 cells from her, in sight, till its zone slept. Planned from
		# where it stands once a run is over, again after any later run.
		var back: Dictionary = record.get("back", {})
		if beast.alert == Monster.Alert.FLEEING:
			back.erase(beast.get_instance_id())
		elif not back.has(beast.get_instance_id()):
			back[beast.get_instance_id()] = true
			record["back"] = back
			beast.home = record["arrival"]
			beast.route = _route(beast.tile, record["arrival"])
			beast.route_loop = false
			beast._route_index = 0
			beast._returning = false
			beast.idle = Monster.Idle.MARCH
		if _out_of_sight(beast.tile) or World.distance(beast.tile, record["arrival"]) <= 1:
			World.despawn(beast)
	if not record["leaving"] and beasts(id).all(func(b: Animal) -> bool: return not b.drawn):
		_tell_overcome(id, record)  # 983: told as it breaks, not when it is out of sight (a boar driven off stood in sight, 2 of 20).
	if beasts(id).is_empty():
		if not record["leaving"]:
			_tell_overcome(id, record)
		_end(id, "gone" if record["leaving"] else "driven off")


## heard (983): once a visit for each companion of its fisher's, spawned
## and standing, the first time a beast of it is within her hearing.
func _tell_heard(id: String, record: Dictionary, left: Array[Animal]) -> void:
	var fisher: Variant = record.get("fisher")
	if not BANK_BOAR or not is_instance_valid(fisher):
		return
	for each in World.get_entities():
		if not each is Companion or (each as Companion).keeper != fisher or not each.spawned or each.hp <= 0 \
				or World.is_downed(each) or record["heard"].has(each.get_instance_id()):
			continue
		for beast in left:
			if World.distance(beast.tile, each.tile) <= Companion.HEARING_RANGE:
				record["heard"][each.get_instance_id()] = true
				heard.emit(each as Companion, beast, id)
				break


## overcome (983), once: wanderer [param id] broken, none of its beasts
## drawn any more (driven off, broken off under half, or killed) and its
## time not run out, its fisher a part in it: brought down when every beast of it was killed,
## else driven off (a break-off under half its hp too: they stood till it
## gave up). Nothing for one that gave up unfought (LINGER_TICKS).
func _tell_overcome(id: String, record: Dictionary) -> void:
	var fisher: Variant = record.get("fisher")
	if not BANK_BOAR or not bool(record["his_part"]) or not is_instance_valid(fisher) or bool(record.get("told", false)):
		return
	record["told"] = true
	var how := "brought down" if int(record["down"]) >= (record["beasts"] as Array).size() else "driven off"
	print("[wanderer] %s overcome: %s" % [id, how])
	overcome.emit(id, fisher as Player, how)


## A blow on one of a wanderer's beasts (its striker fights back), or a
## beast's bite on a body that never has (805 amended (12)): bitten
## UNANSWERED_BITES times by one beast, that beast breaks off it: no longer
## drawn, it lets the body be for the visit and goes the way it came. With
## BANK_BOAR (983) the bites' count is not kept: a body under half its hp
## after a bite is broken off, struck back or not; and the fisher's part in
## it (his blow, a bite on him) and each beast killed are noted for
## overcome.
func _on_damaged(target: GridEntity, amount: int, source: GridEntity, _cause: StringName) -> void:
	if amount <= 0 or source == null or not is_instance_valid(source) or not is_instance_valid(target):
		return
	if target is Animal and _in_play.has((target as Animal).wanderer):
		var struck: Dictionary = _in_play[(target as Animal).wanderer]
		struck["fought"][source.get_instance_id()] = true
		if source == struck.get("fisher"):
			struck["his_part"] = true  # His blow (983).
		if target.hp <= 0:
			struck["down"] = int(struck["down"]) + 1  # Killed (983: brought down).
		return
	if not source is Animal or not _in_play.has((source as Animal).wanderer) or not (source as Animal).drawn:
		return
	var beast := source as Animal
	var record: Dictionary = _in_play[beast.wanderer]
	if target == record.get("fisher"):
		record["his_part"] = true  # A bite on him (983).
	if BANK_BOAR:
		# 983: any body it has put under half its hp, fought or not, it
		# breaks off; nobody is downed by a pond wanderer.
		if target.hp * 2 < target.max_hp:
			_break_off(beast, target, record, "floor", "under half its hp")
		return
	if record["fought"].has(target.get_instance_id()):
		return
	var key := "%d/%d" % [beast.get_instance_id(), target.get_instance_id()]
	var bites := int(record["bites"].get(key, 0)) + 1
	record["bites"][key] = bites
	if bites < UNANSWERED_BITES:
		return
	_break_off(beast, target, record, true, "bitten %d times, never struck back" % bites)


## [param beast] breaks off [param target] for the visit ([param why] in
## the log; [param mark] in record's broke: true for one never answered
## (805 amended (12)), "floor" for one put under half (983)): no longer
## drawn, it lets the body be and goes the way it came.
func _break_off(beast: Animal, target: GridEntity, record: Dictionary, mark: Variant, why: String) -> void:
	beast.drawn = false
	if not record["broke"].has(beast.get_instance_id()):
		record["broke"][beast.get_instance_id()] = {}
	record["broke"][beast.get_instance_id()][target.get_instance_id()] = mark
	beast._given_up[target.get_instance_id()] = World.tick + LINGER_TICKS * 2
	beast._post = Monster.NO_TILE
	beast.target = null
	beast._foe = null
	if BANK_BOAR:
		beast._stand_down()  # 983 amended (1): its charge and a wound-up blow end with it.
	beast._calm()
	print("[wanderer] %s breaks off %s: %s" % [beast.name, World.kind_of(target), why])


## Whether everyone at [param fisher]'s bank is armed: they and every
## companion of theirs within BANK_TILES, each holding or carrying a weapon.
func _bank_armed(fisher: Player) -> bool:
	if not _armed(fisher):
		return false
	for each in World.get_entities():
		if each is Companion and (each as Companion).keeper == fisher and each.spawned and each.hp > 0 \
				and World.distance(each.tile, fisher.tile) <= BANK_TILES and not _armed(each):
			return false
	return true


## Whether [param body] holds or carries a weapon (an item tagged "weapon").
static func _armed(body: GridEntity) -> bool:
	for id: String in body.slots:
		if not id.is_empty() and Items.has_tag(id, "weapon"):
			return true
	return false


func _end(id: String, why: String) -> void:
	var record: Dictionary = _in_play[id]
	var was := World.zone
	var zone := _zone(record["area"])
	if zone != null:
		World.enter(zone)
		for each in beasts(id):
			World.despawn(each)
	World.enter(was)
	_in_play.erase(id)
	print("[wanderer] %s ends: %s" % [id, why])
	if BANK_BOAR:
		ended.emit(id, why)


## Economy's wanderer_due could bring none for [param player_id], who is
## here, at pond [param pond] (983): economy is told (wanderer_missed), so
## that visit is not spent and is due again at the next cast.
func _missed(pond: String, player_id: String) -> void:
	print("[wanderer] none came to %s: economy told" % pond)
	if World.economy != null and World.economy.has_method("wanderer_missed"):
		World.economy.call("wanderer_missed", pond, player_id)


## Zone [param area], or null (as Raids finds a wave's).
static func _zone(area: String) -> Zone:
	return World.zones.get(area, World.zone if World.zone != null and World.zone.name == area else null)


## Whether [param cell] is past every player's sight (World in its zone).
func _out_of_sight(cell: Vector2i) -> bool:
	for each in World.sought():
		if each is Player and World.distance(each.tile, cell) <= World.VIEW_TILES:
			return false
	return true


## The wanderer's goal for a cast at [param cast] (805 amended (12); items'
## blind tour of v0.1.210: none ever came, "no cell out of sight with a way
## to" at every water, since economy's cast cell is the water's and
## find_path ends on no unwalkable cell): the cast cell if it is walkable,
## else the walkable cell nearest it within DRY_TILES that the one fishing,
## at [param fisher], can walk to (her own cell counts), so a river's far
## bank is passed over for hers. Any water alike: pond, pool or river.
## NO_CELL if none. Searched as [param by], the one fishing, doors shut
## (_arrival_cell's).
func _dry_by(cast: Vector2i, fisher := NO_CELL, by: GridEntity = null) -> Vector2i:
	if World.is_walkable(cast):
		return cast
	var dry: Array[Vector2i] = []
	for dy in range(-DRY_TILES, DRY_TILES + 1):
		for dx in range(-DRY_TILES, DRY_TILES + 1):
			var cell := cast + Vector2i(dx, dy)
			if (dx != 0 or dy != 0) and World.is_walkable(cell):
				dry.append(cell)
	dry.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := (a - cast).length_squared()
		var db := (b - cast).length_squared()
		return da < db or da == db and (a.y < b.y or a.y == b.y and a.x < b.x))
	for cell in dry.slice(0, DRY_TRIES):
		if fisher == NO_CELL or cell == fisher or not World.find_path(fisher, cell, true, by, ROUTE_SEARCH_TILES, false, {}, false).is_empty():
			return cell
	return NO_CELL


## A walkable free cell just past every player's sight with a way to
## [param at]: rings out from VIEW_TILES + 2, round from a direction drawn
## by the pond; NO_CELL if none. Searched as [param by] (the one fishing):
## his own companion beside him is no wall to his cell (World.find_path's
## ignore), else every search ran its ROUTE_SEARCH_TILES bound out and
## stalled economy's turn (805 amended (23)). Searched as a beast, too
## (805 amended (24)): doors shut (a boar or a wolf opens none), and a real
## way, not the nearest (an arrival behind the forge's door, its route
## through it, stood there and never came, 1 of 20). With no way for any:
## the first search that finds [param at] itself walled in (World's 985
## pocket check) ends it, and its searches spend ARRIVAL_MISS_TILES between
## them at most (a shut yard too big to judge, a river with no ford near), so
## a come that cannot be costs a few ms, not a bound a cell. The pond's
## misses in a row, [param misses], turn the drawn start (MISS_TURN), so a
## cast after a miss tries another side, at the same cost, and the first
## side with a way brings it; with none missed, the draw is as it was.
func _arrival_cell(at: Vector2i, by: GridEntity = null, misses := 0) -> Vector2i:
	var spent := 0
	var draw := RandomNumberGenerator.new()
	draw.seed = hash("%s/%d" % [at, _made])
	var turn := draw.randf() * TAU + misses * MISS_TURN
	for far in range(World.VIEW_TILES + 2, World.VIEW_TILES + 2 + OUT_TILES):
		var steps := far * 8  # About a cell apart round the ring.
		for i in steps:
			var angle := turn + TAU * i / steps
			var cell := at + Vector2i(roundi(cos(angle) * far), roundi(sin(angle) * far))
			if not World.is_walkable(cell) or not World.is_free(cell) or World.is_burning(cell) or not _out_of_sight(cell):
				continue
			var walled: int = World.walled_ends
			var closed: int = World.path_closed
			if not World.find_path(cell, at, true, by, ARRIVAL_MISS_TILES - spent, false, {}, false).is_empty():
				return cell
			spent += World.path_closed - closed
			if World.walled_ends > walled or spent >= ARRIVAL_MISS_TILES:
				return NO_CELL
	return NO_CELL


## A free walkable cell at or beside [param near], not in [param taken].
func _free_near(near: Vector2i, taken: Array) -> Vector2i:
	for ring in 3:
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				var cell := near + Vector2i(dx, dy)
				if cell not in taken and World.is_walkable(cell) and World.is_free(cell):
					return cell
	return NO_CELL


## The march's waypoints from [param from] to [param to], searched as
## [param by] (the one fishing, as _arrival_cell's), doors shut (a beast's).
func _route(from: Vector2i, to: Vector2i, by: GridEntity = null) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var path := World.find_path(from, to, true, by, ROUTE_SEARCH_TILES, true, {}, false)
	for i in range(WAYPOINT_EVERY - 1, path.size() - 1, WAYPOINT_EVERY):
		out.append(path[i])
	out.append(to)
	return out
