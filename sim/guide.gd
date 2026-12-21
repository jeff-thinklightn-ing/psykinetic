class_name Guide
extends RefCounted
## A companion leading her player somewhere she knows (decision 551; Jeff's
## companion_rewards.md: "a companion who has been to a place can guide
## you there"). What she knows is her record's "roads": the areas she has
## stood in with her player and the places she came within SIGHT of
## (WorldNews' fog, her own), and the dangers she lived through there,
## each an area's, with a weight, beside what she heard of the roads
## (RoadKnowledge, npc's). Phase 2: asked, she refuses a road whose dangers
## reach her nerve (temperament, bond, company), naming the worst, and
## offers to go as far as the last place short of them.
## The walk is on the world's real routes (WorldRoutes): she walks each
## leg's cells and her player's body follows at her heel (Heel's cell, set
## as their move order each tick), at their own pace, in real time; at a
## way out of the area, Main takes them both through (travel). Their own
## step, move, strike or use, a danger she sees, a blow on either, her
## player low, either downed, or no way on, and the walk stops and hands
## control back; within keep_minutes "lead on" takes it up again. Server
## only. One Guide a walk, held by Main by her player's id (her body is
## made afresh in each zone).

## How near a place's cell she comes to know it (WorldNews.SIGHT's 7, not
## read from it: WorldNews loads PlayerRecord, which loads Companion, which
## loads this).
const SIGHT := 7
const NONE := Vector2i(-1, -1)
## A map edge's way out, by side.
const SIDES := {"north": Vector2i(0, -1), "south": Vector2i(0, 1), "east": Vector2i(1, 0), "west": Vector2i(-1, 0)}
## What ends a walk, in words for her voice and the party log, by reason.
const STOPS := {
	"arrived": "you have brought %s there",
	"moved": "%s went their own way",
	"danger": "you saw danger ahead and stopped",
	"struck": "a blow fell and you stopped",
	"hurt": "%s is badly hurt",
	"downed": "one of you went down",
	"lost": "%s is not with you",
	"no_way": "there is no way on from here",
	"unsafe": "it isn't safe ahead",
}

## Where she leads: {key ("area/key" for a place, the area's name for an
## area), kind ("place" | "area"), name, area, cell}; "meet", where a walk
## to a person ends with them (TASK 105: Rolf at his stall), the cell they
## are talked to from (_arrival_cell).
var goal: Dictionary = {}
var pet: Companion
var leader: Player
## When the walk stopped (World.steps), and why ("" while it goes on).
var stopped_at := -1
var stopped := ""
## The leg being walked and its cells still ahead of her.
var _leg: Dictionary = {}
var _cells: Array[Vector2i] = []
## The way out the walk is at (WorldMap.ways' entry), the leg's end cell
## there, and whether Main is taking them through it (after the tick: she
## waits).
var crossing: Dictionary = {}
var crossing_at := NONE
var crossing_now := false
## The cell last given the leader as their move order, and the hp seen.
var _ordered := NONE
## A free body's route to her heel goes to its client this way (695: under
## free walk only the client steers its body, as a click's route): called
## with the path (cells, from the one after its own to the heel), empty when
## the walk ends, and this walk. Main sets it; unset, none is sent.
var send_route := Callable()
## TASK 52: started by his words, his yes to her offer, the map's guide or "lead on" (Main._start_guide); a walk
## not asked steers no body of his (no route sent).
var asked := true
var _hp := Vector2i(-1, -1)
## Leading that reads as leading (decision 708): the cells she stood on
## this area (his route ends lead_gap of them behind her, not beside her),
## a pause (till World.tick) and its cue (WAIT_LOOK a look back,
## WAIT_BECKON waiting for him at a turn or a way out; 0 walking), when she
## last looked back, whether she looked back as he fell behind, the corner
## she last waited at, and whether her set-off line is said (and, taken up
## again, which).
const WAIT_LOOK := 1
const WAIT_BECKON := 2
var wait_cue := 0:
	set(cue):
		wait_cue = cue
		if is_instance_valid(pet) and pet.guide_wait != cue:
			pet.guide_wait = cue  # Replicated (708 amended): her body's beckon.
var _trail: Array[Vector2i] = []
var _pause_until := -1
var _looked_tick := -1
var _looked_far := false
var _waited_at := NONE
var _said_off := false
var _resumed := false
## Whether the walk came into this area by a way and has not stopped since:
## leaving it by a way then is a safe passage (RoadKnowledge.passed).
var clean := false
## The kept-off ground's cells for the leg she walks (980: _walls_here), and
## the cell she stops at, short of a ground her leg's end lies in or cannot
## be walked round (NONE when she walks it to its end).
var _walls: Dictionary = {}
var _halt := NONE

