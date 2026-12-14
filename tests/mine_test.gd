extends Node
## Ore seams (decision 769; Jeff: "a mixture of clearing mobs, and
## mining"): a seam stands in a recess; a pick's blows wear it a hp each and
## give a sack of ore at the miner's feet per max_hp blows; a sword or a bare
## hand rings off it; spent it is rubble that rings too, kept so through a
## save, and full again refill_days game days on. A small room, World stepped
## by hand, as combat_test.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const PLAYER := {"script": "res://sim/player.gd", "shape": "capsule"}

var _failures := 0
var _room: Node2D


func _ready() -> void:
	World.set_process(false)

	_test_level_marker()
	_test_recess()
	_test_rings_without_a_tool()
	_test_mined()
	_test_knife_rings()
	_test_pick_from_pack()
	_test_pick_refused()
	_test_pick_record_renewed()
	_test_weapon_while_digging()
	_test_kept_and_refilled()
	_test_workings()
	_test_mine_look()

	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_level_marker() -> void:
	print("\n== a level's seam marker is a Seam, its props from level.json ==")
	var spec: Dictionary = Level._spec_for("seam", {})
	_check(spec.get("script") == Level.SEAM_SCRIPT and Level._spawns("seam") and "seam" in Level.MARKERS,
			"the \"seam\" marker spawns a res://sim/seam.gd (%s)" % spec.get("script"))
	var seam := EntityFactory.build({"script": Level.SEAM_SCRIPT, "props": {"full_sacks": 4, "max_hp": 5, "refill_days": 2.0}}) as Seam
	_check(seam != null and seam.sacks == 4 and seam.full_sacks == 4 and seam.max_hp == 5 and is_equal_approx(seam.refill_days, 2.0),
			"full_sacks 4 fills it with 4, max_hp 5 blows a sack, refill_days 2 (%s)" % [[seam.sacks, seam.max_hp, seam.refill_days] if seam else []])
	seam.free()
	seam = EntityFactory.build({"script": Level.SEAM_SCRIPT, "props": {"full_sacks": 4, "sacks": 1, "spent_at": -1}}) as Seam
	_check(seam.sacks == 1 and not seam.spent, "a save's sacks after its full_sacks: 1 left of 4")
	seam.free()


func _test_recess() -> void:
	print("\n== a seam stands in a recess: one side open of four ==")
	var e := _build(["#####", "##s##", "#.P.#", "#.s.#", "#####"])
	var seams: Array = e["s"]
	_check(World.in_recess(seams[0].tile), "walled on three sides at %s: a recess" % seams[0].tile)
	_check(not World.in_recess(seams[1].tile), "out in the room at %s: not one" % seams[1].tile)


func _test_rings_without_a_tool() -> void:
	print("\n== a sword, a bare hand: the blow rings off ==")
	var e := _build(["#####", "##s##", "#.P.#", "#####"])
	var player: GridEntity = e["P"][0]
	var seam: Seam = e["s"][0]
	_check(seam.hp == Seam.BLOWS and seam.sacks == Seam.SACKS and not seam.spent and not seam.pushable and not seam.is_breakable() and not seam.is_creature(),
			"whole: %d hp, %d sacks, not pushed, broken or fought as a body" % [seam.hp, seam.sacks])
	var rang := {"n": 0}
	var on_rang := func(_seam: Seam, _by: GridEntity) -> void: rang["n"] += 1
	World.seam_rang.connect(on_rang)
	_blow(player, seam)
	_check(seam.hp == Seam.BLOWS and rang["n"] == 1, "a bare hand: no wear, it rings (%d hp, rang %d)" % [seam.hp, rang["n"]])
	_give(player, "sword")
	_blow(player, seam)
	_check(seam.hp == Seam.BLOWS and rang["n"] == 2, "a sword: no wear, it rings (%d hp, rang %d)" % [seam.hp, rang["n"]])
	World.seam_rang.disconnect(on_rang)


