extends "res://tests/first_steps_test_base.gd"
## Her first steps played through World.step (decision 945): run A replayed (the chain's
## Mughouse, a yes, its door, in and out by the link, the pond, the catch's taker, her end
## told, then 300 s over known ground), and the rod step (945 amended (4)): a player with no
## rod led to Rolf's stall before the pond, at night told once that it opens in the morning,
## a lapse offered once more, and asked "Where to?" the stall in the pond's place; an offer
## dropped by a join counted as its lapse (945 amended (6)). Split from
## first_steps_test (the coordinator, 11-18), whose other rows it leaves there; the shared part
## is tests/first_steps_test_base.gd. Prints PASS/FAIL per assertion and quits with exit code 1
## if any assertion failed, 0 otherwise.


func _ready() -> void:
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(18011)
	await _setup(ports.scratch("first_steps_walk_world.json"), ports.scratch("first_steps_walk_overlay/"))
	_test_run_a()
	_test_no_rod()
	_test_rod_night()
	_test_rod_lapse()
	_test_rod_joins()
	_test_rod_asked()
	_test_plea_holds_chain()
	_test_map_stall()
	_finish()


func _hear() -> void:
	var pet := _companion()
	if pet != null:
		pet.said.connect(func(line: String) -> void: _said.append(line))


