extends "res://tests/first_steps_test_base.gd"
## Her directions out after her chain (TASK 105 fault 2, the coordinator's design from playtest's t105 newcomer
## run: after the catch she offered nothing of the world beyond the square), switched on by their own flag
## (FirstSteps.out_forced here). Her chain's catch step ends at the sale by Rolf's counter: her arrive.catch_sell
## line, sell.again once after sell_s unsold, the step passed when the fish go (or walked off unsold); then her
## chain_end, and one row a lull, nearest first, each once, in out.<row>'s words with the compass word from her
## player; a yes leads there; two noes stop them for the day; the hills only while the town is short of ore;
## "where now?" after her chain gives the rows' two nearest (choice.<row>_out where there is one). Off: her
## chain and lines as before. Prints PASS/FAIL per assertion and quits with exit code 1 if any assertion failed,
## 0 otherwise.


func _ready() -> void:
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(18015)
	await _setup(ports.scratch("first_steps_out_world.json"), ports.scratch("first_steps_out_overlay/"))
	FirstSteps.out_forced = 1
	_test_sale()
	_test_walked_off()
	_test_rows()
	_test_noes()
	_test_hills_gate()
	_test_where_now()
	_test_off()
	_test_off_words()
	_finish()


## A card at its catch step (the Mughouse, the rod and the pond done), a fish in the pack, she and her player
## at the catch's taker before Rolf's counter, at noon with him at his stall. The taker goal; {} if none.
func _at_counter() -> Dictionary:
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	if not _rolf_keeps():
		return {}
	var fs := _fresh_card(record)
	fs.card["done"] = ["mughouse", "rod", "pond"]
	fs.card.erase("told")
	_sell_fish(player)
	World.put_item(player, player, World.free_slot_for(player, "fish"), World.items.mint("fish", "built"))
	var taker: Dictionary = _main._first_taker(player)
	if taker.is_empty() or not taker.has("meet"):
		return {}
	taker = taker.duplicate()
	taker["first"] = "catch"
	_lull(pet, player, taker["cell"])
	_put(pet, _main._nearest_free(taker["cell"]))
	_said.clear()
	return taker


## Every fish out of her player's pack (as Rolf's counter takes them: the count falls).
func _sell_fish(player: Player) -> void:
	for i in 40:
		var slot := Array(player.slots).find("fish")
		if slot < 0:
			return
		World._take_out(player, slot)


func _test_sale() -> void:
	print("\n== the sale ends her chain: arrive.catch_sell, sell.again once, the step passed when the fish go ==")
	var pet := _companion()
	var player := _player()
	var taker := _at_counter()
	if taker.is_empty():
		_check(false, "(Rolf at his stall taking the catch, his counter's goal with meet)")
		return
	var fs := pet.first_steps
	_main._first_arrived(pet, player, taker, "arrived")
	_check(_said.size() == 1 and _in_deck(_said[0], "arrive.catch_sell", pet) and "Rolf" in _said[0] and fs.next_step() == "catch"
		and not fs.sell.is_empty(), "arrived by his counter with the catch: her sell line, the step still open (said %s; next %s; sell %s)" % [
		_said, fs.next_step(), fs.sell])
	_said.clear()
	_play(float(FirstSteps.out_ticks("sell_s", 60)) / World.TICK_RATE + 3.0)
	var again := _said.filter(func(each: String) -> bool: return _in_deck(each, "sell.again", pet))
	_check(again.size() == 1 and fs.next_step() == "catch", "unsold by the counter past sell_s: sell.again once (said %s; next %s)" % [_said, fs.next_step()])
	_said.clear()
	_play(30.0)
	_check(_said.filter(func(each: String) -> bool: return _in_deck(each, "sell.again", pet)).is_empty(), "sell.again never twice (said %s)" % [_said])
	_sell_fish(player)
	_said.clear()
	_play(5.0, func() -> bool: return fs.next_step().is_empty())
	_check(fs.next_step().is_empty() and fs.sell.is_empty() and str(_main.first_logged).begins_with("sold catch"),
		"the fish gone: the catch's step passed, her chain over (next \"%s\"; logged \"%s\")" % [fs.next_step(), _main.first_logged])
	_lull(pet, player, player.tile)
	_tick()
	_check(fs.end_told() and fs.out_open() and fs.out_next > World.tick and _said.any(func(each: String) -> bool: return _in_deck(each, "chain_end", pet)),
		"her chain's end told at her next lull, her directions out open after_s on (told %s; out %s; next %d now %d; said %s)" % [
		fs.end_told(), fs.card.get("out"), fs.out_next, World.tick, _said])


func _test_walked_off() -> void:
	print("\n== walked off unsold: the catch's step passes, no sell.again ==")
	var pet := _companion()
	var player := _player()
	var taker := _at_counter()
	if taker.is_empty():
		_check(false, "(Rolf at his stall taking the catch)")
		return
	var fs := pet.first_steps
	_main._first_arrived(pet, player, taker, "arrived")
	var away: Vector2i = _main._nearest_free(Vector2i(taker["meet"]) + Vector2i(Companion.SIGHT_RANGE + 4, 0))
	_put(player, away)
	_put(pet, _main._nearest_free(away + Vector2i(1, 0)))
	_said.clear()
	_lull(pet, player, away)
	_tick()
	_check(fs.next_step().is_empty() and str(_main.first_logged).begins_with("unsold catch") and World.count_of(player, "fish") > 0,
		"walked off with the fish: the step passed (next \"%s\"; logged \"%s\")" % [fs.next_step(), _main.first_logged])
	_sell_fish(player)