func _test_mined() -> void:
	print("\n== a pick: a hp a blow, a sack at the miner's feet each BLOWS ==")
	var e := _build(["#####", "##s##", "#.P.#", "#####"])
	var player: GridEntity = e["P"][0]
	var seam: Seam = e["s"][0]
	_give(player, "pick")
	_check(Seam.bites("pick") and not Seam.bites("sword") and not Seam.bites(""), "the pick bites (its \"dig\" tag), the sword and no item not")
	_blow(player, seam)
	_check(seam.hp == Seam.BLOWS - 1 and World.ground_at(player.tile).is_empty(), "one blow: %d hp, nothing yet" % seam.hp)
	for i in Seam.BLOWS - 1:
		_blow(player, seam)
	var ground := World.ground_at(player.tile)
	_check(Array(ground) == [Seam.ORE], "the sack falls at the miner's feet %s (%s)" % [player.tile, ground])
	_check(seam.sacks == Seam.SACKS - 1 and seam.hp == Seam.BLOWS and not seam.spent, "whole again, a sack fewer (%d left, %d hp)" % [seam.sacks, seam.hp])
	for i in Seam.BLOWS * (Seam.SACKS - 1):
		_blow(player, seam)
	_check(seam.spent and seam.sacks == 0 and seam.spent_at == World.steps, "spent after %d sacks, spent_at the steps now" % Seam.SACKS)
	_check(seam.label == Seam.SPENT_LABEL, "named \"%s\" (%s)" % [Seam.SPENT_LABEL, seam.label])
	_check(World.ground_uids(player.tile).size() == Seam.SACKS, "%d sacks lie there (%d)" % [Seam.SACKS, World.ground_uids(player.tile).size()])
	var rang := {"n": 0}
	var on_rang := func(_seam: Seam, _by: GridEntity) -> void: rang["n"] += 1
	World.seam_rang.connect(on_rang)
	_blow(player, seam)
	World.seam_rang.disconnect(on_rang)
	_check(rang["n"] == 1 and World.ground_uids(player.tile).size() == Seam.SACKS, "rubble: the pick rings off it, nothing more")
	_check(seam.spawned and World.get_entity_at(seam.tile) == seam, "the rubble still holds its cell")


## 769 amended (13), the coordinator's ruling (TASK 65): the pick alone
## bites (its "dig" tag); a knife, a "tool" too, dug till then, faster than
## the pick: now it rings off, and carrying one is no pick to a companion.
func _test_knife_rings() -> void:
	print("\n== 769 amended (13): a knife rings off; the pick alone bites ==")
	var e := _build(["#####", "##s##", "#.P.#", "#####"])
	var player: GridEntity = e["P"][0]
	var seam: Seam = e["s"][0]
	_check(not Seam.bites("knife") and Seam.bites("pick"), "Seam.bites: not the knife, the pick")
	_give(player, "knife")
	_check(World.wielded(player) == "knife" and World.pick_slot(player) < 0, "a knife in hand is wielded, and no pick (%d)" % World.pick_slot(player))
	var rang := {"n": 0}
	var on_rang := func(_seam: Seam, _by: GridEntity) -> void: rang["n"] += 1
	World.seam_rang.connect(on_rang)
	_blow(player, seam)
	World.seam_rang.disconnect(on_rang)
	_check(seam.hp == Seam.BLOWS and rang["n"] == 1, "a knife's blow: no wear, it rings (%d hp, rang %d)" % [seam.hp, rang["n"]])
	_check(not Companion.has_pick(player), "has_pick: false over a knife")
	_give(player, "pick")
	_check(Companion.has_pick(player), "has_pick: true over the pick")