## Run A as ui-design's look played it (guidea6, the coordinator's row): a new record's card, her chain
## through the server's own ticks: the Mughouse offered and taken, its door, in and out by the link, the
## pond, the catch's taker, her end told, then nothing new for 240 s over 60 cells. No offer after the visit
## names the Mughouse as unseen. In play the wilds' clock ran ahead of the Mughouse's (World.tick is each
## zone's own), and her second's tick, held on the zone's clock, never ran inside.
func _test_run_a() -> void:
	print("\n== run A through the server's ticks: the Mughouse visited, never offered as unseen after ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lists := [record.known_places, record.explored_places, record.known_areas]
	var lists_was := lists.map(func(each: Array) -> Array: return each.duplicate())
	for kind: String in ["mughouse", "pond"]:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in lists:
			each.erase(key)  # A newcomer's: neither known nor found.
	keep.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
	# The wilds' clock ahead of the Mughouse's, as in the look (in at t557 there, out at its t67).
	var tavern: Variant = World.zones.get("umbrage_tavern")
	var tavern_tick: int = (tavern as Zone).tick if tavern is Zone else 0
	if World.tick < tavern_tick + 300:
		_play(float(tavern_tick + 300 - World.tick) / World.TICK_RATE)
	var fresh := FirstSteps.new()
	record.companion["first_steps"] = {"done": []}
	fresh.card = record.companion["first_steps"]
	_main._first_steps_live[record.player_id] = fresh
	pet.first_steps = fresh
	pet.first_words = false
	_lull(pet, player)
	fresh.fought = -100000
	_said.clear()
	var offered := _play(30, func() -> bool: return str(fresh.offer.get("kind", "")) == "mughouse")
	var heard := str(_said[-1]) if not _said.is_empty() else ""
	_check(offered and _in_deck(heard, "offer.mughouse", pet), "her chain's Mughouse offer, on the server's own second (%s; %s)" % [_said, _why(pet, player)])
	if not offered:
		_restore_run_a(keep, record, lists, lists_was)
		return
	_press_y(pet, heard)
	pet._last_unasked_tick = -100000
	_led("chain", "mughouse")
	_main.travel(Net.local_id, "umbrage_tavern")
	_hear()
	_play(7)
	var day := Townsfolk.day_of(World.steps)
	_check(fresh.reached_today("mughouse", day) and fresh.was_inside,
		"inside, on its own clock, her second's tick runs: the Mughouse reached today, \"came back out\" to come (days %s, in %s, its tick %d, hers at %d)" % [
			fresh.card.get("days", {}), World.zone.name, World.tick, _main._first_steps_at])
	_main.travel(Net.local_id, "wilds")
	_hear()
	pet = _companion()
	player = _player()
	_said.clear()
	var pond := _play(60, func() -> bool: return str(fresh.offer.get("kind", "")) == "pond")
	if pond:
		_press_y(_companion(), str(_said[-1]) if not _said.is_empty() else "")
		_led("chain", "pond")
	var slot := World.free_slot_for(player, "fish")
	var fish := World.items.mint("fish", "built")
	World.put_item(player, player, slot, fish)
	if _play(30, func() -> bool: return str(fresh.offer.get("kind", "")) == "catch" or fresh.next_step() == ""):
		if str(fresh.offer.get("kind", "")) == "catch":
			_press_y(_companion(), str(_said[-1]) if not _said.is_empty() else "")
			_led("chain", "catch")
	World.consume(player, fish, "test")
	var told := _play(120, func() -> bool: return fresh.end_told(), true)  # Walked back from the stall, as run A did.
	_check(pond and told, "out again: the pond, the catch's taker, her end told (pond %s, told %s; %s)" % [pond, told, _said])
	_said.clear()
	var offers: Array[String] = []
	_play(300, func() -> bool:
		if not fresh.offer.is_empty() and not str(fresh.offer.get("kind", "")) in offers:
			offers.append(str(fresh.offer.get("kind", "")))
		return false
	, true)
	var unseen := _said.filter(func(each: String) -> bool:
		return _in_deck(each, "go.mughouse", _companion()) or _in_deck(each, "offer.mughouse", _companion()))
	_check(unseen.is_empty() and not "mughouse" in offers,
		"300 s with nothing new over hundreds of cells: no offer names the Mughouse as unseen (offers %s; %s)" % [offers, _said])
	_check(not "pond" in offers and not _said.any(func(each: String) -> bool: return _in_deck(each, "go.pond", _companion())),
		"nor the pond she brought them to (offers %s)" % [offers])
	_restore_run_a(keep, record, lists, lists_was)


## Every rod on [param player] taken off (945 amended (4)'s rows: a fresh character has none).
func _no_rod(player: Player) -> void:
	for i in 8:
		var slot := World.rod_slot(player)
		if slot < 0:
			return
		World.consume(player, World.slot_uid(player, slot), "test")


## A rod in [param player]'s pack (bought from Rolf), unless one is on them.
func _at_rod_step(record: PlayerRecord) -> FirstSteps:
	var fresh := _fresh_card(record)
	fresh.card.erase("told")
	fresh.card["done"] = ["mughouse"]
	fresh.was_inside = true
	_no_rod(_player())
	return fresh


## 945 amended (4), the coordinator's row (TASK 7, "she leads a new player to the pond with no rod and says
## nothing"): a fresh character with no rod, through the server's ticks. Her chain's Mughouse, a Y, in and out by
## the link; then, by day, Rolf's stall for a rod (not the pond), a Y, her arrive line before his counter; by the
## stall with no rod yet, no pond; the rod bought, the pond. On main she offered the pond to a player who could
## not fish there.
func _test_no_rod() -> void:
	print("\n== a newcomer with no rod: the Mughouse, Rolf's stall for a rod, then the pond ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lists := [record.known_places, record.explored_places, record.known_areas]
	var lists_was := lists.map(func(each: Array) -> Array: return each.duplicate())
	for kind: String in ["mughouse", "pond"]:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in lists:
			each.erase(key)
	keep.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
	_check(_rolf_keeps(), "by day Rolf keeps his stall (%s)" % [_main._first_stall("wilds")])
	var fresh := FirstSteps.new()
	record.companion["first_steps"] = {"done": []}
	fresh.card = record.companion["first_steps"]
	_main._first_steps_live[record.player_id] = fresh
	pet.first_steps = fresh
	pet.first_words = false
	_no_rod(player)
	_lull(pet, player)
	_said.clear()
	var offered := _play(30, func() -> bool: return str(fresh.offer.get("kind", "")) == "mughouse")
	if not offered:
		_check(false, "her chain's Mughouse offer (%s; %s)" % [_said, _why(pet, player)])
		_restore_run_a(keep, record, lists, lists_was)
		_a_rod(_player())
		return
	_press_y(pet, str(_said[-1]))
	pet._last_unasked_tick = -100000
	_led("chain", "mughouse")
	_main.travel(Net.local_id, "umbrage_tavern")
	_hear()
	_play(7)
	_main.travel(Net.local_id, "wilds")
	_hear()
	pet = _companion()
	player = _player()
	DayNight.set_hour(12.0)
	_said.clear()
	var next := _play(60, func() -> bool: return str(fresh.offer.get("kind", "")) in ["rod", "pond"])
	var heard := str(_said[-1]) if not _said.is_empty() else ""
	_check(next and str(fresh.offer.get("kind", "")) == "rod" and _in_deck(heard, "offer.rod", pet)
		and not _said.any(func(each: String) -> bool: return _in_deck(each, "offer.pond", pet)),
		"out of the Mughouse with no rod, she offers Rolf's stall for one, not the pond (offer %s; %s; stall %s)" % [
			fresh.offer, _said, _main._first_stall("wilds")])
	if str(fresh.offer.get("kind", "")) != "rod":
		_restore_run_a(keep, record, lists, lists_was)
		_a_rod(_player())
		return
	_check(FirstSteps.offer_said(heard) and not "First one" in heard, "her stall offer arms Y and names no price (%s)" % heard)
	_press_y(pet, heard)
	_led("chain", "rod")
	_check(fresh.next_step() == "pond" and not fresh.stall.is_empty(), "there, the rod's step done, the stall kept for the pond's wait (next %s)" % fresh.next_step())
	var off: Vector2i = _main._nearest_free(fresh.stall["cell"] + Vector2i(0, 5))
	_lull(pet, player, off)  # Stepped off Rolf (by him her lull holds: Main._keeper_busy), still by his stall.
	_said.clear()
	var early := _play(45, func() -> bool: return not fresh.offer.is_empty())
	_check(not early and fresh.chain_running() and not _said.any(func(each: String) -> bool: return _in_deck(each, "offer.pond", pet)),
		"by the stall with no rod yet: no pond offered, the chain waits (offer %s; %s)" % [fresh.offer, _said])
	_a_rod(player)
	_lull(pet, player, off)
	var pond := _play(30, func() -> bool: return str(fresh.offer.get("kind", "")) == "pond")
	_check(pond and _in_deck(str(_said[-1]) if not _said.is_empty() else "", "offer.pond", pet),
		"the rod bought, the pond offered (%s; %s)" % [_said, _why(pet, player)])
	_restore_run_a(keep, record, lists, lists_was)
	_a_rod(_player())


## 945 amended (4), the coordinator's (2): out of the Mughouse at night with no rod, Rolf abed. At the moment the
## stall's offer would have come, one line, once, that his stall opens in the morning (no offer, no Y); her
## at-a-loss offers go on through the wait; by day, the stall's offer. The catch at night waits on his hours too.
func _test_rod_night() -> void:
	print("\n== no rod at night: once, the stall opens in the morning; her other offers go on; by day, the stall ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lists := [record.known_places, record.explored_places, record.known_areas]
	var lists_was := lists.map(func(each: Array) -> Array: return each.duplicate())
	for kind: String in FirstSteps.PLACES:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in lists:
			each.erase(key)
	var fs := _at_rod_step(record)
	DayNight.set_hour(20.0)
	_check(_main._first_stall("wilds").get("night") == true and _main._first_stall("wilds").get("kept") == false,
		"at 20:00 Rolf does not keep his stall (%s)" % [_main._first_stall("wilds")])
	_lull(pet, player)
	_said.clear()
	_tick()
	var line := str(_said[0]) if _said.size() == 1 else ""
	_check(_in_deck(line, "rod.morning", pet) and fs.offer.is_empty() and not FirstSteps.offer_said(line) and fs.next_step() == "rod",
		"one line that his stall opens in the morning: no offer, no Y, the step kept (%s; offer %s; %s)" % [_said, fs.offer, _why(pet, player)])
	_said.clear()
	var unasked := _play(300, func() -> bool: return fs.offer.get("unasked") == true, true)
	_check(not _said.any(func(each: String) -> bool: return _in_deck(each, "rod.morning", pet)), "and only once (%s)" % [_said])
	_check(unasked and fs.next_step() == "rod", "her at-a-loss offers go on through the wait (offer %s; %s)" % [fs.offer, _said])
	_check(not _said.any(func(each: String) -> bool: return _in_deck(each, "go.pond", pet)), "never the pond to a player with no rod (%s)" % [_said])
	fs.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
	pet.guide = null
	_main._guides.erase(pet.keeper_id)
	_said.clear()
	var kept := _rolf_keeps()
	var stall := _play(200, func() -> bool: return str(fs.offer.get("kind", "")) == "rod")
	_check(kept and stall and _said.any(func(each: String) -> bool: return _in_deck(each, "offer.rod", _companion())),
		"by day, Rolf at his stall: her stall offer (%s; %s)" % [_said, _main._first_stall("wilds")])
	# The catch: fish in the pack by the pond at night waits on Rolf (the stall takes fish); by day, offered.
	var catch_fs := _fresh_card(record)
	catch_fs.card.erase("told")
	catch_fs.card["done"] = ["mughouse", "rod", "pond"]
	_a_rod(_player())
	_lull(_companion(), _player())
	catch_fs.pond = {"area": "wilds", "cell": _player().tile}
	var fish := World.items.mint("fish", "built")
	World.put_item(_player(), _player(), World.free_slot_for(_player(), "fish"), fish)
	var taker: Dictionary = _main._first_taker(_player())
	if not str(taker.get("taker", "")).begins_with("Rolf"):
		_check(true, "(the catch's taker is not Rolf here: %s)" % [taker])
	else:
		DayNight.set_hour(20.0)
		_said.clear()
		_tick()
		_check(str(catch_fs.offer.get("kind", "")) != "catch" and catch_fs.next_step() == "catch" and _main._first_taker(_player()).get("closed") == true,
			"with fish at night: no offer to Rolf abed, the catch's step waits (offer %s; %s)" % [catch_fs.offer, _said])
		catch_fs.offer = {}
		_main._guide_offers.erase(_companion().keeper_id)
		_companion().guide = null
		_main._guides.erase(_companion().keeper_id)
		_said.clear()
		_rolf_keeps()
		if catch_fs.offer.is_empty():
			_lull(_companion(), _player())
			_tick()
		_check(str(catch_fs.offer.get("kind", "")) == "catch" and _said.any(func(each: String) -> bool: return _in_deck(each, "offer.catch", _companion())),
			"by day: the catch offered to Rolf at the stall (%s)" % [_said])
	World.consume(_player(), fish, "test")
	_restore_run_a(keep, record, lists, lists_was)
	_a_rod(_player())


## 945 amended (4), the coordinator's (3): a lapse is not a no. The stall's offer left to lapse is made once more at
## her next lull; a second lapse passes it (no rod: the pond and the catch with it), her end told next. A no to it
## passes them at once; so does walking off from the stall with no rod. The pond's lapse, once more too.
func _test_rod_lapse() -> void:
	print("\n== the stall's offer: a lapse once more, a second passes; a no, or walking off rodless, passes the pond ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lapse := FirstSteps.ticks("lapse_s", 90)
	_check(_rolf_keeps(), "by day Rolf keeps his stall")
	var fs := _at_rod_step(record)
	_lull(_companion(), _player())
	_said.clear()
	_tick()
	_check(str(fs.offer.get("kind", "")) == "rod", "the stall offered (%s; %s)" % [_said, _why(_companion(), _player())])
	fs.offer["tick"] = World.tick - lapse - 1
	_tick()
	_check(fs.next_step() == "rod" and fs.offer.is_empty() and fs.chain_running(), "left to lapse: the step kept, not passed (next %s)" % fs.next_step())
	_lull(_companion(), _player())
	_said.clear()
	_tick()
	_check(fs.offer.is_empty(), "not at once: at her next lull (%s)" % [_said])
	fs.again_tick = World.tick - 1  # Her next lull come.
	_lull(_companion(), _player())
	_tick()
	_check(str(fs.offer.get("kind", "")) == "rod" and _in_deck(str(_said[-1]) if not _said.is_empty() else "", "offer.rod", _companion()),
		"once more, the stall offered (%s)" % [_said])
	fs.offer["tick"] = World.tick - lapse - 1
	_tick()
	_check(not fs.chain_running(), "a second lapse: the rod's, the pond's and the catch's steps pass (card %s)" % [fs.card])
	_lull(_companion(), _player())
	_said.clear()
	_tick()
	_check(_said.size() == 1 and _in_deck(_said[0], "chain_end", _companion()), "her end told next (%s)" % [_said])
	# A no.
	fs = _at_rod_step(record)
	_lull(_companion(), _player())
	_tick()
	_said.clear()
	_says("No thanks.")
	_check(not fs.chain_running() and _said.size() == 1 and _in_deck(_said[0], "no", _companion()), "a no to the stall: no pond nor catch (%s; card %s)" % [_said, fs.card])
	# Walked off from the stall with no rod.
	fs = _at_rod_step(record)
	fs.card["done"] = ["mughouse", "rod"]
	fs.stall = _main._first_dest("rod", _companion(), _player(), record)
	# Off past SIGHT_RANGE * 3 from the stall, south of the square: not west at (150, 214), beside the dens' first
	# (maps' 979, re-placed at (156, 216), 12-09), whose kobolds held her lull there.
	_lull(_companion(), _player(), Vector2i(196, 224))
	fs.was_inside = true
	_said.clear()
	_tick()
	_check(not fs.chain_running() and _said.is_empty(), "walked off from the stall with no rod: the pond and the catch pass, nothing said (%s; card %s; stall %s)" % [_said, fs.card, fs.stall.get("cell")])
	# The pond's lapse, once more too.
	fs = _at_rod_step(record)
	fs.card["done"] = ["mughouse", "rod"]
	_a_rod(_player())
	_lull(_companion(), _player())
	_tick()
	_check(str(fs.offer.get("kind", "")) == "pond", "with a rod, the pond offered (%s)" % [fs.offer])
	fs.offer["tick"] = World.tick - lapse - 1
	_tick()
	fs.again_tick = World.tick - 1
	_lull(_companion(), _player())
	_tick()
	_check(str(fs.offer.get("kind", "")) == "pond" and fs.chain_running(), "the pond's lapse: offered once more (%s)" % [fs.offer])
	fs.offer["tick"] = World.tick - lapse - 1
	_tick()
	_check(not fs.chain_running(), "its second lapse ends the chain, as before (card %s)" % [fs.card])
	_main._guide_offers.erase(_companion().keeper_id)
	_restore_run_a(keep, record, [], [])
	_a_rod(_player())


## 945 amended (4), the coordinator's (4): never the pond to a player with no rod, asked or at a loss. Asked by day,
## Rolf's stall for a rod in the pond's place, its clause and the stall taken by naming it; at night neither.
func _test_rod_asked() -> void:
	print("\n== asked, no rod: Rolf's stall in the pond's place; never the pond unasked ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lists := [record.known_places, record.explored_places, record.known_areas]
	var lists_was := lists.map(func(each: Array) -> Array: return each.duplicate())
	for kind: String in FirstSteps.PLACES:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in lists:
			each.erase(key)
	_check(_rolf_keeps(), "by day Rolf keeps his stall")
	var fs := _fresh_card(record)
	_no_rod(_player())
	var firsts := func(unasked: bool) -> Array:
		return _main._first_choices(_companion(), _player(), record, unasked).map(func(each: Dictionary) -> String: return str(each["first"]))
	_check(not "pond" in firsts.call(true) and not "rod" in firsts.call(true), "unasked, no rod: neither the pond nor the stall (%s)" % [firsts.call(true)])
	_check(not "pond" in firsts.call(false) and "rod" in firsts.call(false), "asked, no rod, by day: the stall in the pond's place (%s)" % [firsts.call(false)])
	_lull(_companion(), _player())
	for body: GridEntity in World.townsfolk().duplicate():
		if _main._resident_hears(body as Resident, _player()) and World.distance(body.tile, _player().tile) <= _main.RESIDENT_EARSHOT:
			World.despawn(body)  # The setup's steadying: a townsperson walking by takes a bare line (decision 336).
	_said.clear()
	_says("Where to?")
	var answer := str(_said[-1]) if not _said.is_empty() else ""
	var clause := FirstSteps.lines("choice.rod", "")
	_check(not clause.is_empty() and str(clause[0]) in answer and not "the pond" in answer,
		"her answer names Rolf's stall for a rod, not the pond (%s)" % answer)
	_says("The stall, then.")
	var walk: Guide = _companion().guide
	_check(walk != null and str(walk.goal.get("first", "")) == "rod", "naming the stall takes it (%s)" % [walk.goal if walk != null else {}])
	_companion().guide = null
	_main._guides.erase(_companion().keeper_id)
	DayNight.set_hour(20.0)
	_check(not "pond" in firsts.call(false) and not "rod" in firsts.call(false), "asked at night, no rod: neither (%s)" % [firsts.call(false)])
	_a_rod(_player())
	DayNight.set_hour(12.0)
	_check("pond" in firsts.call(false) and not "rod" in firsts.call(false), "with a rod, the pond as before (%s)" % [firsts.call(false)])
	fs.offer = {}
	_restore_run_a(keep, record, lists, lists_was)


## Every place her first steps lead to, by each path that offers it (the coordinator's rows, 945 amended (3), after
## run A on guide-look-6: her arrival at the hut said and logged nothing). The chain's three are run A's (_led).
## Unasked: each place, the others seen (her card's days, as visits write them), her player walking known ground
## till nothing is new, her offer on the server's own second, a Y, the walk. Asked: "Where to?" names the first
## two places not where they stand (FirstSteps.PLACES' order): from the square the Mughouse (a yes) and the pond
## (named); by the pond the Mughouse and the hut (named). The temple and the mound come third or later wherever
## one stands in the wilds, so her asked answer never names them.


## A resident's plea standing when her chain's offer falls due (the coordinator, 12-08, on main's rules): the
## plea reads busy (Main._keeper_busy, Companion.REST_BUSY_S) and holds the offer; once it is over the offer comes,
## in the chain's order, and none is lost: the Mughouse offered after the plea, then after a no the rod.
func _test_plea_holds_chain() -> void:
	print("
== a resident's plea standing when her chain's offer falls due: held, then made, in order, none lost ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var lists := [record.known_places, record.explored_places, record.known_areas]
	var lists_was := lists.map(func(each: Array) -> Array: return each.duplicate())
	for kind: String in ["mughouse", "pond"]:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in lists:
			each.erase(key)
	_rolf_keeps()
	var fresh := FirstSteps.new()
	record.companion["first_steps"] = {"done": []}
	fresh.card = record.companion["first_steps"]
	_main._first_steps_live[record.player_id] = fresh
	pet.first_steps = fresh
	pet.first_words = true
	_main._guide_offers.erase(pet.keeper_id)
	_lull(pet, player)
	fresh.fought = -100000
	_no_rod(player)
	_said.clear()
	# A plea stands (as Main._speak_offer leaves it) just as the chain's offer falls due.
	_main._standing[player.player_id] = {"worker": "test_plea", "id": "test_plea", "title": "Help me", "at": World.steps,
		"zone": player.zone, "offer": {}}
	var held_through := not _play(Companion.REST_BUSY_S - 2, func() -> bool: return not fresh.offer.is_empty())
	var busy_then: bool = _main._keeper_busy(pet)
	var offered := _play(60, func() -> bool: return str(fresh.offer.get("kind", "")) == "mughouse")
	var heard := str(_said[-1]) if not _said.is_empty() else ""
	var next_was := fresh.next_step()
	_check(held_through and busy_then and offered and _in_deck(heard, "offer.mughouse", pet) and next_was == "mughouse"
			and fresh.card.get("ended", false) != true,
		"held while the plea stands (busy %s, nothing offered %s), then the Mughouse offered after it, the chain whole (%s; next %s; %s)" % [
			busy_then, held_through, _said, next_was, _why(pet, player)])
	_main._standing.erase(player.player_id)
	_main._first_steps_said(player, pet, "no")
	_said.clear()
	_lull(pet, player)
	var rod := _play(90, func() -> bool: return str(fresh.offer.get("kind", "")) == "rod")
	_check(rod and fresh.card.get("ended", false) != true and "mughouse" in fresh.card.get("done", []),
		"after a no to it, the rod's offer next, in the chain's order: none lost (%s; offer %s; done %s; %s)" % [
			_said, fresh.offer, fresh.card.get("done", []), _why(pet, player)])
	fresh.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
	pet.first_steps = keep
	_main._first_steps_live[record.player_id] = keep
	record.companion["first_steps"] = keep.card
	for i in lists.size():
		lists[i].clear()
		lists[i].append_array(lists_was[i])


## The rod offers counted through a run of joins (945 amended (6)): each new offer of the rod's (a new standing
## offer, by identity: each zone keeps its own World.tick), at the server's step count it came.
var _rod_offers: Array[int] = []
var _offer_was: Dictionary = {}
var _steps_run := 0


func _rod_count(fs: FirstSteps) -> bool:
	_steps_run += 1
	if not fs.offer.is_empty() and not is_same(fs.offer, _offer_was):
		_offer_was = fs.offer
		if str(fs.offer.get("chain", "")) == "rod":
			_rod_offers.append(_steps_run)
	return false


func _rod_play(fs: FirstSteps, seconds: float) -> void:
	_play(seconds, func() -> bool: return _rod_count(fs))


## A join as play has it (Main.travel: the Mughouse's link, an admin move), by day; the step count it came at.
func _rod_join(to: String, at := World.NO_CELL) -> int:
	_main.travel(Net.local_id, to, "", {}, at)
	DayNight.set_hour(12.0)
	return _steps_run


## 945 amended (6), the coordinator's rows (12-10; playtest's mugdoor_aim on main: her rod offer heard 30 times in
## 232 s, each a second after an admin move): a standing offer a join drops counts as its lapse. However a player
## comes and goes the stall's offer is heard at most twice, the second never within next_offer_s of a join, then
## her end told; a join with none standing counts nothing; a join counts its offer once; the Mughouse's offer as
## they come into it passes as before; her dig offer (950) is dropped uncounted.
func _test_rod_joins() -> void:
	print("\n== the stall's offer and joins: an offer a join drops is its lapse; heard at most twice however they come and go ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var keep := pet.first_steps
	var wait := FirstSteps.ticks("next_offer_s", 30)
	_check(_rolf_keeps(), "by day Rolf keeps his stall")
	# In and out of the Mughouse by its link four times (8 s in, 20 s out), never answering her; then outside.
	var fs := _at_rod_step(record)
	fs.was_inside = false
	_lull(_companion(), _player(), Vector2i(180, 204))
	_rod_offers.clear()
	_offer_was = {}
	_steps_run = 0
	_rod_play(fs, 10)
	var first_drop := -1
	var last_join := 0
	for i in 4:
		var had := not fs.offer.is_empty()
		last_join = _rod_join("umbrage_tavern")
		if had and first_drop < 0:
			first_drop = last_join
		_rod_play(fs, 8)
		last_join = _rod_join("wilds")
		_rod_play(fs, 20)
	var walks := _rod_offers.duplicate()
	_rod_play(fs, 150)
	_check(_rod_offers.size() == 2 and first_drop >= 0 and _rod_offers[1] - first_drop >= wait and _rod_offers[1] - last_join >= wait,
		"four walks in and out unanswered, then outside: the stall offered twice in all, the second at least next_offer_s after the drop and the last join (offers at steps %s, %s during the walks; the first dropped at %d, the last join %d)" % [
			_rod_offers, walks, first_drop, last_join])
	_check(not fs.chain_running() and fs.end_told(), "then the step passes and her end is told (card %s)" % [fs.card])
	# An admin move's own call every 3 s for 60 s, then outside.
	fs = _at_rod_step(record)
	fs.was_inside = false
	_lull(_companion(), _player(), Vector2i(180, 204))
	_rod_offers.clear()
	_offer_was = {}
	_steps_run = 0
	_rod_play(fs, 3)
	for i in 20:
		last_join = _rod_join("wilds", Vector2i(180, 204))
		_rod_play(fs, 3)
	var moved := _rod_offers.duplicate()
	_rod_play(fs, 150)
	_check(moved.size() == 1 and _rod_offers.size() == 2 and _rod_offers[1] - last_join >= wait,
		"moved every 3 s for 60 s: the stall offered once while the moves went on, once more next_offer_s after the last (offers at steps %s; the last move %d)" % [
			_rod_offers, last_join])
	_check(not fs.chain_running() and fs.end_told(), "then her end told (card %s)" % [fs.card])
	# A join with no offer standing counts nothing; a join counts its offer once.
	fs = _at_rod_step(record)
	fs.offer = {}
	_rod_join("wilds", Vector2i(180, 204))
	_check(fs.lapses == 0 and not fs.card.has("again") and fs.next_step() == "rod", "a join with no offer standing counts nothing (lapses %d, card %s)" % [fs.lapses, fs.card])
	_lull(_companion(), _player(), Vector2i(180, 204))
	_tick()
	_check(str(fs.offer.get("chain", "")) == "rod", "the stall offered (%s)" % [fs.offer])
	_rod_join("wilds", Vector2i(180, 204))
	_main._first_joined(_companion(), _player())  # The same join seen twice: nothing more to count.
	_check(fs.lapses == 1 and fs.card.get("again", []) == ["rod"] and fs.chain_running() and fs.offer.is_empty(),
		"a join counts its standing offer once: one lapse, the step's once-more kept (lapses %d, card %s)" % [fs.lapses, fs.card])
	# The Mughouse's offer standing as they come into the Mughouse: passed as before, not a lapse.
	fs = _at_rod_step(record)
	fs.card["done"] = []
	fs.offer = {"kind": "mughouse", "tick": World.tick, "chain": "mughouse", "unasked": false}
	_rod_join("umbrage_tavern")
	_check(fs.lapses == 0 and fs.offer.is_empty() and not fs.card.has("again") and fs.chain_running(),
		"into the Mughouse with its offer standing: dropped uncounted, its step left to pass there as before (lapses %d, card %s)" % [fs.lapses, fs.card])
	_rod_join("wilds")
	# Her dig offer (950) standing at a join: dropped, not counted (its tellings bound it).
	fs = _at_rod_step(record)
	fs.offer = {"kind": "dig", "tick": World.tick, "chain": "", "unasked": false}
	_rod_join("wilds", Vector2i(180, 204))
	_check(fs.offer.is_empty() and fs.lapses == 0 and fs.next_step() == "rod", "her dig offer standing at a join: dropped, not counted (lapses %d)" % fs.lapses)
	_main._guide_offers.erase(_companion().keeper_id)
	_hear()  # Her body after the joins, heard by the rows after.
	_restore_run_a(keep, record, [], [])
	_a_rod(_player())


## TASK 105 (the coordinator's row): a walk to Rolf's stall asked from the map (the "guide" command, Main._guide_asked,
## Guide.destinations' place), not her chain's, through the server's ticks with her player on her heels: it ends before
## his counter, and her arrival's route brings them within World.PERSON_REACH of his stall and seeing him (on main it
## went to his own cell with arrive 3, and her player beside her could stand past his reach).
func _test_map_stall() -> void:
	print("\n== a stall asked from the map: the walk ends with her player within Rolf's reach ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet) if pet != null else null
	if pet == null or player == null or record == null:
		_check(false, "(a player and their companion)")
		return
	var key := "wilds/weapon_stall"
	var stall := World.holdings.place(key) if World.holdings != null else {}
	_check(stall.get("cell") is Vector2i and _rolf_keeps(), "his stall laid and kept by day (%s)" % [stall])
	if not stall.get("cell") is Vector2i:
		return
	var roads := Guide.roads_of(record.companion)
	var had := key in (roads["places"] as Array)
	if not had:
		(roads["places"] as Array).append(key)  # She knows the stall, as after a first visit.
	_lull(pet, player)
	var step_was := pet.bond_step
	pet.bond_step = "devoted"  # Only devoted she leads anywhere she knows (621, Main._leads_to).
	_main._guide_asked(player, key)
	pet.bond_step = step_was
	var walk: Guide = pet.guide
	_check(walk != null and walk.going() and walk.goal.get("meet") == stall["cell"] and int(walk.goal.get("arrive", 3)) == 1,
		"asked from the map: her walk carries his stall as the one to meet, arrive 1 (%s; %s)" % [walk.goal if walk != null else {}, pet.guide_note])
	if walk == null or not walk.going():
		if not had:
			(roads["places"] as Array).erase(key)
		return
	var routed: Array = []
	walk.send_route = func(route: Array, _walk: Guide) -> void:
		routed.clear()
		routed.append_array(route)
	for i in 150 * World.TICK_RATE:
		var was := pet.tile
		World.step()
		if not walk.going():
			break
		if pet.tile != was and player.tile != was:
			_put(player, _main._nearest_free(was))
	if walk.stopped == "arrived" and not routed.is_empty():
		var end: Array = routed[-1]
		_put(player, Vector2i(int(end[0]), int(end[1])))  # Her arrival's route, as their client walks it.
	var rolf: Vector2i = stall["cell"]
	var near: bool = World.distance(player.tile, rolf) <= World.PERSON_REACH and _main.keeper_sees(player.tile, rolf, player.zone)
	_check(walk.stopped == "arrived" and near, "it ends with them within his reach and seeing him (stopped %s; at %s, %d off Rolf at %s)" % [
		walk.stopped, player.tile, World.distance(player.tile, rolf), rolf])
	if not had:
		(roads["places"] as Array).erase(key)