## A card after her chain with its end told and her directions open; her player in the square at noon, nothing
## of the rows found. The FirstSteps.
func _after_chain(at := Vector2i(196, 214)) -> FirstSteps:
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	var fs := _fresh_card(record)
	fs.card["out"] = []
	for row: Dictionary in FirstSteps.out_rows():
		var key := str(_main._first_dest(str(row["row"]), pet, player, record).get("key", ""))
		for each: Array in [record.known_places, record.explored_places, record.known_areas]:
			each.erase(key)
	_lull(pet, player, at)
	fs.out_next = World.tick
	fs.last_unasked_tick = World.tick  # Her at-a-loss offers' gap: only her directions in these rows.
	_said.clear()
	return fs


func _ore(short: bool) -> void:
	World.economy.rules["comfort"]["ore"] = 1000 if short else 0


func _test_rows() -> void:
	print("\n== one row a lull, nearest first, each once, its compass word; a yes leads there ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	var was: Variant = World.economy.rules["comfort"].get("ore", 0)
	_ore(true)
	var fs := _after_chain()
	var left: Array[Dictionary] = _main._first_out_left(pet, player, record, true)
	var rows: Array = left.map(func(each: Dictionary) -> String: return str(each["first"]))
	_check(rows.size() == 3 and "barrow" in rows and "hills" in rows and "healer" in rows,
		"in the square, short of ore: the three rows left (%s)" % [rows])
	var far: Array = left.map(func(each: Dictionary) -> int: return World.distance(player.tile, each["cell"]))
	var sorted := far.duplicate()
	sorted.sort()
	_check(far == sorted, "nearest first (%s)" % [far])
	_tick()
	var first := str(fs.offer.get("kind", ""))
	var way := World.compass(Vector2(Vector2i(left[0]["cell"]) - player.tile)) if not left.is_empty() else "?"
	_check(_said.size() == 1 and first == str(rows[0]) and _in_deck(_said[0], "out." + first, pet) and way in _said[0] and fs.out_offered(first),
		"her first: the nearest, %s, in its words with \"%s\" (said %s; offer %s)" % [rows[0], way, _said, fs.offer])
	_said.clear()
	_tick()
	_check(_said.is_empty(), "nothing more till every_s (said %s)" % [_said])
	if not _said.is_empty() or first.is_empty():
		_ore(false)
		return
	# Her offer lapses unanswered; the next row every_s on.
	fs.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
	_lull(pet, player, player.tile)
	fs.out_next = World.tick
	fs.last_unasked_tick = World.tick
	_tick()
	var second := str(fs.offer.get("kind", ""))
	_check(second == str(rows[1]) and second != first and _said.size() == 1 and _in_deck(_said[0], "out." + second, pet),
		"the next lull: the next nearest, %s, never %s again (said %s)" % [rows[1], first, _said])
	var heard := _said[0] if not _said.is_empty() else ""
	_said.clear()
	_press_y(pet, heard)
	var walk: Guide = pet.guide
	_check(walk != null and walk.going() and str(walk.goal.get("first", "")) == second,
		"a yes (Y): her walk to %s (walk %s)" % [second, walk.goal if walk != null else null])
	pet.guide = null
	_main._guides.erase(pet.keeper_id)
	World.economy.rules["comfort"]["ore"] = was


func _test_noes() -> void:
	print("\n== two noes stop her directions for the day ==")
	var pet := _companion()
	var player := _player()
	var was: Variant = World.economy.rules["comfort"].get("ore", 0)
	_ore(true)
	var fs := _after_chain()
	for i in 2:
		_lull(pet, player, player.tile)
		fs.out_next = World.tick
		fs.quiet_until = -100000
		fs.last_unasked_tick = World.tick
		_tick()
		var kind := str(fs.offer.get("kind", ""))
		_check(not kind.is_empty(), "offer %d made (%s)" % [i + 1, kind])
		_says("No thanks.")
	_lull(pet, player, player.tile)
	fs.out_next = World.tick
	fs.quiet_until = -100000
	fs.last_unasked_tick = World.tick
	_said.clear()
	_tick()
	_check(fs.out_stopped(Townsfolk.day_of(World.steps)) and fs.offer.is_empty() and _said.is_empty(),
		"after two noes today: none more (stopped %s; offer %s; said %s)" % [fs.out_stopped(Townsfolk.day_of(World.steps)), fs.offer, _said])
	var day := Townsfolk.day_of(World.steps)
	_check(not fs.out_stopped(day + 1), "the next day they may come again")
	World.economy.rules["comfort"]["ore"] = was


func _test_hills_gate() -> void:
	print("\n== the hills only while the town is short of ore ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	var was: Variant = World.economy.rules["comfort"].get("ore", 0)
	_after_chain()
	_ore(false)
	var plenty: Array = _main._first_out_left(pet, player, record, true).map(func(each: Dictionary) -> String: return str(each["first"]))
	_ore(true)
	var short: Array = _main._first_out_left(pet, player, record, true).map(func(each: Dictionary) -> String: return str(each["first"]))
	_check(not "hills" in plenty and "hills" in short, "not short: no hills row (%s); short: the hills (%s)" % [plenty, short])
	World.economy.rules["comfort"]["ore"] = was


func _test_where_now() -> void:
	print("\n== \"where now?\" after her chain: the rows' two nearest, the barrow's clause with its danger ==")
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	var was: Variant = World.economy.rules["comfort"].get("ore", 0)
	_ore(true)
	var fs := _after_chain()
	var left: Array[Dictionary] = _main._first_out_left(pet, player, record, false)
	_says("Where now?")
	var temperament := str(pet.traits.get("temperament", ""))
	var clauses: Array[String] = []
	for each: Dictionary in left.slice(0, 2):
		var kind := str(each["first"])
		var clause := fs.line("choice.%s_out" % kind, temperament, 0)
		clauses.append(clause if not clause.is_empty() else fs.line("choice." + kind, temperament, 0))
	var line := _said[-1] if not _said.is_empty() else ""
	_check(left.size() >= 2 and clauses.all(func(each: String) -> bool: return not each.is_empty() and each.to_lower() in line.to_lower())
		and str(fs.offer.get("kind", "")) == str(left[0]["first"]), "her answer names the two nearest rows' clauses (FirstSteps.joined raises its first letter; said \"%s\"; clauses %s; offer %s)" % [
		line, clauses, fs.offer])
	if left.any(func(each: Dictionary) -> bool: return each["first"] == "barrow"):
		_check(not fs.line("choice.barrow_out", temperament, 0).is_empty(), "the barrow's asked clause names its danger (choice.barrow_out)")
	World.economy.rules["comfort"]["ore"] = was


func _test_off() -> void:
	print("\n== off: her catch's arrival as before, no directions out ==")
	FirstSteps.out_forced = 0
	var pet := _companion()
	var player := _player()
	var taker := _at_counter()
	if taker.is_empty():
		_check(false, "(Rolf at his stall)")
		FirstSteps.out_forced = 1
		return
	var fs := pet.first_steps
	_main._first_arrived(pet, player, taker, "arrived")
	_check(_said.size() == 1 and _in_deck(_said[0], "arrive.catch", pet) and fs.next_step().is_empty() and fs.sell.is_empty(),
		"her arrive.catch line and the step passed at her arrival (said %s; next \"%s\")" % [_said, fs.next_step()])
	_lull(pet, player, player.tile)
	_said.clear()
	_tick()
	_check(fs.end_told() and not fs.out_open(), "her chain's end told, her directions not opened (out %s)" % [fs.card.get("out")])
	_sell_fish(player)
	FirstSteps.out_forced = 1


## The coordinator's row (12-21, on fdbe71067): off is off. "The hills" or "ore" said to her after her chain, the
## switch off: no hills goal, no arrive.hills, nothing of her directions; her words (printed, laid beside a run of
## main's own code) as main gives them.
func _test_off_words() -> void:
	print("\n== off: \"the hills\" said to her: no goal, no arrive.hills, her words as on main ==")
	FirstSteps.out_forced = 0
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	var fs := _after_chain()
	fs.card.erase("out")
	var dest: Dictionary = _main._first_dest("hills", pet, player, record)
	var lines: Array[String] = []
	var walks: Array[String] = []
	for line: String in ["Let's go to the hills.", "Where can we find ore?", "Yes, to Hollowfell for the iron."]:
		_lull(pet, player, player.tile)
		_said.clear()
		_says(line)
		_play(3.0)
		lines.append_array(_said)
		walks.append(str(pet.guide.goal.get("first", pet.guide.goal.get("key", ""))) if pet.guide != null else "")
		pet.guide = null
		_main._guides.erase(pet.keeper_id)
	print("  her words, off: %s; walks %s" % [lines, walks])
	var arrive := lines.filter(func(each: String) -> bool: return _in_deck(each, "arrive.hills", pet) or _in_deck(each, "out.hills", pet))
	_check(dest.is_empty() and not FirstSteps.names("the hills", "hills") and not FirstSteps.names("ore", "hills")
		and not "hills" in FirstSteps.word_kinds() and FirstSteps.out_rows().is_empty() and arrive.is_empty() and not "hills" in walks
		and str(fs.offer.get("kind", "")) != "hills", "off: no hills goal, words, row or line (dest %s; walks %s; said %s; offer %s)" % [dest, walks, lines, fs.offer])
	var barrow: Dictionary = _main._first_dest("barrow", pet, player, record)
	_check(str(barrow.get("key", "")) == "barrow" and str(barrow.get("name", "")) == "the old mound",
		"off: the barrow's goal as main's (from_barrow, \"the old mound\": %s)" % [barrow])
	FirstSteps.out_forced = 1