## 769 amended (13) (playtest's whole-loop run: the pick in his pack, a
## click on the ore only walked him there): an attack order at a seam with
## the pick in the pack takes it to hand once in reach (try_equip's swap: the
## sword to the pick's square, the shield to a free one) and the blow bites;
## a blow on him, or his first step off the cell, puts the sword and the
## shield back in his hands and the pick back in its square. Moved by hand
## since: nothing undone.
func _test_pick_from_pack() -> void:
	print("\n== 769 amended (13): a seam ordered with the pick in the pack: to hand, the blow bites, back as he leaves ==")
	var e := _build(["#####", "##s##", "#.P.#", "#...#", "#####"])
	var player: Player = e["P"][0]
	var seam: Seam = e["s"][0]
	var start := player.tile
	_give(player, "sword")
	World.put_item(player, player, Items.LEFT_HAND, World.items.mint("shield", "built"))
	var square: int = Items.pack_slots_of(player.slots)[1]
	World.put_item(player, player, square, World.items.mint("pick", "built"))
	_check(World.pick_slot(player) == square and World.wielded(player) == "sword", "the pick in pack square %d, the sword wielded" % square)
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and player.slots[Items.LEFT_HAND].is_empty() and player.slots[square] == "sword",
			"in reach: the pick in hand, the sword in its square (%s)" % [player.slots])
	var shield_at := player.slots.find("shield")
	_check(Items.is_pack(shield_at) and shield_at != square, "the shield in a free pack square (%d), nothing dropped (%s)" % [shield_at, World.ground_at(player.tile)])
	_blow(player, seam)
	_check(seam.hp == Seam.BLOWS - 1, "the blow bites: %d hp" % seam.hp)
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "pick", "digging on the same cell, the pick stays in hand")
	player.hurt_tick = World.tick
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "sword" and player.slots[Items.LEFT_HAND] == "shield" and player.slots[square] == "pick" and player.slots[shield_at].is_empty(),
			"struck: the sword and the shield back in hand at once, the pick in its square (%s)" % [player.slots])
	# The coordinator's condition: struck mid-dig with a click waiting (made while the pick winds up),
	# the dig ends with the blow, as a rod's cast: 20 ticks on the sword is still his.
	player.hurt_tick = -100000
	World.tick += 1
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and not player.wind_up.is_empty(), "dug again: the pick in hand, its blow winding up at the seam")
	player.next_attack_tick = World.tick + 10
	World.order_attack(player, seam)
	_check(player.action_target == seam, "a second click waits: an order at the seam stands")
	var hp_was := seam.hp
	player.hurt_tick = World.tick
	for i in 20:
		World.step()
	_check(player.slots[Items.RIGHT_HAND] == "sword" and player.slots[Items.LEFT_HAND] == "shield" and player.slots[square] == "pick",
			"struck mid-dig, 20 ticks on: the sword and the shield still in hand, the pick in its square (%s)" % [player.slots])
	_check(player.action_target == null and player.action_order == GridEntity.Order.NONE and player.wind_up.is_empty() and seam.hp == hp_was,
			"no order at the seam, its blow given up, no wear (%s, %d hp)" % [player.action_target, seam.hp])
	_check(not World._pick_put.has(player), "nothing kept to put back")
	player.hurt_tick = -100000
	World.tick += 1
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and player.slots[square] == "sword", "a fresh click digs again: the pick to hand again")
	player.next_move_tick = 0.0
	_check(World.try_move(player, Vector2i(0, 1)) and player.tile != start, "a step off the cell (%s)" % player.tile)
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "sword" and player.slots[Items.LEFT_HAND] == "shield" and player.slots[square] == "pick",
			"stepped off: the sword and the shield back in hand, the pick in its square (%s)" % [player.slots])
	_put(player, start)
	World.tick += 1
	_order(player, seam)
	var free := World.free_pack_slot(player)
	World.try_transfer(player, player, square, player, free)  # The sword moved by hand while he digs.
	player.next_move_tick = 0.0
	World.try_move(player, Vector2i(0, 1))
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "pick" and player.slots[free] == "sword",
			"the sword moved by hand: nothing undone, the pick stays in hand (%s)" % [player.slots])
	_check(not World._pick_put.has(player), "and nothing kept to put back")
	_put(player, start)
	World.tick += 1
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and not World._pick_put.has(player), "a pick already in hand: nothing moved, nothing kept")


