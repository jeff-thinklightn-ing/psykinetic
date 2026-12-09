extends "res://tests/first_steps_test_base.gd"
## Her first offer in the town as laid (TASK 33, the coordinator's rows, 12-09): nobody taken off the map, hails
## as the town has them, the town settled (World.steps past 310: the settled are found at step 300), at noon.
## first_steps_test and first_steps_walk_test take every townsperson off for their own rows (_setup); these
## rows are the guard that the town as laid is tested at all. Beside the square's fire with its sitters in
## their seats nearness holds nothing: her first offer comes within 15 s of the last thing that holds her (a
## sitter's hail, as the town has them, holds REST_BUSY_S from it; a sitter who says nothing, nothing); a
## talk window asked of a sitter holds it while they stand by him, and it comes once they step off; a
## resident's plea standing holds it Companion.REST_BUSY_S, then it comes. Her first words are taken as said
## (a rejoin's beat, Main._first_chain): the rows time her first offer, not her greeting. Prints PASS/FAIL per assertion and quits with exit code 1 if any assertion failed, 0 otherwise.

## Beside the square's fire (its pit at (194, 211)): its south side, and its east.
const FIRE_SPOTS: Array[Vector2i] = [Vector2i(194, 213), Vector2i(196, 211)]
const OFFER_WITHIN_S := 15.0


