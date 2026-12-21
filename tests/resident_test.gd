extends Node
## A companion left in town works there (decision 284): a test town (made in
## code) with a stockpile place the town holds, and a road beside it. Her
## player travels on while she is told to stay on the town's ground: she
## stays, a resident working her trade (her rolled profession's), not
## spawned on the road; her voice is told so; travelling back, she leaves
## her work and follows. Her player leaving the game while she stands there
## does the same, and coming back ends it. Off the town's ground, or not
## told to stay, she goes with them as before.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const TOWN := "rs_town"
const ROAD := "rs_road"
const STORE := "rs_town/store"
const NICHE := "rs_town/niche"  # The refuge of the sought's test (613).
## The shed (decision 391): its inside, and its door's pixel in the layout.
const SHED := Rect2i(13, 1, 2, 3)
const SHED_DOOR_PIXEL := Vector2i(26, 7)
## The keep-moving row's picks (TASK 108's mend): KEEP_IDS fixed ids, 24 picks each at Gar's 81 ticks; their cells in
## all at least KEEP_CELLS, each id's at least KEEP_EACH. The square there has 9 open cells with room (853 amended (7));
## over ids 1 to 60 one id's 24 picks fell on 6 to 9 of them (6 once, 7 five times), so 5 each and 8 in all: a rule
## keeping to two or three cells fails, no single id's draw does.
const KEEP_IDS: Array[int] = [7, 19, 42, 101, 256, 777, 1009, 4096]
const KEEP_CELLS := 8
const KEEP_EACH := 5

var _failures := 0
var _main: Node


func _ready() -> void:
	World.set_process(false)
	Resident.keep_moving = false  # The cases from before 853 read bodies that keep their cell; _test_keep_moving turns it on.
	Net.port = preload("res://tests/test_ports.gd").of(17796)
	Net.companions = true
	Companion.tends_unasked = false  # Her own kit (681 amended (1)): bandaging herself walked her off where the plea's player stood; none of this tests tending.
	Net.state_path = preload("res://tests/test_ports.gd").scratch("resident_test_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_register_levels()
	Net.map_name = TOWN
	await _boot()
	# 613 amended (8): a town with no field and no farmer has one walk in at its next turn (a body in
	# the houses and the square these cases watch): off in this world, as the towns here had no farmer before.
	World.towns.rules.get_or_add("crop", {})["walks_in"] = false
	# 522 amended (4): no stand-in at a bench whose holder these cases park away (a body more in the houses and square).
	World.towns.rules.get_or_add("build_wait", {})["stand_in"] = false
	# Every resident here is steady: a thief's night in the square (decision
	# 404) would move the bodies these cases watch. A static method, not a
	# lambda: a lambda kept in a static Callable outlives this node and
	# crashes the engine at exit.
	Production.type_of = _steady

	_test_stays_when_told()
	_test_stays_when_left()
	_test_goes_when_not_told()
	_test_wilds_town_ground()
	_test_legacy_rests_in_town()
	_test_taken_by_raiders()
	_test_bodies_in_town()
	_test_healer_at_hut()
	_test_healer_age()
	_test_temple_day_flag()
	_test_short_sleep()
	_test_herder()
	_test_settled_goblin()
	_test_lawspeaker_mid_rounds()
	_test_strayed_body()
	_test_sought_cry()  # 613 amended (7): the town's cry for its sought, before the sought test sends the town away.
	_test_sought_body()
	_test_farmer_walks_in()
	_test_home_line()  # 613 amended (9).
	_test_pointers()  # 837.
	_test_sought_band()
	_test_what_is_true()
	_test_rejoin_moved()
	_test_far_walk_kept_route()
	_test_two_sentences()
	_test_sick_body()
	_test_placed_captive()
	_test_aloud()
	_test_hails()
	_test_telling_greetings()
	_test_greet()
	_test_names_never_ids()
	_test_crypt_secrets()
	_test_offer_words()
	_test_monster_talk()
	_test_alms_run()
	_test_herbs()
	_test_resident_voices()
	_test_said_to()
	_test_yes_to_her_offer()
	_test_hand_in_thanked()
	_test_means_in_voice()
	_test_hearsay()
	_test_houses()
	_test_companion_hearsay()
	_test_favour()
	_test_parting()
	_test_recruit()
	_test_whereabouts()
	_test_visible_work()
	_test_field_work()
	_test_quiet_near_hostile()  # Late: its steps move the hail tick's phase the voice tests count on.
	_test_named_enemy()  # Beside it: a named one spawned in the town, no steps.
	_test_visitors()  # After them: its syncs step the world.
	_test_pedlar_stand()  # 711 amended (2): beside the visitors' case, its own pedlars.
	_test_camp_traders()  # 799: the forest camps' traders.
	_test_relic()  # 714: the knight's remains to Aldous.
	_test_vendor()  # 736: the starter stall.
	_test_asked_facts()  # 890: a question answered from the world's data, no steps.
	_test_legs()  # 853 amended (6): routes as a few long legs.
	_test_hut_ruin()  # 733: last, it takes the hut's keeper away.
	_test_bodies_only_near()  # Last: its resident would answer the voice tests.
	_test_keep_moving()  # 853, its moving on (Resident.keep_moving) for itself.
	_test_abed_at_work()  # 751 amended (6).
	_test_reset_keeps_rests()  # After it: a room reset puts the town back.
	_test_threat()  # 762, at the end: a rescued guard and a lit house would move the hail and lamp checks.
	_test_watch()  # 771, after 762's: its guard and its town's folk set aside the same way.
	_test_tavern_keeper()  # 772 amended (2).
	_test_taverner_end_to_end()  # 772 amended (2) with economy's 812.
	_test_inn_night()  # 875: Umbrage at night.
	var any_body: Resident = null
	for entity: GridEntity in World.townsfolk():
		if entity is Resident and (entity as Resident).spawned and any_body == null:
			any_body = entity
	_test_inn_room(any_body)  # 875 amended (2): claims only, no steps.
	_test_posts_live()  # 771 amended (5).
	_test_watch_waves()  # 771 amended (3), the same way.
	_test_guards()  # 791, the same way.
	_test_guard_posts()  # 1008, the same way.
	_test_told_refusals()  # 914.
	_test_lower_first()  # Lore's finding: a name keeps its capital.
	_test_sick_word()  # 501 amended (2): last, as it moves the day on.
	_test_cap_rank()  # 333 amended (4): Main._cap_pick on made-up candidates, no steps.
	_test_beggar()  # 975: last, as it brings two of the folk the cases above parked away home and back.

	Production.type_of = Townsfolk.roll_type
	remove_child(_main)
	_main.free()
	World.clear_zones()
	DirAccess.remove_absolute(Net.state_path)
	Net.state_path = ""
	Net.map_name = ""
	Level.unregister(TOWN)
	Level.unregister(ROAD)
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## Every resident steady (see _ready).
static func _steady(_id: String) -> String:
	return Townsfolk.STEADY


## rs_town: a room of stone (30 x 20 rows of the layout) in a wall, the start
## at (2, 2), the store (a stockpile the town holds) at (5, 3), radius 2, a
## hut at (9, 5) (no walls of its own: its inside, (9, 5) to (11, 7), is a
## home), a healer's hut at (1, 6) (decision 404), and a shed (decision 391:
## no one's home) with walls of its own, its inside (13, 1) to (14, 3), its
## door on the south side between (13, 3) and (13, 4). rs_road: a bare room.
func _register_levels() -> void:
	for level_name: String in [TOWN, ROAD]:
		var rows: Array[String] = []
		for y in 20:
			rows.append("#".repeat(30) if y == 0 or y == 19 else "#" + ".".repeat(28) + "#")
		var spec := {"name": level_name, "centre": [7, 4], "starts": [[2, 2]], "entities": []}
		if level_name == ROAD:
			# A goblin camp in the road level holding a carpenter's daughter of the town (decision 518).
			spec["places"] = {"camp": {"at": [20, 10], "kind": "camp", "radius": 2, "holder": "goblins", "name": "the goblin camp",
				"holds": [{"town": STORE, "resident": "a carpenter's daughter", "name": "Tilda"}]}}
		if level_name == TOWN:
			spec["places"] = {"store": {"at": [5, 3], "kind": "stockpile", "radius": 2, "holder": "town", "name": "the stockpile"},
				"niche": {"at": [14, 10], "kind": "other", "radius": 1, "holder": "nobody", "name": "a niche in the wall"}}  # The barrow's niche, for the runner's test (546).
			# A home for residents' bodies (decision 333): a hut linked to nothing.
			# And a healer's hut (decision 404): a place of its own, no town; and a shed (decision 391).
			spec["buildings"] = [{"slot": "building.hut", "at": [9, 5]}, {"slot": "building.healers_hut", "at": [1, 6], "facing": [0, -1]},
				{"slot": "building.shed", "at": [13, 1], "facing": [0, 1]}]
			# The shed's walls: its outline's edges in the layout's double resolution, the door at (13, 3)'s south edge.
			for y in range(1, 8):
				for x in range(25, 30):
					if y == 1 or y == 7 or x == 25 or x == 29:
						rows[y] = rows[y].substr(0, x) + ("+" if Vector2i(x, y) == SHED_DOOR_PIXEL else "#") + rows[y].substr(x + 1)
		Level.register(level_name, Level.image_from_rows(rows, {Vector2i(2, 2): "start"}), null, spec)


func _boot() -> void:
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	var names := Level.names()
	names.append_array([TOWN, ROAD])
	World.holdings.rebind(WorldMap.build(names))
	_main._world_map = WorldMap.build(names)
	for i in 3:
		World.step()


func _test_stays_when_told() -> void:
	print("\n== told to stay on the town's ground, she stays and works while her player travels on ==")
	var pet := _companion()
	# Her rolled profession may have no trade (a hunter): this one has.
	_main._records[Net.player_id].companion["traits"]["trade"] = "carpenter"
	_check(pet != null and _trade() != "", "(a companion with a trade: %s, %s)" % [
		pet.name if pet != null else "none", _trade() if pet != null else ""])
	var ground := _town_cell(Vector2i(-1, -1))
	_check(ground.x >= 0, "(a walkable cell of the town's ground: %s)" % ground)
	_put(pet, ground)
	_told_to_stay(pet)
	_check(pet.stays_put(), "HOLD, standing as her player's instruction: she stays put")
	var who := "companion:%s" % _pet_name()
	var trade := _trade()
	_main.travel(Net.local_id, ROAD)
	_check(World.zone.name == ROAD and _companion() == null, "her player is on the road, and she is not with them")
	_check(who in World.towns.residents(STORE) and not World.production.worker(who).is_empty()
		and not World.production.worker(who).get("away", true), "she is one of the town's residents, working (%s)" % [World.towns.residents(STORE)])
	var record: PlayerRecord = _main._records[Net.player_id]
	_check(record.companion.get("resident", {}).get("place", "") == STORE and record.companion["resident"]["trade"] == trade,
		"her record says where she works, and at what (%s)" % [record.companion.get("resident", {})])
	var saved := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(saved.companion.get("resident", {}) == record.companion["resident"], "and keeps it through a save and a load")
	record.companion.erase("home")  # As a record from before decision 381 would be.
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(pet != null and pet.tile == ground, "back in the town, she is where she worked (%s)" % [pet.tile if pet != null else "none"])
	_check(World.production.worker(who).get("away", false) and not record.companion.has("resident") and pet.works_as.is_empty(),
		"and leaves her work to go with them, her job waiting")
	_check(pet.home.get("place", "") == STORE and record.companion.get("home", {}).get("trade", "") == trade and "You rest in " in pet.standing_words(),
		"her home town stays with her as she travels (decision 381): %s" % pet.standing_words())
	var old := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	old.companion.erase("home")
	pet.home = old.companion.get("home", {})
	_check(pet.standing_words().is_empty(), "a record from before with no home: no home-town line, nothing else changed")
	pet.home = record.companion["home"]
	var kept: Dictionary = record.companion["home"].duplicate()
	record.companion.erase("home")
	_main._fill_home(record)
	_check(record.companion.get("home", {}) == kept, "a record saved with no home gets its town from her worker record (decision 400): %s" % [record.companion.get("home", {})])
	var nobody := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	nobody.companion.erase("home")
	nobody.companion["name"] = "Nobody_in_town"
	_main._fill_home(nobody)
	_check(not nobody.companion.has("home"), "and none when no worker record names a town")
	_check("You rest in the town here in " in pet.standing_words() and "You know that town well." in pet.standing_words(),
		"in her town: the town here, known well (%s)" % pet.standing_words())
	_check(pet.town_words() == " There is a town here, and you are in it." and pet.town_words() in pet.where_world(),
		"on its ground: a town here, and she is in it (decision 400)")
	var outside := Vector2i(-1, -1)
	for x in range(0, 40):
		for y in range(0, 40):
			if outside.x < 0 and World.is_free(Vector2i(x, y)) and Stockpile.place_at(World.holdings, TOWN, Vector2i(x, y)).is_empty():
				outside = Vector2i(x, y)
	if outside.x >= 0:
		_put(pet, outside)
		_check(pet.town_words() == " There is a town here.", "off its ground, in the same zone: a town here (%s)" % outside)
		_put(pet, ground)


func _test_stays_when_left() -> void:
	print("\n== her player leaves the game while she stands on the town's ground: she works until they are back ==")
	var pet := _companion()
	_settle(pet)
	_put(pet, _town_cell(pet.tile))
	var who := "companion:%s" % _pet_name()
	_main._on_peer_disconnected(Net.local_id)
	World.step()
	_check(pet.spawned and pet.works_as == _trade() and not World.production.worker(who).get("away", true),
		"she stays, as before, and works as the town's %s" % pet.works_as)
	_check("you stay in this town and work as its %s" % pet.works_as in pet.voice_prompt("test"), "her voice is told where she works")
	_main._join_player(Net.local_id, Net.player_id, Net.player_name)
	World.step()
	_check(pet.keeper == _player() and pet.works_as.is_empty() and World.production.worker(who).get("away", false),
		"her player back: she follows again, her job waiting")


func _test_goes_when_not_told() -> void:
	print("\n== not told to stay, or off the town's ground: she goes with them ==")
	var pet := _companion()
	_settle(pet)
	_put(pet, _town_cell(Vector2i(-1, -1)))
	_main.travel(Net.local_id, ROAD)
	_check(_companion() != null, "on the town's ground but not told to stay: she goes with them")
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_put(pet, Vector2i(3, 7))
	_told_to_stay(pet)
	_main.travel(Net.local_id, ROAD)
	var record: PlayerRecord = _main._records[Net.player_id]
	_check(_companion() != null and not record.companion.has("resident"), "told to stay off the town's ground: she goes with them")
	_main.travel(Net.local_id, TOWN)


## The wilds' town (Umbrage, a named room of the level) is town ground
## all over, not only the store's few cells (694 amended: Jeff logged out
## by the well and Pip did not rest).
func _test_wilds_town_ground() -> void:
	print("\n== the whole of the wilds' town is town ground, not only the store's few cells (694 amended) ==")
	var store: Dictionary = World.holdings.place("wilds/store") if World.holdings != null else {}
	_check(not store.is_empty() and World.holdings.holder("wilds/store") == Stockpile.TOWN, "(the wilds' store, held by the town)")
	_check(Stockpile.place_at(World.holdings, "wilds", Vector2i(210, 207)).is_empty(), "(by the well, (210, 207), is off the store's own ground)")
	for cell: Vector2i in [Vector2i(210, 200), Vector2i(210, 207), Vector2i(208, 211), Vector2i(213, 209), Vector2i(204, 217), Vector2i(220, 205)]:
		_check(_main._town_ground("wilds", cell) == "wilds/store", "town ground at %s: the store, the well, the starts, a hut, the forge" % cell)
	_check(_main._town_ground("wilds", Vector2i(151, 233)).is_empty() and _main._town_ground("wilds", Vector2i(128, 128)).is_empty(),
		"the healer's hut out by the trees and the waystone are not the town")
	# Jeff's logout: by the well, Nix along; back on the road, told where she is.
	var record: PlayerRecord = _main._records[Net.player_id]
	var was: String = record.companion["name"]
	record.companion["name"] = "Nix"
	var told: Array[String] = []
	var note := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
	Net.message_received.connect(note)
	_main.travel(Net.local_id, "wilds")
	var pet := _companion()
	_check(World.zone.name == "wilds" and pet != null, "(her player and she are in the wilds)")
	if pet != null:
		_put(_player(), _main._nearest_free(Vector2i(210, 207)))
		_put(pet, _main._nearest_free(Vector2i(211, 208)))
		_main._on_peer_disconnected(Net.local_id)
		_check(record.companion.get("resident", {}).get("place", "") == "wilds/store",
			"gone by the well: she stays in the town, at her trade (%s)" % [record.companion.get("resident", {})])
		World.enter_named(ROAD)
		told.clear()
		_main._join_player(Net.local_id, Net.player_id, Net.player_name)
		_check(_companion() == null and told.any(func(line: String) -> bool: return line.begins_with("Nix is ") and "Go to" in line),
			"back on the road: one line says where she is (%s)" % [told])
		_main.travel(Net.local_id, "wilds")
		_check(_companion() != null and not record.companion.has("resident"), "in the wilds' town she goes with them again")
		_main.travel(Net.local_id, TOWN)
	Net.message_received.disconnect(note)
	record.companion["name"] = was


## Jeff on v0.1.187: logged out by the wilds' ruins with Pip, came back
## at the start tile by the castle (a hostile by his saved tile), and Pip
## was 130 cells off, nothing said. Moved on his rejoin, she comes beside
## him (decision 705): waiting there still, or from her saved tile.
func _test_rejoin_moved() -> void:
	print("
== come back somewhere else in the zone: she is beside them, not left where they parted (705) ==")
	var record: PlayerRecord = _main._records[Net.player_id]
	var was: String = record.companion["name"]
	record.companion["name"] = "Pip"
	_main.travel(Net.local_id, "wilds")
	var pet := _companion()
	_check(World.zone.name == "wilds" and pet != null, "(her player and she are in the wilds)")
	if pet == null:
		record.companion["name"] = was
		_main.travel(Net.local_id, TOWN)
		return
	_put(_player(), _main._nearest_free(Vector2i(126, 152)))
	_put(pet, _main._nearest_free(Vector2i(128, 154)))
	_main._on_peer_disconnected(Net.local_id)
	_check(not pet.spawned and str(record.companion.get("tile_zone", "")) == "wilds", "gone by the ruins: she is kept there, off the world (694 amended (2))")
	record.tile = Vector2i(126, 22)  # Where the join puts him (the start tile, a hostile by the ruins).
	_main._join_player(Net.local_id, Net.player_id, Net.player_name)
	pet = _companion()
	_check(pet != null and World.distance(pet.tile, _player().tile) <= 2 and pet.keeper == _player(),
		"back at the start tile: she is beside them at once (she %s, they %s)" % [pet.tile if pet != null else Vector2i(-1, -1), _player().tile])
	record.companion["name"] = was
	_main.travel(Net.local_id, TOWN)


## A long walk back to her player (decision 704): Pip waited by the ruins
## while Jeff came back in at the wilds' start tile, 130 cells off, and
## the box spent 55 to 507 ms a tick finding the whole way afresh at each
## step. She walks a kept route now, searching again only when it gives
## out or he moves on: a handful of searches, not one a step.
func _test_far_walk_kept_route() -> void:
	print("
== the long walk back across the wilds: a kept route, a handful of searches, not one a step (704) ==")
	_main.travel(Net.local_id, "wilds")
	var pet := _companion()
	var owner := _player()
	_check(World.zone.name == "wilds" and pet != null, "(her player and she are in the wilds)")
	if pet == null:
		_main.travel(Net.local_id, TOWN)
		return
	_put(owner, _main._nearest_free(Vector2i(126, 22)))
	_put(pet, _main._nearest_free(Vector2i(128, 154)))
	var from := Heel.searches
	var worst := 0
	# Her steps alone: Heel.searches counts every body's (the town's resting
	# companions' too), and the town's day is held still for later checks.
	for i in 400:
		pet.next_move_tick = 0
		var t0 := Time.get_ticks_usec()
		Heel.step(pet, owner.tile, true)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		if World.distance(pet.tile, owner.tile) <= Heel.STOP:
			break
	var asked := Heel.searches - from
	_check(World.distance(pet.tile, owner.tile) <= Heel.STOP, "she walks the 130 cells back to him (at %s, he %s)" % [pet.tile, owner.tile])
	_check(asked <= 20, "on a kept route: %d searches for the walk, not one a step (the worst turn %.1f ms)" % [asked, worst / 1000.0])
	_main.travel(Net.local_id, TOWN)


func _test_legacy_rests_in_town() -> void:
	print("\n== Wren, Nix and Pip rest in town between trips when their player leaves the game on its ground; anywhere else they wait, and are beside them when they are back (Jeff's barrow) ==")
	var record: PlayerRecord = _main._records[Net.player_id]
	var was: String = record.companion["name"]
	record.companion["name"] = "Nix"
	var told: Array[String] = []
	var note := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
	Net.message_received.connect(note)
	# Gone from the road (a deploy's restart mid-trip): she waits there.
	_main.travel(Net.local_id, ROAD)
	var pet := _companion()
	_check(pet != null and World.zone.name == ROAD, "(her player and she are on the road)")
	_main._on_peer_disconnected(Net.local_id)
	_check(not pet.spawned and not record.companion.has("resident") and str(record.companion.get("tile_zone", "")) == ROAD,
		"her player gone off town ground: she does not go home; she is kept on the road, off the world (%s)" % [record.companion.get("resident", {})])
	_main._join_player(Net.local_id, Net.player_id, Net.player_name)
	pet = _companion()
	_check(World.zone.name == ROAD and pet != null and pet.keeper == _player() and World.distance(pet.tile, _player().tile) <= 3,
		"back on the road: she is there with them, theirs again")
	# Waiting in a zone they are not back in (a town after death, a start tile): she comes to them.
	_main._on_peer_disconnected(Net.local_id)
	World.enter_named(TOWN)
	told.clear()
	_main._join_player(Net.local_id, Net.player_id, Net.player_name)
	pet = _companion()
	_check(pet != null and pet.zone == TOWN and World.distance(pet.tile, _player().tile) <= 2 and pet.keeper == _player(),
		"back somewhere else: she comes with them, beside them, nobody's left alone on the road (%s)" % [pet.zone if pet != null else "none"])
	_check(not told.any(func(line: String) -> bool: return line.begins_with("Nix is ")), "and nothing says she is elsewhere (%s)" % [told])
	# Gone from the town's own ground: she rests there between trips, and is told of where they are not.
	var store_cell: Vector2i = _main._nearest_free(World.holdings.place(STORE).get("cell", _player().tile))
	_put(pet, store_cell)
	_main._on_peer_disconnected(Net.local_id)
	_check(record.companion.get("resident", {}).get("place", "") == STORE,
		"her player gone on the town's ground: she stays in the town, at her trade (%s)" % [record.companion.get("resident", {})])
	World.enter_named(ROAD)
	told.clear()
	_main._join_player(Net.local_id, Net.player_id, Net.player_name)
	_check(World.zone.name == ROAD and _companion() == null, "her player back on the road: she is in the town, not with them")
	_check(told.any(func(line: String) -> bool: return line.begins_with("Nix is ") and "Go to" in line), "and they are told where she is, and what brings her: %s" % [told])
	Net.message_received.disconnect(note)
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(pet != null and pet.keeper == _player() and not record.companion.has("resident"),
		"in the town she leaves her work and goes with them again")
	record.companion["name"] = was


func _test_taken_by_raiders() -> void:
	print("\n== beaten down by raiders, she is taken, not killed: held till freed, then she waits in the town that freed her (decision 314) ==")
	var record: PlayerRecord = _main._records[Net.player_id]
	var pet := _companion()
	_settle(pet)
	var was_spared: Callable = World.spared
	World.spared = func(target: GridEntity, _source: GridEntity, _cause: StringName) -> String:
		return "raid-7" if target is Companion else ""
	var told: Array[String] = []
	var note := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
	Net.message_received.connect(note)
	World.damage(pet, pet.hp + 5)
	World.spared = was_spared
	_check(not pet.spawned and _companion() == null and record.companion.get("alive", false)
		and record.companion.get("taken", {}).get("by", "") == "raid-7", "off the map, alive, held by the group (%s)" % [record.companion.get("taken", {})])
	_check(record.companion.get("facts", []).any(func(fact: Dictionary) -> bool: return "carried off by raiders" in str(fact["text"])),
		"carried off is a fact about her")
	_check(told.any(func(line: String) -> bool: return "carried them off" in line), "her player is told (%s)" % [told])
	var saved := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(saved.companion.get("taken", {}) == record.companion["taken"], "kept through a save and a load")
	told.clear()
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	Net.message_received.disconnect(note)
	_check(_companion() == null and told.any(func(line: String) -> bool: return "held by them still" in line),
		"held, she is not spawned beside them, and they are told why (%s)" % [told])
	_check(_main.companion_freed(Net.player_id, STORE) and not record.companion.has("taken")
		and record.companion.get("resident", {}).get("place", "") == STORE, "freed by the town: she waits there (%s)" % [record.companion.get("resident", {})])
	_check(record.companion["facts"].any(func(fact: Dictionary) -> bool: return "freed from the raiders" in str(fact["text"])), "and that is a fact about her")
	_check(not _main.companion_freed(Net.player_id, STORE), "not freed twice")
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	_check(_companion() != null and not record.companion.has("resident"), "her player in the town: she joins them again")
	pet = _companion()
	World.spared = func(target: GridEntity, _source: GridEntity, _cause: StringName) -> String:
		return "raid-8" if target is Companion else ""
	World.damage(pet, pet.hp + 5)
	World.spared = was_spared
	_check(_companion() == null and _main.companion_freed(Net.player_id) and _companion() != null
		and World.distance(_companion().tile, _player().tile) <= 2, "freed in the field (her captors beaten): beside her player at once")
	pet = _companion()
	World.spared = func(target: GridEntity, _source: GridEntity, _cause: StringName) -> String:
		return "raid-9" if target is Companion else ""
	World.damage(pet, pet.hp + 5)
	World.spared = was_spared
	World.raids._groups["raid-9"] = {"carries": {"items": [], "captives": ["companion:%s" % Net.player_id]}}
	var facts := (record.companion.get("facts", []) as Array).size()
	var cleared: Array = _main.companion_let_go(Net.player_id)
	_check(not record.companion.has("taken") and cleared.has("companion let go by the raiders") and cleared.has("a raid group's captive")
		and World.raids.carries("raid-9")["captives"].is_empty() and (record.companion.get("facts", []) as Array).size() == facts,
		"let go (672 amended): her record cleared, off the group's captives, no fact (%s)" % [cleared])
	_check(not _main.companion_freed(Net.player_id) and _main.companion_let_go(Net.player_id).is_empty(), "nothing left to free or let go")
	World.raids._groups.erase("raid-9")
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	_check(_companion() != null, "she comes at the next join")


func _test_bodies_in_town() -> void:
	print("\n== residents are bodies in their town: at work, at home or in the square by the hour, hiding from raiders, taken by them (decision 333) ==")
	var phase := DayNight.phase
	var anchor := DayNight.anchor
	DayNight.set_hour(12.0)
	_check(World.towns.note_rescue(STORE, "rs-bram", "Bram", "smith"), "(Bram the smith rescued: a resident of the town)")
	_sync()
	var bram := _body("rs-bram")
	_check(bram != null and bram.label == "Bram" and bram.town == STORE and bram.trade == "smith",
		"a body for him, named by his name alone over his head (%s)" % [bram.label if bram != null else "none"])
	_check(Resident.label_of("Odo", "medicine_man") == "Odo" and Resident.label_of("Wren", "") == "Wren",
		"the name alone whatever the trade (333 amended, 2026-10-22)")
	var look := str(bram.spawn_spec.get("look", "")) if bram != null else ""
	_check(look.begins_with("seed=") and look.contains(" build=") and look.ends_with("apron=yes trade=smith"),
		"his spawn spec carries his look for the character generator (419), the smith's apron on: %s" % look)
	_check(World.townsfolk().size() == 1 and not World.sought().has(bram), "one of the townsfolk, not sought (no monster's tier wakes for him)")
	var hut := Rect2i(9, 5, 3, 3)
	var square := Rect2i(3, 1, 5, 5)
	_check(bram.places["home"] == hut and bram.places["work"] == Main._open_work(square, "smith") and square.encloses(bram.places["work"]),
		"home the hut; no forge, so he works in his own patch of the square (853) (%s)" % [bram.places])
	_step_until(func() -> bool: return bram.doing == Resident.Doing.WORK and square.has_point(bram.tile), 120)
	_check(bram.doing == Resident.Doing.WORK and square.has_point(bram.tile), "noon: at work (%s, at %s)" % [bram.doing, bram.tile])
	DayNight.set_hour(_spell_hour(bram.worker_id))  # His own sleep spell (772).
	_step_until(func() -> bool: return bram.doing == Resident.Doing.HOME and hut.has_point(bram.tile), 150)
	_check(bram.doing == Resident.Doing.HOME and hut.has_point(bram.tile), "night: home in the hut (at %s)" % bram.tile)
	DayNight.set_hour(19.5)
	# A smith's evening is at the inn (decision 404); this town has none, so the square.
	_step_until(func() -> bool: return bram.doing == Resident.Doing.INN and square.has_point(bram.tile), 150)
	_check(bram.doing == Resident.Doing.INN and square.has_point(bram.tile), "evening, the inn's hour in a town with no inn: the square (at %s)" % bram.tile)
	var raider := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "RsRaider%d" % World.tick,
		"tile": _main._nearest_free(Vector2i(2, 7)), "props": {"sight_range": 0}}) as Monster
	_step_until(func() -> bool: return bram.doing == Resident.Doing.HIDE and hut.has_point(bram.tile), 150)
	_check(bram.doing == Resident.Doing.HIDE and hut.has_point(bram.tile), "a raider in sight: he hides at home (at %s)" % bram.tile)
	World.despawn(raider)
	# The raider seen near the store raised the town's threat (762) when the square put Bram near it: lifted,
	# or every later check of the hour finds the folk sheltering (the lawspeaker hid at nine).
	World.towns.lift_threat(STORE)
	World.entity_taken.emit(bram, "raid-9")
	_check(not bram.spawned and _body("rs-bram") == null, "beaten down by raiders: his body is carried off")
	_check("rs-bram" not in World.towns.residents(STORE) and World.towns.captives(STORE).any(func(each: Dictionary) -> bool:
		return each["id"] == "rs-bram" and each["by"] != ""), "and the town's records hold him captive (%s)" % [World.towns.captives(STORE)])
	_sync()
	_check(_body("rs-bram") == null, "held: no body comes back for him")
	World.towns.note_rescue(STORE, "rs-bram", "Bram", "smith")
	World.production.set_away("rs-bram", true)
	_sync()
	_check(_body("rs-bram") == null, "away: no body")
	World.production.set_away("rs-bram", false)
	for i in 14:
		World.towns.note_rescue(STORE, "rs-folk%02d" % i, "Folk%d" % i, "carpenter")
	_sync()
	_check(World.townsfolk().size() == Main.RESIDENTS_MAX, "%d residents: at most %d bodies (%d)" % [15, Main.RESIDENTS_MAX, World.townsfolk().size()])
	_check(not World.townsfolk().any(func(body: GridEntity) -> bool: return (body as Resident).worker_id.begins_with("companion:")),
		"a companion resident has her own body, not one of these")
	var saved: Array[GridEntity] = []
	saved.assign(World.get_entities())
	_check(not Snapshot._entries(saved).any(func(entry: Dictionary) -> bool: return entry["script"] == Main.RESIDENT), "never saved")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	print("\n== a companion resting in town away from her player is a body there too; raiders taking her hold her as her player's (decision 333 amended) ==")
	var other := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(_main._records[Net.player_id].to_dict())))
	other.player_id = "rs-other"
	other.name = "Other"
	other.companion = {"name": "Wren", "alive": true, "facts": [], "resident": {"place": STORE, "zone": TOWN, "trade": ""}}
	_main._records["rs-other"] = other
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	_sync()
	var wren := _body("companion:rs-other")
	_check(wren != null and wren.label == "Wren" and wren.player_id == "rs-other", "Wren, resting (no trade), stands in the town (%s)" % [wren.label if wren != null else "none"])
	_check(_body("companion:" + Net.player_id) == null, "a companion out with her player has no body here")
	_test_no_id_in_names(wren, other)
	if wren != null:
		print("\n== one who left her player: why, and what might bring her back, told her only when that player speaks (581 amended, npc's side) ==")
		# Her worker as Towns.note_companion_in seats one with a trade: "companion:<her name>", her player for its origin.
		World.production.add_worker("companion:Wren", "Wren", ["cook"], STORE, "companion:rs-other")
		World.production.set_left("companion:Wren", "You left Other because they let you bleed out.", "You might go with them again if the town spoke well of them.")
		wren.asked_by = "rs-other"
		var prompt: String = wren.system_for("Other")
		_check(prompt.contains("You left Other because they let you bleed out.") and prompt.contains("You might go with them again if the town spoke well of them."),
			"her own player speaks: both sentences, as written")
		wren.asked_by = Net.player_id
		_check(not wren.system_for("Player").contains("You left Other"), "another player: neither")
		World.production.set_left("companion:Wren", "", "")
		wren.asked_by = "rs-other"
		_check(not wren.system_for("Other").contains("You left Other"), "cleared: neither")
		wren.asked_by = ""
		World.production.set_left("rs-nobody", "x", "y")
		_check(World.production.worker("rs-nobody").is_empty(), "an unknown id: nothing")
	print("\n== the town's word of a player: the mean standing of those who have met them (581 amended, npc's side) ==")
	var met: Array[String] = []
	for id: String in World.production.worker_ids(STORE):
		if not id.begins_with(Townsfolk.COMPANION) and met.size() < 2:
			met.append(id)
	_check(Townsfolk.reputation(World.production, STORE, "rs-rep") == 0.0, "nobody has met them: 0.0")
	var kept_cards: Array[Dictionary] = []
	for i in met.size():
		var card := Townsfolk.card_of(World.production, met[i])
		kept_cards.append(card.duplicate(true))
		card.get_or_add("standing", {})["rs-rep"] = {"score": 2 + i * 3, "met": 0, "since": 0, "why": [], "own": false}
		World.production.set_card(met[i], card)
	_check(met.size() == 2 and is_equal_approx(Townsfolk.reputation(World.production, STORE, "rs-rep"), 3.5), "two who met them, 2 and 5: 3.5, the rest not counted (%s)" % Townsfolk.reputation(World.production, STORE, "rs-rep"))
	_check(Townsfolk.reputation(World.production, "rs_town/nowhere", "rs-rep") == 0.0 and Townsfolk.reputation(World.production, STORE, "") == 0.0, "another town, or no player: 0.0")
	for i in met.size():
		World.production.set_card(met[i], kept_cards[i])
	print("\n== asked to travel, refused: why, told only to the one who asked; a bond written back to the card (686, npc's side) ==")
	var asked_body: Resident = null
	for entity: GridEntity in World.townsfolk():
		if not (entity as Resident).worker_id.begins_with(Townsfolk.COMPANION):
			asked_body = entity as Resident
	_check(asked_body != null, "(a townsperson stands in the town)")
	if asked_body != null:
		var asked_id := asked_body.worker_id
		World.production.set_asked(asked_id, "rs-rep", "Rep asked you to travel with them; you would go only with someone you trust.")
		World.production.set_asked(asked_id, "rs-else", "Else asked you too; you are the town's only smith and cannot leave.")
		asked_body.asked_by = "rs-rep"
		var asked_prompt: String = asked_body.system_for("Rep")
		_check(asked_prompt.contains("you would go only with someone you trust.") and not asked_prompt.contains("Else asked you"), "the one who asked: their refusal only")
		var copy := Production.new()
		copy.from_dict(JSON.parse_string(JSON.stringify(World.production.to_dict())))
		_check(str(copy.worker(asked_id).get("asked", {}).get("rs-else", "")).begins_with("Else asked you"), "kept across a save")
		World.production.set_asked(asked_id, "rs-rep", "")
		_check(not asked_body.system_for("Rep").contains("someone you trust"), "erased: gone")
		asked_body.asked_by = ""
		World.production.set_asked(asked_id, "rs-else", "")
		var bond := {}
		var it := Standing.set_score(bond, "rs-rep", 99, "she travelled with them.", 40)
		_check(int(it["score"]) == Standing.setting("most") and int(it["met"]) == 40 and bool(it["own"]) and it["why"] == ["she travelled with them"],
			"set_score on a stranger: met then, clamped, their own, the reason kept (%s)" % [it])
		Standing.set_score(bond, "rs-rep", -2, "they let her bleed", 50)
		_check(Standing.score(bond, "rs-rep") == -2 and Standing.entry(bond, "rs-rep")["why"].size() == 2 and int(Standing.entry(bond, "rs-rep")["met"]) == 40,
			"set again: the score replaced, reasons added, met kept")
		_check(not Standing.heard(bond, "rs-rep", 1, "x", "y", 60), "hearsay leaves it be")
		print("\n== the admin's quest reset, npc's side: hails, greetings, refusals; standing kept unless asked ==")
		World.production.set_asked(asked_id, "rs-reset", "Reset asked you to come.")
		var reset_card := Townsfolk.card_of(World.production, asked_id)
		Resident.hails_of(reset_card)["to"]["rs-reset"] = 3
		Standing.bump(reset_card, "rs-reset", 2, "brought a fish", 10)
		reset_card["fed_by"] = {"rs-reset": 3, "rs-other": 2}  # 975: the day each fed them.
		World.production.set_card(asked_id, reset_card)
		_main._greet_at["%s|rs-reset" % asked_id] = 1
		_main._rumour_said["%s|rs-reset|3" % STORE] = true
		_main._hail_heard["rs-reset"] = {"x": 3}
		var cleared: Array[String] = _main.quests_forget("rs-reset")
		reset_card = Townsfolk.card_of(World.production, asked_id)
		_check(cleared.has("hails and greetings") and cleared.has("1 refusal to travel") and not _main._greet_at.has("%s|rs-reset" % asked_id)
			and not _main._rumour_said.has("%s|rs-reset|3" % STORE) and not _main._hail_heard.has("rs-reset") and not Resident.hails_of(reset_card)["to"].has("rs-reset")
			and str(World.production.worker(asked_id).get("asked", {}).get("rs-reset", "")).is_empty(), "cleared: %s" % [cleared])
		_check(Standing.score(reset_card, "rs-reset") == 2 and reset_card["fed_by"].has("rs-reset"), "standing kept by default, and who fed them (975)")
		cleared = _main.quests_forget("rs-reset", true)
		_check(cleared == ["standing with 1 resident"] and Standing.entry(Townsfolk.card_of(World.production, asked_id), "rs-reset").is_empty(),
			"with standing: forgotten (%s)" % [cleared])
		var fed_after: Dictionary = Townsfolk.card_of(World.production, asked_id).get("fed_by", {})
		_check(not fed_after.has("rs-reset") and fed_after.has("rs-other"), "with standing: their day of feeding gone from the card, another's kept (975; %s)" % [fed_after])
	print("\n== a companion handed back for good: a resident of her town, settled (686, npc's side) ==")
	World.towns.note_companion_in(STORE, "Sel", "cook", "rs-sel")
	World.production.set_heard("companion:Sel", [{"text": "x"}])
	World.production.set_mind("companion:Sel", "intellect", 9)
	World.production.pay("companion:Sel", 7, "what the town owed: a test")
	World.production.set_owed("companion:Sel", 4)
	World.production.set_loan("companion:Sel", 3.0, true)
	var settled := Townsfolk.settle(World.production, World.towns, "companion:Sel")
	var as_worker := World.production.worker(settled)
	_check(settled == "settled:Sel" and str(as_worker.get("origin", "")) == "settled" and str(as_worker.get("town", "")) == STORE and as_worker.get("trades", []) == ["cook"],
		"Sel settles: settled:Sel, of the town, her trade (%s %s)" % [settled, as_worker.get("origin", "")])
	_check(World.production.worker("companion:Sel").is_empty() and settled in World.towns.residents(STORE) and not "companion:Sel" in World.towns.residents(STORE),
		"her companion worker gone; the new one in her place among the residents")
	_check(int(as_worker.get("intellect", 0)) == 9 and as_worker.get("heard", []).size() == 1 and not Townsfolk.card_of(World.production, settled).is_empty(),
		"her mind and her hearing kept; a resident card rolled")
	_check(int(as_worker.get("purse", 0)) == 7 and int(as_worker.get("owed", 0)) == 4 and is_equal_approx(float(as_worker.get("loan", 0.0)), 3.0) and bool(as_worker.get("working_off", false)),
		"her purse, what the town owes her and her loan go with her (%s %s %s)" % [as_worker.get("purse"), as_worker.get("owed"), as_worker.get("loan")])
	World.towns.note_companion_in(STORE, "Sel", "cook", "rs-sel2")
	var again := Townsfolk.settle(World.production, World.towns, "companion:Sel")
	_check(again == "settled:Sel:2", "another Sel: settled:Sel:2 (%s)" % again)
	_check(Townsfolk.settle(World.production, World.towns, "companion:Nobody") == "" and Townsfolk.settle(World.production, World.towns, "rs-mara") == "", "no such companion, or not one: \"\"")
	for id: String in [settled, again]:
		World.towns.died(STORE, id, "a test ends")
	World.entity_taken.emit(wren, "raid-10")
	_check(not wren.spawned and other.companion.get("taken", {}).get("by", "") == "raid-10" and not other.companion.has("resident"),
		"beaten down by raiders: held as her player's companion (%s)" % [other.companion.get("taken", {})])
	_check(other.companion["facts"].any(func(fact: Dictionary) -> bool: return "carried off by raiders" in str(fact["text"])), "a fact about her")
	_sync()
	_check(_body("companion:rs-other") == null, "held: no body")
	_main._records.erase("rs-other")
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, false)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.phase = phase
	DayNight.anchor = anchor
	DayNight.update()


## The medicine man at the healer's hut (decision 404): economy seats him as
## a worker whose town is the hut's place id; the sync gives him a body at
## the hut, work and home both, by the clock, while someone is near.
func _test_healer_at_hut() -> void:
	print("\n== the medicine man has a body at the healer's hut (decision 404) ==")
	# The hut's place, at its front cell, as maps' 372 makes it for a map (a
	# registered level's places are the spec's: put it in by hand, as return_test does).
	var hut_place := ""
	for building: Dictionary in _main._world_map.areas.get(TOWN, {}).get("buildings", []):
		if str(building.get("slot", "")) == "building.healers_hut":
			var front := Level.front_cell(building["rect"], building.get("facing", Vector2i(0, 1)))
			hut_place = "%s/healers_hut@%d,%d" % [TOWN, front.x, front.y]
			World.holdings._places[hut_place] = {"id": hut_place, "area": TOWN, "key": hut_place.get_slice("/", 1), "cell": front,
				"name": "the healer's hut", "kind": "healers_hut", "radius": 1, "worth": 0, "start": Factions.NOBODY}
	_check(not hut_place.is_empty() and World.holdings.places_in(TOWN).has(hut_place), "(the test town's hut has a place of its own: %s; buildings %s)" % [hut_place,
		_main._world_map.areas.get(TOWN, {}).get("buildings", []).map(func(b: Dictionary) -> String: return str(b.get("slot", "")))])
	var cell: Vector2i = World.holdings.place(hut_place).get("cell", Vector2i.ZERO)
	# The town's folk away: the zone's RESIDENTS_MAX bodies were theirs.
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	_check(World.production.add_worker("medicine_man:" + hut_place, "Oren", ["medicine_man"], hut_place, "wilds"), "(Oren seated at the hut, as economy does)")
	_sync()
	var oren := _body("medicine_man:" + hut_place)
	_check(oren != null and oren.town == hut_place and oren.trade == "medicine_man" and oren.label == "Oren", "a body at the hut, its town the hut's place")
	_check(oren != null and oren.doing == Resident.Doing.WORK and World.distance(oren.tile, cell) <= 3, "at midday he is at his work, in or beside the hut (at %s, the front %s)" % [oren.tile if oren != null else Vector2i.ZERO, cell])
	DayNight.set_hour(_spell_hour(oren.worker_id))  # His own sleep spell (772).
	_step_until(func() -> bool: return oren.doing == Resident.Doing.HOME, 40)
	_check(oren.doing == Resident.Doing.HOME and World.distance(oren.tile, cell) <= 3, "at night he is at home, which is the hut")
	DayNight.set_hour(12.0)
	World.production.set_away("medicine_man:" + hut_place, true)
	_sync()
	_check(_body("medicine_man:" + hut_place) == null, "away (fetched out), no body")
	World.production.set_away("medicine_man:" + hut_place, false)
	_sync()
	_check(_body("medicine_man:" + hut_place) != null, "back, his body again")
	World.production.set_away("medicine_man:" + hut_place, true)
	_sync()


## A healer's old age (decision 759): a term, staggered; at its end he
## leaves unseen, owing nothing, his work done; the nearest town hears, a
## player in the hut's care is told; the hut "empty"; a newcomer of another
## name after vacant_days, with a term of his own.
func _test_healer_age() -> void:
	print("\n== a healer's old age: a term, then he leaves unseen; a newcomer of another name (decision 759) ==")
	const HUT := TOWN + "/healers_hut@2,12"
	World.holdings._places[HUT] = {"id": HUT, "area": TOWN, "key": "healers_hut@2,12", "cell": Vector2i(2, 12), "name": "the healer's hut",
		"kind": "healers_hut", "radius": 1, "worth": 0, "start": Factions.NOBODY}
	World.holdings._holder[HUT] = Factions.NOBODY
	World.holdings._strength[HUT] = 0
	World.holdings._since[HUT] = World.holdings.now()
	var who := "medicine_man:" + HUT
	World.production.add_worker(who, "Wenna", ["medicine_man"], HUT, "wilds")
	World.production.add_workshop(HUT, "medicine_man", HUT)
	World.production.assign(HUT, who)
	World.towns._huts[HUT] = {"state": Towns.STANDING, "level": 1, "job": 0}
	var rule: Dictionary = World.production.rules.get("healers", {}).get("old_age", {})
	var today: int = _main._healer_day()
	_main._healer_terms.erase(HUT)
	_main._healers_age()
	var term: Dictionary = _main._healer_terms.get(HUT, {})
	var lead := int(term.get("until", 0)) - today
	_check(str(term.get("who", "")) == who and lead >= int(rule.get("first_from", 20)) and lead <= int(rule.get("first_to", 160)) and term.get("had", []) == ["Wenna"],
		"one seated before 759: a first term of first_from to first_to days (%s)" % [term])
	_check(not _main.huts_of(TOWN).get(HUT, {}).has("empty"), "kept: no \"empty\" on the hut")
	var player := _player()
	term["until"] = today
	if player != null:
		_put(player, _main._nearest_free(Vector2i(2, 12) + Vector2i(1, 0)))
		_main._healers_age()
		_check(not World.production.worker(who).is_empty(), "his term run, a player beside the hut: he waits, unseen")
		player.zone = "rs_elsewhere"  # Out of sight: the test town is smaller than HEALER_UNSEEN.
	World.production._workers[who]["owed"] = 3
	_main._healers_age()
	_check(not World.production.worker(who).is_empty(), "owed by a town: he waits (a debt never written off)")
	World.production._workers[who]["owed"] = 0
	var told: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	var player_id: String = player.player_id if player != null else ""
	var record: PlayerRecord = _main._records.get(player_id)
	if record != null:
		record.care[HUT] = true
	var town: String = _main._hut_town(HUT)
	var far: bool = player == null or player.zone != TOWN
	_main._healers_age()
	Net.message_received.disconnect(heard)
	if record != null:
		record.care.erase(HUT)
	if player != null:
		player.zone = TOWN
	var lines: Dictionary = Townsfolk.rules().get("healer_left", {})
	_check(far and World.production.worker(who).is_empty() and str(World.production.workshop(HUT).get("worker", "x")).is_empty(),
		"nobody near, nothing owed: Wenna leaves; the workshop stands empty")
	var learned: bool = town.is_empty() or World.towns.residents(town).any(func(id: String) -> bool:
		return Townsfolk.card_of(World.production, id).get("facts", []).any(func(fact: Dictionary) -> bool:
			return str(fact.get("text", "")) == str(lines.get("heard", "")) % "Wenna"))
	_check(learned, "the nearest town's people heard (%s)" % town)
	_check(record == null or _main._peer_of(player_id) == 0 or told.has(str(lines.get("told", "")) % "Wenna"), "the player in the hut's care told (%s)" % [told])
	_check(bool(_main.huts_of(TOWN).get(HUT, {}).get("empty", false)), "the hut is \"empty\" in the huts message")
	World.towns._huts[HUT]["empty_since"] = today - int(World.production.rules.get("healers", {}).get("vacant_days", 21))
	_main._seat_healers()
	var next := str(World.production.workshop(HUT).get("worker", ""))
	var newcomer := str(World.production.worker(next).get("name", ""))
	term = _main._healer_terms.get(HUT, {})
	lead = int(term.get("until", 0)) - today
	var spread := int(rule.get("spread", 80))
	_check(not next.is_empty() and not newcomer.is_empty() and newcomer != "Wenna" and term.get("had", []).has("Wenna") and term.get("had", []).has(newcomer),
		"vacant_days on: a newcomer, never Wenna again (%s)" % newcomer)
	_check(lead >= int(rule.get("days", 160)) - spread / 2 and lead <= int(rule.get("days", 160)) + spread / 2, "his own term: days ± spread / 2 (%d)" % lead)
	World.towns._huts[HUT].erase("empty_since")
	_check(not _main.huts_of(TOWN).get(HUT, {}).has("empty"), "kept again: \"empty\" gone")
	World.production.remove_worker(next)
	World.towns._huts.erase(HUT)
	_main._healer_terms.erase(HUT)
	_main._huts_empty.erase(HUT)
	World.holdings._places.erase(HUT)
	World.holdings._holder.erase(HUT)
	World.holdings._strength.erase(HUT)
	World.holdings._since.erase(HUT)


## Threat in town (decision 762): a raider inside the town's reach raises
## it; its folk shelter (the guard turns out), Barter is off and refused,
## a click gets the sheltering line; a sleeper abed under a roof sleeps on;
## unseen for the clear time it lifts with an all-clear; a holder keeps it
## up until it lets go; the "town" message carries it.
## The middle of resident [param worker_id]'s sleep spell (772), an hour.
func _spell_hour(worker_id: String) -> float:
	var spell := Townsfolk.sleep_spell(worker_id)
	return fposmod(spell.x + fposmod(spell.y - spell.x, 24.0) / 2.0, 24.0)


func _test_threat() -> void:
	print("\n== threat in town: folk shelter, shops shut, a guard turns out, the all-clear (decision 762) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	_main._home_owners.erase(STORE)  # TASK 98: a fresh town, a fresh deal of its beds (Bram's house is the hut).
	World.towns.lift_threat(STORE)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-bram", "Bram", "smith")
	World.production.set_away("rs-bram", false)
	World.towns.note_rescue(STORE, "rs-gunn", "Gunn", "guard")
	_sync()
	var bram := _body("rs-bram")
	var gunn := _body("rs-gunn")
	_check(bram != null and gunn != null, "(Bram the smith and Gunn the guard have bodies)")
	if bram == null or gunn == null:
		return
	_check(_main._barters(bram), "(no threat: Bram barters)")
	# In person (562 amended (5); Jeff: Hob's potions "too far"): World.reaches is a pack's, never a resident's.
	var dealer := _player()
	if dealer != null:
		var answers: Array[Dictionary] = []
		var spoken: Array[Dictionary] = []
		var answered := func(kind: String, data: Dictionary) -> void:
			if kind == "barter":
				answers.append(data)
			elif kind == "speech":
				spoken.append(data)
		var smithed: Array = (Townsfolk.rules().get("empty_shelf", {}).get("smithed", []) as Array).map(func(line: Variant) -> String: return str(line))
		Net.message_received.connect(answered)
		for each: Array in [[1, ""], [3, ""], [6, "too far away"]]:
			_put(dealer, _main._nearest_free(bram.tile + Vector2i(int(each[0]), 0)))
			var off := World.distance(dealer.tile, bram.tile)
			var want: String = each[1] if off <= World.PERSON_REACH else "too far away"
			answers.clear()
			spoken.clear()
			_main._on_command(dealer, "barter", {"resident": str(bram.get_path())})
			_check(answers.size() == 1 and str(answers[0].get("why")) == want, "a barter with Bram %d off: why \"%s\" (%s)" % [off, want, answers])
			# Nothing of his own made (562 amended (6)): he says so, a smith's line; the window comes all the same.
			var bare: bool = answers.size() == 1 and (answers[0].get("goods", []) as Array).is_empty()
			if want.is_empty():
				_check(not bare or (spoken.size() == 1 and str(spoken[0]["speaker"]) == "Bram" and str(spoken[0]["text"]) in smithed),
					"his shelf bare: he says so, a smith's line (%s)" % [spoken])
			else:
				_check(spoken.is_empty(), "too far: no word of his shelf (%s)" % [spoken])
			if off <= World.PERSON_REACH:
				_check(World.try_barter(dealer, bram, [], [], 0, bram.worker_id) == "nothing to trade", "and a trade reaches him (not \"nobody to trade with here\")")
		# 562 amended (10): a trade nothing is made by has no shelf to be bare (Maud the carpenter said "Come back tomorrow").
		_check(not Main.makes_goods(["carpenter"]) and Main.makes_goods(["smith"]) and Main.makes_goods(["medicine_man"]),
			"562am10: nothing is made by a carpenter; a smith and a medicine man make things")
		World.towns.note_rescue(STORE, "rs-maud", "Maud", "carpenter")
		World.production.set_away("rs-maud", false)
		_sync()
		var maud := _body("rs-maud")
		_check(maud != null, "(Maud the carpenter has a body)")
		if maud != null:
			_put(dealer, _main._nearest_free(maud.tile + Vector2i(1, 0)))
			answers.clear()
			spoken.clear()
			_main._on_command(dealer, "barter", {"resident": str(maud.get_path())})
			var shelf_lines: Array = []
			for lines: Variant in (Townsfolk.rules().get("empty_shelf", {}) as Dictionary).values():
				shelf_lines.append_array((lines as Array).map(func(line: Variant) -> String: return str(line)))
			_check(answers.size() == 1 and spoken.all(func(d: Dictionary) -> bool: return not str(d["text"]) in shelf_lines),
				"562am10: Maud the carpenter, bartered in person, says no shelf line (%s)" % [spoken])
		World.production.set_away("rs-maud", true)
		Net.message_received.disconnect(answered)
	var hut := Rect2i(9, 5, 3, 3)
	var raider := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "RsThreat%d" % World.tick,
		"tile": _main._nearest_free(Vector2i(2, 7)), "props": {"sight_range": 0}}) as Monster
	var told: Array[Dictionary] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind in ["town", "party", "speech", "barter"]:
			told.append({"kind": kind, "data": data})
	Net.message_received.connect(heard)
	_sync()
	_check(World.towns.threatened(STORE) == "raid", "a raider inside the town's reach: a raid threat (%s)" % [World.towns.threat_of_town(STORE)])
	_check(told.any(func(each: Dictionary) -> bool: return each["kind"] == "town" and each["data"].get("town") == STORE and each["data"].get("threat") == "raid"),
		"every peer told: the \"town\" message carries \"threat\"")
	_check(bram.sheltering and bram.places.get("shelter") == hut and bool(bram.places.get("bed_roofed", false)), "Bram shelters, his shelter his house (%s)" % [bram.places.get("shelter")])
	_step_until(func() -> bool: return bram.doing == Resident.Doing.HIDE and hut.has_point(bram.tile) and gunn.doing == Resident.Doing.SQUARE, 150)
	_check(bram.doing == Resident.Doing.HIDE and hut.has_point(bram.tile), "and goes indoors (at %s)" % [bram.tile])
	_check(gunn.doing == Resident.Doing.SQUARE, "the guard turns out to the square, not indoors (%s)" % [gunn.doing])
	_check(not _main._barters(bram), "no Barter on the bar while it holds")
	# 762 amended, ui's side: a joined client has no holdings; the replicated flag alone hides Barter.
	var holdings := World.holdings
	World.holdings = null
	_check(_main._threat_near(bram.tile).is_empty() and not _main._barters(bram), "as a joined client sees it (no holdings): his sheltering alone, no Barter")
	World.holdings = holdings
	var player := _player()
	if player != null:
		_put(player, _main._nearest_free(bram.tile + Vector2i(1, 0)))
		told.clear()
		_main._on_command(player, "barter", {"resident": str(bram.get_path())})
		var refused: Array = Townsfolk.rules().get("threat", {}).get("refused", {}).get("raid", [])
		_check(not told.any(func(each: Dictionary) -> bool: return each["kind"] == "barter")
			and told.any(func(each: Dictionary) -> bool: return each["kind"] == "party" and refused.any(func(line: Variant) -> bool: return each["data"]["text"] == str(line) % "Bram")),
			"a barter with him refused, the refusal line, no window (%s)" % [told])
		told.clear()
		_main._resident_fight_at.clear()
		_main._greet_at.clear()
		_main._greeted(player, bram)
		var sheltering: Array = Townsfolk.rules().get("threat", {}).get("sheltering", {}).get("raid", [])
		_check(told.any(func(each: Dictionary) -> bool: return each["kind"] == "speech" and str(each["data"]["text"]) in sheltering.map(func(line: Variant) -> String: return str(line))),
			"a click: his sheltering line (%s)" % [told])
	World.despawn(raider)
	# Unseen for the clear time: lifted, the folk out, one of them says so.
	var clear := maxi(int(float(DayNight.day_steps) * Main.THREAT_CLEAR_HOURS / 24.0), 1)
	_main._sync_residents()
	_check(World.towns.threatened(STORE) == "raid", "the raider gone: it holds a while yet")
	World.towns._towns[STORE]["threat"]["seen"] = World.towns.now() - clear - 1
	if player != null:
		_put(player, _main._nearest_free(bram.tile + Vector2i(1, 0)))  # Beside Bram, the guard further off.
	told.clear()
	_main._sync_residents()
	var all_clear: Array = Townsfolk.rules().get("threat", {}).get("all_clear", {}).get("raid", [])
	if player != null:
		# 762 amended (4) (the coordinator, after playtest's badly 3: nobody heard it): every player in the town
		# hears it, from the guard who turned out, however far, before the townsperson beside them.
		var from: Array = told.filter(func(each: Dictionary) -> bool: return each["kind"] == "speech").map(func(each: Dictionary) -> String: return str(each["data"]["speaker"]))
		_check(from == ["Gunn"], "the all-clear to the player beside Bram: from Gunn the guard, %d cells off (%s)" % [World.distance(player.tile, gunn.tile), from])
	_check(World.towns.threatened(STORE).is_empty() and not bram.sheltering and not gunn.sheltering, "unseen for %d steps: lifted, nobody sheltering" % clear)
	_check(told.any(func(each: Dictionary) -> bool: return each["kind"] == "speech" and str(each["data"]["text"]) in all_clear.map(func(line: Variant) -> String: return str(line)))
		and told.any(func(each: Dictionary) -> bool: return each["kind"] == "town" and each["data"].get("town") == STORE and not each["data"].has("threat")),
		"the all-clear said, and every peer told it is gone (%s)" % [told])
	_check(_main._barters(bram), "Barter again")
	# Held up by another (economy's balance ending): it holds unseen until let go.
	_main._raise_threat(STORE, "wolves", "rs-pack")
	World.towns._towns[STORE]["threat"]["seen"] = World.towns.now() - clear - 1
	_main._sync_residents()
	_check(World.towns.threatened(STORE) == "wolves", "held up by its holder: it stays, unseen")
	World.towns.release_threat(STORE, "rs-pack")
	gunn.trade = "cook"  # No guard up (762 amended (4)): the townsperson nearest the player says it.
	told.clear()
	_main._sync_residents()
	gunn.trade = "guard"
	_check(World.towns.threatened(STORE).is_empty(), "let go, unseen: lifted")
	if player != null:
		var said_by: Array = told.filter(func(each: Dictionary) -> bool: return each["kind"] == "speech").map(func(each: Dictionary) -> String: return str(each["data"]["speaker"]))
		_check(said_by == ["Bram"], "no guard: from Bram, nearest the player (%s)" % [said_by])
	# The balance quest's town wolves (761, npc's side): Balance.threat_changed holds it up.
	if World.balance != null:
		World.balance.threat_changed.emit(STORE, "wolves", true)
		_check(World.towns.threatened(STORE) == "wolves", "the balance's wolves at the town: a wolves threat")
		World.towns._towns[STORE]["threat"]["seen"] = World.towns.now() - clear - 1
		_main._sync_residents()
		_check(World.towns.threatened(STORE) == "wolves", "held by the balance: it stays, unseen")
		World.balance.threat_changed.emit(STORE, "wolves", false)
		_main._sync_residents()
		_check(World.towns.threatened(STORE).is_empty(), "the balance's wolves gone: lifted")
	else:
		_check(false, "(World.balance made at boot)")
	# Night: one abed under his roof sleeps on through it (his own spell, 772, early in it).
	DayNight.set_hour(fposmod(Townsfolk.sleep_spell(bram.worker_id).x + 0.1, 24.0))
	World.towns.lift_threat(STORE)
	bram._hide_until = -1  # His own hide from the raider seen (HIDE_TICKS) over.
	bram._listened = World.tick  # ...and the fight heard in that raid with it
	_sync()
	_step_until(func() -> bool: return bram.activity == "sleep", 400)
	for i in 6:
		World.step()
	_main._raise_threat(STORE, "wolves")
	_sync()
	for i in 10:
		World.step()
	_check(bram.sleeping() and bram.doing == Resident.Doing.HOME, "wolves at night: Bram, abed in his house, sleeps on (%s, %s)" % [bram.doing, bram.activity])
	_check(World.towns.to_dict()[STORE].get("threat", {}).get("kind") == "wolves", "in the towns' record the snapshot saves")
	# Bedtime out of doors (762 amended; playtest: Aldous walked from the chapel to his hut through the wolves):
	# one not yet under his bed's roof keeps to his shelter, and sleeps once he is in it.
	var out: Vector2i = _main._nearest_free(Vector2i(hut.position.x - 4, hut.position.y + 1))
	_put(bram, out)
	bram.activity = ""
	World.step()
	_check(not hut.has_point(bram.tile) and bram.doing == Resident.Doing.HIDE and bram.places.get("shelter") is Rect2i,
		"put out of doors at bedtime in the wolves: he shelters, not a sleeper's walk home (%s at %s)" % [bram.doing, bram.tile])
	_step_until(func() -> bool: return bram.sleeping(), 400)
	_check(bram.sleeping() and hut.has_point(bram.tile), "and sleeps once under his roof (%s at %s)" % [bram.activity, bram.tile])
	# No way to his goal (762 amended (3); playtest: Aldous stood 40 s by the chapel, its door held): he tries again.
	_put(bram, out)
	bram.activity = ""
	if dealer != null:
		_put(dealer, _main._nearest_free(out + Vector2i(0, 3)))  # Near: the walk by steps, not the far one.
	World.step()
	var shut := Resident.NO_CELL
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var c := out + Vector2i(dx, dy)
			if shut == Resident.NO_CELL and not World.is_walkable(c):
				shut = c
	_check(shut != Resident.NO_CELL and bram.doing == Resident.Doing.HIDE, "(out again in the wolves, sheltering; a cell no way leads to: %s)" % shut)
	bram._goal = shut
	bram._route.clear()
	for i in 30:  # Until his next step is due and he looks for the way (next_move_tick).
		if bram._retry_at >= 0:
			break
		World.step()
	var stood := bram.tile
	_check(bram._goal == stood and bram._retry_at > World.tick, "his way shut: he waits where he is, for now (%s, retry at %d, tick %d)" % [bram.tile, bram._retry_at, World.tick])
	for i in Resident.PATH_RETRY_TICKS - 5:
		World.step()
	_check(bram.tile == stood, "for a while (%s)" % bram.tile)
	_step_until(func() -> bool: return bram.sleeping(), 400)
	_check(bram.sleeping() and hut.has_point(bram.tile), "then chooses again and reaches his roof (%s at %s)" % [bram.activity, bram.tile])
	Net.message_received.disconnect(heard)
	World.towns.lift_threat(STORE)
	World.production.set_away("rs-gunn", true)
	World.production.set_away("rs-bram", true)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)


## The taverner end to end (772 amended (2) with economy's 812): the inn
## standing seats "taverner:<town>" (Towns._appoint); with the town's inn an
## open building its body is one of the town's; with the inn a shell (811's
## "inside") it is never in the town's zone, and on the tavern floor (here
## the Mughouse, wilds/store's) it stands about the counter, the keeper's
## room its home.
func _test_taverner_end_to_end() -> void:
	print("\n== the taverner end to end: seated when the inn stands, a body in town or on the tavern floor, never both (772 amended (2), 812) ==")
	var record: Dictionary = World.towns._town(STORE)
	var had_inn: Variant = record["buildings"].get("inn")
	record["buildings"]["inn"] = {"kind": "inn", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
	World.towns._appoint(STORE)
	var keeper := "taverner:" + STORE
	_check(keeper in World.towns.residents(STORE) and _main.TAVERNER in World.production.worker(keeper).get("trades", []),
		"the inn standing: economy seats the town's taverner (%s)" % [World.production.worker(keeper).get("name", "")])
	# Room under RESIDENTS_MAX for the taverner (its id sorts after the town's folk).
	var away_before := {}
	for who: String in World.towns.residents(STORE):
		away_before[who] = bool(World.production.worker(who).get("away", false))
		if who != keeper:
			World.production.set_away(who, true)
	DayNight.set_hour(12.0)
	_sync()
	_check(_body(keeper) != null, "an open inn: the taverner's body is one of the town's")
	var buildings: Array = _main._world_map.areas[TOWN]["buildings"]
	var shell := {"slot": "building.shed", "rect": Rect2i(20, 14, 3, 3), "facing": Vector2i(0, 1), "town": STORE.get_slice("/", 1), "use": "inn",
		"inside": "umbrage_tavern"}
	buildings.append(shell)
	_sync()
	_check(_body(keeper) == null, "the inn a shell: no taverner in the town's zone")
	buildings.erase(shell)
	# The tavern floor: the Mughouse is wilds/store's; its seated taverner stands there.
	var wilds := "wilds/store"
	if not World.towns._towns.has(wilds):
		_check(false, "(wilds/store's town record, for the Mughouse's taverner)")
	else:
		var wilds_record: Dictionary = World.towns._town(wilds)
		var wilds_inn: Variant = wilds_record["buildings"].get("inn")
		wilds_record["buildings"]["inn"] = {"kind": "inn", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
		World.towns._appoint(wilds)
		var margery := "taverner:" + wilds
		var wanted := {}
		_main._tavern_folk(wanted, "umbrage_tavern")
		var level: Dictionary = _main._zone_level("umbrage_tavern")
		var tavern: Dictionary = Level.tavern_of(level).get(wilds, {})
		var places: Dictionary = (wanted.get(margery, {}) as Dictionary).get("places", {})
		_check(wanted.has(margery) and wanted[margery]["town"] == wilds and (places.get("work", Rect2i()) as Rect2i).has_point(tavern.get("counter", Vector2i(-9, -9))),
			"on the Mughouse's floor: the seated taverner wanted, about the counter (%s)" % [places.get("work", "")])
		_check(places.get("home") == Rect2i(12, 6, 6, 4), "the keeper's room the taverner's home there")
		_check(not (places.get("work", Rect2i()) as Rect2i).has_point(Vector2i(9, 4)) and (places.get("work", Rect2i()) as Rect2i).end.y <= 4,
			"her counter's work behind the bar, none of the customers' side (%s)" % [places.get("work", "")])
		# Seated at boot as well (the empty Mughouse): a second seating seats no second keeper.
		_main._seat_keepers()
		_main._seat_keepers()
		var keepers := World.towns.residents(wilds).filter(func(who: String) -> bool: return _main.TAVERNER in World.production.worker(who).get("trades", []))
		_check(keepers == [margery], "seated again at boot: still one taverner (%s)" % [keepers])
		# The store chest's pointer says where the taker works (the coordinator's ruling, voice's words).
		var phrases: Dictionary = World.economy.rules.get("receives", {}).get("pointers", {}).get("where", {})
		_check(_main._taker_where(wilds, _main.TAVERNER, phrases) == "at the Last Light Mughouse" and _main._taker_where(wilds, "cook", phrases) == "in the kitchen shed"
			and _main._taker_where(wilds, "fletcher", phrases) == "", "where a taker works: %s, %s, none for a trade with no building" % [_main._taker_where(wilds, _main.TAVERNER, phrases), _main._taker_where(wilds, "cook", phrases)])
		var meat_line: String = _main.depot_pointer(wilds, "meat")
		_check(meat_line.ends_with(", at the Last Light Mughouse.") or meat_line.ends_with(", in the kitchen shed."), "meat refused at the chest: who and where (%s)" % meat_line)
		# Fish go to the stall's keeper, who is always there (856, vendor.takes): his line, no where.
		var fish_line: String = _main.depot_pointer(wilds, "fish")
		_check(fish_line == "That goes to Rolf at the stall.", "a fish refused at the chest: Rolf at the stall (%s)" % fish_line)
		# A player walking in sees her at once: the floor's folk made in the tick they land, before the
		# first state they are shown (economy's tour on v0.1.210 looked on arrival and saw the room empty).
		DayNight.set_hour(10.0)
		var from_zone := World.zone.name
		_main.travel(Net.local_id, "umbrage_tavern", "from_wilds")
		var floor_bodies: Array = World.townsfolk().map(func(body: GridEntity) -> String: return (body as Resident).worker_id)
		_check(World.zone.name == "umbrage_tavern" and margery in floor_bodies, "walked into the Mughouse at 10:00: Margery there in the tick they land (%s)" % [floor_bodies])
		var seen: Resident = null
		for body: GridEntity in World.townsfolk():
			if (body as Resident).worker_id == margery:
				seen = body
		_check(seen != null and (places.get("work", Rect2i()) as Rect2i).has_point(seen.tile), "at her counter (%s)" % [seen.tile if seen != null else ""])
		var greet_rules: Dictionary = Townsfolk.rules().get("greet", {})
		var words: Array[String] = []
		for seed in 8:
			words.append(Resident.greet_word(_main.TAVERNER, "stranger", greet_rules, seed))
		_check(words.all(func(word: String) -> bool: return not word.is_empty() and not word.contains("%s")), "her first words to a stranger fill every name (%s)" % [words])
		_main.travel(Net.local_id, from_zone)
		var none := {}
		_main._tavern_folk(none, TOWN)
		_check(none.is_empty(), "a town's own zone is no tavern floor: no taverner wanted by it")
		# An outdoor zone World holds is never read from disk (perf: the wilds' level.json parse
		# stalled a tick ~220 ms on arrival): a stand-in outdoor Zone under the tavern floor's name.
		var floor_name := "umbrage_tavern"
		var cached: Variant = _main._zone_levels.get(floor_name)
		var held_before: Variant = World.zones.get(floor_name)
		var stand_in := Zone.new()
		stand_in.name = floor_name
		stand_in.outdoor = true
		World.zones[floor_name] = stand_in
		_main._zone_levels.erase(floor_name)
		var outdoor_none := {}
		_main._tavern_folk(outdoor_none, floor_name)
		_check(outdoor_none.is_empty() and (_main._zone_level(floor_name) as Dictionary).is_empty(),
			"a zone known outdoor: its level never loaded, no taverner wanted")
		if held_before == null:
			World.zones.erase(floor_name)
		else:
			World.zones[floor_name] = held_before
		_main._zone_levels.erase(floor_name)
		if cached != null:
			_main._zone_levels[floor_name] = cached
		if wilds_inn == null:
			wilds_record["buildings"].erase("inn")
		else:
			wilds_record["buildings"]["inn"] = wilds_inn
	for who: String in away_before:
		World.production.set_away(who, bool(away_before[who]))
	World.production.set_away(keeper, true)  # Not one of the town's folk for the tests after.
	if had_inn == null:
		record["buildings"].erase("inn")
	else:
		record["buildings"]["inn"] = had_inn
	_sync()


## Umbrage at night (875, the coordinator's approval): a town whose inn is a shell sends its inn-goers
## onto the floor, as many as the floor has "inn" and "talk" spots, decided from the schedule and that cap
## alone, so the town's zone and the floor never both hold one at rest; one just gone in is let go at the
## door and comes in at the floor's; one just out comes from the door; the rest keep to the lit fire or
## stroll with short stands, never the same cell twice running.
## 875 amended (1): a body whose place moves away from its goal picks a new one there (the Mughouse goer leaving
## stood in the common room's corner, handed the door). No world steps.
func _test_take_places(body: Resident) -> void:
	print("\n== a goal its place has left is picked again (875 amended (1)) ==")
	if body == null:
		_check(true, "(no body: skipped)")
		return
	var was_places := body.places.duplicate()
	var was_doing := body.doing
	var was_goal: Vector2i = body._goal
	var was_task := body.task.duplicate()
	var room := Rect2i(body.tile - Vector2i(4, 4), Vector2i(9, 9))
	body.task = {}
	body.doing = Resident.Doing.HOME
	body.places = {"home": room, "square": room}
	body._goal = room.end - Vector2i.ONE
	var door_at := body.tile
	for way: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(3, 1), Vector2i(-3, -1)]:
		if World.is_free(body.tile + way) and not World.is_link_cell(body.tile + way):
			door_at = body.tile + way
			break
	_check(door_at != body.tile, "(a free cell near it for the door)")
	var door := Rect2i(door_at, Vector2i.ONE)
	body.take_places({"home": door, "square": door, "inn": door})
	_check(door.has_point(body._goal), "home moved to the door: the goal goes there (%s)" % [body._goal])
	body._goal = door.position
	body.take_places({"home": door, "square": door, "inn": door, "work": room})
	_check(body._goal == door.position, "its own place unmoved: the goal kept")
	body.task = {"kind": "", "cell": body.tile + Vector2i(1, 1), "walking": true}
	body._goal = body.task["cell"]
	body.take_places({"home": room, "square": room})
	_check(body._goal == body.tile + Vector2i(1, 1), "at a task: its goal kept")
	body.task = was_task
	body.places = was_places
	body.doing = was_doing
	body._goal = was_goal


## 875 amended (2): the inn's seats read as a room. Guests arriving one by one take a seat by Resident.inn_pick
## (claims, no steps): three at the fire, then a pair at a table, then the counter; a seventh starts a pair.
func _test_inn_room(body: Resident) -> void:
	print("\n== the inn's seats read as a room: a table pair joined, the fire to three, the counter (875 amended (2)) ==")
	if body == null:
		_check(true, "(no body: skipped)")
		return
	var free: Array[Vector2i] = []
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var cell := body.tile + Vector2i(dx, dy)
			if cell != body.tile and World.is_free(cell) and not World.is_link_cell(cell) and free.size() < 11:
				free.append(cell)
	_check(free.size() == 11, "(eleven free cells for the room's spots)")
	if free.size() < 11:
		return
	var pool: Array = []
	for i in 5:
		pool.append({"use": "inn", "cell": free[i], "face": free[i], "pose": "sit"})
	for i in 2:
		pool.append({"use": "inn", "cell": free[5 + i], "face": free[5 + i], "pose": "stand"})
	pool.append({"use": "talk", "cell": free[7], "face": free[8], "pose": "sit", "pair": "a"})
	pool.append({"use": "talk", "cell": free[8], "face": free[7], "pose": "sit", "pair": "a"})
	pool.append({"use": "talk", "cell": free[9], "face": free[10], "pose": "sit", "pair": "b"})
	pool.append({"use": "talk", "cell": free[10], "face": free[9], "pose": "sit", "pair": "b"})
	var left_was: Vector2i = body._left
	body._left = Resident.NO_CELL
	var taken := {}
	var seated: Array[String] = []
	for i in 7:
		var spot: Dictionary = body.inn_pick(pool, taken)
		if spot.is_empty():
			seated.append("none")
			continue
		taken[spot["cell"]] = true
		seated.append("fire" if str(spot.get("pose", "")) == "sit" and str(spot.get("use", "")) == "inn" else ("counter" if str(spot.get("pose", "")) == "stand" else "table " + str(spot.get("pair", ""))))
	body._left = left_was
	var six := seated.slice(0, 6)
	var tables := six.filter(func(s: String) -> bool: return s.begins_with("table"))
	_check(six.count("fire") == 3 and tables.size() == 2 and tables[0] == tables[1] and six.count("counter") == 1,
		"six guests one by one: three at the fire, a pair at one table, one at the counter (%s)" % [six])
	_check(seated[3].begins_with("table") and seated[4] == seated[3], "the fourth starts a pair, the fifth joins it (%s, %s)" % [seated[3], seated[4]])
	_check(seated[6].begins_with("table") and seated[6] != seated[3], "a seventh starts the other pair (%s)" % seated[6])
	# The four-piece (the coordinator, 11-16): a body of a kind of its own (Snagfin, the goblin) keeps to the stands, never
	# a sit, until animation's still of its rig's sit passes.
	var spec_was: Dictionary = body.spawn_spec
	var id_was := body.worker_id
	body.spawn_spec = spec_was.duplicate()
	body.spawn_spec["kind"] = "traveller"  # A visitor's kind: sits as anyone.
	body._left = Resident.NO_CELL
	var visitor: Dictionary = body.inn_pick(pool, {})
	body.worker_id = "snagfin"
	body.spawn_spec["kind"] = str((Townsfolk.settled().get("snagfin", {}) as Dictionary).get("kind", ""))
	var first: Dictionary = body.inn_pick(pool, {})
	var full: Dictionary = body.inn_pick(pool, {free[5]: true, free[6]: true})
	body.spawn_spec = spec_was
	body.worker_id = id_was
	body._left = left_was
	_check(str(visitor.get("pose", "")) == "sit", "a visitor (spec kind traveller) still takes a seat (%s)" % [visitor.get("cell", "-")])
	_check(str(first.get("pose", "")) == "stand" and full.is_empty(),
		"Snagfin, a settled body of his own kind, takes a counter stand in an empty room (%s), and nothing when both are held (%s), never a sit" % [first.get("cell", "-"), full.get("cell", "-")])
	# The taverner (the coordinator's ask): behind the counter end a guest stands at, else either.
	var west := {"use": "work", "trade": "taverner", "cell": free[0], "face": free[5], "pose": "stand"}
	var east := {"use": "work", "trade": "taverner", "cell": free[1], "face": free[6], "pose": "stand"}
	_check(body.work_behind([west, east], {free[6]: true}) == east and body.work_behind([west, east], {free[5]: true}) == west
		and body.work_behind([west, east], {}).is_empty(), "the taverner behind the end a guest drinks at; none held, as any")
	# 875 amended (3): between bouts she moves to the end a guest has come to; at a guest's end, or with none, she stays.
	var spot_was: Dictionary = body._spot
	body._spot = west
	var to_guest := body.guest_end([west, east], {free[6]: true})
	var stays_by_guest := body.guest_end([west, east], {free[5]: true})
	var stays_alone := body.guest_end([west, east], {})
	body._spot = spot_was
	_check(to_guest == east and stays_by_guest.is_empty() and stays_alone.is_empty(),
		"between bouts: to the end a guest came to (%s); at a guest's end or with none, she stays" % [to_guest.get("cell", "none")])
	var level := {"town": "wilds/store", "spots": [west.merged({"town": "store"}), {"use": "inn", "cell": free[2], "face": free[2], "pose": "sit", "town": "store"},
		{"use": "work", "trade": "smith", "cell": free[3], "face": free[3], "pose": "stand", "town": "store"}]}
	var her: Dictionary = _main._taverner_places(level, {"rect": Rect2i(body.tile - Vector2i(6, 6), Vector2i(13, 13)), "counter": body.tile})
	_check((her.get("spots", {}).get("work", []) as Array).size() == 1 and her["spots"]["work"][0]["cell"] == free[0],
		"her floor places carry its taverner work spots, no other trade's (%s)" % [her.get("spots", {})])


func _test_inn_night() -> void:
	print("\n== Umbrage at night (875): a shell inn's goers inside, as many as its spots; the walk in and out; the overflow strolls ==")
	# Eight of the town's folk about (the tests before sent most away), the rest away; put back at the end.
	var away_before := {}
	for who: String in World.towns.residents(STORE):
		away_before[who] = bool(World.production.worker(who).get("away", false))
		World.production.set_away(who, not who in ["rs-folk00", "rs-folk01", "rs-folk02", "rs-folk03", "rs-folk04", "rs-folk05", "rs-folk06", "rs-folk07"])
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	var buildings: Array = _main._world_map.areas[TOWN]["buildings"]
	# A shell inn in the test town (15 x 10) whose front cell is open ground by the store: its door.
	var by_store: Vector2i = _main._nearest_free(World.holdings.place(STORE).get("cell", Vector2i.ZERO) + Vector2i(3, 2))
	var shell := {"slot": "building.shed", "rect": Rect2i(by_store - Vector2i(1, 3), Vector2i(3, 3)), "facing": Vector2i(0, 1),
		"town": STORE.get_slice("/", 1), "use": "inn", "inside": "umbrage_tavern"}
	buildings.append(shell)
	var level: Dictionary = _main._zone_level("umbrage_tavern")
	var spots_before: Variant = level.get("spots")
	var key := STORE.get_slice("/", 1)
	level["spots"] = []
	var nobody := 0
	var shut_out := 0
	for q in 24:
		DayNight.set_hour(float(q))
		nobody += _main._inn_goers(STORE, DayNight.now()).size()
		for entity: GridEntity in World.townsfolk():
			var each := {"key": (entity as Resident).worker_id, "places": {}}
			shut_out += 0 if _main._inn_town_side(each, STORE, [] as Array[String], [] as Array[String]) and not each["places"].has("short_stands") else 1
	_check(_main._inn_spots(STORE).is_empty() and nobody == 0 and shut_out == 0,
		"no spots laid on the floor: nobody goes in, at any hour, and nobody is shut out on short stands (%d)" % shut_out)
	var laid: Array = [
		{"use": "inn", "cell": Vector2i(1, 6), "face": Vector2i(0, 6), "pose": "sit", "town": key, "trade": "", "pair": ""},
		{"use": "inn", "cell": Vector2i(8, 4), "face": Vector2i(8, 3), "pose": "stand", "town": key, "trade": "", "pair": ""},
		{"use": "talk", "cell": Vector2i(7, 10), "face": Vector2i(8, 10), "pose": "sit", "town": key, "trade": "", "pair": "mug_east"},
		{"use": "inn", "cell": Vector2i(2, 5), "face": Vector2i(1, 6), "pose": "sit", "town": "elsewhere", "trade": "", "pair": ""}]
	level["spots"] = laid
	_check(_main._inn_spots(STORE).size() == 3, "the floor's inn and talk spots of this town: 3 (another town's left out)")
	var door: Vector2i = _main._shell_inn(STORE).get("door", Vector2i(-1, -1))
	_check(door == Level.front_cell(shell["rect"], shell["facing"]) and door == by_store and World.is_walkable(door), "the shell's door: its front cell, open ground (%s)" % [door])
	# The day's hours, a quarter at a time: who is inside, and an hour since.
	var hour_steps := DayNight.day_steps / 24.0
	var enter_at := -1.0
	var inside_at := -1.0
	var leave_at := -1.0
	var over_cap := 0
	var ever := {}
	for q in 96:
		DayNight.set_hour(q / 4.0)
		var now := DayNight.now()
		var goers: Array[String] = _main._inn_goers(STORE, now)
		var earlier: Array[String] = _main._inn_goers(STORE, now - hour_steps)
		over_cap += 1 if goers.size() > 3 else 0
		for who: String in goers:
			ever[who] = true
		# A goer just gone, one not a goer half an hour before either (its body in the town then), off midnight's turn
		# (set_hour moves within the day: 23:30 is not the night before 00:00).
		var half_before: Array[String] = _main._inn_goers(STORE, now - hour_steps / 2.0)
		if enter_at < 0 and q >= 4 and goers.any(func(who: String) -> bool: return not who in earlier and not who in half_before):
			enter_at = q / 4.0
		if inside_at < 0 and goers.any(func(who: String) -> bool: return who in earlier):
			inside_at = q / 4.0
		if leave_at < 0 and earlier.any(func(who: String) -> bool: return not who in goers):
			leave_at = q / 4.0
	_check(over_cap == 0 and not ever.is_empty() and enter_at >= 0 and inside_at >= 0 and leave_at >= 0,
		"through a day: never more inside than the floor's 3 spots; some go in (%.2f), stay (%.2f) and come out (%.2f); %d of the town in all" % [enter_at, inside_at, leave_at, ever.size()])
	DayNight.set_hour(inside_at)
	_check(_main._inn_goers(STORE, DayNight.now()) == _main._inn_goers(STORE, DayNight.now()), "from the schedule alone: the same goers asked twice")
	# At rest inside: never a body in the town's zone too, and every one wanted on the floor.
	_main._inn_walked_in.clear()
	_sync()
	var goers_now: Array[String] = _main._inn_goers(STORE, DayNight.now())
	var settled: Array[String] = goers_now.filter(func(who: String) -> bool: return who in _main._inn_goers(STORE, DayNight.now() - hour_steps))
	var tavern: Dictionary = Level.tavern_of(level).get("wilds/store", {})
	var floor := {}
	_main._inn_floor_side(floor, level, STORE, tavern)
	_check(not settled.is_empty() and settled.all(func(who: String) -> bool: return _body(who) == null and floor.has(who) and not floor[who].has("enter_at")),
		"inside a while: no body in the town, wanted on the floor at its spots, not entering (%s)" % [settled])
	_check(goers_now.all(func(who: String) -> bool: return (floor.get(who, {}) as Dictionary).get("places", {}).get("spots", {}).get("inn", []).size() == 3),
		"the floor's spots theirs, the talk pair's in the inn's hours")
	# Following one in: a goer whose stint has just begun walks to the door, is let go there, and is the
	# one coming in at the floor's door.
	DayNight.set_hour(enter_at - 0.5)
	_sync()
	DayNight.set_hour(enter_at)
	var fresh: Array[String] = _main._inn_goers(STORE, DayNight.now()).filter(func(who: String) -> bool:
		return not who in _main._inn_goers(STORE, DayNight.now() - hour_steps) and not who in _main._inn_goers(STORE, DayNight.now() - hour_steps / 2.0))
	_sync()
	var walker: Resident = null
	for who: String in fresh:
		if _body(who) != null:
			walker = _body(who)
			break
	_check(walker != null and walker.places.get("inn") == Rect2i(door, Vector2i.ONE), "just gone to the inn: its body walks to the door (%s)" % [walker.places.get("inn") if walker != null else fresh])
	if walker != null:
		var who_walked := walker.worker_id
		var on_way := {}
		_main._inn_floor_side(on_way, level, STORE, tavern)
		_check(not on_way.has(who_walked), "walking to the door in the town: not yet wanted on the floor (one body, never two)")
		World._relocate(walker, _main._nearest_free(door))
		_sync()
		var floor_in := {}
		_main._inn_floor_side(floor_in, level, STORE, tavern)
		var floor_door: Vector2i = _main._floor_door(level)
		_check(_body(who_walked) == null and floor_in.has(who_walked) and floor_in[who_walked].get("enter_at") == floor_door and floor_door != Companion.NONE,
			"at the door: let go in the town and coming in at the floor's door (%s), never missing, never two in one zone" % [floor_door])
	# Coming out: one whose stint has just ended comes from the inn's door.
	_main._inn_walked_in.clear()
	DayNight.set_hour(leave_at)
	var out_now: Array[String] = _main._inn_goers(STORE, DayNight.now() - hour_steps).filter(func(who: String) -> bool:
		return not who in _main._inn_goers(STORE, DayNight.now()))
	for who: String in out_now:
		var gone := _body(who)
		if gone != null:
			World.despawn(gone)  # It was inside: no body here before it comes out.
	_sync()
	var came := _body(out_now[0]) if not out_now.is_empty() else null
	_check(came != null and World.distance(came.tile, door) <= 2, "just out of the inn: from its door (%s)" % [came.tile if came != null else out_now])
	# No room inside: the overflow strolls with short stands, never the cell it stands on or the one it left
	# (853's moving on, as in the game; the tests before keep it off).
	Resident.keep_moving = true
	level["spots"] = [laid[0]]
	var crowd: Resident = null
	for q in 96:
		DayNight.set_hour(q / 4.0)
		_sync()
		for body: GridEntity in World.townsfolk():
			if bool((body as Resident).places.get("short_stands", false)):
				crowd = body
				break
		if crowd != null:
			break
	_check(crowd != null, "one inn spot and more going: the rest stroll outside (%s)" % [crowd.person if crowd != null else ""])
	if crowd != null:
		crowd.doing = Resident.Doing.INN  # Its doing at the hour it was found (the sim tick sets it on the hour).
		var stands: Array = []
		var repeats := 0
		var seats := 0
		for i in 10:
			var was := crowd.tile
			World.tick += 200
			crowd._pick_goal()
			if not crowd._spot.is_empty():
				seats += 1  # A lit fire's seat: a seat, kept as one.
			else:
				stands.append(crowd._wander_at - World.tick)
				repeats += 1 if crowd._goal == was else 0
			World._relocate(crowd, crowd._goal)
		_check(stands.size() >= 5 and stands.all(func(n: int) -> bool: return n >= Resident.SHORT_STAND_TICKS and n < Resident.SHORT_STAND_TICKS + Resident.SHORT_STAND_SPREAD)
			and repeats == 0 and stands.duplicate().reduce(func(a: Array, n: int) -> Array: return a if n in a else a + [n], []).size() >= 3,
			"its stands 2 to 5 game minutes, not all one length, never the same cell twice running (%s; %d seats)" % [stands, seats])
	Resident.keep_moving = false
	# Visitors who lodge at the inn go in as the town's own do, after them, by id (the coordinator's ruling); a pedlar keeps the
	# store by day (Main.INN_TRADERS_DAY) and lodges at night.
	level["spots"] = laid
	var visitors_before: Array = (World.towns._towns[STORE].get("visitors", []) as Array).duplicate(true)
	var stay := {"came": World.towns.now() - DayNight.day_steps, "leaves": World.towns.now() + DayNight.day_steps, "from": "Saltmarsh", "news": []}
	World.towns._towns[STORE]["visitors"] = [stay.merged({"id": "rs_lodger", "kind": "traveller", "name": "Wyn"}),
		stay.merged({"id": "rs_pedlar", "kind": "pedlar", "name": "Odo", "stock": {}})]
	var lodger := Offers.VISITOR + "rs_lodger"
	var pedlar_in := false
	var order_ok := true
	for q in 96:
		DayNight.set_hour(q / 4.0)
		var with_folk: Array[String] = _main._inn_goers(STORE, DayNight.now())
		var by_day: bool = q / 4.0 >= _main.INN_TRADERS_DAY.x and q / 4.0 < _main.INN_TRADERS_DAY.y
		pedlar_in = pedlar_in or by_day and (Offers.VISITOR + "rs_pedlar") in with_folk
		# By day the town's own first; at night the lodgers first (875 amended (4): a lodger has nowhere else to be).
		var visitor_seen := false
		var folk_seen := false
		for who: String in with_folk:
			visitor_seen = visitor_seen or who.begins_with(Offers.VISITOR)
			folk_seen = folk_seen or not who.begins_with(Offers.VISITOR)
			if by_day:
				order_ok = order_ok and (who.begins_with(Offers.VISITOR) or not visitor_seen)
			else:
				order_ok = order_ok and (not who.begins_with(Offers.VISITOR) or not folk_seen)
	for who: String in away_before:
		World.production.set_away(who, true)  # The town's own away: the lodger's hours alone.
	var lodged_at := -1.0
	var pedlar_night := -1.0
	for q in 96:
		DayNight.set_hour(q / 4.0)
		var goers_v: Array[String] = _main._inn_goers(STORE, DayNight.now())
		var by_day: bool = q / 4.0 >= _main.INN_TRADERS_DAY.x and q / 4.0 < _main.INN_TRADERS_DAY.y
		pedlar_in = pedlar_in or by_day and (Offers.VISITOR + "rs_pedlar") in goers_v
		if pedlar_night < 0 and not by_day and (Offers.VISITOR + "rs_pedlar") in goers_v:
			pedlar_night = q / 4.0
		if lodged_at < 0 and lodger in goers_v:
			lodged_at = q / 4.0
	_check(lodged_at >= 0 and not pedlar_in and pedlar_night >= 0 and order_ok,
		"a lodger goes in when its day says (%.2f), after the town's own by day, before them at night; a pedlar never by day, at night it lodges (%.2f)" % [lodged_at, pedlar_night])
	# By day a trader keeps its stand: not one the inn has no room for, so no short stands (nwhy2: Rolf paced his stall at noon).
	var pedlar_key := Offers.VISITOR + "rs_pedlar"
	var day_short := false
	var hour_was := DayNight.hour(DayNight.now())
	for q in range(int(_main.INN_TRADERS_DAY.x * 4), int(_main.INN_TRADERS_DAY.y * 4)):
		DayNight.set_hour(q / 4.0)
		var each := {"key": pedlar_key, "places": {"square": Rect2i(door, Vector2i(3, 3))}}
		_main._inn_town_side(each, STORE, _main._inn_goers(STORE, DayNight.now()), [] as Array[String])
		day_short = day_short or bool(each["places"].get("short_stands", false))
	DayNight.set_hour(hour_was)  # The hour as the day's loops above left it, for what follows.
	_check(_main._inn_trader(STORE, pedlar_key) and _main._inn_trader(STORE, Offers.VENDOR + STORE) and not _main._inn_trader(STORE, lodger)
		and not day_short, "a pedlar and the stall's keeper are traders, a lodger not; by day a trader has no short stands")
	# At night (outside Main.INN_TRADERS_DAY) a lodger is in whenever it is up, whatever 772 picked: a visitor's every place
	# is its own spot, so a square or temple pick stood it in the open (the coordinator's seed 1).
	var up_out := 0
	var up_in := 0
	for q in 96:
		var hour := q / 4.0
		if hour >= _main.INN_TRADERS_DAY.x and hour < _main.INN_TRADERS_DAY.y:
			continue
		DayNight.set_hour(hour)
		var now := DayNight.now()
		# His sleep spell too (875 amended (4)): no longer left out at HOME.
		if lodger in _main._inn_goers(STORE, now):
			up_in += 1
		else:
			up_out += 1
	_check(up_in > 0 and up_out == 0, "a lodger at night is in, whatever its pick, asleep too (%d quarter-hours in, %d out)" % [up_in, up_out])
	if lodged_at >= 0:
		DayNight.set_hour(lodged_at)
		var floor_v := {}
		_main._inn_floor_side(floor_v, level, STORE, tavern)
		_check(floor_v.has(lodger) and str(floor_v[lodger].get("name", "")) == "Wyn" and str(floor_v[lodger].get("trade", "x")) == "",
			"on the floor: the lodger by its name, no trade (%s)" % [floor_v.get(lodger, {}).get("name", "")])
	_test_lodger_sleep(level, laid, door, away_before)
	World.towns._towns[STORE]["visitors"] = visitors_before
	# The town as it was.
	if spots_before == null:
		level.erase("spots")
	else:
		level["spots"] = spots_before
	buildings.erase(shell)
	_main._inn_walked_in.clear()
	_main._inn_walked_out.clear()
	for who: String in away_before:
		World.production.set_away(who, bool(away_before[who]))
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)
	_sync()


## The lodger's sleep (875 amended (4), the coordinator's approval, 11-14, on maps' ten-minute probe: Rolf left the
## Mughouse at 02:50, passed his stall awake at 03:00 and slept 03:10 to 05:00 on 751's roofless bedroll by the inn's
## wall): a lodger outside INN_TRADERS_DAY is an inn-goer through his sleep spell too, with no bed (up at the seats);
## at night the lodgers take the spots before the town's own; one past the spots stays up, never on a bedroll.
## From _test_inn_night, its shell inn and floor ([param level], [param laid], [param door]); the town's own away.
func _test_lodger_sleep(level: Dictionary, laid: Array, door: Vector2i, away_before: Dictionary) -> void:
	print("\n== the lodger's sleep: Rolf and a pedlar inside all night with the inn up, never down in the open; lodgers seat first at night (875 amended (4)) ==")
	var tavern: Dictionary = Level.tavern_of(level).get("wilds/store", {})
	var rule: Dictionary = World.economy.rules.get("vendor", {}) if World.economy != null else {}
	var towns_was: Array = (rule.get("towns", []) as Array).duplicate()
	rule["towns"] = [STORE]
	var rolf := Offers.VENDOR + STORE
	var odo := Offers.VISITOR + "rs_pedlar"
	var wyn := Offers.VISITOR + "rs_lodger"
	var visitors_were: Array = (World.towns._towns[STORE].get("visitors", []) as Array).duplicate(true)
	level["spots"] = laid
	DayNight.set_hour(4.0)
	var at_four: Array[String] = _main._inn_goers(STORE, DayNight.now())
	_check(rolf in at_four and odo in at_four, "at 04, the inn up: Rolf and the pedlar are among its goers, in their sleep spell (%s)" % [at_four])
	var floor := {}
	_main._inn_floor_side(floor, level, STORE, tavern)
	var rolf_places: Dictionary = (floor.get(rolf, {}) as Dictionary).get("places", {})
	_check(rolf_places.get("bed") == Rect2i() and (rolf_places.get("spots", {}).get("home", []) as Array).size() == 3,
		"on the floor at 04: no bed (no bedroll on the inn's floor), his sleep spell's place the seats (%s)" % [rolf_places.get("bed")])
	# His sleep spell's doing takes those seats (maps' night look on 89c08371b: Rolf up at (11, 7) at 03:12 on no spot,
	# 4 of 15 taken): the doing his clock gives at 01:00 and 03:12, and the spot use a body with these places asks in it.
	var clock := func(h: float) -> Resident.Doing:
		var at_h := DayNight.now() - int((DayNight.hour(DayNight.now()) - h) * DayNight.day_steps / 24.0)
		return Resident.doing_at("", h, Season.name_at(int(at_h)), "", rolf, Townsfolk.day_of(at_h), Townsfolk.mood_of(World.production, rolf))
	var late: Resident.Doing = clock.call(3.2)
	var probe := _body(rolf) if _body(rolf) != null else (World.townsfolk()[0] as Resident if not World.townsfolk().is_empty() else null)
	if probe != null:
		var probe_was := {"places": probe.places, "doing": probe.doing}
		probe.places = rolf_places
		var uses := {}
		for doing: Resident.Doing in [late, Resident.Doing.HOME, Resident.Doing.INN, Resident.Doing.SQUARE]:
			probe.doing = doing
			uses[Resident.Doing.keys()[doing]] = probe._spot_use()
		probe.places = probe_was["places"]
		probe.doing = probe_was["doing"]
		_check(not uses.values().has("") and (rolf_places["spots"] as Dictionary).has(str(uses[Resident.Doing.keys()[late]])),
			"on the floor, every doing of his night asks one of the floor's seats: his clock's at 01:00 %s, at 03:12 %s, uses %s" % [
				Resident.Doing.keys()[clock.call(1.0)], Resident.Doing.keys()[late], uses])
	else:
		_check(false, "(a body to ask the spot use of)")
	_test_lodger_keeps_seat(rolf)
	# Every ten game minutes from 18:00 to 06:00 through the town's sync: no body outdoors but on the walk in.
	_main._inn_walked_in.clear()
	_main._inn_walked_out.clear()
	DayNight.set_hour(17.5)
	_main._sync_residents()
	var by_day := _body(rolf) != null and _body(odo) != null
	var outdoors: Array[String] = []
	var walked := 0
	var bedded := 0
	for step in 72:
		DayNight.set_hour(fmod(18.0 + step / 6.0, 24.0))
		_main._sync_residents()
		for who: String in [rolf, odo]:
			var body := _body(who)
			if body == null:
				continue
			if body.places.get("bed") is Rect2i and (body.places["bed"] as Rect2i).size != Vector2i.ZERO:
				bedded += 1
			if body.places.get("inn") == Rect2i(door, Vector2i.ONE) and body.places.get("home") == Rect2i(door, Vector2i.ONE):
				walked += 1
				World._relocate(body, _main._nearest_free(door))  # The walk in, done: at the door.
			else:
				outdoors.append("%s %02d:%02d" % [body.person, 18 + step / 6 if step < 36 else step / 6 - 6, (step % 6) * 10])
	_check(by_day and walked >= 2 and outdoors.is_empty() and bedded == 0,
		"18:00 to 06:00 every ten game minutes, the inn up: Rolf and the pedlar outdoors only on the walk in (%d walking), never standing or asleep in the open (%s), never with a bedroll (%d)" % [
			walked, outdoors, bedded])
	# Held at the stand by day, 17:30 to 18:30 every ten game minutes (maps' town_day_test on the Mughouse take: Rolf stood
	# at his stall in INN from about 17:45, nothing drawn, "idle facing shut ground"): his clock's inn spell reads as his
	# work while Main keeps him there; from 18:00 he walks in, the hold gone.
	_main._inn_walked_in.clear()
	_main._inn_walked_out.clear()
	var clock_inn := false
	var at_stand_inn: Array[String] = []
	var kept := 0
	var held_after := 0
	var stand_ticks := 0
	for step in 7:
		var h := 17.5 + step / 6.0
		DayNight.set_hour(h)
		var now_h := DayNight.now()
		clock_inn = clock_inn or Resident.doing_at("", h, Season.name_at(int(now_h)), "", rolf, Townsfolk.day_of(now_h),
			Townsfolk.mood_of(World.production, rolf)) == Resident.Doing.INN
		_main._sync_residents()
		for who: String in [rolf, odo]:
			var body := _body(who)
			if body == null:
				continue
			if h >= _main.INN_TRADERS_DAY.y:
				held_after += 1 if bool(body.places.get("keep_work", false)) else 0
				World._relocate(body, _main._nearest_free(door))  # The walk in, done.
				continue
			kept += 1 if bool(body.places.get("keep_work", false)) else 0
			for i in Resident.FAR_EVERY:
				World.tick += 1
				body._sim_tick()  # The doing his tick picks (a far body ticks one in FAR_EVERY).
			stand_ticks += 1
			if body.doing == Resident.Doing.INN:
				at_stand_inn.append("%s %.2f" % [body.person, h])
	_check(clock_inn, "(Rolf's own clock has him in his inn spell before 18:00)")
	_check(stand_ticks >= 6 and kept == stand_ticks and at_stand_inn.is_empty() and held_after == 0,
		"17:30 to 18:30, the inn up: Rolf and the pedlar kept at their stands till 18:00 read as at work, never INN at the stall (%d samples, %s); from 18:00 the hold gone (%d)" % [
			stand_ticks, at_stand_inn, held_after])
	# No inn open (no spots on its floor, main before the Mughouse's): his stand his every place, his inn spell there
	# reads as his work all evening (the cap's take 333 amended (4) on main: Rolf kept his body and stood at his stall
	# in INN from 17:45 to 22:00, "idle facing shut ground").
	level["spots"] = []
	_main._inn_walked_in.clear()
	_main._inn_walked_out.clear()
	var evening: Array[String] = []
	var evening_marked := 0
	var evening_ticks := 0
	for h: float in [17.0, 19.0, 20.5, 21.5]:
		DayNight.set_hour(h)
		_main._sync_residents()
		var body := _body(rolf)
		if body == null:
			continue
		evening_marked += 1 if bool(body.places.get("keep_work", false)) else 0
		for i in Resident.FAR_EVERY:
			World.tick += 1
			body._sim_tick()
		evening_ticks += 1
		var now_h := DayNight.now()
		evening.append("%.1f clock %s tick %s" % [h, Resident.Doing.keys()[Resident.doing_at("", h, Season.name_at(int(now_h)), "", rolf,
			Townsfolk.day_of(now_h), Townsfolk.mood_of(World.production, rolf))], Resident.Doing.keys()[body.doing]])
	level["spots"] = laid
	_check(evening_ticks == 4 and evening_marked == 4 and evening.all(func(line: String) -> bool: return not line.ends_with("tick INN")),
		"no inn open: Rolf at his stand all evening, his inn spell read as his work, never INN there (%s)" % [evening])
	# A pilgrim and a visitor on her way out are no lodgers: unchanged.
	var stay := {"came": World.towns.now() - DayNight.day_steps, "leaves": World.towns.now() + DayNight.day_steps, "from": "Saltmarsh", "news": []}
	var pilgrim := Offers.VISITOR + "rs_pilgrim"
	var going := Offers.VISITOR + "rs_going"
	(World.towns._towns[STORE]["visitors"] as Array).append(stay.merged({"id": "rs_pilgrim", "kind": "pilgrim", "name": "Ama"}))
	(World.towns._towns[STORE]["visitors"] as Array).append(stay.merged({"id": "rs_going", "kind": "traveller", "name": "Tam"}))
	_main._visitors_leaving[going] = {"edge": door, "until": World.tick + 100000}
	DayNight.set_hour(4.0)
	at_four = _main._inn_goers(STORE, DayNight.now())
	var pilgrim_each := {"key": pilgrim, "places": {"square": Rect2i(door, Vector2i.ONE)}}
	_main._inn_town_side(pilgrim_each, STORE, at_four, at_four)
	_check(not pilgrim in at_four and not going in at_four and not _main._inn_lodger(STORE, pilgrim) and not _main._inn_lodger(STORE, going)
		and not pilgrim_each["places"].has("bed") and _main._inn_lodger(STORE, rolf) and _main._inn_lodger(STORE, odo),
		"at 04: a pilgrim and one leaving are no lodgers, not in, their places untouched")
	_main._visitors_leaving.erase(going)
	World.towns._towns[STORE]["visitors"] = visitors_were.duplicate(true)
	# By day unchanged: the traders keep their stands.
	DayNight.set_hour(12.0)
	var at_noon: Array[String] = _main._inn_goers(STORE, DayNight.now())
	var rolf_noon := {"key": rolf, "places": {"square": Rect2i(door, Vector2i.ONE)}}
	_main._inn_town_side(rolf_noon, STORE, at_noon, at_noon)
	_check(not rolf in at_noon and not odo in at_noon and not rolf_noon["places"].has("bed") and not rolf_noon["places"].has("short_stands"),
		"by day: Rolf and the pedlar not in, their stands as ever")
	# The seats at night: the town's own fill every spot, and Rolf still has his.
	for who: String in ["rs-folk00", "rs-folk01", "rs-folk02", "rs-folk03", "rs-folk04", "rs-folk05", "rs-folk06", "rs-folk07"]:
		if away_before.has(who):
			World.production.set_away(who, false)
	World.towns._towns[STORE]["visitors"] = []
	rule["towns"] = []
	var full_at := -1.0
	var alone: Array[String] = []
	for hour: float in [22.0, 21.0, 23.0, 20.0, 19.0, 0.0, 1.0]:
		DayNight.set_hour(hour)
		alone = _main._inn_goers(STORE, DayNight.now())
		if alone.size() >= 3:
			full_at = hour
			break
	_check(full_at >= 0.0, "(the town's own alone fill the floor's 3 spots at %.0f:00: %s)" % [full_at, alone])
	if full_at >= 0.0:
		rule["towns"] = [STORE]
		DayNight.set_hour(full_at)
		var with_rolf: Array[String] = _main._inn_goers(STORE, DayNight.now())
		var pushed: Array[String] = alone.filter(func(who: String) -> bool: return not who in with_rolf)
		var fire_or_stroll := pushed.all(func(who: String) -> bool:
			var each := {"key": who, "places": {"square": Rect2i(door, Vector2i.ONE), "spots": {}}}
			_main._inn_town_side(each, STORE, with_rolf, with_rolf)
			return bool(each["places"].get("short_stands", false)) and not each["places"].has("bed"))
		_check(with_rolf.size() == 3 and with_rolf[0] == rolf and pushed.size() == 1 and fire_or_stroll,
			"at %.0f:00 the town's own filling the floor, Rolf too: he has his seat, the last of them keeps to the lit fire's seats, else strolls, as the code has it (%s; out %s)" % [
				full_at, with_rolf, pushed])
	# Past the spots: one spot, three lodgers at night; the first in, the others up, never on a bedroll in the open.
	for who: String in away_before:
		World.production.set_away(who, true)
	World.towns._towns[STORE]["visitors"] = visitors_were.duplicate(true)
	level["spots"] = [laid[0]]
	DayNight.set_hour(22.0)
	var one_spot: Array[String] = _main._inn_goers(STORE, DayNight.now())
	var up_all := [odo, wyn].all(func(who: String) -> bool:
		var each := {"key": who, "places": {"square": Rect2i(door, Vector2i.ONE), "home": Rect2i(door, Vector2i.ONE)}}
		_main._inn_town_side(each, STORE, one_spot, one_spot)
		return each["places"].get("bed") == Rect2i() and bool(each["places"].get("short_stands", false)))
	_check(one_spot == [rolf] and up_all, "one spot, three lodgers at 22:00: Rolf in; the pedlar and the traveller up all night at their stands, no bedroll (%s)" % [one_spot])
	level["spots"] = laid
	rule["towns"] = towns_was
	World.towns._towns[STORE]["visitors"] = visitors_were
	_main._inn_walked_in.clear()
	_main._inn_walked_out.clear()


## 772 amended (2), option B: the Mughouse's floors are an interior of
## wilds/store (811); its taverner works the counter and sleeps in the
## keeper's room in there; the wilds shell is no inn to stand in.
func _test_tavern_keeper() -> void:
	print("
== the taverner inside the Mughouse; the shell no inn to stand in (772 amended (2)) ==")
	_check(_main._interior_town("umbrage_tavern") == "wilds/store" and _main._interior_town("umbrage_tavern_up") == "wilds/store" and _main._interior_town("no_such_level") == "",
		"the tavern's floors are wilds/store's ground; no level, no town")
	var level: Dictionary = _main._zone_level("umbrage_tavern")
	var tavern: Dictionary = Level.tavern_of(level).get("wilds/store", {})
	_check(not tavern.is_empty(), "the Mughouse's tavern place, keyed by its level's town")
	var places: Dictionary = _main._taverner_places(level, tavern)
	var work: Rect2i = places.get("work", Rect2i())
	var home: Rect2i = places.get("home", Rect2i())
	var bed_cell: Vector2i = (places.get("bed_at", {}) as Dictionary).get("cell", Vector2i(-99, -99))
	_check(work.has_point(tavern["counter"]) and (tavern["rect"] as Rect2i).encloses(work), "work about the counter, in the common room (%s, %s)" % [work, tavern["counter"]])
	_check(home == Rect2i(12, 6, 6, 4) and places.get("bed") == home, "home and bed the keeper's room (%s)" % [home])
	_check(World.distance(bed_cell, Vector2i(17, 7)) <= 1, "the keeper's bed there (%s)" % [bed_cell])
	_check(places.get("square") == tavern["rect"] and places.get("inn") == tavern["rect"], "square and inn the common room")
	_check(Townsfolk.night_at(_main.TAVERNER, "taverner:wilds/store", 3) == "work", "up in the night: at the counter")
	var shell := {"town": "store", "use": "inn", "rect": Rect2i(170, 205, 10, 8), "inside": "umbrage_tavern"}
	var open := {"town": "store", "use": "inn", "rect": Rect2i(170, 205, 10, 8)}
	_check(_main._is_shell(shell) and not _main._is_shell(open), "a building with inside is a shell")
	_check(_main._inn_inside({"buildings": [shell]}, {"key": "store"}) and not _main._inn_inside({"buildings": [open]}, {"key": "store"}) 		and not _main._inn_inside({"buildings": [shell]}, {"key": "other"}), "the town's inn inside when its building is a shell")


## 771 amended (5): a town's posts come from its level (Level.posts_of,
## buildings' places), read once; the barrow post's own mix (the dead) only
## while the dead are unquiet, else the night's kinds; another post the
## night's kinds always.
func _test_posts_live() -> void:
	print("
== the posts live from the level; the barrow's dead only while unquiet (771 amended (5)) ==")
	var town := "wilds/store"
	_main.watch_posts.erase(town)
	var posts: Array = _main._posts_of(town)
	var ids: Array = posts.map(func(p: Dictionary) -> String: return str(p["id"]))
	_check(posts.size() == 6 and ids.has("post_barrow") and ids.has("post_crossroads") and posts.all(func(p: Dictionary) -> bool: return p["rect"] is Rect2i and p["rect"].size == Vector2i(3, 3)),
		"Umbrage's six posts read from the wilds level (%s)" % [ids])
	_check(_main._posts_of("no_such_level/store").is_empty(), "a town with no level: none")
	var night: Dictionary = Townsfolk.days()["watch"]["waves"]["kinds"]
	_main.dead_unquiet = func(_t: String) -> bool: return true
	var unquiet: Dictionary = _main._post_kinds(town, "post_barrow")
	_check(unquiet.has("dead"), "the dead unquiet: the barrow post draws them (%s)" % [unquiet])
	_check(_main._post_kinds(town, "post_crossroads") == night, "another post: the night's kinds, no dead (%s)" % [_main._post_kinds(town, "post_crossroads")])
	_main.dead_unquiet = func(_t: String) -> bool: return false
	_check(_main._post_kinds(town, "post_barrow") == night, "the dead at rest: the barrow post as any other (%s)" % [_main._post_kinds(town, "post_barrow")])
	_main.dead_unquiet = Callable()
	_main.watch_posts.erase(town)


## The night watch's waves (771 amended (3)): a manned post's wave sent at
## its time with its watcher there, one out at a time, sized 1 + the
## watchers, of the post's kinds; the first cue told and the captain at the
## post; broken through, 762's threat held by the wave; beaten, paid and
## the captain the warmer, the threat let go. World.raids.wave is stubbed:
## enemy-ai's monster_test covers the wave itself.
func _test_watch_waves() -> void:
	print("\n== the night watch's waves: sent at a manned post, cued, broke, beaten and paid (771 amended (3)) ==")
	var player := _player()
	if player == null or World.economy == null:
		_check(false, "(a player and the economy)")
		return
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.towns.lift_threat(STORE)
	DayNight.set_hour(19.0)
	World.towns.note_rescue(STORE, "rs-gunn", "Gunn", "guard")
	World.production.set_away("rs-gunn", false)
	_sync()
	var gunn := _body("rs-gunn")
	if gunn == null:
		_check(false, "(Gunn the guard)")
		return
	var post_cell: Vector2i = _main._nearest_free(gunn.tile + Vector2i(8, 0))
	var post_rect := Rect2i(post_cell - Vector2i.ONE, Vector2i(3, 3))
	_main.watch_posts[STORE] = [{"id": "rs-post-w", "rect": post_rect, "name": "the wave post"}]
	var sent: Array[Dictionary] = []
	_main.watch_wave = func(town: String, post: Rect2i, kind: String, size: int) -> String:
		sent.append({"town": town, "post": post, "kind": kind, "size": size})
		return "wave:test:%d" % sent.size()
	var told: Array[Dictionary] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind in ["party", "speech"]:
			told.append({"kind": kind, "data": data})
	Net.message_received.connect(heard)
	_put(player, _main._nearest_free(gunn.tile + Vector2i(1, 0)))
	_main._watch_sign_on(player, gunn, "rs-post-w")
	var rule: Dictionary = Townsfolk.days().get("watch", {}).get("waves", {})
	var entry: Dictionary = _main._watch.get(STORE, {}).get("rs-post-w", {})
	var times: Array = entry.get("times", [])
	var span := fposmod(float(rule.get("to", 4)) - float(rule.get("from", 22)), 24.0)
	var gap := float(rule.get("gap_hours", 1.5))
	var spaced := times.size() == int(rule.get("per_night", 2))
	for i in times.size():
		spaced = spaced and float(times[i]) >= 0.0 and float(times[i]) <= span and (i == 0 or float(times[i]) - float(times[i - 1]) >= gap - 0.001)
	_check(spaced, "signed on: the post's wave times tonight, in the window and spaced (%s)" % [times])
	if times.is_empty():
		Net.message_received.disconnect(heard)
		return
	# Before the window at the post, then its time with the watcher away: nothing sent.
	_put(player, _main._nearest_free(post_rect.get_center()))
	DayNight.set_hour(21.5)
	_main._watch_tick(Main.WATCH_TICKS)
	var first := fposmod(float(rule.get("from", 22)) + float(times[0]) + 0.05, 24.0)
	_put(player, _main._nearest_free(gunn.tile + Vector2i(1, 0)))
	DayNight.set_hour(first)
	_main._watch_tick(Main.WATCH_TICKS)
	_check(sent.is_empty(), "before the window, or its watcher away from the post: no wave (%s)" % [sent])
	_put(player, _main._nearest_free(post_rect.get_center()))
	_main._watch_tick(Main.WATCH_TICKS)
	var kinds: Dictionary = rule.get("kinds", {})
	_check(sent.size() == 1 and str(sent[0]["kind"]) in kinds and int(sent[0]["size"]) == 2 and sent[0]["post"] == post_rect and str(entry.get("wave", "")) == "wave:test:1",
		"its time, its watcher at it: a wave of the default kinds, 1 + the watcher, on the post (%s)" % [sent])
	_main._watch_tick(Main.WATCH_TICKS)
	_check(sent.size() == 1, "one wave out on a post at a time")
	var id := "wave:test:1"
	var kind := str(sent[0]["kind"]) if not sent.is_empty() else "wolves"
	told.clear()
	World.raids.wave_coming.emit(id, gunn.zone, kind, post_cell + Vector2i(40, 0), post_cell)
	World.raids.wave_coming.emit(id, gunn.zone, kind, post_cell + Vector2i(20, 0), post_cell)
	var coming: Array = rule.get("coming", {}).get(kind, [])
	var cues := 0
	for each: Dictionary in told:
		if each["kind"] == "party" and str(each["data"].get("text", "")) in coming:
			cues += 1
	_check(cues == 1 and bool(gunn.visit.get("post", false)) and gunn.visit.get("rect") == post_rect,
		"the first cue told once by kind, and the captain comes to the post (%s; %s)" % [told, gunn.visit])
	told.clear()
	World.raids.wave_broke.emit(id, STORE)
	var threat: Dictionary = World.towns.threat_of_town(STORE)
	_check(World.towns.threatened(STORE) == str(Main.WAVE_THREAT[kind]) and ("watch:" + id) in threat.get("held", [])
			and _told_any(told, "party", rule.get("broke", [])) and gunn.visit.is_empty(),
		"broken through: the town's threat held by the wave, the watcher told, the captain off the post (%s; %s)" % [threat, told])
	World.economy.stockpile.deposit(STORE, "gold", 100, "test")
	var gold_before := World.gold_of(player.player_id)
	var owed := int(Production.read_rules().get("commissions", {}).get("watch_wave", 5))
	var score_before := Standing.score(Townsfolk.card_of(World.production, "rs-gunn"), player.player_id)
	told.clear()
	World.raids.wave_beaten.emit(id, STORE)
	var beaten: Array = []
	for line: Variant in rule.get("beaten", []):
		beaten.append(str(line) % owed)
	threat = World.towns.threat_of_town(STORE)
	_check(World.gold_of(player.player_id) - gold_before == owed and _told_any(told, "party", beaten)
			and not ("watch:" + id) in threat.get("held", []) and str(entry.get("wave", "x")).is_empty(),
		"beaten: paid %d from the treasury, told, the threat let go, the post free for its next (%s)" % [owed, told])
	_check(Standing.score(Townsfolk.card_of(World.production, "rs-gunn"), player.player_id) - score_before == Standing.setting("watch_wave"),
		"and the captain thinks the better of them")
	# The second wave: of the post's own kinds; beaten with the treasury at its floor, unpaid.
	entry["kinds"] = {"dead": 1}
	if times.size() > 1:
		DayNight.set_hour(fposmod(float(rule.get("from", 22)) + float(times[1]) + 0.05, 24.0))
		_main._watch_tick(Main.WATCH_TICKS)
	_check(sent.size() == 2 and str(sent[1]["kind"]) == "dead", "its next time: a wave of the post's own kinds (%s)" % [sent])
	var all_gold := World.economy.stockpile.count(STORE, "gold")
	World.economy.stockpile.take(STORE, "gold", all_gold, "test")
	gold_before = World.gold_of(player.player_id)
	told.clear()
	World.raids.wave_beaten.emit("wave:test:2", STORE)
	_check(World.gold_of(player.player_id) == gold_before + int(Production.read_rules().get("commissions", {}).get("watch_wave", 5))
		and World.stockpile.count(STORE, "gold") == 0 and not _told_any(told, "party", rule.get("beaten_unpaid", [])),
		"826: beaten with an empty treasury: paid in full all the same, the trade fronting it (%s)" % [told])
	World.economy.stockpile.deposit(STORE, "gold", all_gold, "test")
	World.economy._trade_debt.erase(STORE)
	_main._watch_tick(Main.WATCH_TICKS)
	_check(sent.size() == 2, "a post's waves done for the night: no third")
	Net.message_received.disconnect(heard)
	_main.watch_wave = Callable()
	_main.watch_posts.erase(STORE)
	_main._watch.clear()
	_main._waves.clear()
	World.towns.lift_threat(STORE)
	World.production.set_away("rs-gunn", true)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)

## Guards who fight (decision 791): armed by trade (the captain's numbers),
## sent to a post they hold it, strike a wave's monster there and call the
## others; beaten, downed and never killed or taken; helped up free, the
## guard the warmer; bled out, laid up at the temple, off duty.
func _test_guards() -> void:
	print("\n== guards who fight: armed, holding a post, the call, downed, raised, laid up (decision 791) ==")
	var player := _player()
	if player == null:
		_check(false, "(a player)")
		return
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.towns.lift_threat(STORE)
	DayNight.set_hour(23.0)
	World.towns.note_rescue(STORE, "rs-gunn", "Gunn", "guard")
	World.towns.note_rescue(STORE, "rs-ward", "Ward", "guard")
	World.production.set_away("rs-gunn", false)
	World.production.set_away("rs-ward", false)
	_sync()
	var gunn := _body("rs-gunn")
	var ward := _body("rs-ward")
	if gunn == null or ward == null:
		_check(false, "(Gunn and Ward, the guards: %s, %s)" % [gunn, ward])
		return
	var rule: Dictionary = Townsfolk.days().get("guard_fight", {})
	var captain := gunn if _main._watch_captain(STORE) == "rs-gunn" else ward
	var other := ward if captain == gunn else gunn
	var other_id := other.worker_id
	_check(captain.max_hp == int(rule.get("captain_hp", 40)) and other.max_hp == int(rule.get("hp", 30))
			and other.attack_damage == int(rule.get("damage", 3)) and captain.attack_damage == int(rule.get("captain_damage", 4)),
		"armed by trade: the captain's hp and blow, a guard's (%d/%d, %d/%d)" % [captain.max_hp, captain.attack_damage, other.max_hp, other.attack_damage])
	_check(World.wielded(other) == "spear" and other.worn == "mail_armour" and other.hands == PackedStringArray(["spear", ""])
			and not World.worn_armour(other).is_empty(),
		"a spear in the right hand (hands [right, left]) and mail worn, its armour read (%s, %s, %s)" % [World.wielded(other), other.worn, other.hands])
	# Sent to a post: it holds it, strikes the wave's monster there and calls the other.
	var post_cell: Vector2i = _main._nearest_free(other.tile + Vector2i(6, 0))
	var post_rect := Rect2i(post_cell - Vector2i.ONE, Vector2i(3, 3))
	_put(player, _main._nearest_free(post_cell + Vector2i(0, 2)))
	_put(other, _main._nearest_free(post_cell))
	_put(captain, _main._nearest_free(post_cell + Vector2i(-8, 0)))
	other.rally(post_rect, "the test post", World.steps + 3000)
	var foe_cell: Vector2i = _main._nearest_free(post_cell + Vector2i(2, 0))
	for offset: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2)]:
		var cell := other.tile + offset
		if World.is_walkable(cell) and World.is_free(cell) and World.has_line_of_sight(other.tile, cell):
			foe_cell = cell  # In the guard's sight: the test town has walls about.
			break
	var foe := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "RsWave%d" % World.tick,
		"tile": foe_cell, "props": {"sight_range": 0}}) as Monster
	if foe == null:
		_check(false, "(the wave's monster)")
		return
	foe.raid = "wave:test:guards"
	foe.max_hp = 60
	foe.hp = 60
	var told: Array[Dictionary] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			told.append({"kind": kind, "data": data})
	Net.message_received.connect(heard)
	_step_until(func() -> bool: return foe.hp < 60, 300)
	_check(foe.hp < 60 and other._foe == foe, "at its post the guard fights the wave's monster (its hp %d)" % foe.hp)
	var call_lines: Array = []
	for line: Variant in rule.get("call", []):
		call_lines.append(str(line))
	var called := false
	for each: Dictionary in told:
		called = called or str(each["data"].get("text", "")) in call_lines
	_check(called and bool(captain.visit.get("post", false)) and captain.visit.get("rect") == post_rect,
		"taking a foe it calls, and the other guard comes to hold the post (%s; %s)" % [told, captain.visit])
	# Beaten: downed, never killed or taken.
	_check(World.raids._spared(other, foe, &"attack") == "", "a raider never takes a guard")
	told.clear()
	World.damage(other, other.hp, foe)
	_check(World.is_downed(other) and other.spawned and other.hp == 1, "beaten: downed at 1 hp, not killed")
	var downed_lines: Array = rule.get("downed", [])
	_check(_told_any(told, "speech", downed_lines), "and says so (%s)" % [told])
	# Helped up: free, and the guard thinks the better of them.
	var score_before := Standing.score(Townsfolk.card_of(World.production, other.worker_id), player.player_id)
	told.clear()
	_main._guard_raised(player, other)
	_check(not World.is_downed(other) and other.hp == roundi(other.max_hp * 0.5) and _told_any(told, "speech", rule.get("raised", [])),
		"helped up: at half its hp, with its thanks (%d; %s)" % [other.hp, told])
	_check(Standing.score(Townsfolk.card_of(World.production, other.worker_id), player.player_id) - score_before == Standing.setting("guard_raised"),
		"and it thinks the better of them")
	# Hurt below fall_back: back to the square.
	World.despawn(foe)
	other._foe = null
	World.damage(other, other.hp - 1, null, &"fire")
	World.step()
	_check(other._fall_back, "hurt below %s of its hp: it falls back to the square" % rule.get("fall_back_at", 0.4))
	# Bled out unraised: laid up at the temple, off duty.
	World.damage(other, other.hp, null, &"attack")
	World.damage(other, other.hp, null, &"bled")
	_sync()
	var back := _body(other_id)
	_check(_main._laid_up.has(other_id) and back != null and back.laid_up() and not back._fight(),
		"bled out unraised: back, laid up at the temple, off duty (%s)" % [back.visit if back != null else "no body"])
	Net.message_received.disconnect(heard)
	_main._laid_up.clear()
	World.towns.lift_threat(STORE)
	World.production.set_away("rs-gunn", true)
	World.production.set_away("rs-ward", true)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)


## The guards' posts (1008, npc's; the coordinator's rows): the level's guard work spots are its town's manned posts,
## filled in their "order"; the town's guards in id order take one each, its ground their work and its spot theirs
## alone, stood by day (the post 6 to 18); a guard with no post left keeps the square; a level with no guard spot
## moves nobody (today's map); Level keeps a spot's "order".
func _test_guard_posts() -> void:
	print("\n== the guards' posts: one each, in the level's order (1008) ==")
	var warnings: Array[String] = []
	var read := Level.spots_from({"spots": [{"use": "work", "cell": [1, 1], "face": [1, 2], "town": "t", "trade": "guard", "order": 2},
		{"use": "work", "cell": [5, 5], "face": [5, 6], "town": "t", "trade": "guard"}]}, warnings)
	_check(read.size() == 2 and read[0].get("order") == 2 and read[0]["order"] is int and not read[1].has("order") and warnings.is_empty(),
		"Level keeps a spot's order as an int, and gives none where the entry has none (%s, %s)" % [read, warnings])
	var day: Array = [6.5, 12.0, 17.5, 19.0, 21.0, 2.0].map(func(hour: float) -> String: return Townsfolk.whereabouts("guard", hour, "", "", "", 3))
	_check(day == ["work", "work", "work", "inn", "square", "home"],
		"a guard's day: its post 6 to 18, the inn till 20, the square till 22, then home (%s)" % [day])
	var player := _player()
	if player == null:
		_check(false, "(a player)")
		return
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.towns.lift_threat(STORE)
	DayNight.set_hour(12.0)
	var guards: Array[String] = ["rs-gunn", "rs-ward", "rs-wynn"]
	for each: Array in [["rs-gunn", "Gunn"], ["rs-ward", "Ward"], ["rs-wynn", "Wynn"]]:
		World.towns.note_rescue(STORE, each[0], each[1], "guard")
		World.production.set_away(each[0], false)
	var place: Dictionary = World.holdings.place(STORE)
	var key := str(place.get("key", ""))
	var store: Vector2i = place.get("cell", Vector2i.ZERO)
	var area: Dictionary = _main._world_map.areas.get(World.zone.name, {})
	var spots_before: Variant = area.get("spots")
	var kept: Array = (spots_before as Array).duplicate() if spots_before is Array else []
	var post := func(cell: Vector2i, order: int) -> Dictionary:
		return {"use": "work", "cell": cell, "face": cell + Vector2i(0, 1), "pose": "stand", "town": key, "trade": "guard", "order": order}
	var south: Dictionary = post.call(_main._nearest_free(store + Vector2i(0, 6)), 1)
	var west: Dictionary = post.call(_main._nearest_free(store + Vector2i(-6, 0)), 2)
	# Today's map: no guard spot laid, every guard its square's patch as before.
	_sync()
	var before := {}
	for who in guards:
		var body := _body(who)
		before[who] = body.places.get("work") if body != null else null
	_check(before["rs-gunn"] != null and before["rs-gunn"] == before["rs-ward"] and before["rs-ward"] == before["rs-wynn"],
		"no guard spot laid (today's map): all three guards keep the square's patch, nobody moved (%s)" % [before])
	area["spots"] = kept + [west, south]  # The file's order W, S; the level's order S, then W.
	_sync()
	var gunn := _body("rs-gunn")
	var ward := _body("rs-ward")
	var wynn := _body("rs-wynn")
	if gunn != null and ward != null and wynn != null:
		_check(gunn.places.get("work") == Main._spots_area([south]) and gunn.places.get("spots", {}).get("work") == [south]
				and ward.places.get("work") == Main._spots_area([west]) and ward.places.get("spots", {}).get("work") == [west],
			"two guards, two posts in the level's order: the first by id the S post, the next the W, each its post's ground and spot alone (%s %s, %s %s)"
				% [gunn.places.get("work"), gunn.places.get("spots", {}).get("work"), ward.places.get("work"), ward.places.get("spots", {}).get("work")])
		_check(wynn.places.get("work") == before["rs-wynn"] and not wynn.places.get("spots", {}).has("work"),
			"a third guard with no third post keeps the square, as with none laid (%s)" % [wynn.places.get("work")])
		# By day each stands at its own post's spot and at no other's.
		var stood := {}
		var wrong: Array = []
		for i in 1500:
			if i % 100 == 0:
				DayNight.set_hour(12.0)
			World.step()
			for body: Resident in [gunn, ward, wynn]:
				if body._spot.is_empty() or body.tile != body._spot.get("cell"):
					continue
				var own: Variant = south["cell"] if body == gunn else (west["cell"] if body == ward else null)
				if body.tile == own:
					stood[body.worker_id] = true
				elif body.tile == south["cell"] or body.tile == west["cell"]:
					wrong.append([body.worker_id, body.tile])
			if stood.has("rs-gunn") and stood.has("rs-ward"):
				break
		_check(stood.has("rs-gunn") and stood.has("rs-ward") and wrong.is_empty(),
			"by day the first stands at the S post's spot, the next at the W's, nobody at another's (%s; wrong %s)" % [stood, wrong])
	else:
		_check(false, "(the three guards' bodies: %s, %s, %s)" % [gunn, ward, wynn])
	if spots_before == null:
		area.erase("spots")
	else:
		area["spots"] = spots_before
	for who in guards:
		World.production.set_away(who, true)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)

## Whether [param told] holds a [param kind] message whose text is one of [param texts].
func _told_any(told: Array[Dictionary], kind: String, texts: Array) -> bool:
	for each: Dictionary in told:
		if each["kind"] == kind and str(each["data"].get("text", "")) in texts:
			return true
	return false


## The night watch (decision 771, phase 1): the guard captain offers a post
## at dusk; the one who takes it stands it till dawn and is paid from the
## treasury (what it has); one who leaves it is told, unpaid.
func _test_watch() -> void:
	print("\n== the night watch: the captain's post at dusk, stood till dawn, paid (decision 771) ==")
	var player := _player()
	if player == null or World.economy == null:
		_check(false, "(a player and the economy)")
		return
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.towns.lift_threat(STORE)
	DayNight.set_hour(19.0)
	World.towns.note_rescue(STORE, "rs-gunn", "Gunn", "guard")
	World.production.set_away("rs-gunn", false)
	_sync()
	var gunn := _body("rs-gunn")
	_check(gunn != null and _main._watch_captain(STORE) == "rs-gunn", "(Gunn the guard is the town's captain)")
	if gunn == null:
		return
	var post_cell: Vector2i = _main._nearest_free(gunn.tile + Vector2i(8, 0))
	var post_rect := Rect2i(post_cell - Vector2i.ONE, Vector2i(3, 3))  # On the room's floor, off Gunn.
	_main.watch_posts[STORE] = [{"id": "rs-post-a", "rect": post_rect, "name": "the test post"}]
	var told: Array[Dictionary] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind in ["party", "speech"]:
			told.append({"kind": kind, "data": data})
	Net.message_received.connect(heard)
	_put(player, _main._nearest_free(gunn.tile + Vector2i(1, 0)))
	var offer := {}
	for each: Dictionary in Offers.of("rs-gunn", player.player_id):
		if str(each.get("kind", "")) == Offers.WATCH:
			offer = each
	_check(not offer.is_empty() and "the test post" in str(offer.get("words", "")), "at dusk the captain offers a post (%s)" % [offer])
	DayNight.set_hour(12.0)
	_check(Offers.of("rs-gunn", player.player_id).all(func(each: Dictionary) -> bool: return str(each.get("kind", "")) != Offers.WATCH), "at noon, no watch offered")
	DayNight.set_hour(19.0)
	told.clear()
	_main._accept_offer(player, str(offer.get("id", "")), 0)
	var lines: Array = Townsfolk.days().get("watch", {}).get("sign_on", [])
	_check(_main._on_watch(player.player_id) and _told_any(told, "speech", lines.map(func(line: Variant) -> String: return str(line) % "the test post")),
		"taken: on the watch, and the captain names the post (%s)" % [told])
	_check(Offers.of("rs-gunn", player.player_id).all(func(each: Dictionary) -> bool: return str(each.get("kind", "")) != Offers.WATCH), "no second post for one on the watch")
	# Stood: at the post through the night, paid at dawn from a funded treasury.
	_put(player, _main._nearest_free(post_cell))
	_main._watch_tick(Main.WATCH_TICKS)
	var entry: Dictionary = _main._watch[STORE]["rs-post-a"]
	_check(int(entry["stood"]) > 0, "at the post: the watch counts it stood (%s in %s; post %s in %s; found %s)" % [player.tile, player.zone, entry["rect"], entry["zone"], _main._watcher(player.player_id) != null])
	World.economy.stockpile.deposit(STORE, "gold", 100, "test")
	var gold_before := World.gold_of(player.player_id)
	var owed := int(Production.read_rules().get("commissions", {}).get("watch_night", 10))
	told.clear()
	DayNight.set_hour(6.25)
	_main._watch_tick(Main.WATCH_TICKS)
	var paid_lines: Array = Townsfolk.days().get("watch", {}).get("paid", [])
	var paid_ok: bool = World.gold_of(player.player_id) - gold_before == owed and not _main._on_watch(player.player_id)
	_check(paid_ok and _told_any(told, "party", paid_lines.map(func(line: Variant) -> String: return str(line) % owed)),
		"dawn: paid %d gold from the treasury, told, the watch over (%s)" % [owed, told])
	var card := Townsfolk.card_of(World.production, "rs-gunn")
	_check(Standing.score(card, player.player_id) >= Standing.setting("watch"), "and the captain thinks the better of them (%d)" % Standing.score(card, player.player_id))
	# Left: away past the grace, told, unpaid.
	DayNight.set_hour(19.0)
	_put(player, _main._nearest_free(gunn.tile + Vector2i(1, 0)))
	_main._watch_sign_on(player, gunn, "rs-post-a")
	_check(_main._on_watch(player.player_id), "(signed on again the next night)")
	told.clear()
	var grace := int(float(Townsfolk.days().get("watch", {}).get("grace_hours", 1.0)) * DayNight.day_steps / 24.0)
	for i in grace / Main.WATCH_TICKS + 2:
		_main._watch_tick(Main.WATCH_TICKS)
	var left := str(Townsfolk.days().get("watch", {}).get("left", ""))
	_check(not _main._on_watch(player.player_id) and _told_any(told, "party", [left]),
		"away from the post past the grace: left it, told, off the watch (%s)" % [told])
	# A treasury at its floor: the unpaid line, no gold.
	_main._watch_sign_on(player, gunn, "rs-post-a")
	_put(player, _main._nearest_free(post_cell))
	var all_gold := World.economy.stockpile.count(STORE, "gold")
	World.economy.stockpile.take(STORE, "gold", all_gold, "test")
	gold_before = World.gold_of(player.player_id)
	told.clear()
	DayNight.set_hour(6.25)
	_main._watch_tick(Main.WATCH_TICKS)
	var unpaid := str(Townsfolk.days().get("watch", {}).get("unpaid", ""))
	_check(World.gold_of(player.player_id) == gold_before + int(Production.read_rules().get("commissions", {}).get("watch_night", 10))
		and not _told_any(told, "party", [unpaid]) and World.stockpile.count(STORE, "gold") == 0,
		"826: an empty treasury: paid in full all the same, the trade fronting it (%s)" % [told])
	World.economy.stockpile.deposit(STORE, "gold", all_gold, "test")
	World.economy._trade_debt.erase(STORE)
	Net.message_received.disconnect(heard)
	_main.watch_posts.erase(STORE)
	_main._watch.clear()
	World.production.set_away("rs-gunn", true)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)


## Short sleep (decision 772; Jeff: "not have npcs sleep the entire night
## cycle... only sleep for a 5-10 minutes each"): each sleeps one spell by
## its id; outside it, a home stint is the night's place, never home.
func _test_short_sleep() -> void:
	print("
== short sleep: one spell each, staggered, up the rest of the night (decision 772) ==")
	var ids: Array[String] = []
	for i in 12:
		ids.append("rs-night%02d" % i)
	var lengths_ok := true
	var starts := {}
	for id: String in ids:
		var spell := Townsfolk.sleep_spell(id)
		var length := fposmod(spell.y - spell.x, 24.0)
		lengths_ok = lengths_ok and length >= 1.5 - 0.001 and length <= 2.5 + 0.001 and Townsfolk._within(spell.x, 23.0, 5.5)
		starts[snappedf(spell.x, 0.5)] = true
	_check(lengths_ok, "each spell 1.5 to 2.5 hours, begun between 23:00 and 05:30 (875 amended (2))")
	_check(starts.size() >= 4, "staggered: their starts spread through the night (%d half-hours)" % starts.size())
	var never_all := true
	var most_abed := 0
	var by_half: Array = []
	for half in 18:
		var hour := fposmod(21.0 + half * 0.5, 24.0)
		var abed := ids.filter(func(id: String) -> bool: return Townsfolk.asleep_at(id, hour)).size()
		never_all = never_all and abed < ids.size()
		most_abed = maxi(most_abed, abed)
		by_half.append(abed)
	# 875 amended (2): spells from 23:00 (not 21:00) to 05:30 crowd them into a shorter night; never all abed,
	# and at most two in three abed at once (half before, the 21:00 window).
	_check(never_all and most_abed * 3 <= ids.size() * 2, "the town is never all abed; at most two in three abed at once (most %d of %d; by half hour from 21:00 %s)" % [most_abed, ids.size(), by_half])
	var id := ids[0]
	var spell := Townsfolk.sleep_spell(id)
	var mid := fposmod(spell.x + fposmod(spell.y - spell.x, 24.0) / 2.0, 24.0)
	var asleep_where := Townsfolk.whereabouts("cook", mid, "", "", id, 3)
	_check(asleep_where == "home", "in her spell: home (%s at %.2f)" % [asleep_where, mid])
	# Her home stint (19 to 5, the offset aside) outside the spell and its lead: the night's place.
	var outside: Array = []
	var awake_hour := 20.0
	for quarter in 32:
		var hour := fposmod(20.0 + quarter * 0.25, 24.0)
		if Townsfolk._within(hour, 20.0, 4.0) and not Townsfolk.asleep_at(id, hour + 0.5) and not Townsfolk.asleep_at(id, hour - 0.25):
			awake_hour = hour
			outside.append(Townsfolk.whereabouts("cook", hour, "", "", id, 3))
	_check(not outside.is_empty() and outside.all(func(where: String) -> bool: return where in ["inn", "square", "temple"] and where == outside[0]),
		"up in the night: the inn, the square or the chapel, one place the night through (%s)" % [outside])
	_check(Townsfolk.whereabouts("guard", awake_hour, "", "", "rs-guard", 3) in ["square", "home"]
		and Townsfolk.whereabouts("priest", fposmod(Townsfolk.sleep_spell("rs-priest").y + 0.5, 24.0), "", "", "rs-priest", 3) in ["temple", "work", "square"],
		"the guard up on the square, the priest at his chapel")
	_check(Townsfolk.whereabouts("cook", 1.0, "", "", "", 3) == "home", "(no id: home the night through, as before)")


## --test-temple-day (404 amended): today everyone's temple day at its
## hour, off again after; Main honours it only beside --run-marker.
func _test_temple_day_flag() -> void:
	print("\n== --test-temple-day: today is everyone's temple day, tests only (404 amended) ==")
	var temple: Dictionary = Townsfolk.days().get("temple", {})
	var hour := float(temple.get("from", 9)) + 0.25
	var every := int(temple.get("every_days", 0))
	var ids := ["rs-a", "rs-b", "rs-c", "rs-d", "rs-e", "rs-f", "rs-g", "rs-h", "rs-i", "rs-j"]
	var at := func() -> Array: return ids.map(func(id: String) -> String: return Townsfolk.whereabouts("cook", hour + Townsfolk.offset_of(id), "", "", id, 3))
	var before: Array = at.call()
	Townsfolk.test_temple_day = true
	var all: Array = at.call()
	Townsfolk.test_temple_day = false
	_check(every <= 1 or before.count("temple") < ids.size(), "(not everyone's temple day by the clock: %s)" % [before])
	_check(all.all(func(where: String) -> bool: return where == "temple"), "the flag: everyone at the temple at its hour (%s)" % [all])
	_check(at.call() == before, "off again: as the clock has it")
	_check(not Net.test_temple_day and not Townsfolk.test_temple_day, "(no flag on this run's command line: nothing honoured)")


## The hill herder (640, npc's side): a body at his fold by day and his hut
## by night while near; on his drove, at the buyer's square; a herder's
## greeting; the sheltering word for a sought one placed at his fold.
func _test_herder() -> void:
	print("\n== the hill herder: a body at his fold and hut, at the buyer's square on his drove, his greeting, the sheltering word (640, npc's side) ==")
	var fold_cell := Vector2i(7, 8)
	var place := "%s/herders_hut@%d,%d" % [TOWN, fold_cell.x, fold_cell.y]
	World.holdings._places[place] = {"id": place, "area": TOWN, "key": "herders_hut", "cell": fold_cell, "name": "the herder's hut",
		"kind": "other", "radius": 2, "worth": 0, "start": Factions.NOBODY}
	World.holdings._holder[place] = Factions.NOBODY
	World.holdings._strength[place] = 0
	World.holdings._since[place] = World.holdings.now()  # The save reads every holding's three (to_dict).
	var who := "herder:" + place
	DayNight.set_hour(12.0)
	_check(World.production.add_worker(who, "Grim", ["herder"], place, TOWN), "(Grim seated at the fold, as economy does)")
	_sync()
	var grim := _body(who)
	var hut := Rect2i(fold_cell - Vector2i.ONE, Vector2i(3, 3))
	var fold := Rect2i(fold_cell - Vector2i(2, 2), Vector2i(5, 5))
	_check(grim != null and grim.town == place and grim.trade == "herder" and grim.places["work"] == fold and grim.places["home"] == hut,
		"a body, his town the fold's place, the fold his work and the hut his home (%s)" % [grim.places if grim != null else null])
	if grim == null:
		return
	_step_until(func() -> bool: return grim.doing == Resident.Doing.WORK and World.distance(grim.tile, fold_cell) <= 3, 60)
	_check(grim.doing == Resident.Doing.WORK and World.distance(grim.tile, fold_cell) <= 3, "midday: at the fold (at %s)" % grim.tile)
	# At his fold he herds (566 amended, phase 2): a cell of it, facing its middle, shown there.
	var herding: Dictionary = _main._task_for(grim)
	_check(herding.get("kind") == "herd" and fold.has_point(herding.get("cell", Vector2i(-1, -1))) and herding.get("face") == fold.get_center(),
		"at his fold he herds: a cell of it, facing its middle (%s)" % [herding])
	_step_until(func() -> bool: return grim.activity == "herd", 400)
	_check(grim.activity == "herd" and fold.has_point(grim.tile), "shown there (%s at %s)" % [grim.activity, grim.tile])
	DayNight.set_hour(_spell_hour(grim.worker_id))  # His own sleep spell (772).
	_step_until(func() -> bool: return grim.doing == Resident.Doing.HOME and World.distance(grim.tile, fold_cell) <= 3, 60)
	_check(grim.doing == Resident.Doing.HOME and World.distance(grim.tile, fold_cell) <= 3, "night: home in the hut (at %s)" % grim.tile)
	# With maps' buildings (640, maps' side: a building.hut beside the place, a building.fold within FOLD_REACH):
	# the fold his work and the hut his home, in place of the ground and the 3x3.
	var buildings: Array = _main._world_map.areas[TOWN]["buildings"]
	var pen := {"slot": "building.fold", "rect": Rect2i(5, 6, 4, 2), "facing": Vector2i(0, 1), "town": "", "use": ""}
	var hut_house := {"slot": "building.hut", "rect": Rect2i(6, 9, 3, 2), "facing": Vector2i(0, -1), "town": "", "use": ""}
	buildings.append(pen)
	buildings.append(hut_house)
	_sync()
	_check(grim.places["work"] == pen["rect"] and grim.places["home"] == hut_house["rect"] and grim.places["square"] == pen["rect"],
		"with the map's fold and hut: the fold his work, the hut his home (%s)" % [grim.places])
	buildings.erase(pen)
	buildings.erase(hut_house)
	_sync()
	var rules: Dictionary = Townsfolk.rules().get("greet", {})
	var lines: Array = rules.get("trades", {}).get("herder", [])
	_check(lines.size() == 3 and lines.has(Resident.greet_word("herder", "stranger", rules, 7)), "his greeting is a herder's (%s)" % Resident.greet_word("herder", "stranger", rules, 7))
	# The sheltering word: a sought one of the town placed at his fold, nobody leading them home.
	_check(_main._shelter_words(place).is_empty(), "nobody sheltering: no word")
	var town_record := World.towns._town(STORE)
	town_record["sought"] = town_record.get("sought", {})  # Made on the first sought (Towns.seek).
	town_record["sought"]["rs-hilde"] = {"id": "rs-hilde", "name": "Hilde", "trade": "carpenter", "place": place, "where": "hills", "holder": "",
		"story": "", "since": 0, "next_try": 0, "freed_by": "", "tries": 0, "wandered": false, "door": ""}
	_check(_main._shelter_words(place) == "Hilde the carpenter is up at my fold, sheltering with me. Take them home if you can.", "a sought one at his fold: his word (%s)" % _main._shelter_words(place))
	town_record["sought"]["rs-hilde"]["freed_by"] = "p1"
	_check(_main._shelter_words(place).is_empty(), "being led home: no word")
	town_record["sought"].erase("rs-hilde")
	_test_balance_herder(grim, place)
	# His drove: away until the record's back, the buyer's butchery standing: a body at the buyer's square.
	DayNight.set_hour(12.0)
	World.towns._town(STORE)["buildings"]["butchery"] = {"kind": "butchery", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
	_check(World.towns.drove_town(place) == STORE, "(the test town buys his sheep: %s)" % World.towns.drove_town(place))
	World.production.set_away(who, true)
	World.towns._herders[place] = {"since": 0, "season": "", "lambs": 0.0, "next": 0, "back": World.production.now() + 100000, "unsold": 0, "buyer": STORE}  # The buyer kept while away (640 amended, economy's side).
	_sync()
	grim = _body(who)
	var square := Rect2i(3, 1, 5, 5)
	_check(grim != null and grim.town == STORE and grim.places["square"] == square and grim.places["home"] == square,
		"on his drove: a body at the buyer's square, its town the buyer's (%s)" % [grim.places if grim != null else null])
	_check(grim != null and _main._task_for(grim).is_empty(), "on his drove he herds nothing at the buyer's")
	World.towns._herders[place]["back"] = 0
	_sync()
	_check(_body(who) == null, "the walk home: no body till he is back")
	World.production.set_away(who, false)
	_sync()
	grim = _body(who)
	_check(grim != null and grim.town == place, "home: at his fold again")
	World.production.set_away(who, true)
	World.towns._herders.erase(place)
	World.towns._town(STORE)["buildings"].erase("butchery")
	_sync()


## The balance quest's herder (761, npc's side (2)): his hail once a day, the
## ask with his flock and the days in words, the grudge and his standing by
## what Balance counts against the player's name, the ending once, the party
## line to the area.
func _test_balance_herder(grim: Resident, fold: String) -> void:
	print("
== the balance quest's herder: hail, ask, flock and days, grudge, standing, the ending (761, npc's side (2)) ==")
	var player := _player()
	_check(World.balance != null and player != null, "(a balance and a player)")
	if World.balance == null or player == null:
		return
	DayNight.set_hour(12.0)
	_step_until(func() -> bool: return grim.doing == Resident.Doing.WORK and not grim.sleeping(), 120)
	var rules: Dictionary = Townsfolk.rules().get("balance", {})
	var day: int = _main._balance_day()
	var sheep := World.stockpile.count(fold, "sheep")
	if sheep < 8:
		World.stockpile.deposit(fold, "sheep", 8 - sheep, "test", "test")
	elif sheep > 8:
		World.stockpile.take(fold, "sheep", sheep - 8, "test")
	var name: String = World._label_of(player)
	World.balance._quests[fold] = {"area": TOWN, "town": STORE, "from": day, "until": day + 3, "wolves": 5.0, "deer": 10.0,
		"lost": 4, "left": 0, "home": 0, "left_by": {}, "home_by": {}}
	var told: Array[Dictionary] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind in ["speech", "party"]:
			told.append({"kind": kind, "text": str(data.get("text", ""))})
	Net.message_received.connect(heard)
	var said := func(key: String) -> bool:
		var lines: Array = rules.get(key, [])
		return told.any(func(each: Dictionary) -> bool: return each["kind"] == "speech" and lines.any(func(line: Variant) -> bool:
			return each["text"] == str(line) or (str(line).contains("{") and each["text"].begins_with(str(line).get_slice("{", 0)))))
	var greet := func() -> void:
		told.clear()
		_main._greet_at.clear()
		_main._resident_asks = _main._resident_asks.filter(func(each: Dictionary) -> bool: return int(each["body"]) != grim.get_instance_id())
		_main._greeted(player, grim)
	# The hail: the first time a player comes within hearing, 3 cells off (playtest's run), ahead of the mind; once an ask.
	_put(player, _main._nearest_free(grim.tile + Vector2i(3, 0)))
	var asks_were: Array = _main._resident_asks.duplicate()
	_main._resident_asks.append({"body": 0, "ask": {}, "at": World.tick, "player": "", "peer": 0})  # The mind busy.
	told.clear()
	_main._hails_tick()
	_check(World.distance(player.tile, grim.tile) > Main.TALK_REACH and said.call("hail"), "a player %d cells off, the mind busy: his hail (%s)" % [World.distance(player.tile, grim.tile), told])
	_main._resident_asks = asks_were
	told.clear()
	_main._hails_tick()
	_check(not said.call("hail") and not _main._balance_hail(grim, player), "once an ask")
	_put(player, _main._nearest_free(grim.tile + Vector2i(1, 0)))
	# A click: the ask, his flock, the days.
	greet.call()
	_check(said.call("ask"), "a click: the ask (%s)" % [told])
	_check(told.any(func(each: Dictionary) -> bool: return each["text"].contains("eight") and each["text"].contains("twelve")), "his flock in words: eight of twelve (%s)" % [told])
	_check(told.any(func(each: Dictionary) -> bool: return each["text"].contains("three days")), "the days left in words (%s)" % [told])
	# Meat sold at a counter is brought home by its seller, as at the depot (761 amended (5)).
	var meat := World.items.mint("meat", "test")
	var meat_slot := World.room_for(player, meat)
	if meat_slot >= 0 and World.put_item(player, player, meat_slot, meat):
		World.balance._carried[meat] = {"area": TOWN, "by": name}
		World._sold(player, player, meat_slot, meat, STORE, player.player_id, 0, player)
		_check(World.balance._quests[fold]["home_by"] == {name: 1} and int(World.balance._quests[fold]["home"]) == 1,
			"meat sold at the counter: brought home, by the seller's name as at the depot (%s)" % [World.balance._quests[fold]["home_by"]])
	else:
		_check(false, "(a cut of meat in the pack)")
	# Meat left lying against the player's name: the grudge, and standing down; brought home, up.
	var card := Townsfolk.card_of(World.production, grim.worker_id)
	var before := int(card.get("standing", {}).get(player.player_id, {}).get("score", 0))
	World.balance._quests[fold]["left_by"] = {name: 2}
	World.balance._quests[fold]["home_by"] = {name: 1}
	greet.call()
	_check(said.call("grudge") and not said.call("ask"), "meat left lying: the grudge in place of the ask (%s)" % [told])
	card = Townsfolk.card_of(World.production, grim.worker_id)
	var after := int(card.get("standing", {}).get(player.player_id, {}).get("score", 0))
	_check(after == before - 1, "standing: +1 brought home, -2 left lying (%d -> %d)" % [before, after])
	greet.call()
	card = Townsfolk.card_of(World.production, grim.worker_id)
	_check(int(card.get("standing", {}).get(player.player_id, {}).get("score", 0)) == after, "settled once, not again")
	_check(not _main._balance_hail(grim, player), "(still no hail)")
	# The last day.
	World.balance._quests[fold]["until"] = day + 1
	greet.call()
	_check(said.call("days_last"), "the last day (%s)" % [told])
	# Judged balanced: the party line to the area, his ending once, thanks to one who brought meat home.
	# Two more pieces brought home, and no talk before the judging: settled at the judging all the same.
	World.balance._quests[fold]["home_by"] = {name: 3}
	_main._balance_keep()
	World.balance._quests.erase(fold)
	told.clear()
	_main._on_balance_judged(fold, "balanced")
	_main._on_balance_zone_judged(str(World.holdings.place(fold).get("area", "")), "balanced", [fold])
	var party := str(rules.get("party", {}).get("balanced", "")) % "Grim"
	_check(told.any(func(each: Dictionary) -> bool: return each["kind"] == "party" and each["text"] == party), "the players in the area read it (%s)" % [told])
	card = Townsfolk.card_of(World.production, grim.worker_id)
	var judged_at := int(card.get("standing", {}).get(player.player_id, {}).get("score", 0))
	_check(judged_at == after + 2 + Main.BALANCE_THANKS and not said.call("balanced"),
		"settled at the judging without a talk: +2 brought home and the thanks (%d -> %d), his words wait" % [after, judged_at])
	greet.call()
	card = Townsfolk.card_of(World.production, grim.worker_id)
	_check(said.call("balanced") and int(card.get("standing", {}).get(player.player_id, {}).get("score", 0)) == judged_at,
		"his thanks in words at the next talk, and no more standing: no double thanks, no double count (%s)" % [told])
	greet.call()
	_check(not said.call("balanced"), "told once")
	# A new ask, heard on a click first: no hail after it.
	World.balance._quests[fold] = {"area": TOWN, "town": STORE, "from": day + 5, "until": day + 8, "wolves": 5.0, "deer": 10.0,
		"lost": 0, "left": 0, "home": 0, "left_by": {}, "home_by": {}}
	greet.call()
	_check(said.call("ask") and not _main._balance_hail(grim, player), "a new ask heard on a click: no hail after it (%s)" % [told])
	World.balance._quests.erase(fold)
	Net.message_received.disconnect(heard)
	_main._balance_ends.erase(fold)
	card = Townsfolk.card_of(World.production, grim.worker_id)
	card.erase("balance")
	World.production.set_card(grim.worker_id, card)


## Snagfin (decision 471): a settled resident of another kind, with a stall
## for a home, a card in Jeff's words, no kin, and a neutral start with a
## player; one of the townsfolk, so raiders take him as they take anyone.
func _test_settled_goblin() -> void:
	print("\n== Snagfin, the town's goblin merchant: settled, a stall, his card, no kin (decision 471) ==")
	var table := Townsfolk.days().duplicate(true)
	table["settled"] = {"rs-snag": {"name": "Snagfin", "town": STORE, "trade": "merchant", "type": "merchant", "kind": "imp", "home": [4, 4],
		"came": "came to the town from the goblins and stays, somewhat outcast but tolerated",
		"fact": "Snagfin is a goblin among humans; the town tolerates him, which is more than most do.", "outcast": true}}
	Townsfolk.use_days(table)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(10.0)
	# The test town is crowded (room 3), so economy's door, Towns.move_in, which Main._seat_settled takes
	# and economy's rescue_test covers, would refuse him here: seated as a rescue, with his type set as the door sets it.
	_check(World.towns.note_rescue(STORE, "rs-snag", "Snagfin", "merchant"), "(Snagfin the merchant, a resident)")
	World.production._workers["rs-snag"]["type"] = "merchant"
	_main._write_settled_card("rs-snag", table["settled"]["rs-snag"])
	_sync()
	var snag := _body("rs-snag")
	_check(snag != null and snag.label == "Snagfin" and str(snag.spawn_spec.get("kind", "")) == "imp", "a body, labelled, with the goblin's kind in its spec (%s)" % [snag.spawn_spec.get("kind", "") if snag != null else "none"])
	_check(snag != null and snag.places["home"] == Rect2i(3, 3, 3, 3) and snag.places["work"] == Rect2i(4, 2, 3, 3), "his home the stall about the marked cell, his work the store's counter (%s)" % [snag.places if snag != null else {}])
	var card := Townsfolk.card_of(World.production, "rs-snag")
	_check(card.get("came", "") == "came to the town from the goblins and stays, somewhat outcast but tolerated" and card.get("outcast", false)
		and card.get("facts", []).any(func(f: Dictionary) -> bool: return str(f["text"]).begins_with("Snagfin is a goblin among humans")), "his card: Jeff's words, outcast")
	_check(card.get("kin", {}).is_empty() and card.get("grudge", []).is_empty(), "no kin and no grudge rolled for him")
	_check(Standing.words(card, "player-who-killed-him-often") == "stranger", "a player who fought the imp every session starts neutral with the man")
	_check(snag != null and World.townsfolk().has(snag), "one of the townsfolk: raiders take him as they take anyone")
	World.production.set_away("rs-snag", true)
	_sync()
	Townsfolk.use_days({})


## A lawspeaker (459) spawned while on his rounds starts at the hour's stop
## (a home of the town's), not in the square; found by economy's appointment.
func _test_lawspeaker_mid_rounds() -> void:
	print("\n== a lawspeaker spawned mid-rounds stands at the hour's stop (459) ==")
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	World.production.set_away("rs-snag", true)
	_check(World.towns.note_rescue(STORE, "rs-law", "Hrolf", "lawspeaker"), "(Hrolf the lawspeaker, a resident)")
	World.production.set_away("rs-folk00", false)
	World.production.set_away("rs-folk01", false)
	DayNight.set_hour(9.0)
	_sync()
	var law := _body("rs-law")
	_check(law != null and law.doing == Resident.Doing.ROUNDS, "at nine he is on his rounds (%s)" % [law.doing if law != null else -1])
	var stops: Array = law.places.get("rounds", []) if law != null else []
	_check(not stops.is_empty() and stops.all(func(s: Dictionary) -> bool: return s.get("id", "") != "rs-law"), "his stops are the others' homes, never his own: %s" % [stops.map(func(s: Dictionary) -> String: return str(s["who"]))])
	var stop := Townsfolk.round_stop(stops.size(), Townsfolk.day_of(DayNight.now()), DayNight.hour(DayNight.now())) if not stops.is_empty() else -1
	_check(law != null and stop >= 0 and (stops[stop]["rect"] as Rect2i).grow(1).has_point(law.tile), "and his body stands at (or beside) the hour's stop, not the square (%s in %s)" % [law.tile if law != null else Vector2i.ZERO, stops[stop]["rect"] if stop >= 0 else Rect2i()])
	World.production.set_away("rs-law", true)
	World.production.set_away("rs-folk00", true)
	World.production.set_away("rs-folk01", true)
	_sync()


## Lost beyond the walls (decision 487): a body at the chosen cell, far
## from the store; a word and it follows the player; home at the town's
## ground, the plea met.
func _test_strayed_body() -> void:
	print("\n== someone lost beyond the walls: a body out there, a word, walked home (decision 487) ==")
	var rules := Townsfolk.rules().duplicate(true)
	rules["strays"] = {"every": 54000, "chance": 0.0, "days": 3, "far": 6, "trades": ["hauler"]}  # The test town is 15 x 10 cells.
	Townsfolk.use_rules(rules)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	World.production.set_away("rs-snag", true)
	World.production.set_away("rs-law", true)
	var card := Townsfolk.card_of(World.production, "rs-folk02")
	card[Townsfolk.STRAYED] = {"since": World.production.now()}
	World.production.set_card("rs-folk02", card)
	World.production.set_away("rs-folk02", true)
	var kin := Townsfolk.card_of(World.production, "rs-folk03")
	kin["kin"] = {"rs-folk02": "sibling"}
	World.production.set_card("rs-folk03", kin)
	World.production.set_away("rs-folk03", false)
	DayNight.set_hour(10.0)
	_sync()
	var lost := _body("rs-folk02")
	var cell: Variant = Townsfolk.stray_cell(World.production, "rs-folk02")
	_check(lost != null and lost.strayed and lost.doing == Resident.Doing.STRAYED and cell is Vector2i and lost.tile == cell,
		"a body at the cell Main chose for her, far from the store (%s)" % [cell])
	_check(cell is Vector2i and World.distance(cell, Vector2i(5, 3)) >= 6 and World.is_walkable(cell), "at least the far distance away, on walkable ground")
	_check(lost != null and lost.facts_now().any(func(f: String) -> bool: return f.begins_with("You lost your way beyond the walls")), "her facts say she is lost and would be walked home")
	var plea := Offers.of("rs-folk03", Net.player_id)
	_check(plea.any(func(o: Dictionary) -> bool: return o.get("what", {}).get("stray", "") == "rs-folk02"), "her kin asks for her to be walked home: %s" % [plea.map(func(o: Dictionary) -> String: return str(o["title"]))])
	var player := _player()
	_check(player != null, "(a player to speak to her)")
	if lost != null and player != null:
		_main._ask_resident(lost, "Jeff", "Come with me.", player)
		_check(lost.escort_of == player.player_id, "a word, and she follows that player")
		World.step()
		_check(lost.doing == Resident.Doing.ESCORT or lost.doing == Resident.Doing.STRAYED, "(her tick ran with the player far: %s)" % [lost.doing])
		_put(lost, _town_cell(Vector2i(-1, -1)))
		_sync()
	_check(World.production.worker("rs-folk02")["away"] == false and not Townsfolk.card_of(World.production, "rs-folk02").has(Townsfolk.STRAYED),
		"at the town's ground she is home: back, not away, the card clear")
	_check(str(Townsfolk.card_of(World.production, "rs-folk02")["facts"].back()["text"]).ends_with("home from beyond the walls."), "her card: who walked her home")
	var home := _body("rs-folk02")
	_check(home != null and not home.strayed and home.doing != Resident.Doing.STRAYED, "her body is one of the town's again")
	World.production.set_away("rs-folk02", true)
	World.production.set_away("rs-folk03", true)
	# 487 amended (2): a stray with no reachable far cell costs one look that day, not one a sync.
	rules["strays"]["far"] = 999  # Farther than any cell of the test town.
	Townsfolk.use_rules(rules)
	card = Townsfolk.card_of(World.production, "rs-folk02")
	card[Townsfolk.STRAYED] = {"since": World.production.now()}
	World.production.set_card("rs-folk02", card)
	_main._stray_missed.clear()
	var looks: int = _main._stray_looks
	_sync()
	_sync()
	_sync()
	var day := Townsfolk.day_of(World.steps)
	_check(_main._stray_looks == looks + 1 and _main._stray_missed.values() == [day] and _body("rs-folk02") == null,
		"487am2: no far cell reachable: one look over three syncs, the miss kept for day %d, no body (%d looks, %s)" % [day, _main._stray_looks - looks, _main._stray_missed])
	for id: Variant in _main._stray_missed:
		_main._stray_missed[id] = day - 1  # As if the miss were yesterday's.
	_sync()
	_check(_main._stray_looks == looks + 2, "487am2: the next day, looked for again (%d looks)" % [_main._stray_looks - looks])
	card = Townsfolk.card_of(World.production, "rs-folk02")
	card.erase(Townsfolk.STRAYED)
	World.production.set_card("rs-folk02", card)
	_main._stray_missed.clear()
	Townsfolk.use_rules({})
	_sync()


## Decision 837: a town short of a good points a player to the place it is
## found (residents.json "pointers"; ore to Hollowfell): a greeted
## townsperson says the line to one who does not know the place, which is
## told them (WorldNews.tell), once; not said where the town is not short;
## a town's own lines over the common one.
func _test_pointers() -> void:
	print("\n== 837: a town short of a good points a player to its place, once ==")
	var real: Dictionary = (Townsfolk.days().get("pointers", {}) as Dictionary).get("ore", {})
	_check(real.get("place") == "hills/hollowfell" and (real.get("lines", []) as Array).size() == 1
		and ((real.get("towns", {}) as Dictionary).get("wilds/store", []) as Array).size() == 3,
		"ore points to Hollowfell: Umbrage's own three lines, one for any other town")
	var player := _player()
	var record: PlayerRecord = _main._records.get(player.player_id) if player != null else null
	var needs: Array = _main.town_sheet(STORE).get("needs", [])
	_check(record != null and not needs.is_empty(), "(a player's record, and the test town short of something)")
	if record == null or needs.is_empty():
		return
	World.production.add_worker("rs-point", "Ada", ["cook"], STORE, "settled")
	(World.towns._town(STORE)["residents"] as Array).append("rs-point")  # One of the town's, as Towns seats one.
	DayNight.set_hour(10.0)
	_sync()
	var body := _body("rs-point")
	if body == null:
		for entity: GridEntity in World.townsfolk():
			if entity is Resident and (entity as Resident).town == STORE and (entity as Resident).card.is_empty():
				body = entity as Resident
				break
	_check(body != null, "(a townsperson to greet)")
	if body == null:
		(World.towns._town(STORE)["residents"] as Array).erase("rs-point")
		World.production.remove_worker("rs-point")
		return
	var told: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			told.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	var pointers: Dictionary = Townsfolk.days()["pointers"]
	var kept := pointers.duplicate(true)
	pointers.clear()
	var good := str(needs[0]["id"])
	pointers[good] = {"place": NICHE, "lines": ["Try the niche."]}
	var knew := record.known_places.has(NICHE)
	record.known_places.erase(NICHE)
	_main._ore_hint(body, player)
	_check(told == ["Try the niche."] and record.known_places.has(NICHE), "short of %s: the line said, and the place known to them (%s)" % [good, told])
	told.clear()
	_main._ore_hint(body, player)
	_check(told.is_empty(), "known now: not said again")
	record.known_places.erase(NICHE)
	pointers[good]["towns"] = {STORE: ["Our own niche."]}
	_main._ore_hint(body, player)
	_check(told == ["Our own niche."], "the town's own line over the common one (%s)" % [told])
	told.clear()
	record.known_places.erase(NICHE)
	pointers.clear()
	pointers["nothing_short"] = {"place": NICHE, "lines": ["Try the niche."]}
	_main._ore_hint(body, player)
	_check(told.is_empty() and not record.known_places.has(NICHE), "a good the town is not short of: nothing said, nothing told")
	pointers.clear()
	pointers.merge(kept)
	if knew and not record.known_places.has(NICHE):
		record.known_places.append(NICHE)
		record.known_places.sort()
	Net.message_received.disconnect(heard)
	(World.towns._town(STORE)["residents"] as Array).erase("rs-point")
	World.production.remove_worker("rs-point")
	_sync()


## The sought (decision 613, npc's side): a wanted newcomer's body at the refuge economy placed them at, held
## and watched, then freed by a word when nobody watches, led home, a resident.
func _test_sought_body() -> void:
	print("\n== the sought (613, npc's side): a body at the refuge, a watcher, a word, led home ==")
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	World.production.set_away("rs-snag", true)
	World.production.set_away("rs-law", true)
	World.towns._seek(STORE, "rs-sought", "Wat", "butcher")  # The town wants a butcher: a worker away from day one.
	var entry: Dictionary = World.towns._town(STORE)["sought"]["rs-sought"]
	entry["place"] = NICHE  # Placed (maps' refuge; here the test zone's niche), held by goblins in the hills.
	entry["where"] = "hills"
	entry["holder"] = "goblins"
	_check(World.production.worker("rs-sought").get("away", false) == true and "rs-sought" not in World.towns.residents(STORE), "(sought: a worker of the town, away, not a resident)")
	DayNight.set_hour(10.0)
	_sync()
	var found := _body("rs-sought")
	_check(found != null and found.sought == "rs-sought" and found.strayed and found.doing == Resident.Doing.STRAYED and found.has_meta("sought_waiting")
		and World.distance(found.tile, Vector2i(14, 10)) <= 1, "a body at the refuge's cell, waiting (the meta enemy-ai reads)")
	if found == null:
		return
	_check(found.facts_now().any(func(f: String) -> bool: return f.begins_with("You are held in the hills by the goblins")), "its thought: held, by whom, where, and that it will not follow while watched")
	var words: Array = _main._sought_words(STORE)
	_check(words.size() == 1 and words[0].contains("Wat the butcher was seen in the hills"), "the town's word for the officials: %s" % [words])
	# The note on their door and the town's rumour (decision 643): economy's door and story on the entry, the
	# inn's standing record and its building by hand; the note at the cell outside the inn's door with the where;
	# the rumour once a day per player; the note gone with the entry (below).
	entry["door"] = "inn"
	entry["story"] = "sought.butcher"
	World.towns._town(STORE)["buildings"]["inn"] = {"kind": "inn", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
	var inn := {"slot": "building.shed", "rect": Rect2i(13, 1, 2, 2), "facing": Vector2i(0, 1), "town": STORE.get_slice("/", 1), "use": "inn"}
	(_main._world_map.areas[TOWN]["buildings"] as Array).append(inn)
	var notes: Array = _main._sought_notes(TOWN)
	var front := Level.front_cell(inn["rect"], inn["facing"])
	_check(notes.size() == 1 and notes[0]["tile"] == [front.x, front.y] and str(notes[0]["text"]).contains("hills"), "a note at the cell outside the inn's door, saying where (%s)" % [notes])
	var rumour: String = _main._rumour_for(STORE, "p1", 3)
	_check(rumour.contains("Wat the butcher") and rumour.contains("hills") and _main._rumour_for(STORE, "p1", 3).is_empty() and not _main._rumour_for(STORE, "p2", 3).is_empty(),
		"the rumour names them and the where, once a day per player (%s)" % rumour)
	# The first rescue's rumour (613 amended (3), npc's side): a story's own line says where by the refuge's map
	# name (Towns.sought_where); held at a camp, the camp's words; the default line above keeps the where-words.
	var kept_entry := entry.duplicate(true)
	Offers.note_words("")  # Loaded, so the test's own stories go in beside the shipped ones (none ships one since 11-13).
	Offers._note_words["sought.rs_story"] = {"rumour": "%s, a %s, is out %s."}
	Offers._note_words["sought.rs_story.camp"] = {"rumour": "%s, a %s, is %s."}
	entry.merge({"story": "sought.rs_story", "place": "rs_farmstead", "named": "the old farmstead", "where": "wilds", "holder": ""}, true)
	var farm: String = _main._rumour_for(STORE, "p4", 4)
	entry.merge({"story": "sought.rs_story.camp", "place": "camp", "named": "", "where": "camp"}, true)
	var camp: String = _main._rumour_for(STORE, "p5", 4)
	entry.clear()
	entry.merge(kept_entry)
	Offers._note_words.erase("sought.rs_story")
	Offers._note_words.erase("sought.rs_story.camp")
	_check(farm == "Wat, a butcher, is out %s." % Towns.sought_where({"place": "rs_farmstead", "named": "the old farmstead", "where": "wilds"})
		and farm.contains("at the old farmstead") and camp == "Wat, a butcher, is held at a camp.",
		"a story's own rumour: the refuge by its map name, or held at a camp (%s / %s)" % [farm, camp])
	_check(not Offers._note_words.has("sought.farmer") and not Offers._note_words.has("sought.farmer.camp"), "no farmer's rumour ships (withdrawn, 11-13)")
	# A world-map building's doors are edge keys already (economy's soak: a kind building's door read as a level
	# entry's [x, y, side] raised a SCRIPT ERROR every tick): the note at the cell across its door edge.
	# A kind building (one with a size of doors), so Level.kind_doors would read it.
	var kind_name := ""
	for each: String in Level.kinds():
		if not Level.kind_size({"kind": each}).is_empty() and kind_name.is_empty():
			kind_name = each
	var door_out := Vector2i(12, 2)
	inn["kind"] = kind_name
	inn["doors"] = [Terrain.edge_key(Vector2i(13, 2), door_out - Vector2i(13, 2))]
	var by_door: Array = _main._sought_notes(TOWN)
	_check(not kind_name.is_empty() and by_door.size() == 1 and by_door[0]["tile"] == [door_out.x, door_out.y],
		"a kind building's door as the world map holds it (%s): the note across its edge (%s)" % [kind_name, by_door])
	inn.erase("doors")
	inn.erase("kind")
	World.towns._town(STORE)["buildings"]["inn"]["state"] = Towns.PLANNED
	_check(_main._sought_notes(TOWN).is_empty(), "the inn not standing: no door, no note")
	World.towns._town(STORE)["buildings"]["inn"]["state"] = Towns.STANDING
	var player := _player()
	_check(player != null, "(a player to speak to them)")
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "SoughtWatcher%d" % World.tick, "tile": _main._nearest_free(found.tile + Vector2i(2, 0))}) as Monster
	_check(imp != null and found.watched(), "a goblin two cells off has them in sight")
	_main._ask_resident(found, "Jeff", "Come with me.", player)
	_check(found.escort_of.is_empty() and found.has_meta("sought_waiting") and str(World.towns.sought_entry("rs-sought").get("freed_by", "")).is_empty(),
		"held and watched: a word frees nobody")
	# 613 amended (7): a click is a word to the found; watched, it frees nobody and the refusal stands.
	var player_was := player.tile
	_put(player, _main._nearest_free(found.tile + Vector2i(-1, 0)))
	_main._greet_at.erase(found.worker_id + "|" + player.player_id)
	_main._greeted(player, found)
	_check(found.escort_of.is_empty() and str(World.towns.sought_entry("rs-sought").get("freed_by", "")).is_empty(),
		"held and watched: a click frees nobody either")
	if imp != null:
		World.despawn(imp)
	_check(not found.watched(), "the watcher gone")
	var asked_of := func() -> bool: return _main._resident_asks.any(func(each: Dictionary) -> bool: return int(each["body"]) == found.get_instance_id())
	var logged: int = _main.party_log.size()
	_main._greet_at.erase(found.worker_id + "|" + player.player_id)
	_main._greeted(player, found)
	var on_click: Array[String] = _main.party_log.last(_main.party_log.size() - logged)
	_check(found.escort_of == player.player_id and str(World.towns.sought_entry("rs-sought").get("freed_by", "")) == player.player_id
		and on_click.filter(func(s: String) -> bool: return s.contains("Lead on.")).size() == 1 and not on_click.any(func(s: String) -> bool: return s.contains("Not now"))
		and not asked_of.call(), "nobody watching, a click frees them as a word: their freed line once, no refusal, no mind's reply (%s)" % [on_click])
	found.escort_of = ""
	found.escort_name = ""
	World.towns._town(STORE)["sought"]["rs-sought"]["freed_by"] = ""
	_main._ask_resident(found, "Jeff", "Come with me.", player)
	_check(not asked_of.call(), "the word that frees them: no mind's reply after their freed line")
	_check(found.escort_of == player.player_id and not found.has_meta("sought_waiting") and str(World.towns.sought_entry("rs-sought").get("freed_by", "")) == player.player_id,
		"nobody watching: freed by the word, following, economy's entry led")
	_check(found.facts_now().any(func(f: String) -> bool: return f.begins_with("Jeff found you in the hills and is leading you to")), "its thought: led home")
	var led_said: Array[String] = []
	var trade_was := found.trade
	Offers.sought_words("")  # Loaded, so the test's own trade lines go in beside the shipped ones.
	Offers._sought_words["rs_hand"] = {"led": ["Test led one.", "Test led two."]}
	for trade: String in ["rs_hand", "rs_hand", "rs_hand", trade_was]:
		found.trade = trade
		_main._greet_at.erase(found.worker_id + "|" + player.player_id)
		var before: int = _main.party_log.size()
		_main._greeted(player, found)
		led_said.append(" ".join(_main.party_log.last(_main.party_log.size() - before)))
	found.trade = trade_was
	found.remove_meta("led_said")
	Offers._sought_words.erase("rs_hand")
	_check(led_said[0].contains("Test led one.") and led_said[1].contains("Test led two.") and led_said[2].contains("Test led one.")
		and (led_said[3].contains("Lead on, then.") or led_said[3].contains("Right behind you.")),
		"led, a click: a trade's own led lines in turn, a trade without them the stock word (%s)" % [led_said])
	_check(Offers.sought_words("farmer") == Offers.sought_words(""), "no farmer's lines ship (withdrawn with Jeff's 11-13: the town's farmer is never sought)")
	_put(player, player_was)
	_sync()
	_check(_body("rs-sought") == found and found.escort_of == player.player_id, "the sync keeps the led body beside its leader")
	_put(found, _town_cell(Vector2i(-1, -1)))
	_sync()
	_check(World.towns.sought_entry("rs-sought").is_empty() and "rs-sought" in World.towns.residents(STORE) and World.production.worker("rs-sought").get("away", true) == false,
		"at the town's ground: home, a resident of the town, the entry gone")
	_check(_main._sought_notes(TOWN).is_empty() and _main._rumour_for(STORE, "p3", 3).is_empty(), "home: the note comes down and the rumour stops (decision 643)")
	(_main._world_map.areas[TOWN]["buildings"] as Array).erase(inn)
	World.towns._town(STORE)["buildings"].erase("inn")
	var home := _body("rs-sought")
	_check(home != null and home.sought.is_empty() and not home.strayed and home.escort_of.is_empty(), "the body is one of the town's")
	_check(str(Townsfolk.card_of(World.production, "rs-sought").get("facts", [{}]).back().get("text", "")).contains(" brought you to "), "the card: who brought them")
	World.production.set_away("rs-sought", true)
	_sync()


## 613 amended (9): one of the town's own, led home after leaving, says the
## sought words' "back" (voice's), never a newcomer's "arrival"; a trade with
## no words of its own has the default's.
func _test_home_line() -> void:
	print("\n== the homecoming line (613 amended (9)) ==")
	var back := str(Offers.sought_words("no_such_trade").get("back", ""))
	_check(back == "Home, then. Thank you for coming out after me." and Main.home_line("no_such_trade", true) == back,
		"one who left, led home, says the back line (%s)" % Main.home_line("no_such_trade", true))
	_check(Main.home_line("no_such_trade", false) == "I am the no such trade you sent for." and Main.home_line("smith", true) == str(Offers.sought_words("smith").get("back", "")),
		"a newcomer says the arrival, the trade's word in it; a trade's own back over the default's (%s)" % Main.home_line("no_such_trade", false))
	# Spoken at a homecoming: one of the town's own who had left, found at the refuge, led onto the town's ground.
	var player := _player()
	World.towns._seek(STORE, "rs-back", "Hob", "butcher")
	var entry: Dictionary = World.towns._town(STORE)["sought"]["rs-back"]
	entry.merge({"place": NICHE, "where": "hills", "holder": "", "wandered": true}, true)
	_sync()
	var found := _body("rs-back")
	_check(player != null and found != null, "(a player, and one of the town's own who left, at the refuge)")
	if player == null or found == null:
		return
	found.escort_of = player.player_id
	found.escort_name = "Tester"
	var before: int = _main.party_log.size()
	_main._sought_home(found)
	var said := " ".join(_main.party_log.last(_main.party_log.size() - before))
	_check(said.contains(Main.home_line("butcher", true)) and not said.contains(Main.home_line("butcher", false)),
		"led home: the back line spoken, not the arrival (%s)" % said)
	_check(str(Townsfolk.card_of(World.production, "rs-back").get("facts", [{}]).back().get("text", "")).contains(" found you and brought you home to "),
		"the card: found and brought home")
	World.production.set_away("rs-back", true)
	_sync()


## 975: the beggar. Off, nobody begs; on, a hungry resident (never a keeper) begs, at most beggars.most, the
## longest hungry first; their free stints at the store's front, their work as it was; their greet word the
## ask; the row only with a meal's food carried (raw fish is not), naming the cheapest; on yes one unit eaten,
## the meal "given", the regard up, the day on their card by player id, and no row or begging after.
func _test_beggar() -> void:
	print("\n== the beggar (975) ==")
	var rules: Dictionary = Townsfolk.days()["beggars"]
	var was_on := bool(rules.get("on", false))
	var was_most := int(rules.get("most", 2))
	_check(not was_on, "beggars ship off (975)")
	var fed_before := {}
	var away_before := {}  # Earlier cases park the town's folk away; here they are home, and parked again after.
	var plain: Array[String] = []
	var keeper := ""
	for who: String in World.towns.residents(STORE):
		var worker := World.production.worker(who)
		var trades: Array = worker.get("trades", [])
		fed_before[who] = [str(worker.get("fed", "")), int(worker.get("hungry_since", 0))]
		away_before[who] = bool(worker.get("away", false))
		if trades.is_empty() or Townsfolk.settled().has(who) or who.begins_with(Townsfolk.COMPANION):
			continue
		if str(trades[0]) in Main.BEG_KEEPS:
			keeper = who
		elif not Townsfolk.is_sick(World.production, who):
			plain.append(who)
	plain.sort_custom(func(a: String, b: String) -> bool: return [int(away_before[a]), a] < [int(away_before[b]), b])  # Those at home first.
	for who: String in plain.slice(0, 2) + ([keeper] if not keeper.is_empty() else []):
		World.production.set_away(who, false)  # Two and the keeper home: the town under its cap of bodies.
	_sync()
	_check(plain.size() >= 2, "(two of the test town's folk who may beg: %s)" % [plain])
	if plain.size() < 2:
		return
	var first := plain[0]
	var second := plain[1]
	World.production.note_meal(first, "hungry")
	World.production.note_meal(second, "hungry")
	World.production._workers[first]["hungry_since"] = 5
	World.production._workers[second]["hungry_since"] = 9
	if not keeper.is_empty():
		World.production.note_meal(keeper, "hungry")
	_check(_main.beggars(STORE).is_empty(), "off: nobody begs, however hungry")
	rules["on"] = true
	rules["most"] = 1
	var one: Array = _main.beggars(STORE)
	_check(one.size() == 1 and str(one[0]) == first, "on, at most one: the longest hungry (%s)" % [one])
	rules["most"] = 5
	var begging: Array[String] = _main.beggars(STORE)
	_check(first in begging and second in begging and (keeper.is_empty() or not keeper in begging), "a keeper keeps their post (%s; %s)" % [begging, keeper])
	rules["most"] = 1
	_sync()
	var body := _body(first)
	var front: Vector2i = _main._beg_fronts.get(STORE, Vector2i(-1, -1))
	_check(body != null and body.places.get("square") == Rect2i(front - Vector2i(1, 1), Vector2i(3, 3)) and body.places.get("well") == body.places.get("square")
		and body.places.get("work") != body.places.get("square"), "their free stints at the store's front, their work as it was (%s)" % [body.places if body != null else {}])
	var player := _player()
	_check(player != null and body != null, "(a player and the beggar's body)")
	if player == null or body == null:
		rules["on"] = was_on
		rules["most"] = was_most
		for who: String in away_before:
			World.production.set_away(who, away_before[who])
		return
	var pid := player.player_id
	var feed_rows := func() -> Array: return Offers.of(first, pid).filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.FEED)
	_check((feed_rows.call() as Array).is_empty(), "no food carried: no row")
	var give := func(id: String) -> int:
		var made := World.items.mint(id, "stocked", "test", World.zone.name, player.tile)
		var slot := World.room_for(player, made)
		if slot >= 0:
			World.put_item(player, player, slot, made)
		return made
	var raw: int = give.call("fish")
	_check((feed_rows.call() as Array).is_empty(), "raw fish is no meal: no row")
	var roast: int = give.call("roast")
	var berries: int = give.call("berries")
	var rows: Array = feed_rows.call()
	var name := str(World.production.worker(first).get("name", first))
	_check(rows.size() == 1 and str(rows[0]["title"]) == "Give %s some food" % name and int(rows[0]["what"]["uid"]) == (berries if int(Items.def("berries").get("value", 0)) <= int(Items.def("roast").get("value", 0)) else roast)
		and str(rows[0]["words"]).ends_with(", from your pack."), "one row, their name, the cheapest food named before it leaves (%s)" % [rows])
	if rows.size() != 1:
		rules["on"] = was_on
		rules["most"] = was_most
		return
	var uid := int(rows[0]["what"]["uid"])
	var score := Standing.score(Townsfolk.card_of(World.production, first), pid)
	var result := Offers.accept(first, pid, "Tester", str(rows[0]["id"]), 0)
	_check(int(result.get("feed", 0)) == uid, "the yes names that food (%s)" % [result])
	_main._offer_done(player, body, first, result)
	var card := Townsfolk.card_of(World.production, first)
	_check(not player.slot_items.has(uid) and not uid in World.slot_uids(player) and World.items.id_of(uid).is_empty(), "that one unit eaten, out of the pack and the book")
	_check(str(World.production.worker(first).get("fed", "")) == "given" and int(World.production.worker(first).get("hungry_since", -1)) == 0, "the meal counted given")
	_check(Standing.score(card, pid) > score and card.get("fed_by", {}).has(pid), "their regard up, the day kept by player id (%s -> %s)" % [score, Standing.score(card, pid)])
	_check((feed_rows.call() as Array).is_empty() and not first in _main.beggars(STORE) and second in _main.beggars(STORE), "fed: no row, no begging; the next hungry begs in their place")
	# Off, the package is unmentioned (the coordinator, 11-17): hungry and carrying food, no front, no ask, no row, no call.
	World.production.note_meal(first, "hungry")
	rules["on"] = false
	_sync()
	_main._beggar_calls(Townsfolk.rules().get("hail", {}))
	_check(not _main._beg_fronts.has(STORE) and (_main._beg_ids.get(STORE, []) as Array).is_empty() and (feed_rows.call() as Array).is_empty()
		and _body(first) != null and _body(first).places.get("square") != Rect2i(front - Vector2i(1, 1), Vector2i(3, 3)) and not _main._bark_at.has(pid),
		"off: one hungry, a player carrying food, and still no front, no row, no call")
	for uid_left: int in [raw, roast, berries]:
		if uid_left != uid:
			World.consume(player, uid_left, "test")
	rules["on"] = was_on
	rules["most"] = was_most
	for who: String in fed_before:
		World.production._workers[who]["fed"] = fed_before[who][0]
		World.production._workers[who]["hungry_since"] = fed_before[who][1]
		World.production.set_away(who, away_before[who])
	_sync()


## 613 amended (8): the town's own farmer is never sought (Jeff 11-13). A world saved with word out
## for him (the first rescue, 613 amended (3)) has his body waiting at the refuge, his door note and the
## town's rumour of him; at the town's next turn he walks in, and with the entry go the body, the note
## and the rumour: nothing left of him out there.
func _test_farmer_walks_in() -> void:
	print("\n== an old save's sought farmer walks in (613 amended (8)): no body, note or rumour left ==")
	var id := "rs-old-farmer"
	World.towns._seek(STORE, id, "Edda", "farmer")
	var entry: Dictionary = World.towns._town(STORE)["sought"][id]
	entry.merge({"place": NICHE, "where": "wilds", "holder": "", "story": "sought.farmer", "door": "inn", "named": "the old farmstead"}, true)
	DayNight.set_hour(10.0)
	_sync()
	var before := _body(id)
	_check(before != null and before.sought == id, "(saved mid-seek: his body waits at the refuge)")
	World.towns._sought_turn(STORE)
	_sync()
	var after := _body(id)
	_check(World.towns.sought_entry(id).is_empty() and id in World.towns.residents(STORE) and not bool(World.production.worker(id).get("away", true)),
		"the town's next turn: he walks in, a resident, no word out (%s)" % [World.towns.sought(STORE)])
	_check(after == null or after.sought.is_empty(), "no sought body of him left (%s)" % [after.sought if after != null else "none"])
	_check(_main._sought_here().all(func(spec: Dictionary) -> bool: return str(spec.get("sought", "")) != id)
		and _main._sought_notes(TOWN).all(func(note: Dictionary) -> bool: return not str(note.get("text", "")).contains("Edda"))
		and not _main._rumour_for(STORE, "rs-walk-p", 9).contains("Edda"), "no refuge spec, door note or rumour of him")
	World.towns.died(STORE, id, "a test ends")
	_sync()


## The sought's band (613, enemy-ai's side): stood about the place once for
## a placing, topped up when placed again and never doubled; it leaves the
## waiting one alone; the one led home is beaten down, not killed, gets up
## at a word, and bleeding out unroused is lost on the way.
## 613 amended (7): the seeking town's cry to a player in its square, said straight by the nearest townsperson,
## name then where; once a player each CRY_SECONDS, another line next time; none once freed; none for a story
## without a cry; and with crop.sought_first off (as shipped) no first-rescue entry, so nothing is ever cried.
func _test_sought_cry() -> void:
	print("\n== the seeking town's cry (613 amended (7)): unprompted in the square, name and where, on a cool-down ==")
	var player := _player()
	_check(player != null, "(a player to hear it)")
	if player == null:
		return
	Offers.note_words("")  # Loaded, so the test's own story goes in beside the shipped ones.
	var shipped: Array = []
	for story: Variant in Offers._note_words:
		var words: Variant = Offers._note_words[story]
		if words is Dictionary and ((words as Dictionary).has("cry") or (words as Dictionary).has("way")):
			shipped.append(story)
	_check(shipped.is_empty() and _main._cry_for(STORE, "p-cry0").is_empty(), "no story ships a cry or a way yet (package further hands): no cry (%s)" % [shipped])
	var way_id := ""
	for entry: Variant in Lore.entries().values():
		if way_id.is_empty() and entry is Dictionary and str((entry as Dictionary).get("status", "")) == "agreed":
			for fact: Variant in (entry as Dictionary).get("facts", []):
				if way_id.is_empty() and fact is Dictionary and str((fact as Dictionary).get("status", "")) == "agreed" and not str((fact as Dictionary).get("text", "")).is_empty():
					way_id = str((fact as Dictionary).get("id", ""))
	Offers._note_words["sought.rs_cry"] = {"rumour": "%s, a %s, is out %s.", "way": way_id,
		"cry": ["Test cry one: %s, %s.", "Test cry two: %s, %s.", "Test cry three: %s, %s.", "Test cry four: %s, %s."]}
	var hour_was := DayNight.hour(DayNight.now())
	DayNight.set_hour(10.0)
	World.production.set_away("rs-folk04", false)  # The strayed test leaves the town away: one of its folk back for this.
	_sync()
	var crier := _body("rs-folk04")
	_check(crier != null and crier.places.get("square") is Rect2i, "(a townsperson of the town)")
	if crier == null or not crier.places.get("square") is Rect2i:
		World.production.set_away("rs-folk04", true)
		DayNight.set_hour(hour_was)
		_sync()
		return
	var crier_was := crier.tile
	var doing_was := crier.doing
	crier.doing = Resident.Doing.SQUARE
	crier.activity = ""
	_check(_main._hail_able(crier), "(the crier about in the square by day)")
	var square: Rect2i = crier.places["square"]
	World._relocate(crier, _main._nearest_free(square.get_center()))
	var sought: Dictionary = World.towns._town(STORE).get_or_add("sought", {})
	sought["rs-cry"] = {"id": "rs-cry", "name": "Ada", "trade": "farmer", "town": STORE, "place": "rs_farmstead", "named": "the old farmstead", "where": "wilds",
		"holder": "", "secret": false, "freed_by": "", "story": "sought.rs_cry", "since": 0}
	var player_was := player.tile
	var hurt_was := player.hurt_tick
	player.hurt_tick = -100000
	_put(player, _main._nearest_free(crier.tile + Vector2i(1, 0)))
	var rules: Dictionary = Townsfolk.rules().get("hail", {})
	var lines: Array = Offers.note_words("sought.rs_cry").get("cry", [])
	var heard := func() -> String:
		var before: int = _main.party_log.size()
		_main._sought_cries(rules)
		return " ".join(_main.party_log.last(_main.party_log.size() - before))
	_main._cry_at.erase(player.player_id)
	_main._hail_at.erase(player.player_id)
	var first: String = heard.call()
	var where := Towns.sought_where(sought["rs-cry"])
	_check(lines.size() == 4 and lines.any(func(l: Variant) -> bool: return first.contains(str(l) % ["Ada", where])) and first.contains("at the old farmstead"),
		"in the square, unprompted: the nearest townsperson cries the sought one's name and where (%s)" % first)
	_check(str(heard.call()).is_empty(), "again at once: nothing (the cool-down, and the cry counts as their hail)")
	# The way: lore's fact by the story's id, never its words pinned; none while lore has no such fact.
	var way_text := Main.lore_fact_text(way_id)
	_check(not way_text.is_empty() and _main._sought_way(STORE) == way_text and Main.lore_fact_text("no.such_fact").is_empty(),
		"the rumour's way: lore's fact by the story's id, none for a fact lore has not got (%s)" % [way_id])
	Offers._note_words["sought.rs_cry"].erase("way")
	_check(_main._sought_way(STORE).is_empty(), "a story naming no way: none said")
	_main._rumour_said["%s|%s" % [STORE, player.player_id]] = true
	_main._cry_at.erase(player.player_id)
	_main._hail_at.erase(player.player_id)
	heard.call()
	_check(not _main._rumour_said.has("%s|%s" % [STORE, player.player_id]), "a cry heard: the next click tells the rumour and the way again")
	var seen := [str(_main._cry_last.get(player.player_id, ""))]
	var twice := false
	for i in 6:
		_main._cry_at[player.player_id] = Time.get_ticks_msec() - int(Main.CRY_SECONDS * 1000.0) - 1
		_main._hail_at.erase(player.player_id)
		var said: String = heard.call()
		var line := str(_main._cry_last.get(player.player_id, ""))
		twice = twice or said.is_empty() or line == seen.back()
		seen.append(line)
	_check(not twice, "ten minutes on, a line again, never the same twice running (%s)" % [seen])
	sought["rs-cry"]["freed_by"] = "someone"
	_main._cry_at.erase(player.player_id)
	_main._hail_at.erase(player.player_id)
	_check(str(heard.call()).is_empty(), "once someone has freed her: no cry")
	sought["rs-cry"]["freed_by"] = ""
	sought["rs-cry"]["story"] = "sought.butcher"
	_check(str(heard.call()).is_empty(), "a story without a cry: none")
	sought.erase("rs-cry")
	Offers._note_words.erase("sought.rs_cry")
	_main._cry_at.erase(player.player_id)
	_main._cry_last.erase(player.player_id)
	_main._hail_at.erase(player.player_id)
	player.hurt_tick = hurt_was
	_put(player, player_was)
	World._relocate(crier, crier_was)
	crier.doing = doing_was
	World.production.set_away("rs-folk04", true)
	DayNight.set_hour(hour_was)
	_sync()


func _test_sought_band() -> void:
	print("
== the sought's band (613, enemy-ai's side): stood once, topped up, the waiting left alone, the led downed ==")
	var row := [{"kind": "imp", "count": 3}, {"kind": "brute", "count": 1}]
	var amended := {"trades": {"smith": {"place": "dwarven_forge", "where": "castle_dungeon", "holder": "goblins", "band": row,
		"alt": {"place": "camp", "where": "camp", "holder": ""}}}}
	_check(_main.band_of(amended, {"trade": "smith", "where": "castle_dungeon"}) == row and _main.band_of(amended, {"trade": "smith", "where": "camp"}).is_empty()
		and _main.band_of(amended, {"trade": "butcher", "where": "hills"}).is_empty(), "band_of: the trade's row at its where, none at its alt's camp or for a trade without a row")
	var first := {"guards": {"castle_dungeon": {"faction": "goblins", "band": row}}}
	_check(_main.band_of(first, {"trade": "smith", "where": "castle_dungeon"}) == row and _main.band_of(first, {"trade": "smith", "where": "hills"}).is_empty(),
		"band_of: sought.guards[where] as first landed")
	var rules_was: Variant = World.towns.rules.get("sought")
	World.towns.rules["sought"] = first
	World.towns._seek(STORE, "rs-band", "Hob", "smith")
	var entry: Dictionary = World.towns._town(STORE)["sought"]["rs-band"]
	entry["place"] = NICHE
	entry["where"] = "castle_dungeon"
	entry["holder"] = "goblins"
	var at: Vector2i = World.holdings.place(NICHE)["cell"]
	_main._sync_bands()
	var band := _band("rs-band")
	_check(band.size() == 4 and band.filter(func(m: Monster) -> bool: return World.kind_of(m) == "imp").size() == 3
		and band.filter(func(m: Monster) -> bool: return World.kind_of(m) == "brute").size() == 1, "the band stood: 3 imps and a brute (%d)" % band.size())
	var placed := true
	for m in band:
		placed = placed and m.keeps_room and m.idle == Monster.Idle.GUARD and m.home == m.tile 			and World.distance(m.tile, at) > 1 and World.distance(m.tile, at) <= 1 + _main.BAND_REACH
	_check(placed, "each guards its cell, keeps the room, off the place's cell and beside it, within reach")
	_main._sync_bands()
	_check(_band("rs-band").size() == 4, "synced again: never doubled")
	World.despawn(band[0])
	_main._sync_bands()
	_check(_band("rs-band").size() == 3, "one killed stays dead while the placing holds")
	_main._sought_bands["rs-band"] = {"place": NICHE}  # A save's entry without "stood": no crash, stood again (topped up).
	_main._sync_bands()
	_check(bool(_main._sought_bands["rs-band"].get("stood", false)) and _band("rs-band").size() == 4, "a saved band without \"stood\": stood again, topped up, no crash")
	_main._sought_bands["rs-band"] = "odd"
	_main._sync_bands()
	_check(_main._sought_bands["rs-band"] is Dictionary and _band("rs-band").size() == 4, "an odd saved entry: replaced, never doubled")
	World.despawn(_band("rs-band")[0])
	World.towns.sought_lost("rs-band")
	_main._sync_bands()
	_check(not _main._sought_bands.has("rs-band"), "lost: the placing forgotten")
	entry = World.towns._town(STORE)["sought"]["rs-band"]
	entry["place"] = NICHE
	entry["where"] = "castle_dungeon"
	entry["holder"] = "goblins"
	_main._sync_bands()
	_check(_band("rs-band").size() == 4, "placed again: topped up to its count, not a second band")
	var player := _player()
	DayNight.set_hour(10.0)
	_sync()
	var smith := _body("rs-band")
	_check(smith != null and smith.has_meta("sought_waiting") and Monster.waiting(smith), "(the smith's body at the place, waiting)")
	if smith == null or player == null:
		_end_band(rules_was)
		return
	_check(_band("rs-band").all(func(m: Monster) -> bool: return not m.threatens(smith) and not m._may_fight(smith)), "the band leaves the waiting one alone")
	for guard in _band("rs-band"):
		World.despawn(guard)
	_main._ask_resident(smith, "Jeff", "Come with me.", player)
	_check(smith.escort_of == player.player_id and not Monster.waiting(smith), "(nobody watching: freed and led)")
	World.damage(smith, smith.hp, null)
	_check(is_instance_valid(smith) and smith.spawned and World.is_downed(smith) and smith.hp == 1, "the led one beaten down: downed, not killed")
	_main._ask_resident(smith, "Jeff", "Up, quick.", player)
	_check(not World.is_downed(smith) and smith.hp >= 1, "a word and they get up")
	World.damage(smith, smith.hp, null)
	smith.downed_until = World.tick + 1
	World.step()
	World.step()
	_check(not is_instance_valid(smith) or not smith.spawned, "(unroused, the time runs out: they bleed out)")
	_check(str(World.towns.sought_entry("rs-band").get("place", "x")).is_empty() and str(World.towns.sought_entry("rs-band").get("freed_by", "x")).is_empty(),
		"bled out on the way: lost, sought again later")
	_end_band(rules_was)


## The zone's living guards of sought [param id]'s band.
func _band(id: String) -> Array[Monster]:
	var out: Array[Monster] = []
	for entity in World.monsters():
		if entity.spawned and entity.hp > 0 and str(entity.spawn_spec.get("props", {}).get("sought", "")) == id:
			out.append(entity as Monster)
	return out


func _end_band(rules_was: Variant) -> void:
	for guard in _band("rs-band"):
		World.despawn(guard)
	World.towns._town(STORE)["sought"].erase("rs-band")
	World.production.remove_worker("rs-band")
	_main._sought_bands.erase("rs-band")
	if rules_was == null:
		World.towns.rules.erase("sought")
	else:
		World.towns.rules["sought"] = rules_was
	_sync()


## A room reset (573 amended (3)): the draugr's rests over every zone are
## kept (World.reset clears them; Main._start_level puts them back), so he
## and his dead rest on when his room is put back from the level's table.
func _test_reset_keeps_rests() -> void:
	print("
== a room reset keeps the draugr's rests and his remains (573 amended (3), (4)) ==")
	World.dead_rest["rs_lair"] = {"until": World.steps + 500, "side": "dead", "pile": [4, 2], "pile_facing": [1, 0]}
	World.dead_rest[TOWN] = {"until": World.steps + 300, "side": "dead"}
	_main._start_level()
	_check(World.dead_rest.get("rs_lair", {}).get("until") == World.steps + 500 and World.dead_rest.get(TOWN, {}).get("until") == World.steps + 300,
		"after the reset both rests stand, this room's and another's (%s)" % [World.dead_rest])
	_check(World.dead_rest.get("rs_lair", {}).get("pile") == [4, 2] and World.dead_rest["rs_lair"].get("pile_facing") == [1, 0],
		"and his remains with his rest, so the reset lays them again")
	World.dead_rest.clear()


## The scholar keeps the chronicle and the lawspeaker says so (decision 491).
func _test_what_is_true() -> void:
	print("\n== what is true: the scholar's chronicle in the lawspeaker's and the scholar's facts (decision 491) ==")
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	World.production.set_away("rs-snag", true)
	World.production.set_away("rs-folk05", false)
	World.production._workers["rs-folk05"]["type"] = "scholar"
	World.production.set_away("rs-law", false)
	DayNight.set_hour(10.0)
	_sync()
	var law := _body("rs-law")
	var scholar := _body("rs-folk05")
	_check(law != null and law.facts_now().any(func(f: String) -> bool: return f.begins_with("Folk5, the town's scholar, keeps the chronicle")), "the lawspeaker names the scholar as the keeper of what is true")
	_check(scholar != null and scholar.facts_now().any(func(f: String) -> bool: return f.begins_with("You keep the town's chronicle")), "the scholar knows what they keep")
	World.production._workers["rs-folk05"]["type"] = ""
	World.production.set_away("rs-folk05", true)
	World.production.set_away("rs-law", true)
	_sync()


## The voice rule held by code (336 amended, the words soak): at most two
## sentences, never the resident's own name first.
func _test_two_sentences() -> void:
	print("\n== the voice rule by code: two sentences, no name first ==")
	_check(Resident.two_sentences("Bea says: \"I'm Bea. Hauler. You?\"", "Bea") == "I'm Bea. Hauler.", "a 'Bea says:' lead and a third sentence are cut")
	_check(Resident.two_sentences("Yes. And so do rabbits. And so do most things when they're spooked.") == "Yes. And so do rabbits.", "three sentences become two")
	_check(Resident.two_sentences("I need a blade, and a shield, and more bandage.") == "I need a blade, and a shield, and more bandage.", "one sentence stands")
	_check(Resident.two_sentences("Mags: The fog is thick.", "Mags") == "The fog is thick.", "a bare name lead is cut")
	_check(Resident.two_sentences("Bandages: we have none.", "Mags") == "Bandages: we have none.", "another word before a colon stands when the name is known")


## Sick (decision 501): the body keeps to its bed; the medicine man's visit
## treats them; a remedy in hand treats them at once.
func _test_sick_body() -> void:
	print("\n== sick: in bed all day; the medicine man's visit; a remedy in hand (decision 501) ==")
	var rules := Townsfolk.rules().duplicate(true)
	rules["sick"] = {"chance": 0.0, "winter": 1, "hungry": 1, "old": 1, "days": 5, "death_old": 0.0, "visit_hours": 2, "kinds": ["a fever"]}
	Townsfolk.use_rules(rules)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	for id: String in ["rs-bram", "rs-snag", "rs-law", "rs-folk02", "rs-folk03", "rs-folk05"]:
		World.production.set_away(id, true)
	var hut: String = _main._healers_hut_of(STORE)
	if not hut.is_empty():
		World.production.set_away("medicine_man:" + hut, false)  # Back from 404's test.
	World.production.set_away("rs-folk06", false)
	Townsfolk._set_sickness(World.production, "rs-folk06", {"since": Townsfolk.day_of(World.steps), "kind": "a fever", "treated": -1, "cured_by": ""})
	DayNight.set_hour(11.0)
	_sync()
	var sick := _body("rs-folk06")
	_check(sick != null and sick.doing == Resident.Doing.BED and (sick.places.get("home", Rect2i()) as Rect2i).grow(1).has_point(sick.tile), "at eleven, when the well would call, the sick one is in bed at home (%s)" % [sick.doing if sick != null else -1])
	_check(sick != null and sick.facts_now().any(func(f: String) -> bool: return f.begins_with("You are sick with a fever")), "their facts say so")
	_check(sick != null and sick.ailing == "a fever", "the body says what they lie abed with, for the client's hint (501 amended): %s" % [sick.ailing if sick != null else "-"])
	var well := _body("medicine_man:" + hut) if not hut.is_empty() else null
	_check(well == null or well.ailing == "", "a well body names nothing")
	var player := _player()
	var healer := str(Offers._call(Offers.ctx, "healer_of", [STORE]))
	_check(not healer.is_empty() and healer != "<null>", "(the test town's hut has its medicine man: %s)" % healer)
	if sick != null and player != null and not healer.is_empty() and healer != "<null>":
		_check(_main._send_healer(healer, "rs-folk06", player.player_id), "a word sends the medicine man to the bedside")
		_check(not _main._send_healer(healer, "rs-folk06", player.player_id), "(not twice while he is on a visit)")
		World.steps += 2 * int(DayNight.day_steps / 24) + 1
		_main._visits_due()
		_check(int(Townsfolk.sickness_of(World.production, "rs-folk06").get("treated", -1)) >= 0 and str(Townsfolk.sickness_of(World.production, "rs-folk06").get("cured_by", "")) == str(World.production.worker(healer).get("name", "")),
			"two hours later the visit has treated them, by his name")
	# A remedy in hand treats at once.
	World.production.set_away("rs-folk07", false)
	Townsfolk._set_sickness(World.production, "rs-folk07", {"since": Townsfolk.day_of(World.steps), "kind": "a cough", "treated": -1, "cured_by": ""})
	_sync()
	var other := _body("rs-folk07")
	if other != null and player != null and not Items.def("remedy").is_empty():
		other.slots = ["remedy"]
		other.slot_items = PackedInt32Array([0])
		World.set_slots(other, ["remedy"], [])
		var dose := World.slot_uid(other, 0)
		_put(player, _main._nearest_free(other.tile + Vector2i(1, 0)))  # In reach, as a hand is.
		_main._on_handed(player, other, "remedy", dose)
		_check(int(Townsfolk.sickness_of(World.production, "rs-folk07").get("treated", -1)) >= 0, "a remedy put in their hands: the sickness breaks that night")
		_check(other.slots[0] == "" and World.items.id_of(dose) == "remedy", "and the dose is used up (slots %s, dose %d, player at %s, they at %s)" % [other.slots, dose, player.tile, other.tile])
	else:
		_check(true, "(items' remedy is not here yet: the remedy case is skipped)")
	# Walked to the healer: a word, at heel onto the hut's ground, and the kin's plea is met by that player's name.
	if player != null and not hut.is_empty():
		var kin := Townsfolk.card_of(World.production, "rs-folk09")
		kin["kin"] = {"rs-folk08": "sibling"}
		World.production.set_card("rs-folk09", kin)
		World.production.set_away("rs-folk08", false)
		World.production.set_away("rs-folk09", false)
		World.production.set_away("medicine_man:" + hut, true)  # No medicine man today: the plea is the walk.
		Townsfolk._set_sickness(World.production, "rs-folk08", {"since": Townsfolk.day_of(World.steps), "kind": "the shakes", "treated": -1, "cured_by": ""})
		_sync()
		var walked := _body("rs-folk08")
		var plea := Offers.of("rs-folk09", player.player_id).filter(func(o: Dictionary) -> bool: return str(o.get("what", {}).get("sick", "")) == "rs-folk08")
		_check(plea.size() == 1 and str(plea[0]["title"]).begins_with("Walk ") and plea[0]["what"].get("hut") == hut, "the kin asks for the walk to the healer: %s" % [plea.map(func(o: Dictionary) -> String: return str(o["title"]))])
		if walked != null and not plea.is_empty():
			Offers.accept("rs-folk09", player.player_id, "Jeff", plea[0]["id"], 0)
			_main._ask_resident(walked, "Jeff", "Come, to the healer.", player)
			_check(walked.escort_of == player.player_id, "a word, and the sick one follows at heel")
			var hut_cell: Vector2i = World.holdings.place(hut).get("cell", Vector2i.ZERO)
			_put(walked, hut_cell)
			_put(player, _main._nearest_free(hut_cell + Vector2i(1, 0)))
			_sync()
			var record := Townsfolk.sickness_of(World.production, "rs-folk08")
			_check(int(record.get("treated", -1)) >= 0 and str(record.get("cured_by", "")) == _main._display_name(player), "on the hut's ground the healer sees to them, by the walker's name: %s" % [record])
			_check(walked.escort_of.is_empty(), "and the walk is over")
			_check(Townsfolk.card_of(World.production, "rs-folk09")["asks"].is_empty(), "the kin's plea is met")
		Townsfolk._set_sickness(World.production, "rs-folk08", {})
		World.production.set_away("rs-folk08", true)
		World.production.set_away("rs-folk09", true)
	Townsfolk._set_sickness(World.production, "rs-folk06", {})
	Townsfolk._set_sickness(World.production, "rs-folk07", {})
	World.production.set_away("rs-folk06", true)
	World.production.set_away("rs-folk07", true)
	if not hut.is_empty():
		World.production.set_away("medicine_man:" + hut, true)
	Townsfolk.use_rules({})
	_sync()


## A sick townsman clicked in bed says what ails him and what would help
## (501 amended (2)), where he said "Not now.": the town's one smith, a
## healer's hut in the zone: the walk asked, standing (the HUD's say-yes),
## a yes and he follows; seen to, the mend's line, and up by morning; in his
## sleep spell, asleep; no hut, a remedy asked.
func _test_sick_word() -> void:
	print("
== a sick townsman in bed tells you what ails him and what would help (501 amended (2)) ==")
	var rules := Townsfolk.rules().duplicate(true)
	rules["sick"] = {"chance": 0.000000001, "winter": 1, "hungry": 1, "old": 1, "days": 5, "death_old": 0.0, "visit_hours": 2, "kinds": ["a cough"]}
	Townsfolk.use_rules(rules)
	var steps_was := World.steps  # The day moved on below, put back after: the later tests' hails run by the day.
	var due_was: Dictionary = Townsfolk._sick_due.duplicate()
	var says: Dictionary = rules.get("sick_says", {})
	_check(says.get("hut", []).size() == 3 and says.get("remedy", []).size() == 3 and says.get("treated", []).size() == 3 and str(says.get("walk_title", "")).contains("{name}"),
		"townsfolk.json sick_says: voice's three pools and the walk's title")
	var hut: String = _main._healers_hut_of(STORE)
	var player := _player()
	if World.production.worker("rs-bram").is_empty():
		World.towns.note_rescue(STORE, "rs-bram", "Bram", "smith")
	World.production.set_away("rs-bram", false)
	_check(World.production.worker("rs-bram").get("trades", []) == ["smith"], "(Bram the smith, the only one about: the rest are away)")
	Townsfolk._set_sickness(World.production, "rs-bram", {"since": Townsfolk.day_of(World.steps), "kind": "a cough", "treated": -1, "cured_by": ""})
	DayNight.set_hour(11.0)
	_sync()
	var bram := _body("rs-bram")
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	if bram == null or player == null or hut.is_empty():
		_check(false, "(Bram's body, the player and the test town's hut: %s %s %s)" % [bram, player, hut])
	else:
		_check(bram.doing == Resident.Doing.BED and not bram.sleeping(), "at eleven Bram lies sick in bed, awake")
		_put(player, _main._nearest_free(bram.tile + Vector2i(1, 0)))
		var pid: String = player.player_id
		_main._greet_at.clear()
		_main._standing.erase(pid)
		_main._greeted(player, bram)
		var hut_lines: Array = says["hut"].map(func(l: String) -> String: return l.replace("{kind}", "a cough"))
		_check(spoken.size() == 1 and spoken[0] in hut_lines and not "Not now." in spoken, "clicked: his cough and the walk to the healer's asked, not \"Not now.\" (%s)" % [spoken])
		var standing: Dictionary = _main._standing_for(pid, "rs-bram")
		_check(str(standing.get("title", "")) == "Walk Bram to the healer's", "the walk stands as his offer, by his name, for the say-yes: %s" % [standing.get("title", "")])
		_check(not _main._offer_said(bram, player, "yes"), "a yes takes no offer of the list (the walk is 501's word)")
		_main._ask_resident(bram, _main._display_name(player), "yes", player)
		_check(bram.escort_of == pid, "and the yes, as any word, sets him following at heel")
		_main._resident_asks.clear()
		_main._resident_out.clear()
		_check(_main._standing_for(pid, "rs-bram").is_empty(), "the walk taken, nothing stands")
		bram.escort_of = ""
		Townsfolk.treat(World.production, "rs-bram", "Oren", "the medicine man", pid)
		_sync()
		spoken.clear()
		_main._greet_at.clear()
		_main._greeted(player, bram)
		_check(spoken.size() == 1 and spoken[0] in says["treated"] and _main._standing_for(pid, "rs-bram").is_empty(), "seen to: the mend's line next click, nothing asked (%s)" % [spoken])
		var spell := Townsfolk.sleep_spell("rs-bram")
		DayNight.set_hour(fposmod(spell.x + 0.2, 24.0))
		_sync()
		spoken.clear()
		_main._greet_at.clear()
		_main._greeted(player, bram)
		_check(spoken.is_empty(), "in his sleep spell, abed: no word, he is told asleep (%s)" % [spoken])
		DayNight.set_hour(11.0)
		World.steps += DayNight.day_steps
		Townsfolk.sicken(World.production)
		_sync()
		_check(not Townsfolk.is_sick(World.production, "rs-bram") and _body("rs-bram") != null and _body("rs-bram").doing != Resident.Doing.BED,
			"by the next morning he is up and about")
		# No hut in the zone: a remedy asked.
		Townsfolk._set_sickness(World.production, "rs-bram", {"since": Townsfolk.day_of(World.steps), "kind": "the shakes", "treated": -1, "cured_by": ""})
		var kept: Dictionary = World.holdings._places.get(hut, {})
		World.holdings._places.erase(hut)
		_sync()
		spoken.clear()
		_main._greet_at.clear()
		_main._standing.erase(pid)
		_main._greeted(player, _body("rs-bram"))
		var remedy_lines: Array = says["remedy"].map(func(l: String) -> String: return l.replace("{kind}", "the shakes"))
		_check(spoken.size() == 1 and spoken[0] in remedy_lines and _main._standing_for(pid, "rs-bram").is_empty(), "no healer's hut: a remedy in his hands asked, nothing standing (%s; he at %s %s, the player at %s)" % [spoken,
			_body("rs-bram").tile if _body("rs-bram") != null else Vector2i.ZERO, Resident.Doing.keys()[_body("rs-bram").doing] if _body("rs-bram") != null else "", player.tile])
		World.holdings._places[hut] = kept
		Townsfolk._set_sickness(World.production, "rs-bram", {})
	Net.message_received.disconnect(heard)
	World.production.set_away("rs-bram", true)
	World.steps = steps_was
	Townsfolk._sick_due = due_was
	DayNight.set_hour(11.0)
	Townsfolk.use_rules({})
	_sync()


## The medicine man takes herbs on his way (decision 502, npc's side): the
## nearest within HERB_REACH of his body go to his hut's store.
func _test_herbs() -> void:
	print("\n== the medicine man takes herbs on his way and banks them at his hut, his own (decision 502, npc's side, amended) ==")
	var hut: String = _main._healers_hut_of(STORE)
	if Items.def("herbs").is_empty() or World.forage == null or hut.is_empty():
		_check(true, "(items' herbs, World.forage or the test hut is not here: skipped)")
		return
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	for id: String in ["rs-bram", "rs-snag", "rs-law"]:
		World.production.set_away(id, true)
	World.production.set_away("medicine_man:" + hut, false)
	DayNight.set_hour(12.0)
	_sync()
	var oren := _body("medicine_man:" + hut)
	_check(oren != null and oren.doing == Resident.Doing.WORK, "(the medicine man at his work, the hut)")
	if oren != null:
		var uid := World.items.mint("herbs", "grew", "the test", oren.zone, oren.tile)
		var laid := World.put_on_ground(uid, oren.tile + Vector2i(2, 0))
		_check(laid != World.NO_CELL and World.ground_at(laid).has("herbs"), "(herbs laid near him at %s)" % [laid])
		_main._herbs_gathered.clear()
		DayNight.set_hour(12.0)
		_main._gather_herbs()
		var town_had := World.stockpile.count(STORE, "herbs")
		var had := World.stockpile.count(hut, "herbs")
		_check(not World.ground_at(laid).has("herbs") and had >= 1 and not World.items.has(uid), "on the world tick he takes them into his own hut's store, unpaid (%d herbs)" % had)
		_check(World.stockpile.count(STORE, "herbs") == town_had, "the town's store neither holds nor paid for them")
		# His day's gather full (healer.herbs_a_day, 3 since the coordinator's 11-02 call): the next pile waits.
		var a_day := int(Townsfolk.rules().get("healer", {}).get("herbs_a_day", 1))
		_check(a_day == 3, "he gathers three a day (%d)" % a_day)
		_main._herbs_gathered["medicine_man:" + hut] = {"day": Townsfolk.day_of(World.steps), "count": a_day}
		var second := World.items.mint("herbs", "grew", "the test", oren.zone, oren.tile)
		var again := World.put_on_ground(second, oren.tile + Vector2i(2, 0))
		_main._gather_herbs()
		_check(again != World.NO_CELL and World.ground_at(again).has("herbs") and World.stockpile.count(hut, "herbs") == had, "a day's gather done: the next pile waits for tomorrow")
		# Without a body: the next day, at the hut, once the hour has come.
		World.production.set_away("medicine_man:" + hut, true)
		_sync()
		World.production.set_away("medicine_man:" + hut, false)  # Back, but nobody near: no body until a sync.
		World.steps += DayNight.day_steps
		DayNight.set_hour(9.0)
		_main._gather_herbs()
		_check(_body("medicine_man:" + hut) == null and World.ground_at(again).has("herbs"), "before the gathering hour, with no body, the pile lies")
		DayNight.set_hour(15.0)
		_main._gather_herbs()
		_check(not World.ground_at(again).has("herbs") and World.stockpile.count(hut, "herbs") == had + 1, "after it, the hut's gather takes the pile with no body standing (%d herbs)" % World.stockpile.count(hut, "herbs"))
		var far := World.items.mint("herbs", "grew", "the test", oren.zone, oren.tile)
		var away := World.put_on_ground(far, oren.tile + Vector2i(_main.HERB_REACH + 3, 0))
		World.steps += DayNight.day_steps
		DayNight.set_hour(15.0)
		_main._gather_herbs()
		_check(away == World.NO_CELL or World.ground_at(away).has("herbs"), "herbs beyond his reach stay where they grow")
		_main._herbs_gathered.clear()
	World.production.set_away("medicine_man:" + hut, true)
	_sync()


func _test_resident_voices() -> void:
	print("\n== spoken to, a resident answers from one mind for them all, with facts only, yielding to companions (decision 336) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	_check(mara != null and mara.person == "Mara", "(Mara the cook stands in the town)")
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append("%s: %s" % [data.get("speaker", ""), data.get("text", "")])
	Net.message_received.connect(heard)
	_main._chat_tick.clear()
	_main._player_said(player, "What are you making today?")
	World.step()
	_check(mind.asks.size() == 1 and spoken.has("Mara: The kitchen's warm, at least."), "beside her, a question: she answers from the resident mind (%s)" % [spoken])
	var prompt := str(mind.asks.back().get("system", "")) if not mind.asks.is_empty() else ""
	_check("You are Mara" in prompt and "as a cook" in prompt and "It is " in prompt and "The town is short of" in prompt
		and "shop" in prompt and "workshop" in prompt, "her prompt says who she is, the hour, her work, the town's wants and its shop: %s" % prompt.get_slice("What is true now:", 1).get_slice("Say what", 0).strip_edges())
	_check("Mara" in prompt.get_slice("Who you are:", 1).get_slice("What is true", 0), "and a card rolled for her, by her name")
	var pet := _companion()
	_check(_main._resident_addressed(player, "%s, what do you think?" % pet.name, pet) == null, "a line naming their own companion is hers, not Mara's")
	var was: CompanionMind = pet.mind
	pet.mind = BusyMind.new()
	_main._chat_tick.clear()
	_main._player_said(player, "Is the kitchen busy?")
	World.step()
	_check(mind.asks.size() == 1 and _main._resident_asks.size() == 1, "a companion's voice out: Mara's ask waits (residents yield)")
	pet.mind = was
	World.step()
	_check(mind.asks.size() == 2, "the companion done: Mara is asked")
	pet.mind = BusyMind.new()
	_main._chat_tick.clear()
	_main._player_said(player, "Mara, anything else?")
	for i in Main.RESIDENT_ASK_TICKS + 2:
		World.step()
	_check(mind.asks.size() == 2 and _main._resident_asks.is_empty(), "waited too long: dropped, nothing said")
	pet.mind = was
	World.towns.resident_taken(STORE, "rs-mara", "raid-11")
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	_check("carried off by raiders once" in str(mara.voice_ask("Player", "Hello", 98)["system"]), "taken before and brought home: her prompt says so")
	mara.doing = Resident.Doing.HIDE
	_check(_main._resident_addressed(player, "Mara?", null) == null, "hiding from raiders: she answers nothing")
	mara.card = "Wren is a legacy companion who rests in town between trips."
	_check(mara.card in str(mara.voice_ask("Player", "Hello", 99)["system"]), "a companion resting in town speaks from her own card")
	Net.message_received.disconnect(heard)
	_main._resident_mind = null
	World.despawn(mara)


## Said in a townsperson's window (decision 802): "say" {to} gives the line
## to that body over the name search and the nearest; one that does not
## hear (hiding) takes it from nobody, and nobody else answers.
func _test_said_to() -> void:
	print("
== said in a townsperson's window: the line is theirs, or nobody's (decision 802) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	World.towns.note_rescue(STORE, "rs-bram", "Bram", "cook")
	World.production.set_away("rs-mara", false)
	World.production.set_away("rs-bram", false)
	_sync()
	var mara := _body("rs-mara")
	var bram := _body("rs-bram")
	var player := _player()
	if mara == null or bram == null or player == null:
		_check(false, "(Mara and Bram in the town, and a player: %s, %s)" % [mara, bram])
		return
	_put(bram, _main._nearest_free(mara.tile + Vector2i(4, 0)))
	_put(player, _main._nearest_free(bram.tile + Vector2i(1, 0)))
	var to := String(mara.get_path())
	_main._resident_asks.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Bram, what are you making today?", 0, to)
	var asked: Array = _main._resident_asks.map(func(each: Dictionary) -> int: return int(each["body"]))
	_check(asked == [mara.get_instance_id()], "said to Mara in her window: hers, though Bram is nearer and named (%s)" % [asked])
	_main._resident_asks.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "What are you making today?")
	asked = _main._resident_asks.map(func(each: Dictionary) -> int: return int(each["body"]))
	_check(asked == [bram.get_instance_id()], "no \"to\": the nearest, as before (%s)" % [asked])
	mara.doing = Resident.Doing.HIDE
	_main._resident_asks.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Are you all right?", 0, to)
	_check(_main._resident_asks.is_empty(), "Mara hiding: unheard, and nobody else takes it (%s)" % [_main._resident_asks])
	_main._resident_asks.clear()
	World.production.set_away("rs-bram", true)
	World.despawn(mara)
	World.despawn(bram)


func _test_hand_in_thanked() -> void:
	print("\n== a hand-in is thanked aloud by the one who takes it, naming what (804, npc's side) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-tova", "Tova", "cook")
	World.towns.note_rescue(STORE, "rs-orrin", "Orrin", "merchant")
	World.production.set_away("rs-tova", false)
	World.production.set_away("rs-orrin", false)
	_sync()
	var tova := _body("rs-tova")
	var orrin := _body("rs-orrin")
	var player := _player()
	if tova == null or orrin == null or player == null:
		_check(false, "(Tova and Orrin in the town, and a player: %s, %s)" % [tova, orrin])
		return
	_put(orrin, _main._nearest_free(tova.tile + Vector2i(3, 0)))
	_put(player, _main._nearest_free(tova.tile + Vector2i(-1, 0)))
	var before: Array = _main.party_log.last(1)
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 3, "hide": 2}, "counted": "3 wood and 2 hides"})
	var said := " ".join(_main.party_log.last(1))
	_check(said.begins_with("Orrin said:") and "3 wood and 2 hides" in said, "the store's keeper takes it, though the cook is nearer, and names it in the reward's own words (%s)" % [said])
	World.production.set_away("rs-orrin", true)
	for body: GridEntity in World.townsfolk().duplicate():
		if body != tova:
			World.despawn(body)  # Tova alone in the town from here.
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 1}})
	said = " ".join(_main.party_log.last(1))
	_check(said == "Tova said: \"That's 1 wood for the pot. Good.\"", "no keeper: the nearest who hears, in her trade's words (%s)" % [said])
	var near_at := player.tile
	_main.thanks_reach = 0  # The test town is smaller than hearing: nobody counts as near.
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 1}, "counted": "1 wood"})
	_main.thanks_reach = -1
	said = " ".join(_main.party_log.last(1))
	_check(said.begins_with("Tova call") and "1 wood for the pot" in said, "nobody near: the town's nearest awake calls it over, narrated (%s)" % [said])
	tova.doing = Resident.Doing.HIDE
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 1}, "counted": "1 wood"})
	said = " ".join(_main.party_log.last(1))
	_check("You leave 1 wood on the" in said and not "Tova" in said, "all hiding: the store's own words, never silent (%s)" % [said])
	tova.doing = Resident.Doing.SQUARE
	_put(player, near_at)
	before = _main.party_log.last(1)
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 1}, "worker": "rs-nobody"})
	_check(_main.party_log.last(1) == before, "the give path names one not here: nothing said, nobody else (%s)" % [_main.party_log.last(1)])
	_main._reward(player.player_id, {"track": "gold", "amount": 3})
	_check(_main.party_log.last(1) == before, "a gold reward: no thanks of its own (%s)" % [_main.party_log.last(1)])
	_test_hand_in_news(player, tova)
	_test_credit(player, tova)
	World.production.set_away("rs-tova", true)
	World.despawn(tova)


## Decision 809 amended: a resident credits the doer in passing, in place
## of its hail: their hand-in there today, then a building standing with
## their goods; each deed once a resident, a_day credits a player a day.
func _test_credit(player: Player, tova: Resident) -> void:
	print("
== the town notices: a resident credits the doer in passing (809 amended) ==")
	var day := Townsfolk.day_of(World.production.now())
	var key := "%s|%s|%d" % [player.player_id, STORE, day]
	_main._hand_in_news[key] = "3 fish"
	_main._credited.clear()
	_main._credits_today.clear()
	var buildings: Dictionary = World.towns._towns.get(STORE, {}).get("buildings", {})
	var kinds: Array = buildings.keys()
	var kind := str(kinds[0]) if not kinds.is_empty() else ""
	var was: Variant = buildings[kind].get("built_by") if not kind.is_empty() else null
	if not kind.is_empty():
		buildings[kind]["built_by"] = {player.player_id: {"ore": 4, "wood": 2, "gold": 10}}
	var first: String = _main._credit_line(tova, player, day)
	_check(first in ["Heard you brought 3 fish to the store. Good of you.", "Word is you brought the store 3 fish. That helps."], "their hand-in today first (%s)" % first)
	var second: String = _main._credit_line(tova, player, day)
	if not kind.is_empty():
		var name := kind.replace("_", " ")
		_check(second in ["That's your ore in the %s." % name, "The %s went up with your ore." % name], "then the building with their goods, the good they gave most of, not gold (%s)" % second)
	_check(_main._credit_line(tova, player, day) == "", "two a day at most, and each deed once from her")
	_main._credits_today.clear()
	_check(_main._credit_line(tova, player, day) == "", "a new day's room, but she has credited both deeds")
	_main._credited.clear()
	_main._credits_today.clear()
	var card := Townsfolk.card_of(World.production, tova.worker_id)
	if not card.is_empty():
		Resident.hails_of(card).get("to", {}).erase(player.player_id)
	_put(player, _main._nearest_free(tova.tile + Vector2i(1, 0)))
	_main._hail_at.erase(player.player_id)
	_main._hail_tried.clear()
	tova.doing = Resident.Doing.SQUARE
	var asks: int = _main._resident_asks.size()
	var hailed: bool = _main._hail_now(tova, player, Townsfolk.rules().get("hail", {}), Time.get_ticks_msec() + 10_000_000, World.production.now(), day, "", true)
	var said := " ".join(_main.party_log.last(1))
	_check(hailed and ("Heard you brought 3 fish" in said or "Word is you brought the store 3 fish" in said) and _main._resident_asks.size() == asks, "a hail: her credit said in its place, no mind asked (%s)" % said)
	if not kind.is_empty():
		if was == null:
			buildings[kind].erase("built_by")
		else:
			buildings[kind]["built_by"] = was
	_main._hand_in_news.erase(key)


## Decision 809: a player's first hand-in of the day at a town is its news,
## once, naming them and what; a resident's hail tells it to another player,
## never to them; a depot (no town) is no news.
func _test_hand_in_news(player: Player, tova: Resident) -> void:
	print("
== a hand-in is the town's news, told to others, never back to the giver (809) ==")
	var record: PlayerRecord = _main._records.get(player.player_id)
	if record == null:
		_check(false, "(a record for the player)")
		return
	var ours := func() -> Array:
		return _main._town_memory(STORE).filter(func(e: Dictionary) -> bool: return bool(e.get("event", false)) and str(e.get("about", "")) == player.player_id)
	var was: int = ours.call().size()
	_main._hand_in_news.clear()
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"fish": 3}, "counted": "3 fish"})
	var news: Array = ours.call()
	_check(news.size() == was + 1 and str(news[-1]["text"]).begins_with("%s brought 3 fish to the store" % record.name), "the town's news names them and what (%s)" % [news.map(func(e: Dictionary) -> String: return str(e["text"]))])
	_main._reward(player.player_id, {"track": "item", "place": STORE, "given": {"wood": 2}, "counted": "2 wood"})
	_check(ours.call().size() == was + 1, "a second hand-in that day: no more news (%d)" % ours.call().size())
	_main._reward(player.player_id, {"track": "item", "place": "rs_town/no_such_depot", "given": {"wood": 2}, "counted": "2 wood"})
	_check(ours.call().size() == was + 1, "a depot's, no town of its own: no news")
	var now := World.production.now()
	var told_them := false
	var told_me := false
	for entity: GridEntity in World.townsfolk():
		var body := entity as Resident
		if body == null or body.worker_id.begins_with(Offers.VENDOR) or body.worker_id.begins_with(Offers.VISITOR):
			continue
		var theirs := Resident.hail_cue(body.worker_id, STORE, "rs-another-player", "Someone", World.production, now, "", Offers.ctx, [], false)
		var mine := Resident.hail_cue(body.worker_id, STORE, player.player_id, record.name, World.production, now, "", Offers.ctx, [], false)
		for i in 3:  # Her own plea comes first; once said (as a hail does), the town's news.
			if str(theirs.get("kind", "")) in ["", "news"]:
				break
			Resident.hail_done(World.production, body.worker_id, "rs-another-player", theirs, Townsfolk.day_of(now), "")
			theirs = Resident.hail_cue(body.worker_id, STORE, "rs-another-player", "Someone", World.production, now, "", Offers.ctx, [], false)
		told_them = told_them or (str(theirs.get("kind", "")) == "news" and record.name + " brought 3 fish" in str(theirs.get("text", "")))
		told_me = told_me or record.name + " brought" in str(mine.get("text", ""))
	_check(told_them, "another player hears it in a hail, after her own plea")
	_check(not told_me, "never told back to the giver")


func _test_means_in_voice() -> void:
	print("\n== how it last ate and traded, and how many the town feeds, are in its voice's facts (decision 336 amended, 353's facts) ==")
	var production := World.production
	production.add_worker("rs-means", "Tamsin", ["cook"], STORE)
	var body := Resident.new()
	body.worker_id = "rs-means"
	body.town = STORE
	var before := body.means_words()
	_check(before.filter(func(line: String) -> bool: return "You " in line).is_empty(), "before its first meal or trade: nothing of its own (%s)" % [before])
	production.note_meal("rs-means", "bought")
	production.note_trade("rs-means", "bought a stew", 4, "Mags")
	_check(body.means_words().has("You last bought a stew from Mags for 4 gold."), "a meal bought: from whom and for how much (%s)" % [body.means_words()])
	production.note_trade("rs-means", "bought bread from the store", 2, Economy.TREASURY)
	_check(body.means_words().has("You last bought bread from the store for 2 gold."), "from the store: not 'from the town' twice (%s)" % [body.means_words()])
	production.note_trade("rs-means", "sold a stew", 4, "Bram")
	_check(body.means_words().has("You last sold a stew to Bram for 4 gold."), "a sale: to whom (%s)" % [body.means_words()])
	production.note_trade("rs-means", "a bed at the inn", 2, Economy.TREASURY)
	_check(body.means_words().has("You last paid the town 2 gold for a bed at the inn."), "a fee to the town (%s)" % [body.means_words()])
	production.note_trade("rs-means", "work on their tools", 4, "Bram")
	_check(body.means_words().has("You last paid Bram 4 gold for work on your tools."), "a fee to a smith (%s)" % [body.means_words()])
	production.note_trade("rs-means", "work on their tools for Bram", 4, "Bram")
	_check(body.means_words().has("You were last paid 4 gold by Bram for work on their tools."), "a fee earned (%s)" % [body.means_words()])
	production.note_meal("rs-means", "dole")
	_check(body.means_words().has("At your last meal the town fed you for nothing: you could not pay.")
		and body.means_words().any(func(line: String) -> bool: return "of the town's folk ate from the town's dole" in line), "on the dole: it says so, and the town's count (%s)" % [body.means_words()])
	production.note_meal("rs-means", "hungry")
	_check(body.means_words().has("You went without at your last meal: there was nothing you could eat."), "hungry since a mealtime (%s)" % [body.means_words()])
	# A day as long as the clock has run, so hunger from step 1 is a day old.
	var day := DayNight.day_steps
	production._workers["rs-means"]["hungry_since"] = 1
	DayNight.day_steps = maxi(production.now() - 1, 1)
	_check(production.now() > 1 and body.means_words().has("You have had nothing to eat since yesterday or before."), "hungry a day: since yesterday (%s)" % [body.means_words()])
	DayNight.day_steps = day
	_check(not body.means_words().any(func(line: String) -> bool: return "owe" in line), "owing nothing: no debt said")
	production.set_loan("rs-means", 11.2)
	_check(body.means_words().has("You owe the town 12 gold.") and not body.means_words().any(func(line: String) -> bool: return "working off" in line),
		"a loan: what it owes, rounded up (%s)" % [body.means_words()])
	production.set_loan("rs-means", 29.5, true)
	_check(body.means_words().has("You owe the town 30 gold.") and body.means_words().has("You are working off your debt to the town, hauling for it, and cannot borrow more."),
		"working it off: it says so (%s)" % [body.means_words()])
	production.set_loan("rs-means", 0.0)
	_check(body.means_words()[0] in body.facts_now(), "and they are among what is true now")
	production.note_meal("rs-means", "bought")
	production.set_away("rs-means", true)
	body.free()


func _test_hearsay() -> void:
	print("\n== what townsfolk hear, they weigh by their intellect and repeat as hearsay; an official never does (decision 378) ==")
	var heard: Array = []
	var dull := Hearsay.hear(heard, "rs-x", 1, "The mine is cursed.", "beyond", "Talos", 1)
	_check(bool(dull.get("believed")) and dull["text"] == "The mine is cursed", "intellect 1: a claim beyond what they know is believed")
	_check(Hearsay.hear(heard, "rs-x", 1, "the mine is cursed", "beyond", "Talos", 2).is_empty(), "the same claim from the same one is not kept twice")
	_check(Hearsay.hear(heard, "rs-x", 1, "The king is alive.", "agrees", "Talos", 3).is_empty(), "one that agrees with what they know is lore already: not kept")
	_check(Hearsay.prompt_words(heard) == "You have heard, and believe it though you are not sure: Talos told you that the mine is cursed.",
		"believed, it is told as hearsay, naming who said it: %s" % Hearsay.prompt_words(heard))
	var sharp: Array = []
	_check(not bool(Hearsay.hear(sharp, "rs-y", 10, "The mine is cursed.", "beyond", "Talos", 1).get("believed")) and Hearsay.prompt_words(sharp).is_empty(),
		"intellect 10: not believed, and nothing told")
	_check(not bool(Hearsay.hear(sharp, "rs-y", 7, "The river runs uphill.", "against", "Talos", 2).get("believed")), "intellect 7 never believes what goes against what they know")
	_check(Hearsay.roll("rs-x", "The mine is cursed.") == Hearsay.roll("rs-x", "the mine is cursed"), "the roll is the same every time")
	Hearsay.overturn(heard, [dull["id"]])
	_check(Hearsay.prompt_words(heard).is_empty(), "shown false later: no longer believed, and not told")
	var full: Array = []
	for i in 9:
		Hearsay.hear(full, "rs-z", 1 if i > 0 else 10, "Claim number %d is so." % i, "beyond", "Talos", i)
	_check(full.size() == Hearsay.setting("max") and full.all(func(entry: Dictionary) -> bool: return entry["text"] != "Claim number 0 is so"),
		"over the cap: the oldest not believed goes")
	_check(bool(Hearsay.hear(sharp, "rs-y", 10, "The well is cursed.", "beyond", "Talos", 3, true, 10).get("believed", false))
		and Hearsay.p_believe("beyond", 10, true, 8) > 0.8 and Hearsay.p_believe("beyond", 10, true, 2) == Hearsay.p_believe("beyond", 10),
		"an omen: a superstitious role believes it though sharp, one who is not does not")
	_check(Hearsay.is_omen("The old well is haunted") and not Hearsay.is_omen("The mill is closed") and not Hearsay.is_omen("The well is haunted", false),
		"an omen by the claims ask's word, else by its words")
	_check(not Hearsay.worth_asking("Hello there.") and not Hearsay.worth_asking("What are you making today?") and Hearsay.worth_asking("The mine is cursed, Mara."),
		"only a line that may hold a claim is weighed")

	# In play: a player tells Mara (dull) and then Bram (sharp) the same.
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(12.0)
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	_check(mara != null, "(Mara stands in the town)")
	if mara == null:
		return
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	World.production._workers["rs-mara"]["intellect"] = 1
	World.production.set_heard("rs-mara", [])
	var mind := ClaimsMind.new()
	mind.claims = {"facts": [{"text": "The mine is cursed", "fits": "beyond"}], "overturns": []}
	_main._resident_mind = mind
	_main._claims_at.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "The mine is cursed, Mara.")
	for i in 3:
		World.step()
	var said_to := str(mara.voice_ask("Player", "What news?", 1)["system"])
	_check(_asks_of(mind, mara) == 1 and "Player told you that the mine is cursed" in said_to,
		"intellect 1, told it: she repeats it as hearsay (%s)" % said_to.get_slice("What is true now:", 1).get_slice("Say what", 0).strip_edges())
	_check("say what you have heard, as heard" in said_to.to_lower() or "what you have heard, say as heard" in said_to, "and her rule: never make up more")
	World.production._workers["rs-mara"]["intellect"] = 10
	World.production._workers["rs-mara"]["superstition"] = 2  # A curse is an omen: not one to take omens either.
	World.production.set_heard("rs-mara", [])
	_main._claims_at.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "The mine is cursed, Mara.")
	for i in 3:
		World.step()
	_check(_asks_of(mind, mara) == 2 and "the mine is cursed" not in str(mara.voice_ask("Player", "What news?", 2)["system"]).to_lower(),
		"intellect 10, told the same: she does not")
	# A priest, told it and somehow holding it believed, never says it.
	var was_trade := mara.trade
	mara.trade = "priest"
	var record: Dictionary = World.production._workers["rs-mara"]
	var leanings := {}
	for key in ["creativity", "integrity", "type"]:
		leanings[key] = record.get(key)
	record["creativity"] = 2
	record["integrity"] = 8
	record["type"] = "steady"
	World.production.set_heard("rs-mara", [{"id": "h1", "text": "The mine is cursed", "from": "Player", "step": 1, "fits": "beyond", "believed": true}])
	var priest := str(mara.voice_ask("Player", "What news?", 3)["system"])
	_check(mara.binding() == "official" and "the mine is cursed" not in priest.to_lower() and Resident.BOUND["official"] in priest
		and Resident.BOUND["plain"] in priest and Resident.BOUND["honest"] in priest, "a priest (official) never repeats a non-fact, and is bound to lore's")
	# A cook who is a thief at heart (npc's hidden type): free, and as his own leanings say.
	mara.trade = was_trade
	record["type"] = "thief"
	record["creativity"] = 8
	record["integrity"] = 2
	var thief := str(mara.voice_ask("Player", "What news?", 4)["system"])
	_check(mara.binding() == "free" and Resident.BOUND["embellish"] in thief and Resident.BOUND["lie"] in thief and "the mine is cursed" in thief.to_lower()
		and "thief" not in mara.label.to_lower(), "a thief at heart (hidden) may embellish and lie, and repeats what he heard")
	for key: String in leanings:
		if leanings[key] == null:
			record.erase(key)
		else:
			record[key] = leanings[key]
	mara.trade = was_trade
	# Overheard: her companion's line beside Mara is weighed too.
	World.production.set_heard("rs-mara", [])
	_main._claims_at.clear()
	var pet := _companion()
	_put(pet, _main._nearest_free(mara.tile + Vector2i(0, 1)))
	_main._on_companion_said("They say the old well is haunted.", pet)
	_check(_main._claims_asks.any(func(each: Dictionary) -> bool: return each["worker"] == "rs-mara" and each["from"] == Companion._name_of(pet)),
		"a companion's line beside her: she weighs it too")
	_main._claims_asks.clear()
	World.production.set_heard("rs-mara", [])
	_main._resident_mind = null


## How many of [param mind]'s claims asks were [param body]'s (a companion
## near the player is asked too, decision 442).
func _asks_of(mind: ClaimsMind, body: Resident) -> int:
	return mind.claims_asks.filter(func(ask: Dictionary) -> bool: return str(ask.get("speaker", "")) == body.person).size()


class ClaimsMind:
	extends CompanionMind
	var claims := {}
	var claims_asks: Array[Dictionary] = []

	func facts(ask: Dictionary) -> Dictionary:
		claims_asks.append(ask)
		return claims.duplicate(true)


## 929 amended (1): a bare yes to her live offer to lead is hers, though a
## townsperson stands nearer; lapsed, naming the townsperson, a standing
## offer of theirs up, or no yes, it is routed as before.
func _test_yes_to_her_offer() -> void:
	print("\n== a bare yes to her open offer is hers, not the townsperson's beside them (929 amended (1)) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	World.production.set_away("rs-mara", false)
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	var pet := _companion()
	if mara == null or player == null or pet == null:
		_check(false, "(Mara in the town, a player and their companion: %s, %s, %s)" % [mara, player, pet])
		return
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_put(pet, _main._nearest_free(player.tile + Vector2i(0, 3)))
	var record: PlayerRecord = _main._record_of(pet)
	var to: Dictionary = _main._wish_lead_to(record, pet) if record != null else {}
	if to.is_empty():
		to = {"key": "rs-test-pond", "name": "the test pond", "kind": "place"}
	var cases := [
		# [what, line, offer age in ticks (-1 none), a standing offer of Mara's, hers]
		["a bare yes, her offer open", "Yes.", 0, false, true],
		["\"sure\", her offer open", "Sure, let's go", 0, false, true],
		["a yes after her offer lapsed", "Yes.", roundi(Guide.OFFER_S * World.TICK_RATE) + 1, false, false],
		["a yes naming Mara", "Yes, Mara.", 0, false, false],
		["a yes with Mara's standing offer up", "Yes.", 0, true, false],
		["a question, her offer open", "What are you making today?", 0, false, false],
	]
	var results: Array[String] = []
	var right := true
	for each: Array in cases:
		_main._guide_offers[pet.keeper_id] = {"day": Townsfolk.day_of(World.steps), "to": to, "tick": World.tick - int(each[2])}
		_main._standing.erase(player.player_id)
		if bool(each[3]):
			_main._standing[player.player_id] = {"worker": mara.worker_id, "id": "rs-test-offer", "at": World.steps}
		pet.guide = null
		pet.guide_note = ""
		_main._guides.erase(pet.keeper_id)
		_main._resident_asks.clear()
		_main._chat_tick.clear()
		_main._player_said(player, str(each[1]))
		var mara_asked: bool = _main._resident_asks.any(func(ask: Dictionary) -> bool: return int(ask["body"]) == mara.get_instance_id())
		var took := pet.guide != null or str(to["name"]) in pet.guide_note
		var hers: bool = took and not mara_asked
		right = right and hers == bool(each[4]) and (hers or not took)
		results.append("%s: %s%s" % [each[0], "hers" if hers else ("Mara's" if mara_asked else "nobody's"), "" if hers == bool(each[4]) else " (WRONG)"])
	_check(World.distance(mara.tile, player.tile) < World.distance(pet.tile, player.tile) and World.distance(mara.tile, player.tile) <= Main.RESIDENT_EARSHOT,
		"(Mara stands nearer than she does, within RESIDENT_EARSHOT: %d and %d off)" % [World.distance(mara.tile, player.tile), World.distance(pet.tile, player.tile)])
	_check(right, "her offer open, a bare yes sets her off though Mara stands nearer; lapsed, naming Mara, Mara's standing offer up, or no yes, routed as before (%s)" % [results])
	_main._guide_offers.erase(pet.keeper_id)
	_main._standing.erase(player.player_id)
	pet.guide = null
	pet.guide_note = ""
	_main._guides.erase(pet.keeper_id)
	_main._resident_asks.clear()
	World.despawn(mara)


class VoiceMind:
	extends CompanionMind
	var asks: Array[Dictionary] = []

	func voice(ask: Dictionary) -> Dictionary:
		asks.append(ask)
		return {"say": "The kitchen's warm, at least."}


class BusyMind:
	extends CompanionMind

	func busy(what: String) -> bool:
		return what == "voice"


## A mind that answers later, as Ollama's does: voice() gives nothing at
## once; each answer put in results comes out of take_results.
class LateMind:
	extends CompanionMind
	var asks: Array[Dictionary] = []
	var results: Array[Dictionary] = []

	func voice(ask: Dictionary) -> Dictionary:
		asks.append(ask)
		return {}

	func take_results() -> Array[Dictionary]:
		var out := results.duplicate()
		results.clear()
		return out


## A town far from everyone has no bodies, and is not in play: a raid on
## it takes its people off the record (decision 355). The room is small,
## so the distances are made small (Main.recall_tiles, retire_tiles).
func _test_companion_hearsay() -> void:
	print("\n== a companion weighs what she hears by her own intellect, says it as hearsay, and brings it to town and back (decision 442) ==")
	# Her leanings, rolled with her card.
	var rolled := CompanionCard.roll("lean-test")
	var leanings: Dictionary = rolled.get("leanings", {})
	_check(leanings.size() == 2 and leanings.values().all(func(v: Variant) -> bool: return int(v) >= 1 and int(v) <= 10)
		and leanings == CompanionCard.roll("lean-test")["leanings"] and rolled["fear"] == CompanionCard.roll("lean-test")["fear"],
		"her intellect and superstition are rolled with her card, the same every time, the rest as it was (%s)" % [leanings])
	_check(CompanionCard.leaning({"name": "Pip"}, "old", "intellect") == 4 and CompanionCard.leaning({"name": "Pip"}, "old", "superstition") == 2
		and CompanionCard.leaning({"name": "Pip", "leanings": {"intellect": 4, "superstition": 8}}, "old", "superstition") == 2
		and CompanionCard.leaning({"name": "Nix"}, "old", "intellect") == 8, "Pip, Wren and Nix have theirs fixed")
	_check(CompanionCard.leaning({"name": "Ysolt"}, "old", "intellect") == CompanionCard.leaning({"name": "Ysolt"}, "old", "intellect")
		and "Leanings" not in CompanionCard.facts(rolled, "Jeff"), "a card from before has them from her seed; her card is written without them")
	# Told a lie: kept as heard, weighed, never a fact or a belief.
	if World.zone.name != TOWN:
		_main.travel(Net.local_id, TOWN)
	var owner := _player()
	var pet := _companion()
	_check(owner != null and pet != null, "(a player and a companion)")
	if owner == null or pet == null:
		return
	var record: PlayerRecord = _main._records[Net.player_id]
	_put(owner, Vector2i(6, 8))
	_put(pet, Vector2i(7, 8))
	record.companion["traits"]["leanings"] = {"intellect": 1, "superstition": 5}
	record.companion["heard"] = []
	pet.heard = []
	var beliefs := pet.grown.beliefs.size()
	var facts := pet.grown.facts.size()
	var mind := ClaimsMind.new()
	mind.claims = {"facts": [{"text": "The mine is cursed", "fits": "beyond"}], "overturns": []}
	_main._resident_mind = mind
	_main._claims_at.clear()
	_main._chat_tick.clear()
	_main._player_said(owner, "The mine is cursed, %s." % pet.name)
	for i in 6:
		World.step()
	var asked := mind.claims_asks.filter(func(ask: Dictionary) -> bool: return str(ask.get("speaker", "")) == Companion._name_of(pet))
	_check(asked.size() == 1 and "who travels with %s" % pet.keeper_name() in str(asked[0]["system"]), "one claims ask on her, as one who travels with her player")
	_check(pet.heard.size() == 1 and bool(pet.heard[0]["believed"]) and record.companion.get("heard", []) == pet.heard,
		"intellect 1: she believes it, kept in her record (%s)" % [pet.heard])
	_check("%s told you that the mine is cursed" % pet.keeper_name() in pet.voice_prompt("test"), "her voice says it as hearsay, naming who told her")
	_check(pet.grown.beliefs.size() == beliefs and pet.grown.facts.size() == facts, "and it is neither a belief nor a fact on her card")
	record.companion["traits"]["leanings"] = {"intellect": 10, "superstition": 2}
	record.companion["heard"] = []
	pet.heard = []
	_main._claims_at.clear()
	_main._chat_tick.clear()
	_main._player_said(owner, "The mine is cursed, %s." % pet.name)
	for i in 6:
		World.step()
	_check(pet.heard.size() == 1 and not bool(pet.heard[0]["believed"]) and "the mine is cursed" not in pet.voice_prompt("test"),
		"intellect 10: kept but not believed, and not told")
	# Resting in town she brings it, and takes back what she heard there.
	record.companion["traits"]["leanings"] = {"intellect": 3, "superstition": 6}
	record.companion["heard"] = [{"id": "h1", "text": "The mine is cursed", "from": "Player", "step": 1, "fits": "beyond", "believed": true}]
	var ground := _town_cell(Vector2i(-1, -1))
	_put(pet, ground)
	_told_to_stay(pet)
	_main.travel(Net.local_id, ROAD)
	var who := "companion:%s" % _pet_name()
	var worker := World.production.worker(who)
	_check(not worker.is_empty() and worker.get("heard", []) == record.companion["heard"] and int(worker.get("intellect", 0)) == 3
		and int(worker.get("superstition", 0)) == 6, "staying in town, her worker record has what she heard and her leanings (%s)" % [worker.get("heard", [])])
	var there: Array = worker.get("heard", []).duplicate(true)
	Hearsay.hear(there, who, 3, "The miller hides gold.", "beyond", "Tam", 2, false, 6, "well")
	World.production.set_heard(who, there)
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(record.companion.get("heard", []).size() == 2 and pet != null and pet.heard == record.companion["heard"]
		and str(pet.heard[1].get("where", "")) == "well", "back with her player, what she heard at the well comes with her (%s)" % [record.companion.get("heard", [])])
	record.companion["traits"].erase("leanings")
	record.companion["heard"] = []
	if pet != null:
		pet.heard = []
		_settle(pet)


func _test_favour() -> void:
	print("\n== one who left her player is won back by what reaches her town (581 amended) ==")
	if World.zone.name != TOWN:
		_main.travel(Net.local_id, TOWN)
	var record: PlayerRecord = _main._records[Net.player_id]
	var kept: Dictionary = record.companion.duplicate(true)
	var pet := _companion()
	_check(pet != null, "(a companion)")
	if pet == null:
		return
	# Her justice: a plain card field, through one accessor.
	_check(CompanionCard.justice({"name": "Wren"}, "old") == 7 and CompanionCard.justice({"name": "Nix"}, "old") == 5
		and CompanionCard.justice({"name": "Pip"}, "old") == 3, "Wren, Nix and Pip have theirs fixed (7, 5, 3)")
	var rolled := CompanionCard.roll("justice-test")
	_check(int(rolled.get("justice", 0)) == CompanionCard.justice(rolled, "justice-test") and int(rolled["justice"]) == CompanionCard.justice({}, "justice-test")
		and "Justice" not in CompanionCard.facts(rolled, "Jeff"), "rolled with her card, the same from her seed, and kept out of her card's writing")
	# She rests in town and has left them: let bleed out, justice-driven.
	_put(pet, _town_cell(Vector2i(-1, -1)))
	_told_to_stay(pet)
	_main.travel(Net.local_id, ROAD)
	var who := "companion:%s" % _pet_name()
	_check(not World.production.worker(who).is_empty(), "(she works in the town: %s)" % who)
	record.companion["traits"]["justice"] = 8
	record.companion["standing"] = {Net.player_id: {"score": -7, "why": ["let you bleed out"], "since": World.steps}}
	record.companion["left"] = {"day": 0, "deed": "let_bleed", "why": "let you bleed out", "place": STORE, "repaired": false, "area": "", "grave": []}
	_main._favour_words(record)
	_main.travel(Net.local_id, TOWN)
	_check(_companion() == null, "back in her town, she does not join them")
	var left: Dictionary = record.companion["left"]
	_check(_main.favour_gate(record) == "repair", "justice-driven, the wrong not put right: she will not come (%s)" % _main.favour_gate(record))
	var words: Array = left.get("words", [])
	_check(words.size() == 2 and "because they let you bleed out." in str(words[0]) and "blessing" in str(words[1])
		and str(World.production.worker(who).get("left_why", "")) == str(words[0]) and str(World.production.worker(who).get("left_back", "")) == str(words[1]),
		"her two sentences, on her worker for her voice: %s" % [words])
	_sync()
	var body: Resident = null
	for each: GridEntity in World.townsfolk():
		if (each as Resident).player_id == Net.player_id:
			body = each
	_check(body != null, "(her body in town)")
	if body == null:
		record.companion = kept
		return
	var owner := _player()
	_put(owner, _main._nearest_free(body.tile))
	var score := func() -> int: return Standing.score(record.companion, Net.player_id)
	# Asked back now, the wrong not put right: no (581 amended (2)).
	_check(Main.asks_to_come("Will you come with me, %s?" % body.person) and Main.asks_to_come("Join us again.")
		and not Main.asks_to_come("Where did you come from?") and not Main.asks_to_come("Rejoice!"), "the words that ask her along, and near misses")
	_check(not _main._recruit_said(body, owner, "Come with me, %s." % body.person) and Main.has_left(record) and _companion() == null,
		"asked back before the wrong is put right: she stays (her voice answers)")
	# A gift, once a day; food starts a visit.
	World.set_slots(body, ["ration"])
	_main._on_handed(owner, body, "ration", 0)
	_check(score.call() == -6 and left.get("visit") is Dictionary and body.slots.find("ration") < 0, "a meal brought her: +1, a visit begun (%d)" % score.call())
	World.set_slots(body, ["ration"])
	_main._on_handed(owner, body, "ration", 0)
	_check(score.call() == -6, "a second gift the same day: nothing more (%d)" % score.call())
	# A job for her town, once a day; one elsewhere, nothing.
	_main._on_commission_done(Net.player_id, {"id": "x", "town": "elsewhere"}, "", 0)
	_main._on_commission_done(Net.player_id, {"id": "y", "town": STORE}, "", 0)
	_main._on_commission_done(Net.player_id, {"id": "z", "town": STORE}, "", 0)
	_check(score.call() == -5, "a job done for her town: +1, once a day (%d)" % score.call())
	# A repair of another kind does nothing; the visit, an hour beside her, is the left_alone deed's.
	_main._favour_repaired(record, "visit")
	_check(not bool(left["repaired"]), "a repair of another kind than her deed's: not put right")
	left["deed"] = "left_alone"
	left["visit"] = {"from": World.steps - DayNight.day_steps}
	_main._favour_tick()
	_check(bool(left["repaired"]) and not left.has("visit"), "left alone: an hour beside her with food, put right")
	_check(_main.favour_gate(record) == "time" and "in time" in str(left["words"][1]), "put right but still cold: in time (%s)" % [left["words"]])
	# Her town's word of them: their residents' standing at fond, +1 a day, doubled for her.
	for id: String in World.production.worker_ids(STORE):
		if id.begins_with("companion:"):
			continue
		var card := Townsfolk.card_of(World.production, id)
		if not card.is_empty():
			Standing.bump(card, Net.player_id, 5, "helped the town", World.production.now())
			World.production.set_card(id, card)
	left["checked"] = -1
	_main._favour_tick()
	_check(score.call() == -3 and _main.favour_gate(record) == "" and "if they asked you" in str(left["words"][1]),
		"spoken well of in her town: +2 (justice), and she would go with them again (%d, %s)" % [score.call(), left["words"]])
	# Time: her bond fades toward nothing while she is away.
	record.companion["standing"][Net.player_id]["since"] = World.steps - 11 * DayNight.day_steps
	left["checked"] = -1
	for id: String in World.production.worker_ids(STORE):
		var card := Townsfolk.card_of(World.production, id)
		if not card.is_empty() and card.get("standing", {}).has(Net.player_id):
			card["standing"].erase(Net.player_id)
			World.production.set_card(id, card)
	_main._favour_tick()
	_check(score.call() == -2, "ten days on, it fades a step toward nothing (%d)" % score.call())
	# Grave goods given back: on the ground where they were taken.
	var uid := World.items.mint("dagger", "stocked", "", World.zone.name, owner.tile)
	World.items.mark_grave(uid, "Altar", ROAD, Vector2i(3, 3))
	World.items.place(uid, "player:" + Net.player_id, "player:" + Net.player_id, "Player")
	_check(not _main._grave_given_back([uid]), "grave goods still carried: not given back")
	World.items.place(uid, "%s@3,3" % ROAD)
	_check(_main._grave_given_back([uid]), "laid on the ground where they were taken: given back")
	# Asked back now, willing: she comes, at cooling (581 amended (2)).
	_check(_main.favour_gate(record) == "", "(she would come: %s)" % _main.favour_gate(record))
	_main._player_said(owner, "%s, will you come with me again?" % body.person)
	pet = _companion()
	_check(pet != null and pet.keeper == owner and not Main.has_left(record) and not record.companion.has("resident") and not body.spawned,
		"asked back, willing: she leaves her work and goes with them (%s)" % [pet.name if pet != null else "none"])
	_check(score.call() == -1 and pet != null and pet.bond_step == "cooling" and str(World.production.worker(who).get("left_why", "x")) == "",
		"her bond starts again at cooling, her left words cleared (%d, %s)" % [score.call(), pet.bond_step if pet != null else ""])
	_check("agrees to travel with" in " ".join(_main.party_log.last(4)), "the party told (%s)" % [_main.party_log.last(4)])
	# As she was.
	record.companion = kept
	record.companion.erase("resident")
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(pet != null, "(restored)")
	if pet != null:
		_settle(pet)


## Nothing a client is sent about a resting companion names her player's id
## (691: the id is the key to their record and their rights): every body's
## node name and path (each spawn spec's name; "death" sends the name,
## "speech" the path); a dedicated server refuses a remote "dev-host".
func _test_no_id_in_names(wren: Resident, other: PlayerRecord) -> void:
	print("
== a resting companion's body names no player's id; a server refuses a remote dev-host (691) ==")
	var kept_id := other.player_id
	# A made-up id of the usual length, swapped in for the test's short one.
	var secret := "0000aaaa-placeholder-id-not-real-1234"
	_main._records.erase(kept_id)
	other.player_id = secret
	_main._records[secret] = other
	if wren != null:
		World.despawn(wren)
	_sync()
	var body := _body("companion:" + secret)
	_check(body != null and body.player_id == secret, "(her body, her player's key kept on the server)")
	var leaks: Array[String] = []
	for entity: GridEntity in World.get_entities():
		for record: PlayerRecord in _main._records.values():
			if record.player_id.length() >= 8 and (record.player_id in String(entity.name) or record.player_id in String(entity.get_path())):
				leaks.append(String(entity.name))
	_check(leaks.is_empty() and body != null and String(body.name).begins_with("Resident_companion_"),  # (Her index, or one more while a despawned body's name is still held.)
		"no body's name or path holds a player's id (%s; hers %s)" % [leaks, body.name if body != null else ""])
	if body != null:
		var death := {"entity": String(body.name)}
		var speech := {"entity": String(body.get_path()), "speaker": body.person}
		_check(not secret in JSON.stringify(death) and not secret in JSON.stringify(speech), "nor the death or speech sent of her")
	_check(Net.reserved_id(Net.DEV_PLAYER_ID, Net.Mode.SERVER) and not Net.reserved_id(Net.DEV_PLAYER_ID, Net.Mode.HOST)
		and not Net.reserved_id(secret, Net.Mode.SERVER), "a dedicated server refuses a remote dev-host; a host's own, or any other id, is not refused")
	if body != null:
		World.despawn(body)
	_main._records.erase(secret)
	other.player_id = kept_id
	_main._records[kept_id] = other
	_sync()


func _test_parting() -> void:
	print("\n== asked to go home for a while, she parts as a friend, and comes when asked in her town (581 amended (3)) ==")
	if World.zone.name != TOWN:
		_main.travel(Net.local_id, TOWN)
	var record: PlayerRecord = _main._records[Net.player_id]
	var kept: Dictionary = record.companion.duplicate(true)
	var owner := _player()
	var pet := _companion()
	_check(owner != null and pet != null, "(a player and a companion)")
	if owner == null or pet == null:
		return
	_check(Main.asks_to_part("Go home for a while, Wren.") and Main.asks_to_part("I'll travel alone for a while.")
		and not Main.asks_to_part("The road goes home.") and not Main.asks_to_part("Where is home?"), "the words that part, and near misses")
	_settle(pet)
	_put(pet, _main._nearest_free(owner.tile))
	record.companion["standing"] = {Net.player_id: {"score": 2, "why": ["bandaged your wounds"], "since": World.steps}}
	_main._chat_tick.clear()
	_main._player_said(owner, "%s, go home for a while." % pet.name)
	_check(str(record.companion.get("leaving", {}).get("deed", "")) == Main.PARTED, "asked, she will go home (%s)" % [record.companion.get("leaving", {})])
	World.step()
	_check(pet.leaving and "you part as friends" in " ".join(_main.party_log.last(3)), "at a calm moment she says so and sets off (%s)" % [_main.party_log.last(3)])
	record.companion["leaving"]["until"] = World.tick
	record.companion["leaving"]["from"] = World.tick - 1
	World.step()
	World.step()
	_check(not pet.spawned and record.companion.get("parted") is Dictionary and not record.companion.has("left") and record.companion.has("resident"),
		"home: resting in her town, parted, not left (%s)" % [record.companion.get("parted")])
	_check(Standing.score(record.companion, Net.player_id) == 2 and _main.favour_gate(record) == "", "her bond as it was, no gate (%d)" % Standing.score(record.companion, Net.player_id))
	var saved := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(saved.companion.get("parted") == record.companion["parted"], "parted is kept through a save and a load")
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	_check(_companion() == null, "her player back in her town: she does not just join them")
	owner = _player()
	_sync()
	var body: Resident = null
	for each: GridEntity in World.townsfolk():
		if (each as Resident).player_id == Net.player_id:
			body = each
	_check(body != null, "(her body in town)")
	if body != null:
		_put(owner, _main._nearest_free(body.tile))
		_main._chat_tick.clear()
		_main._player_said(owner, "%s, come with me." % body.person)
		pet = _companion()
		_check(pet != null and pet.keeper == owner and not record.companion.has("parted") and not record.companion.has("resident")
			and Standing.score(record.companion, Net.player_id) == 2 and "glad to travel with" in " ".join(_main.party_log.last(4)),
			"asked in her town, she comes, glad, her bond as it was (%s)" % [_main.party_log.last(4)])
	# As she was.
	record.companion = kept
	record.companion.erase("resident")
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(pet != null, "(restored)")
	if pet != null:
		_settle(pet)


## Where her player's companion is, told where she is not (Jeff's barrow:
## Pip rested in the wilds' town between trips, and he thought Pip had
## failed to follow): the line on joining, again once the view is built,
## and when they call for her where she is not; "" where she is with them.
func _test_whereabouts() -> void:
	print("\n== where she is, told where she is not: on joining, the view built, called for (Jeff's barrow) ==")
	var record: PlayerRecord = _main._records[Net.player_id]
	var kept := record.companion.duplicate(true)
	record.companion = {"name": "Pip", "alive": true, "traits": {"pronoun": "he", "trade": "cook"},
		"resident": {"place": STORE, "zone": TOWN, "trade": "cook"}}
	var words: String = _main._companion_whereabouts(record, ROAD)
	_check("Pip is working in" in words and "Go to" in words and "he will travel with you" in words, "elsewhere: where, and what brings him back, his own words (%s)" % words)
	_check(_main._companion_whereabouts(record, TOWN).is_empty(), "in his town: nothing said")
	record.companion["resident"]["trade"] = ""
	_check("resting in" in _main._companion_whereabouts(record, ROAD), "resting, with no trade")
	record.companion.erase("resident")
	_check(_main._companion_whereabouts(record, ROAD).is_empty(), "with them: nothing")
	record.companion["parted"] = {"day": 1, "place": STORE}
	_check("Ask him there" in _main._companion_whereabouts(record, ROAD), "parted: ask him there")
	record.companion.erase("parted")
	record.companion["resident"] = {"place": STORE, "zone": TOWN, "trade": "cook"}
	# Called for by name where he is not: told, once in WHERE_AGAIN_MS.
	var player := _player()
	_main._where_told.erase(player.owner_peer)
	var pet: Companion = _main._companions.get(Net.player_id)
	var away := player.zone == TOWN
	if away:
		# (The test player stands in his town: the call is checked as from the road.)
		player.zone = ROAD
	_check(_main._calls_absent(player, null, "Pip, come here", 0), "called by name where he is not: told where")
	_check(not _main._calls_absent(player, null, "Pip, come here", 0), "not twice at once")
	_main._where_told.erase(player.owner_peer)
	_check(not _main._calls_absent(player, null, "nice weather", 0), "words not meant for him: nothing")
	_check(_main._calls_absent(player, null, "", 3), "a quick phrase meant for him: told")
	if away:
		player.zone = TOWN
	_main._where_told.erase(player.owner_peer)
	record.companion = kept
	_check(pet == null or is_instance_valid(pet), "(her own companion as she was)")


func _test_recruit() -> void:
	print("\n== a resident who trusts a player goes with them; theirs away is handed to her town; asked home, back to their work (686) ==")
	if World.zone.name != TOWN:
		_main.travel(Net.local_id, TOWN)
	var record: PlayerRecord = _main._records[Net.player_id]
	var kept: Dictionary = record.companion.duplicate(true)
	var kept_former := record.former.duplicate(true)
	var owner := _player()
	var pet := _companion()
	_check(owner != null and pet != null, "(a player and a companion)")
	if owner == null or pet == null:
		return
	var old_name := str(record.companion.get("name", ""))
	World.towns.note_rescue(STORE, "rs-ada", "Ada", "cook")
	World.towns.note_rescue(STORE, "rs-cy", "Cy", "cook")  # Two cooks: neither the town's only one.
	World.towns.note_rescue(STORE, "rs-pia", "Pia", "priest")
	_sync()
	var ada := _body("rs-ada")
	_check(ada != null, "(Ada the cook stands in the town)")
	if ada == null:
		return
	var card := Townsfolk.card_of(World.production, "rs-ada")
	var score := func(value: int) -> void:
		Standing.set_score(card, Net.player_id, value, "test", World.steps)
		World.production.set_card("rs-ada", card)
	score.call(4)
	var ask := func(body: Resident, line := "Come with me.") -> void:
		var asker := _player()  # (Not owner: a lambda keeps the one it was made with, and travel makes another.)
		_put(asker, _main._nearest_free(body.tile))
		_main._chat_tick.clear()
		_main._player_said(asker, "%s, %s" % [body.person, line])
	ask.call(ada)
	_check(not record.companion.has("from_worker") and "travels with them" in str(World.production.worker("rs-ada").get("asked", {}).get(Net.player_id, "")),
		"his companion with him: Ada will not go, and her voice is told why (%s)" % [World.production.worker("rs-ada").get("asked", {})])
	_check(_main.recruit_refusal(record, "rs-pia") == "with", "(the same for anyone)")
	# He parts with his: she goes home to the town, parted.
	_settle(pet)
	_main._chat_tick.clear()
	_main._player_said(owner, "%s, go home for a while." % pet.name)
	World.step()
	record.companion["leaving"]["until"] = World.tick
	record.companion["leaving"]["from"] = World.tick - 1
	World.step()
	World.step()
	_check(record.companion.get("parted") is Dictionary and not World.production.worker("companion:%s" % old_name).is_empty(), "(parted, resting in town)")
	var old_bond := Standing.score(record.companion, Net.player_id)
	_check(_main.recruit_refusal(record, "rs-pia") == "role", "the town's priest will not go")
	score.call(1)
	_sync()
	ada = _body("rs-ada")
	ask.call(ada)
	_check(not record.companion.has("from_worker") and "do not trust them enough" in str(World.production.worker("rs-ada").get("asked", {}).get(Net.player_id, "")),
		"Ada does not trust him enough yet: she stays, told why")
	score.call(4)
	ask.call(ada)
	pet = _companion()
	var former_id := str(record.former[0].get("worker", "")) if not record.former.is_empty() else ""
	_check(str(record.companion.get("from_worker", "")) == "rs-ada" and record.companion.get("name") == "Ada" and pet != null and pet.name == "Ada" and pet.keeper == owner,
		"trusted, Ada goes with him as his companion (%s)" % [record.companion.get("name")])
	_check(Standing.score(record.companion, Net.player_id) == 2 and bool(World.production.worker("rs-ada").get("away", false))
		and str(World.production.worker("rs-ada").get("asked", {}).get(Net.player_id, "")).is_empty(),
		"her bond at bond_most (2), her work left (away), the refusal gone")
	_check(record.companion["traits"].get("trade") == "cook" and str(record.companion["traits"].get("look_spec", "")).begins_with("seed=")
		and str(record.companion.get("how_we_met", "")).contains("asked her along") or str(record.companion.get("how_we_met", "")).contains("asked him along")
		or str(record.companion.get("how_we_met", "")).contains("asked them along"), "her card from the town's: a cook, drawn as the town knew her, met where she worked (%s)" % record.companion.get("how_we_met", ""))
	_check(former_id.begins_with("settled:") and record.former[0]["companion"].get("name") == old_name and record.former[0]["companion"].get("parted") is Dictionary
		and World.production.worker("companion:%s" % old_name).is_empty() and Standing.score(Townsfolk.card_of(World.production, former_id), Net.player_id) == old_bond,
		"%s handed to her town: %s, her record kept as former, her card's standing her bond (%d)" % [old_name, former_id, old_bond])
	_sync()
	_check(_body("rs-ada") == null and _body(former_id) != null, "no body for Ada in town; one for %s as the town's own" % old_name)
	var saved := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(saved.companion.get("from_worker") == "rs-ada" and saved.former.size() == record.former.size() and saved.former[0]["worker"] == former_id,
		"kept through a save: where she came from, and the former one")
	# Asked home, Ada goes back to her work.
	_settle(pet)
	_main._chat_tick.clear()
	_main._player_said(owner, "Ada, go home for a while.")
	World.step()
	record.companion["leaving"]["until"] = World.tick
	record.companion["leaving"]["from"] = World.tick - 1
	World.step()
	World.step()
	_check(record.companion == {"solo": true} and not bool(World.production.worker("rs-ada").get("away", false)) and record.former[0]["worker"] == "rs-ada"
		and record.former[0]["companion"].get("parted") is Dictionary and Standing.score(Townsfolk.card_of(World.production, "rs-ada"), Net.player_id) == 2,
		"home: Ada back at her work, her card's standing her bond, his record nobody (%s)" % [record.companion])
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	_check(_companion() == null and bool(record.companion.get("solo", false)) and not record.companion.has("name"), "nobody with him: none given (%s)" % [record.companion])
	owner = _player()
	# Another player has her now: asked, she travels with someone else; his entry stays.
	var other := PlayerRecord.new()
	other.player_id = "rs-ada-other"
	other.companion = {"name": "Ada", "from_worker": "rs-ada"}
	_main._records[other.player_id] = other
	_check(_main.recruit_refusal(record, "rs-ada") == "elsewhere" and not _main._former_of(record, "rs-ada").is_empty(), "out with another player: she travels with someone else; his former entry stays")
	_main._records.erase(other.player_id)
	# The former one who parted as a friend comes with no trust asked (the
	# town's only one of her trade would stay: another comes first).
	var her_trade := str(record.former[1]["companion"].get("traits", {}).get("trade", "cook")) if record.former.size() > 1 else "cook"
	World.towns.note_rescue(STORE, "rs-twin", "Tamsin", her_trade)
	_check(_main.recruit_refusal(record, former_id) == "", "(%s no longer the town's only %s)" % [old_name, her_trade])
	var hers := Townsfolk.card_of(World.production, former_id)
	Standing.set_score(hers, Net.player_id, 0, "test", World.steps)
	World.production.set_card(former_id, hers)
	_sync()
	var her_body := _body(former_id)
	_check(her_body != null, "(%s's body in town)" % old_name)
	if her_body != null:
		ask.call(her_body)
		_check(record.companion.get("name") == old_name and str(record.companion.get("from_worker", "")) == former_id and Standing.score(record.companion, Net.player_id) == old_bond
			and _main._former_of(record, former_id).is_empty() and _companion() != null and _companion().keeper == _player(),
			"%s, parted as a friend, comes as she was, her bond as it was (%d)" % [old_name, Standing.score(record.companion, Net.player_id)])
	# Two of one legacy name resting at once settle as two (the unique-name rule).
	var wren_a := PlayerRecord.new()
	wren_a.player_id = "rs-wren-a"
	wren_a.companion = {"name": "Wren", "traits": {"name": "Wren", "trade": "cook"}, "parted": {"day": 1, "place": STORE},
		"resident": {"place": STORE, "zone": TOWN, "trade": "cook"}}
	var wren_b := PlayerRecord.new()
	wren_b.player_id = "rs-wren-b"
	wren_b.companion = wren_a.companion.duplicate(true)
	var a_wren := wren_a.companion.duplicate(true)
	World.towns.note_companion_in(STORE, "Wren", "cook", "rs-wren-a")
	World.towns.note_companion_in(STORE, "Wren", "cook", "rs-wren-b")
	_check(_main._hand_companion_over(wren_a) and _main._hand_companion_over(wren_b), "(both handed over)")
	# The coordinator: never two Wrens side by side. The second goes to the
	# next town with no Wren; with none (this world has one town), she
	# settles as someone else, a fresh name, and is not his to ask back.
	var ids: Array[String] = []
	var shown := {}
	var twice := false
	for town: String in [STORE]:
		for id: String in World.towns.residents(town):
			var name := str(World.production.worker(id).get("name", ""))
			twice = twice or shown.has("%s/%s" % [town, name])
			shown["%s/%s" % [town, name]] = true
	var first_id := str(wren_a.former[0].get("worker", "")) if not wren_a.former.is_empty() else ""
	ids.append(first_id)
	var towns := World.holdings.places_of(Stockpile.TOWN).filter(func(each: String) -> bool: return World.holdings.place(each).get("kind") == Stockpile.KIND)
	if towns.size() > 1:
		var second := str(wren_b.former[0].get("worker", "")) if not wren_b.former.is_empty() else ""
		ids.append(second)
		_check(first_id == "settled:Wren" and str(World.production.worker(second).get("name", "")) == "Wren" and str(World.production.worker(second).get("town", "")) != STORE,
			"two Wrens: the second settles as Wren in another town (%s)" % [ids])
	else:
		var fresh := ""
		for id: String in World.towns.residents(STORE):
			if id.begins_with("settled:") and id != first_id and not id.begins_with("settled:Isolde") and str(World.production.worker(id).get("origin", "")) == "settled" and id != former_id:
				fresh = id
		ids.append(fresh)
		_check(first_id == "settled:Wren" and wren_b.former.is_empty() and not fresh.is_empty() and str(World.production.worker(fresh).get("name", "")) != "Wren",
			"two Wrens, one town: the second settles as someone else (%s, %s), not his to ask back" % [fresh, World.production.worker(fresh).get("name", "")])
	# More, till a Wren lives in every town; then one more is someone else,
	# a fresh name, with no former entry.
	var wren_towns := {}
	for id: String in ids:
		wren_towns[str(World.production.worker(id).get("town", ""))] = true
	var fresh := ""
	for i in towns.size():
		var more := PlayerRecord.new()
		more.player_id = "rs-wren-%d" % i
		more.companion = a_wren.duplicate(true)
		var all_before := {}
		for town: String in towns:
			for id: String in World.towns.residents(town):
				all_before[id] = true
		if not _main._hand_companion_over(more):
			break
		var new_id := ""
		for town: String in towns:
			for id: String in World.towns.residents(town):
				if not all_before.has(id):
					new_id = id
		ids.append(new_id)
		if more.former.is_empty():
			fresh = new_id
			break
		wren_towns[str(World.production.worker(new_id).get("town", ""))] = true
	_check(wren_towns.size() == towns.size() and fresh.begins_with("settled:") and str(World.production.worker(fresh).get("name", "")) != "Wren",
		"a Wren in each of %d towns; then one more settles as someone else (%s, %s), not to be asked back" % [towns.size(), fresh, World.production.worker(fresh).get("name", "")])
	# One more resting with a worker of her own and a purse: moved to settle
	# as someone else, her purse comes with her (economy).
	var purse_wren := PlayerRecord.new()
	purse_wren.player_id = "rs-wren-purse"
	purse_wren.companion = a_wren.duplicate(true)
	World.towns.note_companion_in(STORE, "Wren", "cook", purse_wren.player_id)
	World.production.pay("companion:Wren", 7, "a test")
	World.production.set_loan("companion:Wren", 12.0, true)
	var known := {}
	for id: String in World.towns.residents(STORE):
		known[id] = true
	_check(_main._hand_companion_over(purse_wren) and World.production.worker("companion:Wren").is_empty(), "(a Wren with a purse handed over)")
	var paid := ""
	for id: String in World.towns.residents(STORE):
		if not known.has(id):
			paid = id
	ids.append(paid)
	_check(not paid.is_empty() and int(World.production.worker(paid).get("purse", 0)) >= 7 and not "companion:Wren" in World.towns.residents(STORE),
		"her purse comes with her (%s: %s)" % [paid, World.production.worker(paid).get("purse", 0)])
	_check(is_equal_approx(float(World.production.worker(paid).get("loan", 0.0)), 12.0) and bool(World.production.worker(paid).get("working_off", false)),
		"and her loan, never written off (%s, working it off %s)" % [World.production.worker(paid).get("loan", 0.0), World.production.worker(paid).get("working_off", false)])
	shown.clear()
	for town: String in towns:
		for id: String in World.towns.residents(town):
			var name := str(World.production.worker(id).get("name", ""))
			twice = twice or shown.has("%s/%s" % [town, name])
			shown["%s/%s" % [town, name]] = true
	_check(not twice, "no name shown twice in any town")
	# As it was.
	for id: String in ids + [former_id, "rs-ada", "rs-cy", "rs-pia", "rs-twin"] as Array[String]:
		if not World.production.worker(id).is_empty():
			World.towns.died(str(World.production.worker(id).get("town", STORE)), id, "a test ends")
	record.companion = kept
	record.companion.erase("resident")
	record.companion.erase("parted")
	record.former = kept_former
	_main.travel(Net.local_id, ROAD)
	_main.travel(Net.local_id, TOWN)
	pet = _companion()
	_check(pet != null, "(restored)")
	if pet != null:
		_settle(pet)


func _test_houses() -> void:
	print("\n== inside a building she knows it; out of doorways but to hold one in a fight (decision 391) ==")
	if World.zone.name != TOWN:
		_main.travel(Net.local_id, TOWN)
	var owner := _player()
	var pet := _companion()
	_check(owner != null and pet != null, "(a player and a companion in the town)")
	if owner == null or pet == null:
		return
	for entity in World.get_entities():
		if entity is Monster:
			World.damage(entity, 999)
	_settle(pet)
	pet.errand = {}
	pet.hp = pet.max_hp
	var door: Door = null
	for each: Door in World.get_doors():
		if Terrain.edge_cells(each.key) == [Vector2i(13, 3), Vector2i(13, 4)]:
			door = each
	_check(door != null and Companion.door_cells().has(Vector2i(13, 3)) and Companion.door_cells().has(Vector2i(13, 4)),
		"(the shed's door, its cells either side: %s)" % [Companion.door_cells().keys()])
	if door == null:
		return
	door.open = true
	# Inside: the building by name, and whose home.
	_put(owner, Vector2i(14, 1))
	_put(pet, Vector2i(13, 1))
	_check(pet.inside_words() == "You are inside a shed" and pet.where_words().begins_with("You are inside a shed")
		and pet.where_words(false).begins_with("You are inside a shed"), "in the shed: she is told so, not outdoors (%s)" % pet.where_words())
	_sync()
	var homed := ""
	for body: GridEntity in World.townsfolk():
		if (body as Resident).places.get("home") == Rect2i(9, 5, 3, 3):
			homed = (body as Resident).person
	_put(pet, Vector2i(10, 6))
	_check(pet.inside_words().begins_with("You are inside a small hut") and (homed.is_empty() or ("%s's home" % homed) in pet.inside_words()),
		"in the hut: a small hut, and whose home it is when a resident's (%s; %s)" % [pet.inside_words(), homed])
	# A look round inside, offered there and done.
	_put(pet, Vector2i(13, 2))
	var look := pet.can_do().filter(func(each: Dictionary) -> bool: return each["verb"] == "look_inside")
	_check(look.size() == 1 and "look round inside the shed" in str(look[0]["words"]), "inside, she can look round it: %s" % [pet.can_do().map(func(e: Dictionary) -> String: return e["words"])])
	_check("look_inside" in Companion._errand_verbs("i will check this shed for loot.") and "look" not in Companion._errand_verbs("i will check this shed for loot."),
		"\"check this shed for loot\" promises that look, not a look off somewhere")
	var kit := World.put_on_ground(World.items.mint("bandaging_kit", "built"), Vector2i(14, 3))
	if not look.is_empty():
		pet._start_errand(look[0], pet._serial)
	_step_until(func() -> bool: return pet.errand.is_empty(), 60)
	var narrated := pet._exchange.filter(func(turn: Dictionary) -> bool: return "You looked round inside the shed" in str(turn["text"]))
	_check(pet.errand.is_empty() and not narrated.is_empty() and "bandaging kit on the floor" in str(narrated.back()["text"]).to_lower(),
		"the look done, what she found is told to her voice: %s" % [narrated.back()["text"] if not narrated.is_empty() else pet._exchange.slice(-3)])
	World.take_from_ground(kit, 0)
	# She follows her player in, and never stops in the doorway.
	_settle(pet)
	_put(owner, Vector2i(14, 2))
	owner.facing = Vector2i(0, -1)
	_put(pet, Vector2i(11, 4))
	_step_until(func() -> bool: return SHED.has_point(pet.tile) and not Companion.door_cells().has(pet.tile) and pet.current_intent == Companion.Intent.FOLLOW, 80)
	for i in 20:
		World.step()
	_check(SHED.has_point(pet.tile) and not Companion.door_cells().has(pet.tile), "her player went in: she followed, inside and off the door's cells (%s)" % pet.tile)
	# Asked to step aside in the doorway (standing as told): off it, and she stays off it.
	_told_to_stay(pet)
	_put(owner, Vector2i(13, 5))
	owner.facing = Vector2i(0, -1)
	_put(pet, Vector2i(13, 4))
	pet.hold_tile = pet.tile
	var way := pet.can_do().filter(func(each: Dictionary) -> bool: return each["verb"] == "make_way")
	_check(way.size() == 1 and pet.can_do()[0]["verb"] == "make_way", "in the doorway, stepping out of the way is offered first (%s)" % [way])
	_check("make_way" in Companion._errand_verbs("i will step aside.") and "make_way" in Companion._errand_verbs("sorry, let me get out of your way."),
		"\"step aside\" and \"get out of your way\" promise it")
	if not way.is_empty():
		pet._start_errand(way[0], pet._serial)
	for i in 40:
		World.step()
	_check(pet.tile != Vector2i(13, 4) and not Companion.door_cells().has(pet.tile) and pet.hold_tile == pet.tile,
		"asked, she stepped off the doorway and holds there, not back in it (%s)" % pet.tile)
	# A bump moves her out of the way, never into a doorway.
	_settle(pet)
	_put(pet, Vector2i(5, 9))
	_put(owner, Vector2i(4, 9))
	owner.facing = Vector2i(1, 0)
	pet.bumped(Vector2i(1, 0))
	for i in 12:
		World.step()
	_check(pet.tile.y != 9 and not Companion.door_cells().has(pet.tile), "bumped, she stepped aside, off her player's way (%s)" % pet.tile)
	# A fight: her player inside, an imp coming to the door: she holds it, and leaves it after.
	_settle(pet)
	_put(owner, Vector2i(14, 1))
	_put(pet, Vector2i(14, 2))
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "HouseImp%d" % World.tick, "tile": Vector2i(12, 5)}) as Monster
	imp.sight_range = 0  # It stays where it is: the hold is hers, not the fight's.
	var offered := pet.can_do().filter(func(each: Dictionary) -> bool: return each["verb"] == "hold_door")
	_check(offered.size() == 1 and offered[0]["cell"] == Vector2i(13, 3), "an imp near the door, her player inside: holding the door is offered (%s)" % [offered])
	_step_until(func() -> bool: return pet.tile == Vector2i(13, 3), 40)
	_check(pet.tile == Vector2i(13, 3), "guarding, she takes the door's inside cell herself (%s)" % pet.tile)
	World.damage(imp, 999)
	for i in 40:
		World.step()
	_check(not Companion.door_cells().has(pet.tile), "the imp down, she steps off the door (%s)" % pet.tile)
	if is_instance_valid(imp) and imp.spawned:
		World.despawn(imp)
	for body: GridEntity in World.townsfolk():
		(body as Resident)._hide_until = -1  # They saw the imp; the tests after are of quiet days.
	_put(owner, Vector2i(2, 2))
	for i in 3:
		World.step()
	# A friend and a threat in sight in one moment: the threat told last, as the danger (228 amended).
	var friends := pet.friends_seen()
	if friends.is_empty():
		# None in sight from here: she goes to stand by one of the town's people.
		for body: GridEntity in World.townsfolk():
			for offset: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var at := body.tile + offset
				var beside := at + offset.sign()
				if friends.is_empty() and World.is_free(at) and World.is_free(beside) and World.has_line_of_sight(at, body.tile):
					_put(pet, at)
					_put(owner, beside)
					pet._seen_cells_tick = -1
					if pet.friends_seen().has(body):
						friends = [body]
	if friends.is_empty():
		_check(false, "a resident in her sight for the threat-leads case")
		return
	var spot := Vector2i(-1, -1)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var at := pet.tile + Vector2i(dx, dy)
			var away := mini(World.distance(pet.tile, at), World.distance(owner.tile, at))
			if spot == Vector2i(-1, -1) and away > Companion.COMBAT_RANGE and World.distance(pet.tile, at) <= 6 \
					and World.is_free(at) and World.has_line_of_sight(pet.tile, at):
				spot = at
	var lurker := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "LurkImp%d" % World.tick, "tile": spot}) as Monster
	lurker.sight_range = 0
	pet._known_friends.erase(friends[0].get_instance_id())
	pet._known_hostiles.erase(lurker.get_instance_id())
	pet._was_in_fight = false
	World.step()
	var told: Array = pet._exchange.slice(-3).map(func(turn: Dictionary) -> String: return str(turn["text"]))
	_check(told.size() == 3 and "came into sight" in told[0] and "came into sight" in told[1] and "is the danger here" in told[2]
		and pet.refer(lurker, true).to_lower() in told[1].to_lower(), "the friend told first, the imp last, named the danger (%s)" % [told])
	World.despawn(lurker)
	for body: GridEntity in World.townsfolk():
		(body as Resident)._hide_until = -1
	for i in 3:
		World.step()


func _test_bodies_only_near() -> void:
	print("
== a town's residents have bodies only while someone is near; out of play while none (decision 355) ==")
	var recall: int = _main.recall_tiles
	var retire: int = _main.retire_tiles
	_main.recall_tiles = 4
	_main.retire_tiles = 6
	World.towns.note_rescue(STORE, "rs-near", "Nell", "cook")
	var player := _player()
	var pet := _companion()
	_put(player, Vector2i(26, 17))
	_put(pet, Vector2i(27, 17))
	_sync()
	_check(World.townsfolk().is_empty(), "everyone 20 and more cells off the store: no bodies (%s)" % [World.townsfolk().map(
		func(body: GridEntity) -> String: return "%s %s %s" % [(body as Resident).worker_id, body.tile, Resident.Doing.keys()[(body as Resident).doing]])])
	_check(not World.towns.in_play.call(STORE), "and the town is not in play: a raid takes its people off the record")
	_put(player, Vector2i(8, 3))
	_sync()
	_check(not World.townsfolk().is_empty() and World.towns.in_play.call(STORE), "the player 3 cells off: bodies, and in play (%d)" % World.townsfolk().size())
	_put(player, Vector2i(10, 3))
	_sync()
	_check(not World.townsfolk().is_empty() and World.towns.in_play.call(STORE), "5 off, between the two: kept")
	_put(player, Vector2i(26, 17))
	_sync()
	_check(World.townsfolk().is_empty() and not World.towns.in_play.call(STORE), "far again: gone, and out of play")
	_check(World.towns.residents(STORE).has("rs-near"), "still the town's: only the body went, not her")
	_main.recall_tiles = recall
	_main.retire_tiles = retire
	_put(player, Vector2i(2, 2))
	_sync()



## A level-placed captive (decision 518): the road level's camp holds a
## carpenter's daughter of the town from the start.
func _test_placed_captive() -> void:
	print("\n== a level-placed captive: a camp's holds, found or minted with kin, taken as a raid takes (decision 518) ==")
	var camp := ROAD + "/camp"
	_check(not _main._placed_captives.has(camp), "at boot the town had nobody to be kin to: the hold waited")
	_check(_main._place_captives(_main._world_map) == 1, "the next pass, the town peopled, places it")
	var held: Array = World.towns.captives(STORE).filter(func(each: Dictionary) -> bool: return str(each.get("held_by", "")) == camp)
	_check(held.size() == 1 and str(held[0].get("name", "")) == "Tilda" and str(held[0].get("by", "")) == "goblins", "the camp holds Tilda of the town: %s" % [held])
	if held.is_empty():
		return
	var who := str(held[0]["id"])
	var worker := World.production.worker(who)
	_check(bool(worker.get("away", false)) and str(worker.get("origin", "")) == "placed" and who not in World.towns.residents(STORE), "minted into the town with origin placed, away, off the roster")
	var card := Townsfolk.card_of(World.production, who)
	var kin: Dictionary = card.get("kin", {})
	_check(kin.has("rs-folk00") and str(kin["rs-folk00"]) == "parent and child" and str(card.get("traits", {}).get("pronoun", "")) == "she", "kin to the first carpenter by id, a daughter: %s" % [kin])
	var father := Townsfolk.card_of(World.production, "rs-folk00")
	var father_facts: Array = father.get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	var raiders := ResidentCard.faction_name("goblins")
	_check("Tilda is Folk0's daughter." in father_facts and "Tilda, his daughter, was carried off by %s before you came; they hold her at their camp." % raiders in father_facts,
		"his card: the kinship and the loss, no raid and no date: %s" % [father_facts.slice(-2)])
	var her_facts: Array = card.get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	_check("Tilda was carried off by %s; they hold her at their camp." % raiders in her_facts, "her own card: %s" % [her_facts.back()])
	World.production.set_away("rs-folk00", false)
	var plea := Offers.of("rs-folk00", Net.player_id)
	var rescue: Array = plea.filter(func(o: Dictionary) -> bool: return str(o.get("what", {}).get("captive", "")) == who)
	_check(rescue.size() == 1 and str(rescue[0].get("title", "")) == "Bring Tilda home" and str(rescue[0].get("what", {}).get("held_by", "")) == camp and str(rescue[0].get("words", "")).contains(raiders),
		"the kin's rescue commission at the counter, 331's, unchanged: %s" % [rescue.map(func(o: Dictionary) -> String: return str(o.get("words", "")))])
	World.production.set_away("rs-folk00", true)
	var before: int = World.towns.captives(STORE).size()
	_check(_main._place_captives(_main._world_map) == 0 and World.towns.captives(STORE).size() == before, "placed once: a second pass places nothing")
	_check(World.holdings.take(camp, Factions.NOBODY), "(the camp falls)")
	_check(who in World.towns.residents(STORE) and not bool(World.production.worker(who).get("away", false)), "its fall brings her home, a resident again")
	var home_facts: Array = Townsfolk.card_of(World.production, who).get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	_check(home_facts.back() == "Tilda came home from %s." % raiders, "and her card says so: %s" % [home_facts.back()])
	_check(_main._place_captives(_main._world_map) == 0, "a fallen camp holds nobody: nothing placed again")
	var gone: Array[String] = [camp]
	_check(_main._place_captives(_main._world_map, gone) == 0 and not _main._placed_captives.has(camp), "a camp gone from the levels is forgotten")
	_check(World.towns.died(STORE, who, "the test's end"), "(Tilda out of the town again, so the later tests see the roster they expect)")


## Aldous's secrets (decision 546, npc's side, part 3): lore's crypt rows,
## told to a player he trusts and to nobody else; Main marks who was told.
func _test_crypt_secrets() -> void:
	print("\n== the crypt's secrets: Aldous knows the founding and the alms, tells one he trusts, and Main marks them told (decision 546, npc's side, part 3) ==")
	Lore.reload()
	var ids := func(knower: String) -> Array: return Lore.known_by(knower).map(func(f: Dictionary) -> String: return str(f["id"]))
	_check("crypt.founders" in ids.call("priest") and "crypt.alms_down" in ids.call("priest") and "crypt.pip_carries" in ids.call("priest") and not "crypt.draugr_bargains" in ids.call("priest"),
		"the priest knows the founding, the alms and Pip's errand, not the draugr's bargain: %s" % [ids.call("priest").filter(func(id: String) -> bool: return id.begins_with("crypt."))])
	_check("crypt.alms_down" in ids.call("acolyte") and "crypt.pip_carries" in ids.call("acolyte") and not "crypt.founders" in ids.call("acolyte") and "crypt.pip_carries" in ids.call("pip") and "crypt.draugr_bargains" in ids.call("draugr"),
		"the acolyte, Pip and the draugr know their rows")
	_check("crypt.keep_away" in ids.call("townsfolk") and not "crypt.founders" in ids.call("townsfolk") and Lore.known_by("priest").filter(func(f: Dictionary) -> bool: return str(f["id"]) == "crypt.founders")[0]["secret"] == true,
		"the town keeps away and knows no more; a secret is marked so")
	var priest := "priest:" + STORE
	if World.production.worker(priest).is_empty():
		World.production.add_worker(priest, "Aldous", ["priest"], STORE, "appointed")
	var told: Array = []
	Offers.ctx["secret_told"] = func(player_id: String, fact_id: String) -> void: told.append([player_id, fact_id])
	var voice := Resident.new()
	voice.worker_id = priest
	voice.person = "Aldous"
	voice.trade = "priest"
	voice.town = STORE
	voice.asked_by = "p-stranger"
	var founders := "The town's first folk moved the old dead down to make room for their own, the oldest as far down as they dared go."
	_check(not founders in voice.world_facts() and told.is_empty(), "a stranger is told no secret")
	var card := Townsfolk.card_of(World.production, priest)
	Standing.bump(card, "p-friend", Standing.setting("trusted"), "brought the sick home", World.production.now())
	World.production.set_card(priest, card)
	voice.asked_by = "p-friend"
	var facts := voice.world_facts()
	# Which secrets fit the budget is lore's data (six of Aldous's are 634 characters against 600): what
	# holds whatever the data is that each told is a secret in the words, and each secret in the words told.
	var secret_text := {}
	for fact: Dictionary in Lore.known_by("priest"):
		if bool(fact.get("secret", false)):
			secret_text[str(fact["id"])] = str(fact["text"]).strip_edges()
	var told_ids: Array = told.filter(func(t: Array) -> bool: return t[0] == "p-friend").map(func(t: Array) -> String: return str(t[1]))
	var in_words: Array = secret_text.keys().filter(func(id: String) -> bool: return facts.any(func(line: String) -> bool: return line.contains(secret_text[id])))
	_check(not told_ids.is_empty() and told_ids.all(func(id: String) -> bool: return id in in_words) and in_words.all(func(id: String) -> bool: return id in told_ids),
		"one he trusts is told, and Main hears which: each told a secret in the words, each in the words told (%s)" % [told_ids])
	told.clear()
	var on_crypt := voice.world_facts(Resident.asked_topics("What do you know of the crypt?"))
	_check(founders in on_crypt and told.any(func(t: Array) -> bool: return t[0] == "p-friend" and t[1] == "crypt.founders"),
		"asked of the crypt, its founding is told and Main hears it (%s)" % [told])
	_check(voice.world_facts() == facts, "asked the same twice, the same words: ties keep lore's order")
	_test_asked_first(voice, founders)
	# A kept secret (615, npc's side; lore's kept_by ["pip"] on pip.paid_silence and crypt.pip_carries): Pip's
	# body, an acolyte by trade and the runner by his card, speaks by the person knower too; what is kept never
	# enters his words, even to one he trusts; the stance line stands in its place; Main hears nothing told.
	var runner := "runner:" + STORE
	if World.production.worker(runner).is_empty():
		World.production.add_worker(runner, "Pip", ["acolyte"], STORE, "settled")
	var pip_card := Townsfolk.card_of(World.production, runner)
	pip_card["runner"] = true
	Standing.bump(pip_card, "p-friend", Standing.setting("trusted"), "brought the sick home", World.production.now())
	World.production.set_card(runner, pip_card)
	var pip := Resident.new()
	pip.worker_id = runner
	pip.person = "Pip"
	pip.trade = "acolyte"
	pip.town = STORE
	pip.asked_by = "p-friend"
	told.clear()
	var pip_facts := pip.world_facts()
	var leaked := pip_facts.any(func(line: String) -> bool: return line.contains("Pip carries the temple's offering") or line.contains("keep what he sees to himself") or line.contains("holy knight"))
	_check(not leaked and Resident.KEPT_LINE in pip_facts and not told.any(func(t: Array) -> bool: return t[1] in ["crypt.pip_carries", "pip.paid_silence"]),
		"Pip keeps what he is paid to keep: no kept fact in his words, the stance line in their place, nothing told: %s / %s" % [pip_facts, told])
	pip.free()
	World.production.remove_worker(runner)  # Not a resident of this town for the tests after.
	# A secret the budget cuts is not reported told (546 amended; lore's old gods filled his budget).
	var days: Dictionary = Townsfolk.days()
	var had_chars: Variant = days.get("lore_chars")
	days["lore_chars"] = {voice.hidden_type(): 1}
	told.clear()
	var squeezed := voice.world_facts()
	_check(squeezed.size() == 1 and squeezed[0] == Resident.relic_line(_main.barrow_knight()) and told.is_empty(), "a budget too small for any secret: none said, none reported told (%s / %s)" % [squeezed, told])
	if had_chars == null:
		days.erase("lore_chars")
	else:
		days["lore_chars"] = had_chars
	voice.asked_by = ""
	_check(not founders in voice.world_facts(), "spoken to by nobody in particular: no secret")
	Offers.ctx.erase("secret_told")
	voice.free()
	_main._secret_told("p-friend", "crypt.founders")
	_main._secret_told("p-other", "star_fall.age")
	_check(bool(_main._crypt_told.get("p-friend", false)) and not _main._crypt_told.has("p-other"), "Main marks the crypt's secrets told, no other")
	_main._secret_told("p-other", "old_gods.war")
	_check(bool(_main._crypt_told.get("p-other", false)), "and the old gods' (lore's old_gods.*), the same secret's deeper why")
	_main._crypt_told.clear()


## A route as a few long legs (853 amended (6), Jeff's "walking looks like skipping": 47% of a day's
## resident steps turned): World.legs_path keeps find_path's ends, never more steps nor diagonals, each
## step a king's move, and turns no more often; on open ground, one turn at most.
func _test_legs() -> void:
	print("
== a route as a few long legs, not a staircase (853 amended (6)) ==")
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	var turns := func(from: Vector2i, cells: Array[Vector2i]) -> int:
		var count := 0
		var at := from
		var last := Vector2i.ZERO
		for cell in cells:
			var way := cell - at
			if last != Vector2i.ZERO and way != last:
				count += 1
			last = way
			at = cell
		return count
	var diagonals := func(from: Vector2i, cells: Array[Vector2i]) -> int:
		var count := 0
		var at := from
		for cell in cells:
			if cell.x != at.x and cell.y != at.y:
				count += 1
			at = cell
		return count
	var kings := func(from: Vector2i, cells: Array[Vector2i]) -> bool:
		var at := from
		for cell in cells:
			if maxi(absi(cell.x - at.x), absi(cell.y - at.y)) != 1 or not World.is_walkable(cell):
				return false
			at = cell
		return true
	var tried := 0
	var before := 0
	var after := 0
	var steps := 0
	var held := true
	for pair: Array in [[Vector2i(-4, -3), Vector2i(4, 1)], [Vector2i(-3, 3), Vector2i(3, -2)], [Vector2i(0, -4), Vector2i(2, 4)], [Vector2i(-4, 0), Vector2i(4, 3)]]:
		var a: Vector2i = _main._nearest_free(store + pair[0])
		var b: Vector2i = _main._nearest_free(store + pair[1])
		var path := World.find_path(a, b, false, null, Resident.RESIDENT_SEARCH_TILES)
		if path.size() < 3:
			continue
		tried += 1
		var legs := World.legs_path(a, path, b)
		held = held and legs.size() <= path.size() and legs.back() == b and kings.call(a, legs) and diagonals.call(a, legs) <= diagonals.call(a, path) 			and turns.call(a, legs) <= turns.call(a, path)
		before += turns.call(a, path)
		after += turns.call(a, legs)
		steps += legs.size()
	_check(tried > 0 and held, "the legs keep the ends, never more steps or diagonals, king's moves, no more turns (%d routes)" % tried)
	_check(after < before or before == 0, "fewer turns: %d before, %d after, over %d steps" % [before, after, steps])


## What was asked goes first (853 amended (4), lore's audit: every opening the same top-weighted facts):
## a reorder of what it would say to that player anyway, never a fact more; a secret stays untold to a
## player it does not trust however plainly the line names it (the coordinator's check).
func _test_asked_first(voice: Resident, founders: String) -> void:
	print("
== asked first: the facts about what the player asked open the words, no fact more ==")
	var crypt := Resident.asked_topics("What do you know of the crypt? Does Pip go down there?")
	var wolves := Resident.asked_topics("Seen any wolves about?")
	_check("crypt" in crypt and "pip" in crypt and wolves.has("wolf") and Resident.asked_topics("Good morning.").is_empty(),
		"the topics a line names, plurals too (%s, %s)" % [crypt, wolves])
	# A line as its fact's text: a rumour's "It is said that" off, in small letters.
	var bare := func(line: String) -> String: return line.trim_prefix("It is said that ").to_lower()
	var texts := func(facts: Array) -> Array: return facts.map(func(f: Dictionary) -> String: return str(f["text"]).strip_edges().to_lower())
	# Lore's own text by its id (lore: 832 rewrote it; a string kept here would pass the not-in checks unseen).
	var carries_of := Lore.known_by("priest").filter(func(f: Dictionary) -> bool: return str(f["id"]) == "crypt.pip_carries")
	var carries := str(carries_of[0]["text"]).strip_edges() if not carries_of.is_empty() else ""
	_check(not carries.is_empty() and not founders.is_empty(), "lore's crypt secrets are there to test (%s)" % carries)
	var was := voice.asked_by
	voice.asked_by = "p-stranger"
	var plain := voice.world_facts()
	var asked := voice.world_facts(crypt)
	var about_crypt: Array = texts.call(voice._facts_known(crypt).filter(func(f: Dictionary) -> bool: return not bool(f.get("secret", false))))
	var everything: Array = texts.call(voice._facts_known())
	_check(not about_crypt.is_empty() and bare.call(asked[0]) in about_crypt, "a stranger asking of the crypt: a crypt fact opens (%s)" % [asked.slice(0, 2)])
	_check(not carries in asked and not founders in asked and not carries in plain,
		"asked of the crypt and Pip, not trusted: no secret, however plainly named (%s)" % [asked])
	# The town's memory follows the facts in the same budget: shorter facts asked first leave room for a
	# remembered line the plain words had no room for, and that is no fact more.
	var memory_log: Variant = Offers._call(Offers.ctx, "memory", [voice.town]) if Offers.ctx.has("memory") and not voice.town.is_empty() else null
	var remembered: Array = TownMemory.remembered(memory_log) if memory_log is Array else []
	var more: Array = asked.filter(func(line: String) -> bool: return not (line in plain or bare.call(line) in everything or line in remembered))
	_check(more.is_empty(), "no fact more than it would say anyway (%s)" % [more])
	voice.asked_by = "p-friend"
	var trusted := voice.world_facts(crypt)
	_check(founders in trusted and carries in trusted, "asked and trusted: the crypt's secrets told (%s)" % [trusted.slice(0, 3)])
	voice.asked_by = was
	# A hunter asked of wolves (lore's survey case): a wolf's fact opens, not the top-weighted ones.
	var hunter := Resident.new()
	hunter.worker_id = "hunter-asked"
	hunter.person = "Agnes"
	hunter.trade = "hunter"
	hunter.town = STORE
	var opening := hunter.world_facts()
	var wolf_first := hunter.world_facts(wolves)
	var of_wolves: Array = texts.call(hunter._facts_known(wolves))
	_check(not of_wolves.is_empty() and bare.call(wolf_first[0]) in of_wolves,
		"a hunter asked of wolves opens with a wolf's fact (%s; unasked: %s)" % [wolf_first.slice(0, 1), opening.slice(0, 1)])
	hunter.free()


## The words said and one clause of how (336 amended; Jeff's play on

## v0.1.160): the model's stage direction round the words never reaches a
## bubble; it becomes a third-person aside, or nothing.
func _test_aloud() -> void:
	print("\n== the voice: the words said in the bubble, the model's narration turned to one third-person clause beside them, or dropped (336 amended) ==")
	var cases := [
		["You nod, your voice steady despite the rain. \"Jeff, I've been meaning to thank you for the food you brought last time. It was kind of you.\"", "Aldous",
			"Jeff, I've been meaning to thank you for the food you brought last time. It was kind of you.", "his voice steady despite the rain", "Aldous's line from the box: the quoted words, both sentences; the voice clause over a bare nod"],
		["You look up from your workbench, your voice low and careful. \"I owe the town 29 gold.\"", "Snagfin",
			"I owe the town 29 gold.", "looking up from his workbench, low and careful", "Snagfin's line from the box: a gesture with its place joins the voice within eight words"],
		["You look up from the long bench by the door, your voice low. \"Aye.\"", "Snagfin", "Aye.", "his voice low", "over eight words joined: the voice clause alone"],
		["You've got a better trade than me, at least. What's the town needing most?", "Pip", "You've got a better trade than me, at least. What's the town needing most?", "", "real speech beginning with You is kept whole, no aside"],
		["You look tired, friend. Sit a while.", "Bea", "You look tired, friend. Sit a while.", "", "\"You look tired\" is speech, not a look up from the bench"],
		["*nods* Aye, the well is low.", "Bea", "Aye, the well is low.", "nodding", "an asterisked action becomes the aside"],
		["(sighs) It is what it is. You shrug. We manage.", "Bea", "It is what it is. We manage.", "sighing", "a bracketed action first, a shrug mid-line out of the speech, the rest joined"],
		["You nod and say nothing more.", "Bea", "", "nodding", "narration alone leaves no words: not said"],
		["“Aye, the smith owes me.” You turn back to the fire.", "Bea", "Aye, the smith owes me.", "turning back to the fire", "curly quotes count; a gesture after the quote"],
		["Bea says: \"You turn to go. Stay, the night is cold.\"", "Bea", "Stay, the night is cold.", "", "the own-name lead cut first; a turn to go is movement, no aside"],
		["You smile. \"Come in.\" Aldous's voice is warm.", "Aldous", "Come in.", "his voice is warm", "the speaker's name turned to the pronoun, never in the aside"],
		["I know little of him. He came by the east road. Ask the lawspeaker.", "Bea", "I know little of him. He came by the east road.", "", "two sentences still, after the filter"],
	]
	for each: Array in cases:
		var got := Resident.spoken(str(each[0]), str(each[1]), "his")
		_check(str(got["say"]) == str(each[2]) and str(got["aside"]) == str(each[3]), "%s: \"%s\" + \"%s\"" % [each[4], got["say"], got["aside"]])


## Talk with no panel (decision 536): a kin's plea spoken back word for
## word when asked for work, standing, taken by a yes; the mind for the rest.
func _test_offer_words() -> void:
	print("\n== talk with no panel: asked for work, the plea is spoken as it is written and a yes takes it (decision 536) ==")
	var rules := Townsfolk.rules().duplicate(true)
	rules["sick"] = {"chance": 0.0, "winter": 1, "hungry": 1, "old": 1, "days": 5, "death_old": 0.0, "visit_hours": 2, "kinds": ["a cough"]}
	Townsfolk.use_rules(rules)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	for id: String in ["rs-bram", "rs-snag", "rs-law"]:
		World.production.set_away(id, true)
	var hut: String = _main._healers_hut_of(STORE)
	if not hut.is_empty():
		World.production.set_away("medicine_man:" + hut, true)  # Away: the plea is to walk the sick one to the hut.
	World.production.set_away("rs-folk11", false)
	var kin := Townsfolk.card_of(World.production, "rs-folk11")
	kin["kin"] = {"rs-folk10": "sister or brother"}
	kin["asks"] = []
	World.production.set_card("rs-folk11", kin)
	var sick := Townsfolk.card_of(World.production, "rs-folk10")
	sick["kin"] = {"rs-folk11": "sister or brother"}
	World.production.set_card("rs-folk10", sick)
	Townsfolk._set_sickness(World.production, "rs-folk10", {"since": Townsfolk.day_of(World.steps), "kind": "a cough", "treated": -1, "cured_by": ""})
	DayNight.set_hour(11.0)
	_sync()
	var body := _body("rs-folk11")
	var player := _player()
	var plea: Array = Offers.of("rs-folk11", Net.player_id).filter(func(o: Dictionary) -> bool: return str(o.get("kind", "")) == Offers.PLEA and not bool(o.get("open", false)))
	_check(body != null and player != null and not hut.is_empty() and plea.size() == 1, "(Folk11 stands in the town with a plea for Folk10: %s)" % [plea.map(func(o: Dictionary) -> String: return str(o.get("title", "")))])
	if body == null or player == null or hut.is_empty() or plea.is_empty():
		return
	_put(player, _main._nearest_free(body.tile + Vector2i(1, 0)))
	# A hail due to the player standing by (HAIL_CHECK_TICKS) lands before the mind is made and the ask put: after
	# it, the hail's plea went to the mind and the ask fell (566 amended, phase 2: nineteen steps more in an
	# earlier case moved the hail tick past the ask).
	for i in Main.HAIL_CHECK_TICKS + 1:
		World.step()
	_put(player, _main._nearest_free(body.tile + Vector2i(1, 0)))
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	_main._chat_tick.clear()
	_main._player_said(player, "Any work for me?")
	World.step()
	var standing: Dictionary = _main._standing.get(Net.player_id, {})
	_check(mind.asks.is_empty() and str(standing.get("id", "")) == str(plea[0]["id"]) and str(standing.get("title", "")) == str(plea[0]["title"]),
		"asked for work: no mind asked, the plea spoken stands: %s" % [standing.get("title", "")])
	_main._chat_tick.clear()
	_main._player_said(player, "Is the kitchen busy?")
	World.step()
	_check(mind.asks.size() == 1 and _main._standing.has(Net.player_id), "a line of the player's own goes to the mind; the plea still stands")
	_main._chat_tick.clear()
	_main._player_said(player, "Yes, I'll take it.")
	World.step()
	var open: Array = Offers.of("rs-folk11", Net.player_id).filter(func(o: Dictionary) -> bool: return bool(o.get("open", false)) and str(o.get("id", "")) == str(plea[0]["id"]))
	_check(mind.asks.size() == 1 and open.size() == 1 and not _main._standing.has(Net.player_id), "a yes takes it through the accept path: the plea is theirs, open, and nothing stands")
	_main._chat_tick.clear()
	_main._player_said(player, "Yes")
	World.step()
	_check(mind.asks.size() == 2, "a yes with nothing standing is a line like any other: the mind's")
	_main._chat_tick.clear()
	_main._player_said(player, "What's the news?")
	World.step()
	_check(mind.asks.size() == 3 or _main._standing.has(Net.player_id), "news: a rumour spoken if they hold one, else the mind")
	_main._standing.clear()
	_main._resident_mind = null
	World.production.set_away("rs-folk11", true)
	Townsfolk._set_sickness(World.production, "rs-folk10", {})
	_sync()


## A monster that talks (decision 546, npc's side; the draugr, 548): its
## first words stand unasked, an amount said takes them, a bare yes does not.
func _test_monster_talk() -> void:
	print("\n== a monster that talks: the deal spoken unasked and standing, taken by an amount said, never by a bare yes (decision 546, npc's side) ==")
	# The town's folk away while he talks: a resident sync falling on one of
	# these steps would put one in earshot, and the line would go to them.
	var homed: Array[String] = []
	for who: String in World.towns.residents(STORE):
		if not bool(World.production.worker(who).get("away", false)):
			World.production.set_away(who, true)
			homed.append(who)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	var player := _player()
	var talker := _main._spawn({"script": "res://tests/talker_stub.gd", "shape": "capsule", "name": "Draugr", "tile": _main._nearest_free(player.tile + Vector2i(2, 0))}) as Monster
	_check(talker != null and talker.talks and _main._talkers.has(talker.get_instance_id()), "(a talking monster spawned and hooked)")
	if talker == null:
		return
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	_main._standing.clear()
	talker.offer_spoken.emit(Net.player_id, talker.offers_for(Net.player_id)[0])
	var standing: Dictionary = _main._standing.get(Net.player_id, {})
	_check(str(standing.get("worker", "")) == String(talker.get_path()) and str(standing.get("title", "")) == "Face the draugr", "he talks first: his deal stands, keyed by his path: %s" % [standing.get("title", "")])
	_main._chat_tick.clear()
	_main._player_said(player, "Yes.")
	World.step()
	_check(talker.got == [0] and _main._standing.has(Net.player_id) and mind.asks.is_empty(), "a bare yes reaches him with no gold: his own refusal, and the deal still stands (no resident mind): %s" % [talker.got])
	World.economy.add_gold(Net.player_id, 30 - World.economy.gold(Net.player_id), "the test")  # 30 exactly: under his 40.
	_main._chat_tick.clear()
	_main._player_said(player, "give 40")
	World.step()
	_check(talker.got == [0] and _main._standing.has(Net.player_id), "over the purse: refused by Main, he is not asked: %s" % [talker.got])
	_main._chat_tick.clear()
	_main._player_said(player, "Draugr, here is 16")
	World.step()
	_check(talker.got == [0, 16] and talker.pact and not _main._standing.has(Net.player_id), "an amount said reaches accept_offer with it; ok, nothing stands: %s" % [talker.got])
	_main._chat_tick.clear()
	_main._player_said(player, "Any work for me?")
	World.step()
	_check(not _main._standing.has(Net.player_id), "with a pact on he offers nothing: nothing stands")
	talker.pact = false
	_main._chat_tick.clear()
	_main._player_said(player, "Any work for me?")
	World.step()
	_check(_main._standing.has(Net.player_id), "asked, he speaks the deal again and it stands")
	talker.offer_withdrawn.emit(Net.player_id)
	_check(not _main._standing.has(Net.player_id), "withdrawn from his side: nothing stands")
	# E on him (decision 629): the greet command with his path speaks his deal and it stands; ui's button is
	# accept_offer with his deal id and the gold, routed to him with the purse check; nothing standing on ok.
	var heard: Array[String] = []
	var ear := func(kind: String, data: Dictionary) -> void:
		if kind == "offers" and str(data.get("entity", "")) == String(talker.get_path()):
			heard.append("offers:%d" % (data.get("offers", []) as Array).size())
	Net.message_received.connect(ear)
	_main._on_command(player, "greet", {"resident": str(talker.get_path())})
	_check(_main._standing.get(Net.player_id, {}).get("title", "") == "Face the draugr", "E on him: his deal spoken by the greet command, standing (%s)" % [_main._standing.get(Net.player_id, {}).get("title", "")])
	var deal_id: String = talker.offers_for(Net.player_id)[0]["id"]
	talker.got.clear()
	_main._on_command(player, "offer", {"id": deal_id, "gold": 40})
	_check(talker.got.is_empty() and _main._standing.has(Net.player_id), "the button over the purse: Main refuses, he is not asked (%s)" % [talker.got])
	_main._on_command(player, "offer", {"id": deal_id, "gold": 16})
	_check(talker.got == [16] and talker.pact and not _main._standing.has(Net.player_id) and heard.has("offers:0"), "the button with 16: his accept_offer, the pact struck, nothing stands, his offers sent again empty (%s / %s)" % [talker.got, heard])
	_main._on_command(player, "greet", {"resident": str(talker.get_path())})
	_check(not _main._standing.has(Net.player_id) and heard.count("offers:0") >= 2, "E with a pact on: nothing spoken, the empty offers sent (%s)" % [heard])
	# Nothing standing (629 amended; Jeff: "yes didn't do anything"): a bare yes is asked for the sum and his
	# deal stands; a sum goes to his first deal; a pact on, his words that nothing stands; never silence.
	var spoken: Array[String] = []
	var mouth := func(kind: String, data: Dictionary) -> void:
		if kind == "speech" and str(data.get("entity", "")) == String(talker.get_path()):
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(mouth)
	_main._chat_tick.clear()
	_main._player_said(player, "yes")
	World.step()
	_check(spoken.has(Main.NOTHING_STANDS) and not _main._standing.has(Net.player_id), "a pact on, a yes with nothing standing: his words, nothing stands (%s)" % [spoken])
	talker.pact = false
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)  # The sync spawned a townsperson meanwhile, who would be addressed first.
	spoken.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Yes.")  # Unnamed: a yes is read only at the line's start; he is the only one in earshot.
	World.step()
	_check(spoken.has(Main.YES_TO_WHAT) and str(_main._standing.get(Net.player_id, {}).get("title", "")) == "Face the draugr" and mind.asks.is_empty(),
		"a bare yes with nothing standing: asked for the sum, his deal standing, no mind asked (%s)" % [spoken])
	_main._standing.erase(Net.player_id)
	talker.got.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Draugr, here is 16")
	World.step()
	_check(talker.got == [16] and talker.pact and not _main._standing.has(Net.player_id), "a sum with nothing standing: his first deal taken with it (%s)" % [talker.got])
	# A deal paid for already (548 amended; Jeff: "as long as you paid once you get unlimited attempts"): his free
	# offer is taken by a bare yes with nothing standing, and by a sum said, with no gold either way.
	talker.pact = false
	talker.paid = true
	talker.got.clear()
	var purse := World.gold_of(Net.player_id)
	spoken.clear()
	_main._standing.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Yes.")
	World.step()
	_check(talker.got == [0] and talker.pact and World.gold_of(Net.player_id) == purse and not spoken.has(Main.YES_TO_WHAT),
		"paid already: a bare yes takes his free deal, no gold asked or taken (%s, purse %d)" % [talker.got, World.gold_of(Net.player_id)])
	talker.pact = false
	talker.got.clear()
	_main._chat_tick.clear()
	_main._player_said(player, "Draugr, here is 16")
	World.step()
	_check(talker.got == [0] and World.gold_of(Net.player_id) == purse, "and a sum said to it reaches him as no gold (%s)" % [talker.got])
	talker.paid = false
	# The record (548 amended): Main keeps the payer's deal on their record through World's two hooks, by the zone
	# after the barrow's redesign; it saves and loads with the record, and a win erases it.
	var record: PlayerRecord = _main._records.get(Net.player_id)
	_check(record != null and World.paid_deal.is_valid() and World.deal_paid.is_valid() and World.paid_deal.call(Net.player_id, "barrow_deep").is_empty(),
		"(Main sets World's two hooks; nothing paid yet)")
	World.deal_paid.call(Net.player_id, "barrow_lair", "normal")
	var paid_deal: Dictionary = World.paid_deal.call(Net.player_id, "barrow_deep")
	_check(paid_deal.get("level") == "normal" and int(paid_deal.get("paid_step", -1)) == World.steps and record.paid_deals.keys() == ["barrow_deep"]
		and World.paid_deal.call(Net.player_id, "barrow_lair") == paid_deal, "paid in his old zone: kept by the zone after the redesign, read from either (%s)" % [record.paid_deals])
	World.deal_paid.call(Net.player_id, "barrow_deep", "legendary")
	_check(World.paid_deal.call(Net.player_id, "barrow_deep").get("level") == "normal", "a level that is no deal's is not kept")
	var loaded := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(loaded.paid_deals == record.paid_deals, "it saves and loads with the record (%s)" % [loaded.paid_deals])
	var bad := record.to_dict()
	bad["paid_deals"] = {"barrow_deep": {"level": "nonsense"}, "x": 3}
	_check(PlayerRecord.from_dict(bad).paid_deals.is_empty(), "a saved entry that is no deal is dropped on load")
	World.deal_paid.call(Net.player_id, "barrow_deep", "")
	_check(record.paid_deals.is_empty() and World.paid_deal.call("nobody", "barrow_deep").is_empty(), "won: erased; a player with no record has none")
	Net.message_received.disconnect(mouth)
	Net.message_received.disconnect(ear)
	talker.pact = false
	_main._resident_mind = null
	World.despawn(talker)
	for who in homed:
		World.production.set_away(who, false)


## Pip's alms run (decision 546, npc's side): seated as the priest's
## apprentice with the companion table's Pip on his card, down and back
## bodiless, lost once the secret is out, found at the niche.
func _test_alms_run() -> void:
	print("\n== Pip's alms run: the priest's apprentice carries the altar's gold down on the world tick, is lost once the secret is out, and found at the niche (decision 546, npc's side) ==")
	if World.economy == null or not World.economy.has_method("altar_gold"):
		_check(true, "(economy's 546 is not here: skipped)")
		return
	var rules := Townsfolk.rules().duplicate(true)
	rules["runner"] = {"name": "Pip", "trade": "acolyte", "hour": 6, "hours_each_way": 1, "lost_chance": 1.0, "barrow": TOWN, "niche": "niche", "found_reach": 2, "leanings": {"superstition": 2, "intellect": 4}}
	Townsfolk.use_rules(rules)
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	var player := _player()
	var priest := "priest:" + STORE
	if World.production.worker(priest).is_empty():
		World.production.add_worker(priest, "Aldous", ["priest"], STORE, "appointed")  # The test town is at its room: a worker, not a move-in.
	_check(not World.production.worker(priest).is_empty(), "(Aldous keeps the test town's temple)")
	# The town has a Pip of its own already, a carpenter at a bench (the box, 2026-10-20).
	var carp := "carp:" + STORE
	if World.production.worker(carp).is_empty():
		World.production.add_worker(carp, "Pip", ["carpenter"], STORE, "settled")
	World.production.add_workshop("bench:" + STORE, "carpenter", STORE)
	_check(World.production.assign("bench:" + STORE, carp), "(Pip the carpenter works a bench)")
	World.economy.add_gold(Net.player_id, 40, "the test")
	World.economy.temple_offering(STORE, Net.player_id, false)
	World.economy.temple_offering(STORE, Net.player_id, false)
	var altar: int = World.economy.altar_gold(STORE)
	_check(altar > 0, "(two offerings leave gold at the altar above the priest's day: %d)" % altar)
	_main._alms_runs.clear()
	_main._runs_day.clear()
	_main._crypt_told.clear()
	DayNight.set_hour(5.0)
	_main._alms_runs_tick()
	_check(_main._alms_runs.is_empty(), "before the hour, no run")
	DayNight.set_hour(6.5)
	_main._alms_runs_tick()
	var run: Dictionary = _main._alms_runs.get(STORE, {})
	var pip := str(run.get("who", ""))
	_check(not run.is_empty() and int(run["gold"]) == altar and World.economy.altar_gold(STORE) == 0 and bool(World.production.worker(pip).get("away", false)),
		"at the hour Pip takes the altar's gold and is away: %s with %d" % [pip, int(run.get("gold", 0))])
	_check(str(World.production.worker(pip).get("name", "")) == "Pip" and str(World.production.worker(pip).get("master", "")) == priest and str(World.production.worker(pip).get("origin", "")) == "settled",
		"seated as a settled resident, the priest's apprentice")
	var pips: Array = World.production.worker_ids(STORE).filter(func(id: String) -> bool: return str(World.production.worker(id).get("name", "")) == "Pip")
	_check(pip == carp and Array(World.production.worker(pip).get("trades", [])) == ["acolyte"] and pips.size() == 1 and str(World.production.workshop("bench:" + STORE).get("worker", "")).is_empty(),
		"the town's own Pip, the carpenter, is the acolyte in place: one Pip, trade acolyte, his bench left empty (%s)" % [pips])
	var card := Townsfolk.card_of(World.production, pip)
	var legacy: Dictionary = CompanionCard.legacy_look("Pip")
	_check(Townsfolk.leaning_of(World.production, pip, "superstition") == 2 and Townsfolk.leaning_of(World.production, pip, "intellect") == 4 and (legacy.is_empty() or legacy.keys().all(func(k: Variant) -> bool: return card.get("look", {}).get(k) == legacy[k])),
		"his card is the companion table's Pip: superstition 2, intellect 4, the legacy look")
	World.steps += 3 * (DayNight.day_steps / 24)
	_main._alms_runs_tick()
	_check(_main._alms_runs.is_empty() and World.economy.below_gold(STORE) == altar and not bool(World.production.worker(pip).get("away", false)), "two hours on he is home and the gold lies below: %d" % World.economy.below_gold(STORE))
	_main._alms_runs_tick()
	_check(_main._alms_runs.is_empty(), "one run a day")
	# The secret out: the next run goes wrong (chance 1).
	_main._crypt_told[Net.player_id] = true
	World.economy.temple_offering(STORE, Net.player_id, false)
	World.economy.temple_offering(STORE, Net.player_id, false)
	var second: int = World.economy.altar_gold(STORE)
	World.steps += DayNight.day_steps
	DayNight.set_hour(6.5)
	_main._alms_runs_tick()
	World.steps += DayNight.day_steps / 24 + 1
	_main._alms_runs_tick()
	run = _main._alms_runs.get(STORE, {})
	var aldous_facts: Array = Townsfolk.card_of(World.production, priest).get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	_check(bool(run.get("lost", false)) and bool(World.production.worker(pip).get("away", false)) and World.economy.below_gold(STORE) == altar and "Pip has not been seen since morning." in aldous_facts,
		"at the altar the run goes wrong: Pip is lost below with the gold, and Aldous's card says he has not been seen: %s" % [aldous_facts.back()])
	World.steps += DayNight.day_steps
	_main._alms_runs_tick()
	_check(bool(_main._alms_runs.get(STORE, {}).get("lost", false)), "a day on, still lost: nobody has come")
	_put(player, _main._nearest_free(Vector2i(14, 9)))
	_main._alms_runs_tick()
	var pip_facts: Array = Townsfolk.card_of(World.production, pip).get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	_check(_main._alms_runs.is_empty() and not bool(World.production.worker(pip).get("away", false)) and World.economy.below_gold(STORE) == altar + second and pip_facts.back().ends_with("saw the draugr bargain for gold, and lived."),
		"a player at the niche finds him: the gold goes down, he comes home with the lived fact: %s" % [pip_facts.back()])
	_main._crypt_told.clear()
	World.production.set_away(pip, true)
	World.production.set_away(priest, true)
	_put(player, Vector2i(2, 2))

## 914: lines that reached only the party log go to the player, each on a joined peer's own
## line (Net.test_sends; this peer hears nothing of theirs): a friend down to the others in
## the zone (not one in another zone, not the downed, who has their own line); a shop's
## offer taken from off the counter, the seller's COUNTER_FIRST; an offer's "say" (the task
## cap, the empty altar) as the resident's; a taken task's line stays the party log's; the
## store window's own buy, at the counter, never says COUNTER_FIRST.
func _test_told_refusals() -> void:
	print("\n== 914: a friend down, a buy off the counter and a task too many reach the player ==")
	var player := _player()
	var body: Resident = null
	for each: GridEntity in World.townsfolk():
		if each is Resident and each.spawned and not (each as Resident).worker_id.is_empty() and (each as Resident).player_id.is_empty():
			body = each
			break
	var own_body := false
	if body == null and player != null:  # The cases before may leave no body in town: Aldous of his own, as _test_relic does.
		var priest := "priest:" + STORE
		if World.production.worker(priest).is_empty():
			World.production.add_worker(priest, "Aldous", ["priest"], STORE, "appointed")
		var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
		var spot := Rect2i(store - Vector2i(2, 2), Vector2i(5, 5))
		body = _main._spawn_resident({"key": priest, "town": STORE, "trade": "priest", "name": "Aldous", "player": "", "type": "",
			"places": {"work": spot, "home": spot, "square": spot}}) as Resident
		own_body = body != null
	_check(player != null and body != null, "(a player and a townsperson: %s, %s)" % [player, body])
	if player == null or body == null:
		return
	# The cases before leave the town at night: awake, with no fight heard, for this case alone (a quiet one holds its tongue, 675, 751).
	var was_doing := body.activity
	var held := Companion.hold_tongue
	body.activity = ""
	Companion.hold_tongue = false
	_check(not _main._resident_quiet(body, player), "(%s awake and not held quiet)" % body.person)
	var made: Array[GridEntity] = []
	for at: Vector2i in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 2)]:
		made.append(_main._spawn({"script": "res://sim/player.gd", "shape": "capsule", "name": "Peer914_%d" % made.size(), "tile": _main._nearest_free(player.tile + at)}))
	var joined := made[0] as Player
	var fallen := made[1] as Player
	var away := made[2] as Player
	_check(joined != null and fallen != null and away != null, "(three more players)")
	if joined == null or fallen == null or away == null:
		for each: GridEntity in made:
			if each != null:
				World.despawn(each)
		body.activity = was_doing
		Companion.hold_tongue = held
		if own_body:
			World.despawn(body)
		return
	joined.owner_peer = 4242
	joined.player_id = "p914-joined"
	fallen.owner_peer = 4243
	away.owner_peer = 4244
	var zone := away.zone
	away.zone = "elsewhere914"  # Another zone's player: not told.
	Net.test_sends.clear()
	Net.test_keep_sends = true
	var mine: Array[Dictionary] = []
	var ear := func(kind: String, data: Dictionary) -> void:
		if kind in ["party", "speech"]:
			mine.append(data)
	Net.message_received.connect(ear)
	# (1) A friend down.
	_main._on_downed(fallen, null, 30 * World.TICK_RATE)
	var friend: Array = []
	var own: Array = []
	for send: Array in Net.test_sends:
		var text := str((send[2] as Dictionary).get("text", ""))
		if send[1] == "party" and text.begins_with("You are mortally wounded"):
			own.append(send[0])
		elif send[1] == "party" and (text.ends_with(" is mortally wounded.") or text.contains(" is down. A blessed hand beside them can bring them back within 30 seconds.")):
			friend.append(send[0])
	_check(friend.size() == 1 and (friend[0] as Array).has(4242) and (friend[0] as Array).has(player.owner_peer)
		and not (friend[0] as Array).has(4243) and not (friend[0] as Array).has(4244),
		"a friend down: one party line to the joined peer and the host's, not the downed's nor another zone's (%s)" % [Net.test_sends])
	_check(own.size() == 1 and (own[0] as Array).size() == 1 and int((own[0] as Array)[0]) == 4243,"the downed has their own line, to their peer alone (%s)" % [own])
	# (2) A shop's offer taken from off the counter.
	var town := str(World.production.worker(body.worker_id).get("town", ""))
	_check(_main._counter_near(joined, town) == null, "(no counter within the joined player's reach)")
	Net.test_sends.clear()
	mine.clear()
	_main._offer_done(joined, body, body.worker_id, {"buy": 9, "ok": true})
	_check(" | ".join(_speech(4242, body)) == Main.COUNTER_FIRST and mine.is_empty(),
		"a buy off the counter: the seller's words to the joined peer alone (%s / here %s)" % [Net.test_sends, mine])
	# (3) An offer's "say": the task cap, the empty altar; a taken task says nothing more.
	Net.test_sends.clear()
	_main._offer_done(joined, body, body.worker_id, {"line": "Peer914_0 has taken on enough already.", "say": Offers.ENOUGH_TAKEN, "ok": false})
	_main._offer_done(joined, body, body.worker_id, {"line": "There is nothing at the altar to carry.", "say": "There is nothing at the altar to carry.", "ok": false})
	_main._offer_done(joined, body, body.worker_id, {"line": "Peer914_0 takes a commission.", "ok": true})
	_check(" | ".join(_speech(4242, body)) == Offers.ENOUGH_TAKEN + " | There is nothing at the altar to carry." and mine.is_empty(),
		"the task cap and the empty altar said to the joined peer; a taken task's line not (%s)" % [_speech(4242, body)])
	# The store window's own buy at the counter: never the counter line.
	var stall := _main._spawn({"script": "res://sim/chest.gd", "name": "Shop914", "tile": _main._nearest_free(joined.tile + Vector2i(1, 0))}) as Chest
	if stall != null:
		stall.shop = true
		Net.test_sends.clear()
		_main._on_command(joined, "shop", {"shop": str(stall.get_path()), "do": "buy", "uid": 9})
		var counter_said := Net.test_sends.filter(func(send: Array) -> bool: return str((send[2] as Dictionary).get("text", "")) == Main.COUNTER_FIRST)
		_check(counter_said.is_empty(), "the store window's buy at the counter never says the counter line (%s)" % [Net.test_sends])
		World.despawn(stall)
	Net.message_received.disconnect(ear)
	Net.test_keep_sends = false
	Net.test_sends.clear()
	away.zone = zone
	for each: GridEntity in made:
		World.despawn(each)
	body.activity = was_doing
	Companion.hold_tongue = held
	if own_body:
		World.despawn(body)


## What [param body] said to [param peer] alone in Net.test_sends (914).
func _speech(peer: int, body: Resident) -> PackedStringArray:
	var out := PackedStringArray()
	for send: Array in Net.test_sends:
		if (send[0] as Array).size() == 1 and int((send[0] as Array)[0]) == peer and send[1] == "speech" and str((send[2] as Dictionary).get("entity", "")) == String(body.get_path()):
			out.append(str((send[2] as Dictionary).get("text", "")))
	return out


func _test_lower_first() -> void:
	print("
== \"It is said that ...\": a common first word lowered, a name kept (lore's finding, 2026-11-10) ==")
	_check(Hearsay._lower_first("Raiders can kill.") == "raiders can kill." and Hearsay._lower_first("Whoever falls is carried home.") == "whoever falls is carried home.",
		"a common word lowered (%s)" % Hearsay._lower_first("Raiders can kill."))
	var kept := ["Umbrage is cursed.", "Hollowfell's mine is deep.", "Brand the Ox carries the key.", "Aldous keeps the temple.", "Snagfin buys what others will not."]
	_check(kept.all(func(line: String) -> bool: return Hearsay._lower_first(line) == line), "a name kept: %s" % [kept.map(func(line: String) -> String: return Hearsay._lower_first(line))])
	_check(Hearsay._lower_first("UMBRAGE") == "UMBRAGE" and Hearsay._lower_first("I") == "I", "shouting and a lone letter left alone")
	# The coordinator's rule (2026-11-11): "I" never lowered; a place's name of several words keeps its capitals;
	# a word the texts write small ("old") lowered, unless a name of several words opens with it.
	var also := ["I'll go.", "I'm here.", "I've seen it.", "I'd say so.", "I saw him.", "Hall of Fallen Souls opens for gold.",
		"First Hall is dark.", "Old Tower stands.", "Hollowfell is far."]
	_check(also.all(func(line: String) -> bool: return Hearsay._lower_first(line) == line), "I and places' names kept: %s" % [also.map(func(line: String) -> String: return Hearsay._lower_first(line))])
	_check(Hearsay._lower_first("Old Marta lives by the east field") == "old Marta lives by the east field" and Hearsay._lower_first("Hall doors creak.") == "hall doors creak.",
		"a common word lowered when no name opens with it (%s)" % Hearsay._lower_first("Old Marta lives by the east field"))
	# The coordinator's rule after voice's keep-list (2026-11-11): people's names, the names lists' and
	# lore's, and titles' names are names whatever the prose writes small; a hyphened name whole.
	var people := ["Rook keeps watch.", "Sedge took the coin.", "Crake ran.", "Fenn fell.", "Wren laughs.", "Theus rules.",
		"Brand holds the key.", "Mound-breakers dig by night.", "Old Tam mends bones.", "Brother Cuth prays."]
	_check(people.all(func(line: String) -> bool: return Hearsay._lower_first(line) == line), "people's names kept: %s" % [people.map(func(line: String) -> String: return Hearsay._lower_first(line))])
	_check(Hearsay._lower_first("Mound of earth.") == "mound of earth.", "a word of a hyphened name lowered alone (%s)" % Hearsay._lower_first("Mound of earth."))
	# 853 amended (20) (lore's find, 2026-11-16): a title's name comes from a whole value ("Brand the Ox",
	# named_enemies), never from prose that opens "X the Y" (blood_rot.spill's "When the Blood Rot's ...").
	var barrow_gold := {"text": "When Hollowfell was lost, the town turned to the crypt's gold, and that is part of why Umbrage is cursed.", "hearsay": true}
	_check(Hearsay.said_of(barrow_gold) == "It is said that when Hollowfell was lost, the town turned to the crypt's gold, and that is part of why Umbrage is cursed.",
		"a rumour opening \"When\" lowered (%s)" % Hearsay.said_of(barrow_gold))
	_check(Hearsay._lower_first("Those the Blood Rot take are carried off.") == "those the Blood Rot take are carried off." and Hearsay._lower_first("That's the Mughouse.") == "that's the Mughouse.",
		"\"Those\" and \"That's\" opening \"X the Y\" lowered (%s, %s)" % [Hearsay._lower_first("Those the Blood Rot take are carried off."), Hearsay._lower_first("That's the Mughouse.")])
	_check(Hearsay.is_name("Brand") and not Hearsay.is_name("When") and not Hearsay.is_name("Those") and not Hearsay.is_name("That's")
		and Hearsay._lower_first("Brand the Ox carries the key.") == "Brand the Ox carries the key.",
		"a title's name still a name, prose's first words not (Brand %s, When %s, Those %s, That's %s)" % [Hearsay.is_name("Brand"), Hearsay.is_name("When"), Hearsay.is_name("Those"), Hearsay.is_name("That's")])
	# 289 amended (1), npc's side: a rumour that already speaks as one is not wrapped again.
	var forge := {"text": "Rumour tells of a great dwarven forge deep below the castle.", "hearsay": true, "speaks_as_rumour": true}
	var plain := {"text": "Raiders can kill.", "hearsay": true}
	var fact := {"text": "The town has a temple.  "}
	_check(Hearsay.said_of(forge) == forge["text"] and Hearsay.said_of(plain) == "It is said that raiders can kill."
		and Hearsay.said_of(fact) == "The town has a temple.", "a rumour that speaks as one kept as it is (%s); one that doesn't, \"It is said that\"; a fact bare" % Hearsay.said_of(forge))


## A stroll's free cell has room (853 amended (7), npc's look: about 2,760 silent body-minutes a day
## shoulder to shoulder): no other body on or headed to its eight neighbours while the place has such a
## cell; a crowded cell, not none, when it has not.
func _test_room(mara: Resident, square: Rect2i) -> void:
	var beside := func(cell: Vector2i) -> bool:
		for them: GridEntity in World.entities():
			if them == mara:
				continue
			var theirs: Array[Vector2i] = [them.tile]
			if them is Resident and (them as Resident)._goal != Resident.NO_CELL:
				theirs.append((them as Resident)._goal)
			for each: Vector2i in theirs:
				if absi(each.x - cell.x) <= 1 and absi(each.y - cell.y) <= 1:
					return true
		return false
	var roomy := 0
	for x in square.size.x:
		for y in square.size.y:
			var cell := square.position + Vector2i(x, y)
			roomy += 1 if World.is_free(cell) and not World.is_link_cell(cell) and not beside.call(cell) else 0
	var crowded := 0
	for i in 24:
		World.tick += 81
		mara._pick_goal()
		crowded += 1 if beside.call(mara._goal) else 0
		World._relocate(mara, mara._goal)
	_check(roomy < 3 or crowded == 0, "24 strolls with room in the square: none beside another body (%d beside, %d cells with room)" % [crowded, roomy])
	# No room: a cell beside another body, not standing still.
	var other: GridEntity = null
	var next_to := Resident.NO_CELL
	for body: GridEntity in World.entities():
		if body == mara:
			continue
		for way: Vector2i in World.DIRECTIONS:
			if World.is_free(body.tile + way) and not World.is_link_cell(body.tile + way) and body.tile + way != mara.tile:
				other = body
				next_to = body.tile + way
				break
		if other != null:
			break
	_check(other != null and mara._free_cell(Rect2i(next_to, Vector2i.ONE)) == next_to, "no cell with room: the crowded one (%s)" % [next_to])


## People work (853 amended (8), slice 2, the coordinator's package): at its work spot with no task, its
## trade's word from residents.json "show", in bouts of work and rest; a task first; no word, a body
## off its spot or turned from it, nothing; spoken to, hailed or serving at the barter window, it stops
## and turns to them; and the shown work moves no stock or gold.
## 853 amended (12): the hauler's sack across the square, shown only. Mara stands in as the hauler; no world
## steps (the clock is put back), so the tests after see the town as it was.
func _test_hauler(mara: Resident) -> void:
	print("\n== the hauler's sack across the square (853 amended (12)) ==")
	var store: Vector2i = World.holdings.place(mara.town).get("cell", mara.tile)
	var near: Vector2i = _main._nearest_free(store)
	var far := Resident.NO_CELL
	for y in range(near.y - 24, near.y + 25):
		for x in range(near.x - 24, near.x + 25):
			var cell := Vector2i(x, y)
			if far == Resident.NO_CELL and World.distance(cell, near) >= Main.HAUL_MIN_CELLS and World.is_free(cell) 					and World.distance(cell, store) > World.distance(near, store):
				far = cell
	var free_far := far != Resident.NO_CELL
	if not free_far:
		far = near + Vector2i(Main.HAUL_MIN_CELLS, 0)  # No free cell that far here: the spot's cell all the same (no world steps).
	print("  (the ends %s and %s, %s free, in %s)" % [near, far, "far" if free_far else "neither far cell", World.zone.name if World.zone != null else "-"])
	var was_trade := mara.trade
	var was_tick := World.tick
	var was_tile := mara.tile
	var was_facing := mara.facing
	var from := {"use": "work", "cell": near, "face": near + Vector2i(0, 1), "pose": "stand", "town": mara.town, "trade": "hauler"}
	var to := {"use": "work", "cell": far, "face": far + Vector2i(0, 1), "pose": "stand", "town": mara.town, "trade": "hauler"}
	var places: Dictionary = mara.places.duplicate(true)
	places["spots"] = {"work": [to, from]}
	mara.places = places
	mara.trade = "hauler"
	mara.doing = Resident.Doing.WORK
	mara.addressing = ""
	mara.task = {}
	_main._hauls.erase(mara.worker_id)
	_put(mara, near + Vector2i(1, 1) if World.is_free(near + Vector2i(1, 1)) else near + Vector2i(-1, 1))
	var back: Dictionary = _main._task_for(mara)
	_check(_main._haul_ends(mara) == [from, to] and back.get("cell") == near and back.get("kind") == "" and back.get("walking") == true,
		"the store's end first, by its nearness to the store; walked to empty-handed (%s)" % [back])
	_put(mara, near)
	mara._world_set_facing(mara._toward(from["face"]))
	var up: Dictionary = _main._task_for(mara)
	World.tick += Main.HAUL_HANDLE_SECONDS * World.TICK_RATE
	var out: Dictionary = _main._task_for(mara)
	_check(up.get("kind") == "" and up.get("walking") == false and out.get("kind") == "carry_sack" and out.get("cell") == far and out.get("walking") == true,
		"at the store's end, faced: a stand to take it up, then out with the sack to the far end (%s)" % [out])
	mara.task = out
	_put(mara, near + (far - near) / 2)
	mara._show_work()
	var carrying := mara.activity
	_main._stop_work_for(mara, _player())
	var hailed_up := not mara.addressing.is_empty() and mara.activity == "carry_sack"
	var held: Dictionary = _main._task_for(mara)
	mara.addressing = ""
	_check(carrying == "carry_sack" and hailed_up and held == out, "the sack on his shoulder on the way; a hail stops him with it still up, his leg held")
	_put(mara, far)
	mara._world_set_facing(-mara._toward(to["face"]))
	mara._show_work()
	var turning := mara.activity
	mara._world_set_facing(mara._toward(to["face"]))
	var down: Dictionary = _main._task_for(mara)
	mara.task = down
	mara._show_work()
	_check(turning == "carry_sack" and down.get("kind") == "" and down.get("cell") == far and mara.activity == "",
		"at the far end still up while he turns; faced, he sets it down there: no sack (%s)" % [mara.activity])
	World.tick += Main.HAUL_HANDLE_SECONDS * World.TICK_RATE
	var rest: Dictionary = _main._task_for(mara)
	World.tick += Resident.BOUT_REST.y * World.TICK_RATE
	var again: Dictionary = _main._task_for(mara)
	_check(rest.is_empty() and again.get("cell") == near and again.get("kind") == "", "then a rest (his routine's own), then back to the store's end empty-handed")
	places["spots"] = {"work": [from]}
	mara.places = places
	var one: Dictionary = _main._task_for(mara)
	places["spots"] = {"work": [from, {"use": "work", "cell": near + Vector2i(4, 0), "face": near, "town": mara.town, "trade": "hauler"}]}
	mara.places = places
	var close: Dictionary = _main._task_for(mara)
	mara.trade = was_trade
	var other_trade: Dictionary = _main._task_for(mara) if was_trade != "hauler" else {}
	_check(one.is_empty() and close.is_empty() and not other_trade.get("haul", false), "one end, or two under %d cells apart: no sack, as before; another trade never hauls" % Main.HAUL_MIN_CELLS)
	_main._hauls.erase(mara.worker_id)
	World.tick = was_tick
	mara.task = {}
	_put(mara, was_tile)
	mara._world_set_facing(was_facing)


func _test_show_work(mara: Resident) -> void:
	print("
== people work (853 amended (8)): its trade's word at its work spot, in bouts; a task first; talk stops it ==")
	var cell := _town_cell(mara.tile)
	var way := Vector2i.ZERO
	for each: Vector2i in World.DIRECTIONS:
		if World.is_walkable(cell + each):
			way = each
			break
	var spot := {"use": "work", "cell": cell, "face": cell + way, "pose": "stand", "town": mara.town, "trade": "smith"}
	var places: Dictionary = mara.places.duplicate(true)
	places["spots"] = {"work": [spot]}
	mara.places = places
	mara.task = {}
	mara.doing = Resident.Doing.WORK
	mara.addressing = ""
	World._relocate(mara, cell)
	mara._spot = spot
	mara._goal = cell
	mara._world_set_facing(way)
	mara._shown = ""
	mara._bout_end = -1
	mara._show_work()
	_check(Resident.show_word("smith") == "hammer" and Resident.show_word("vendor") == "tend" and Resident.show_word("bard") == "" and Resident.show_word("_") == "",
		"residents.json's show: the smith hammers, the stall's keeper tends, a trade not there shows nothing")
	_check(mara.activity == "hammer" and mara.showing_work(), "at its work spot, facing it, no task: the smith's word (%s)" % mara.activity)
	# 853 amended (13): a stroll on its sole spot keeps it (Rolf stepped off his stall's each stroll).
	var left_was: Vector2i = mara._left
	mara._left = Resident.NO_CELL
	var kept: Dictionary = mara._free_spot("work")
	mara._left = left_was
	_check(kept == spot, "a stroll on its only spot: it keeps it, not a free cell beside (%s)" % [kept.get("cell", "none")])
	var works: Array = []
	var rests: Array = []
	var words: Array = []
	for i in 8:
		(works if mara._bout_on else rests).append(mara._bout_end - World.tick)
		words.append(mara.activity)
		World.tick = mara._bout_end
		mara._show_work()
	var span := func(lengths: Array, range_s: Vector2i) -> bool:
		return lengths.all(func(n: int) -> bool: return n >= range_s.x * World.TICK_RATE and n <= range_s.y * World.TICK_RATE)
	var distinct := {}
	for n: int in works:
		distinct[n] = true
	_check(words == ["hammer", "", "hammer", "", "hammer", "", "hammer", ""] and span.call(works, Resident.BOUT_WORK) and span.call(rests, Resident.BOUT_REST)
		and distinct.size() >= 2, "in bouts: 20-40 s of work, 5-15 s standing, lengths its own (work %s, rest %s ticks)" % [works, rests])
	mara._bout_end = -1
	mara.task = {"kind": "saw", "cell": cell}
	mara._show_work()
	_check(mara.activity == "saw", "a task first: its task's word (%s)" % mara.activity)
	mara.task = {}
	spot["trade"] = "bard"
	mara._show_work()
	_check(mara.activity == "" and not mara.at_shown_work(), "a trade with no word: it stands (%s)" % mara.activity)
	# The hunter's spot (853 amended (11); maps' day run read him idle on a take without 877's clip): "dress" in a bout.
	spot["trade"] = "hunter"
	mara._shown = ""
	mara._bout_end = -1
	mara._show_work()
	_check(mara.activity == "dress" and mara.showing_work(), "at a hunter's spot: \"dress\" in a work bout (%s)" % mara.activity)
	mara._shown = ""
	mara._bout_end = -1
	spot["trade"] = "smith"
	mara._world_set_facing(-way)
	mara._show_work()
	_check(mara.activity == "", "turned from its work: nothing shown (%s)" % mara.activity)
	mara._world_set_facing(way)
	# Spoken to: it stops, faces the speaker, and takes up a fresh bout once the talk is over.
	var other: GridEntity = null
	for body: GridEntity in World.townsfolk():
		if body != mara and body.spawned:
			other = body
			break
	_check(other != null, "another body to speak to it")
	if other == null:
		return
	mara._show_work()
	mara.address(other, 80)
	_check(mara.activity == "" and not mara.showing_work() and mara.at_shown_work() and not mara.addressing.is_empty(), "spoken to: it stops its work")
	mara.addressing = ""
	mara._world_set_facing(way)
	mara._show_work()
	_check(mara.activity == "hammer" and mara._bout_end - World.tick >= Resident.BOUT_WORK.x * World.TICK_RATE, "the talk over: a fresh bout of work")
	# Hailing a player across the square: stopped and turned to them while the greeting's stop lasts.
	_main._stop_work_for(mara, other)
	_check(mara.activity == "" and not mara.addressing.is_empty() and mara._address_reach >= World.distance(mara.tile, other.tile),
		"it hails: it stops and turns to them from where they stand (%d cells)" % World.distance(mara.tile, other.tile))
	# The stall's keeper serving at the barter window: turned to the buyer, its tend's get-up on its cell.
	mara.addressing = ""
	spot["trade"] = "vendor"
	mara._world_set_facing(way)
	mara._bout_end = -1
	mara._show_work()
	var tending := mara.activity
	var served: Resident = _main._serve(other, mara, mara.worker_id)
	_check(tending == "tend" and served == mara and mara.activity == "" and mara._address_until - World.tick == Resident.SERVE_SECONDS * World.TICK_RATE
		and mara._rise_until - World.tick == Resident.get_up("tend"), "serving at the window: the keeper stops tending and turns to the buyer (%s)" % tending)
	mara.addressing = ""
	# Shown work is no production (economy: its trades read the worker ledger, never a body): a day of
	# its own ticks at its work spot moves no stock and no gold.
	var before: Dictionary = World.production.to_dict()
	mara._world_set_facing(way)
	mara._bout_end = -1
	var shown := 0
	for i in 600:
		World.tick += 90
		mara._show_work()
		shown += 1 if mara.showing_work() else 0
	_check(shown > 0 and World.production.to_dict() == before, "a day of shown work: stock and treasury as they were (%d of 600 reads at work)" % shown)
	mara._shown = ""
	mara._bout_end = -1
	mara.addressing = ""


## 853 amended (14) (maps' film of the hunter): at a work spot showing its trade a stroll keeps the spot, though
## another is free; leaving it, it stands through the kneel's get-up (animation's ticks), and struck it goes at once.
## The square's fire's seats in the square's hours (853 amended (18), the coordinator's: nobody at the square's fire
## at noon): a fire place's seats as sits facing in, taken first while it burns, never while it is out, and left to
## the stands once FIRE_SITTERS of the town's hold its seats.
func _test_fire_seats(mara: Resident) -> void:
	print("
== the square's hours sit at its fire while it burns, two at most (853 amended (18)) ==")
	var all_seated := {Vector2i(3, 5): true, Vector2i(7, 7): true, Vector2i(5, 3): true}
	var made := Main.fire_seat_spots({"cell": Vector2i(5, 5), "seats": [Vector2i(3, 5), Vector2i(7, 7), Vector2i(5, 3)]}, "store", all_seated)
	_check(made.map(func(spot: Dictionary) -> Vector2i: return spot["face"]) == [Vector2i(4, 5), Vector2i(6, 6), Vector2i(5, 4)]
			and made.all(func(spot: Dictionary) -> bool: return spot["use"] == "fire" and spot["pose"] == "sit" and spot["fire"] == Vector2i(5, 5) and spot["town"] == "store"),
		"a fire place's seats: sits of the town facing the cell next to them toward the pit (%s)" % [made.map(func(spot: Dictionary) -> Vector2i: return spot["face"])])
	# Nobody sits on air (the coordinator's, 11-15): a seat with no seat decor under it is no spot.
	var kinds := {"log_seat": {"sits": "flat", "seat": true}, "fence": {"sits": "edge"}}
	var decor := [{"cell": Vector2i(7, 7), "kind": "log_seat", "variant": 0}, {"cell": Vector2i(3, 5), "kind": "fence", "variant": 0},
		{"cell": Vector2i(9, 9), "kind": "log_seat", "variant": 1}]
	var seated := Main.seat_cells_of(decor, kinds)
	_check(seated.keys() == [Vector2i(7, 7), Vector2i(9, 9)], "seat cells: the pieces of a kind flagged seat, no other (%s)" % [seated.keys()])
	var some := Main.fire_seat_spots({"cell": Vector2i(5, 5), "seats": [Vector2i(3, 5), Vector2i(7, 7), Vector2i(5, 3)]}, "store", seated)
	var none := Main.fire_seat_spots({"cell": Vector2i(5, 5), "seats": [Vector2i(3, 5), Vector2i(7, 7), Vector2i(5, 3)]}, "store", {})
	_check(some.map(func(spot: Dictionary) -> Vector2i: return spot["cell"]) == [Vector2i(7, 7)] and none.is_empty(),
		"only a seat with a seat under it is sat at, none with none (%s; %d)" % [some.map(func(spot: Dictionary) -> Vector2i: return spot["cell"]), none.size()])
	var seat := _town_cell(mara.tile)
	var stand := _town_cell(seat)
	var pit := seat + Vector2i(2, 0)
	var was_places: Dictionary = mara.places.duplicate(true)
	var was_doing := mara.doing
	var was_fire := World._fire.has(pit)
	var was_picks := mara._picks  # The later rows' picks hash as they did.
	mara.places["spots"] = {"square": [{"use": "square", "cell": stand, "face": stand + Vector2i(0, 1), "pose": "stand", "town": "store", "trade": "", "pair": ""}],
		"fire": Main.fire_seat_spots({"cell": pit, "seats": [seat]}, "store", {seat: true})}
	mara.doing = Resident.Doing.SQUARE
	var picks := func() -> Array:
		var got: Array = []
		for i in 6:
			mara._left = Resident.NO_CELL
			got.append(mara._free_spot("square").get("cell", Resident.NO_CELL))
		return got
	World._fire[pit] = true
	var lit: Array = picks.call()
	_check(lit.all(func(c: Vector2i) -> bool: return c == seat), "burning, a free seat of it first, every pick (%s; seat %s, stand %s)" % [lit, seat, stand])
	World._fire.erase(pit)
	var out: Array = picks.call()
	_check(out.all(func(c: Vector2i) -> bool: return c == stand), "out, never its seat (%s)" % [out])
	World._fire[pit] = true
	var others: Array[Resident] = []  # Any two bodies, of this town for the row.
	for body: GridEntity in World.entities():
		if body != mara and body is Resident and others.size() < Resident.FIRE_SITTERS:
			others.append(body as Resident)
	var spots_was: Array = others.map(func(body: Resident) -> Dictionary: return body._spot)
	var towns_was: Array = others.map(func(body: Resident) -> String: return body.town)
	for body: Resident in others:
		body._spot = {"use": "fire", "cell": Vector2i(-5, -5), "face": Vector2i(-5, -4), "pose": "sit"}
		body.town = mara.town
	var full: Array = picks.call()
	_check(others.size() == Resident.FIRE_SITTERS and full.all(func(c: Vector2i) -> bool: return c == stand),
		"%d of the town's at its seats, the stands' (%s)" % [others.size(), full])
	for i in others.size():
		others[i]._spot = spots_was[i]
		others[i].town = towns_was[i]
	mara._picks = was_picks
	if not was_fire:
		World._fire.erase(pit)
	mara.places = was_places
	mara.doing = was_doing


func _test_hunter_rise(mara: Resident) -> void:
	var here := _town_cell(mara.tile)
	World._relocate(mara, here)
	var there := _town_cell(here)  # It stands on here, so not that one.
	var face := here + Vector2i(0, 1)
	var hide_was := mara._hide_until
	var mine := {"use": "work", "trade": "hunter", "cell": here, "face": face, "pose": "stand", "town": "store"}
	var other := {"use": "work", "trade": "hunter", "cell": there, "face": there + Vector2i(0, 1), "pose": "stand", "town": "store"}
	var places_was: Dictionary = mara.places.duplicate(true)
	mara.places["spots"] = {"work": [mine, other]}
	var leave := func(hurt: bool) -> int:
		mara.doing = Resident.Doing.WORK
		World._relocate(mara, here)
		mara._world_set_facing(Vector2i(0, 1))
		mara._spot = mine
		mara._goal = here
		mara.activity = "dress"
		mara._rise_until = -1
		mara._hide_until = -1
		World.tick = maxi(World.tick, mara.next_move_tick)
		mara.doing = Resident.Doing.SQUARE
		mara._pick_goal()
		mara._show_work()
		var from := World.tick
		if hurt:
			mara.hurt_tick = World.tick
		while mara.tile == here and World.tick < from + 60:
			mara._step()
			if mara.tile == here:
				World.tick += 1
		return World.tick - from
	# A stroll at its spot, showing "dress": kept, though the other spot is free.
	World._relocate(mara, here)
	mara._world_set_facing(Vector2i(0, 1))
	mara.doing = Resident.Doing.WORK
	mara.task = {}
	mara._spot = mine
	mara._goal = here
	mara.activity = "dress"
	World.tick += 1
	mara._pick_goal()
	_check(there != here and mara._spot == mine and mara._goal == here, "a stroll at its hunter's spot keeps it, the other free (%s)" % [mara._goal])
	var stood: int = leave.call(false)
	_check(Resident.get_up("dress") == 17 and stood >= Resident.get_up("dress") and mara.tile != here,
		"leaving its spot, the hunter stands through the kneel's get-up, then goes (%d ticks of %d)" % [stood, Resident.get_up("dress")])
	var struck: int = leave.call(true)
	_check(struck < Resident.get_up("dress") and mara.tile != here, "struck as it gets up, it goes at once (%d ticks)" % struck)
	mara.places = places_was
	mara._spot = {}
	mara.activity = ""
	mara._rise_until = -1
	mara._hide_until = hide_was
	mara.hurt_tick = -100000
	mara.doing = Resident.Doing.WORK


func _test_keep_moving() -> void:
	print("\n== townsfolk keep moving (853, Jeff's frozen townsfolk): a new cell each time, never back, the stand to the open, spots ==")
	var mara: Resident = null
	for body: GridEntity in World.townsfolk():
		if (body as Resident).town == STORE and not (body as Resident).worker_id.begins_with(Offers.VISITOR) and (body as Resident).task.is_empty():
			mara = body
			break
	_check(mara != null, "one of the town's people has a body (%s)" % [mara.person if mara != null else ""])
	if mara == null:
		return
	Resident.keep_moving = true
	var was := {"places": mara.places.duplicate(true), "doing": mara.doing, "tile": mara.tile, "task": mara.task.duplicate(true), "wander": mara._wander_at}
	var square: Rect2i = mara.places.get("square", Rect2i())
	mara.task = {}
	# Gar's case on v0.1.210: a pick every 81 ticks in a 9 x 9 fell on one cell, back and forth.
	mara.places = {"square": square, "work": square, "home": was["places"].get("home", square)}
	mara.doing = Resident.Doing.WORK
	# The picks for several fixed ids (TASK 108's mend): a pick's start is a hash of the body's id (Resident._free_cell),
	# and World's one id counter gives Gar whatever id the entities made before him leave (maps' take, two diggers fewer:
	# an id two lower, its 24 picks on 7 cells). So KEEP_IDS ids, 24 picks each, and no single draw decides the row.
	var own_id := mara.id
	var runs: Array = []
	var goals: Array[Vector2i] = []
	var back := 0
	var stayed := 0
	for each_id: int in KEEP_IDS:
		mara.id = each_id
		var run: Array[Vector2i] = []
		for i in 24:
			World.tick += 81
			var before := mara.tile
			var left := mara._left
			mara._pick_goal()
			stayed += 1 if mara._goal == before else 0
			back += 1 if mara._goal == left else 0
			run.append(mara._goal)
			World._relocate(mara, mara._goal)
		runs.append(run)
		goals.append_array(run)
	mara.id = own_id
	var spread := _keep_spread(runs)
	_check(stayed == 0 and back == 0 and bool(spread["ok"]) and goals.all(func(cell: Vector2i) -> bool: return square.has_point(cell)),
		"24 picks at Gar's 81 ticks, for each of %d ids: never the cell it stands on nor the one it left; %d cells of the square in all (%d at least), each id's picks on %d at least (%d) (%d stayed, %d back)" % [
			KEEP_IDS.size(), spread["union"], KEEP_CELLS, spread["least"], KEEP_EACH, stayed, back])
	# A pick rule that collapses (Gar's on v0.1.210: one cell, back and forth) fails it: every id on the same three cells,
	# or each id on three of its own (the cells in all would pass; the fewest per id does not).
	var same: Array = []
	var own: Array = []
	for k in KEEP_IDS.size():
		same.append(range(24).map(func(i: int) -> Vector2i: return square.position + Vector2i(i % 3, 0)))
		own.append(range(24).map(func(i: int) -> Vector2i: return square.position + Vector2i(i % 3, k % square.size.y)))
	_check(not bool(_keep_spread(same)["ok"]) and not bool(_keep_spread(own)["ok"]),
		"and picks that keep to three cells fail it: every id on the same three (%s), each on three of its own (%s)" % [_keep_spread(same), _keep_spread(own)])
	_test_room(mara, square)
	# Every idle doing strolls; not with a task, not abed.
	mara._goal = mara.tile
	_check(mara._strolls(), "idle at work, it strolls")
	mara.task = {"kind": "chop", "cell": mara.tile}
	_check(not mara._strolls(), "at a task, it does not")
	mara.task = {}
	for doing: Resident.Doing in [Resident.Doing.HIDE, Resident.Doing.BED, Resident.Doing.ESCORT, Resident.Doing.VISIT]:
		mara.doing = doing
		_check(not mara._strolls(), "hiding, sick abed, led or visiting the sick, it keeps still (%s)" % Resident.Doing.keys()[doing])
	mara.doing = Resident.Doing.WORK
	var picks := {}
	for i in 13:
		mara._goal = Resident.NO_CELL
		mara._pick_goal()
		picks[mara._wander_at - World.tick] = true
	_check(picks.keys().all(func(wait: int) -> bool: return wait >= Resident.STROLL_TICKS and wait < Resident.STROLL_TICKS + Resident.STROLL_SPREAD)
		and picks.size() >= 8, "its next stroll 12 to 32 game minutes on, staggered (%d waits of 13)" % picks.size())
	# The stand faces the open: a cell with the ground shut before it turns to open ground.
	var shut := Resident.NO_CELL
	var way := Vector2i.ZERO
	for y in range(square.position.y - 3, square.end.y + 3):
		for x in range(square.position.x - 3, square.end.x + 3):
			var at := Vector2i(x, y)
			if not World.is_free(at):
				continue
			for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				if not World.is_walkable(at + d):
					shut = at
					way = d
					break
			if shut != Resident.NO_CELL:
				break
		if shut != Resident.NO_CELL:
			break
	_check(shut != Resident.NO_CELL, "a cell by shut ground near the square")
	if shut != Resident.NO_CELL:
		World._relocate(mara, shut)
		mara._spot = {}
		mara._world_set_facing(way)
		World.tick = maxi(World.tick, mara.next_move_tick)
		mara._face_open()
		_check(mara.facing != way and World.is_walkable(mara.tile + mara.facing), "facing shut ground, it turns to the open (%s to %s)" % [way, mara.facing])
	# A laid spot: taken first, faced, its pose its activity; the square's hours take the fire's too.
	var seat := _town_cell(mara.tile)
	var facing_cell := seat + Vector2i(0, 1)
	mara.places["spots"] = {"fire": [{"use": "fire", "cell": seat, "face": facing_cell, "pose": "sit", "town": "store", "trade": "", "pair": ""}]}
	mara.doing = Resident.Doing.SQUARE
	mara._left = Resident.NO_CELL
	mara._pick_goal()
	_check(mara._goal == seat and mara._wander_at - World.tick >= Resident.SEAT_TICKS, "in the square's hours it goes to the fire's seat, and sits longer (%s)" % [mara._goal])
	World._relocate(mara, seat)
	World.tick = maxi(World.tick, mara.next_move_tick)
	mara._face_open()
	mara._show_work()
	_check(mara.facing == Vector2i(0, 1) and mara.activity == "sit", "there it faces the fire and sits (%s, %s)" % [mara.facing, mara.activity])
	World.tick += 1
	mara._pick_goal()
	mara._show_work()
	_check(mara._goal != seat and mara.activity == "", "moving on, it gets up (%s)" % [mara.activity])
	var risen := World.tick
	while mara.tile == seat and World.tick < risen + 60:
		World.tick += 1
		mara._step()
	_check(World.tick - risen >= Resident.get_up("sit") and mara.tile != seat,
		"it stands on the seat's cell through its get-up, then steps off (%d ticks)" % (World.tick - risen))
	_test_hunter_rise(mara)
	_test_fire_seats(mara)
	# A trade with no building works its own patch of the square, not the whole of it.
	var big := Rect2i(10, 10, 9, 9)
	var cook: Rect2i = Main._open_work(big, "cook")
	_check(cook.size == Vector2i(3, 3) and big.encloses(cook) and Main._open_work(big, "") == big and Main._open_work(Rect2i(0, 0, 3, 3), "cook") == Rect2i(0, 0, 3, 3),
		"no building: the cook's own 3 x 3 in the square (%s); no trade or a small square, the square" % [cook])
	_test_show_work(mara)
	_test_hauler(mara)
	_test_take_places(mara)  # 875 amended (1): no steps.
	_test_spot_taken(mara, square, was["places"].get("home", square))
	mara.places = was["places"]
	mara.doing = was["doing"]
	mara.task = was["task"]
	mara._spot = {}
	mara._wander_at = was["wander"]
	World._relocate(mara, was["tile"])
	mara._goal = mara.tile
	mara.activity = ""
	Resident.keep_moving = false


## The keep-moving row's spread over its runs (one Array[Vector2i] of picks for each id): the cells in all, the fewest
## of any one run, and whether both clear the bars.
func _keep_spread(runs: Array) -> Dictionary:
	var union := {}
	var least := -1
	for run: Array in runs:
		var cells := {}
		for cell: Vector2i in run:
			cells[cell] = true
			union[cell] = true
		least = cells.size() if least < 0 else mini(least, cells.size())
	return {"ok": union.size() >= KEEP_CELLS and least >= KEEP_EACH, "union": union.size(), "least": least}

## 853 amended (16) (maps' Mughouse day run: Pell stood beside the well's lean spot Nix had taken, both having
## picked it while it was free, facing the well for good): beside its goal, a body waits while the one on it is
## passing through, and chooses again (762 amended (3)'s path, 4 to 6 s) when that one chose the cell too and stays.
func _test_spot_taken(mara: Resident, square: Rect2i, home: Rect2i) -> void:
	print("
== two bodies pick one spot: the later one chooses again; one waiting on a passer-by steps on (853 amended (16)) ==")
	var other: Resident = null
	for body: GridEntity in World.townsfolk():
		if body != mara and (body as Resident).town == STORE and not (body as Resident).worker_id.begins_with(Offers.VISITOR) 				and (body as Resident).task.is_empty():
			other = body
			break
	_check(other != null, "(a second of the town's people: %s)" % [other.person if other != null else ""])
	if other == null:
		return
	var spot := Resident.NO_CELL
	var beside := Resident.NO_CELL
	for y in range(square.position.y, square.end.y):
		for x in range(square.position.x, square.end.x):
			var at := Vector2i(x, y)
			if spot != Resident.NO_CELL or not World.is_free(at) or World.is_link_cell(at):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if World.is_free(at + d) and not World.is_link_cell(at + d):
					spot = at
					beside = at + d
					break
	_check(spot != Resident.NO_CELL, "(a free cell of the square with a free one beside it: %s, %s)" % [spot, beside])
	if spot == Resident.NO_CELL:
		return
	var player := _player()
	var player_was: Vector2i = player.tile if player != null else Resident.NO_CELL
	if player != null:
		_put(player, _main._nearest_free(spot + Vector2i(0, 4)))  # Near: the walk by steps, not the far one.
	var other_was := {"places": other.places.duplicate(true), "doing": other.doing, "tile": other.tile, "goal": other._goal,
		"wander": other._wander_at, "spot": other._spot.duplicate(true), "activity": other.activity}
	var lean := {"use": "well", "cell": spot, "face": beside, "pose": "lean", "town": "store", "trade": "", "pair": ""}
	mara.places = {"square": square, "work": square, "home": home}
	mara.task = {}
	mara.activity = ""
	mara.doing = Resident.doing_now(mara.trade, mara.type, mara.worker_id)  # Its clock's: no new pick from a changed doing.
	_put(mara, beside)
	other.places = {"square": square, "work": square, "home": home}
	other.doing = Resident.doing_now(other.trade, other.type, other.worker_id)
	_put(other, spot)
	other._goal = spot
	other._spot = lean.duplicate()
	other._route.clear()
	other._wander_at = World.tick + 100000  # It stays there through the row.
	mara._spot = lean.duplicate()
	mara._goal = spot
	mara._route.clear()
	mara._retry_at = -1
	mara._rise_until = -1  # No get-up left from the rows before.
	mara.next_move_tick = World.tick  # Nor a step's wait (TASK 108's mend): the row times the retry alone.
	_check(not mara._far(), "(the two near a player: the steps' walk)")
	var start := World.tick
	var limit := Resident.PATH_RETRY_TICKS + Resident.PATH_RETRY_SPREAD + Resident.LOOK_EVERY + 20
	for i in limit:  # Its own ticks alone (Main's sync would let go a spot its places don't list, 197 amended (1)).
		if mara._goal != spot and (mara._goal != mara.tile or mara.tile != beside):
			break  # Chosen again: a new goal, or one a step away reached in the same tick (TASK 108's mend).
		World.tick += 1
		mara._sim_tick()
	var took := World.tick - start
	_check(other.tile == spot and mara._goal != spot and (mara._goal != mara.tile or mara.tile != beside) and took <= Resident.PATH_RETRY_TICKS + Resident.PATH_RETRY_SPREAD + Resident.LOOK_EVERY,
		"its spot taken by one who chose it too and stays: within 6 s it has chosen again (goal %s, %d ticks; the other still on %s)" % [mara._goal, took, other.tile])
	var from := beside
	for i in 40:
		if mara.tile != from:
			break
		World.tick += 1
		mara._sim_tick()
	_check(mara.tile != from, "and is moving (%s to %s)" % [from, mara.tile])
	# One passing through: it waits beside its goal, then steps on when the cell is free.
	_put(mara, beside)
	_put(other, spot)
	other._goal = _main._nearest_free(spot + Vector2i(6, 0))  # Its way lies on: it stands on the spot only for now.
	other._wander_at = World.tick + 100000
	mara._goal = spot
	mara._route.clear()
	mara._retry_at = -1
	for i in 20:
		World.tick += 1
		mara._step()  # Its steps alone: the passer-by held where it stands.
	_check(other.tile == spot and mara._goal == spot and mara.tile == beside and mara._retry_at < 0,
		"its spot held by one passing through: it waits beside it, its goal kept (%s at %s, retry %d)" % [mara._goal, mara.tile, mara._retry_at])
	_put(other, other._goal)
	for i in 40:
		if mara.tile == spot:
			break
		World.tick += 1
		mara._step()
	_check(mara.tile == spot, "the passer-by gone on, it steps onto its spot (%s)" % [mara.tile])
	other.places = other_was["places"]
	other.doing = other_was["doing"]
	other._spot = other_was["spot"]
	other._wander_at = other_was["wander"]
	other.activity = other_was["activity"]
	_put(other, other_was["tile"])
	other._goal = other_was["goal"]
	other._route.clear()
	if player != null:
		_put(player, player_was)


## 875 amended (5) (ui-design's joined night look on maps' 8fb9940fc, C:/dev/review/ui-design/looks/look_mug2_8fb9940fc/:
## from 03:00 every lodger changed seat each quarter hour, _free_spot never giving back the one it stands on): a lodger
## in HOME on a seat keeps it till the spell ends; a body with a bed goes to it as ever.
func _test_lodger_keeps_seat(rolf: String) -> void:
	var sitter := _body(rolf) if _body(rolf) != null else (World.townsfolk()[0] as Resident if not World.townsfolk().is_empty() else null)
	if sitter == null:
		_check(false, "(a body to sit the night)")
		return
	var was := {"places": sitter.places, "doing": sitter.doing, "tile": sitter.tile, "spot": sitter._spot, "goal": sitter._goal,
		"wander": sitter._wander_at, "activity": sitter.activity, "keep": Resident.keep_moving, "task": sitter.task}
	Resident.keep_moving = true
	var night := -1.0
	for q in 32:  # An hour of his sleep spell by his own clock, from midnight on.
		DayNight.set_hour(q * 0.25)
		if Resident.doing_now(sitter.trade, sitter.type, sitter.worker_id) == Resident.Doing.HOME:
			night = q * 0.25
			break
	_check(night >= 0.0, "(%s's sleep spell by his own clock: from %.2f)" % [sitter.person, night])
	if night < 0.0:
		return
	DayNight.set_hour(night + 0.25)
	var seats: Array = []
	var cells: Array[Vector2i] = []
	var cell := _town_cell(Vector2i(-1, -1))
	while cells.size() < 3 and cell != Vector2i(-1, -1):
		cells.append(cell)
		var next := Vector2i(-1, -1)
		for y in 10:
			for x in 16:
				var at := Vector2i(x, y)
				if next == Vector2i(-1, -1) and not at in cells and World.is_free(at) and Stockpile.place_at(World.holdings, TOWN, at) == STORE 						and World.distance(at, cells[0]) >= 2:
					next = at
		cell = next
	_check(cells.size() == 3, "(three free cells of the store for seats: %s)" % [cells])
	if cells.size() < 3:
		return
	var room := Rect2i(cells[0], Vector2i.ONE).merge(Rect2i(cells[1], Vector2i.ONE)).merge(Rect2i(cells[2], Vector2i.ONE))
	for at: Vector2i in cells:
		seats.append({"use": "inn", "cell": at, "face": at + Vector2i(0, 1), "pose": "sit", "town": "store", "trade": "", "pair": ""})
	sitter.task = {}
	sitter.places = {"inn": room, "square": room, "home": room, "work": room, "well": room, "temple": room, "bed": Rect2i(),
		"spots": {"inn": seats, "square": seats, "temple": seats, "well": seats, "home": seats}}
	_put(sitter, cells[0])
	sitter.doing = Resident.Doing.HOME
	sitter._spot = (seats[0] as Dictionary).duplicate()
	sitter._goal = cells[0]
	sitter._route.clear()
	sitter._retry_at = -1
	sitter._rise_until = -1
	sitter._wander_at = World.tick  # A stroll due now.
	sitter.activity = ""
	World.face(sitter, Vector2i(0, -1))  # Put on its seat with its back to the table (maps' look on 659186cfe: stood an hour, never sat).
	var quarter := maxi(DayNight.day_steps / 96, Resident.STROLL_TICKS + Resident.STROLL_SPREAD)
	var tiles: Array[Vector2i] = []
	var doings := {}
	for q in 4:
		for i in quarter:
			World.tick += 1
			sitter._sim_tick()
		tiles.append(sitter.tile)
		doings[Resident.Doing.keys()[sitter.doing]] = true
	_check(doings.keys() == ["HOME"] and tiles.all(func(at: Vector2i) -> bool: return at == cells[0]) and sitter._goal == cells[0],
		"a lodger in HOME on a seat at %.2f: four quarter hours, one seat (%s, %s, goal %s)" % [night + 0.25, tiles, doings.keys(), sitter._goal])
	_check(sitter.facing == Vector2i(0, 1) and sitter.activity == "sit", "held on his seat, he turns to it and sits (facing %s, activity \"%s\")" % [sitter.facing, sitter.activity])
	# A body with a bed: no seats asked in HOME, its bed as ever.
	var bed := Rect2i(cells[1], Vector2i.ONE)
	sitter.places = {"inn": room, "square": room, "home": room, "work": room, "well": room, "temple": room, "bed": bed}
	sitter._spot = {}
	sitter._goal = Resident.NO_CELL
	sitter._pick_goal()
	_check(sitter._spot_use() == "" and sitter._spot.is_empty() and (not sitter._abed_time() or bed.has_point(sitter._goal)),
		"a body with a bed in HOME: no seat asked, its bed when abed (abed %s, goal %s)" % [sitter._abed_time(), sitter._goal])
	sitter.places = was["places"]
	sitter.doing = was["doing"]
	sitter._spot = was["spot"]
	sitter._wander_at = was["wander"]
	sitter.activity = was["activity"]
	sitter.task = was["task"]
	_put(sitter, was["tile"])
	sitter._goal = was["goal"]
	sitter._route.clear()
	Resident.keep_moving = was["keep"]


func _sync() -> void:
	# TASK 98: these rows send folk "away" to clear the town, and in play an away owner keeps their bed (Main._house);
	# here they give it up first, so the town's beds go to who is left as before the owners.
	var owners: Dictionary = _main._home_owners.get(STORE, {})
	for who: String in owners.keys():
		if bool(World.production.worker(who).get("away", false)):
			owners.erase(who)
	_main._sync_residents()
	World.step()


func _body(who: String) -> Resident:
	for body: GridEntity in World.townsfolk():
		if (body as Resident).worker_id == who:
			return body
	return null


func _step_until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		World.step()


# --- helpers ------------------------------------------------------------------

func _told_to_stay(pet: Companion) -> void:
	pet._serial += 1
	pet._set_stance(Companion.Stance.HOLD, pet._serial, "test")
	pet._instruction = "Player just said to you: \"Stay here.\""
	pet._instruction_tick = World.tick


func _settle(pet: Companion) -> void:
	pet.stance = Companion.Stance.GUARD
	pet._instruction = ""


func _put(entity: GridEntity, tile: Vector2i) -> void:
	if entity != null and entity.tile != tile:
		World._relocate(entity, tile)


## A free, walkable cell of the store's ground, not [param besides].
func _town_cell(besides: Vector2i) -> Vector2i:
	for y in 10:
		for x in 16:
			var at := Vector2i(x, y)
			if at != besides and World.is_free(at) and Stockpile.place_at(World.holdings, TOWN, at) == STORE:
				return at
	return Vector2i(-1, -1)


func _trade() -> String:
	return str(_main._records[Net.player_id].companion.get("traits", {}).get("trade", ""))


func _pet_name() -> String:
	return String(_main._records[Net.player_id].companion.get("name", ""))


func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			return entity
	return null


func _companion() -> Companion:
	for entity in World.get_entities():
		if entity is Companion and entity.spawned:
			return entity
	return null


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


## Decision 931: two of a stranger's six greetings tell (the town's name and
## its want; who would be glad of a hand), each with a fixed line for no
## mind, and fall back to the plain good day when the town wants nothing.
func _test_telling_greetings() -> void:
	var want := {"words": "fish", "town_name": "Umbrage", "person": "Snagfin", "trade": "merchant"}
	var tell := Resident.stranger_cue(Resident.TELL_WANT, "Jeff", "Hazel", "farmer", want)
	_check(tell.get("text") == "Jeff is a stranger to you; you tell them they've come to Umbrage, and that the town is short of fish just now."
		and tell.get("say") == "You've come to Umbrage. We're short of fish just now.", "the want told, with its fixed line (%s)" % [tell])
	var who := Resident.stranger_cue(Resident.TELL_WHO, "Jeff", "Hazel", "farmer", want)
	_check(who.get("text") == "Jeff is a stranger to you; you tell them your name and your trade, and that Snagfin the merchant would be glad of fish."
		and who.get("say") == "I'm Hazel, the farmer here. Snagfin would be glad of fish, if you come by some.", "who would be glad of it, named (%s)" % [who])
	var gone := want.duplicate()
	gone.erase("person")
	_check(Resident.stranger_cue(Resident.TELL_WHO, "Jeff", "Hazel", "farmer", gone).get("say") == "You've come to Umbrage. We're short of fish just now.",
		"no body to walk to: nobody named, the town's want told")
	var own := want.duplicate()
	own["self"] = true
	_check(Resident.stranger_cue(Resident.TELL_WHO, "Jeff", "Snagfin", "merchant", own).get("say") == "I'm Snagfin, the merchant here, and I'd be glad of fish, if you come by some.",
		"the speaker wants it: says so of themselves")
	_check(Resident.stranger_cue(Resident.TELL_WHO, "Jeff", "Snagfin", "", own).get("say") == "I'm Snagfin, and I'd be glad of fish, if you come by some.", "no trade word: the name alone")
	for pick: String in [Resident.TELL_WANT, Resident.TELL_WHO]:
		var plain := Resident.stranger_cue(pick, "Jeff", "Hazel", "farmer", {})
		_check(plain.get("text") == Resident.HAIL_PLAIN % "Jeff" and not plain.has("say"), "the town wants nothing: the plain good day, no fixed line (%s)" % pick)
	_check(Resident.stranger_cue(Resident.TELL_WANT, "Jeff", "Hazel", "farmer", {"words": "fish"}).get("text") == Resident.HAIL_PLAIN % "Jeff", "no town name: the plain good day")
	var sought := {"good": "sought", "words": "someone brought home", "town_name": "Umbrage"}
	for pick: String in [Resident.TELL_WANT, Resident.TELL_WHO]:
		_check(Resident.stranger_cue(pick, "Jeff", "Hazel", "farmer", sought).get("say") == "You've come to Umbrage. One of ours is out there somewhere, not yet home. We'd be glad to see them brought back.",
			"the town's sought: told as one of theirs not yet home, nobody named (%s)" % pick)
	for each: String in Resident.HAIL_STRANGER:
		var cue := Resident.stranger_cue(each, "Jeff", "Hazel", "farmer", want)
		_check(not str(cue.get("text", "")).contains("what brings") and not str(cue.get("text", "")).contains("come from"), "no greeting asks a newcomer why or whence (%s)" % each)


## A _sync_residents entry for the cap's cases (333 amended (4)): at [param at], of [param town].
static func _cap_entry(key: String, at: Vector2i, town: String, extra := {}) -> Dictionary:
	var each := {"key": key, "name": key, "trade": "farmer", "player": "", "town": town, "type": "", "places": {"square": Rect2i(at, Vector2i.ONE)}}
	each.merge(extra, true)
	return each


## Who stands under RESIDENTS_MAX (333 amended (4), the coordinator's ruling, 11-14): by rank, then
## nearness, a standing body held; never the order the sync found them in. Main._cap_pick on made-up
## candidates and players (the test room is too small for sight and margins), its cut list cleared
## before and put back after.
func _test_cap_rank() -> void:
	print("\n== under the cap: the stall's keeper, a sought one, the healer and a camp's trader stand in a full town; nobody seen goes, nobody cut comes back within the hour (333 amended (4)) ==")
	var cut_was: Dictionary = _main._cap_cut.duplicate()
	var over_was: Dictionary = _main._cap_over_hour.duplicate()
	_main._cap_cut.clear()
	# A full town through _sync_residents (last of all, so no case after it meets the bodies it moves): Rolf
	# at the test town's store, 19 more residents, and he keeps his body, the cap kept (before it the town's
	# folk filled the twelve first by id and he had none).
	var rule: Dictionary = World.economy.rules.get("vendor", {}) if World.economy != null else {}
	if not rule.is_empty():
		var towns_was: Array = (rule.get("towns", []) as Array).duplicate()
		rule["towns"] = [STORE]
		_main._sync_residents()
		var rolf := _body(Offers.VENDOR + STORE)
		var crowd: Array[String] = []
		for i in 19:
			var crowd_id := "rs-crowd%02d" % i
			if World.towns.note_rescue(STORE, crowd_id, "Crowd%d" % i, "carpenter"):
				crowd.append(crowd_id)
		_main._sync_residents()
		_check(rolf != null and crowd.size() == 19 and _body(Offers.VENDOR + STORE) == rolf and rolf.spawned and World.townsfolk().size() == Main.RESIDENTS_MAX,
			"the stall's keeper and 19 more residents: he keeps his body, %d bodies in all (%d)" % [Main.RESIDENTS_MAX, World.townsfolk().size()])
		for crowd_id in crowd:
			World.production.set_away(crowd_id, true)
		rule["towns"] = towns_was
		_main._cap_cut.clear()
		_main._sync_residents()
	else:
		_check(true, "(no vendor rule: the full town through the sync skipped)")
	_main._cap_cut.clear()
	var hut := "%s/cap_hut" % TOWN
	World.holdings._places[hut] = {"id": hut, "area": TOWN, "key": "cap_hut", "cell": Vector2i(70, 0), "name": "a healer's hut", "kind": "healers_hut",
		"radius": 1, "worth": 0, "start": ""}
	var hour := maxf(DayNight.day_steps / 24.0, 1.0)
	var now := 40.0 * DayNight.day_steps
	var me: Array[Vector2i] = [Vector2i(0, 0)]
	var ids := {"cap-player": true}
	# 19 residents nearest the player, the four who must stand farther off than any of them.
	var town := {}
	for i in 19:
		var key := "cap-folk%02d" % i
		town[key] = _cap_entry(key, Vector2i(2 + i, 0), STORE)
	var must := {Offers.VENDOR + STORE: _cap_entry(Offers.VENDOR + STORE, Vector2i(50, 0), STORE, {"trade": ""}),
		"cap-sought": _cap_entry("cap-sought", Vector2i(60, 0), STORE, {"sought": "cap-sought", "strayed": true}),
		"medicine_man:" + hut: _cap_entry("medicine_man:" + hut, Vector2i(70, 0), hut, {"trade": "medicine_man"}),
		Offers.CAMP_TRADER + "cap": _cap_entry(Offers.CAMP_TRADER + "cap", Vector2i(80, 0), "cap", {"trade": ""})}
	var wanted := town.duplicate()
	wanted.merge(must)
	_main._cap_pick(wanted, {}, me, ids, now)
	var nearest := range(8).all(func(i: int) -> bool: return wanted.has("cap-folk%02d" % i))
	_check(wanted.size() == Main.RESIDENTS_MAX and must.keys().all(func(k: String) -> bool: return wanted.has(k)) and nearest,
		"19 residents, the stall's keeper, a sought one, the healer's keeper and a camp's trader: those four and the 8 nearest residents (%s)" % [wanted.keys()])
	var again := town.duplicate()
	again.merge(must)
	_main._cap_pick(again, {}, me, ids, now)
	_check(again.keys() == wanted.keys(), "the same world: the same twelve, in the same order")
	_main._cap_cut.clear()
	# Umbrage's sum (the coordinator's case): 10 residents standing round the player, Rolf and Hob standing
	# off; then an 11th and a 12th led home, standing beside the player: both keepers still stand.
	var umbrage := {}
	var bodies_now := {}
	for i in 12:
		var key := "cap-home%02d" % i
		umbrage[key] = _cap_entry(key, Vector2i(6 + i, 3), STORE)
		if i < 10:
			bodies_now[key] = {"tile": Vector2i(6 + i, 3), "escort": "", "trade": "farmer"}
	for keeper: String in [Offers.VENDOR + STORE, "medicine_man:" + hut]:
		umbrage[keeper] = must[keeper]
		bodies_now[keeper] = {"tile": (must[keeper]["places"]["square"] as Rect2i).position, "escort": "", "trade": str(must[keeper]["trade"])}
	for led in ["cap-home10", "cap-home11"]:
		bodies_now[led] = {"tile": Vector2i(1, 1), "escort": "", "trade": "farmer"}
		var pick_now := umbrage.duplicate()
		_main._cap_pick(pick_now, bodies_now, me, ids, now)
		_check(pick_now.size() == Main.RESIDENTS_MAX and pick_now.has(Offers.VENDOR + STORE) and pick_now.has("medicine_man:" + hut),
			"%s led home beside the player: Rolf and Hob both stand, an ordinary resident out of sight goes" % led)
		for key: String in bodies_now.keys():
			if not pick_now.has(key):
				bodies_now.erase(key)
	_main._cap_cut.clear()
	# Umbrage by day with Rolf on (the coordinator's cases): 9 residents, Rolf, Hob and two visitors (visitors.most);
	# then three companions left to rest. What goes in their place is named by kind.
	var day := {}
	var day_bodies := {}
	for i in 9:
		var key := "cap-day%02d" % i
		day[key] = _cap_entry(key, Vector2i(30 + 2 * i, 0), STORE)
		day_bodies[key] = {"tile": Vector2i(30 + 2 * i, 0), "escort": "", "trade": "farmer"}
	for keeper: String in [Offers.VENDOR + STORE, "medicine_man:" + hut]:
		day[keeper] = must[keeper]
		day_bodies[keeper] = {"tile": (must[keeper]["places"]["square"] as Rect2i).position, "escort": "", "trade": str(must[keeper]["trade"])}
	for v in 2:
		var key := Offers.VISITOR + "cap%d" % v
		day[key] = _cap_entry(key, Vector2i(10 + v, 5), STORE, {"trade": ""})
	var pick_day := day.duplicate()
	_main._cap_pick(pick_day, day_bodies, me, ids, now)
	var gone_kinds := day.keys().filter(func(k: String) -> bool: return not pick_day.has(k)).map(func(k: String) -> String: return Main._cap_kind(k, day[k]))
	_check(pick_day.has(Offers.VENDOR + STORE) and pick_day.has("medicine_man:" + hut) and pick_day.has(Offers.VISITOR + "cap0") and pick_day.has(Offers.VISITOR + "cap1")
		and gone_kinds == ["farmer"], "Umbrage by day, two visitors in: Rolf and Hob stand; the one gone is a resident, the farthest (%s)" % [gone_kinds])
	_main._cap_cut.clear()
	for c in 3:
		var key := "companion:cap-r%d" % c
		day[key] = _cap_entry(key, Vector2i(60 + c, 0), STORE, {"player": "cap-r%d" % c})
	pick_day = day.duplicate()
	_main._cap_pick(pick_day, day_bodies, me, ids, now)
	gone_kinds = day.keys().filter(func(k: String) -> bool: return not pick_day.has(k)).map(func(k: String) -> String: return Main._cap_kind(k, day[k]))
	_check(pick_day.has(Offers.VENDOR + STORE) and pick_day.has("medicine_man:" + hut) and range(3).all(func(c: int) -> bool: return pick_day.has("companion:cap-r%d" % c))
		and gone_kinds == ["farmer", "farmer", "farmer", "farmer"], "and three companions left to rest: Rolf, Hob, the companions and the visitors stand; four residents go (%s)" % [gone_kinds])
	_main._cap_cut.clear()
	# More of rank 0 than the cap, the keeper the farthest of them: he still stands, a companion goes.
	var crowded := {Offers.VENDOR + STORE: must[Offers.VENDOR + STORE]}
	for i in 13:
		crowded["companion:cap-q%02d" % i] = _cap_entry("companion:cap-q%02d" % i, Vector2i(i, 2), STORE, {"player": "cap-q%02d" % i})
	_main._cap_pick(crowded, {}, me, ids, now)
	_check(crowded.has(Offers.VENDOR + STORE) and crowded.size() == Main.RESIDENTS_MAX, "13 companions nearer than Rolf: Rolf stands, the farthest two companions go")
	_main._cap_cut.clear()
	# A walk there and back through a full town of 30 strung along a road, within the hour: nobody in sight
	# goes, nobody cut comes back. Bodies are made where they would be and stand there.
	var road := {}
	for i in 30:
		var key := "cap-road%02d" % i
		road[key] = _cap_entry(key, Vector2i(i * 10, 0), STORE)
	var bodies := {}
	var gone_at := {}
	var cuts := 0
	var seen_go := 0
	var came_back := 0
	var t := now
	var path: Array[int] = []
	for x in range(0, 300, 12):
		path.append(x)
	for x in range(300, -1, -12):
		path.append(x)
	for x: int in path:
		t += hour / 80.0
		var at: Array[Vector2i] = [Vector2i(x, 0)]
		var pick := road.duplicate()
		_main._cap_pick(pick, bodies, at, ids, t)
		for key: String in bodies.keys():
			if not pick.has(key):
				cuts += 1
				if World.distance(bodies[key]["tile"], at[0]) <= Main.CAP_SIGHT:
					seen_go += 1
				gone_at[key] = t
				bodies.erase(key)
		for key: String in pick:
			if not bodies.has(key):
				if gone_at.has(key) and t - float(gone_at[key]) < hour:
					came_back += 1
				bodies[key] = {"tile": (road[key]["places"]["square"] as Rect2i).position, "escort": "", "trade": "farmer"}
	_check(cuts > 0 and seen_go == 0 and came_back == 0 and t - now < hour,
		"there and back in %.2f of an hour: %d cut, none within %d cells of the player, none back within the hour" % [(t - now) / hour, cuts, Main.CAP_SIGHT])
	_main._cap_cut.clear()
	# The margin: a standing body out of sight keeps its place till an equal one is nearer by more than CAP_KEEP_MARGIN.
	var held := {}
	var standing := {}
	for i in 11:
		var key := "cap-held%02d" % i
		held[key] = _cap_entry(key, Vector2i(i, 1), STORE)
		standing[key] = {"tile": Vector2i(i, 1), "escort": "", "trade": "farmer"}
	held["cap-far"] = _cap_entry("cap-far", Vector2i(40, 0), STORE)
	standing["cap-far"] = {"tile": Vector2i(40, 0), "escort": "", "trade": "farmer"}
	var near_by := Main.CAP_KEEP_MARGIN - 2
	var pick := held.duplicate()
	pick["cap-new"] = _cap_entry("cap-new", Vector2i(40 - near_by, 0), STORE)
	_main._cap_pick(pick, standing, me, ids, now)
	_check(pick.has("cap-far") and not pick.has("cap-new"), "a new one %d cells nearer than a standing one out of sight: the standing one stays" % near_by)
	_main._cap_cut.clear()
	pick = held.duplicate()
	pick["cap-new"] = _cap_entry("cap-new", Vector2i(40 - Main.CAP_KEEP_MARGIN - 1, 0), STORE)
	_main._cap_pick(pick, standing, me, ids, now)
	_check(not pick.has("cap-far") and pick.has("cap-new"), "%d cells nearer: the new one stands, the standing one goes" % (Main.CAP_KEEP_MARGIN + 1))
	_main._cap_cut.clear()
	# In sight: no equal one takes a standing body's place, however near; a higher rank does, the farthest going.
	standing["cap-far"] = {"tile": Vector2i(20, 0), "escort": "", "trade": "farmer"}
	held["cap-far"] = _cap_entry("cap-far", Vector2i(20, 0), STORE)
	pick = held.duplicate()
	pick["cap-new"] = _cap_entry("cap-new", Vector2i(1, 0), STORE)
	_main._cap_pick(pick, standing, me, ids, now)
	_check(pick.has("cap-far") and not pick.has("cap-new"), "twelve standing in sight, a resident one cell off: nobody seen goes for them")
	_main._cap_cut.clear()
	pick = held.duplicate()
	pick[Offers.VISITOR + "cap"] = _cap_entry(Offers.VISITOR + "cap", Vector2i(30, 0), STORE, {"trade": ""})
	_main._cap_pick(pick, standing, me, ids, now)
	_check(pick.has(Offers.VISITOR + "cap") and not pick.has("cap-far"), "a visitor (rank 1): she stands, and the farthest standing resident goes")
	_main._cap_cut.clear()
	# More of rank 0 than the cap: the nearest stand, and the over-the-cap line is printed once a game hour.
	var kept := {}
	for i in 14:
		kept["companion:cap-p%02d" % i] = _cap_entry("companion:cap-p%02d" % i, Vector2i(3 * i, 2), STORE, {"player": "cap-p%02d" % i})
	_main._cap_over_hour.erase(World.zone.name)
	_main._cap_pick(kept, {}, me, ids, now)
	_check(kept.size() == Main.RESIDENTS_MAX and not kept.has("companion:cap-p12") and not kept.has("companion:cap-p13")
		and int(_main._cap_over_hour.get(World.zone.name, -1)) == int(now / hour),
		"14 companions kept by players: the 12 nearest stand, the line printed for the hour (%s)" % [kept.keys()])
	# Rank 0 by the window's reach: a standing body within PERSON_REACH + 1 of a player, a trading one within HEARING_RANGE.
	var plain := _cap_entry("cap-x", Vector2i.ZERO, STORE)
	var reach: int = World.PERSON_REACH + 1
	_check(_main._cap_rank("cap-x", plain, {"tile": Vector2i.ZERO, "escort": "", "trade": "farmer"}, reach, {}) == 0
		and _main._cap_rank("cap-x", plain, {"tile": Vector2i.ZERO, "escort": "", "trade": "farmer"}, reach + 1, {}) == 2
		and _main._cap_rank("cap-x", plain, {"tile": Vector2i.ZERO, "escort": "", "trade": "smith"}, Main.HEARING_RANGE, {}) == 0
		and _main._cap_rank("cap-x", plain, {"tile": Vector2i.ZERO, "escort": "", "trade": "smith"}, Main.HEARING_RANGE + 1, {}) == 2
		and _main._cap_rank("cap-x", plain, {}, 0, {}) == 2,
		"a body within %d cells, a smith within %d: rank 0; farther, or no body yet: 2" % [reach, Main.HEARING_RANGE])
	_check(_main._cap_rank("cap-x", plain, {"tile": Vector2i.ZERO, "escort": "cap-player", "trade": ""}, 50, {}) == 0
		and _main._cap_rank("cap-x", plain, {}, 50, {"cap-x": true}) == 0,
		"one a player leads, or one carrying a player's ask: rank 0 wherever they are")
	_test_cap_working(now, hour, me, ids)
	World.holdings._places.erase(hut)
	_main._cap_cut = cut_was
	_main._cap_over_hour = over_was


## A world step from [param day_start] in the next 48 game hours (of [param hour] steps) when [param key] of
## [param trade] is at work ([param working] true) or not, by Main._cap_working; -1.0 for none.
func _cap_hour_when(key: String, trade: String, day_start: float, hour: float, working: bool) -> float:
	var each := _cap_entry(key, Vector2i.ZERO, STORE, {"trade": trade})
	for h in 48:
		var t := day_start + (h + 0.5) * hour
		if _main._cap_working(key, each, t) == working:
			return t
	return -1.0


## Working tradesmen at a window (333 amended (5), the coordinator's approval, 11-14): rank 0 through
## their stint, never held out by the hour's cut; over the cap the working go first, the farthest first.
func _test_cap_working(now: float, hour: float, me: Array[Vector2i], ids: Dictionary) -> void:
	print("\n== under the cap: the merchant at his counter and the smith at the forge stand through their working hours; over the cap the farthest working one goes (333 amended (5)) ==")
	for trade: String in ["merchant", "smith"]:
		var key := "cap-%s" % trade
		var at_work := _cap_hour_when(key, trade, now, hour, true)
		var off_work := _cap_hour_when(key, trade, now, hour, false)
		_check(at_work >= 0.0 and off_work >= 0.0, "(the %s's day has working hours and others: steps %.0f and %.0f)" % [trade, at_work, off_work])
		if at_work < 0.0:
			continue
		# A full town: twelve farmers standing along the square's south side, 6 cells off the road the player
		# walks (in sight, out of a window's reach), the counter 60 cells east.
		var square := {}
		var standing := {}
		for i in 12:
			var folk := "cap-sq%02d" % i
			square[folk] = _cap_entry(folk, Vector2i(2 * i, 6), STORE)
			standing[folk] = {"tile": Vector2i(2 * i, 6), "escort": "", "trade": "farmer"}
		var counter := Vector2i(60, 0)
		var him := _cap_entry(key, counter, STORE, {"trade": trade})
		square[key] = him
		# The player walks from the square to the counter, a cell a step, in his working hours.
		_main._cap_cut.clear()
		_main._cap_cut[key] = at_work - hour * 0.25  # Cut a quarter hour ago: the hour's rule never holds him out at work.
		var bodies := standing.duplicate(true)
		var missing_at: Array[int] = []
		var seen_go := 0
		for x in range(0, counter.x - 1):
			var player_at: Array[Vector2i] = [Vector2i(x, 0)]
			var pick := square.duplicate()
			_main._cap_pick(pick, bodies, player_at, ids, at_work + x * 0.01)
			if not pick.has(key):
				missing_at.append(x)
			for folk: String in bodies.keys():
				if not pick.has(folk):
					if World.distance(bodies[folk]["tile"], player_at[0]) <= Main.CAP_SIGHT and folk != key:
						seen_go += 1
					bodies.erase(folk)
			for folk: String in pick:
				if not bodies.has(folk):
					bodies[folk] = {"tile": (square[folk]["places"]["square"] as Rect2i).position, "escort": "", "trade": str(square[folk]["trade"])}
		_check(missing_at.is_empty() and bodies.has(key), "cap full, the walk from the square to the counter in his working hours: the %s stands there all the way, at %d cells as within %d (missing at %s)" % [
			trade, counter.x, Main.CAP_SIGHT, missing_at])
		_check(bodies.size() == Main.RESIDENTS_MAX, "the cap kept: %d bodies; one farmer went for him (%d in sight then: a higher rank takes a seen one's place, 333 amended (4))" % [bodies.size(), seen_go])
		# Twelve within a window's reach of the player (they must stand, 333 amended (4)) come before him at work.
		_main._cap_cut.clear()
		var reach_bodies := {}
		var reach_town := {key: him}
		for i in 12:
			var folk := "cap-rc%02d" % i
			reach_town[folk] = _cap_entry(folk, Vector2i(i % 4 - 1, i / 4 - 1), STORE)
			reach_bodies[folk] = {"tile": Vector2i(i % 4 - 1, i / 4 - 1), "escort": "", "trade": "farmer"}
		_main._cap_pick(reach_town, reach_bodies, me, ids, at_work)
		_check(not reach_town.has(key) and reach_town.size() == Main.RESIDENTS_MAX,
			"twelve standing within a window's reach of the player: they stand, the %s at work waits (who must stand before the working)" % trade)
		# Off work he is an ordinary resident again: far off, out of sight, cut for those standing.
		_main._cap_cut.clear()
		var pick_off := square.duplicate()
		_main._cap_pick(pick_off, standing, me, ids, off_work)
		_check(not pick_off.has(key), "off work, 60 cells from the player in a full town: the %s goes, a resident like any other" % trade)
		# Within the hour's cut, off work: kept out; at work: back.
		_main._cap_cut.clear()
		_main._cap_cut[key] = off_work - hour * 0.25
		var pick_cut := square.duplicate()
		_main._cap_pick(pick_cut, standing, [counter] as Array[Vector2i], ids, off_work)
		_check(not pick_cut.has(key), "cut a quarter hour ago and off work: not back within the hour, the player beside the counter")
	_main._cap_cut.clear()
	# The order over the cap: ten companions and Rolf (who must stand, the farthest of all), two smiths at work
	# nearer than any of them: thirteen of rank 0 with Rolf, so one goes, and it is a smith, the farther.
	var at_work := _cap_hour_when("cap-smith-a", "smith", now, hour, true)
	if at_work >= 0.0:
		var crowd := {Offers.VENDOR + STORE: _cap_entry(Offers.VENDOR + STORE, Vector2i(90, 0), STORE, {"trade": ""})}
		for i in 10:
			crowd["companion:cap-w%02d" % i] = _cap_entry("companion:cap-w%02d" % i, Vector2i(30 + i, 0), STORE, {"player": "cap-w%02d" % i})
		crowd["cap-smith-a"] = _cap_entry("cap-smith-a", Vector2i(12, 0), STORE, {"trade": "smith"})
		crowd["cap-smith-b"] = _cap_entry("cap-smith-b", Vector2i(16, 0), STORE, {"trade": "smith"})
		_main._cap_over_hour.erase(World.zone.name)
		var pick := crowd.duplicate()
		_main._cap_pick(pick, {}, me, ids, at_work)
		var gone: Array = crowd.keys().filter(func(k: String) -> bool: return not pick.has(k))
		_check(gone == ["cap-smith-b"] and pick.size() == Main.RESIDENTS_MAX,
			"thirteen of rank 0 (Rolf, 10 companions, 2 smiths at work nearer than all): the one gone is a working smith, the farther (%s)" % [gone])
		_check(int(_main._cap_over_hour.get(World.zone.name, -1)) == int(at_work / hour), "and the over-the-cap line printed for the hour, kinds counted")
	_main._cap_cut.clear()


func _test_hails() -> void:
	print("\n== a resident with something to say hails a player come near, once a day, one a minute, the lowest ask (decision 554) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	var pid: String = player.player_id
	var now := World.production.now()
	var today := Townsfolk.day_of(now)
	# The lively trial's switch (554 amended): the user turn by townsfolk.json hail.lively, for the shared cues only; strict one edit away.
	var hail_rules: Dictionary = Townsfolk.rules().get("hail", {})
	var was_lively: Variant = hail_rules.get("lively")
	hail_rules["lively"] = true
	var news_turn := str(mara.hail_ask("Jeff", {"kind": "news", "text": "I heard today that a cart broke."}, 1).get("user", ""))
	var plea_turn := str(mara.hail_ask("Jeff", {"kind": "plea", "text": "I owe the town 3 gold; could you spare some of it?"}, 2).get("user", ""))
	_check(news_turn.contains("in your own colour") and news_turn.contains("no weather, no cause") and not plea_turn.contains("in your own colour") and plea_turn.contains("add no place, cause, name or detail"),
		"lively on: the news takes the trial's bounded turn, a plea keeps the strict one")
	hail_rules["lively"] = false
	news_turn = str(mara.hail_ask("Jeff", {"kind": "news", "text": "I heard today that a cart broke."}, 3).get("user", ""))
	_check(not news_turn.contains("in your own colour") and news_turn.contains("add no place, cause, name or detail"), "lively off: the strict sentence for all")
	if was_lively == null:
		hail_rules.erase("lively")
	else:
		hail_rules["lively"] = was_lively
	_check(mara != null and mara.person == "Mara", "(Mara the cook stands in the town)")
	# The cues, pure: the first that applies, none said twice.
	var card := Townsfolk.card_of(World.production, "rs-mara")
	card.erase("hails")
	World.production.set_card("rs-mara", card)
	var cue := Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "")
	_check(cue.get("kind") == "greeting" and "Jeff is a stranger to you" in str(cue.get("text", "")), "nothing else to say: a greeting by standing, a stranger (%s)" % [cue])
	# A stranger's greeting is each resident's own; one the town knows of is greeted as such (playtest's reward tour).
	var own_text: String = Resident.stranger_cue(Resident.HAIL_STRANGER[absi(hash("rs-mara")) % Resident.HAIL_STRANGER.size()], "Jeff", "", "", {})["text"]
	_check(cue.get("text") == own_text, "her own of the stranger greetings, by her id (%s)" % [cue])
	var picks := {}
	for n in 40:
		picks[absi(hash("rs-folk%02d" % n)) % Resident.HAIL_STRANGER.size()] = true
	_check(picks.size() >= 4, "a town's residents spread over the greetings (%d of %d)" % [picks.size(), Resident.HAIL_STRANGER.size()])
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "", Offers.ctx, [], true, "they brought 10 ore to the store")
	_check(cue.get("text") == "Jeff is a stranger to you, but you have heard of them: they brought 10 ore to the store. You greet them as someone whose name has reached you, and say what you heard.",
		"known of: greeted as one whose name has reached her (%s)" % [cue])
	var known_body := _body("rs-mara")
	if known_body != null:
		var no_known: String = _main._known_of(known_body, "pid-never-here")
		_check(no_known.is_empty(), "nothing known of one never here (%s)" % [no_known])
		_main._hand_ins_known["pid-ore|" + known_body.town] = "10 ore"
		_check(_main._known_of(known_body, "pid-ore") == "they brought 10 ore to the store", "their hand-in at her town's store is what she has heard")
		_main._hand_ins_known.erase("pid-ore|" + known_body.town)
	var sky := "It is noon in high summer; the sky is clear"
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, sky)
	_check(cue.get("kind") == "sky" and cue.get("text") == sky + ".", "the sky before the greeting (%s)" % [cue])
	Townsfolk._remember(STORE, "A wagon was struck on the road to the market", "Mara", true, now)
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, sky)
	_check(cue.get("kind") == "news" and cue.get("text") == "I heard today that a wagon was struck on the road to the market.", "what the town noted today before the sky (%s)" % [cue])
	var log: Array = Offers._call(Offers.ctx, "memory", [STORE])
	var entry: Dictionary = log.back()
	entry["tier"] = TownMemory.MEMORY
	entry["ruling"] = {"ruling": "accept", "because": "two saw it", "step": now}
	Offers._call(Offers.ctx, "set_memory", [STORE, log])
	Resident.hail_done(World.production, "rs-mara", pid, cue, today, "")
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "")
	_check(cue.get("kind") == "ruling" and cue.get("text") == "I heard the lawspeaker rule today that a wagon was struck on the road to the market, because two saw it.",
		"the news said once, the ruling of today with his because (%s)" % [cue])
	Resident.hail_done(World.production, "rs-mara", pid, cue, today, "")
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, sky)
	_check(cue.get("kind") == "sky", "then the sky")
	Resident.hail_done(World.production, "rs-mara", pid, cue, today, sky)
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, sky)
	_check(cue.get("kind") == "greeting", "the same sky again: the greeting")
	Resident.hail_done(World.production, "rs-mara", pid, cue, today, sky)
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, sky).is_empty(), "everything said: nothing")
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "It is dusk; rain falls").get("kind") == "sky", "the sky turned: that")
	card = Townsfolk.card_of(World.production, "rs-mara")
	_check(Resident.hailed_today(card, pid, today) and not Resident.hailed_today(card, pid, today + 1) and card["hails"]["said"].size() == 4 and card["hails"]["sky"] == sky,
		"her card remembers the day, the four things said and the sky spoken of")
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "It is dusk; rain falls", Offers.ctx, ["It is dusk; rain falls."]).is_empty(),
		"but not one this player heard today from someone else")
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Bo", World.production, now, "", Offers.ctx, [Resident.stranger_cue(Resident.HAIL_STRANGER[absi(hash("rs-mara")) % Resident.HAIL_STRANGER.size()], "Bo", "", "", {})["text"]]).get("kind") == "greeting",
		"a greeting is each resident's own: another's does not silence it")
	var undone := Townsfolk.card_of(World.production, "rs-mara")
	var said_before: int = undone["hails"]["said"].size()
	Resident.hail_undone(World.production, "rs-mara", pid, str(undone["hails"]["said"].back()))
	undone = Townsfolk.card_of(World.production, "rs-mara")
	_check(not Resident.hailed_today(undone, pid, today) and undone["hails"]["said"].size() == said_before - 1, "a hail not said gives back the day's mark and its text")
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Bo", World.production, now, "", Offers.ctx, [], false).is_empty(), "greetings capped for the day: nothing, when a greeting was all there was")
	Resident.hail_done(World.production, "rs-mara", pid, {"kind": "greeting", "text": own_text}, today, sky)
	Townsfolk._remember(STORE, "Odo saw the wagon come home", "rs-mara", true, now)
	_check(Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "").is_empty(), "their own event line is not news to them")
	log = Offers._call(Offers.ctx, "memory", [STORE])
	_check(bool(log.back().get("event", false)) and log.back().get("text") == "Odo saw the wagon come home", "the town's event lines carry the mark")
	var talk := TownMemory.note(log, "goblins did it", "rs-folk01", "", now)
	Offers._call(Offers.ctx, "set_memory", [STORE, log])
	var card2 := Townsfolk.card_of(World.production, "rs-mara")
	card2.erase("hails")
	World.production.set_card("rs-mara", card2)
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "")
	_check(cue.get("kind") == "ruling", "talk noted from speech is no news, nor their own event line nor the ruled one: the ruling (%s)" % [cue])
	Townsfolk._remember(STORE, "Odo saw the wagon come home safe", "rs-folk02", true, now + 1)
	cue = Resident.hail_cue("rs-mara", STORE, pid, "Jeff", World.production, now, "")
	_check(cue.get("text") == "I heard today that Odo saw the wagon come home safe.", "the newest event line, Odo kept his capital (%s)" % [cue])
	# Main's hail, through the voice path.
	card.erase("hails")
	World.production.set_card("rs-mara", card)
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append("%s: %s" % [data.get("speaker", ""), data.get("text", "")])
	Net.message_received.connect(heard)
	_main._hail_at.clear()
	_main._blow_at.clear()
	_main._hail_tried.clear()
	_main._mind_last_ticks = 0
	_main._resident_asks.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(5, 0)))
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "out of talking reach: nothing")
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_main._hails_tick()
	var trigger := str(_main._resident_asks[0]["ask"].get("trigger", "")) if not _main._resident_asks.is_empty() else ""
	_check(_main._resident_asks.size() == 1 and trigger.begins_with("hail: news, Mara to "), "within reach: her hail is queued as an ask, the news first (%s)" % trigger)
	World.step()
	var user := str(mind.asks[0].get("user", "")) if not mind.asks.is_empty() else ""
	_check(mind.asks.size() == 1 and "comes within speaking distance of you" in user and "One thing is on your mind: I heard today that" in user and "not the words above" in user,
		"the mind is asked for one line on that one thing (%s)" % user)
	_check(spoken == ["Mara: The kitchen's warm, at least."], "and what it says goes out as speech, 336's path (%s)" % [spoken])
	_check(Resident.hailed_today(Townsfolk.card_of(World.production, "rs-mara"), pid, today), "her card remembers the hail")
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "not twice today")
	var again := func() -> void:
		var fresh := Townsfolk.card_of(World.production, "rs-mara")
		fresh["hails"]["to"].erase(pid)
		World.production.set_card("rs-mara", fresh)
		_main._hail_tried.clear()
	again.call()
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "a hail in their hearing within the minute (her answer counts too): nothing")
	_main._hail_at.clear()
	_main._guides[pid] = Guide.new({})
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "led by a companion: nothing")
	_main._guides.erase(pid)
	player.hurt_tick = World.tick
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "a blow taken just now: nothing")
	player.hurt_tick = -100000
	_main._blow_at[pid] = World.tick
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "a blow given just now: nothing")
	_main._blow_at.clear()
	_main._mind_last_ticks = 999
	_main._mind_slow_at = World.tick
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "the mind slow over its last answer: nothing")
	_main._mind_last_ticks = 0
	_main._resident_asks.append({"body": 0, "ask": {"serial": 0, "trigger": "a plea", "speaker": "Someone"}, "at": World.tick, "player": "", "peer": -1})
	_main._hails_tick()
	_check(_main._resident_asks.size() == 1 and not Resident.hailed_today(Townsfolk.card_of(World.production, "rs-mara"), pid, today),
		"an ask waiting: no hail, and none counted")
	_main._resident_asks.clear()
	_main._hails_tick()
	trigger = str(_main._resident_asks[0]["ask"].get("trigger", "")) if not _main._resident_asks.is_empty() else ""
	_check(_main._resident_asks.size() == 1 and trigger.begins_with("hail: ruling"), "free again: the next thing she has to say, the ruling (%s)" % trigger)
	_main._resident_asks.clear()
	# The greeting cap (the coordinator, after the soak): three a player a day from the whole town.
	var capped := Townsfolk.card_of(World.production, "rs-mara")
	capped["hails"]["to"].erase(pid)
	capped["hails"]["said"].append("I heard the lawspeaker rule today that a wagon was struck on the road to the market, because two saw it.")
	World.production.set_card("rs-mara", capped)
	_main._hail_tried.clear()
	_main._hail_heard.clear()
	_main._hail_at.clear()
	_main._hail_greetings[pid] = {"day": today, "n": 3}
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "three greeted this player today: a fourth resident with only a greeting says nothing")
	_main._hail_greetings[pid] = {"day": today - 1, "n": 3}
	_main._hail_tried.clear()
	_main._hail_at.clear()
	_main._hails_tick()
	trigger = str(_main._resident_asks[0]["ask"].get("trigger", "")) if not _main._resident_asks.is_empty() else ""
	_check(_main._resident_asks.size() == 1 and trigger.begins_with("hail: greeting") and _main._hail_greetings[pid] == {"day": today, "n": 1},
		"a new day: greeted, and counted (%s)" % trigger)
	_main._resident_asks.clear()
	_main._hail_greetings.clear()
	# Decision 931 (_test_telling_greetings has the cues): a telling greeting the mind gave no words for is said
	# as its fixed line, on its answer or a slow mind's drop, and greeted is met; one with none stays silent.
	var met_card := Townsfolk.card_of(World.production, "rs-mara").duplicate(true)
	if met_card.get("standing") is Dictionary:
		met_card["standing"].erase(pid)
	World.production.set_card("rs-mara", met_card)
	var fixed := "You've come to Umbrage. We're short of fish just now."
	spoken.clear()
	_main._resident_answered({"ask": {"trigger": "hail: greeting", "speaker": "Mara", "hail": "greeting", "cue": "x", "fixed": fixed},
		"body": mara.get_instance_id(), "player": pid, "peer": player.owner_peer}, {}, "no mind")
	_check(spoken.has("Mara: " + fixed) and str(MindLog.last.get("Mara", {}).get("outcome", "")) == "said as fixed", "931: no words from the mind: the fixed line said (%s)" % [spoken])
	_check(Standing.met_in_person(Townsfolk.card_of(World.production, "rs-mara"), pid), "931: greeted is met: a stranger no more to her")
	spoken.clear()
	_main._resident_answered({"ask": {"trigger": "hail: greeting", "speaker": "Mara", "hail": "greeting", "cue": "x"},
		"body": mara.get_instance_id(), "player": pid, "peer": player.owner_peer}, {}, "no mind")
	_check(spoken.is_empty(), "931: a greeting with no fixed line and no words: silence, as before")
	_main._resident_asks.append({"body": mara.get_instance_id(), "at": World.tick - Main.RESIDENT_ASK_TICKS - 1, "player": pid, "peer": player.owner_peer,
		"ask": {"serial": 0, "trigger": "hail: greeting", "speaker": "Mara", "hail": "greeting", "cue": "x", "fixed": fixed}})
	_main._resident_voices()
	_check(spoken.has("Mara: " + fixed) and _main._resident_asks.is_empty(), "931: a slow mind: the waiting greeting said as its fixed line, not dropped (%s)" % [spoken])
	_main._claims_asks.clear()  # Her line heard by those near (378): nothing of this left for the checks after.
	_main._claims_out.clear()
	# 554 amended (3): the mind is timed from the send, so a wait in line (a companion's talk ahead) is no
	# slowness; a slow answer stops hails for hail.slow_hold, then they are tried again with no click.
	var rules: Dictionary = Townsfolk.rules().get("hail", {})
	var slow := int(rules.get("slow_ticks", 50))
	var hold := int(float(rules.get("slow_hold", 60)) * World.TICK_RATE)
	_check(hold > slow, "554am3: the hold is the rules' slow_hold, longer than slow_ticks (%d, %d)" % [hold, slow])
	var late := LateMind.new()
	_main._resident_mind = late
	_main._mind_last_ticks = 0
	var pet := Companion.new()
	pet.mind = BusyMind.new()
	_main._companions["slow-test"] = pet
	_main._resident_asks.append({"body": 0, "ask": {"serial": 9301, "trigger": "x", "speaker": "Someone"}, "at": World.tick - (slow + 20), "player": "", "peer": -1})
	_main._resident_voices()
	_check(late.asks.is_empty() and _main._resident_asks.size() == 1, "554am3: a companion's mind busy: the ask waits in line, unsent")
	_main._companions.erase("slow-test")
	pet.free()
	_main._resident_voices()
	_check(late.asks.size() == 1 and _main._resident_out.has(9301), "554am3: sent once she is done")
	late.results.append({"serial": 9301, "answer": {}, "error": ""})
	_main._resident_voices()
	_check(_main._mind_last_ticks == 0 and not _main._mind_slow(rules), "554am3: timed from the send, its wait in line not counted: no stop (%d)" % _main._mind_last_ticks)
	_main._resident_asks.append({"body": 0, "ask": {"serial": 9302, "trigger": "x", "speaker": "Someone"}, "at": World.tick, "player": "", "peer": -1})
	_main._resident_voices()
	_main._resident_out[9302]["sent"] = World.tick - (slow + 30)  # (The clock is left alone: a minute's ticks would move the town.)
	late.results.append({"serial": 9302, "answer": {}, "error": ""})
	_main._resident_voices()
	_check(_main._mind_last_ticks == slow + 30 and _main._mind_slow_at == World.tick, "554am3: a slow answer measured and the stop's tick kept (%d)" % _main._mind_last_ticks)
	again.call()
	_main._hail_at.clear()
	_main._hail_heard.clear()
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "554am3: the mind slow over its last answer: no hail")
	_main._mind_slow_at = World.tick - hold + 1
	_main._hails_tick()
	_check(_main._resident_asks.is_empty(), "554am3: still within the hold: no hail")
	_main._mind_slow_at = World.tick - hold
	_main._hails_tick()
	trigger = str(_main._resident_asks[0]["ask"].get("trigger", "")) if not _main._resident_asks.is_empty() else ""
	_check(_main._resident_asks.size() == 1 and trigger.begins_with("hail:") and _main._mind_last_ticks == 0,
		"554am3: the hold past, with no click: her hail tried again, the stop lapsed (%s)" % trigger)
	_main._resident_asks.clear()
	_main._mind_answered_in(slow + 1)
	_check(_main._mind_slow(rules), "554am3: slow again: stopped again")
	_main._mind_answered_in(3)
	_check(not _main._mind_slow(rules) and _main._mind_last_ticks == 3, "554am3: a quick answer (a click's, a spoken line's) starts them at once")
	_main._resident_out.clear()
	_main._mind_last_ticks = 0
	_main._claims_asks.clear()
	_main._claims_out.clear()
	Net.message_received.disconnect(heard)
	_main._resident_mind = null
	_main._hail_at.clear()
	_main._hail_tried.clear()
	World.despawn(mara)


func _test_greet() -> void:
	print("\n== clicked, a townsperson stops, turns and says a word; what they have to tell you follows (decision 560, npc's side) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	var pid: String = player.player_id
	_check(mara != null and mara.person == "Mara", "(Mara the cook stands in the town)")
	var rules: Dictionary = Townsfolk.rules().get("greet", {})
	_check(int(rules.get("stop_seconds", 0)) == 8 and int(rules.get("again_seconds", 0)) == 10 and rules.get("trades", {}).has("cook"), "townsfolk.json greet: the stop, the again window, the cook's lines")
	var cook: Array = rules["trades"]["cook"]
	_check(Resident.greet_word("cook", "stranger", rules, 3) in cook and Resident.greet_word("cook", "stranger", rules, 4) in cook
		and Resident.greet_word("cook", "stranger", rules, 3) != Resident.greet_word("cook", "stranger", rules, 4), "a stranger gets one of the cook's lines, by the day")
	var standing: Dictionary = rules.get("standing", {})
	_check((standing.get("wronged", []) as Array).size() == 3 and (standing.get("trusted", []) as Array).size() == 3 and not standing.has("known")
		and Resident.greet_word("cook", "wronged", rules, 3) in standing["wronged"] and Resident.greet_word("cook", "trusted", rules, 3) in standing["trusted"]
		and Resident.greet_word("cook", "trusted", rules, 3) != Resident.greet_word("cook", "trusted", rules, 4),
		"wronged and trusted: one of three lines by the day (853 amended (5))")
	_check(Resident.greet_word("cook", "known", rules, 3) == Resident.greet_word("cook", "stranger", rules, 3), "known: the trade's own line, as a stranger, not \"Back again?\"")
	# Gossip alone is no meeting (853 amended (5)): heard of, not met in person, till their first words.
	var gossip := {}
	Standing.heard(gossip, "p-gossip", 1, "brought the sick home", "Agnes", 5)
	_check(Standing.entry(gossip, "p-gossip").get("score", 0) == 1 and not Standing.met_in_person(gossip, "p-gossip"), "heard of by gossip: the standing moves, not met")
	_check(Standing.met(gossip, "p-gossip", 9) and Standing.met_in_person(gossip, "p-gossip") and Standing.score(gossip, "p-gossip") == 1
		and Standing.first_words(gossip, "p-gossip", 9) and not Standing.met(gossip, "p-gossip", 10), "their first words meet them, the score kept, once")
	var saved := {"standing": {"p-old": {"score": 0, "met": 1, "since": 1, "why": [], "own": false}}}
	_check(Standing.met_in_person(saved, "p-old"), "a standing saved before counts as met (no mark)")
	_check(Resident.greet_word("weaver", "stranger", rules, 1) in rules["trades"]["default"], "a trade not listed: the default's")
	_check(str(rules.get("care", "")).begins_with("You're one of mine now") and Resident.greet_word("medicine_man", "stranger", rules, 2) in rules["trades"]["medicine_man"]
		and not Resident.greet_word("medicine_man", "stranger", rules, 2).begins_with("You're one of mine now"), "the medicine man's own lines; the care word only for one in his care, by Main (584 amended, npc's side)")
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append("%s: %s|%s" % [data.get("speaker", ""), data.get("text", ""), data.get("aside", "")])
	Net.message_received.connect(heard)
	var card := Townsfolk.card_of(World.production, "rs-mara")
	card.erase("hails")
	World.production.set_card("rs-mara", card)
	_main._greet_at.clear()
	_main._hail_at.clear()
	_main._hail_tried.clear()
	_main._hail_heard.clear()
	_main._hail_greetings.clear()
	_main._resident_asks.clear()
	var hint_record: PlayerRecord = _main._records.get(player.player_id)
	if hint_record != null and not hint_record.known_places.has("hills/hollowfell"):
		hint_record.known_places.append("hills/hollowfell")  # Hollowfell known: the town's ore hint (837) not said here.
	_put(player, _main._nearest_free(mara.tile + Vector2i(5, 0)))
	_main._greeted(player, mara)
	_check(spoken.is_empty() and mara.addressing.is_empty(), "out of talking reach: nothing")
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	var tick_before := World.tick
	World.command(player, "greet", {"resident": String(mara.get_path())})
	_check(spoken.size() == 1 and spoken[0].begins_with("Mara: ") and spoken[0].get_slice("|", 0).trim_prefix("Mara: ") in cook and spoken[0].ends_with("|"),
		"the greet command: her word at once, one of the cook's, no aside, as speech (%s)" % [spoken])
	_check(mara.addressing == String(player.get_path()) and mara._address_until == tick_before + 8 * World.TICK_RATE, "she addresses the player for the stop")
	var d := player.tile - mara.tile
	var toward := Vector2i(signi(d.x), signi(d.y)) if absi(d.x) == absi(d.y) else (Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y)))
	_check(mara.facing == toward, "turned to face them (%s toward %s)" % [mara.facing, d])
	_check(_main._resident_asks.size() == 1 and str(_main._resident_asks[0]["ask"].get("trigger", "")).begins_with("greet: "),
		"and what she has to say today follows as a hail, brought forward (%s)" % [_main._resident_asks[0]["ask"].get("trigger", "") if not _main._resident_asks.is_empty() else ""])
	World.step()
	_check(spoken.size() == 2 and spoken[1] == "Mara: The kitchen's warm, at least.|", "the mind's line goes out as speech after the word (%s)" % [spoken])
	_main._greeted(player, mara)
	_check(spoken.size() == 2, "a second click within the again window: nothing new said")
	_check(not mara.addressing.is_empty(), "still addressing them")
	for i in 8 * World.TICK_RATE + 2:
		World.step()
	_check(mara.addressing.is_empty(), "the stop over: she goes about her day")
	_main._greet_at.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_main._greeted(player, mara)
	_check(spoken.size() == 3 and not mara.addressing.is_empty(), "after the window: greeted again (%s)" % spoken[2])
	for i in 8 * World.TICK_RATE + 2:
		World.step()
	_main._greet_at.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	mara.doing = Resident.Doing.BED
	_main._greeted(player, mara)
	var refuse_by: Dictionary = rules.get("refuse_by", {})
	_check(spoken.size() == 4 and spoken[3].get_slice("|", 0).trim_prefix("Mara: ") in refuse_by.get("abed", []) and mara.addressing.is_empty(),
		"awake in bed: no stop, an abed word (%s)" % spoken[3])
	mara.doing = Resident.Doing.SQUARE
	_main._greet_at.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_main._resident_asks.append({"body": mara.get_instance_id(), "ask": {"serial": 0, "trigger": "x", "speaker": "Mara"}, "at": World.tick, "player": "", "peer": -1})
	_main._greeted(player, mara)
	_check(spoken.size() == 4 and mara.addressing == String(player.get_path()), "her reply already on its way: no \"Not now.\", she turns to them (853 amended (5))")
	_main._resident_asks.clear()
	mara.addressing = ""  # Her turn to them over, without stepping the world (the later tests' clock as before).
	mara._address_until = World.tick
	# Why they cannot stop, voice's words (853 amended (5)).
	var why := func(escort: String, doing: Resident.Doing, strayed: bool) -> String:
		var body := Resident.new()
		body.worker_id = "rs-why"
		body.escort_of = escort
		body.doing = doing
		body.strayed = strayed
		var word: String = _main._refuse_word(body, player, rules, 3)
		body.free()
		return word
	_check(why.call(pid, Resident.Doing.ESCORT, false) in refuse_by["led_by_you"] and why.call("p-other", Resident.Doing.ESCORT, false) in refuse_by["away"]
		and why.call("", Resident.Doing.STRAYED, true) in refuse_by["lost"] and why.call("", Resident.Doing.HIDE, false) == str(rules["refuse"]),
		"led by them, led by another, lost, the rest: each its own word (%s)" % [[why.call(pid, Resident.Doing.ESCORT, false), why.call("", Resident.Doing.STRAYED, true)]])
	# On her ask (853 amended (5)): glad of it, in place of the trade's and the standing's word.
	var mara_card := Townsfolk.card_of(World.production, "rs-mara")
	var asks_was: Variant = mara_card.get("asks")
	mara_card["asks"] = [{"id": "x", "kind": "errand", "by": pid}]
	World.production.set_card("rs-mara", mara_card)
	_main._greet_at.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_main._greeted(player, mara)
	_check(spoken.size() == 5 and spoken[4].get_slice("|", 0).trim_prefix("Mara: ") in rules.get("waiting", []), "her ask taken by them: a waiting word (%s)" % [spoken.slice(4)])
	mara_card = Townsfolk.card_of(World.production, "rs-mara")
	if asks_was == null:
		mara_card.erase("asks")
	else:
		mara_card["asks"] = asks_was
	World.production.set_card("rs-mara", mara_card)
	_main._resident_asks.clear()
	Net.message_received.disconnect(heard)
	_main._resident_mind = null
	_main._greet_at.clear()
	_main._hail_at.clear()
	World.despawn(mara)


## A hostile near a townsperson or the one they talk with (675, npc's side):
## no hail, no word on a click, no answer to words, an answer back dropped,
## a waiting ask let go; quiet a breath after; each counted in the mind log.
func _test_quiet_near_hostile() -> void:
	print("\n== near a fight a townsperson holds their tongue, and a breath after (675, npc's side) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	_sync()
	var mara := _body("rs-mara")
	var player := _player()
	_check(mara != null and player != null, "(Mara stands in the town)")
	if mara == null or player == null:
		return
	var mind := VoiceMind.new()
	_main._resident_mind = mind
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	var kept_card := Townsfolk.card_of(World.production, "rs-mara")
	var kept: Array = [_main._greet_at, _main._hail_at, _main._hail_tried, _main._hail_heard, _main._hail_greetings].map(func(each: Dictionary) -> Dictionary: return each.duplicate(true))
	var card := kept_card.duplicate(true)
	card.erase("hails")
	World.production.set_card("rs-mara", card)
	for each: Dictionary in [_main._greet_at, _main._hail_at, _main._hail_tried, _main._hail_heard, _main._hail_greetings, _main._resident_fight_at]:
		each.clear()
	_main._resident_asks.clear()
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	var foe := _main._spawn({"script": "res://tests/foe_stub.gd", "shape": "capsule", "name": "Foe", "tile": _main._nearest_free(player.tile + Vector2i(2, 0))}) as Monster
	_check(foe != null and World.distance(foe.tile, player.tile) <= Companion.COMBAT_RANGE, "(a monster spawned beside them)")
	if foe == null:
		Net.message_received.disconnect(heard)
		return
	foe.acts = false  # Its alert as set here (675 amended: only a roused one hushes anyone).
	_check(not _main._resident_quiet(mara, player), "one that would fight nobody: she talks as ever")
	foe.set("fights", [player])
	foe.idle = Monster.Idle.GUARD
	foe.alert = Monster.Alert.IDLE
	foe.target = null
	_check(not _main._resident_quiet(mara, player) and _main._resident_fight_at.is_empty(),
		"675 amended: one on guard at its post, unroused, though it would fight the player: she talks as ever")
	foe.alert = Monster.Alert.FIGHTING
	_main._resident_asks.append({"body": mara.get_instance_id(), "ask": {"serial": 0, "trigger": "x", "speaker": "Mara"}, "at": World.tick, "player": "", "peer": -1})
	_check(_main._resident_quiet(mara, player), "one that would fight the player she talks with: quiet")
	_check(_main._resident_asks.is_empty() and str(MindLog.last.get("", {}).get("outcome", "")) == "held tongue"
		and str(MindLog.last[""].get("trigger", "")) == "ask" and str(MindLog.last[""].get("say", "")).is_empty(), "the fight begun lets her waiting ask go, counted with no words")
	World.command(player, "greet", {"resident": String(mara.get_path())})
	_check(spoken.is_empty() and mara.addressing.is_empty() and _main._resident_asks.is_empty() and str(MindLog.last[""].get("trigger", "")) == "greet",
		"clicked: no word, no turning, no hail brought forward (%s)" % [spoken])
	_main._chat_tick.clear()
	_main._player_said(player, "Mara, hello.")
	var held_as := str(MindLog.last[""].get("trigger", ""))  # Read at once: her companion's own held lines share the key.
	World.step()
	_check(spoken.is_empty() and mind.asks.is_empty() and held_as == "heard", "the player's words: no ask of the mind, no answer (%s)" % [spoken])
	_main._resident_says(mara, "Not now.", "", player)
	_main._say_plain(mara, mara.person, "Hm.")
	_check(spoken.is_empty(), "a word said without the mind: held too")
	for i in Main.HAIL_CHECK_TICKS + 1:
		World.step()
	_check(_main._resident_asks.is_empty() and mind.asks.is_empty(), "no hail while it stands there")
	var answered := mind.asks.size()
	_main._resident_answered({"ask": {"trigger": "x", "speaker": "Mara"}, "body": mara.get_instance_id(), "player": player.player_id, "peer": player.owner_peer}, {"say": "Fine weather."}, "")
	_check(spoken.is_empty() and str(MindLog.last[""].get("trigger", "")) == "voice" and mind.asks.size() == answered, "an answer back mid-fight: dropped")
	foe.set("fights", [mara])
	_put(player, _main._nearest_free(mara.tile + Vector2i(8, 0)))
	_main._resident_fight_at.clear()
	_check(_main._resident_quiet(mara, null), "one that would fight her, by her, the listener away: quiet")
	World.despawn(foe)
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	World.step()
	_check(_main._resident_quiet(mara, player), "the monster gone: still quiet a breath")
	for i in Companion.QUIET_AFTER + 1:
		World.step()
	_main._greet_at.clear()
	_main._resident_asks.clear()
	_main._resident_out.clear()
	mara._hide_until = -1  # She hid from the monster that would fight her (Resident's own); out again.
	mara.doing = Resident.Doing.SQUARE
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	World.command(player, "greet", {"resident": String(mara.get_path())})
	_check(not _main._resident_quiet(mara, player) and spoken.size() == 1 and not mara.addressing.is_empty(), "QUIET_AFTER on: clicked, her word again (%s)" % [spoken])
	Net.message_received.disconnect(heard)
	_main._resident_asks.clear()
	_main._resident_mind = null
	_main._resident_fight_at.clear()
	for i in kept.size():
		var each: Dictionary = [_main._greet_at, _main._hail_at, _main._hail_tried, _main._hail_heard, _main._hail_greetings][i]
		each.clear()
		each.merge(kept[i])
	World.production.set_card("rs-mara", kept_card)
	for body: GridEntity in World.townsfolk():
		(body as Resident)._hide_until = -1  # The herder hid from it too.
	World.step()  # Their own tick: out of hiding, so the town may let its bodies go.
	World.despawn(mara)


## A player with no record is "a traveller" wherever the town may repeat
## it, never their id, the key to their record (the coordinator's security
## fix): Main's ctx name_of, Offers.name_of, a record with no name.
func _test_names_never_ids() -> void:
	print("
== an unknown player is a traveller, never their id ==")
	var unknown := "p-unknown-placeholder"
	var said: Variant = Offers._call(Offers.ctx, "name_of", [unknown])
	_check(said == Offers.TRAVELLER, "Main's name_of, no record: a traveller (%s)" % said)
	_check(Offers.name_of(Offers.ctx, unknown) == Offers.TRAVELLER and Offers.name_of(Offers.ctx, "") == Offers.TRAVELLER and Offers.name_of({}, unknown) == Offers.TRAVELLER,
		"Offers.name_of: unknown, empty, no ctx: a traveller")
	_check(Offers.name_of({"name_of": func(id: String) -> String: return id}, unknown) == Offers.TRAVELLER, "a name_of that echoes the id: still a traveller")
	var record := PlayerRecord.new()
	record.player_id = unknown
	record.name = ""
	_main._records[unknown] = record
	_check(Offers.name_of(Offers.ctx, unknown) == Offers.TRAVELLER, "a record with no name: a traveller")
	record.name = "Hal"
	_check(Offers.name_of(Offers.ctx, unknown) == "Hal", "a named record: its name")
	_main._records.erase(unknown)


## The square laid apart from the store (TASK 98, npc's): Level reads a place's "square" rect; Main's places take it
## for the square and the open-work patches, the roofless's last spot is by it, and a trade with no building whose
## work spots the level lays works the ground round them; with no square laid, everything as before.
func _test_laid_square() -> void:
	print("\n== the square laid apart from the store (TASK 98, npc's) ==")
	var warnings: Array[String] = []
	var read := Level.places_from({"places": {
		"store": {"at": [10, 10], "kind": "stockpile", "holder": "town", "square": [12, 20, 7, 5]},
		"bad": {"at": [30, 30], "kind": "stockpile", "holder": "town", "square": [1, 2, 0, 5]}}}, warnings)
	_check(read.get("store", {}).get("square") == Rect2i(12, 20, 7, 5) and read.has("bad") and not read["bad"].has("square")
		and warnings.size() == 1, "Level reads a place's square as a rect, and leaves out one with no size, warned (%s)" % [warnings])
	var place: Dictionary = World.holdings.place(STORE)
	var key := str(place.get("key", ""))
	var store: Vector2i = place.get("cell", Vector2i.ZERO)
	var radius := int(place.get("radius", 4))
	var boxed := Rect2i(store - Vector2i(radius, radius), Vector2i(radius * 2 + 1, radius * 2 + 1))
	var no_homes: Array[Rect2i] = []
	var bare := {"buildings": []}
	var plain: Dictionary = _main._resident_places(bare, place, "carpenter", no_homes, 0)
	_check(Main._laid_square(bare, place) == Rect2i() and plain.get("square") == boxed and plain.get("work") == Main._open_work(boxed, "carpenter"),
		"none laid: the square the store's box, a carpenter's work its patch of it, as before (%s, %s)" % [plain.get("square"), plain.get("work")])
	var middle: Vector2i = _main._nearest_free(store + Vector2i(0, 9))
	var square := Rect2i(middle - Vector2i(3, 2), Vector2i(7, 5))
	var laid := {"buildings": [], "places": {key: {"square": square}}}
	var on_it: Dictionary = _main._resident_places(laid, place, "carpenter", no_homes, 0)
	_check(Main._laid_square(laid, place) == square and on_it.get("square") == square and on_it.get("work") == Main._open_work(square, "carpenter")
		and square.encloses(on_it.get("work", Rect2i())), "laid: the square the level's, the patch cut from it (%s, %s)" % [on_it.get("square"), on_it.get("work")])
	# A carpenter's yard laid as two work spots: with the square laid, the ground round them; without, the patch still.
	var yard_a: Vector2i = _main._nearest_free(store + Vector2i(-7, 2))
	var yard_b: Vector2i = _main._nearest_free(yard_a + Vector2i(2, 1))
	var spots: Array = [{"use": "work", "cell": yard_a, "face": yard_a + Vector2i(0, -1), "pose": "stand", "town": key, "trade": "carpenter"},
		{"use": "work", "cell": yard_b, "face": yard_b + Vector2i(0, -1), "pose": "stand", "town": key, "trade": "carpenter"}]
	var yard := Rect2i(yard_a, Vector2i.ONE).merge(Rect2i(yard_b, Vector2i.ONE)).grow(1)
	var at_yard: Dictionary = _main._resident_places({"buildings": [], "spots": spots, "places": laid["places"]}, place, "carpenter", no_homes, 0)
	var old_yard: Dictionary = _main._resident_places({"buildings": [], "spots": spots}, place, "carpenter", no_homes, 0)
	var other: Dictionary = _main._resident_places({"buildings": [], "spots": spots, "places": laid["places"]}, place, "farmer", no_homes, 0)
	_check(at_yard.get("work") == yard and Main._spots_area(spots) == yard and (at_yard.get("spots", {}).get("work", []) as Array).size() == 2,
		"laid square and yard spots: the carpenter works the ground round them (%s)" % [at_yard.get("work")])
	_check(old_yard.get("work") == Main._open_work(boxed, "carpenter") and other.get("work") == Main._open_work(square, "farmer")
		and Main._spots_area([]) == Rect2i(), "no square laid: the patch as before; another trade: its patch of the laid square (%s, %s)" % [old_yard.get("work"), other.get("work")])
	# The roofless's last spot (751): by the laid square's middle, not by the store; by the store with none laid.
	_main._sleep_spots.clear()
	var by_square: Rect2i = _main._sleep_spot(STORE, laid, {})
	var by_store: Rect2i = _main._sleep_spot(STORE, bare, {})
	_check(by_square.size != Vector2i.ZERO and middle_box(middle).encloses(by_square) and by_store.size != Vector2i.ZERO and middle_box(store).encloses(by_store),
		"a bedroll by the laid square's middle %s (%s); none laid, by the store %s (%s)" % [middle, by_square, store, by_store])


## A home is someone's (TASK 98, npc's): Main._house deals each resident one bed, the nearest its work, kept across
## a newcomer, given up when they go or the home does; a "home_for" home its trade's first; a companion lent one; the
## settled only one over their marked cell; saved and read back, a save from before it or naming the gone housing
## everyone at once; the lawspeaker's stops each owner's home.
func _test_home_owners() -> void:
	print("\n== a home is someone's: one bed each, kept (TASK 98, npc's) ==")
	var was_owners: Dictionary = _main._home_owners.duplicate(true)
	var place: Dictionary = World.holdings.place(STORE)
	var key := str(place.get("key", ""))
	var store: Vector2i = place.get("cell", Vector2i.ZERO)
	var radius := int(place.get("radius", 4))
	var boxed := Rect2i(store - Vector2i(radius, radius), Vector2i(radius * 2 + 1, radius * 2 + 1))
	var near_hut := Rect2i(store + Vector2i(2, 2), Vector2i(3, 3))
	var far_hut := Rect2i(store + Vector2i(12, -1), Vector2i(3, 3))
	var spot := far_hut.position + Vector2i(1, -2)
	var buildings: Array = [{"rect": near_hut, "slot": "building.hut", "use": ""}, {"rect": far_hut, "slot": "building.hut", "use": ""}]
	var area := {"buildings": buildings, "places": {key: {"square": boxed}},
		"spots": [{"use": "work", "cell": spot, "face": spot + Vector2i(0, -1), "pose": "stand", "town": key, "trade": "hunter"}]}
	var homes: Array[Rect2i] = _main._homes(area, place)
	_check(homes.size() == 4 and homes[0] == near_hut and homes[1] == near_hut and homes[2] == far_hut and homes[3] == far_hut,
		"two huts, two beds each, the nearer first (%s)" % [homes])
	var person := func(who: String, trade: String) -> Dictionary: return {"key": who, "name": who.capitalize(), "trade": trade, "player": ""}
	var carp: Dictionary = person.call("ho-carp", "carpenter")
	var farm: Dictionary = person.call("ho-farm", "farmer")
	var hunt: Dictionary = person.call("ho-hunt", "hunter")
	var cook: Dictionary = person.call("ho-cook", "cook")
	_main._home_owners.clear()
	var folk: Array[Dictionary] = [carp, hunt]
	var beds: Array[int] = _main._house(STORE, area, place, folk, homes, ["ho-carp", "ho-hunt"])
	_check(beds[0] < 4 and beds[1] < 4 and homes[beds[0]] == near_hut and homes[beds[1]] == far_hut and (_main._home_owners.get(STORE, {}) as Dictionary).size() == 2,
		"dealt once: the carpenter by the square, the hunter by his spots (%s; %s)" % [beds, _main._home_owners.get(STORE)])
	var newcomer: Array[Dictionary] = [carp, farm, hunt]
	var after: Array[int] = _main._house(STORE, area, place, newcomer, homes, ["ho-carp", "ho-farm", "ho-hunt"])
	_check(after[0] == beds[0] and after[2] == beds[1] and after[1] < 4 and homes[after[1]] == near_hut and after[1] != after[0],
		"a newcomer moves nobody: the farmer takes the near hut's other bed (%s)" % [after])
	var gone: Array[Dictionary] = [farm, hunt, cook]
	var freed: Array[int] = _main._house(STORE, area, place, gone, homes, ["ho-farm", "ho-hunt", "ho-cook"])
	_check(not (_main._home_owners.get(STORE, {}) as Dictionary).has("ho-carp") and freed[2] == beds[0] and freed[0] == after[1] and freed[1] == beds[1],
		"one gone gives their bed up; the next with none takes it (%s)" % [freed])
	var away_folk: Array[Dictionary] = [farm]
	var away_kept: Array[int] = _main._house(STORE, area, place, away_folk, homes, ["ho-farm", "ho-hunt", "ho-cook"])
	_check(away_kept[0] == after[1] and (_main._home_owners.get(STORE, {}) as Dictionary).has("ho-hunt") and (_main._home_owners.get(STORE, {}) as Dictionary).has("ho-cook"),
		"the away (resident, no body now) keep their beds (%s)" % [_main._home_owners.get(STORE)])
	var lent_folk: Array[Dictionary] = [hunt, {"key": "companion:ho-c", "name": "Ho", "trade": "smith", "player": "p-ho"}]
	_main._home_owners.clear()
	var lent: Array[int] = _main._house(STORE, area, place, lent_folk, homes, ["ho-hunt"])
	_check(lent[1] < 4 and lent[1] != lent[0] and not (_main._home_owners.get(STORE, {}) as Dictionary).has("companion:ho-c"),
		"a companion resting is lent a free bed and owns none (%s)" % [lent])
	# A home laid for a trade ("home_for"): its beds that trade's first, and no other's while a plain one is free.
	var for_hunter := area.duplicate()
	for_hunter["buildings"] = [{"rect": near_hut, "slot": "building.hut", "use": "", "home_for": "hunter"}, buildings[1]]
	_main._home_owners.clear()
	var marked: Array[Dictionary] = [farm, hunt]
	var by_trade: Array[int] = _main._house(STORE, for_hunter, place, marked, homes, ["ho-farm", "ho-hunt"])
	_check(homes[by_trade[1]] == near_hut and homes[by_trade[0]] == far_hut,
		"the hunter's house the hunter's, though his spots are by the other; the farmer a plain one (%s)" % [by_trade])
	# The settled (471): only a bed in a home over their marked cell; none here, so none.
	var settled := Townsfolk.settled()
	if settled.has("snagfin") and settled["snagfin"].get("home") is Array:
		var cell := Vector2i(int(settled["snagfin"]["home"][0]), int(settled["snagfin"]["home"][1]))
		_main._home_owners.clear()
		var snag: Array[Dictionary] = [person.call("snagfin", "merchant")]
		var his: Array[int] = _main._house(STORE, area, place, snag, homes, ["snagfin"])
		_check(near_hut.has_point(cell) or far_hut.has_point(cell) or (his[0] >= 4 and not _main._home_owners.has(STORE)),
			"the settled take no hut but one over their cell (%s)" % [his])
	var roof := Rect2i(store + Vector2i(-8, 6), Vector2i(3, 3))
	_check(_main._roof_over({"buildings": [{"rect": roof, "slot": "building.hut"}]}, roof.position + Vector2i.ONE) == roof
		and _main._roof_over({"buildings": [{"rect": roof, "slot": "building.hut", "home": true}]}, roof.position) == Rect2i()
		and _main._roof_over({"buildings": [{"rect": roof, "slot": "building.market_stall"}]}, roof.position) == Rect2i(),
		"his roof: a roofed building over his cell; never the player's house or a stall")
	# Saved and read back; a save from before it, and one naming the gone, house everyone at the first sync.
	_check(Main._owners_read(null).is_empty() and Main._owners_read({"t": 5}).is_empty(), "no home_owners, or junk: none")
	_main._home_owners = Main._owners_read({STORE: {"ho-gone": [near_hut.position.x, near_hut.position.y, 0],
		"ho-hunt": [9999, 9999, 0], "ho-carp": [far_hut.position.x, far_hut.position.y, 1.0], "ho-bad": "x"},
		"nowhere/none": {"ho-x": [1, 2, 0]}, "junk": 5})
	var read: Dictionary = _main._home_owners.get(STORE, {})
	_check(read.size() == 3 and not read.has("ho-bad") and read["ho-carp"] == [far_hut.position.x, far_hut.position.y, 1]
		and _main._home_owners.has("nowhere/none") and not _main._home_owners.has("junk"), "a save read: whole numbers, junk left out (%s)" % [_main._home_owners])
	var stale: Array[Dictionary] = [carp, hunt]
	var housed: Array[int] = _main._house(STORE, area, place, stale, homes, ["ho-carp", "ho-hunt"])
	var kept: Dictionary = _main._home_owners.get(STORE, {})
	_check(housed[0] == 3 and housed[1] < 4 and housed[1] != 3 and not kept.has("ho-gone") and kept.size() == 2,
		"one gone dropped, one whose home is gone dealt afresh, one kept: all housed (%s, %s)" % [housed, kept])
	var saved: Dictionary = _main._owners_saved()
	var again := Main._owners_read(JSON.parse_string(JSON.stringify(saved)))
	_check(not saved.has("nowhere/none") and saved.has(STORE) and JSON.stringify(again) == JSON.stringify(saved),
		"saved without a town that is gone, and read back the same (%s)" % [saved])
	_main._home_owners.clear()
	var fresh: Array[int] = _main._house(STORE, area, place, newcomer, homes, ["ho-carp", "ho-farm", "ho-hunt"])
	_check(fresh.all(func(k: int) -> bool: return k < 4), "a save from before it: every resident housed at once (%s)" % [fresh])
	# The lawspeaker's stops: each owner's home in the homes' order, his own and the bedless left out.
	var three: Array[Dictionary] = [carp, farm, hunt]
	var three_beds: Array[int] = [2, 0, 9]
	var stops: Array = Main._rounds_stops(three, three_beds, homes, 0)
	var stops_all: Array = Main._rounds_stops(three, three_beds, homes, 2)
	_check(stops.size() == 1 and stops[0]["id"] == "ho-farm" and stops[0]["rect"] == homes[0]
		and stops_all.size() == 2 and stops_all[0]["id"] == "ho-farm" and stops_all[1]["id"] == "ho-carp" and stops_all[1]["rect"] == homes[2],
		"the rounds: each owner's home, in order (%s; %s)" % [stops, stops_all])
	_main._home_owners = was_owners


## The cells within 4 of [param at] (the roofless's last spot, Main._sleep_spot).
static func middle_box(at: Vector2i) -> Rect2i:
	return Rect2i(at - Vector2i(4, 4), Vector2i(9, 9))


## Asleep (decision 751), from _test_visible_work with [param mara] lying in
## her bed at 23:00: a roof to sleep under, silent, the line on a click,
## woken by a fight near; and one with no roof has no bed.
func _test_asleep(mara: Resident, home: Rect2i) -> void:
	print("\n== asleep: only under a roof, silent, \"<Name> is asleep.\" on a click, woken by a fight near (decision 751, npc's side) ==")
	_check(mara.places.get("bed") == home and mara.sleeping(), "her house is her bed, and she sleeps (%s)" % [mara.places.get("bed")])
	var area: Dictionary = _main._world_map.areas.get(World.zone.name, {})
	var place: Dictionary = World.holdings.place(STORE)
	var no_homes: Array[Rect2i] = []
	var roofless: Dictionary = _main._resident_places(area, place, "", no_homes, 0)
	_check(not roofless.has("bed") or roofless["bed"] == roofless.get("inn"), "no house of their own: the inn or no bed at all (%s)" % [roofless])
	_check(_main._roofed({"slot": "building.house"}) and not _main._roofed({"slot": "building.well"}) and not _main._roofed({"slot": "building.market_stall"}),
		"a house has a roof; a well and a stall have none")
	if Level.kinds().has("temple"):
		_check(_main._roofed({"slot": "", "kind": "temple"}) == (str(Level.kinds()["temple"].get("roof", "")) != "none"), "a kind's roof read by its kind (slot \"\")")
	# The temple found by slot or by kind (the chapel amendment): Aldous's work either way.
	_check(_main._is_temple({"slot": "building.temple"}) and _main._is_temple({"slot": "", "kind": "temple", "use": "temple", "place": "temple"})
		and _main._is_temple({"slot": "", "place": "temple"}) and not _main._is_temple({"slot": "building.house", "use": ""}) and not _main._is_temple({"slot": "building.well"}),
		"a temple: building.temple's slot, or a kind with use or place \"temple\"; never a house or a well")
	var store_cell: Vector2i = place.get("cell", Vector2i.ZERO)
	var chapel := Rect2i(store_cell + Vector2i(2, -6), Vector2i(4, 6))
	var with_chapel := {"buildings": [{"rect": chapel, "slot": "", "kind": "temple", "use": "temple", "place": "temple", "town": STORE}]}
	var priest: Dictionary = _main._resident_places(with_chapel, place, "priest", no_homes, 0)
	_check(priest.get("temple") == chapel and priest.get("work") == chapel, "a chapel kind: the priest works there, and the routine visits it (%s)" % [priest])
	# Visitors walk in (734 amended (4)): a floor cell inside, off the door's cells, the counter's and the respawn's.
	var door := Vector2i(chapel.position.x + 1, chapel.end.y - 1)
	var doored := {"buildings": [{"rect": chapel, "slot": "", "kind": "temple", "use": "temple", "place": "temple", "town": STORE,
		"doors": [Vector3i(door.x, door.y, Terrain.SOUTH)], "open": []}]}
	_main._temple_keeps.clear()
	var visitor: Dictionary = _main._resident_places(doored, place, "", no_homes, 0)
	var keep: Array = visitor.get("temple_keep", [])
	_check(visitor.get("temple") == chapel and keep.has(door) and keep.has(door + Vector2i(0, 1)) and keep.has(door + Vector2i(0, -1))
		and not keep.has(chapel.position), "the door's cells and those about it kept clear, the far corner not (%d kept)" % keep.size())
	var was_places := mara.places.duplicate()
	var was_doing: int = mara.doing
	var picked: Array[Vector2i] = []
	mara.places = visitor
	mara.doing = Resident.Doing.TEMPLE
	for i in 12:
		World.tick += 7
		mara._pick_goal()
		picked.append(mara._goal)
	mara.places = was_places
	mara.doing = was_doing
	_main._temple_keeps.clear()
	_check(picked.all(func(cell: Vector2i) -> bool: return cell == mara.tile or (chapel.has_point(cell) and not keep.has(cell))),
		"a visit's goal: inside the chapel, never by its door (%s)" % [picked])
	# The roofless bedded down (751, npc's side (2)): a 1x2 each, out of every building, apart; by the fire when there is one.
	var square: Rect2i = roofless.get("square", Rect2i())
	var wanted := {"rs-roofless-a": {"town": STORE, "places": {"home": square, "square": square}},
		"rs-roofless-b": {"town": STORE, "places": {"home": square, "square": square}},
		"rs-housed": {"town": STORE, "places": {"home": home, "square": square, "bed": home}}}
	_main._sleep_spots.clear()
	_main._bed_down_roofless(wanted, area)
	var a: Variant = wanted["rs-roofless-a"]["places"].get("bed")
	var b: Variant = wanted["rs-roofless-b"]["places"].get("bed")
	var apart := a is Rect2i and b is Rect2i and not (a as Rect2i).intersects(b as Rect2i)
	var clear := func(spot: Variant) -> bool:
		return spot is Rect2i and (spot as Rect2i).get_area() == 2 and area.get("buildings", []).all(func(building: Dictionary) -> bool:
			return not (building.get("rect", Rect2i()) as Rect2i).intersects(spot as Rect2i))
	_check(apart and clear.call(a) and clear.call(b) and wanted["rs-housed"]["places"]["bed"] == home,
		"the roofless: a 1x2 each, apart, out of every building; the housed keep their house (%s, %s)" % [a, b])
	_main._bed_down_roofless(wanted, area)
	_check(wanted["rs-roofless-a"]["places"].get("bed") == a, "the same spot kept from sync to sync")
	var fire: Vector2i = _main._nearest_free(World.holdings.place(STORE).get("cell", Vector2i.ZERO) + Vector2i(0, 3))
	World._fire[fire] = true
	_main._sleep_spots.clear()
	var lit := {"rs-roofless-a": {"town": STORE, "places": {"home": square, "square": square}}}
	_main._bed_down_roofless(lit, area)
	var by_fire: Variant = lit["rs-roofless-a"]["places"].get("bed")
	var near := by_fire is Rect2i
	if near:
		for cell: Vector2i in [(by_fire as Rect2i).position, (by_fire as Rect2i).end - Vector2i.ONE]:
			near = near and World.distance(cell, fire) >= 2 and World.distance(cell, fire) <= 3
	World._fire.erase(fire)
	_main._sleep_spots.clear()
	_check(near, "a fire in town: two or three cells off it, never beside it (%s by %s)" % [by_fire, fire])
	# Buildings' beds (751, npc's side (4)): a house's room is its beds, each sleeper on their own; never the player's house.
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	var hut := Rect2i(store + Vector2i(1, 1), Vector2i(3, 3))
	var theirs := Rect2i(store + Vector2i(-4, 1), Vector2i(3, 3))
	var head_cell := hut.position
	var made := {"buildings": [
		{"rect": hut, "slot": "building.hut", "use": "", "beds": [{"cells": [head_cell, head_cell + Vector2i(0, 1)], "head": Vector2i(0, -1), "prop": "prop.bed_straw"}]},
		{"rect": theirs, "slot": "building.house", "use": "", "home": true, "beds": [{"cells": [theirs.position, theirs.position + Vector2i(1, 0)], "head": Vector2i(-1, 0)}]}]}
	var made_homes: Array[Rect2i] = _main._homes(made, place)
	_check(made_homes.size() == 1 and made_homes[0] == hut, "one bed, room for one; the player's house no townsman's (%s)" % [made_homes])
	# Homes in building kinds (TASK 98): a lived-in kind with no use is a home, its listed beds else
	# HOME_KIND_ROOM; a ruined one, one with a use, a barn, nobody's; equally near ones by corner.
	var west := Rect2i(store + Vector2i(-8, -3), Vector2i(6, 8))
	var east := Rect2i(store + Vector2i(2, -3), Vector2i(6, 8))
	var kinds := {"buildings": [
		{"rect": east, "slot": "", "kind": "house", "use": ""},
		{"rect": west, "slot": "", "kind": "cottage", "use": ""},
		{"rect": Rect2i(store + Vector2i(-2, 6), Vector2i(5, 5)), "slot": "", "kind": "hut", "use": "", "ruined": true},
		{"rect": Rect2i(store + Vector2i(-2, -12), Vector2i(8, 10)), "slot": "", "kind": "barn", "use": ""},
		{"rect": Rect2i(store + Vector2i(10, 6), Vector2i(6, 7)), "slot": "", "kind": "house", "use": "forge"},
		{"rect": Rect2i(store + Vector2i(-14, 8), Vector2i(12, 5)), "slot": "", "kind": "longhouse", "use": "",
			"beds": [{"cells": [store + Vector2i(-13, 9), store + Vector2i(-13, 10)], "head": Vector2i(0, -1)}]}]}
	var kind_homes: Array[Rect2i] = _main._homes(kinds, place)
	var want: Array[Rect2i] = []
	for i in Main.HOME_KIND_ROOM["cottage"]:
		want.append(west)
	for i in Main.HOME_KIND_ROOM["house"]:
		want.append(east)
	want.append(Rect2i(store + Vector2i(-14, 8), Vector2i(12, 5)))
	_check(kind_homes == want, "homes in kinds: the cottage's and the house's room by kind, equally near by corner (west first), the longhouse its one listed bed; the ruin, the barn, the forge nobody's (%s)" % [kind_homes])
	_check(_main._homes(kinds, place) == kind_homes, "the same list on a second call")
	var first: Dictionary = _main._resident_places(made, place, "", made_homes, 0)
	var second: Dictionary = _main._resident_places(made, place, "", made_homes, 1)
	_check(first.get("bed") == hut and first.get("bed_at", {}).get("cell") == head_cell and first.get("bed_at", {}).get("head") == Vector2i(0, -1),
		"the first lies on the bed's head cell, its head the bed's way (%s)" % [first.get("bed_at")])
	_check(not second.has("bed"), "the second has no bed there: a bedroll outside (%s)" % [second])
	(made["buildings"][0]["beds"][0] as Dictionary)["solid"] = true
	var solid: Dictionary = _main._bed_in(made, hut, 0)
	_check(solid.get("cell", head_cell) != head_cell and World.distance(solid.get("cell", head_cell), head_cell) == 1,
		"a solid bed (the turf house's): beside its head, not on it (%s)" % [solid])
	# The healer's hut a turf house (751 amended; Jeff's playtest: the wilds' keeper slept on a bedroll at its door):
	# his hut is the turf house, not the 3x3 round its front cell; a herder's place doesn't take it.
	var turf := Rect2i(store + Vector2i(-3, 5), Vector2i(7, 5))
	var front := Level.front_cell(turf, Vector2i(0, -1))
	var with_turf := {"buildings": [{"rect": turf, "slot": "building.turf_house", "use": "", "facing": Vector2i(0, -1)}]}
	var healer_place := {"key": "healers_hut@%d,%d" % [front.x, front.y], "cell": front, "kind": "healers_hut"}
	_check(_main._hut_at(with_turf, healer_place, false) == turf, "the healer's turf house is his hut (%s, the front %s)" % [_main._hut_at(with_turf, healer_place, false), front])
	_check(_main._hut_at(with_turf, healer_place, true) == Rect2i(front - Vector2i.ONE, Vector2i(3, 3)), "a herder's place never takes a turf house")
	_check(_main._hut_at({"buildings": []}, healer_place, false) == Rect2i(front - Vector2i.ONE, Vector2i(3, 3)), "no hut: the 3x3 round the place, as before")
	_check(_main._is_healers_hut({"slot": "building.healers_hut"}) and _main._is_healers_hut({"slot": "", "kind": "healers_hut"})
		and not _main._is_healers_hut({"slot": "building.hut"}), "a healer's hut by slot or kind, a plain hut not")
	var player := _player()
	if player == null:
		_check(true, "(no player: the click and the wake skipped)")
		return
	var told: Array[String] = []
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
		elif kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	_put(player, _main._nearest_free(mara.tile + Vector2i(1, 0)))
	_main._resident_fight_at.clear()
	_main._greet_at.clear()
	_main._greeted(player, mara)
	var lines: Array = Townsfolk.rules().get("asleep", [])
	_check(told.size() == 1 and lines.any(func(line: Variant) -> bool: return told[0] == str(line) % "Mara") and spoken.is_empty(),
		"a click: one narrated line, no word from her (%s / %s)" % [told, spoken])
	_check(mara.sleeping() and mara.addressing.is_empty(), "she does not stir")
	_check(_main._resident_addressed(player, "Mara, wake up", null) != mara, "typed words go unheard")
	_check(not _main._hail_able(mara) and _main._resident_quiet(mara, player), "no hail, nothing said")
	# A sleeper doesn't trade (751 amended (2)): no Barter on the bar, and the server refuses the order.
	var was_trade := mara.trade
	mara.trade = str(Items.TRADES[0])
	_check(not _main._barters(mara), "asleep: no Barter offered (a %s)" % mara.trade)
	mara.trade = was_trade
	var bartered: Array[Dictionary] = []
	var sent := func(kind: String, data: Dictionary) -> void:
		if kind == "barter":
			bartered.append(data)
	Net.message_received.connect(sent)
	told.clear()
	_main._on_command(player, "barter", {"resident": str(mara.get_path())})
	_main._on_command(player, "trade", {"resident": str(mara.get_path()), "give": [], "take": [], "gold": 0})
	Net.message_received.disconnect(sent)
	if World.production != null and not World.production.worker(mara.worker_id).is_empty():
		_check(bartered.is_empty() and told.size() == 2 and lines.any(func(line: Variant) -> bool: return told[0] == str(line) % "Mara"),
			"a barter or a trade with her asleep: no window, \"Mara is asleep.\" (%s / %s)" % [told, bartered])
	else:
		_check(bartered.is_empty(), "(she is no maker here: no barter sent) (%s)" % [bartered])
	_main._wake_near(mara.tile + Vector2i(3, 0))
	_check(not mara.sleeping() and mara.activity != "sleep", "a fight three cells off: she is up")
	for i in 20:
		World.step()
	_check(mara.activity != "sleep" and not mara.sleeps_now(), "and stays up for the hour")
	Net.message_received.disconnect(heard)
	mara._woken_until = -1.0


func _test_visible_work() -> void:
	print("\n== seen at their work: the bed at night, a task walked to and shown, the woodcutter's trip, the carpenter's cells, the lamp (decision 566, npc's side) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	for i in 14:
		World.production.set_away("rs-folk%02d" % i, true)
	World.production.set_away("rs-bram", true)
	DayNight.set_hour(12.0)
	World.towns.note_rescue(STORE, "rs-mara", "Mara", "cook")
	_sync()
	var mara := _body("rs-mara")
	_check(mara != null and mara.person == "Mara", "(Mara the cook stands in the town)")
	var sleep: Dictionary = Townsfolk.days().get("sleep", {})
	_check(int(sleep.get("from", 0)) == 23 and is_equal_approx(float(sleep.get("to", 0)), 5.5) and sleep.get("spell") == [1.5, 2.5], "residents.json sleep: a spell of 1.5 to 2.5 hours, between 23 and 5.5 (772; 875 amended (2))")
	_check(not Resident.asleep_now(), "noon: nobody sleeps")
	# The bed and the head.
	var home: Rect2i = mara.places.get("home", Rect2i())
	var square: Rect2i = mara.places.get("square", Rect2i())
	_check(home.size != Vector2i.ZERO, "(she has a home: %s)" % [home])
	var bed := Resident.bed_cell(home, square)
	_check(home.has_point(bed) and World.is_walkable(bed), "the bed is a walkable corner of her home (%s)" % [bed])
	var corners: Array[Vector2i] = [home.position, home.position + Vector2i(home.size.x - 1, 0), home.position + Vector2i(0, home.size.y - 1), home.position + home.size - Vector2i.ONE]
	var far_most := true
	for corner: Vector2i in corners:
		if World.is_walkable(corner) and (corner - square.get_center()).length_squared() > (bed - square.get_center()).length_squared():
			far_most = false
	_check(far_most, "the walkable corner farthest from the square")
	var head := Resident.head_of(home, bed)
	_check((home.size.x >= home.size.y and head.y == 0 and head.x != 0) or (home.size.x < home.size.y and head.x == 0 and head.y != 0), "the head along the room's long side (%s)" % [head])
	# Night: she goes to bed and lies down.
	DayNight.set_hour(_spell_hour(mara.worker_id))
	_check(Resident.asleep_now(mara.worker_id), "her own sleep spell (772: %s)" % Townsfolk.sleep_spell(mara.worker_id))
	for i in 400:
		World.step()
		if mara.activity == "sleep":
			break
	for i in 6:
		World.step()
	_check(mara.doing == Resident.Doing.HOME and mara.tile == bed and mara.activity == "sleep" and mara.facing == head, "at home at night she lies on the bed, head to the wall (%s at %s, %s)" % [mara.activity, mara.tile, mara.facing])
	var awake: Dictionary = _main._awake_map()
	var code := ""
	var town_id := ""
	for building: Dictionary in _main._world_map.areas.get(World.zone.name, {}).get("buildings", []):
		if building.get("rect") is Rect2i and (building["rect"] as Rect2i).has_point(bed):
			code = str(building.get("code", ""))
			town_id = Client3D.awake_town(building, World.zone.name)
	var housed: Array = []  # Who else stands in her house (772: each sleeps in its own spell).
	var house_rect := Rect2i()
	for building: Dictionary in _main._world_map.areas.get(World.zone.name, {}).get("buildings", []):
		if str(building.get("code", "")) == code and building.get("rect") is Rect2i:
			house_rect = building["rect"]
	for each: GridEntity in World.townsfolk():
		if each != mara and each.spawned and each is Resident and house_rect.has_point(each.tile):
			housed.append("%s %s %s %s" % [(each as Resident).person, (each as Resident).activity, (each as Resident).doing, each.tile])
	_check(code.is_empty() or (awake.has(code) and awake[code] == false), "the lamp: her house is asleep (%s: %s; others in it: %s)" % [code, awake, housed])
	# Told under the house's own town, as the "town" message and the view
	# name it (the lamp's and the chimney's smoke); a home of no town, its
	# level's.
	_main._awake_tick()
	_check(code.is_empty() or World.towns.awake_of(town_id).get(code) == false,
		"told under its town %s: %s" % [town_id, World.towns.awake_of(town_id)])
	_test_asleep(mara, home)
	_test_laid_square()
	_test_home_owners()
	DayNight.set_hour(8.0)
	for i in Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.activity != "sleep", "morning: up")
	# The woodcutter's trip, end to end: a woodlot by the store, economy's trip stood in for, Main's tick sets her task.
	DayNight.set_hour(10.0)
	World.step()
	_check(mara.doing == Resident.Doing.WORK, "(10:00: at work)")
	var store: Dictionary = World.holdings.place(STORE)
	var lot := STORE.get_slice("/", 0) + "/soak_woodlot"
	var centre: Vector2i = _main._nearest_free(store.get("cell", Vector2i.ZERO) + Vector2i(0, 6))
	World.holdings._places[lot] = {"id": lot, "area": store["area"], "key": "soak_woodlot", "cell": centre, "name": "the test woodlot", "kind": "woodlot", "radius": 3, "worth": 1, "start": "town", "town": STORE}
	World.holdings._holder[lot] = "town"
	World.holdings._strength[lot] = 1
	World.holdings._since[lot] = World.steps
	World.production.retrain("rs-mara", "woodcutter")  # The worker's trade, which the body follows on the sync (566 amended, part 3).
	_sync()
	_check(mara.trade == "woodcutter", "retrained, her body follows the trade (%s)" % mara.trade)
	var site: Dictionary = World.production.site_of(STORE, "woodcutter")
	_check(not site.is_empty() and site.get("id") == lot, "(economy's site_of finds the woodlot)")
	var spot: Dictionary = _main._site_spot(site, STORE)
	_check(World.is_walkable(spot["cell"]) and absi(centre.x - spot["cell"].x) <= 3 and absi(centre.y - spot["cell"].y) <= 3
		and (spot["face"] == Resident.NO_CELL or not World.is_walkable(spot["face"])),
		"the woodlot's spot: a walkable cell within its radius with something that cannot be walked beside it (%s)" % [spot])
	var now := World.production.now()
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now, "back_at": now + 40000}
	_put(_player(), _main._nearest_free(centre + Vector2i(2, 2)))
	var task: Dictionary = _main._task_for(mara)
	_check(task.get("kind") == "chop" and task.get("cell") == spot["cell"] and not bool(task.get("walking", true)), "outbound: the task is to chop at the spot (%s)" % [task])
	for i in 600:
		World.step()
		if mara.tile == spot["cell"]:
			break
	for i in Resident.FAR_EVERY + 2:
		World.step()
	var want_face: Vector2i = mara.facing if spot["face"] == Resident.NO_CELL else mara._toward(spot["face"])
	_check(mara.tile == spot["cell"] and mara.activity == "chop" and mara.facing == want_face,
		"she walks to the spot and chops there, facing the tree (%s at %s, %s; spot %s, goal %s, doing %s)" % [mara.activity, mara.tile, mara.facing, spot, mara._goal, mara.doing])
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now - 40000, "back_at": now + 5}
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_log" and bool(task.get("walking", false)) and World.distance(task.get("cell", Vector2i.ZERO), store["cell"]) <= 2, "the return half: a log carried to the store (%s)" % [task])
	for i in Main.WORK_CHECK_TICKS + Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.activity == "carry_log", "shown on the way home (%s at %s)" % [mara.activity, mara.tile])
	# 521 amended (2): with no woodpile, the cell her carry names stays hers while she stands on it (it flipped:
	# the nearest free cell, asked afresh, skipped her own). No world steps: the clock and the bodies stay as they were.
	var carry_from := mara.tile
	var carry_task := mara.task
	var held: Vector2i = _main._nearest_free(store["cell"])
	mara.task = {"kind": "carry_log", "cell": held, "face": Resident.NO_CELL, "walking": true}
	_put(mara, held)
	var carry_cells := {}
	for i in 30:
		mara.task = _main._task_for(mara)
		carry_cells[mara.task.get("cell")] = true
	_check(carry_cells.size() == 1 and carry_cells.has(held), "no woodpile: the cell she carries to is kept over 30 checks while she stands on it (%s, cells %s)" % [held, carry_cells.keys()])
	var player_from: Vector2i = _player().tile
	_put(mara, carry_from)
	_put(_player(), held)
	var other: Vector2i = _main._task_for(mara).get("cell", held)
	_check(other != held, "her cell taken while she is off it: another (%s)" % [other])
	_put(_player(), player_from)
	mara.task = carry_task
	# The work props (566 amended): a chopping block in the woodlot and a woodpile by the store, stood as doorless solid buildings.
	var block: Vector2i = _main._nearest_free(centre + Vector2i(-1, 2))
	var pile: Vector2i = _main._nearest_free(store["cell"] + Vector2i(3, 0))
	_stand_prop(Main.CHOPPING_BLOCK, block)
	_stand_prop(Main.WOODPILE, pile)
	_main._site_spots.clear()
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now, "back_at": now + 40000}
	spot = _main._site_spot(site, STORE)
	_check(spot["face"] == block and World.distance(spot["cell"], block) == 1 and World.is_walkable(spot["cell"]),
		"with a chopping block in the woodlot the spot is beside it, facing it (%s, block %s)" % [spot, block])
	var nearer := true
	for side: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		if World.is_walkable(block + side) and (block + side - store["cell"]).length_squared() < (spot["cell"] - store["cell"]).length_squared():
			nearer = false
	_check(nearer, "the block's neighbour nearest the store")
	for i in 600:
		World.step()
		if mara.tile == spot["cell"]:
			break
	for i in Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.tile == spot["cell"] and mara.activity == "chop" and mara.facing == mara._toward(block),
		"she chops facing the block (%s at %s, %s)" % [mara.activity, mara.tile, mara.facing])
	# The turn by the walk home (521 amended): at the block while back_at leaves time to walk home, carrying once it does not.
	var walk_home: int = _main._walk_home(mara, spot["cell"], store["cell"])
	now = World.production.now()  # The clock has run on since the trip began.
	_check(walk_home >= World.distance(spot["cell"], store["cell"]) * 3, "the walk home is the route at her pace at least (%d steps)" % walk_home)
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now - 40000, "back_at": now + walk_home + 40}
	_check(_main._task_for(mara).get("kind") == "chop", "forty steps more than the walk home: still chopping")
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now - 40000, "back_at": now + walk_home - 1}
	_check(_main._task_for(mara).get("kind") == "carry_log", "one step short of it: she sets off home with the log")
	_main._trip_stub["rs-mara"] = {"site": lot, "from": now - 40000, "back_at": now + 5}
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_log" and task.get("face") == pile and World.distance(task.get("cell", Vector2i.ZERO), pile) == 1 and World.is_walkable(task.get("cell", pile)),
		"with a woodpile by the store the log is carried to its side (%s, pile %s)" % [task, pile])
	for i in 600:
		World.step()
		if mara.tile == task["cell"]:
			break
	for i in Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.tile == task["cell"] and mara.activity == "carry_log" and mara.facing == mara._toward(pile),
		"at the pile, facing it, the log still on her shoulder (%s at %s, %s)" % [mara.activity, mara.tile, mara.facing])
	# 992 (TASK 98), economy's set-down table (economy.json set_down: wood to the woodshed, beside its woodpile): a woodshed
	# the town lays takes the log in place of the store's woodpile; before its door with no woodpile by it.
	var shed_rect := Rect2i(_main._nearest_free((spot["cell"] + store["cell"]) / 2), Vector2i(2, 2))
	var buildings: Array = _main._world_map.areas.get(World.zone.name, {}).get("buildings", [])
	var shed := {"slot": "", "cell": shed_rect.position, "facing": Vector2i(0, 1), "rect": shed_rect, "blocks": [], "use": "woodshed", "town": STORE.get_slice("/", 1), "code": "shed"}
	buildings.append(shed)
	_main._site_spots.clear()
	var shed_front: Vector2i = Level.front_cell(shed_rect, Vector2i(0, 1))
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_log" and task.get("face") == shed_rect.get_center()
			and task.get("cell") == (shed_front if World.is_walkable(shed_front) else _main._nearest_free(shed_front)),
		"a woodshed laid, no woodpile by it: the log carried to its door, facing it, not to the store's pile (%s, shed %s)" % [task, shed_rect])
	var shed_pile: Vector2i = _main._nearest_free(shed_rect.end + Vector2i(1, 0))
	_stand_prop(Main.WOODPILE, shed_pile)
	_main._site_spots.clear()
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_log" and task.get("face") == shed_pile and World.distance(task.get("cell", Vector2i.ZERO), shed_pile) == 1,
		"its woodpile stood beside it: the log set down beside that pile, facing it (%s, pile %s)" % [task, shed_pile])
	_unstand_prop(shed_pile)
	buildings.erase(shed)
	_main._site_spots.clear()
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_log" and task.get("face") == pile, "the woodshed gone: to the store's woodpile again (%s)" % [task])
	_unstand_prop(block)
	_unstand_prop(pile)
	_main._site_spots.clear()
	_main._trip_stub["rs-mara"] = {}
	for i in Main.WORK_CHECK_TICKS + Resident.FAR_EVERY + 2:
		World.step()
	_check(_main._task_for(mara).is_empty() and mara.activity.is_empty(), "off the trip: nothing shown (%s)" % mara.activity)
	_main._trip_stub.erase("rs-mara")
	World.holdings._places.erase(lot)
	World.holdings._holder.erase(lot)
	World.holdings._strength.erase(lot)
	World.holdings._since.erase(lot)
	_main._site_spots.clear()
	World.production.retrain("rs-mara", "cook")
	_sync()
	# The carpenter's cells by progress.
	var rect := Rect2i(mara.tile + Vector2i(6, 6), Vector2i(4, 3))
	var slot_house := {"rect": rect, "facing": Vector2i(0, 1), "slot": "building.house"}
	var saw: Dictionary = _main._build_task(slot_house, 0.05)
	var hammer: Dictionary = _main._build_task(slot_house, 0.5)
	var front := Level.front_cell(rect, Vector2i(0, 1))
	_check(saw.get("kind") == "saw" and not rect.has_point(saw.get("cell", rect.position)) and World.distance(saw.get("cell", front), front) <= 1, "a slot building, no door record: the pad stage saws just outside the front cell (%s, front %s)" % [saw, front])
	_check(hammer.get("kind") == "hammer" and hammer.get("face") == rect.get_center(), "walls up: hammering, facing the building's middle (%s)" % [hammer])
	# A composed kind with a door (buildings' Level.site_cells, fd167d4b): the saw cell faces the sawbuck, the work cell is inside the door.
	var kind_house := {"rect": rect, "blocks": [rect], "facing": Vector2i(0, 1), "kind": "house", "seed": 2, "doors": [Vector3i(front.x, front.y - 1, Terrain.SOUTH)]}  # The edge between the cell inside the door and the front cell outside it.
	var cells: Dictionary = Level.site_cells(kind_house)
	saw = _main._build_task(kind_house, 0.05)
	hammer = _main._build_task(kind_house, 0.5)
	_check(saw.get("kind") == "saw" and saw.get("cell") == cells["saw"] and saw.get("face") == cells["sawbuck"] and not rect.has_point(cells["saw"]) and World.distance(cells["saw"], cells["sawbuck"]) == 1,
		"a kind with a door: sawing on buildings' saw cell facing the sawbuck (%s, cells %s)" % [saw, cells])
	_check(hammer.get("kind") == "hammer" and hammer.get("cell") == cells["work"] and rect.has_point(cells["work"]) and hammer.get("face") == rect.get_center(), "walls up: hammering on the work cell inside the door (%s)" % [hammer])
	_main._build_stub["rs-mara"] = {"use": "no_such_use", "progress": 0.5}
	_check(_main._task_for(mara).is_empty(), "a build with no map building here: nothing to stand at")
	_main._build_stub.erase("rs-mara")
	mara.task = {}
	World.despawn(mara)


## The hunter, the farmer and the shepherd at their work (566 amended, phase
## 2, npc's side): the hunter stalks at the ground's far end and carries game
## home only with a catch; the farmer hoes the field's rows while economy's
## field work counts and carries one sack a harvest; the shepherd herds about
## the pasture and shears in a shearing season.
func _test_field_work() -> void:
	print("\n== the hunter's stalk and game, the farmer's hoe and sack, the shepherd's herding and shearing (566 amended, phase 2, npc's side) ==")
	for body: GridEntity in World.townsfolk().duplicate():
		World.despawn(body)
	DayNight.set_hour(10.0)
	_sync()
	var mara := _body("rs-mara")
	_check(mara != null, "(Mara stands in the town)")
	if mara == null:
		return
	var store: Dictionary = World.holdings.place(STORE)
	var store_cell: Vector2i = store["cell"]
	# The hunter: a hunting ground by the store, economy's trip stood in for, its catch rolled at the start.
	var ground := STORE.get_slice("/", 0) + "/test_ground"
	var centre: Vector2i = _main._nearest_free(store_cell + Vector2i(8, 8))
	World.holdings._places[ground] = {"id": ground, "area": store["area"], "key": "test_ground", "cell": centre, "name": "the test ground", "kind": "hunting_ground",
		"radius": 2, "worth": 1, "start": "town", "town": STORE}
	World.holdings._holder[ground] = "town"
	World.holdings._strength[ground] = 1
	World.holdings._since[ground] = World.steps
	World.production.retrain("rs-mara", "hunter")
	_sync()
	_check(mara.trade == "hunter" and World.production.site_of(STORE, "hunter").get("id") == ground, "(a hunter; economy's site_of finds the ground)")
	var now := World.production.now()
	_main._trip_stub["rs-mara"] = {"site": ground, "from": now, "back_at": now + 40000, "catch": ""}
	var task: Dictionary = _main._task_for(mara)
	var spot: Dictionary = _main._stalk_spot(World.holdings.place(ground), store_cell)
	_check(task.get("kind") == "stalk" and task.get("cell") == spot["cell"] and task.get("face") == spot["face"] and not bool(task.get("walking", true)),
		"outbound: stalking at the ground's spot (%s)" % [task])
	var farther := false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cell := centre + Vector2i(dx, dy)
			if World.is_walkable(cell) and (cell - store_cell).length_squared() > (spot["cell"] - store_cell).length_squared():
				farther = true
	var away: Vector2i = spot["cell"] - store_cell
	_check(not farther and World.is_walkable(spot["cell"]) and absi(spot["cell"].x - centre.x) <= 2 and absi(spot["cell"].y - centre.y) <= 2
		and spot["face"] == spot["cell"] + Vector2i(signi(away.x), signi(away.y)),
		"the spot is the ground's walkable cell farthest from the store, facing on away from it (%s, centre %s)" % [spot, centre])
	for i in 600:
		World.step()
		if mara.tile == spot["cell"]:
			break
	for i in Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.tile == spot["cell"] and mara.activity == "stalk" and mara.facing == mara._toward(spot["face"]),
		"she walks to the spot and stalks there, facing away from the town (%s at %s, %s)" % [mara.activity, mara.tile, mara.facing])
	now = World.production.now()
	_main._trip_stub["rs-mara"] = {"site": ground, "from": now - 40000, "back_at": now + 5, "catch": ""}
	_check(_main._task_for(mara).is_empty(), "the return half with no catch: nothing carried, a plain walk home")
	_main._trip_stub["rs-mara"] = {"site": ground, "from": now - 40000, "back_at": now + 5, "catch": "deer"}
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_game" and bool(task.get("walking", false)) and World.distance(task.get("cell", spot["cell"]), store_cell) <= 1,
		"with a catch: the game carried to the store (%s)" % [task])
	# 992 (TASK 98), economy's set-down table (meat to the smokehouse): a smokehouse the town lays takes the game, before its door.
	var smoke_rect := Rect2i(_main._nearest_free((spot["cell"] + store_cell) / 2), Vector2i(2, 2))
	var laid: Array = _main._world_map.areas.get(World.zone.name, {}).get("buildings", [])
	var smokehouse := {"slot": "", "cell": smoke_rect.position, "facing": Vector2i(0, 1), "rect": smoke_rect, "blocks": [], "use": "smokehouse", "town": STORE.get_slice("/", 1), "code": "smoke"}
	laid.append(smokehouse)
	_main._site_spots.clear()
	var smoke_front: Vector2i = Level.front_cell(smoke_rect, Vector2i(0, 1))
	var to_smoke: Dictionary = _main._task_for(mara)
	_check(to_smoke.get("kind") == "carry_game" and to_smoke.get("face") == smoke_rect.get_center()
			and to_smoke.get("cell") == (smoke_front if World.is_walkable(smoke_front) else _main._nearest_free(smoke_front)),
		"a smokehouse laid: the game carried to its door, facing it (%s, smokehouse %s)" % [to_smoke, smoke_rect])
	laid.erase(smokehouse)
	_main._site_spots.clear()
	for i in Main.WORK_CHECK_TICKS + Resident.FAR_EVERY + 2:
		World.step()
	_check(mara.activity == "carry_game", "shown on the way home (%s at %s)" % [mara.activity, mara.tile])
	_main._trip_stub.erase("rs-mara")
	World.holdings._places.erase(ground)
	World.holdings._holder.erase(ground)
	World.holdings._strength.erase(ground)
	World.holdings._since.erase(ground)
	_main._site_spots.clear()
	# The farmer: a field standing in the town, the crop's stage, economy's field_work stood in for.
	DayNight.set_hour(10.0)
	var buildings: Array = _main._world_map.areas[TOWN]["buildings"]
	var field := Rect2i(4, 6, 5, 3)  # The test town is 15 x 10 cells: below the square, east of the healer's hut.
	var field_house := {"slot": "building.field", "rect": field, "facing": Vector2i(0, 1), "town": "store", "use": "field", "code": ""}
	buildings.append(field_house)
	var town_record := World.towns._town(STORE)
	town_record["buildings"]["field"] = {"kind": "field", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
	now = World.production.now()
	town_record["crop"] = {"stage": "", "growth": 0.0, "worked": 0, "season": Season.name_at(now), "roots": false, "at": now, "flattened": -1}
	World.production.retrain("rs-mara", "farmer")
	_sync()
	_check(mara.trade == "farmer" and mara.places["work"] == field and _main._use_rect(STORE, "field") == field, "(a farmer, the field her work: %s)" % [mara.places["work"]])
	_main._field_work_stub[STORE] = false
	_check(_main._task_for(mara).is_empty(), "her work not counting (economy's field_work false): nothing to show")
	_main._field_work_stub[STORE] = true
	var rows: Array[Vector2i] = _main._row_cells(field)
	_check(rows.size() == 15 and rows[0] == field.position and rows[4] == field.position + Vector2i(4, 0) and rows[5] == field.position + Vector2i(4, 1)
		and rows[9] == field.position + Vector2i(0, 1) and rows[10] == field.position + Vector2i(0, 2), "the rows run to and fro (%s)" % [rows.slice(0, 11)])
	task = _main._task_for(mara)
	_check(task.get("kind") == "hoe" and task.get("cell") == rows[0] and not bool(task.get("walking", true)),
		"her work counting: hoeing from the field's first cell, nothing shown till she is in it (%s)" % [task])
	var seen := {}
	for i in 1500:
		World.step()
		if field.has_point(mara.tile) and mara.activity == "hoe":
			seen[mara.tile] = true
		if seen.size() >= 4:
			break
	_check(seen.size() >= 4, "in the field she hoes along the rows, cell by cell (%d cells seen, at %s)" % [seen.size(), mara.tile])
	_check(not _main._task_for(mara).is_empty() and _main._task_for(mara).get("kind") == "hoe" and bool(_main._task_for(mara).get("walking", false)), "in the field, shown between the cells")
	# The crop brought in: one sack to the store, once a harvest.
	town_record["crop"]["stage"] = "harvested"
	_main._field_work_stub[STORE] = false
	task = _main._task_for(mara)
	_check(task.get("kind") == "carry_sack" and bool(task.get("walking", false)) and World.distance(task.get("cell", field.position), store_cell) <= 1,
		"the crop brought in: a sack carried to the store (%s)" % [task])
	for i in 900:
		World.step()
		if World.distance(mara.tile, store_cell) <= 1:
			break
	var in_way: Array = []
	for body: GridEntity in World.get_entities():
		if body != mara and body.spawned and World.distance(body.tile, mara.tile) <= 2:
			in_way.append("%s %s" % [body.name, body.tile])
	_check(World.distance(mara.tile, store_cell) <= 1 and mara.activity == "carry_sack", "(she reaches the store with it: %s at %s; goal %s, task %s, route %s, retry %d, stuck %d, %s, store %s, near %s)" % [
		mara.activity, mara.tile, mara._goal, mara.task.get("cell"), mara._route, mara._retry_at - World.tick, mara._stuck, Resident.Doing.keys()[mara.doing], store_cell, in_way])
	_check(_main._task_for(mara).is_empty() and str(_main._sacks.get("rs-mara", "")) == "harvested", "set down: nothing more this harvest")
	town_record["crop"]["stage"] = ""
	_main._task_for(mara)
	_check(not _main._sacks.has("rs-mara"), "the stage turned: the next harvest gets its sack")
	buildings.erase(field_house)
	town_record["buildings"].erase("field")
	town_record.erase("crop")
	_main._field_work_stub.erase(STORE)
	_main._rows.erase("rs-mara")
	# The shepherd: a pasture standing, the flock by the season (Season's year set and put back).
	var year := Season.to_dict()
	Season.set_season("summer")
	DayNight.set_hour(10.0)
	var pasture := Rect2i(9, 1, 3, 4)  # North of the hut, west of the shed's walls.
	var pasture_house := {"slot": "building.pasture", "rect": pasture, "facing": Vector2i(0, 1), "town": "store", "use": "pasture", "code": ""}
	buildings.append(pasture_house)
	town_record["buildings"]["pasture"] = {"kind": "pasture", "level": 1, "state": Towns.STANDING, "since": World.towns.now(), "job": 0}
	town_record["flock"] = {"count": 6.0, "season": "summer", "sheared": false, "worked": 0, "at": World.towns.now()}
	World.production.retrain("rs-mara", "shepherd")
	_sync()
	_check(mara.trade == "shepherd" and mara.places["work"] == pasture, "(a shepherd, the pasture her work: %s)" % [mara.places["work"]])
	task = _main._task_for(mara)
	_check(task.get("kind") == "herd" and pasture.has_point(task.get("cell", Vector2i(-1, -1))) and task.get("face") == pasture.get_center() and not bool(task.get("walking", true)),
		"summer: herding, a cell of the pasture facing its middle (%s)" % [task])
	var first: Vector2i = task.get("cell", Vector2i(-1, -1))
	for i in Main.HERD_DWELL + 1:
		World.step()
	var later: Vector2i = _main._task_for(mara).get("cell", first)
	_check(later != first and pasture.has_point(later), "a spell later, another cell of it (%s then %s)" % [first, later])
	_step_until(func() -> bool: return mara.activity == "herd", 600)
	_check(mara.activity == "herd" and pasture.has_point(mara.tile), "shown in the pasture (%s at %s)" % [mara.activity, mara.tile])
	Season.set_season("spring")
	_step_until(func() -> bool: return World.towns.flock(STORE).get("season") == "spring", 600)  # The towns' tick (every so many steps) sees the season.
	var flock: Dictionary = World.towns.flock(STORE)
	_check(flock.get("season") == "spring" and not bool(flock.get("sheared", true)), "(spring: the flock unshorn: %s)" % [flock])
	task = _main._task_for(mara)
	_check(task.get("kind") == "shear" and task.get("cell") == pasture.get_center() and task.get("face") == Resident.NO_CELL, "spring, the flock unshorn: shearing at the pasture's middle (%s)" % [task])
	_step_until(func() -> bool: return mara.activity == "shear", 600)
	_check(mara.activity == "shear" and mara.tile == pasture.get_center(), "shown there (%s at %s)" % [mara.activity, mara.tile])
	town_record["flock"]["sheared"] = true
	_check(_main._task_for(mara).get("kind") == "herd", "sheared: herding again")
	Season.from_dict(year)
	buildings.erase(pasture_house)
	town_record["buildings"].erase("pasture")
	town_record.erase("flock")
	_main._site_spots.clear()
	World.production.retrain("rs-mara", "cook")
	_sync()
	mara.task = {}
	World.despawn(mara)


## A work prop (566 amended) of [param slot] stood at [param cell] in the
## zone, as Level lays a doorless solid building: its record on the world
## map's buildings, its cell out of the floor.
func _stand_prop(slot: String, cell: Vector2i) -> void:
	var buildings: Array = _main._world_map.areas.get(World.zone.name, {}).get("buildings", [])
	buildings.append({"slot": slot, "cell": cell, "facing": Vector2i(0, 1), "rect": Rect2i(cell, Vector2i.ONE), "blocks": [], "use": "", "town": "", "code": ""})
	World._floor.erase(cell)


## The prop stood at [param cell] by _stand_prop taken away again.
func _unstand_prop(cell: Vector2i) -> void:
	var buildings: Array = _main._world_map.areas.get(World.zone.name, {}).get("buildings", [])
	for i in range(buildings.size() - 1, -1, -1):
		if buildings[i].get("rect") == Rect2i(cell, Vector2i.ONE) and str(buildings[i].get("code", "-")).is_empty():
			buildings.remove_at(i)
	World._floor[cell] = true


## A free cell of [param area] (not [param from]) a path from [param from]
## reaches, the farthest such; [param from] when none.
func _reachable_from(from: Vector2i, area: Rect2i) -> Vector2i:
	var best := from
	var best_d := 0
	for y in area.size.y:
		for x in area.size.x:
			var cell := area.position + Vector2i(x, y)
			if cell == from or not World.is_walkable(cell) or not World.is_free(cell):
				continue
			var d := World.distance(from, cell)
			if d > best_d and not World.find_path(from, cell, false).is_empty():
				best = cell
				best_d = d
	return best


## A named enemy's memories (716, npc's side): its card rolled once, a
## capped list of memories, a track per player and the word from it, its
## meeting line by that word (or by their running), an emote for a kind
## that doesn't talk, its rising as news in the towns near, a quest reset
## forgetting the player, and its strength never moved by any of it.
func _test_named_enemy() -> void:
	print("\n== a named enemy remembers who it met, fought, fell to and saw run (716, npc's side) ==")
	var player := _player()
	_check(player != null, "(a player in the town)")
	if player == null:
		return
	var pid := Net.player_id
	NamedEnemy.define_for_test("rs-gorm", {"name": "Gorm", "kind": "robber", "strength": {"hp": 1.2, "damage": 1.1, "speed": 1.0}})
	NamedMind.use_lines({"stranger": ["Fresh meat."], "known": ["You again."], "foe": ["Back for more?"], "bane": ["Not this time."],
		"prey": ["You never learn."], "fled_from": ["Last time you ran."], "rose": ["%s walks again."], "emote": ["snarls"], "speaks": ["robber"]})
	var strength: Dictionary = World.named_enter("rs-gorm", "robber")["strength"].duplicate()
	var foe := _main._spawn({"script": "res://tests/foe_stub.gd", "shape": "capsule", "name": "Gorm", "tile": _main._nearest_free(player.tile + Vector2i(3, 0))}) as Monster
	_check(foe != null, "(Gorm stands near)")
	if foe == null:
		return
	foe.named_id = "rs-gorm"
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	_main._named_said_at.clear()
	_main._on_named_event("rs-gorm", "met", pid)
	var record := World.named_record("rs-gorm")
	_check(not record["card"].is_empty() and str(record["card"]["traits"]["name"]) == "Gorm", "its card rolled once (%s)" % [record["card"].get("traits", {})])
	_check(spoken == ["Fresh meat."], "a stranger met: its stranger line (%s)" % [spoken])
	_check(NamedMind.word(record, pid) == "known" and record["memories"].size() == 1 and str(record["memories"][0]["player"]) == pid,
		"kept: a memory and a count, the word known")
	var card: Dictionary = record["card"].duplicate(true)
	_main._on_named_event("rs-gorm", "fought", pid)
	_main._on_named_event("rs-gorm", "killed_by", pid)
	_check(World.named_record("rs-gorm")["card"] == card, "the card stays as rolled")
	_check(NamedMind.word(World.named_record("rs-gorm"), pid) == "foe", "fought and fell once: a foe")
	_main._on_named_event("rs-gorm", "killed_by", pid)
	_check(NamedMind.word(World.named_record("rs-gorm"), pid) == "bane", "fell to them twice: its bane")
	_main._named_said_at.clear()
	spoken.clear()
	_main._on_named_event("rs-gorm", "met", pid)
	_check(spoken == ["Not this time."], "met again: its bane line (%s)" % [spoken])
	_main._on_named_event("rs-gorm", "fled_from", pid)
	_main._named_said_at.clear()
	spoken.clear()
	_main._on_named_event("rs-gorm", "met", pid)
	_check(spoken == ["Last time you ran."], "after their running: that, whatever the word (%s)" % [spoken])
	spoken.clear()
	_main._on_named_event("rs-gorm", "met", pid)
	_check(spoken.is_empty(), "a second line within the minute: none")
	for i in 4:
		_main._on_named_event("rs-gorm", "fought", pid)
	record = World.named_record("rs-gorm")
	_check(record["memories"].size() == NamedMind.MEMORIES_KEPT and int(record["track"][pid]["fought"]) == 5 and int(record["track"][pid]["met"]) == 4,
		"memories capped at %d, the counts kept whole (%s)" % [NamedMind.MEMORIES_KEPT, record["track"][pid]])
	_check(record["strength"] == strength, "its strength as it was (%s)" % [record["strength"]])
	print("\n== one that doesn't talk snarls; its rising is the towns' news ==")
	record["kind"] = "skeleton"
	World.set_named_record("rs-gorm", record)
	_main._named_said_at.clear()
	spoken.clear()
	_main._on_named_event("rs-gorm", "met", pid)
	_check(spoken.is_empty() and _main.party_log.last(1) == ["Gorm snarls."], "an emote in the party log (%s)" % [_main.party_log.last(1)])
	_main._on_named_event("rs-gorm", "rose", "")
	var log: Array = Offers._call(Offers.ctx, "memory", [STORE])
	var news := log.filter(func(entry: Variant) -> bool: return entry is Dictionary and str(entry.get("text", "")) == "Gorm walks again")
	_check(news.size() == 1 and bool(news[0].get("event", false)), "the town near remembers it as news (%d)" % news.size())
	_check(World.named_record("rs-gorm")["memories"].size() == NamedMind.MEMORIES_KEPT and World.named_record("rs-gorm")["track"].size() == 1, "rose is no player's memory")
	for town: String in World.towns._towns:
		var kept: Array = Offers._call(Offers.ctx, "memory", [town])
		Offers._call(Offers.ctx, "set_memory", [town, kept.filter(func(entry: Variant) -> bool: return not entry is Dictionary or str(entry.get("text", "")) != "Gorm walks again")])
	print("\n== the quest reset forgets them, with standing ==")
	var cleared: Array[String] = _main.quests_forget(pid, true)
	record = World.named_record("rs-gorm")
	_check(cleared.has("memories of 1 named enemy") and not record["track"].has(pid) and record["memories"].is_empty(), "forgotten (%s)" % [cleared])
	Net.message_received.disconnect(heard)
	World.despawn(foe)
	World.named.erase("rs-gorm")
	NamedEnemy.reset_for_test()
	NamedMind.use_lines({})
	_main._named_said_at.clear()


## Visitors (711, npc's side): a stranger passing through has a body at
## the inn, store or temple while the town is near, no worker and no card;
## a click greets by kind and tells one piece of news a visit; a pedlar's
## wares are offers, bought through economy and minted into the hands;
## typed words never reach one; going on, the body walks to the road's edge
## and is gone.
## 853 amended (11): the stall's keeper's day is his work (people work's last blocker): WORK 06-18 by "vendor"'s day, his
## trade still ""; at maps' vendor spot he tends in bouts, and a hail or a barter stops it at once, turned to
## the buyer; his sleep (by id and bed, not his day) is as before, so his window opens when it did.
func _test_vendor_day(rolf: Resident, stand: Dictionary, given: Dictionary) -> void:
	print("\n== the stall's keeper's day is his work (853 amended (11)) ==")
	_check(Resident.day_key("", rolf.worker_id) == Resident.VENDOR_DAY and Resident.day_key("smith", "rs-x") == "smith" and rolf.trade == "",
		"his day is the vendor's, his trade still \"\" (%s)" % rolf.trade)
	var by_day := true
	for h in range(7, 17):
		by_day = by_day and Resident.doing_at(rolf.trade, h + 0.5, "", "", rolf.worker_id) == Resident.Doing.WORK
	_check(by_day and Resident.doing_at(rolf.trade, 23.5, "", "", rolf.worker_id) != Resident.Doing.WORK
		and Resident.doing_at("", 12.5) == Resident.Doing.SQUARE, "at work through the day, noon too; not at night; the default day's noon the square (969), not his stall")
	# No temple hour for him (saturn: his temple morning stood him at his stall as TEMPLE till 09); others keep theirs.
	Townsfolk.test_temple_day = true
	var his_temple := Resident.doing_at(rolf.trade, 9.5 + Townsfolk.offset_of(rolf.worker_id), "", "", rolf.worker_id, 0)
	var smiths_temple := Townsfolk.whereabouts("smith", 9.5 + Townsfolk.offset_of("rs-x"), "", "", "rs-x", 0)
	Townsfolk.test_temple_day = false
	_check(his_temple == Resident.Doing.WORK and smiths_temple == "temple", "his temple morning: at work, tending (a smith's still the temple: %s)" % smiths_temple)
	var awake_by_day := true
	for h in range(6, 18):
		awake_by_day = awake_by_day and not Townsfolk.asleep_at(rolf.worker_id, h + 0.5)
	_check(awake_by_day, "his window's rule (_send_offers: not asleep) reads his sleep spell by id and his bed, never his day: awake 06-18, so open all day; his night as before")
	# At maps' vendor spot, his day's work: he tends in bouts; a hail and a barter each stop it at once.
	var was_places := rolf.places.duplicate(true)
	var was_tile := rolf.tile
	var places: Dictionary = rolf.places.duplicate(true)
	places["spots"] = {"work": [stand]}
	rolf.places = places
	rolf.task = {}
	rolf.doing = Resident.Doing.WORK
	rolf.addressing = ""
	World._relocate(rolf, stand["cell"])
	rolf._spot = stand
	rolf._goal = stand["cell"]
	rolf._world_set_facing(rolf._toward(stand["face"]))
	rolf._shown = ""
	rolf._bout_end = -1
	rolf._show_work()
	var tending := rolf.activity
	var buyer: Player = _player()
	_main._stop_work_for(rolf, buyer)
	var hailed := rolf.activity == "" and not rolf.addressing.is_empty()
	rolf.addressing = ""
	rolf._world_set_facing(rolf._toward(stand["face"]))
	rolf._bout_end = -1
	rolf._show_work()
	var again := rolf.activity
	var served: Resident = _main._serve(buyer, rolf, rolf.worker_id)
	_check(tending == "tend" and hailed and again == "tend" and served == rolf and rolf.activity == ""
		and rolf._address_until - World.tick == Resident.SERVE_SECONDS * World.TICK_RATE, "at his spot he tends (%s); a hail stops it, and a barter stops it turned to the buyer at once" % tending)
	rolf.addressing = ""
	rolf.places = was_places
	rolf._spot = {}
	World._relocate(rolf, was_tile)
	rolf._goal = was_tile


## 890: a player's question a resident's mind answers from the world's data at the moment of asking. No world
## steps; the vendor rule and the clock put back.
func _test_asked_facts() -> void:
	print("\n== asked facts (890): who sells it, who has work, who you are, what's out there, from the data now ==")
	var player := _player()
	var body: Resident = null
	for entity: GridEntity in World.townsfolk():
		var each := entity as Resident
		if each != null and each.spawned and each.town == STORE and not each.worker_id.begins_with(Offers.VENDOR) and not each.worker_id.begins_with(Offers.VISITOR) \
				and each.player_id.is_empty():
			body = each
			break
	_check(player != null and body != null, "a player and a townsperson to ask")
	if player == null or body == null:
		return
	_check(Main.asked_item(Offers._plain("Where can I get a sword?")) == "sword" and Main.asked_item(Offers._plain("where can i get a zorblax")) == ""
		and Main.asked_item(Offers._plain("any swords?")) == "sword", "the item a line names, its plural too; an unknown word names none")
	var unknown: Array = _main._asked_facts(body, player, "Where can I get a zorblax?")
	_check(unknown.is_empty(), "an unknown word: no goods sentence, no false \"nobody\" (%s)" % [unknown])
	_check(_main._asked_facts(body, player, "Lovely weather.").is_empty(), "no question of its kinds: nothing added")
	var rule: Dictionary = World.economy.rules.get("vendor", {}) if World.economy != null else {}
	if not rule.is_empty():
		var towns_was: Array = (rule.get("towns", []) as Array).duplicate()
		rule["towns"] = [STORE]
		var said: Array = _main._asked_facts(body, player, "Where can I get a sword?")
		var hour_was := DayNight.hour(DayNight.now())
		DayNight.set_hour(2.5)  # His night: he is abed or at the inn, not at his stall.
		var at_night: Array = _main._asked_facts(body, player, "Where can I get a sword?")
		DayNight.set_hour(hour_was)
		rule["towns"] = towns_was
		var named := said.any(func(s: String) -> bool: return str(rule.get("name", "")) in s and "swords" in s)
		_check(named and said.size() <= 2, "a sword: the stall's keeper by name, where he keeps shop (%s)" % [said])
		_check(at_night == said, "at night, where he keeps shop, not where he is (%s)" % [at_night])
		_check(not str(said).contains(player.name) and not str(said).contains(Net.player_id), "nothing of the player, or any player")
	var none: Array = _main._asked_facts(body, player, "Who sells a lantern?") if Items.exists("lantern") else []
	_check(none.is_empty() or none.any(func(s: String) -> bool: return s.begins_with("Nobody here sells") or " sells " in s),
		"a real item: who sells it, or nobody (%s)" % [none])
	var me: Array = _main._asked_facts(body, player, "Who are you?")
	var job: Array = _main._asked_facts(body, player, "What's your job?")
	var sell: Array = _main._asked_facts(body, player, "Where can I sell my sword?")
	# "Around here" asks no wilds (lore); "any fish around here" asks fish since 890 amended (1), never the wilds.
	var around: Array = _main._asked_facts(body, player, "Anything around here?")
	around.append_array(_main._asked_facts(body, player, "Any fish around here?").filter(func(s: String) -> bool: return " lies " in s))
	_check(job.size() == 1 and str(job[0]).begins_with("You are") and sell.is_empty() and around.is_empty(),
		"lore's checks: \"your job\" asks who it is; selling asks for a buyer, no seller named; \"around here\" is no wilds question (%s, %s, %s)" % [job, sell, around])
	_check(me.size() == 1 and body.person in me[0] and me[0].begins_with("You are"), "who are you: its own name and trade (%s)" % [me])
	var work: Array = _main._asked_facts(body, player, "Is there any work for me?")
	_check(work.size() >= 1 and not work.any(func(s: String) -> bool: return body.person in s), "any work: who else has an ask, or nobody; never itself (%s)" % [work])
	var near := Main.asked_far(10, Main.asked_rule())
	var far := Main.asked_far(9999, Main.asked_rule())
	_check(near == "a short walk" and far == "far off", "distances in words (%s, %s)" % [near, far])
	var places: Array[Dictionary] = _main._asked_places(STORE)
	var kinds_ok := places.all(func(p: Dictionary) -> bool: return str(p["name"]) != str(World.holdings.place(STORE).get("name", "")))
	var sorted := true
	for i in range(1, places.size()):
		sorted = sorted and int(places[i]["d"]) >= int(places[i - 1]["d"])
	_check(kinds_ok and sorted, "the wilds: the town's named places beyond it, nearest first, not its own (%s)" % [places.map(func(p: Dictionary) -> String: return "%s %s %s" % [p["name"], p["way"], p["far"]])])
	# Lore's survey of a stranger's first questions (2026-11-12), printed for lore and voice to read: what each adds,
	# and whether the offers' own lines (Offers.ask_kind: wares, work, news) take it before the mind hears it.
	var taverner: Resident = null
	for entity: GridEntity in World.townsfolk():
		if entity is Resident and (entity as Resident).spawned and (entity as Resident).town == STORE and (entity as Resident).trade == "taverner":
			taverner = entity
	for asked: Resident in ([body, taverner] if taverner != null else [body]):
		for line: String in ["Where can I fish?", "What's down in the crypt?", "Where can I get a sword?", "Is there any work?",
				"Who's in charge here?", "What's out in the wilds?", "Where can I sleep?", "Who are you?", "What's dangerous around here?",
				"Where can I buy food?", "Tell me about this town.", "Any news?", "Where's the smith?", "What's that temple?", "Is it safe at night?"]:
			print("  ASKED %s | %s | offers: %s | %s" % [asked.trade if not asked.trade.is_empty() else "townsperson", line,
				Offers.ask_kind(line) if not Offers.ask_kind(line).is_empty() else "-", _main._asked_facts(asked, player, line)])
	_test_asked_more(body, player)  # 890 amended (1).
	body.asked_facts = ["Rolf sells swords, at the weapon stall."]
	var facts := body.facts_now()
	body.asked_facts = []
	var at := facts.find("What was just asked, and what is true of it now: Rolf sells swords, at the weapon stall.")
	var lore := -1
	for i in facts.size():
		if facts[i].begins_with("What you know of the world"):
			lore = i
	_check(at >= 0 and (lore < 0 or at < lore), "in the mind's facts, ahead of what it knows of the world (at %d, lore at %d)" % [at, lore])


## 890 amended (1): fish, rest and the smith, each with the town as it is and as it isn't (no steps; put back).
func _test_asked_more(body: Resident, player: Player) -> void:
	var said_has := func(lines: Array[String], bit: String) -> bool: return lines.any(func(s: String) -> bool: return bit in s)
	# Fish: the nearest water by its name, or nothing where none is laid; a rod's sellers; a rod carried.
	var fish: Array[String] = _main._asked_facts(body, player, "Where can I go fishing?")
	var water: Dictionary = _main._asked_water(STORE)
	_check((water.is_empty() and not said_has.call(fish, "nearest fishing")) or (not water.is_empty() and said_has.call(fish, "The nearest fishing is " + str(water["name"]))),
		"fish: the nearest water by its name, or nothing where none is laid (%s)" % [fish])
	_check(said_has.call(fish, "fishing rods"), "fish: who sells a rod, or nobody (%s)" % [fish])
	var free := -1
	for slot in player.slots.size():
		if player.slots[slot].is_empty() and free < 0:
			free = slot
	if free >= 0:
		World.put_item(player, player, free, World.items.mint(Main.ROD, "built"))
		var with_rod: Array[String] = _main._asked_facts(body, player, "Where can I go fishing?")
		World.take_item(player, player, free)
		_check(said_has.call(with_rod, "carries a fishing rod") and not said_has.call(fish, "carries a fishing rod"), "fish: a rod carried is said, and only then")
	var both: Array[String] = _main._asked_facts(body, player, "Where can I buy a fishing rod to go fishing?")
	_check(both.filter(func(s: String) -> bool: return "fishing rods" in s).size() == _main._asked_sellers(STORE, Main.ROD, player).slice(0, 2).size() + (1 if _main._asked_sellers(STORE, Main.ROD, player).is_empty() else 0),
		"fish and goods both asked: the rod's sellers said once (%s)" % [both])
	# Rest: the warm rests nearest first, at most two, or nothing with none; never a word of beds.
	var rest: Array[String] = _main._asked_facts(body, player, "Where can I sleep tonight?")
	var rests: Array[Dictionary] = _main._warm_rest_places(str(World.holdings.place(STORE).get("area", "")))
	_check(rest.size() == mini(rests.size(), 2) and rest.all(func(s: String) -> bool: return " is warm, " in s and not "bed" in s),
		"rest: the warm rests, nearest first, at most two, nothing of beds (%s)" % [rest])
	_check(not _main._asked_facts(body, player, "Tell me about the rest of the town.").any(func(s: String) -> bool: return " is warm, " in s),
		"rest: \"the rest of the town\" asks nothing of rest")
	# 890 amended (2) (lore's words, the coordinator's go): the plain ways of asking ask rest; the town's rest still not.
	var asks_rest := func(line: String) -> bool: return Main._asked_is(Offers._plain(line), Main.asked_rule(), "rest")
	_check(asks_rest.call("Where can I rest?") and asks_rest.call("Where can we rest?") and asks_rest.call("I need to rest up.")
		and not asks_rest.call("Tell me about the rest of the town."), "rest: \"where can I rest?\", \"where can we rest?\", \"rest up\" ask it; the town's rest not")
	# The smith: a smith there by name and place; none, then the sought word and blade sellers, never a smith who isn't there.
	var smith: Array[String] = _main._asked_facts(body, player, "Where's the smith?")
	# The smiths there: residents of the trade not away (an earlier case takes the town's; only these are sent off
	# and brought back below, so the town is left as it was).
	var smiths: Array[String] = []
	for who: String in World.towns.residents(STORE):
		if Main.SMITH in World.production.trades_of(who) and not bool(World.production.worker(who).get("away", false)):
			smiths.append(who)
	if not smiths.is_empty():
		_check(smith.size() == smiths.size() and smith.all(func(s: String) -> bool: return s.contains("the smith works at")), "smith: there, by name and where (%s)" % [smith])
	else:
		_check(smith.size() >= 1 and smith[0] == "The town has no smith now." and not said_has.call(smith, "the smith works"), "smith: none, said so (%s)" % [smith])
	for who: String in smiths:
		World.production.set_away(who, true)
	var none: Array[String] = _main._asked_facts(body, player, "Where's the smith?")
	for who: String in smiths:
		World.production.set_away(who, false)
	_check(none.size() >= 1 and none[0] == "The town has no smith now." and none.size() <= 4 and not none.any(func(s: String) -> bool: return "%s" in s),
		"smith gone: none said, the sought word, at most two weapon sellers (%s)" % [none])
	_check(not str(none).contains(player.name), "nothing of the player")


func _test_vendor() -> void:
	print("
== the starter stall: Rolf by the store, a greeting, the base weapons at 1 gold, minted and marked starter (736, npc's side) ==")
	var player := _player()
	if player == null or World.economy == null or not World.economy.has_method("vendor_sale") or World.economy.rules.get("vendor", {}).is_empty():
		_check(true, "(no player or economy's vendor: skipped)")
		return
	var pid := Net.player_id
	var rule: Dictionary = World.economy.rules["vendor"]
	var towns_was: Array = (rule.get("towns", []) as Array).duplicate()
	rule["towns"] = [STORE]  # The test town in place of Umbrage's store.
	_sync()
	var rolf := _body(Offers.VENDOR + STORE)
	_check(rolf != null and rolf.person == str(rule.get("name", "")) and World.production.worker(rolf.worker_id).is_empty(), "a body by the store, named by the rule, no worker")
	if rolf == null:
		rule["towns"] = towns_was
		return
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	_check(rolf.places.get("work", Rect2i()).has_point(store), "he keeps to the store (%s)" % [rolf.places.get("work")])
	# Buildings' stall (the "stall" place vendor.stall names in his town): he stands behind its counter instead,
	# and another stall place keyed before it (a second one laid) never takes him (736 amended).
	var town := World.holdings.place(STORE)
	var stall_id := "%s/test_stall" % town.get("area", "")
	var decoy_id := "%s/a_stall" % town.get("area", "")
	var stall_cell := store + Vector2i(4, 1)
	var stall_was: Variant = rule.get("stall")
	rule["stall"] = "test_stall"
	World.holdings._places[stall_id] = {"id": stall_id, "area": town.get("area", ""), "key": "test_stall", "cell": stall_cell, "name": "a stall",
		"kind": "stall", "radius": 1, "worth": 0, "start": "", "town": STORE}
	World.holdings._places[decoy_id] = {"id": decoy_id, "area": town.get("area", ""), "key": "a_stall", "cell": store + Vector2i(-4, 1), "name": "a stall",
		"kind": "stall", "radius": 1, "worth": 0, "start": "", "town": STORE}
	var spot: Rect2i = _main._vendor_spot(STORE, store)
	World.holdings._places.erase(stall_id)
	var decoy_only: Rect2i = _main._vendor_spot(STORE, store)
	World.holdings._places.erase(decoy_id)
	_check(spot == Rect2i(stall_cell - Vector2i.ONE, Vector2i(3, 3)), "his named stall: behind its counter, not the one keyed first (%s)" % [spot])
	_check(decoy_only == Rect2i(store - Vector2i(2, 2), Vector2i(5, 5)), "another stall alone never takes him: by the store (%s)" % [decoy_only])
	_check(_main._vendor_spot(STORE, store) == Rect2i(store - Vector2i(2, 2), Vector2i(5, 5)), "no stall: by the store")
	# His side of the counter (853): Umbrage's, the stall (203, 197) facing south, him at (203, 196).
	var about := Rect2i(202, 195, 3, 3)
	_check(Main._behind_counter(about, Vector2i(203, 197), Vector2i(0, 1)) == Rect2i(202, 195, 3, 2)
		and Main._behind_counter(about, Vector2i(204, 196), Vector2i(1, 0)) == Rect2i(202, 195, 2, 3)
		and Main._behind_counter(about, Vector2i(203, 190), Vector2i(0, 1)) == about,
		"a stall's keeper keeps behind its counter, never round to its front (%s)" % [Main._behind_counter(about, Vector2i(203, 197), Vector2i(0, 1))])
	# Maps' work spot for him (853 amended (3)): a "work" spot of trade "vendor" in his town is his stand
	# whatever his hour; another town's, or another trade's, never is.
	var key := str(town.get("key", ""))
	var stand := {"use": "work", "cell": store + Vector2i(3, 0), "face": store + Vector2i(3, 1), "pose": "stand", "town": key, "trade": Main.VENDOR_TRADE, "pair": ""}
	var laid := {"buildings": [], "spots": [stand,
		{"use": "work", "cell": store + Vector2i(-3, 0), "face": store + Vector2i(-3, 1), "pose": "stand", "town": key + "_other", "trade": Main.VENDOR_TRADE, "pair": ""},
		{"use": "work", "cell": store + Vector2i(0, 3), "face": store + Vector2i(0, 4), "pose": "stand", "town": key, "trade": "cook", "pair": ""}]}
	var his: Array = _main._visitors_wanted(laid, STORE, town).filter(func(w: Dictionary) -> bool: return str(w["key"]) == Offers.VENDOR + STORE)
	var given: Dictionary = his[0]["places"].get("spots", {}) if not his.is_empty() else {}
	_check(_main._vendor_stands(laid, town) == [stand] and ["work", "square", "well", "inn", "temple"].all(func(u: String) -> bool: return given.get(u, []) == [stand]),
		"maps' vendor spot is his stand at every hour, no other town's or trade's (%s)" % [given.keys()])
	var bare: Array = _main._visitors_wanted({"buildings": [], "spots": []}, STORE, town).filter(func(w: Dictionary) -> bool: return str(w["key"]) == Offers.VENDOR + STORE)
	_check(not bare.is_empty() and not bare[0]["places"].has("spots"), "no vendor spot: he strolls his place as before")
	_test_vendor_day(rolf, stand, his[0]["places"] if not his.is_empty() else {})
	if stall_was == null:
		rule.erase("stall")
	else:
		rule["stall"] = stall_was
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	_put(player, _main._nearest_free(rolf.tile + Vector2i(1, 0)))
	_main._resident_fight_at.clear()
	_main._greet_at.clear()
	_main._greeted(player, rolf)
	_check(spoken.size() == 1, "a greeting (%s)" % [spoken])
	_check(_main._resident_addressed(player, "hello there", null) != rolf, "typed words never reach him")
	var offers := Offers.of(rolf.worker_id, pid)
	var ware_price := {}  # A ware's own price, else the rule's (805: the fishing rod, 3); 856: his first rod 0.
	for line: Dictionary in rule.get("wares", []):
		ware_price[str(line["item"])] = World.economy.vendor_cost(pid, str(line["item"]))
	_check(offers.size() == (rule.get("wares", []) as Array).size() and offers.all(func(o: Dictionary) -> bool: return int(o["cost"]) == int(ware_price.get(str(o["what"].get("item", "")), -1)) and str(o["kind"]) == Offers.VENDOR_WARES),
		"every ware at its price (%s)" % [offers.map(func(o: Dictionary) -> String: return str(o["title"]))])
	var first: Array = offers.filter(func(o: Dictionary) -> bool: return str(o["what"].get("item", "")) == str(rule.get("first_free", "")))
	_check(rule.get("first_free", "") == "" or first.size() == 1 and int(first[0]["cost"]) == 0 and str(first[0]["title"]) == "A fishing rod, free"
		and str(first[0]["words"]) == "First one's on me.", "856: his first rod offered free, in voice's words (%s)" % [first])
	var sword := offers.filter(func(o: Dictionary) -> bool: return str(o["what"].get("item", "")) == "sword")
	World.economy.add_gold(pid, -World.economy.gold(pid), "the test")
	spoken.clear()
	if not sword.is_empty():
		_main._accept_offer(player, str(sword[0]["id"]), 0)
	_check(not player.slots.has("sword") and spoken.size() == 1 and spoken[0].contains("gold"), "no gold: nothing given, he says the price (%s)" % [spoken])
	World.economy.add_gold(pid, 5, "the test")
	for slot in player.slots.size():
		if not player.slots[slot].is_empty() and not World.soulbound(World.slot_uid(player, slot)):
			World.items.place(World._take_out(player, slot), "the test")  # Room in the hands for what he sells.
	spoken.clear()
	if not sword.is_empty():
		_main._accept_offer(player, str(sword[0]["id"]), 0)
	var at := player.slots.find("sword")
	_check(World.economy.gold(pid) == 5 - int(rule.get("price", 1)) and at >= 0 and World.is_starter(World.slot_uid(player, at)),
		"bought: the price paid, the sword in hand, marked starter (gold %d, slots %s)" % [World.economy.gold(pid), player.slots])
	_check(spoken.size() == 1, "he says so (%s)" % [spoken])
	# 852: a full pack refuses before any gold moves (Jeff's store window; playtest: gold taken, the ware at your feet, no word).
	for slot: int in [Items.RIGHT_HAND, Items.LEFT_HAND] + Array(World.pack_slots(player)):
		if player.slots[slot].is_empty():
			World.put_item(player, player, slot, World.items.mint("hammer", "built"))
	World.economy.add_gold(pid, 5, "the test")
	var gold_full := World.economy.gold(pid)
	var book_full: int = World.items.size()
	spoken.clear()
	if not sword.is_empty():
		_main._accept_offer(player, str(sword[0]["id"]), 0)
	_check(World.economy.gold(pid) == gold_full and World.items.size() == book_full and spoken == [Main.FULL_PACK_LINE],
		"a full pack: his line, the gold unchanged, nothing minted (%s, gold %d, items %d to %d)" % [spoken, World.economy.gold(pid), book_full, World.items.size()])
	for slot: int in [Items.RIGHT_HAND, Items.LEFT_HAND] + Array(World.pack_slots(player)):
		if player.slots[slot] == "hammer":
			World.items.place(World._take_out(player, slot), "the test")  # Room again for what follows.
	_test_vendor_buttons(player, rolf, rule)
	_test_keeper(player, rolf)
	_test_keeper_buttons(player, rolf)
	_test_keeper_locker_reach(player, rolf)
	_test_keeper_counter_sight(player, rolf)
	Net.message_received.disconnect(heard)
	rule["towns"] = towns_was
	_sync()
	_check(_body(Offers.VENDOR + STORE) == null, "not among the rule's towns: no body")


## Rolf's buttons (807 amended (3)), the client's whole path: greeted, his
## store window shows Open locker and, while his "offers" say a kit is owed,
## Take practice kit; Open locker brings the player's locker out beside him;
## Take practice kit hands it and the button goes with the offers sent again.
## A pedlar's or a maker's window has neither.
func _test_keeper_buttons(player: Player, rolf: Resident) -> void:
	print("
== Rolf's Open locker and Take practice kit buttons (807 amended (3)) ==")
	var panel: BarterPanel = _main.barter_panel
	var record: PlayerRecord = _main._records.get(player.player_id)
	if panel == null or record == null:
		_check(false, "(the store window and a record)")
		return
	record.kit_given = false
	if rolf.doing == Resident.Doing.HIDE:
		rolf.doing = Resident.Doing.WORK
	_put(player, _main._nearest_free(rolf.tile + Vector2i(1, 0)))
	panel.close()
	_main._greet_at.clear()
	_main._resident_fight_at.clear()
	_main._greeted(player, rolf)
	_check(panel.is_open() and panel.with == rolf and panel.keeper_buttons() == [true],
		"greeted: Open locker, and no practice kit (807 amended (5)) (%s)" % [panel.keeper_buttons()])
	panel._locker_button.pressed.emit()
	var locker := World.locker_of(player.player_id)
	_check(locker != null and World.distance(locker.tile, rolf.tile) <= 1, "Open locker: the locker beside him (%s)" % [locker.tile if locker != null else null])
	var pedlar_wares: Array = [{"id": "visitor:x|wares|knife", "kind": Offers.WARES, "accept": Offers.WARES, "what": {"item": "knife"}}]
	panel.set_keeper(pedlar_wares)
	_check(panel.keeper_buttons() == [false], "a pedlar's wares: no locker button")
	panel.close()
	_check(panel.keeper_buttons() == [false], "closed: no locker button")
	if locker != null and is_instance_valid(locker):
		World.despawn(locker)
	record.kit_given = false


## 807 amended (6): the locker a keeper opens stands where the player can reach it, from every side of the stall
## (playtest, v0.1.210: it stood on the player's own cell beside him, and the client shut it the frame it opened).
## The check is the client's own: World.reaches(player, locker), what _update_pack asks each frame.
func _test_keeper_locker_reach(player: Player, rolf: Resident) -> void:
	print("
== a keeper's locker stands where the player can reach it, from every side (807 amended (6)) ==")
	var record: PlayerRecord = _main._records.get(player.player_id)
	if record == null:
		_check(false, "(a record for the player)")
		return
	if rolf.doing == Resident.Doing.HIDE:
		rolf.doing = Resident.Doing.WORK
	var sides := 0
	var bad: Array[String] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var beside := rolf.tile + Vector2i(dx, dy)
			if not World.is_walkable(beside) or (World.get_entity_at(beside) != null and World.get_entity_at(beside) != player):
				continue
			_put(player, beside)
			var locker: Locker = _main.keeper_locker(player, rolf)
			sides += 1
			var ok: bool = locker != null and locker.tile != player.tile and World.reaches(player, locker) and World.distance(locker.tile, rolf.tile) <= 1
			print("  keeper locker: player at %s, keeper %s, locker %s, reaches %s" % [beside, rolf.tile, locker.tile if locker != null else null, World.reaches(player, locker) if locker != null else false])
			if not ok:
				bad.append("%s -> %s" % [beside, locker.tile if locker != null else null])
	_check(sides >= 2 and bad.is_empty(), "the locker is off the player's cell and within their reach from every free side (%d sides; bad: %s)" % [sides, bad])
	var kept: Locker = World.locker_of(player.player_id)
	_check(kept != null and is_instance_valid(kept), "(the last locker set down still stands, for the walk across it)")
	if kept != null and is_instance_valid(kept):
		_test_keeper_locker_passable(player, rolf, kept)  # The one set down: no spawn of its own (the ids after stay as they were).
		World.despawn(kept)


## 734 amended (13): the locker a keeper sets down, drawn as nothing, blocks nobody. It holds no cell (Locker._init's
## holds_cell false: World.spawn keeps it out of _occupancy, which alone, with the terrain, stops a step), so the player and
## another body (the keeper himself) each step onto its cell and off another side of it while it stands.
func _test_keeper_locker_passable(player: Player, rolf: Resident, locker: Locker) -> void:
	print("\n== a keeper's locker drawn as nothing blocks nobody: walked onto and across (734 amended (13)) ==")
	var start := player.tile
	var keeper_at := rolf.tile
	var cell := locker.tile
	_check(locker.spawned and not World._occupancy.has(cell) and World.get_entity_at(cell) == null and World.is_free(cell),
		"its cell %s: nobody in World's occupancy, free to step on" % cell)
	for body: GridEntity in [player, rolf]:
		# Its step state as it was, put back after (a step's clock, momentum and facing; the rows after read the keeper as he stood).
		var was := {"next": body.next_move_tick, "velocity": body.step_velocity, "until": body.step_until, "last": body.last_step_tick,
			"facing": body.facing, "gap": body.step_gap, "cell_tick": body._cell_step_tick, "protected": body.protected, "tile": body.tile}
		# Onto the cell from one side and off another: straight across first, else with a turn (the keeper stands on one line).
		var ways: Array[Array] = []
		for d_in: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			ways.append([d_in, d_in])
		for d_in: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			for d_out: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				if d_out != d_in and d_out != -d_in:
					ways.append([d_in, d_out])
		var crossed := false
		for way: Array in ways:
			var from: Vector2i = cell - (way[0] as Vector2i)
			var to: Vector2i = cell + (way[1] as Vector2i)
			if crossed or not World.is_walkable(from) or not World.is_walkable(to) or World.is_link_cell(from) or World.is_link_cell(to) \
					or World.get_entity_at(from) not in [null, body] or World.get_entity_at(to) not in [null, body] \
					or World._step_blocked(from, way[0], true) or World._step_blocked(cell, way[1], true):
				continue
			_put(body, from)
			body.next_move_tick = 0.0
			var onto := World.try_move(body, way[0]) and body.tile == cell
			body.next_move_tick = 0.0
			var across := onto and World.try_move(body, way[1]) and body.tile == to
			print("  %s: %s -> %s -> %s (onto %s, off %s; the locker still at %s: %s)" % [body.name, from, cell, to, onto, across, cell, locker.spawned and locker.tile == cell])
			_check(onto and across and locker.spawned and locker.tile == cell,
				"%s steps from %s onto the locker's cell %s and on off it to %s, the locker standing" % [body.name, from, cell, to])
			crossed = true
		_check(crossed, "(free cells either side of the locker's cell for %s)" % body.name)
		_put(body, was["tile"])
		body.next_move_tick = was["next"]
		body.step_velocity = was["velocity"]
		body.step_until = was["until"]
		body.last_step_tick = was["last"]
		body._world_set_facing(was["facing"])
		body.step_gap = was["gap"]
		body._cell_step_tick = was["cell_tick"]
		body.protected = was["protected"]
	_put(rolf, keeper_at)
	_put(player, start)


## 807 amended (8): a keeper serves across his own counter. A solid counter cell next to him, with the player in line beyond it, stops
## World's sight (the fault: his window shut from the front, the server refusing the locker in silence); keeper_sees sees to the counter
## by what it is (a COUNTERS piece), and a wall cell as near is no counter: refused, and he says so (voice's "away").
func _test_keeper_counter_sight(player: Player, rolf: Resident) -> void:
	print("
== a keeper is seen over his own counter, never through a wall (807 amended (8)) ==")
	var record: PlayerRecord = _main._records.get(player.player_id)
	if record == null:
		_check(false, "(a record for the player)")
		return
	if rolf.doing == Resident.Doing.HIDE:
		rolf.doing = Resident.Doing.WORK
	var counter := Main.NONE
	var far := Main.NONE
	var way := Vector2i.ZERO
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var near := rolf.tile + dir
		var beyond := rolf.tile + dir * 2
		if World.is_walkable(near) and World.is_walkable(beyond) and World.get_entity_at(near) == null and World.get_entity_at(beyond) == null:
			counter = near
			far = beyond
			way = dir
			break
	if counter == Main.NONE:
		print("  (no free line of two cells beside him here: skipped)")
		return
	World._solid[counter] = true
	_main._counter_cells[rolf.zone] = {counter: true}
	_put(player, far)
	_check(not World.has_line_of_sight(far, rolf.tile), "the counter cell stops World's sight to him (the fault's own precondition)")
	_check(_main.keeper_sees(far, rolf.tile, rolf.zone), "his counter is no bar: he is seen over it")
	var locker: Locker = _main.keeper_locker(player, rolf)
	_check(locker != null, "served across his counter: the locker comes out")
	# His ware offer accepted across the counter: _accept_offer gates on the distance alone, so the buy is served from the far
	# cell where World's sight to him is blocked (Jeff's "rolf locker doesn't work"; ui-design's joined check of both stands).
	var wares: Array = Offers.of(rolf.worker_id, player.player_id).filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.VENDOR_WARES and int(o["cost"]) > 0)
	if wares.is_empty():
		print("  (no priced ware of his here: the buy across his counter unchecked)")
	else:
		var ware := str((wares[0] as Dictionary)["what"].get("item", ""))
		var price := int((wares[0] as Dictionary)["cost"])
		for slot in player.slots.size():
			if not player.slots[slot].is_empty() and not World.soulbound(World.slot_uid(player, slot)):
				World.items.place(World._take_out(player, slot), "the test")  # Room in the hands for what he sells.
		World.economy.add_gold(player.player_id, 50, "the test")
		var gold_was: int = World.economy.gold(player.player_id)
		_check(not player.slots.has(ware), "(he holds no %s yet, so the ware in hand below is the buy's)" % ware)
		_main._accept_offer(player, str((wares[0] as Dictionary)["id"]), 0)
		_check(World.economy.gold(player.player_id) == gold_was - price and player.slots.has(ware),
			"his %s bought from across the counter: the price paid, the ware in hand (gold %d to %d, price %d)" % [ware, gold_was, World.economy.gold(player.player_id), price])
	# 807 amended (9): with his own side shut (nothing beside him within the player's hand), his chest goes down in front of the
	# counter beside the player, within his serving reach, never refused "no room".
	var shut: Array[Chest] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var around := rolf.tile + Vector2i(dx, dy)
			if (dx != 0 or dy != 0) and around != far and World.get_entity_at(around) == null and World.is_walkable(around):
				var block := _main._spawn({"script": "res://sim/chest.gd", "name": "ShutBeside%d_%d" % [dx + 1, dy + 1], "tile": around}) as Chest
				if block != null:
					shut.append(block)
	var chest_at: Vector2i = _main._locker_cell(player, rolf)
	var blocked_tiles: Array[Vector2i] = []
	for block: Chest in shut:
		blocked_tiles.append(block.tile)
	_check(chest_at != Main.NONE and chest_at != player.tile and World.distance(chest_at, player.tile) <= 1 and World.distance(chest_at, rolf.tile) <= World.COMPANION_REACH
			and not blocked_tiles.has(chest_at), "his side shut: the chest is set down beside the player in front of the counter (%s of %d shut)" % [chest_at, shut.size()])
	for block: Chest in shut:
		World.despawn(block)
	# 807 amended (9): a click from the street ends the walk in front of his counter, never round behind it beside him.
	var street := rolf.tile + way * 4
	if World.is_walkable(street) and World.get_entity_at(street) == null:
		var stand: Vector2i = _main._stand_to_talk(rolf, street)
		var along := (stand.x - rolf.tile.x) * way.x + (stand.y - rolf.tile.y) * way.y
		_check(stand != Main.NONE and _main.keeper_sees(stand, rolf.tile, rolf.zone) and along >= 2 and World.distance(stand, rolf.tile) <= Main.TALK_REACH,
			"from the street the walk ends in front of his counter, on the customers' side (%s, %d out)" % [stand, along])
		_main._counter_cells[rolf.zone] = {}
		_check(_main._stand_to_talk(rolf, street) == _main._beside(rolf.tile, street),
			"with no counter in the zone the walk is as it was: beside him (%s)" % _main._stand_to_talk(rolf, street))
		_main._counter_cells[rolf.zone] = {counter: true}
	else:
		print("  (no free cell four out in line: the street walk unchecked)")
	if locker != null and is_instance_valid(locker):
		World.despawn(locker)
	# The same cell is a wall, not his counter: refused, and he says why.
	_main._counter_cells[rolf.zone] = {}
	var heard: Array[String] = []
	var listen := func(kind: String, data: Dictionary) -> void:
		if kind == "speech" and str(data.get("entity", "")) == String(rolf.get_path()):
			heard.append(str(data.get("text", "")))
	Net.message_received.connect(listen)
	_check(not _main.keeper_sees(far, rolf.tile, rolf.zone), "a wall cell as near is no counter: he is not seen through it")
	_check(_main.keeper_locker(player, rolf) == null, "through a wall: no locker")
	var away: Array = Townsfolk.days().get("keeper", {}).get("away", [])
	var quiet: bool = _main._resident_quiet(rolf, player)
	_check(away.size() == 3 and (quiet or heard.size() == 1 and heard[0] in away), "and he says why, in voice's words (%s)" % [heard])
	Net.message_received.disconnect(listen)
	World._solid.erase(counter)
	_main._counter_cells.erase(rolf.zone)
	var kept: Locker = World.locker_of(player.player_id)
	if kept != null and is_instance_valid(kept):
		World.despawn(kept)


## Rolf, the keeper of all hours (807 amended (2)): his own greeting; a
## player's locker brought out beside him, not while he hides; no practice
## kit (807 amended (5): retired), starter gear handed back to him for
## nothing and ended, or dropped; the store's keeper asleep points to him,
## the temple's never.
func _test_keeper(player: Player, rolf: Resident) -> void:
	print("
== Rolf keeps the lockers, hands no kit and takes starter gear back (807 amended (2), (5)) ==")
	var record: PlayerRecord = _main._records.get(player.player_id)
	if record == null:
		_check(false, "(a record for the player)")
		return
	record.kit_given = false
	var heard: Array[Dictionary] = []
	var listen := func(kind: String, data: Dictionary) -> void:
		heard.append({"kind": kind, "data": data})
	Net.message_received.connect(listen)
	var said := func() -> Array:
		return heard.filter(func(m: Dictionary) -> bool: return m["kind"] == "speech").map(func(m: Dictionary) -> String: return str(m["data"].get("text", "")))
	var offered := func() -> Array:
		return heard.filter(func(m: Dictionary) -> bool: return m["kind"] == "offers" and str(m["data"].get("entity", "")) == String(rolf.get_path()))
	_put(player, _main._nearest_free(rolf.tile + Vector2i(1, 0)))
	_main._greet_at.clear()
	_main._resident_fight_at.clear()
	_main._greeted(player, rolf)
	_check(said.call() == ["Store's open. What do you need?"] and record.kit_given, "his own greeting the first time, and met noted (%s)" % [said.call()])
	var o: Array = offered.call()
	_check(not o.is_empty() and not o[-1]["data"].has("kit"), "his offers carry no kit (807 amended (5)) (%s)" % [o.map(func(m: Dictionary) -> Variant: return m["data"].get("kit"))])
	heard.clear()
	var locker: Locker = _main.keeper_locker(player, rolf)
	_check(locker != null and locker.opened >= 1 and locker.player_id == player.player_id and World.distance(locker.tile, rolf.tile) <= 1,
		"the locker brought out beside him (%s)" % [locker.tile if locker != null else null])
	_check(said.call() == ["Here's your locker, as you left it."], "and he says so (%s)" % [said.call()])
	rolf.doing = Resident.Doing.HIDE
	_check(_main.keeper_locker(player, rolf) == null, "hiding: no locker")
	rolf.doing = Resident.Doing.WORK
	for slot in player.slots.size():
		if not player.slots[slot].is_empty() and not World.soulbound(World.slot_uid(player, slot)):
			World.items.place(World._take_out(player, slot), "the test")
	heard.clear()
	var slots_before := Array(player.slots).duplicate()
	_main._on_command(player, "kit", {"keeper": str(rolf.get_path())})
	_check(Array(player.slots) == slots_before and said.call().is_empty(), "an old client's kit ask: nothing handed (%s)" % [said.call()])
	var starter := func() -> int:
		var minted := World.items.mint("dagger", "made", rolf.person, World.zone.name, player.tile)
		World.mark_starter(minted)
		var room := -1
		for slot in player.slots.size():
			if Items.is_pack(slot) and player.slots[slot].is_empty():
				room = slot
				break
		return minted if room >= 0 and World.put_item(player, player, room, minted) else 0
	var piece: int = starter.call()
	var rows: Array = _main.person_takes(player, rolf.worker_id).filter(func(r: Dictionary) -> bool: return int(r["uid"]) == piece)
	_check(piece != 0 and rows.size() == 1 and int(rows[0]["gold"]) == 0 and (rows[0]["for"] as Dictionary).is_empty(),
		"a starter piece in the pack: his Give row for it, a gift, no gold (%s)" % [rows])
	var gold_before := World.gold_of(player.player_id)
	heard.clear()
	var given: Array = _main.give(player, {"entity": str(rolf.get_path()), "uids": [piece]})
	var back: Array = Townsfolk.days().get("keeper", {}).get("back", [])
	_check(given == [piece] and World.slot_of_unit(player, piece) < 0 and World.gold_of(player.player_id) == gold_before
		and said.call().size() == 1 and str(said.call()[0]) in back,
		"handed back: gone from the pack, no gold, his own word (%s)" % [said.call()])
	_check(World.items.id_of(piece).is_empty(), "and ended, never his to sell on")
	var dropped: int = starter.call()
	var dslot := World.slot_of_unit(player, dropped)
	_check(dropped != 0 and World.try_drop(player, dslot) and World.slot_of_unit(player, dropped) < 0, "a starter piece can be dropped")
	heard.clear()
	_main._greet_at.clear()
	_main._greeted(player, rolf)
	_check(said.call() == ["Back again. What'll it be?"], "after: his greeting again (%s)" % [said.call()])
	var other: Resident = null
	for entity: GridEntity in World.townsfolk():
		if entity is Resident and not (entity as Resident).worker_id.begins_with(Offers.VENDOR) and (entity as Resident).town == rolf.town:
			other = entity
	if other != null:
		var trade_was := other.trade
		other.trade = "merchant"
		heard.clear()
		_main._asleep_told(player, other)
		var told: Array = heard.filter(func(m: Dictionary) -> bool: return m["kind"] == "party").map(func(m: Dictionary) -> String: return str(m["data"].get("text", "")))
		_check(told.size() == 1 and told[0].ends_with("at the store will see to you.") and rolf.person in told[0], "the store's keeper asleep: Rolf will see to you (%s)" % [told])
		other.trade = "priest"
		heard.clear()
		_main._asleep_told(player, other)
		told = heard.filter(func(m: Dictionary) -> bool: return m["kind"] == "party").map(func(m: Dictionary) -> String: return str(m["data"].get("text", "")))
		_check(told.size() == 1 and not rolf.person in told[0], "the temple's asleep: not pointed to him (%s)" % [told])
		other.trade = trade_was
	else:
		_check(false, "(another resident of the town for the asleep lines)")
	Net.message_received.disconnect(listen)
	record.kit_given = false
	if locker != null and is_instance_valid(locker):
		World.despawn(locker)


## The Rolf fix, ui's side (Jeff on v0.1.194: Rolf "advertises but doesn't
## have a trade button"): the client's whole path, never the server's accept
## called by hand. His greeting's "offers" message opens the store window
## (765; DealPanel's buttons before) with a square a ware; picked, the button
## reads "Buy (1 item)", dim with an empty purse; with gold its press is
## Main's "offer" command, and the sword comes into the hands, marked
## starter, the price taken. Esc closes it.
func _test_vendor_buttons(player: Player, rolf: Resident, rule: Dictionary) -> void:
	print("== Rolf's wares in the store window (765, ui's side): the greeting opens them, Buy buys, the sword in hand marked starter ==")
	var panel: BarterPanel = _main.barter_panel
	if panel == null:
		_check(false, "Main has the store window")
		return
	var pid := Net.player_id
	var price := int(rule.get("price", 1))
	var ware_price := {}  # A ware's own price, else the rule's (805: the fishing rod, 3); 856: his first rod free.
	for line: Dictionary in rule.get("wares", []):
		ware_price[str(line["item"])] = World.economy.vendor_cost(pid, str(line["item"])) if World.economy.rules.get("vendor") == rule \
				else int(line.get("price", price))
	for slot in player.slots.size():
		if not player.slots[slot].is_empty() and not World.soulbound(World.slot_uid(player, slot)):
			World.items.place(World._take_out(player, slot), "the test")  # Empty hands again.
	World.economy.add_gold(pid, -World.economy.gold(pid), "the test")
	_check(_main.gold == 0, "emptied on the server, the client's purse follows (%d)" % _main.gold)
	panel.close()
	_main._greet_at.clear()
	_main._greeted(player, rolf)  # A click on him: his greeting, then his "offers" to this peer.
	var count := (rule.get("wares", []) as Array).size()
	var boxes := panel.boxes_shown()
	_check(panel.is_open() and panel.with == rolf and panel.title_shown() == rolf.person and boxes.size() == count
			and boxes.all(func(b: String) -> bool: return b.begins_with("ware ") and b.ends_with("gold %d" % int(ware_price.get(b.get_slice("|", 2).get_slice(" ", 0), price)))),
		"greeted: the store window on him, his name, a square a ware with its price chip (%d of %d: %s)" % [boxes.size(), count, boxes.slice(0, 2)])
	var sword := ""
	for each: Dictionary in panel.wares:
		if BarterPanel.ware_item(each) == "sword":
			sword = str(each["id"])
	_check(not sword.is_empty() and panel.box_words("ware", sword) == Items.name_of("sword"), "the sword's square: its name on hover")
	if sword.is_empty():
		return
	panel._on_store_square("ware", sword)  # 852: one click, no gold: nothing is asked, the foot line says why in rust.
	_check(panel.foot_shown() == "You need %d more gold." % price and panel._store_view.foot_is_refused() and World.economy.gold(pid) == 0,
		"a click with no gold: the shortfall in the foot line, in rust, nothing bought (%s)" % panel.foot_shown())
	# Playtest on v0.1.195: gold from a quest, the dole or a chest never reached the client, so the buttons stayed grey.
	_main._give_gold(pid, 3, "a quest's reward (the test)")  # Economy.add_gold, as a quest's reward is paid.
	World.add_gold(pid, 2, "a coin purse")  # A chest's purse, World's way.
	_main._update_store()
	_check(_main.gold == 5 and _main.shop_panel.gold_shown() == "5 gold" and panel.purse == 5,
		"5 gold from a quest and a chest, on the server: the client's purse and the HUD's line say 5 (%d, %s), the window's %d" % [_main.gold, _main.shop_panel.gold_shown(), panel.purse])
	var floats: Array[String] = []
	var floated := func(kind: String, data: Dictionary) -> void:
		if kind == "reward":
			floats.append(str(data.get("words", "")))
	Net.message_received.connect(floated)
	panel._on_store_square("ware", sword)  # One click buys: Main._offer_deal, the "offer" command.
	Net.message_received.disconnect(floated)
	var at := player.slots.find("sword")
	_check(World.economy.gold(pid) == 5 - price and _main.gold == 5 - price and at >= 0 and World.is_starter(World.slot_uid(player, at)),
		"Buy bought it: the price paid, the sword in hand, marked starter (gold %d, slots %s)" % [World.economy.gold(pid), player.slots])
	_check(floats.has("Bought a sword for %d gold" % price), "and the client is told it: a float of what was bought and for what (856 amended (1), M3; %s)" % [floats])
	_check(panel.is_open() and panel.with == rolf and panel.wares.size() >= count and panel.wares_pick.is_empty(),
		"his offers sent again: the window stays open on him, nothing picked")
	_main._update_store()
	_check(panel.is_open(), "watched beside him: it stays open")
	_main.escape()
	_check(not panel.is_open() and panel.wares.is_empty(), "Esc: closed")


func _test_hut_ruin() -> void:
	print("
== a healer's hut fallen to ruin: no return there, no care, those in its care told; an empty hut kept again after vacant_days (733, npc's side) ==")
	var hut: String = _main._healers_hut_of(STORE)
	var player := _player()
	if hut.is_empty() or player == null or World.towns == null or not World.towns.has_method("hut"):
		_check(true, "(no test hut, player or Towns.hut: skipped)")
		return
	var pid := Net.player_id
	var oren_id := "medicine_man:" + hut
	if World.production.workshop(hut).is_empty():
		World.production.add_workshop(hut, "medicine_man", hut)
	World.production.assign(hut, oren_id)
	World.production.set_away(oren_id, false)
	var record: PlayerRecord = _main._records.get(pid)
	var care_was: Dictionary = record.care.duplicate(true)
	record.care[hut] = "quest"
	var cell: Vector2i = World.holdings.place(hut).get("cell", Vector2i.ZERO)
	var huts_was: Dictionary = World.towns._huts.duplicate(true)
	World.towns._huts[hut] = {"state": Towns.STANDING, "level": 1, "job": 0}
	var care_offers := func() -> int:
		return Offers.of(oren_id, "p-not-in-care").filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.CARE or str(o["id"]).contains(Offers.CARE_HERBS)).size()
	var standing_care: int = care_offers.call()
	_check(str(_main._return_place(cell, pid).get("place", "")) == hut, "standing, in its care: they wake at the hut")
	World.towns._huts[hut]["state"] = Towns.DISREPAIR
	_check(str(_main._return_place(cell, pid).get("place", "")) == hut, "in disrepair: still the hut")
	var told: Array[String] = []
	var views := {}
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			told.append(str(data.get("text", "")))
		if kind == "huts":
			views.merge(data.get("states", {}), true)  # 733, buildings' side: every view told.
	Net.message_received.connect(heard)
	World.towns._huts[hut]["state"] = Towns.RUIN
	World.towns._huts[hut]["level"] = 0
	_main._on_hut_changed(hut)
	# 733 amended (1): Oren keeps it, so the ruin still gives care and brings them back, and nothing is said.
	_check(told.is_empty() and str(_main._return_place(cell, pid).get("place", "")) == hut and care_offers.call() == standing_care and standing_care > 0,
		"a ruin its keeper keeps: nothing said, they still wake at the hut, his care still offered (%s; %d offers)" % [told, care_offers.call()])
	_check(views.get(hut, {}) == {"state": Towns.RUIN, "level": 0} and _main.hut_states.get(hut, {}).get("state") == Towns.RUIN,
		"every view told the hut a ruin by its place id, the \"huts\" message (%s)" % [views])
	# Nobody keeping it (Oren away): as before 733 amended (1).
	World.production.set_away(oren_id, true)
	_main._on_hut_changed(hut)
	Net.message_received.disconnect(heard)
	_check(told.size() == 1 and told[0].begins_with("Oren's hut has fallen in") and not told[0].contains(hut), "nobody keeping it: those in its care told where they will wake (%s)" % [told])
	var elsewhere := str(_main._return_place(cell, pid).get("place", ""))
	_check(elsewhere != hut, "a ruin nobody keeps: they wake elsewhere (%s; the test town has no temple)" % elsewhere)
	_check(record.care.has(hut), "their care kept for the hut mended")
	_check(care_offers.call() == 0 and standing_care > 0, "no care offered at a ruin nobody keeps, to one not yet in it (%d while it stood)" % standing_care)
	World.production.set_away(oren_id, false)
	World.production.remove_worker(oren_id)
	var day := World.towns.now() / maxi(DayNight.day_steps, 1)
	World.towns._huts[hut]["empty_since"] = day - 5
	_main._seat_healers()
	_check(str(World.production.workshop(hut).get("worker", "")).is_empty(), "empty 5 days: nobody comes yet")
	World.towns._huts[hut]["empty_since"] = day - int(World.production.rules.get("healers", {}).get("vacant_days", 21))
	_main._seat_healers()
	var keeper := str(World.production.workshop(hut).get("worker", ""))
	_check(keeper == oren_id and not World.production.worker(keeper).is_empty(), "empty vacant_days: a new keeper (%s)" % World.production.worker(keeper).get("name", ""))
	World.towns._huts = huts_was
	record.care = care_was
	_main.hut_states.erase(hut)
	if _main._client3d != null:
		_main._client3d.hut_states.erase(hut)


func _test_relic() -> void:
	print("
== a knight's remains given to the priest: laid on the altar, the amulet charged, thanked by name (714, npc's side) ==")
	_main.altar_turn_in = false  # Aldous's own path first (714); the knight's altar's below (on since 896's switch-on).
	var player := _player()
	_check(player != null, "(a player in the town)")
	if player == null:
		return
	var pid := Net.player_id
	var priest := "priest:" + STORE
	if World.production.worker(priest).is_empty():
		World.production.add_worker(priest, "Aldous", ["priest"], STORE, "appointed")
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	var spot := Rect2i(store - Vector2i(2, 2), Vector2i(5, 5))
	var aldous := _body(priest)
	if aldous == null:  # Not among the town's residents here: a body of his own for the test, gone at the next sync.
		aldous = _main._spawn_resident({"key": priest, "town": STORE, "trade": "priest", "name": "Aldous", "player": "", "type": "",
			"places": {"work": spot, "home": spot, "square": spot}})
	_check(aldous != null, "(Aldous has a body)")
	if aldous == null:
		return
	_put(player, _main._nearest_free(aldous.tile + Vector2i(1, 0)))
	var mint := func() -> int:
		var uid := World.mint_relic("Sir Ewald", 1, player)
		var slot := World.room_for(player, uid)
		if slot >= 0:
			World.put_item(player, player, slot, uid)
		return uid
	var uid: int = mint.call()
	_check(player.slot_items.has(uid), "(the relic in the player's slots)")
	var offers := Offers.of(priest, pid).filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.RELIC)
	_check(offers.size() == 1 and str(offers[0]["title"]).ends_with("the remains of Sir Ewald"), "the priest offers to take it (%s)" % [offers])
	# A row naming a resident takes their own pronoun (playtest: "Give her the remains" from Aldous; lore's table).
	_check(offers.size() == 1 and str(offers[0]["title"]) == "Give him the remains of Sir Ewald", "his own pronoun: %s" % [offers[0]["title"] if not offers.is_empty() else ""])
	_check(offers.size() == 1 and str(offers[0].get("line", "")) == Offers.RELIC_LINE and Offers.RELIC_LINE.length() <= Offers.LINE_MOST,
		"Aldous's aside under it (536 amended, voice's words): %s" % [offers[0].get("line", "") if not offers.is_empty() else ""])
	var kept := {"traits": {"name": "Aldous", "pronoun": "she"}, "look": {"beard": "full"}, "card": "She keeps the temple.", "card_by": "model"}
	_check(ResidentCard.mend_pronoun(kept) and kept["traits"]["pronoun"] == "he" and kept["card"] == "" and not ResidentCard.mend_pronoun(kept),
		"a card kept from before mended to his name's, its paragraph to be written again, once (%s)" % [kept])
	# Through a load (the coordinator's conditions): the card mended once, its other parts kept; a second load
	# mends nothing; a name left to roll kept exactly as saved.
	var saved: Dictionary = {"workers": {priest: {"name": "Aldous", "trades": ["priest"], "town": STORE, "origin": "appointed",
		"card": {"traits": {"name": "Aldous", "pronoun": "she", "food": "apples"}, "look": {"beard": "none", "age": "old"}, "facts": ["f"], "card": "She keeps it.", "card_by": "model"}},
		"rook:" + STORE: {"name": "Rook", "trades": ["fisherman"], "town": STORE, "origin": "settled",
		"card": {"traits": {"name": "Rook", "pronoun": "she"}, "look": {"beard": "none"}, "card": "She fishes.", "card_by": "model"}}}}
	var first := Production.new(saved, null, null, Callable(), World.production.rules)
	var mended_card: Dictionary = first.worker(priest).get("card", {})
	var again := Production.new(first.to_dict(), null, null, Callable(), World.production.rules)
	_check(str(mended_card.get("traits", {}).get("pronoun", "")) == "he" and mended_card["traits"]["food"] == "apples" and mended_card["look"]["age"] == "old"
		and mended_card["facts"] == ["f"] and str(mended_card["card"]) == "" and again.worker(priest).get("card", {}) == mended_card
		and first.worker("rook:" + STORE).get("card", {}) == saved["workers"]["rook:" + STORE]["card"],
		"a load mends Aldous's card once, the rest of it kept; a second load mends nothing; Rook's (left to roll) as saved (%s)" % [mended_card])
	var maud := {"traits": {"name": "Maud", "pronoun": "he"}, "look": {"beard": "full"}}
	_check(ResidentCard.mend_pronoun(maud) and maud["traits"]["pronoun"] == "she" and maud["look"]["beard"] == "none", "a she loses the beard (%s)" % [maud])
	var wrong: Array[String] = []
	var table: Dictionary = ResidentCard.tables().get("pronoun_of", {})
	for who: String in table:
		if not who.begins_with("_") and str(ResidentCard.roll("pronoun:" + who, who, "farmer")["traits"]["pronoun"]) != str(table[who]):
			wrong.append(who)
	var lists: Array[String] = []
	var pending: Array = [World.economy.rules if World.economy != null else {}]
	while not pending.is_empty():
		var value: Variant = pending.pop_back()
		if value is Dictionary:
			for key: Variant in value:
				if str(key) == "names" and value[key] is Array:
					for each: Variant in value[key]:
						lists.append(str(each))
				elif value[key] is Dictionary or value[key] is Array:
					pending.append(value[key])
		elif value is Array:
			pending.append_array(value)
	var rolls := ["Alder", "Rowan", "Ash", "Wynn", "Bryn", "Pike", "Rook", "Ren"]
	var unlisted := lists.filter(func(who: String) -> bool: return not table.has(who) and who not in rolls)
	_check(wrong.is_empty() and not lists.is_empty() and unlisted.is_empty(), "every name rolls its own pronoun, every names list's name in lore's table or left to roll (wrong %s, not in it %s)" % [wrong, unlisted])
	var other := World.production.worker_ids(STORE).filter(func(id: String) -> bool: return "priest" not in World.production.worker(id).get("trades", []))
	_check(other.is_empty() or Offers.of(str(other[0]), pid).all(func(o: Dictionary) -> bool: return str(o["kind"]) != Offers.RELIC), "nobody else does")
	var score := Standing.score(Townsfolk.card_of(World.production, priest), pid)
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	var record: PlayerRecord = _main._records.get(pid)
	var barrow_was: Dictionary = record.barrow.duplicate(true) if record != null else {}
	var deals := Economy.deals(_main._field_rules())
	var give := func() -> void:
		_main._on_command(player, "transfer", {"from": str(player.get_path()), "from_slot": player.slot_items.find(uid), "to": str(aldous.get_path()), "to_slot": 0})
	if record != null:
		record.barrow = {}  # Never blessed (or a quest reset): no room on any amulet.
	give.call()
	_check(player.slot_items.has(uid) and spoken.size() == 1 and spoken[0].contains("no blessing") and spoken[0].contains("Sir Ewald"),
		"unblessed: he gives it back and says why, nothing used up (%s)" % [spoken])
	if record != null and not deals.is_empty():
		record.barrow = {"best": str(deals[0].get("name", "")), "containers": []}  # Blessed once: room on the amulet.
	spoken.clear()
	give.call()
	_check(not player.slot_items.has(uid) and not aldous.slot_items.has(uid), "put in his hands: taken, past the soulbound rule, held by nobody")
	var held := World.totem_charges(World.totem_of(pid))
	_check(spoken.size() == 1 and spoken[0].contains("Sir Ewald") and held > 0 and spoken[0].contains("it holds %d now" % held),
		"he thanks them by the knight's name and says the charge (%s)" % [spoken])
	_check(Standing.score(Townsfolk.card_of(World.production, priest), pid) == score + Standing.setting("relic"), "his regard rises by \"relic\"")
	var facts: Array = Townsfolk.card_of(World.production, priest).get("facts", []).map(func(f: Dictionary) -> String: return str(f["text"]))
	_check(facts.any(func(f: String) -> bool: return f.contains("Sir Ewald") and not f.contains(pid)), "his card keeps it, the player by name, never the id")
	_check(Offers.of(priest, pid).all(func(o: Dictionary) -> bool: return str(o["kind"]) != Offers.RELIC), "no offer left once it is given")
	uid = mint.call()
	offers = Offers.of(priest, pid).filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.RELIC)
	spoken.clear()
	if not offers.is_empty():
		_main._accept_offer(player, str(offers[0]["id"]), 0)
	_check(not player.slot_items.has(uid) and spoken.size() == 1 and World.totem_charges(World.totem_of(pid)) > held,
		"the panel's offer does the same (%s)" % [spoken])
	if record != null:
		World.totem_add(World.totem_of(pid), 1000, Economy.barrow_capacity(record.barrow, _main._field_rules()))  # Full.
	uid = mint.call()
	spoken.clear()
	_check(not _main._relic_returned(player, aldous, uid) and player.slot_items.has(uid) and spoken.size() == 1 and spoken[0].contains("holds all"),
		"a full amulet: given back, kept for later (%s)" % [spoken])
	World.consume(player, uid, "the test")
	# 714 amended (3): remains won unpaid carry no tier, laid always (here never blessed), no charge.
	var charges_before := World.totem_charges(World.totem_of(pid))
	if record != null:
		record.barrow = {}
	var unpaid := World.mint_relic("Sir Ewald", _main.RELIC_UNPAID, player)
	var unpaid_slot := World.room_for(player, unpaid)
	if unpaid_slot >= 0:
		World.put_item(player, player, unpaid_slot, unpaid)
	score = Standing.score(Townsfolk.card_of(World.production, priest), pid)
	spoken.clear()
	_check(_main._relic_returned(player, aldous, unpaid) and not player.slot_items.has(unpaid) and World.totem_charges(World.totem_of(pid)) == charges_before
		and spoken.size() == 1 and spoken[0].contains("Sir Ewald is home at last") and spoken[0].contains(_main.RELIC_UNBLESSED) and not spoken[0].contains("it holds")
		and Standing.score(Townsfolk.card_of(World.production, priest), pid) == score + Standing.setting("relic"),
		"remains won unpaid (714 amended (3)): laid though never blessed, no charge, his thanks and the unblessed sentence, his regard rises (%s)" % [spoken])
	if record != null and not deals.is_empty():
		record.barrow = {"best": str(deals[0].get("name", "")), "containers": []}
		World.totem_add(World.totem_of(pid), 1000, Economy.barrow_capacity(record.barrow, _main._field_rules()))  # Blessed, and full.
	charges_before = World.totem_charges(World.totem_of(pid))
	unpaid = World.mint_relic("Sir Ewald", _main.RELIC_UNPAID, player)
	unpaid_slot = World.room_for(player, unpaid)
	if unpaid_slot >= 0:
		World.put_item(player, player, unpaid_slot, unpaid)
	score = Standing.score(Townsfolk.card_of(World.production, priest), pid)
	spoken.clear()
	_check(_main._relic_returned(player, aldous, unpaid) and not player.slot_items.has(unpaid) and World.totem_charges(World.totem_of(pid)) == charges_before
		and spoken.size() == 1 and spoken[0].contains(_main.RELIC_UNBLESSED) and Standing.score(Townsfolk.card_of(World.production, priest), pid) == mini(score + Standing.setting("relic"), Standing.setting("most")),
		"and with a full amulet: laid, not given back, charges unchanged, the unblessed sentence, regard given up to its most (%s)" % [spoken])
	if record != null:
		record.barrow = barrow_was
	uid = mint.call()
	var smith: Resident = null
	for body: GridEntity in World.townsfolk():
		if body is Resident and body != aldous and "priest" not in World.production.worker((body as Resident).worker_id).get("trades", []):
			smith = body
	_check(smith != null and not _main._relic_returned(player, smith, uid) and player.slot_items.has(uid), "given to one who is no priest: nothing taken")
	World.consume(player, uid, "the test")
	# 896 amended (1) (Jeff: the knight's thanks charges it at his altar): with the altar on, he offers
	# no row for them, and remains put in his hands are given back, kept, with voice's line.
	_main.altar_turn_in = true
	uid = mint.call()
	spoken.clear()
	var rows := Offers.of(priest, pid).filter(func(o: Dictionary) -> bool: return str(o["kind"]) == Offers.RELIC)
	var charged := World.totem_charges(World.totem_of(pid))
	_check(rows.is_empty() and not _main._relic_returned(player, aldous, uid) and player.slot_items.has(uid) and World.totem_charges(World.totem_of(pid)) == charged
		and spoken.size() == 1 and spoken[0].contains(_main.ALDOUS_BACK),
		"the knight's altar on: no row for them, given back kept, sent to the altar (%s)" % [spoken])
	_check(Resident.relic_line("Sir Ewald").contains("on the bier in the crypt's First Hall") and not Resident.relic_line("Sir Ewald").contains("you lay them on the altar"),
		"and what he knows of the remains says where they go now")
	World.consume(player, uid, "the test")
	Net.message_received.disconnect(heard)
	var voice := Resident.new()
	voice.trade = "priest"
	voice.town = STORE
	_check(Resident.relic_line(_main.barrow_knight()) in voice.world_facts(), "the priest knows what a knight's remains are for")
	voice.trade = "smith"
	_check(voice.world_facts().all(func(f: String) -> bool: return not f.contains("Encolpion")), "a smith does not")
	voice.free()


## The camp trader buys raws through Sell (799 amended (2), npc's side): a
## hide sold at camp_offer and gone from the pack, his purse the less; a
## thing he doesn't buy refused, nothing moved; past his purse refused;
## held captive no barter. [param body] the open camp [param camp]'s trader,
## [param held_spec] the captive's.
func _test_camp_sell(player: Player, body: Resident, held_spec: Dictionary, camp: String) -> void:
	print("\n== the camp trader buys your raws through Sell (799 amended (2), npc's side) ==")
	if body == null or World.economy == null or not World.economy.has_method("camp_buy"):
		_check(false, "(an open camp's trader and economy's camp_buy)")
		return
	var give := func(id: String) -> int:
		var minted := World.items.mint(id, "made", "a test", World.zone.name, player.tile)
		var slot := World.room_for(player, minted)
		return minted if slot >= 0 and World.put_item(player, player, slot, minted) else 0
	var each := int(World.economy.camp_offer("hide"))
	var buys: Dictionary = _main._camp_buys(camp, ["hide", "bandaging_kit"])
	_check(buys.has("hide") and int(buys["hide"]["gold"]) == each and each > 0 and not buys.has("bandaging_kit"),
		"his Sell squares: the raws he buys at camp_offer (%s)" % [buys])
	var hide: int = give.call("hide")
	var room_before := int(_main._camp_room(camp, "hide"))
	var gold_before := World.gold_of(player.player_id)
	var why: String = _main._camp_bought(player, body, [hide])
	_check(why.is_empty() and World.gold_of(player.player_id) == gold_before + each and World.slot_of_unit(player, hide) < 0,
		"a hide sold: %d gold paid, the hide gone with him (%s)" % [each, why])
	if World.economy.has_method("camp_room"):
		_check(int(_main._camp_room(camp, "hide")) == room_before - 1, "one hide fewer he takes today (826)")
		var pelt_each := int(World.economy.camp_offer("hill_cat_pelt"))
		var pelt: int = give.call("hill_cat_pelt")
		var room_pelt := int(_main._camp_room(camp, "hill_cat_pelt"))
		var gold_pelt := World.gold_of(player.player_id)
		why = _main._camp_bought(player, body, [pelt])
		_check(pelt_each == 17 and why.is_empty() and World.gold_of(player.player_id) == gold_pelt + pelt_each
			and int(_main._camp_room(camp, "hill_cat_pelt")) == room_pelt - 1 and World.slot_of_unit(player, pelt) < 0,
			"a hill cat's pelt sold: %d gold, in full (%s)" % [pelt_each, why])
	var kit: int = give.call("bandaging_kit")
	var gold_kit := World.gold_of(player.player_id)
	why = _main._camp_bought(player, body, [kit])
	_check(not why.is_empty() and World.slot_of_unit(player, kit) >= 0 and World.gold_of(player.player_id) == gold_kit,
		"a thing he doesn't buy: refused, nothing moved (%s)" % why)
	if kit != 0:
		World.consume(player, kit, "test")
	if World.economy.has_method("camp_room"):
		var many: Array = []
		for i in int(_main._camp_room(camp, "hide")) + 1:
			var more: int = give.call("hide")
			if more != 0:
				many.append(more)
		var gold_many := World.gold_of(player.player_id)
		why = _main._camp_bought(player, body, many)
		_check(not many.is_empty() and not why.is_empty() and World.gold_of(player.player_id) == gold_many and World.slot_of_unit(player, int(many[0])) >= 0,
			"past what he takes today: \"enough\", nothing moved (%s)" % why)
		for uid: Variant in many:
			World.consume(player, int(uid), "test")
	var held := _main._spawn_resident(held_spec) as Resident
	_check(held != null and _main._camp_bought(player, held, [1]) == "nobody to trade with here",
		"held captive: he buys nothing")
	if held != null:
		World.despawn(held)


## The forest camps' traders (799, npc's side): in the test town, an open
## camp "tc" (its trader by the fire by day, his bedroll his bed, the camp
## his ground; behind his cart while a fight is near), a captive's camp "tk"
## held by bandits (its trader tied at the captive place, no wares; cleared,
## the players in the area its freers, at the fire again), and a toll camp
## "tt" held by bandits with no captive place (the toll on).
func _test_camp_traders() -> void:
	print("\n== the forest camps' traders: by the fire, held captive, freed, behind the cart (799, npc's side) ==")
	var player := _player()
	_check(player != null, "(a player in the town)")
	if player == null:
		return
	var raw: Dictionary = _main._world_map.areas[TOWN]["places"]
	var added := {
		"tc": {"key": "tc", "cell": Vector2i(20, 12), "name": "a traders' camp", "kind": "camp", "radius": 2, "worth": 0, "holder": "nobody", "mix": "trader"},
		"tc_trader": {"key": "tc_trader", "cell": Vector2i(20, 13), "name": "a trader", "kind": "trader", "radius": 2, "worth": 0, "holder": "nobody",
			"rect": Rect2i(18, 11, 5, 5), "bed": Vector2i(21, 13), "facing": Vector2i(0, -1)},
		"tk": {"key": "tk", "cell": Vector2i(25, 5), "name": "a bandit camp", "kind": "camp", "radius": 2, "worth": 0, "holder": "bandits", "mix": "mixed"},
		"tk_trader": {"key": "tk_trader", "cell": Vector2i(25, 6), "name": "a trader", "kind": "trader", "radius": 2, "worth": 0, "holder": "nobody",
			"rect": Rect2i(23, 4, 5, 5), "bed": Vector2i(24, 6)},
		"tk_captive": {"key": "tk_captive", "cell": Vector2i(25, 10), "name": "a captive", "kind": "captive", "radius": 1, "worth": 0, "holder": "nobody"},
		"tt": {"key": "tt", "cell": Vector2i(25, 15), "name": "a bandit camp", "kind": "camp", "radius": 2, "worth": 0, "holder": "bandits", "mix": "bandit"},
		"tt_trader": {"key": "tt_trader", "cell": Vector2i(25, 16), "name": "a trader", "kind": "trader", "radius": 2, "worth": 0, "holder": "nobody",
			"rect": Rect2i(23, 14, 5, 5)}}
	for key: String in added:
		raw[key] = added[key]
		var id := "%s/%s" % [TOWN, key]  # As the herder's test: no rebind, which drops places tests made.
		World.holdings._places[id] = {"id": id, "area": TOWN, "key": key, "cell": added[key]["cell"], "name": added[key]["name"],
			"kind": added[key]["kind"], "radius": added[key]["radius"], "worth": 0, "start": added[key]["holder"]}
		World.holdings._holder[id] = added[key]["holder"]
		World.holdings._strength[id] = 1
		World.holdings._since[id] = World.holdings.now()
	var tc := TOWN + "/tc"
	var tk := TOWN + "/tk"
	var tt := TOWN + "/tt"
	_check(_main._camp_of(tc + "_trader") == tc and _main._camp_of(TOWN + "/store").is_empty(), "a trader place's camp is its key less _trader")
	_check(not _main._camp_toll(tc) and not _main._camp_captive(tc), "an open camp: no toll, no captive")
	_check(_main._camp_captive(tk) and not _main._camp_toll(tk), "a captive's camp held: its trader held, no toll")
	_check(_main._camp_toll(tt) and not _main._camp_captive(tt), "a camp held with no captive place: the toll")
	var area: Dictionary = _main._world_map.areas[TOWN]
	# 799 amended (3): the camp's decor bedroll on his bed cell, its step west, so its head end east.
	var rolls_was: Variant = _main._camp_bedrolls.get(World.zone.name)
	_main._camp_bedrolls[World.zone.name] = {Vector2i(21, 13): Vector2i(-1, 0)}
	var wanted := {}
	for each: Dictionary in _main._camp_traders_wanted(area):
		wanted[each["key"]] = each
	var open_key := Offers.CAMP_TRADER + tc + "_trader"
	var held_key := Offers.CAMP_TRADER + tk + "_trader"
	_check(wanted.size() == 3 and wanted.has(open_key) and wanted.has(held_key), "a body wanted at each trader place (%s)" % [wanted.keys()])
	if not wanted.has(open_key) or not wanted.has(held_key):
		return
	var open: Dictionary = wanted[open_key]["places"]
	_check(open["work"] == Rect2i(20, 13, 1, 1) and open["home"] == Rect2i(18, 11, 5, 5) and open["bed"] == Rect2i(18, 11, 5, 5)
		and open["bed_at"] == {"cell": Vector2i(21, 13), "head": Vector2i(1, 0)},
		"open: by the fire by day, his bedroll his bed (its cell, its head end against the decor's step), the camp his ground (%s)" % [open])
	var tk_bed: Variant = (wanted[held_key]["places"] as Dictionary).get("bed")
	_check(tk_bed is Rect2i and (tk_bed as Rect2i).size == Vector2i.ZERO, "held: no bed, he stays up at his place (%s)" % [tk_bed])
	_check(wanted[open_key]["camp_trader"] == tc + "_trader" and wanted[open_key]["town"] == tc, "keyed by his place, his camp his town")
	_check((wanted[held_key]["places"] as Dictionary)["work"] == Rect2i(25, 10, 1, 1) and (wanted[held_key]["places"] as Dictionary)["home"] == Rect2i(25, 10, 1, 1),
		"held: tied at the captive place, day and night")
	# A body of his: the field enemy-ai reads, answering clicks only.
	var body := _main._spawn_resident(wanted[open_key]) as Resident
	_check(body != null and body.camp_trader == tc + "_trader" and Main.answers_clicks_only(body), "his body: camp_trader set (never a monster's foe), clicks only")
	_check(Offers.of(held_key, Net.player_id).is_empty(), "held: no wares")
	_test_camp_trader_abed(body, wanted, held_key)
	_test_camp_sell(player, body, wanted[held_key], tc)
	# A fight near: behind his cart, out of the camp, away from the fire.
	_main._camp_carts[World.zone.name] = [Vector2i(20, 11)]
	var raider := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "CampRaider%d" % World.tick, "tile": _main._nearest_free(Vector2i(16, 13))}) as Monster
	if raider != null:
		_put(raider, Vector2i(16, 13))
		raider.alert = Monster.Alert.FIGHTING
	var covered := {}
	for each: Dictionary in _main._camp_traders_wanted(area):
		covered[each["key"]] = each
	_check(raider != null and (covered[open_key]["places"] as Dictionary)["work"] == Rect2i(20, 10, 1, 1), "a fight near: behind his cart, out of the camp (%s; raider hp %d, %d cells off, near %s)" % [covered[open_key]["places"]["work"],
		raider.hp if raider != null else -1, World.distance(raider.tile, Vector2i(20, 13)) if raider != null else -1, _main._camp_fight_near(Vector2i(20, 13))])
	if raider != null:
		_main._bed_down_roofless(covered, area)
		var cover_bed: Variant = (covered[open_key]["places"] as Dictionary).get("bed")
		_check(cover_bed is Rect2i and (cover_bed as Rect2i).size == Vector2i.ZERO, "behind his cart: no sleep spot by the fire given him (%s)" % [cover_bed])
	if raider != null:
		World.despawn(raider)
	_main._camp_carts.erase(World.zone.name)
	# The captive's camp cleared: the players in the area its freers, he at his fire; re-formed, held again.
	World.holdings.take(tk, Factions.NOBODY)
	_check(not _main._camp_captive(tk) and _main._camp_freer(tk, Net.player_id) and not _main._camp_freer(tc, Net.player_id),
		"cleared: freed, the players in the area its freers (%s)" % [_main._camp_holds.get(tk, {}).get("state", "")])
	var freed := {}
	for each: Dictionary in _main._camp_traders_wanted(area):
		freed[each["key"]] = each
	_check((freed[held_key]["places"] as Dictionary)["work"] == Rect2i(25, 6, 1, 1), "freed: by his fire")
	World.holdings.take(tk, "bandits")
	_check(_main._camp_captive(tk) and not _main._camp_freer(tk, Net.player_id), "re-formed: held again, no freers")
	_check(str(_main._camp_holds.get(tk, {}).get("state", "")) == "held", "camp_holds: held (saved as \"camp_holds\")")
	if body != null:
		World.despawn(body)
	_main._camp_holds.clear()
	if rolls_was == null:
		_main._camp_bedrolls.erase(World.zone.name)
	else:
		_main._camp_bedrolls[World.zone.name] = rolls_was
	for key: String in added:
		raw.erase(key)
		var id := "%s/%s" % [TOWN, key]
		World.holdings._places.erase(id)
		World.holdings._holder.erase(id)
		World.holdings._strength.erase(id)
		World.holdings._since.erase(id)
		World.holdings._fell_from.erase(id)


func _test_visitors() -> void:
	print("\n== a stranger passing through: a body, a greeting, one piece of news, a pedlar's wares (711, npc's side) ==")
	var player := _player()
	_check(player != null, "(a player in the town)")
	if player == null:
		return
	var pid := Net.player_id
	var visitors: Array = World.towns._towns[STORE].get_or_add("visitors", [])
	var entry := {"id": "visitor_rs_1", "kind": "pedlar", "name": "Odo", "from": "Saltmarsh", "came": World.towns.now() - DayNight.day_steps,
		"leaves": World.towns.now() + DayNight.day_steps, "stock": {"spice": 2}, "news": []}
	visitors.append(entry)
	_main._on_visitor_came(STORE, "visitor_rs_1")
	var news: Array = World.towns.visitors(STORE).filter(func(each: Dictionary) -> bool: return each["id"] == "visitor_rs_1")[0]["news"]
	_check(not news.is_empty() and not str(news[0].get("text", "")).is_empty(), "their news drawn as they came (%s)" % [news])
	_sync()
	var odo := _body("visitor:visitor_rs_1")
	_check(odo != null and odo.person == "Odo" and Townsfolk.card_of(World.production, odo.worker_id).is_empty() and World.production.worker(odo.worker_id).is_empty(),
		"a body, no worker, no card")
	if odo == null:
		visitors.clear()
		return
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	_check(odo.places.get("work", Rect2i()).has_point(store), "a pedlar keeps to the store (%s)" % [odo.places.get("work")])
	var spoken: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "speech":
			spoken.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	_put(player, _main._nearest_free(odo.tile + Vector2i(1, 0)))
	_main._resident_fight_at.clear()
	_main._greeted(player, odo)
	_check(spoken.size() == 2 and spoken[0].contains("Saltmarsh") and spoken[1] == str(news[0]["text"]) if news.size() == 1 else spoken.size() == 2,
		"a greeting by kind and where they came from, then their news (%s)" % [spoken])
	spoken.clear()
	_main._greet_at.clear()
	_main._greeted(player, odo)
	_check(spoken.size() == 1, "clicked again: the greeting only, the news told once a visit (%s)" % [spoken])
	# From nowhere known (711 amended; v0.1.210: "The road from the road was quiet"): lines naming no place.
	var words: Dictionary = Townsfolk.rules()["visitors"]
	var nowhere := {"id": "visitor_rs_nowhere", "kind": "traveller", "from": "the road"}
	var told := Main._visitor_road(nowhere)
	_check(told in words["road_unplaced"] and not told.contains("road from"), "from nowhere known: the road's news names no place (%s)" % told)
	_check(Main._visitor_road({"id": "visitor_rs_nowhere", "from": "Saltmarsh"}).contains("from Saltmarsh"), "from a known place: the road from it")
	var was_from := str(entry["from"])
	entry["from"] = "the road"
	spoken.clear()
	_main._greet_at.clear()
	_main._greeted(player, odo)
	_check(spoken.size() == 1 and spoken[0] in words["greetings_unplaced"]["pedlar"], "a pedlar from nowhere known greets naming no place (%s)" % [spoken])
	entry["from"] = was_from
	for kind: String in words["greetings_unplaced"]:
		for line: String in words["greetings_unplaced"][kind] + words["road_unplaced"]:
			_check(not line.contains("%s"), "no place to fill in %s's \"%s\"" % [kind, line])
	var offers := Offers.of(odo.worker_id, pid)
	_check(offers.size() == 1 and str(offers[0]["kind"]) == Offers.WARES and int(offers[0]["cost"]) == _main._visitor_price("spice"),
		"a pedlar's wares, at economy's price (%s)" % [offers])
	_check(_main._resident_addressed(player, "hello there", null) != odo, "typed words never reach a visitor")
	if World.economy != null and not offers.is_empty():
		World.economy.add_gold(pid, int(offers[0]["cost"]) + 5, "the test")
		var gold_before := World.economy.gold(pid)
		_main._accept_offer(player, str(offers[0]["id"]), 0)
		_check(World.economy.gold(pid) == gold_before - int(offers[0]["cost"]), "bought: the gold paid (%d -> %d)" % [gold_before, World.economy.gold(pid)])
		_check(player.slots.has("spice"), "the spice in hand (%s)" % [player.slots])
		_check(int(_main._visitor_of(odo.worker_id).get("stock", {}).get("spice", 0)) == 1, "one off the stock (%s)" % [_main._visitor_of(odo.worker_id)])
	print("\n== going on: the body walks to the road's edge, then is gone ==")
	World.towns._towns[STORE]["visitors"] = []
	_put(odo, _main._nearest_free(store + Vector2i(4, 0)))  # Away from the edge (this town's store: it has no road out).
	_main._on_visitor_left(STORE, "visitor_rs_1")
	_check(_main._visitors_leaving.has("visitor:visitor_rs_1") and not _main._visitor_told.has("visitor:visitor_rs_1|" + pid), "walking out; whom they told let go")
	_sync()
	odo = _body("visitor:visitor_rs_1")
	var edge: Vector2i = _main._visitors_leaving.get("visitor:visitor_rs_1", {}).get("edge", Vector2i.ZERO)
	_check(odo != null and odo.places.get("home", Rect2i()).has_point(edge), "still here, bound for the edge %s" % [edge])
	spoken.clear()
	_main._greet_at.clear()
	if odo != null:
		_main._greeted(player, odo)
	_check(spoken.size() == 1 and spoken[0] in Townsfolk.rules()["visitors"]["leaving"], "clicked: they're on their way (%s; at %s, the player at %s, %s)" % [spoken,
		odo.tile if odo != null else Vector2i.ZERO, player.tile, Resident.Doing.keys()[odo.doing] if odo != null else ""])
	_main._visitors_leaving["visitor:visitor_rs_1"]["until"] = World.tick - 1
	_sync()
	_sync()
	_check(_body("visitor:visitor_rs_1") == null and _main._visitors_leaving.is_empty(), "past their time: gone")
	Net.message_received.disconnect(heard)


## The visiting pedlar's stand (711 amended (2), the coordinator's approval, 11-14, package "Umbrage: the
## pedlar's stand"): the pedlar who came first stands behind the stall visitors.kinds.pedlar.stall names,
## his side of its counter; a second keeps the store's 5x5; no stall laid, the 5x5; his wares bought from the
## customers' side, across the counter.
func _test_pedlar_stand() -> void:
	print("
== the pedlar's stand: the first come behind its counter, a second at the store, none laid the store; bought across the counter (711 amended (2)) ==")
	var player := _player()
	if player == null or World.economy == null:
		_check(true, "(no player or economy: skipped)")
		return
	var pid := Net.player_id
	var store: Vector2i = World.holdings.place(STORE).get("cell", Vector2i.ZERO)
	var five := Rect2i(store - Vector2i(2, 2), Vector2i(5, 5))
	# Umbrage's M3 in small: the keeper's cell (12, 10), the stall's counter north of it at (12, 9) facing north.
	var stand_id := "%s/rs_pedlar_stall" % TOWN
	var keeper_cell := Vector2i(12, 10)
	var counter := Vector2i(12, 9)
	World.holdings._places[stand_id] = {"id": stand_id, "area": TOWN, "key": "rs_pedlar_stall", "cell": keeper_cell, "name": "a stall",
		"kind": "stall", "radius": 1, "worth": 0, "start": "", "town": STORE}
	var buildings: Array = _main._world_map.areas[TOWN]["buildings"]
	# As a world's area holds it (a rect and a Vector2i facing, no level.json "at"), the market stall's 2 x 1.
	var m3 := {"slot": "building.market_stall", "facing": Vector2i(0, -1), "code": "M3", "rect": Rect2i(counter, Vector2i(2, 1))}
	buildings.append(m3)
	var kind_rule: Dictionary = World.towns.rules.get("visitors", {}).get("kinds", {}).get("pedlar", {})
	var key_was: Variant = kind_rule.get("stall")
	kind_rule["stall"] = "rs_pedlar_stall"
	var visitors: Array = World.towns._towns[STORE].get_or_add("visitors", [])
	var was_visitors := visitors.duplicate(true)
	visitors.clear()
	# The first come has the larger id: "came" decides, never the id's spelling.
	visitors.append({"id": "visitor_rs_p9", "kind": "pedlar", "name": "Bess", "from": "Saltmarsh", "came": World.towns.now() - 2 * DayNight.day_steps,
		"leaves": World.towns.now() + DayNight.day_steps, "stock": {"spice": 2}, "news": []})
	visitors.append({"id": "visitor_rs_p10", "kind": "pedlar", "name": "Wat", "from": "Saltmarsh", "came": World.towns.now() - DayNight.day_steps,
		"leaves": World.towns.now() + DayNight.day_steps, "stock": {"spice": 2}, "news": []})
	DayNight.set_hour(12.0)
	_main._sync_residents()  # No world step: the cases after this count ticks from where they were.
	var bess := _body("visitor:visitor_rs_p9")
	var wat := _body("visitor:visitor_rs_p10")
	var behind := Main._behind_counter(Rect2i(keeper_cell - Vector2i.ONE, Vector2i(3, 3)), counter, Vector2i(0, -1))
	_check(behind == Rect2i(11, 10, 3, 2), "(the keeper's side of a north-facing counter: the rows south of it, %s)" % [behind])
	# Of his side, the row beside the counter: a click across it reaches him (keeper_sees), never the back corner.
	var at_counter := Rect2i(11, 10, 3, 1)
	_check(bess != null and bess.places.get("work", Rect2i()) == at_counter and bess.places.get("square", Rect2i()) == at_counter and behind.encloses(at_counter),
		"Bess, come first: behind the stall's counter, the row beside it, read from the area's building as laid (%s)" % [bess.places.get("work") if bess != null else null])
	_check(wat != null and wat.places.get("work", Rect2i()) == five, "Wat, come a day after: the store's 5x5 (%s)" % [wat.places.get("work") if wat != null else null])
	var saved: Array = JSON.parse_string(JSON.stringify(visitors))
	visitors.clear()
	visitors.append(saved[1])
	visitors.append(saved[0])
	_check(_main._stall_pedlar(STORE) == "visitor_rs_p9", "their records loaded in the other order (a restart): still Bess")
	# His wares from the customers' side, the counter between.
	if bess != null:
		var her_cell: Vector2i = _main._nearest_free(keeper_cell + Vector2i(0, 1))
		_put(bess, her_cell if her_cell.y > counter.y else keeper_cell + Vector2i(0, 1))
		_put(player, _main._nearest_free(counter + Vector2i(0, -1)))
		var offers := Offers.of(bess.worker_id, pid)
		_check(not offers.is_empty() and player.tile.y < counter.y and bess.tile.y > counter.y, "(the player north of the counter at %s, Bess south at %s)" % [player.tile, bess.tile])
		if not offers.is_empty():
			World.economy.add_gold(pid, int(offers[0]["cost"]) + 5, "the test")
			var gold_before := World.economy.gold(pid)
			var had := World.count_of(player, "spice")
			_main._accept_offer(player, str(offers[0]["id"]), 0)
			_check(World.economy.gold(pid) == gold_before - int(offers[0]["cost"]) and World.count_of(player, "spice") == had + 1,
				"bought across the counter: the gold paid, the spice in hand")
	kind_rule["stall"] = ""
	_main._sync_residents()  # No world step: the cases after this count ticks from where they were.
	bess = _body("visitor:visitor_rs_p9")
	_check(bess != null and bess.places.get("work", Rect2i()) == five, "no stall named: Bess by the store, as ever")
	kind_rule["stall"] = "rs_pedlar_stall"
	buildings.erase(m3)
	World.holdings._places.erase(stand_id)
	_main._sync_residents()  # No world step: the cases after this count ticks from where they were.
	bess = _body("visitor:visitor_rs_p9")
	_check(bess != null and bess.places.get("work", Rect2i()) == five, "the stall's place gone: by the store")
	if key_was == null:
		kind_rule.erase("stall")
	else:
		kind_rule["stall"] = key_was
	visitors.clear()
	visitors.append_array(was_visitors)
	_main._visitors_leaving.clear()
	_main._sync_residents()  # No world step: the cases after this count ticks from where they were.


## Abed at work in its sleep spell (751 amended (6), the coordinator's ruling: the medicine man stood his
## whole spell at his hut a cell from his own bed, his night pick being work): at work with no task and its
## bed in the place it works at, in its spell it goes to its bed and lies down; its bed elsewhere, it keeps
## to its work; at a task, the task.
## 799 amended (3): in his sleep spell the open camp's trader lies on his bedroll's cell, his head its head end;
## the held one, given no bed, is not abed.
func _test_camp_trader_abed(body: Resident, wanted: Dictionary, held_key: String) -> void:
	if body == null:
		return
	var hour_was := DayNight.hour(DayNight.now())
	var asleep_hour := -1.0
	for q in 96:
		DayNight.set_hour(q / 4.0)
		if Resident.asleep_now(body.worker_id):
			asleep_hour = q / 4.0
			break
	_check(asleep_hour >= 0.0, "his sleep spell found (%.2f)" % asleep_hour)
	body.doing = Resident.Doing.HOME
	body.task = {}
	body._goal = Resident.NO_CELL
	body._pick_goal()
	_check(body.sleeps_now() and body._bed() == Vector2i(21, 13) and body._head() == Vector2i(1, 0),
		"in his spell, to his bedroll's cell, head east (bed %s, head %s)" % [body._bed(), body._head()])
	World._relocate(body, body._bed())
	World.tick = maxi(World.tick, int(ceil(body.next_move_tick)) + 1)
	body._show_work()
	World.tick += 1
	body._show_work()
	_check(body.activity == "sleep" and body.tile == Vector2i(21, 13) and body.facing == Vector2i(1, 0),
		"he lies on his bedroll, his head its head end (%s at %s facing %s)" % [body.activity, body.tile, body.facing])
	var held := Resident.new()
	held.worker_id = body.worker_id  # His spell's hour: only the missing bed keeps him up.
	held.places = (wanted[held_key]["places"] as Dictionary).duplicate(true)
	_check(not held.sleeps_now(), "held: never abed, though it is his spell")
	held.free()
	body.activity = ""
	DayNight.set_hour(hour_was)


func _test_abed_at_work() -> void:
	print("\n== abed at work in its spell (751 amended (6)): the medicine man sleeps at his hut ==")
	var mara: Resident = null
	for body: GridEntity in World.townsfolk():
		if (body as Resident).town == STORE and not (body as Resident).worker_id.begins_with(Offers.VISITOR) and (body as Resident).task.is_empty():
			mara = body
			break
	_check(mara != null, "one of the town's people has a body")
	if mara == null:
		return
	var was := {"places": mara.places.duplicate(true), "tile": mara.tile, "task": mara.task.duplicate(true), "doing": mara.doing}
	var hour_was := DayNight.hour(DayNight.now())
	var asleep_hour := -1.0
	for q in 96:
		DayNight.set_hour(q / 4.0)
		if Resident.asleep_now(mara.worker_id):
			asleep_hour = q / 4.0
			break
	_check(asleep_hour >= 0.0, "its sleep spell found (%.2f)" % asleep_hour)
	var square: Rect2i = was["places"].get("square", Rect2i())
	var work := Rect2i(_town_cell(square.get_center()) - Vector2i(2, 2), Vector2i(5, 5))
	var bed: Vector2i = _main._nearest_free(work.get_center() + Vector2i(1, 1))
	mara.task = {}
	mara.places = {"square": square, "work": work, "home": square, "bed": Rect2i(bed, Vector2i.ONE)}
	mara.doing = Resident.Doing.WORK
	mara._goal = Resident.NO_CELL
	mara._pick_goal()
	_check(mara._abed_time() and mara._goal == mara._bed() and not mara._strolls(),
		"at work, its bed in its work place, in its spell: to its bed, no stroll (goal %s, bed %s)" % [mara._goal, mara._bed()])
	World._relocate(mara, mara._bed())
	World.tick = maxi(World.tick, int(ceil(mara.next_move_tick)) + 1)
	mara._show_work()
	World.tick += 1
	mara._show_work()
	_check(mara.activity == "sleep" and mara.sleeping(), "on its bed it lies down (%s)" % mara.activity)
	mara.task = {"kind": "chop", "cell": mara.tile}
	_check(not mara._abed_time(), "at a task, the task, not the bed")
	mara.task = {}
	var far_bed: Vector2i = _main._nearest_free(square.get_center() + Vector2i(0, -12))
	mara.places["bed"] = Rect2i(far_bed, Vector2i.ONE)
	_check(work.has_point(far_bed) or not mara._abed_time(), "its bed away from its work: it keeps to its work (bed %s)" % far_bed)
	mara.activity = ""
	mara.places = was["places"]
	mara.task = was["task"]
	mara.doing = was["doing"]
	World._relocate(mara, was["tile"])
	mara._goal = Resident.NO_CELL
	DayNight.set_hour(hour_was)