## 769 amended (14), playtest's second run (server 853 to 892): the pick
## taken to hand (the rod and the shield out), then by hand on the same cell
## a knife and a sword into his hand, then the seam clicked again (the sword
## out): the step off gives back the sword, what he last held, not the rod
## and the shield of the first take. The pick put away by hand ends the
## first take's record at once.
func _test_pick_record_renewed() -> void:
	print("\n== 769 amended (14): hands changed on the cell: what comes back is what he last held ==")
	var e := _build(["#####", "##s##", "#.P.#", "#...#", "#####"])
	var player: Player = e["P"][0]
	var seam: Seam = e["s"][0]
	var start := player.tile
	_give(player, "fishing_rod")
	World.put_item(player, player, Items.LEFT_HAND, World.items.mint("shield", "built"))
	var pack := Items.pack_slots_of(player.slots)
	var pick_at: int = pack[0]
	var knife_at: int = pack[1]
	var sword_at: int = pack[2]
	World.put_item(player, player, pick_at, World.items.mint("pick", "built"))
	World.put_item(player, player, knife_at, World.items.mint("knife", "built"))
	World.put_item(player, player, sword_at, World.items.mint("sword", "built"))
	_order(player, seam)
	var shield_at := player.slots.find("shield")
	_check(player.slots[Items.RIGHT_HAND] == "pick" and player.slots[pick_at] == "fishing_rod" and Items.is_pack(shield_at),
			"the first take: the pick in hand, the rod in its square, the shield in the pack (%s)" % [player.slots])
	World.cancel_wind_up(player)  # Its blow long struck in the run (ticks 468 to 478).
	player._clear_action()
	World.tick += 1
	_check(World.try_equip(player, player, knife_at).is_empty() and player.slots[Items.RIGHT_HAND] == "knife" and player.slots[knife_at] == "pick",
			"by hand on the cell: the knife into his hand, the pick to its square (%s)" % [player.slots])
	World._tend_picks()
	_check(not World._pick_put.has(player), "the pick put away by hand: the first take's record ended")
	World.tick += 1
	_check(World.try_equip(player, player, sword_at).is_empty() and player.slots[Items.RIGHT_HAND] == "sword" and player.slots[sword_at] == "knife",
			"by hand: the sword into his hand, the knife to its square (%s)" % [player.slots])
	World._tend_picks()
	World.tick += 1
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and player.slots[knife_at] == "sword" and player.tile == start,
			"the seam clicked again: the pick in hand, the sword in its square (%s)" % [player.slots])
	World._tend_picks()
	player.next_move_tick = 0.0
	_check(World.try_move(player, Vector2i(0, 1)) and player.tile != start, "a step off the cell (%s)" % player.tile)
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "sword" and player.slots[knife_at] == "pick" and player.slots[Items.LEFT_HAND].is_empty(),
			"stepped off: the sword back in hand, the pick in its square, the left hand empty (%s)" % [player.slots])
	_check(player.slots[pick_at] == "fishing_rod" and player.slots[shield_at] == "shield" and player.slots[sword_at] == "knife",
			"the rod, the shield and the knife left where his own hand put them (%s)" % [player.slots])
	_check(not World._pick_put.has(player), "nothing kept to put back")


