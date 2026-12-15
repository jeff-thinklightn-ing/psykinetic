extends Node
## The temple counter (decision 434, on items' 424 and buildings' counter),
## in Main on the test room with its chest made a temple counter of a town
## whose priest works there: a thing handed in with no gold is refused and
## stays; with the offering (half its value, at least 1) it goes to the
## priest, the gold to the treasury; after bless.steps it is blessed for
## its owner and held at the temple, the counter shows it to them, they
## take it back blessed, and nobody is held for any more; with the priest
## away it is refused; what is held is in the saved world and read back.
## The counter's work (decision 438): the temple counter's view prices a
## blessing for each thing carried; a shop counter offers a named
## weapon's reforges with the town's materials and a fee, refuses an
## unnamed one and a fee they can't pay, takes the order, reforges it on
## the same uid after the smith's steps, and they collect it.
## The general job: a mend is its effect "mend".
## Reads the repo's levels, never the shared overlay.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const TOWN := "bt/store"

var _failures := 0
var _main: Node


func _ready() -> void:
	Net.port = preload("res://tests/test_ports.gd").of(17841)
	Net.companions = false
	Net.state_path = preload("res://tests/test_ports.gd").scratch_path("blessing_test_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_main = preload("res://main.tscn").instantiate()
	_main.returns = false
	add_child(_main)
	_test_counter()
	_test_reforge()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_counter() -> void:
	print("\n== a thing handed to the priest at the temple counter ==")
	var counter: Chest = null
	for entity in World.get_entities():
		if entity is Chest:
			counter = entity
	var player := _player()
	_check(counter != null and player != null, "(the test room's chest and a player)")
	# The room's imps outnumber a lone host and close in (decision 698): too
	# tough to die of them while the counter is worked.
	player.max_hp = 1000000
	player.hp = player.max_hp
	counter.temple = true
	counter.shop = false
	counter.depot = false
	World.counter_town = func(_counter: GridEntity) -> String: return TOWN
	World.production.add_worker("priest:" + TOWN, "Osric", ["priest"], TOWN, "appointed")
	World.production.add_workshop(TOWN + ":temple", "priest", TOWN)
	World.production.assign(TOWN + ":temple", "priest:" + TOWN)
	var others := Array(counter.slots).filter(func(each: String) -> bool: return not each.is_empty()).size()
	World.towns._town(TOWN)["buildings"]["temple"] = {"kind": "temple", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	# Beside the counter, a dagger in hand.
	World._relocate(player, _beside(counter.tile))
	var uid := World.items.mint("dagger", "made", "test")
	player.slots = ["dagger"] + Array(player.slots).slice(1)
	player.slot_items = PackedInt32Array([uid] + Array(player.slot_items).slice(1))
	var who: String = player.player_id
	World.economy.add_gold(who, -World.economy.gold(who), "test")
	_check(not World.try_transfer(player, player, 0, counter, 0) and World.slot_uid(player, 0) == uid, "no gold: refused, it stays in hand")
	var rule: Dictionary = World.production.rules["bless"]
	var offering := maxi(ceili(World.economy.value_of("dagger") * float(rule["offering"])), int(rule["least"]))
	World.economy.add_gold(who, offering + 3, "test")
	var treasury := World.stockpile.count(TOWN, "gold")
	_check(World.try_transfer(player, player, 0, counter, 0) and World.slot_uid(player, 0) == 0, "with the offering (%d gold) it is handed in" % offering)
	_check(World.economy.gold(who) == 3 and World.stockpile.count(TOWN, "gold") == treasury + offering, "the offering into the treasury")
	var jobs := World.production.jobs().filter(func(id: int) -> bool: return World.production.job(id)["kind"] == "work")
	_check(jobs.size() == 1 and World.production.job(jobs[0])["effect"] == "bless" and World.production.job(jobs[0])["for"] == "player:" + who,
		"a bless job for its owner")
	World.show_held(counter, player)
	_check(Array(counter.slot_items).find(uid) < 0, "not ready yet: nothing to collect")
	var steps := int(rule["steps"])
	var until := World.steps + steps + World.WORLD_TICK_STEPS * 2
	while World.steps < until:
		World.step()
	_check(World.items.blessed_for(uid) == "player:" + who, "blessed for its owner")
	_check(World.towns.held(TOWN, "player:" + who) == [uid], "held at the temple for them")
	World.show_held(counter, player)
	var slot := Array(counter.slot_items).find(uid)
	_check(slot >= 0, "the counter shows it to its owner")
	World.show_held(counter, null)
	_main._save_state(true)
	var saved := Snapshot.load(Net.state_path)
	var towns := Towns.new(saved.get("towns", {}), World.production, World.production.rules)
	_check(towns.held(TOWN, "player:" + who) == [uid], "held in a saved world, and read back from it")
	World.show_held(counter, player)
	slot = Array(counter.slot_items).find(uid)
	World.show_held(counter, null)
	_check(Array(counter.slot_items).find(uid) < 0 and World.towns.held(TOWN, "player:" + who) == [uid], "nobody there: put back in the town's keeping")
	_check(Array(counter.slots).filter(func(each: String) -> bool: return not each.is_empty()).size() == others, "what else was in the counter stays (%d)" % others)
	World.show_held(counter, player)
	slot = Array(counter.slot_items).find(uid)
	_check(World.try_transfer(player, counter, slot, player, 0) and World.slot_uid(player, 0) == uid, "taken back")
	_check(World.towns.held(TOWN, "player:" + who).is_empty(), "nothing held for them now")
	World.production.set_away("priest:" + TOWN, true)
	World.economy.add_gold(who, offering, "test")
	_check(not World.try_transfer(player, player, 0, counter, 0), "the priest away: refused")


func _test_reforge() -> void:
	print("
== a named weapon reforged at the shop counter ==")
	var counter: Chest = null
	for entity in World.get_entities():
		if entity is Chest:
			counter = entity
	var player := _player()
	var who: String = player.player_id
	var view := World.counter_view(player, counter)
	_check(view["kind"] == "temple" and view["jobs"].any(func(job: Dictionary) -> bool: return job["effect"] == "bless" and job["slot"] == 0),
		"the temple counter prices a blessing for what is in hand")
	# The counter a shop counter of a town that holds a store over it.
	counter.temple = false
	counter.shop = true
	var town := "%s/store" % World.zone.name
	World.holdings._places[town] = {"id": town, "area": World.zone.name, "key": "store", "cell": counter.tile, "name": "the store",
		"kind": "stockpile", "radius": 3, "worth": 0, "start": "town"}
	World.holdings._holder[town] = "town"
	World.holdings._strength[town] = 1
	World.holdings._since[town] = World.steps
	World.towns._town(town)["buildings"]["forge"] = {"kind": "forge", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	World.production.add_worker("smith:" + town, "Odo", ["smith"], town)
	World.production.add_workshop(town + ":forge", "smith", town)
	World.production.assign(town + ":forge", "smith:" + town)
	var merchant := _merchant(counter, town)  # 560 amended (2): a shop's counter works only while he fronts it.
	var uid := World.slot_uid(player, 0)
	var targets := Items.reforge_targets("dagger")
	_check(not targets.is_empty(), "(a dagger can become %s)" % [targets])
	var to_id: String = targets[0]
	view = World.counter_view(player, counter)
	var row: Array = view["jobs"].filter(func(job: Dictionary) -> bool: return job["to_id"] == to_id)
	_check(view["kind"] == "shop" and row.is_empty(), "unnamed: no remaking listed (%s)" % [row])
	_check(World.counter_order(player, counter, 0, "reforge", to_id) == "only a named thing can be reforged", "unnamed: an order is still refused by the server's guard")
	# TASK 66: a shop counter's work is judged by barter_reach (from its merchant's window; the chest is undrawn), the temple's by reaches.
	_check(World.counter_reach(player, counter) == World.barter_reach(player, counter) and World.counter_reach(player, counter),
		"beside the shop counter: its work is reached")
	counter.shop = false
	counter.temple = true
	_check(World.counter_reach(player, counter) == World.reaches(player, counter), "a temple's counter: judged by reaches")
	counter.temple = false
	counter.shop = true
	var stood := player.tile
	var far := Vector2i(-1, -1)
	for ring in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4), Vector2i(5, 3), Vector2i(-5, 3)]:
		if World.is_walkable(counter.tile + ring) and not World.reaches_cell(player, counter.tile + ring) \
				and World.distance(merchant.tile, counter.tile + ring) > World.PERSON_REACH:  # 560 amended (2): out of Mara's person reach too.
			far = counter.tile + ring
			break
	if far != Vector2i(-1, -1):
		World._relocate(player, far)
		_check(not World.counter_reach(player, counter) and World.counter_order(player, counter, 0, "reforge", to_id) == "nothing to hand over"
				and World.counter_collect(player, counter, uid) == "nothing to collect here",
			"away from the counter with no merchant in person: no work reached, an order and a collect refused")
		World._relocate(player, stood)
	_check(far != Vector2i(-1, -1), "(a cell away from the counter and its merchant was found)")
	World.items.set_name(uid, {"form": "holder_possessive", "holder": "Bo", "who": "player:" + who, "made_step": World.steps, "text": "Bo's dagger"}, "")
	var cost := Items.reforge_cost("dagger", to_id)
	_ore_refusal(player, counter, town, to_id, cost)
	for what: String in cost["from"]:
		World.stockpile.deposit(town, what, int(cost["from"][what]) + 1)
	World.economy.add_gold(who, -World.economy.gold(who), "test")
	_check(World.counter_order(player, counter, 0, "reforge", to_id) == "the fee is %d gold" % World.reforge_fee(to_id), "no gold for the fee: refused")
	World.economy.add_gold(who, World.reforge_fee(to_id), "test")
	_check(World.counter_order(player, counter, 0, "reforge", "giant_axe_nope") != "", "a target it can't become: refused")
	_check(World.counter_order(player, counter, 0, "reforge", to_id) == "" and World.slot_uid(player, 0) == 0 and World.economy.gold(who) == 0,
		"ordered: handed in, the fee paid")
	view = World.counter_view(player, counter)
	_check(view["working"].size() == 1 and view["working"][0]["uid"] == uid and int(view["working"][0]["left_seconds"]) > 0,
		"being worked on, %d seconds left" % (int(view["working"][0]["left_seconds"]) if not view["working"].is_empty() else -1))
	var until := World.steps + int(cost["steps"]) + World.WORLD_TICK_STEPS * 2
	while World.steps < until:
		World.step()
	if is_instance_valid(merchant) and merchant.spawned:
		World.despawn(merchant)  # The town's own sync moves or frees a test's body as the world steps: put her back.
	merchant = _merchant(counter, town)
	_check(World.items.id_of(uid) == to_id and not World.items.name_of(uid).is_empty(), "reforged on the same uid, its name kept (%s)" % World.items.id_of(uid))
	view = World.counter_view(player, counter)
	_check(view["waiting"].size() == 1 and view["waiting"][0]["uid"] == uid, "waiting for them")
	_check(not view["working"].any(func(each: Dictionary) -> bool: return each["uid"] == uid),
		"held for them, so no longer listed as worked on (438 amended; %s)" % [view["working"]])
	var hands := player.slots.duplicate()
	var hand_uids := player.slot_items.duplicate()
	for hand in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		hands[hand] = ""
		hand_uids[hand] = 0
	player.slots = hands
	player.slot_items = hand_uids
	_check(World.counter_collect(player, counter, uid) == "" and World.slot_uid(player, Items.RIGHT_HAND) == uid,
		"collected back into the free right hand (438 amended; at %d)" % Array(player.slot_items).find(uid))
	_check(World.counter_view(player, counter)["waiting"].is_empty(), "nothing waiting now")
	# 734 amended (7), "no chests in town": a thing taken out of the old chests, held for them
	# (Relaid.to_temple): its row in voice's words, the mark gone once it is taken, the priest told to say so.
	var kept := World.items.mint("sword", "stocked", "test", World.zone.name, counter.tile)
	World.items._book[kept][ItemBook.RETURNED] = ItemBook.FROM_OLD_CHESTS
	var record := World.towns._town(town)
	if not record.get("held_for") is Dictionary:
		record["held_for"] = {}
	record["held_for"][World.owner_of(player)] = [kept]
	var rows: Array = World.counter_view(player, counter)["waiting"]
	_check(rows.size() == 1 and rows[0]["uid"] == kept and rows[0]["effect"] == "kept" and rows[0]["words"] == "Sword, from the old chests",
		"one from the old chests waits, its row saying so (%s)" % [rows])
	var told: Array = []
	var hear := func(by: GridEntity, _at: GridEntity) -> void: told.append(by)
	World.collected_returned.connect(hear)
	_check(World.counter_collect(player, counter, kept) == "" and told == [player] and World.items.returned_from(kept).is_empty()
		and Array(player.slot_items).has(kept), "taken: in their hands, no longer marked, the priest told to say where it came from")
	World.collected_returned.disconnect(hear)


## The town's merchant for the shop counter's rows (560 amended (2): its work only while a merchant fronts it): a
## worker of the merchant trade, her body on the free cell nearest the counter, hardy against the room's imps. The
## rows of the rule itself are economy_test's (_test_counter_fronted): this room's imps shut the shop (762).
func _merchant(counter: Chest, town: String) -> Resident:
	if World.production.worker("merchant:" + town).is_empty():
		World.production.add_worker("merchant:" + town, "Mara", ["merchant"], town)
	var body := _main._spawn({"script": Main.RESIDENT, "shape": "capsule", "name": "Resident_bt_merchant_%d" % World.steps, "label": "Mara, merchant",
		"tile": _main._nearest_free(counter.tile)}) as Resident
	body.worker_id = "merchant:" + town
	body.town = town
	body.max_hp = 1000000
	body.hp = body.max_hp
	_check(World.counter_fronted(counter) == body, "(Mara fronts the shop counter, at %s; the counter at %s)" % [body.tile, counter.tile])
	return body




## 835 amended (7): a remaking short of ore. Its greyed row (BarterPanel never orders it) reads voice's lacks_ore
## while the workings are on, and the want is noted as the list goes to the player: his largest short, once a
## sending, one entry; the order's path the same. Off, or the words unset: the plain line.
func _ore_refusal(player: Player, counter: Chest, town: String, to_id: String, cost: Dictionary) -> void:
	var economy := World.economy
	var saved := economy.rules
	var rules := saved.duplicate(true)
	rules["workings"]["on"] = true
	rules["workings"]["places"]["blessing_wk"] = {"towns": [town]}
	economy.rules = rules
	var words := str(rules["workings"].get("lacks_ore", ""))
	var who: String = player.player_id
	var had := World.stockpile.count(town, "ore")
	if had > 0:
		World.stockpile.take(town, "ore", had, "test")
	var short := int(cost["from"]["ore"])
	var noted := [0]
	var hear := func(_town: String, _who: String, _short: int) -> void: noted[0] += 1
	economy.ore_noted.connect(hear)
	var before := economy.ore_wanted("blessing_wk")
	var row_why := func() -> String:
		var rows: Array = World.counter_view(player, counter)["jobs"].filter(func(job: Dictionary) -> bool: return job["to_id"] == to_id)
		return str(rows[0]["why"]) if rows.size() == 1 else "(no row)"
	# The first sending: the dagger's row, and his largest short (the most ore any of his remakings lacks).
	var first := "(no row)"
	var largest := 0
	for job: Dictionary in World.counter_view(player, counter)["jobs"]:
		var lacks := int(job.get("materials", {}).get("ore", 0))
		if str(job["why"]) == words % lacks:
			largest = maxi(largest, lacks)
		if job["to_id"] == to_id:
			first = str(job["why"])
	var entry: Dictionary = economy._wanted.get(town, {}).get(who, {})
	_check("%d" in words and first == words % short and first.begins_with("the town lacks %d ore" % short) and largest >= short and noted[0] == 1 and int(entry.get("ore", 0)) == largest
			and economy.ore_wanted("blessing_wk") == before + largest,
		"the workings on: the greyed row reads voice's words (%s), and the list sent notes his largest short once, %d ore (noted %d, want %d -> %d)"
		% [first, largest, noted[0], before, economy.ore_wanted("blessing_wk")])
	row_why.call()
	_check(noted[0] == 2 and (economy._wanted.get(town, {}) as Dictionary).size() == 1 and economy.ore_wanted("blessing_wk") == before + largest,
		"the window opened again: one entry, the town's want raised once (noted at each sending, %d; want %d)" % [noted[0], economy.ore_wanted("blessing_wk")])
	var ordered := World.counter_order(player, counter, 0, "reforge", to_id)
	_check(ordered == words % short and (economy._wanted.get(town, {}) as Dictionary).size() == 1 and economy.ore_wanted("blessing_wk") == before + short,
		"the order's path, kept: refused in the same words, its short in the same one entry (%s)" % ordered)
	rules["workings"]["on"] = false
	var off: String = row_why.call()
	rules["workings"]["on"] = true
	rules["workings"]["lacks_ore"] = ""
	var unset: String = row_why.call()
	_check(off == "the town lacks %d ore" % short and unset == off, "off, or the words unset: the plain line (%s; %s)" % [off, unset])
	economy.ore_noted.disconnect(hear)
	economy.rules = saved


func _beside(cell: Vector2i) -> Vector2i:
	for direction in World.DIRECTIONS:
		if World.is_free(cell + direction) and World.can_melee(cell + direction, cell):
			return cell + direction
	return cell


func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			return entity
	return null


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