func _ready() -> void:
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(18013)
	_town_as_laid = true
	World.set_process(false)
	Net.companions = true
	Net.map_name = "wilds"
	Net.state_path = ports.scratch("first_steps_town_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	Level.overlay_dir = ports.scratch("first_steps_town_overlay/")
	Companion.tends_unasked = false
	FirstSteps.forced = 1
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	for i in 5:
		await get_tree().process_frame
	DayNight.set_hour(12.0)
	var pet := _companion()
	if pet != null:
		pet.said.connect(func(line: String) -> void: _said.append(line))
	while World.steps < 320:
		World.step()  # The town settled: its people at their noon places, the fire's seats taken.
	DayNight.set_hour(12.0)
	for at: Vector2i in FIRE_SPOTS:
		_test_by_the_fire(at)
	_test_window_holds()
	_test_windows_as_sent()
	_test_plea_holds()
	_finish()


## A fresh first-steps card for her player, the Mughouse and the pond unknown to them, she by them at
## [param at] in a lull. The FirstSteps it made.
func _fresh_at(at: Vector2i) -> FirstSteps:
	var pet := _companion()
	var player := _player()
	var record: PlayerRecord = _main._record_of(pet)
	for kind: String in ["mughouse", "pond"]:
		var key := str(_main._first_dest(kind, pet, player, record).get("key", ""))
		for each: Array in [record.known_places, record.explored_places, record.known_areas]:
			each.erase(key)
	var fresh := FirstSteps.new()
	record.companion["first_steps"] = {"done": []}
	fresh.card = record.companion["first_steps"]
	_main._first_steps_live[record.player_id] = fresh
	pet.first_steps = fresh
	pet.first_words = false
	_main._guide_offers.erase(pet.keeper_id)
	_main._standing.erase(player.player_id)
	_main._engaged.erase(player.player_id)
	_lull(pet, player, at)
	fresh.fought = -100000
	_said.clear()
	return fresh


## The townsfolk sitting or standing within Companion.REST_BUSY_NEAR of [param player].
func _beside(player: Player) -> Array[Resident]:
	var near: Array[Resident] = []
	for body: GridEntity in World.townsfolk():
		if body is Resident and body.zone == player.zone and World.distance(body.tile, player.tile) <= Companion.REST_BUSY_NEAR:
			near.append(body as Resident)
	return near


func _names(bodies: Array[Resident]) -> Array[String]:
	var out: Array[String] = []
	for body in bodies:
		out.append("%s %s" % [body.worker_id, body.tile])
	return out


## Beside the fire, a sitter in his seat within REST_BUSY_NEAR, nobody having asked anything of them: busy
## only while a word or a hail of someone's is under REST_BUSY_S old (never for nearness), and her first offer
## within OFFER_WITHIN_S of the last busy second (of the lull, if none).
func _test_by_the_fire(at: Vector2i) -> void:
	print("
== beside the square's fire at %s, its sitters in their seats: her first offer comes ==" % at)
	var pet := _companion()
	var player := _player()
	if pet == null or player == null:
		_check(false, "(a player and their companion)")
		return
	var fresh := _fresh_at(at)
	var sitters := _beside(player)
	_check(not sitters.is_empty(), "someone of the town within %d of them at %s, as laid (%s)" % [Companion.REST_BUSY_NEAR, player.tile, _names(sitters)])
	var started := World.steps
	var last_busy := -1.0
	var near_only: Array[String] = []
	var by: Array[String] = []
	var offer_s := -1.0
	for i in roundi((Companion.REST_BUSY_S + 2 * OFFER_WITHIN_S) * World.TICK_RATE):
		World.step()
		var now_s := (World.steps - started) / float(World.TICK_RATE)
		if not fresh.offer.is_empty():
			offer_s = now_s
			break
		if i % World.TICK_RATE == 0 and _main._keeper_busy(pet):
			last_busy = now_s
			var with: Dictionary = _main._engaged.get(player.player_id, {})
			var body := instance_from_id(int(with.get("body", 0))) as Resident
			var word := not with.is_empty() and World.steps - int(with["at"]) <= Companion.REST_BUSY_S * World.TICK_RATE
			if not word and _main._standing.get(player.player_id, {}).is_empty():
				near_only.append("%.0f s" % now_s)
			var who := (body.worker_id if body != null else "?") + (" (window)" if bool(with.get("window", false)) else "")
			if not by.has(who):
				by.append(who)
	_check(near_only.is_empty(), "never busy for nearness alone beside the fire (busy with no word passed at %s)" % [near_only])
	_check(offer_s >= 0.0 and offer_s - maxf(last_busy, 0.0) <= OFFER_WITHIN_S and str(fresh.offer.get("kind", "")) == "mughouse",
		"her first offer, the Mughouse, within %d s of the last thing holding her (offered at %.1f s; busy last at %.1f s, by a word or hail of %s; %s; beside them %s; %s)" % [
			OFFER_WITHIN_S, offer_s, last_busy, by, _said, _names(_beside(player)), _why(pet, player)])
	fresh.offer = {}
	_main._guide_offers.erase(pet.keeper_id)


## A talk window asked of a sitter (the "offers" command the panel sends): her offer held while they stand
## by him, past REST_BUSY_S; once they step off it comes.
func _test_window_holds() -> void:
	print("\n== a sitter's talk window asked: held while they stand by him, then offered once they step off ==")
	var pet := _companion()
	var player := _player()
	var fresh := _fresh_at(FIRE_SPOTS[0])
	var sitters := _beside(player)
	if sitters.is_empty():
		_check(false, "someone of the town beside them at the fire to talk to (%s)" % player.tile)
		return
	var him := sitters[0]
	_main._on_command(player, "offers", {"entity": str(him.get_path())})
	var held := not _play(Companion.REST_BUSY_S + 10, func() -> bool: return not fresh.offer.is_empty())
	var still := World.distance(him.tile, player.tile) <= Companion.REST_BUSY_NEAR
	_check(held, "held %d s while they stand by %s with his window asked (busy %s; he at %s, beside them still %s; %s)" % [
		Companion.REST_BUSY_S + 10, him.worker_id, _main._keeper_busy(pet), him.tile, still, _said])
	_lull(pet, player, Vector2i(190, 219))  # Stepped off to the start, the window left.
	var started := World.steps
	var offered := _play(OFFER_WITHIN_S, func() -> bool: return not fresh.offer.is_empty())
	_check(offered, "stepped off from him, her offer within %d s (%.1f s; %s; %s)" % [OFFER_WITHIN_S,
		(World.steps - started) / float(World.TICK_RATE), _said, _why(pet, player)])
	fresh.offer = {}
	_main._guide_offers.erase(pet.keeper_id)


## Each window command (Main.ENGAGES) sent as the client's own panel code sends it, beside the one of the town as
## laid it names (the coordinator's condition on 616 amended (5), 12-09): busy while they stand by it past
## REST_BUSY_S, over once they step off. The call sites (main.gd, on 338d5f56a):
##   greet {resident}: _greet's click on a townsperson (2024), and a sleeper clicked (2124);
##   barter {resident}: _open_barter_with on a maker (2135), the asks' and refresh's (2160, 2205);
##   barter {shop}: a shop chest clicked (28323), a merchant's counter (2132, 2157, 2203, 2209);
##   trade {shop} / {resident} with give, take, gold: the window's Confirm, _trade (2305);
##   counter {counter, do: look}: a counter clicked (28329); do order and collect from the open window (10373, 10380).
func _test_windows_as_sent() -> void:
	print("
== each window command as the client sends it: busy while they stand by it, over once they step off ==")
	var pet := _companion()
	var player := _player()
	var resident: Resident = null
	var maker: Resident = null
	var shop_chest: Chest = null
	var counter: GridEntity = null
	for entity: GridEntity in World.get_entities():
		if entity.zone != "wilds":
			continue
		if entity is Resident and not (entity as Resident).worker_id.begins_with(Offers.VENDOR) 				and not (entity as Resident).worker_id.begins_with(Offers.VISITOR) and not (entity as Resident).sleeping():
			if resident == null:
				resident = entity
			if maker == null and _main._barters(entity) and str(entity.get("trade")) != "merchant":
				maker = entity
		elif entity is Chest and (entity as Chest).shop and shop_chest == null:
			shop_chest = entity
		if counter == null and not World.counter_kind(entity).is_empty():
			counter = entity
	var rows := [
		["greet", resident, {"resident": str(resident.get_path()) if resident != null else ""}],
		["barter", maker, {"resident": str(maker.get_path()) if maker != null else ""}],
		["barter", shop_chest, {"shop": str(shop_chest.get_path()) if shop_chest != null else ""}],
		["trade", shop_chest, {"shop": str(shop_chest.get_path()) if shop_chest != null else "", "give": [], "take": [], "gold": 0}],
		["trade", maker, {"resident": str(maker.get_path()) if maker != null else "", "give": [], "take": [], "gold": 0}],
		["counter", counter, {"counter": str(counter.get_path()) if counter != null else "", "do": "look"}],
	]
	for row: Array in rows:
		var command: String = row[0]
		var with: GridEntity = row[1]
		if with == null:
			_check(false, "%s %s: the town as laid has one to send it to" % [command, row[2].keys()])
			continue
		_fresh_at(with.tile)
		_lull(pet, player, with.tile + Vector2i(1, 1))
		var by := World.distance(with.tile, player.tile)
		_main._on_command(player, command, row[2])
		var gaps: Array[String] = []
		for second in Companion.REST_BUSY_S + 10:
			_play(1.0)
			if World.distance(with.tile, player.tile) <= Companion.REST_BUSY_NEAR and not _main._keeper_busy(pet):
				gaps.append("%d s" % (second + 1))
		var held: bool = _main._keeper_busy(pet)
		var still := World.distance(with.tile, player.tile) <= Companion.REST_BUSY_NEAR
		_lull(pet, player, with.tile + Vector2i(6, 6))
		var off := World.distance(with.tile, player.tile)
		var after: bool = _main._keeper_busy(pet)
		_check(by <= Companion.REST_BUSY_NEAR and still and held and gaps.is_empty() and off > Companion.REST_BUSY_NEAR and not after,
			"%s %s beside %s %s: busy while they stand by it, %d s (stood %d off, still by it %s; not busy at %s), over once they step off to %d (busy %s; engaged %s)" % [
				command, row[2].keys(), with.name, with.tile, Companion.REST_BUSY_S + 10, by, still, gaps, off, after, _main._engaged.get(player.player_id, {})])
		_main._engaged.erase(player.player_id)


## A resident's plea standing beside the fire (as Main._speak_offer leaves it): held REST_BUSY_S, then offered.
func _test_plea_holds() -> void:
	print("\n== a resident's plea standing beside the fire: held %d s, then offered ==" % Companion.REST_BUSY_S)
	var pet := _companion()
	var player := _player()
	var fresh := _fresh_at(FIRE_SPOTS[0])
	_main._standing[player.player_id] = {"worker": "test_plea", "id": "test_plea", "title": "Help me", "at": World.steps,
		"zone": player.zone, "offer": {}}
	var held := not _play(Companion.REST_BUSY_S - 2, func() -> bool: return not fresh.offer.is_empty())
	var busy_then: bool = _main._keeper_busy(pet)
	var offered := _play(OFFER_WITHIN_S + Companion.REST_BUSY_S, func() -> bool: return not fresh.offer.is_empty())
	_check(held and busy_then and offered and str(fresh.offer.get("kind", "")) == "mughouse",
		"held while the plea stands (nothing offered %s, busy %s), then the Mughouse offered after it (%s; %s)" % [held, busy_then, _said,
			_why(pet, player)])
	_main._standing.erase(player.player_id)
	fresh.offer = {}
	_main._guide_offers.erase(pet.keeper_id)