## 857 amended (1): a weapon arriving while the pick is out to dig does not
## take its hand (the dig's own hand-back keeps it); once the dig's things are
## back, a weapon arriving over a pick held does.
func _test_weapon_while_digging() -> void:
	print("\n== 857 amended (1): mid-dig a weapon arriving leaves the pick in hand ==")
	var e := _build(["#####", "##s##", "#.P.#", "#...#", "#####"])
	var player: Player = e["P"][0]
	var seam: Seam = e["s"][0]
	_give(player, "sword")
	var square: int = Items.pack_slots_of(player.slots)[0]
	World.put_item(player, player, square, World.items.mint("pick", "built"))
	_order(player, seam)
	_check(player.slots[Items.RIGHT_HAND] == "pick" and World._pick_put.has(player), "the pick taken up to dig (%s)" % [player.slots])
	var dagger := World.items.mint("dagger", "built")
	var slot: int = World.arrival_slot(player, dagger)
	_check(slot != Items.RIGHT_HAND and player.slots[Items.RIGHT_HAND] == "pick" and player.slots[square] == "sword",
		"mid-dig, a dagger arriving: not the right hand (%d), the pick in hand, the sword in its square (%s)" % [slot, player.slots])
	World.items.end(dagger, "gone")
	World.cancel_wind_up(player)
	player._clear_action()
	player.next_move_tick = 0.0
	World.try_move(player, Vector2i(0, 1))
	World._tend_picks()
	_check(player.slots[Items.RIGHT_HAND] == "sword" and not World._pick_put.has(player), "stepped off: the sword back in hand (%s)" % [player.slots])
	World.try_transfer(player, player, square, player, Items.RIGHT_HAND)  # By hand: the pick held, the sword to its square.
	var second := World.items.mint("dagger", "built")
	_check(player.slots[Items.RIGHT_HAND] == "pick" and World.arrival_slot(player, second) == Items.RIGHT_HAND and Items.is_pack(player.slots.find("pick")),
		"the pick held by hand, no dig: a dagger arriving takes the right hand, the pick to the pack (%s)" % [player.slots])
	World.items.end(second, "gone")


## 769 amended (13): with the shield and no pack square for it, try_equip's
## own line is told; nothing moves, nothing is struck, the order dropped.
func _test_pick_refused() -> void:
	print("\n== 769 amended (13): no square for the shield: refused, told, nothing moved ==")
	var e := _build(["#####", "##s##", "#.P.#", "#####"])
	var player: Player = e["P"][0]
	var seam: Seam = e["s"][0]
	_give(player, "sword")
	World.put_item(player, player, Items.LEFT_HAND, World.items.mint("shield", "built"))
	var square: int = Items.pack_slots_of(player.slots)[0]
	World.put_item(player, player, square, World.items.mint("pick", "built"))
	for slot: int in Items.pack_slots_of(player.slots):
		if player.slots[slot].is_empty():
			World.put_item(player, player, slot, World.items.mint("sword", "built"))
	var was := player.slots.duplicate()
	var told := {"why": ""}
	var on_refused := func(_by: GridEntity, why: String) -> void: told["why"] = why
	World.slot_refused.connect(on_refused)
	_order(player, seam)
	World.slot_refused.disconnect(on_refused)
	_check(player.slots == was and seam.hp == Seam.BLOWS and player.wind_up.is_empty(), "nothing moved, nothing struck (%s)" % [player.slots])
	_check(told["why"] == "no room in your pack for the round shield", "told try_equip's own line (\"%s\")" % told["why"])
	_check(player.action_order == GridEntity.Order.NONE and not World._pick_put.has(player), "the order dropped, nothing kept")


func _test_kept_and_refilled() -> void:
	print("\n== spent through a save, full again refill_days on ==")
	var e := _build(["#####", "##s##", "#.P.#", "#####"])
	var player: GridEntity = e["P"][0]
	var seam: Seam = e["s"][0]
	_give(player, "pick")
	World.steps = 1000
	for i in Seam.BLOWS * Seam.SACKS:
		_blow(player, seam)
	var entries: Array[GridEntity] = [seam]
	var entry: Dictionary = Snapshot._entries(entries)[0]
	var back := EntityFactory.build({"script": entry["script"], "props": JSON.to_native(entry["props"])}) as Seam
	_check(back.spent and back.sacks == 0 and back.spent_at == 1000, "the saved entry builds it spent at 1000 (%s)" % entry["props"])
	back.free()
	var day := DayNight.day_steps
	World.steps = 1000 + roundi(Seam.REFILL_DAYS * day) - 1
	_check(World.refill_seams() == 0 and seam.spent, "a step short of %s game days: still rubble" % Seam.REFILL_DAYS)
	World.steps += 1
	_check(World.refill_seams() == 1 and not seam.spent and seam.sacks == Seam.SACKS and seam.hp == Seam.BLOWS and seam.spent_at == -1,
			"then full: %d sacks, %d hp" % [seam.sacks, seam.hp])
	_check(seam.label == Seam.LABEL, "named \"%s\" again (%s)" % [Seam.LABEL, seam.label])
	_check(int(seam.spawn_spec["props"]["sacks"]) == Seam.SACKS and int(seam.spawn_spec["props"]["spent_at"]) == -1, "and kept so for the next save")
	World.steps = 0