## The ground of the placed creatures that fight, by outdoor area (decision
## 980, TASK 31; the coordinator's ruling (b), 12-08: "a walk the player
## asked for to somewhere else never leads through a den"): each
## {at: its home, reach}, a cell within reach (World.distance) of at one
## where it would notice the walkers from its post or burrow, as it walks
## its patrol. Read from the level's placings, a dead one's too (it comes
## back). A level not outdoor (a laid dungeon, a cave, a house) has none:
## every cell there is some creature's ground, and her walk there is as it
## was, her danger stop its guard.
static var _grounds: Dictionary = {}


## The rules (companion_traits.json "guide").
static func rules() -> Dictionary:
	var table: Variant = CompanionCard.tables().get("guide", {})
	return table if table is Dictionary else {}


static func setting(key: String, otherwise: float) -> float:
	return float(rules().get(key, otherwise))


# --- What she knows -------------------------------------------------------------

## Her roads on [param card] (record.companion): {areas, places, dangers},
## made when missing.
static func roads_of(card: Dictionary) -> Dictionary:
	var roads: Variant = card.get("roads")
	if not roads is Dictionary:
		roads = {}
		card["roads"] = roads
	for key: String in ["areas", "places", "dangers"]:
		if not roads.get(key) is Array:
			roads[key] = []
	return roads


## She stands at [param cell] in [param area] with her player: the area and
## every place of [param places] ({id, cell}) within SIGHT become known.
## True if anything did.
static func observe(card: Dictionary, area: String, cell: Vector2i, places: Array) -> bool:
	var roads := roads_of(card)
	var changed := false
	if not area.is_empty() and not roads["areas"].has(area):
		roads["areas"].append(area)
		changed = true
	for place: Dictionary in places:
		var d: Vector2i = place["cell"] - cell
		if not roads["places"].has(place["id"]) and d.x * d.x + d.y * d.y <= SIGHT * SIGHT:
			roads["places"].append(place["id"])
			changed = true
	return changed


## What she lived through in [param area] ("downed", "taken", "fell",
## "hurt"), on [param day], as a danger of it: its weight from the rules;
## one a day an area and kind (the same day's again is no new one). The
## entry, or {} for none.
static func note_danger(card: Dictionary, area: String, why: String, day: int, place := "") -> Dictionary:
	if area.is_empty():
		return {}
	var dangers: Array = roads_of(card)["dangers"]
	for each: Dictionary in dangers:
		if each.get("area") == area and each.get("why") == why and int(each.get("day", -1)) == day:
			return {}
	var weights: Variant = rules().get("weights", {})
	var entry := {"area": area, "place": place, "why": why, "from": "lived", "day": day,
		"weight": int((weights as Dictionary).get(why, 1)) if weights is Dictionary else 1}
	dangers.append(entry)
	return entry


## How much danger on a road she will walk into (phase 2): her boldness by
## temperament (rules boldness, else boldness_default), her bond with
## [param player_id] (Standing's COMPANION word, rules bond), and
## [param company] other players beside them (rules company each).
static func nerve(card: Dictionary, player_id: String, company: int) -> float:
	var bold: Variant = rules().get("boldness", {})
	var temper := str((card.get("traits", {}) as Dictionary).get("temperament", "")) if card.get("traits") is Dictionary else ""
	var value := float((bold as Dictionary).get(temper, setting("boldness_default", 3.0))) if bold is Dictionary else setting("boldness_default", 3.0)
	var bond: Variant = rules().get("bond", {})
	if bond is Dictionary:
		value += float((bond as Dictionary).get(Standing.words(card, player_id, Standing.COMPANION), 0))
	return value + company * setting("company", 1.0)