## 835: a workings' seams hold one sack each and only the period's quota
## are full, from the deeper half by steps from its way in, varied by the
## period; a sack dug counts, a mine laid again holds only what is left.
func _test_workings() -> void:
	print("
== 835: the workings' period: one sack a seam, the quota full, deep ==")
	var e := _build(["##########", "#s#s#s#s##", "#P.......#", "#s#s######", "##########"])
	World.zone.name = "wk"
	var seams: Array = e["s"]
	for seam: Seam in seams:
		seam.zone = "wk"
	var player: GridEntity = e["P"][0]
	var was := World.economy
	var clock := func() -> int: return World.steps
	var book := ItemBook.new(clock)
	var stock := Stockpile.new({}, clock, book)
	var rules := {"comfort": {"ore": 10}, "workings": {"on": true, "every_days": 3, "meet": 1.0, "deep_share": 0.5, "wanted_days": 3,
		"places": {"wk": {"zone": "wk", "from": [8, 2], "towns": ["t"]}}}}
	var economy := Economy.new({}, stock, null, clock, rules, func() -> Dictionary: return Items.all())
	economy.building_stands = func(_town: String, _kind: String) -> bool: return true
	World.economy = economy
	World.steps = 0
	World.refill_seams()
	var full: Array = seams.filter(func(seam: Seam) -> bool: return not seam.spent)
	var at: Array = full.map(func(seam: Seam) -> Vector2i: return seam.tile)
	at.sort()
	var deepest := [Vector2i(1, 1), Vector2i(1, 3), Vector2i(3, 1)]
	_check(full.size() == 2 and seams.all(func(seam: Seam) -> bool: return seam.full_sacks == 1),
		"10 ore wanted, meet 1: 2 of 6 seams full, one sack each (%s)" % [at])
	_check(at.all(func(cell: Vector2i) -> bool: return cell in deepest), "both among the deeper half from the way in at (8, 2) (%s)" % [at])
	_give(player, "pick")
	var top: Seam = full.filter(func(seam: Seam) -> bool: return seam.tile.x == 1)[0]
	for i in Seam.BLOWS:
		_blow(player, top)
	_check(top.spent and int(economy.workings_plan("wk")["mined"]) == 1 and World.ground_uids(player.tile).size() == 1,
		"a sack dug from the deepest: spent, counted (%s)" % [economy.workings_plan("wk")])
	_check(World.refill_seams() == 0 and top.spent, "the same period: nothing refills")
	for seam: Seam in seams:
		seam.spawn_spec["props"].erase("period")  # The mine laid again: new seams.
		seam.full_sacks = 3
	World.refill_seams()
	_check(seams.filter(func(seam: Seam) -> bool: return not seam.spent).size() == 1, "laid again within the period: 2 less the 1 dug full")
	var sets := {}
	for period in 6:
		World.steps = (period + 1) * roundi(3 * DayNight.day_steps)
		World.refill_seams()
		var now_full: Array = seams.filter(func(seam: Seam) -> bool: return not seam.spent).map(func(seam: Seam) -> String: return str(seam.tile))
		now_full.sort()
		sets[str(now_full)] = true
		if now_full.size() != 2:
			_check(false, "period %d: 2 full (%s)" % [period + 1, now_full])
	_check(sets.size() >= 2, "over 6 periods the full ones vary, always 2 (%s)" % [sets.keys()])
	# 835 amended (2): near_share 0.5 of the period's 2 sacks (1) among the nearer three, the other among the deeper three.
	rules["workings"]["near_share"] = 0.5
	var split := true
	var near_sets := {}
	for period in range(6, 12):
		World.steps = (period + 1) * roundi(3 * DayNight.day_steps)
		World.refill_seams()
		var now_full: Array = seams.filter(func(seam: Seam) -> bool: return not seam.spent).map(func(seam: Seam) -> Vector2i: return seam.tile)
		var deep_ones := now_full.filter(func(cell: Vector2i) -> bool: return cell in deepest)
		split = split and now_full.size() == 2 and deep_ones.size() == 1
		near_sets[str(now_full.filter(func(cell: Vector2i) -> bool: return not cell in deepest))] = true
	_check(split and near_sets.size() >= 2, "near_share 0.5: of 2 sacks, 1 among the nearer half and 1 among the deeper, each period; the near one varies (%s)" % [near_sets.keys()])
	rules["workings"].erase("near_share")
	rules["workings"]["on"] = false
	for seam: Seam in seams:
		seam.sacks = 0
		seam.spent_at = 0
	World.steps = roundi(30 * DayNight.day_steps)
	_check(World.refill_seams() == seams.size(), "off: every seam on its own clock again (769)")
	World.economy = was
	World.steps = 0


func _test_mine_look() -> void:
	print("
== mine_look (769's look test) parses, its seams in recesses, its decor all placed ==")
	var level := Level.load_level("mine_look")
	_check(level.get("warnings", ["no level"]).is_empty(), "no warnings (%s)" % [level.get("warnings")])
	World.reset()
	World.load_terrain(level["terrain"])
	var seams := 0
	var recessed := 0
	for spec: Dictionary in level["entities"]:
		if spec.get("script") == Level.SEAM_SCRIPT:
			seams += 1
			recessed += 1 if World.in_recess(spec["tile"]) else 0
	_check(seams >= 6 and recessed == seams, "%d seams, %d in a recess" % [seams, recessed])
	var kinds := {}
	for piece: Dictionary in level["terrain"].get("decor", []):
		kinds[piece["kind"]] = int(kinds.get(piece["kind"], 0)) + 1
	_check(kinds.has("mine_arch") and kinds.has("mine_beam") and kinds.has("mine_track") and kinds.has("mine_lamp"), "arches, beams, track and lamps placed (%s)" % [kinds])
	var widths := {}
	for piece: Dictionary in level["terrain"].get("decor", []):
		if piece["kind"] == "mine_arch":
			widths[int(piece["width"])] = true
			_check(Client3D.decor_slot(piece) == "mine.arch_%d" % piece["width"], "an arch at %s is mine.arch_%d" % [piece["cell"], piece["width"]])
	_check(Client3D.decor_slot({"kind": "mine_track", "variant": 3}) == "mine.track_end" and Client3D.decor_slot({"kind": "mine_beam", "width": 8}) == "mine.beam_8"
			and Client3D.decor_slot({"kind": "moss_strip", "variant": 2}) == "prop.moss_strip", "the slot table: track end, beam, and prop.<kind> as before")
	_check(Level.template_config("mine_look").get("mass") == "rock", "\"mass\": \"rock\" (terrain's rock mass)")
	var carts: Array = level["entities"].filter(func(spec: Dictionary) -> bool: return spec.get("art") == "prop.mine_cart")
	_check(carts.size() == 1 and carts[0].get("art_facing") == Vector2i(1, 0) and not carts[0].has("facing"),
			"the cart is drawn as prop.mine_cart, its front east along the track, the cart itself unturned (%s)" % [carts])
	var lamp: Dictionary = Level.DECOR_KINDS["mine_lamp"]
	var beam: Dictionary = Level.DECOR_KINDS["mine_beam"]
	_check(lamp.get("front") == "z" and is_equal_approx(float(lamp.get("lift")), 1.6) and is_equal_approx(float(beam.get("lift")), 2.7)
			and beam.get("posts") == "mine.post", "the lamp hung 1.6 up, its +z out of the wall; the beam 2.7 up on mine.post (art-kit's notes)")
	_check(Client3D.SEAM_SPENT_ART == "rock.seam_spent", "a spent seam is drawn as rock.seam_spent")
	# 783: a pit with no way out is a trap. Every cell below the floor walks
	# (World's own step rule) to the entrance chamber's start.
	var start: Vector2i = level["starts"][0]
	var floor_level := int(level["terrain"]["heights"].get(start, 0))
	var reached := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not reached.has(cell + way) and not World._terrain_blocks_step(cell + way, -way, true):
				reached[cell + way] = true
				queue.append(cell + way)
	var below: Array[Vector2i] = []
	for cell: Vector2i in level["terrain"]["floor"]:
		if int(level["terrain"]["heights"].get(cell, 0)) < floor_level:
			below.append(cell)
	var trapped := below.filter(func(cell: Vector2i) -> bool: return not reached.has(cell))
	_check(below.size() >= 8 and trapped.is_empty() and not level["terrain"]["stairs"].is_empty(),
			"the shaft's %d cells below the floor all climb out by its stairs (trapped: %s)" % [below.size(), trapped])


## A room of [param rows]: "#" wall, "." floor, "P" a player, "s" a seam.
func _build(rows: Array[String]) -> Dictionary:
	World.reset()
	World.load_combat_rules(FileAccess.get_file_as_string(World.COMBAT_RULES))
	if _room != null:
		_room.free()
	_room = Node2D.new()
	add_child(_room)
	var cell_rows: Array[String] = []
	var spawns: Array[Array] = []
	for y in rows.size():
		var cells := ""
		for x in rows[y].length():
			var symbol := rows[y][x]
			cells += symbol if symbol in ["#", "."] else "."
			if symbol not in ["#", "."]:
				spawns.append([symbol, Vector2i(x, y)])
		cell_rows.append(cells)
	World.load_terrain(Terrain.parse(Terrain.expand(cell_rows)))
	var out := {"P": [], "s": []}
	for spawn in spawns:
		var spec: Dictionary = PLAYER.duplicate(true) if spawn[0] == "P" else Level._spec_for("seam", {})
		spec["name"] = "%s%d" % ["Player" if spawn[0] == "P" else "Seam", out[spawn[0]].size() + 1]
		spec["tile"] = spawn[1]
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		World.spawn(entity, spawn[1])
		out[spawn[0]].append(entity)
	return out


func _give(entity: GridEntity, id: String) -> void:
	for slot in [Player.RIGHT_HAND, Player.LEFT_HAND]:
		if not entity.slots[slot].is_empty():
			World.items.end(World.take_item(entity, entity, slot), "gone")
	World.put_item(entity, entity, Player.RIGHT_HAND, World.items.mint(id, "built"))


## [param player] ordered at [param target] in reach, its order pursued now
## (Player._pursue_action, as on its tick).
func _order(player: Player, target: GridEntity) -> void:
	player.next_attack_tick = 0
	player.next_move_tick = 0
	player.stamina = player.max_stamina
	World.order_attack(player, target)
	player._pursue_action()


## [param entity] set on [param cell] (a test's own placing).
func _put(entity: GridEntity, cell: Vector2i) -> void:
	if entity.tile != cell:
		World._relocate(entity, cell)


## A blow struck now and resolved.
func _blow(attacker: GridEntity, target: GridEntity) -> void:
	attacker.next_attack_tick = 0
	attacker.next_move_tick = 0
	attacker.stamina = attacker.max_stamina
	World.try_attack(attacker, target)
	World._resolve_hits()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