## The areas a walk from [param area] at [param cell] to [param to]
## (destinations') crosses, in order, each {area, to: the cell it leaves
## by, or the goal's}: [param routes]' route when they are in, else here
## and there.
static func road_of(routes: WorldRoutes, area: String, cell: Vector2i, to: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if routes != null and routes.is_ready(WorldRoutes.OPEN):
		for leg in routes.route(area, cell, to["area"], to["cell"]):
			if out.is_empty() or out[-1]["area"] != leg["area"]:
				out.append({"area": str(leg["area"]), "to": leg["to"]})
			else:
				out[-1]["to"] = leg["to"]
	if out.is_empty() or out[-1]["area"] != to["area"]:
		if out.is_empty() and area != to["area"]:
			out.append({"area": area, "to": cell})
		out.append({"area": str(to["area"]), "to": to["cell"]})
	return out


## Whether she will walk [param road] (road_of's) with [param player_id]
## on [param day]: {} if so; else {reason (RoadKnowledge's clause), worst,
## as_far (the destination of [param known] she would still lead to, the
## nearest to the way into the first area too dangerous, {} for none)}.
## Refused when the dangers on it (RoadKnowledge.weigh) reach her nerve.
static func refusal(card: Dictionary, player_id: String, road: Array[Dictionary], company: int, day: int,
		holdings: Holdings, known: Array[Dictionary], world_map: WorldMap = null) -> Dictionary:
	var areas: Array = road.map(func(each: Dictionary) -> String: return each["area"])
	var can := nerve(card, player_id, company)
	var weighed := RoadKnowledge.weigh(card, areas, day, holdings, rules())
	if float(weighed["weight"]) <= 0.0 or float(weighed["weight"]) < can:
		return {}
	# As far as she would go: the last area before the dangers ahead of it
	# reach her nerve, and the place there nearest its way on.
	var as_far := {}
	for i in road.size():
		if float(RoadKnowledge.weigh(card, areas.slice(0, i + 1), day, holdings, rules())["weight"]) < can:
			continue
		if i == 0:
			break  # The danger is here: nowhere short of it.
		var last: Dictionary = road[i - 1]
		var best := 1 << 30
		for each in known:
			if each["area"] == last["area"] and World.distance(each["cell"], last["to"]) < best:
				best = World.distance(each["cell"], last["to"])
				as_far = each
		break
	return {"reason": RoadKnowledge.reason(weighed["worst"], day, world_map), "worst": weighed["worst"], "as_far": as_far}


## The places and areas she can lead to, from her roads: a named place she
## has seen (Holdings' [param holdings]), or one of her home area's (551
## amended (3), the coordinator: "she lives there"), and an area of
## [param world_map] she has stood in, with a start to arrive at. Each {key,
## kind, name, area, cell}; places first, then areas, each by name.
static func destinations(card: Dictionary, holdings: Holdings, world_map: WorldMap) -> Array[Dictionary]:
	var roads := roads_of(card)
	var places: Array[Dictionary] = []
	var areas: Array[Dictionary] = []
	if holdings != null:
		var ids: Array = (roads["places"] as Array).duplicate()
		var home: Variant = card.get("home")
		if home is Dictionary and not str(home.get("zone", "")).is_empty():
			for id: String in holdings.places_in(str(home["zone"])):
				if id not in ids:
					ids.append(id)
		for id: Variant in ids:
			var place := holdings.place(str(id))
			if not place.is_empty() and not str(place["name"]).is_empty():
				places.append({"key": place["id"], "kind": "place", "name": str(place["name"]), "area": place["area"], "cell": place["cell"]})
	if world_map != null:
		for name: Variant in roads["areas"]:
			var area: Dictionary = world_map.areas.get(str(name), {})
			var cell := _arrival_of(area)
			if cell != NONE:
				areas.append({"key": str(name), "kind": "area", "name": str(area.get("display_name", name)), "area": str(name), "cell": cell})
	var by_name := func(a: Dictionary, b: Dictionary) -> bool: return a["name"] < b["name"]
	places.sort_custom(by_name)
	areas.sort_custom(by_name)
	return places + areas


## Where a walk to [param area] (WorldMap's) ends: its first start, else a
## spawn point; NONE if it has neither.
static func _arrival_of(area: Dictionary) -> Vector2i:
	var starts: Array = area.get("starts", [])
	if not starts.is_empty():
		return starts[0]
	var spawns: Dictionary = area.get("spawn_points", {})
	for key: String in spawns:
		return spawns[key]
	return NONE


## The destination of [param known] (destinations) that [param text] names,
## the longest name found as whole words ("the" before it or not); {} if
## none.
static func named_in(text: String, known: Array[Dictionary]) -> Dictionary:
	var said := " %s " % _plain(text)
	var best: Dictionary = {}
	for each in known:
		var name := _plain(str(each["name"]))
		if name.begins_with("the "):
			name = name.substr(4)
		if not name.is_empty() and " %s " % name in said and name.length() > _plain(str(best.get("name", ""))).length():
			best = each
	return best


## [param text] in lower case, its punctuation as spaces, single-spaced.
static func _plain(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		out += c if c.is_valid_identifier() or c.is_valid_int() or c == "'" else " "
	return " ".join(out.split(" ", false))


## The words that ask her to lead the way to somewhere named, or ("" for
## the place) to take a stopped walk up again.
const ASK := "(?i)\\b(take|lead|guide|show|bring|walk)\\s+(me|us)\\b.*\\b(to|towards?)\\b|\\b(lead|show)\\s+(me\\s+|us\\s+)?the\\s+way\\b|\\bwhich\\s+way\\s+to\\b|\\b(you\\s+lead|take\\s+the\\s+lead|lead\\s+(us|me|on\\s+to))\\b"
const RESUME := "(?i)^\\W*(lead on|go on|lead the way|carry on|keep going|onwards?)\\W*$"
## Her player's yes to her own offer to lead (551 amended (3)), taken up
## within OFFER_S of her saying it.
const AGREES := "(?i)^\\W*(yes|yeah|yep|yup|aye|sure|ok|okay|alright|all right|please|lead on|lead the way|go on|let'?s go|let'?s|take me|show me|why not|sounds good|of course|i'?d like that|i'?d love that|that would be (nice|good|great|lovely))\\b"
const OFFER_S := 90.0
## Her voice's word on anywhere she does not know the way to (551 amended
## (k), the coordinator: in her own words, never "never offer").
const UNKNOWN_WAY := "Anywhere else, you do not know the way; if it comes up, say so in your own words."
const NO_WAY_YET := "You do not know the way to any place yet; if it comes up, say so in your own words."


## Whether [param text] asks her to lead somewhere.
static func asks(text: String) -> bool:
	return RegEx.create_from_string(ASK).search(text) != null


## Whether [param text] asks her to take the walk up again.
static func asks_resume(text: String) -> bool:
	return RegEx.create_from_string(RESUME).search(text) != null


# --- Kept-off ground (980) ---------------------------------------------------------

## Level [param area] as Level.load_level gives it (Companion.know_level
## hands it on): its grounds (_grounds) made once. None where one of the
## level's own ways lies inside a ground (ways_held, 980 amended (1)).
static func know_level(area: String, level: Dictionary) -> void:
	var grounds := _placed_grounds(level)
	if not grounds.is_empty() and not ways_held(level).is_empty():
		grounds = []
	_grounds[area] = grounds


## The grounds [param level]'s placed fighters keep (980), before the ways'
## rule: out of doors, a square round each fighter's home, its ground_reach.
static func _placed_grounds(level: Dictionary) -> Array[Dictionary]:
	var grounds: Array[Dictionary] = []
	if outdoor(level):
		for spec: Variant in level.get("entities", []):
			if spec is Dictionary and spec.get("home") is Vector2i:
				var reach := ground_reach(spec)
				if reach > 0:
					grounds.append({"at": spec["home"], "reach": reach, "kind": str(spec.get("kind", ""))})
	return grounds


## [param level]'s own ways that lie inside a placed fighter's ground (980
## amended (1), the coordinator's approval 12-10), each "<its way> <cell> in
## <kind>'s ground at <home> (reach n)": its starts, its arrivals (spawn
## points) and its links' cells. A level a player is set down in among its
## fighters, or leaves by a way among them, is entered on purpose, as a laid
## dungeon is: it keeps no ground, her walks there are plain and her danger
## stop is its guard (on main 12-10, the castle: every way of its seven).
static func ways_held(level: Dictionary) -> Array[String]:
	var grounds := _placed_grounds(level)
	var out: Array[String] = []
	if grounds.is_empty():
		return out
	var ways := {}  # Cell -> what it is.
	for start: Variant in level.get("starts", []):
		var cell := _cell_of(start)
		if cell != NONE:
			ways[cell] = "start"
	var arrivals: Variant = level.get("spawn_points", {})
	if arrivals is Dictionary:
		for key: Variant in arrivals:
			var cell := _cell_of(arrivals[key])
			if cell != NONE:
				ways[cell] = "arrival %s" % key
	for link: Variant in level.get("links", []):
		if link is Dictionary:
			var cell := _cell_of(link.get("tile"))
			if cell != NONE:
				ways[cell] = "the way to %s" % link.get("to_map", "?")
	for cell: Vector2i in ways:
		for ground: Dictionary in grounds:
			var at: Vector2i = ground["at"]
			if maxi(absi(cell.x - at.x), absi(cell.y - at.y)) <= int(ground["reach"]):
				out.append("%s %s in %s's ground at %s (reach %d)" % [ways[cell], cell, ground["kind"], at, int(ground["reach"])])
	return out


## A level's cell as a Vector2i (a Vector2i, a Vector2 or an [x, y]), else NONE.
static func _cell_of(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Vector2:
		return Vector2i(value)
	if value is Array and (value as Array).size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return NONE


## Whether [param level] (Level.load_level's, or a level.json's own) is out
## of doors: its terrain's "outdoor" (Level's, from level.json "outdoor").
static func outdoor(level: Dictionary) -> bool:
	var terrain: Variant = level.get("terrain")
	return level.get("outdoor", false) == true or terrain is Dictionary and (terrain as Dictionary).get("outdoor", false) == true


## [param area]'s grounds (_grounds), its level read once if no one handed it.
static func grounds_in(area: String) -> Array:
	if not _grounds.has(area):
		know_level(area, Level.load_level(area) if Level.exists(area) else {})
	return _grounds[area]


## How far from its home a placed creature ([param spec], a level entity's)
## would notice walkers: its sight as it looks about (its kind's senses'
## sight and alert_sight, else its body's sight_range), never under her own
## SIGHT_RANGE (her danger stop's), plus how far its idle takes it (a
## wander's radius, a patrol's loop or route, a gather's point), plus one;
## 0 for one that would not fight a walker: a peaceable kind, a wild beast
## that is not a predator (prey and game run or charge only when hurt).
static func ground_reach(spec: Dictionary) -> int:
	var kind := str(spec.get("kind", ""))
	var row: Variant = Monster.kinds().get(kind)
	if not row is Dictionary or (row as Dictionary).get("peaceable", false) == true:
		return 0
	if str(row.get("side", "")) == "wild" and str(row.get("role", "prey")) != "predator":
		return 0
	var body: Variant = row.get("body", {})
	var sight := int((body as Dictionary).get("sight_range", 7)) if body is Dictionary else 7
	var senses: Variant = row.get("senses", {})
	if senses is Dictionary and not (senses as Dictionary).is_empty():
		sight = int(senses.get("sight", sight)) + int(senses.get("alert_sight", 1))
	var home: Vector2i = spec["home"]
	var idle: Dictionary = spec.get("idle", {}) if spec.get("idle") is Dictionary else {}
	var mode := str(idle.get("mode", ""))
	if mode.is_empty():
		mode = str(Monster.IDLE_MODES.find_key(Monster.idle_of(kind)))
	var roam := 0
	match mode:
		"wander":
			roam = int(idle.get("radius", Monster.WANDER_RADIUS))
		"patrol", "march":
			var route: Array = idle.get("route", [])
			roam = Monster.PATROL_LOOP_RADIUS if route.is_empty() and mode == "patrol" else 0
			for point: Variant in route:
				if point is Vector2i:
					roam = maxi(roam, _apart(home, point))
		"gather":
			roam = _apart(home, idle["point"]) if idle.get("point") is Vector2i else 0
	return maxi(sight, Companion.SIGHT_RANGE) + roam + 1


## Chebyshev cells apart (World.distance's, without World: tests read a level unlaid).
static func _apart(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Whether [param cell] of [param area] is in a ground (grounds_in).
static func in_ground(area: String, cell: Vector2i) -> bool:
	for ground: Dictionary in grounds_in(area):
		if _apart(cell, ground["at"]) <= int(ground["reach"]):
			return true
	return false


## The cells her walk keeps off here, now (980): every ground of her area
## but one she stands in (she leads out of it as she walked in), none on
## her walk to a digging on a yes (950: it ends short of the burrow as
## built).
func _walls_here() -> Dictionary:
	var walls: Dictionary = {}
	if goal.get("first") == "dig" or not FirstSteps.fight_on():
		return walls  # The dig walk unwalled (950); off till the package "a first fight" is on (maps' dens switch it).
	for ground: Dictionary in grounds_in(pet.zone):
		var at: Vector2i = ground["at"]
		var reach := int(ground["reach"])
		if _apart(pet.tile, at) <= reach:
			continue
		for dx in range(-reach, reach + 1):
			for dy in range(-reach, reach + 1):
				walls[at + Vector2i(dx, dy)] = true
	return walls


## [param area]'s grounds as WorldRoutes.set_grounds takes them (981, maps'
## TASK 34): {"x,y" of its home: the square Rect2i}, the larger on a shared home.
static func rects_of(area: String) -> Dictionary:
	var out: Dictionary = {}
	for ground: Dictionary in grounds_in(area):
		var at: Vector2i = ground["at"]
		var reach := int(ground["reach"])
		var id := "%d,%d" % [at.x, at.y]
		var square := Rect2i(at - Vector2i(reach, reach), Vector2i(2 * reach + 1, 2 * reach + 1))
		if not out.has(id) or (out[id] as Rect2i).size.x < square.size.x:
			out[id] = square
	return out


# --- The walk ----------------------------------------------------------------------

func _init(to: Dictionary) -> void:
	goal = to


## The walk takes [param with_pet] and [param with_leader]'s bodies (made
## afresh in each zone).
func bind(with_pet: Companion, with_leader: Player) -> void:
	pet = with_pet
	leader = with_leader
	_leg = {}
	_cells.clear()
	_halt = NONE
	_walls = {}
	_ordered = NONE
	_hp = Vector2i(-1, -1)
	_trail = [pet.tile]
	_pause_until = -1
	wait_cue = 0
	_looked_tick = World.tick
	_waited_at = NONE
	clean = crossing_now and going()
	crossing_now = false


## Whether the walk goes on.
func going() -> bool:
	return stopped.is_empty()


## The walk stops for [param why]: the leader's order it gave dropped.
func stop(why: String) -> void:
	if not stopped.is_empty():
		return
	stopped = why
	stopped_at = World.steps
	clean = false
	_leg = {}
	_cells.clear()
	_halt = NONE
	wait_cue = 0
	_pause_until = -1
	if why == "arrived" and is_instance_valid(leader) and is_instance_valid(pet) and send_route.is_valid():
		_send_to(_arrival_cell())  # There: they come up beside her (708), or within a person's reach (TASK 105).
	elif _ordered != NONE and is_instance_valid(leader) and send_route.is_valid():
		send_route.call([], self)  # Stopped: their client stops steering it.
	_ordered = NONE


## Where her player comes to at her arrival: beside her (Heel's cell, 708);
## on a walk to a person (goal "meet", TASK 105: playtest's newcomer ended
## 4 cells from Rolf, his window's "Step closer to trade."), a cell within
## World.PERSON_REACH of them: beside her when that is within it, else the
## free cell within it nearest her walk's own goal (his counter's front),
## then nearest her player; beside her if none is.
func _arrival_cell() -> Vector2i:
	var beside := Heel.cell(leader, pet)
	if not goal.get("meet") is Vector2i:
		return beside
	var meet: Vector2i = goal["meet"]
	if beside != NONE and World.distance(beside, meet) <= World.PERSON_REACH:
		return beside
	var to: Vector2i = goal["cell"]
	var best := NONE
	for dy in range(-World.PERSON_REACH, World.PERSON_REACH + 1):
		for dx in range(-World.PERSON_REACH, World.PERSON_REACH + 1):
			var at := meet + Vector2i(dx, dy)
			if at != leader.tile and not (World.is_walkable(at) and World.is_free(at) and not World.is_burning(at)):
				continue
			if best == NONE or World.distance(at, to) < World.distance(best, to) \
					or World.distance(at, to) == World.distance(best, to) and World.distance(at, leader.tile) < World.distance(best, leader.tile):
				best = at
	return best if best != NONE else beside


## Taken up again after a stop: going, a fresh route from where she is.
func resume() -> void:
	stopped = ""
	stopped_at = -1
	_leg = {}
	_cells.clear()
	_halt = NONE
	_said_off = false
	_resumed = true


## Whether a stopped walk may still be taken up again (keep_minutes).
func keeps() -> bool:
	return stopped != "arrived" and stopped_at >= 0 \
		and World.steps - stopped_at <= roundi(setting("keep_minutes", 5.0) * 60.0 * World.TICK_RATE)


## One tick of the walk, from her own tick (Intent.GUIDE): "" while it goes
## on; else why it must stop ("arrived", "moved", "danger", "struck",
## "hurt", "downed", "lost", "no_way"), or "cross" with the way out
## ([member crossing]) for Main to take them through. [param routes]:
## the world's routes; [param threat] (entity) -> bool: whether something
## would fight them.
func step(routes: WorldRoutes, threat: Callable) -> String:
	if crossing_now:
		return ""
	if not is_instance_valid(leader) or not leader.spawned or leader.zone != pet.zone:
		return "lost"
	if World.is_downed(leader) or World.is_downed(pet):
		return "downed"
	if _hp.x >= 0 and (leader.hp < _hp.x or pet.hp < _hp.y):
		return "struck"
	_hp = Vector2i(leader.hp, pet.hp)
	if leader.max_hp > 0 and float(leader.hp) / leader.max_hp < setting("hurt_below", 0.5):
		return "hurt"
	if leader.action_order != GridEntity.Order.NONE:
		return "moved"  # (His own walk is his client's word, the "guide" command's "stop", 695; 703: no grid steps.)
	for entity in World.get_entities():
		if entity is Monster and entity.spawned and World.distance(pet.tile, entity.tile) <= Companion.SIGHT_RANGE \
				and threat.call(entity) and (pet.senses == null or pet.senses.sees(entity, -1, false)):
			return "danger"
	if goal.get("bank", false) and pet.zone == goal["area"]:
		# A fishing place (551 amended (3)): its bank nearest her, once she is
		# in its area; there when she could cast from where she stands.
		if not goal.has("banked"):
			var bank := pet.fish_spot_near(goal["cell"], true)
			goal["banked"] = bank != NONE
			if bank != NONE:
				goal["cell"] = bank
				_leg = {}
				_cells.clear()
		var there := Companion.castable(pet.tile) if bool(goal["banked"]) \
			else World.distance(pet.tile, goal["cell"]) <= int(goal.get("arrive", setting("arrive", 3.0)))
		if there:
			return "arrived"
	elif pet.zone == goal["area"] and World.distance(pet.tile, goal["cell"]) <= int(goal.get("arrive", setting("arrive", 3.0))):
		return "arrived"  # A goal's own "arrive" (945: the Mughouse's door, on its cell).
	if _leg.is_empty():
		if pet.zone == goal["area"] and (routes == null or not routes.is_ready(WorldRoutes.OPEN)):
			# Here, before the world's routes are in: a walk here alone.
			_leg = {"area": pet.zone, "from": pet.tile, "to": goal["cell"], "way": {}}
		elif routes == null or not routes.is_ready(WorldRoutes.OPEN):
			return ""  # The routes are not in yet: she waits.
		else:
			var legs := routes.route(pet.zone, pet.tile, goal["area"], goal["cell"])
			if legs.is_empty() and routes.pending(goal["area"], goal["cell"]):
				return ""  # Its walk's field is being made on the pool (maps' TASK 34): she waits a step.
			if legs.is_empty() or legs[0]["area"] != pet.zone or legs[-1].has("meets"):
				return "no_way"
			_leg = legs[0]
		_cells = _walk_of(routes, _leg)
		if _cells.is_empty() and pet.tile != _leg["to"] and _halt == NONE:
			if routes != null and routes.pending(_leg["area"], _leg["to"]):
				_leg = {}
				return ""  # The same: asked again a step later.
			return "no_way"
	if _halt != NONE and (pet.tile == _halt or _cells.is_empty()):
		return "danger"  # 980: at a kept-off ground's edge, short of where she cannot lead (her danger words).
	var near := World.distance(pet.tile, leader.tile)
	_heel()
	var gap := int(setting("lead_gap", 3.0))
	if World.tick < _pause_until:
		World.face(pet, _toward(leader.tile))
		if wait_cue == WAIT_BECKON and near <= gap:
			_pause_until = -1  # He has come up: on.
		else:
			return ""
	wait_cue = 0
	if near <= gap:
		_looked_far = false
	if not (_leg["way"] as Dictionary).is_empty() and World.distance(pet.tile, _leg["to"]) <= 1:
		if near > int(setting("wait", 5.0)):
			_pause(WAIT_BECKON, int(setting("corner_ticks", 30.0)))  # At the way out: they come up first.
			return ""
		crossing = _leg["way"]
		crossing_at = _leg["to"]
		return "cross"
	if near > int(setting("wait", 5.0)):
		_pause(WAIT_BECKON, int(setting("corner_ticks", 30.0)))  # Too far behind: she waits for them.
		return ""
	if World.tick < pet.next_move_tick:
		return ""
	if _said_off and (World.tick - _looked_tick >= int(setting("look_ticks", 60.0)) or near > gap + 1 and not _looked_far):
		_looked_far = near > gap + 1
		_looked_tick = World.tick
		_pause(WAIT_LOOK, int(setting("look_beat_ticks", 8.0)))  # A look back.
		return ""
	if _said_off and near > gap and pet.tile != _waited_at and _at_turn():
		_waited_at = pet.tile
		_pause(WAIT_BECKON, int(setting("corner_ticks", 30.0)))  # A turn: she waits at it for them.
		return ""
	if not _said_off:
		_said_off = true
		_looked_tick = World.tick
		_set_off_line()
	_walk()
	if _trail.is_empty() or _trail.back() != pet.tile:
		_trail.append(pet.tile)
		if _trail.size() > 16:
			_trail.pop_front()
	return ""


## A pause of [param ticks] with [param cue] (708), facing her player.
func _pause(cue: int, ticks: int) -> void:
	wait_cue = cue
	_pause_until = World.tick + ticks
	World.face(pet, _toward(leader.tile))


## The way from her to [param cell], one of World.DIRECTIONS.
func _toward(cell: Vector2i) -> Vector2i:
	var way := Vector2i(signi(cell.x - pet.tile.x), signi(cell.y - pet.tile.y))
	return way if way in World.DIRECTIONS else pet.facing


## Whether she stands where her way turns (708): the step that brought her
## here and her next one at a right angle or more.
func _at_turn() -> bool:
	if _trail.size() < 2 or _cells.is_empty():
		return false
	var came := pet.tile - _trail[_trail.size() - 2]
	var next := _cells[0] - pet.tile if _cells[0] != pet.tile else (_cells[1] - pet.tile if _cells.size() > 1 else Vector2i.ZERO)
	return came != Vector2i.ZERO and next != Vector2i.ZERO and came.x * next.x + came.y * next.y <= 0


## Her line as she sets off (708): the rules' "set_off" lines for her
## temperament (else "default"), the walk taken up again "resume"'s; said
## at once, no model asked.
func _set_off_line() -> void:
	var lines: Variant = rules().get("set_off", {})
	if lines is not Dictionary:
		return
	var temper := str(pet.traits.get("temperament", ""))
	var pick: Variant = lines.get("resume") if _resumed else lines.get(temper, lines.get("default"))
	if pick is Array and not (pick as Array).is_empty():
		pet._say(str(pick[World.tick % (pick as Array).size()]), true, false, Companion.Weight.REPLY)  # His ask's answer (917).


## The cells of [param leg] ahead of her: maps' WorldRoutes.leg_cells
## where it is, else a walk there. 980: kept off the grounds of her area
## (_walls_here) by WorldRoutes' own walk round them (981: leg_cells with
## grounds, no search of hers); one with no walk ([] and not pending: its end
## inside a ground, or no way round) is the plain walk to its first walled
## cell, where she stops (_halt; step: "danger"). [] and pending: asked again
## a step later (step).
func _walk_of(routes: WorldRoutes, leg: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	_halt = NONE
	_walls = _walls_here()
	var keep := not _walls.is_empty() and routes != null and routes.has_method("set_grounds")
	if keep:
		routes.set_grounds(leg["area"], rects_of(leg["area"]))
		cells.assign(routes.leg_cells(leg, WorldRoutes.OPEN, true))
		if cells.is_empty() and pet.tile != leg["to"] and not routes.pending(leg["area"], leg["to"]):
			var plain: Array[Vector2i] = []
			plain.assign(routes.leg_cells(leg))
			var at := plain.find(pet.tile)
			if at != -1:
				plain = plain.slice(at + 1)
			if plain.is_empty():
				return plain  # No plain walk either: step's pending or no_way, as ever.
			var short: Array[Vector2i] = []
			for cell in plain:
				if _walls.has(cell):
					break
				short.append(cell)
			_halt = short.back() if not short.is_empty() else pet.tile
			return short
	elif routes != null and routes.has_method("leg_cells"):
		cells.assign(routes.call("leg_cells", leg))
	else:
		cells.assign(World.find_path(pet.tile, leg["to"], true, null, Heel.STEP_SEARCH_TILES, false, {}, true, World.PATH_FIRE_AVOID))  # Off fire (707); bounded (818 amended).
	var here := cells.find(pet.tile)
	return cells.slice(here + 1) if here != -1 else cells


## One step along the leg; round a body in her way by a short walk to a
## cell a few ahead.
func _walk() -> void:
	while not _cells.is_empty() and _cells[0] == pet.tile:
		_cells.pop_front()
	if _cells.is_empty():
		if pet.tile != _leg["to"] and _halt == NONE:
			Heel.step(pet, _leg["to"], true)
		return
	if World.distance(pet.tile, _cells[0]) > 1:
		# Off her walk (pushed, or round a body in her way): back to it at its
		# nearest cell of the next few, the later on a tie, never back to the
		# one she went round (708: he stands behind her now, often on it).
		var join := 0
		for i in mini(8, _cells.size()):
			if World.distance(pet.tile, _cells[i]) <= World.distance(pet.tile, _cells[join]):
				join = i
		_cells = _cells.slice(join)
		while not _cells.is_empty() and _cells[0] == pet.tile:
			_cells.pop_front()
		if _cells.is_empty():
			return
		if World.distance(pet.tile, _cells[0]) > 1:
			Heel.step(pet, _cells[0], true)
			return
	var next := _cells[0]
	if World.is_burning(next):
		# Fire on the leg's cells (707: maps' routes know none): round it, to
		# the first cell past it, by a way that keeps off fire.
		var beyond := _cells.size() - 1
		for i in _cells.size():
			if not World.is_burning(_cells[i]):
				beyond = i
				break
		var round := World.find_path(pet.tile, _cells[beyond], true, null, 400, false, _walls, true, World.PATH_FIRE_AVOID)
		if not round.is_empty() and World.try_move(pet, round[0] - pet.tile):
			var on := _cells.find(pet.tile)
			if on != -1:
				_cells = _cells.slice(on + 1)
		return
	if World.is_free(next) and World.try_move(pet, next - pet.tile):
		_cells.pop_front()
		return
	var past_at := mini(4, _cells.size() - 1)
	var past := _cells[past_at]
	var path := World.find_path(pet.tile, past, true, null, 200, false, _walls, true, World.PATH_FIRE_AVOID)
	if not path.is_empty() and World.try_move(pet, path[0] - pet.tile):
		var at := _cells.find(pet.tile)
		if at != -1:
			_cells = _cells.slice(at + 1)
		elif not _walls.is_empty():
			# Off her walk on the way round: that way round is her walk to past, then the rest (980: a walk round a
			# ground by WorldRoutes knows no body or fire; joining it again at once took her back to the body).
			# Only with walls kept (the package on): a plain walk is as it was.
			var detour: Array[Vector2i] = []
			detour.assign(path.slice(1))
			detour.append_array(_cells.slice(past_at + 1))
			_cells = detour


## Her player's body follows her, once two or more cells off: a player
## walks free (688, 703), so their client is sent the route to her heel
## each time the heel moves (695), and steers it as a click's route.
func _heel() -> void:
	var gap := int(setting("lead_gap", 3.0))
	if World.distance(leader.tile, pet.tile) <= gap:
		return
	var heel := _behind(gap)
	if heel == NONE or heel == leader.tile:
		return
	if heel != _ordered and send_route.is_valid():
		_send_to(heel)
	_ordered = heel


## The cell [param gap] behind her on her trail (708: he walks behind her,
## not beside her), free, walkable and not burning, else the nearest such
## before it, else Heel's cell; NONE if none.
func _behind(gap: int) -> Vector2i:
	for i in range(_trail.size() - 1 - gap, -1, -1):
		var at := _trail[i]
		if at == leader.tile or World.is_walkable(at) and World.is_free(at) and not World.is_burning(at):
			return at
	return Heel.cell(leader, pet)


## Sends her player's client the route to [param cell] (695).
func _send_to(cell: Vector2i) -> void:
	if cell == NONE:
		return
	var path: Array = []
	for at: Vector2i in World.walk_path(leader.tile, cell, leader, World.PATH_FIRE_AVOID):  # Not led into fire (707).
		path.append([at.x, at.y])
	send_route.call(path, self)


## Why the walk stopped, in words for her voice ("%s" her player's name).
static func stop_words(why: String, who: String) -> String:
	var words: String = STOPS.get(why, "you stopped")
	return words % who if "%s" in words else words
