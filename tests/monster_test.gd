extends Node
## How monsters fight: each kind its own way (Monster.TACTICS), each monster
## in its own manner (Monster._temper), a pack round its target rather than
## in a queue (Monster._pick_slot). Steps World by hand.

const Walk := preload("res://tests/walk.gd")
const SPECS := {
	"P": {"script": "res://sim/player.gd", "shape": "capsule", "props": {"max_hp": 999}},
	"m": {"script": "res://sim/monster.gd", "shape": "capsule"},
	"i": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "imp"},
	"b": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "brute"},
	"s": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "sneak"},
	"c": {"script": "res://sim/pushable.gd", "shape": "cube"},
	"r": {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "rabbit"},
	"d": {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "deer"},
	"D": {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "stag"},
	"o": {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "boar"},
	"w": {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "wolf"},
	"a": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "imp"},
	"k": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "skeleton"},
	"g": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "skeleton_guard"},
	"x": {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "robber"},
	"u": {"script": "res://sim/draugr.gd", "shape": "capsule", "kind": "draugr"},
	"B": {"script": "res://sim/great_bear.gd", "shape": "capsule", "kind": "great_bear"},
	"G": {"script": "res://sim/old_wolf.gd", "shape": "capsule", "kind": "old_wolf"},
	"K": {"script": "res://sim/boar_king.gd", "shape": "capsule", "kind": "boar_king"},
}
const NAMES := {"P": "Player", "m": "Monster", "i": "Imp", "b": "Brute", "s": "Sneak", "c": "Crate",
	"r": "Rabbit", "d": "Doe", "D": "Stag", "o": "Boar", "w": "Wolf", "a": "Archer", "k": "Skeleton", "g": "Guard",
	"x": "Robber", "u": "Draugr", "B": "Bear", "G": "OldGrey", "K": "BoarKing"}

var _failures := 0
var _room: Node2D
var _damage_log: Array[Dictionary] = []


func _ready() -> void:
	World.set_process(false)
	World.entity_damaged.connect(func(entity: GridEntity, amount: int, source: GridEntity, cause: StringName) -> void:
		_damage_log.append({"entity": entity, "amount": amount, "source": source, "cause": cause, "tick": World.tick}))

	_test_temper()
	_test_weather()
	_test_surround()
	_test_dart()
	_test_windup()
	_test_charge()
	_test_flank()
	_test_hold_back()
	_test_dread()
	_test_quarry_gone()
	_test_reaction()
	_test_kind_saved()
	_test_facing()
	_test_guard()
	_test_wander()
	_test_patrol()
	_test_gather()
	_test_idle_pace()
	_test_home_after_a_fight()
	_test_roster()
	_test_tiers()
	_test_world_tick()
	_test_monsters_write_no_log()
	_test_look_skipped_far()
	_test_straight_beyond_view()
	_test_plans_per_step()
	_test_walk_round_held_ground()
	_test_sight_cone()
	_test_cover()
	_test_sight_by_light()
	_test_camp_fire_light()
	_test_hearing()
	_test_noise_reach()
	_test_hunt()
	_test_downed_not_hunted()
	_test_leash()
	_test_roused()
	_test_door_openers()
	_test_hiding()
	_test_brute_breaks()
	_test_locks()
	_test_kinds_table()
	_test_temperament()
	_test_flee()
	_test_call_and_rout()
	_test_raid_march()
	_test_raid_beaten()
	_test_great_bear()
	_test_charge_held_for_mate()
	_test_bear_party()
	_test_apex_lair()
	_test_bandit_rows()
	_test_chiefs()
	_test_lone_guard()
	_test_named_struck_fights()
	_test_ambush_choice()
	_test_band_robbers()
	_test_old_wolf()
	_test_old_wolf_lair()
	_test_apex_heal_fighters()
	_test_watch_wave()
	var bank_boar_was := Wanderers.BANK_BOAR
	Wanderers.BANK_BOAR = false  # 805 amended (12)'s rows, the flag off (983's own rows, _test_bank_boar, test it on).
	_test_wanderers()
	Wanderers.BANK_BOAR = bank_boar_was
	_test_bank_boar()
	_test_hill_cat()
	_test_raid_takes()
	_test_noticing()
	_test_senses()
	_test_crouch()
	_test_wild_kinds()
	_test_kind_words()
	_test_wild_prey()
	_test_wild_ears()
	_test_clank()
	_test_band_stands()
	_test_wild_shot_near()
	_test_far_pace()
	_test_strike_cells()
	_test_strike_reach()
	_test_rout_way_out()
	_test_named()
	_test_band()
	_test_wild_scent()
	_test_din()
	_test_din_band()
	_test_wild_boar()
	_test_wild_wolf()
	_test_wild_remains()
	_test_kobold_dagger_and_pick()
	_test_herd_hunt()
	_test_herd_sleeps()
	_test_wolf_den()
	_test_lead_occupied()
	_test_raid_townsfolk()
	_test_sides_on_sight()
	_test_homeward()
	_test_room_guard()
	_test_struck_answers()
	_test_draugr()
	_test_draugr_paid()
	_test_ossuary_sealed()
	_test_fight_data()
	_test_fight_panel()
	_test_barrow_layers()
	_test_draugr_mind()
	_test_draugr_waves()
	_test_hall_waits()
	_test_room_leash()
	_test_two_zones_charge()
	_test_charging()
	_test_threatens()
	_test_quieter()
	_test_wolf_pack_bold()
	_test_balance_wolves()
	_test_deer_hunted()
	_test_archer()
	_test_archer_hold()
	_test_worn_bundles()
	_test_shield()
	_test_monster_bash()
	_test_shield_recoil()
	_test_lowered_shield()
	_test_bash_told()
	_test_sword_beats_guard()
	_test_monster_wind_up()
	_test_meets_wind_up()
	_test_bane_and_grudge()
	_test_boar_turns()
	_test_pick_up()
	_test_art_slots()

	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_temper() -> void:
	print("\n== each monster its own manner, from its name; a kind its own body ==")
	var e := _build(["#######", "#iibm.#", "#.....#", "#######"])
	var imps: Array = e["i"]
	var a: Monster = imps[0]
	var b: Monster = imps[1]
	var manner := func(m: Monster) -> Array:
		return [snappedf(m.move_ticks, 0.001), m.attack_ticks, m.reaction_ticks, snappedf(m.boldness, 0.001), snappedf(m.pause_chance, 0.001)]
	_check(manner.call(a) != manner.call(b), "two imps differ (%s, %s)" % [manner.call(a), manner.call(b)])
	_check(a.tactic == Monster.Tactic.DART and absf(a.move_ticks - 4.0) <= 4.0 * Monster.PACE_SPREAD + 0.001
			and absi(a.attack_ticks - 10) <= Monster.COOLDOWN_SPREAD, "an imp darts, near the imp's pace and cooldown")
	var first: Array = manner.call(a)
	var again := _build(["#######", "#iibm.#", "#.....#", "#######"])
	_check(manner.call(again["i"][0]) == first, "the same imp (by name) the same each time it is made")
	var brute: Monster = again["b"][0]
	_check(brute.tactic == Monster.Tactic.HEAVY and brute.attack_damage == 2 and absf(brute.move_ticks - 5.0) <= 5.0 * Monster.PACE_SPREAD + 0.001,
			"a brute plods (%.2f) and hits for 2" % brute.move_ticks)
	var plain: Monster = again["m"][0]
	_check(plain.tactic == Monster.Tactic.PLAIN and plain.move_ticks == 4.0 and plain.attack_ticks == 10 and plain.reaction_ticks == 0,
			"a monster of no kind is as monsters were")


func _test_surround() -> void:
	print("\n== a pack surrounds its target, each to its own tile, rather than queueing ==")
	var e := _build([
		"###########",
		"#.........#",
		"#.........#",
		"#....P....#",
		"#.........#",
		"#.........#",
		"#bbbb.....#",
		"###########",
	])
	var player: GridEntity = e["P"][0]
	for brute: Monster in e["b"]:
		_bold(brute)
	var most := 0
	var sides := {}
	for i in 80:
		World.step()
		var beside := 0
		for imp: Monster in e["b"]:
			if World.are_adjacent(imp.tile, player.tile):
				beside += 1
				sides[imp.tile - player.tile] = true
		most = maxi(most, beside)
	_check(most == 4, "all four reach it at once (at most %d beside it)" % most)
	_check(sides.size() >= 4, "from all round it (%d sides)" % sides.size())


func _test_dart() -> void:
	print("\n== an imp darts in, strikes, darts out while it cools down, and comes back ==")
	var e := _build(["#########", "#.......#", "#..Pi...#", "#.......#", "#########"])
	var player: GridEntity = e["P"][0]
	var imp: Monster = e["i"][0]
	_bold(imp)
	var distances: Array[int] = []
	for i in 40:
		World.step()
		distances.append(World.distance(imp.tile, player.tile))
	var blows := _damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == imp).size()
	var struck := _damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == imp).map(func(d: Dictionary) -> int: return d["tick"])
	var first_out := distances.find(2, 1)
	_check(not struck.is_empty() and first_out - (int(struck[0]) - 1) >= Monster.DART_AFTER_TICKS,
			"its blow played out before it goes (struck on tick %s, out on %d)" % [struck[0] if not struck.is_empty() else "-", first_out + 1])
	var out := distances.find(2)
	var back := distances.find(1, maxi(out, 0))
	_check(blows >= 2, "it strikes again and again (%d blows)" % blows)
	_check(out > 0 and back > out, "out of reach between blows (%s)" % [distances])


func _test_windup() -> void:
	print("\n== a brute winds up its blow: it lands on whoever is still in reach ==")
	var e := _build(["#########", "#.......#", "#..Pb...#", "#.......#", "#########"])
	var player: GridEntity = e["P"][0]
	var brute: Monster = e["b"][0]
	_bold(brute)
	var wound := []
	brute.winding.connect(func(direction: Vector2i, ticks: int) -> void: wound.append([World.tick, direction, ticks]))
	World.step()
	_check(wound.size() == 1 and _damage_log.is_empty(), "it winds up (%s), nothing yet" % [wound])
	for i in Monster.WINDUP_TICKS:
		World.step()
	var landed := _damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == brute and d["cause"] == &"attack")
	_check(landed.size() == 1 and int(landed[0]["amount"]) == 2 and int(landed[0]["tick"]) - int(wound[0][0]) == Monster.WINDUP_TICKS,
			"and %d ticks on it lands, for 2 (%s)" % [Monster.WINDUP_TICKS, landed])

	# Its target gone for good before the blow lands (a player who left),
	# another in sight: it swings at the air where the first stood, no error.
	e = _build(["#########", "#.......#", "#..Pb..P#", "#.......#", "#########"])
	brute = e["b"][0]
	_bold(brute)
	var air := []
	brute.swung.connect(func(direction: Vector2i) -> void: air.append(direction))
	World.step()
	var gone: GridEntity = e["P"][0]
	World.despawn(gone)
	gone.free()
	for i in Monster.WINDUP_TICKS:
		World.step()
	_check(air.size() == 1 and brute._windup.is_empty(), "its target freed while it winds up: it swings at the air (%s)" % [air])

	e = _build(["#########", "#.......#", "#..Pb...#", "#.......#", "#########"])
	player = e["P"][0]
	brute = e["b"][0]
	_bold(brute)
	var swings := []
	brute.swung.connect(func(direction: Vector2i) -> void: swings.append(direction))
	World.step()
	for i in Monster.WINDUP_TICKS:
		if i < 3:
			World.free_input(player, Vector2(-1, 0), World.TICK_DT)  # A step back, out of its reach (699).
		World.step()
	_check(_damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == brute).is_empty() and swings.size() == 1,
			"stepped out of reach in time: a whiff (%d swings, player at %s)" % [swings.size(), player.tile])

	e = _build(["#########", "#.......#", "#..Pb...#", "#.......#", "#########"])
	player = e["P"][0]
	brute = e["b"][0]
	_bold(brute)
	World.step()
	World.order_shove(player, brute)
	for i in Monster.WINDUP_TICKS:
		World.step()
	_check(_damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == brute and d["cause"] == &"attack").is_empty(),
			"shoved off its feet mid wind-up: no blow (brute at %s)" % brute.tile)


func _test_charge() -> void:
	print("\n== a brute charges the last few tiles ==")
	var e := _build(["##############", "#P..........b#", "##############"])
	var brute: Monster = e["b"][0]
	_bold(brute)
	var pace := brute.move_ticks
	var charged := -1
	for i in 60:
		World.step()
		if brute.move_ticks < pace and charged < 0:
			charged = World.distance(brute.tile, e["P"][0].tile)
	_check(charged > 1 and charged <= Monster.CHARGE_RANGE, "far off it plods (%.2f); %d tiles off it charges" % [pace, charged])


func _test_flank() -> void:
	print("\n== a sneak works round to its target's back, and stabs harder there ==")
	var e := _build(["#########", "#.......#", "#...Ps..#", "#.......#", "#########"])
	var player: GridEntity = e["P"][0]
	var sneak: Monster = e["s"][0]
	_bold(sneak)
	player.facing = Vector2i(1, 0)  # Facing it.
	for i in 30:
		World.step()
		if not _damage_log.is_empty():
			break
	var blow: Dictionary = _damage_log[0] if not _damage_log.is_empty() else {}
	var from := sneak.tile - player.tile
	_check(not blow.is_empty() and Vector2(from).dot(Vector2(player.facing)) <= 0.0,
			"it strikes from its side or back (%s), not its front" % from)
	_check(not blow.is_empty() and int(blow["amount"]) == (2 if Vector2(from).dot(Vector2(player.facing)) < 0.0 else 1),
			"for %s (behind: 2)" % blow.get("amount"))


func _test_hold_back() -> void:
	print("
== a timid monster waits until another is at its target ==")
	var e := _build(["##########", "#........#", "#P...i...#", "#........#", "#........#", "##########"])
	var player: GridEntity = e["P"][0]
	var timid: Monster = e["i"][0]
	_bold(timid)
	timid.boldness = 0.0
	timid.temper = Monster.Temper.CAUTIOUS  # Waits for one other at its target.
	for i in 40:
		World.step()
	_check(World.distance(timid.tile, player.tile) >= 2 and World.distance(timid.tile, player.tile) <= Monster.HOLD_BACK_RANGE,
			"alone, it hangs back (%d tiles off)" % World.distance(timid.tile, player.tile))
	# Another comes (one there from the start would hear the standoff and
	# come to it: an occupied lead is walked to its side).
	var other := EntityFactory.build(SPECS["i"].merged({"name": "Imp2"})) as Monster
	_room.add_child(other)
	World.spawn(other, Vector2i(8, 4))
	_bold(other)
	other.sight_range = 12
	var joined := false
	for i in 60:
		World.step()
		if World.are_adjacent(timid.tile, player.tile):
			joined = true
	_check(joined, "with another at it, it joins in")


func _test_dread() -> void:
	print("\n== a dread weapon: cowards count its holder as two, the cautious wait for two and break sooner ==")
	var e := _build(["##########", "#........#", "#P...i...#", "#........#", "#........#", "##########"])
	var player: GridEntity = e["P"][0]
	var imp: Monster = e["i"][0]
	_bold(imp)
	imp.target = player
	imp.temper = Monster.Temper.CAUTIOUS
	imp.hp = int(imp.max_hp * 0.45)
	_check(imp._others_needed() == 1 and not imp._should_flee(), "a plain foe: the cautious wait for one, hold at 45% hp")
	var sword := World.items.mint("sword", "built", "test")
	World.put_item(player, player, Player.RIGHT_HAND, sword)
	World.items.set_name(sword, {"form": "holder_possessive", "holder": "Ash", "made_step": 0, "text": "Ash's sword"}, "dread")
	_check(World.holder_dread(player), "the player is dreaded")
	_check(imp._others_needed() == 2 and imp._should_flee(), "a dread holder: the cautious wait for two, break at 45% hp")
	imp.temper = Monster.Temper.BOLD
	_check(imp._others_needed() == 1 and not imp._should_flee(), "the bold take no notice")
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	var e1 := _build(["#######", "#P.i..#", "#######"])
	player = e1["P"][0]
	imp = e1["i"][0]
	_bold(imp)
	imp.target = player
	imp.temper = Monster.Temper.COWARDLY
	_check(not imp._should_flee(), "a coward alone against one plain foe stands")
	sword = World.items.mint("sword", "built", "test")
	World.put_item(player, player, Player.RIGHT_HAND, sword)
	World.items.set_name(sword, {"form": "holder_possessive", "holder": "Ash", "made_step": 0, "text": "Ash's sword"}, "dread")
	var whole_dread := imp._should_flee()
	imp.hp = imp.max_hp - 1
	_check(not whole_dread and imp._should_flee(), "against a dread holder it breaks once hurt, not at the sight (989 amended (e)) (whole %s)" % whole_dread)
	imp.hp = imp.max_hp
	var wolf := Animal.new()
	wolf.temper = Monster.Temper.CAUTIOUS
	wolf.target = player
	_check(not wolf._dreads_target(), "a wolf (cautious by its row) takes no notice")
	wolf.free()
	# Holding back: a cautious one bolder than HOLD_BACK_BELOW comes on
	# alone, but not at a dread holder.
	var e2 := _build(["##########", "#........#", "#P...i...#", "#........#", "#........#", "##########"])
	player = e2["P"][0]
	imp = e2["i"][0]
	_bold(imp)
	imp.temper = Monster.Temper.CAUTIOUS
	imp.boldness = 0.5
	sword = World.items.mint("sword", "built", "test")
	World.put_item(player, player, Player.RIGHT_HAND, sword)
	World.items.set_name(sword, {"form": "holder_possessive", "holder": "Ash", "made_step": 0, "text": "Ash's sword"}, "dread")
	for i in 40:
		World.step()
	_check(World.distance(imp.tile, player.tile) >= 2 and World.distance(imp.tile, player.tile) <= Monster.HOLD_BACK_RANGE,
			"a bold-enough cautious one hangs back from a dread holder (%d tiles off)" % World.distance(imp.tile, player.tile))
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	var closed := false
	for i in 30:
		World.step()
		if World.are_adjacent(imp.tile, player.tile):
			closed = true
	_check(closed, "the sword gone, it comes on")


func _test_quarry_gone() -> void:
	print("\n== hunting past its leash a quarry since gone, it gives up and goes back ==")
	var e := _build(["##########", "#....i...#", "##########"])
	var imp: Monster = e["i"][0]
	_bold(imp)
	var gone := GridEntity.new()
	imp._quarry = gone
	gone.free()
	imp.alert = Monster.Alert.HUNTING
	imp._alert_until = World.tick + 100
	imp._post = imp.tile + Vector2i(imp.leash + 5, 0)
	imp._alert_tick()
	_check(imp.alert == Monster.Alert.IDLE and imp._returning, "calm and going back (alert %d)" % imp.alert)


func _test_reaction() -> void:
	print("\n== a slow one takes a moment to act on what it sees ==")
	var e := _build(["##########", "#P.....i.#", "##########"])
	var imp: Monster = e["i"][0]
	_bold(imp)
	imp.reaction_ticks = 5
	var from := imp.tile
	for i in 5:
		World.step()
	_check(imp.tile == from, "five ticks sizing it up")
	for i in 3:
		World.step()
	_check(imp.tile != from, "then it comes")


func _test_kind_saved() -> void:
	print("\n== a monster's kind is saved with it (for one that is no level entity) ==")
	var e := _build(["######", "#b.s.#", "######"])
	var saving: Array[GridEntity] = []
	saving.append_array(e["b"] + e["s"])
	var entries := Snapshot._entries(saving)
	_check(entries.size() == 2 and entries[0].get("kind") == "brute" and entries[1].get("kind") == "sneak", "saved: %s" % [entries.map(func(x: Dictionary) -> Variant: return x.get("kind"))])
	var parsed := Snapshot._parse_entry(JSON.parse_string(JSON.stringify(entries[0])))
	_check(parsed["spec"].get("kind") == "brute", "and loaded")


func _test_facing() -> void:
	print("\n== a monster's facing: its level entry's, or one of its own; saved and synced ==")
	var config := {"entities": [
		{"at": [2, 1], "facing": [1, -1], "idle": {"mode": "patrol", "route": [[2, 1], [5, 1]], "loop": false}},
		{"at": [4, 1], "idle": "nonsense"},
	]}
	var markers := {Vector2i(2, 1): "monster_brute", Vector2i(4, 1): "monster_imp"}
	var layout := Level.image_from_rows(["#############", "#.#.#.#.#.#.#", "#############"], markers)
	Level.register("facing_test", layout, null, config)
	var level := Level.load_level("facing_test")
	Level.unregister("facing_test")
	var specs: Array = level["entities"]
	var brute: Dictionary = specs[0]
	var imp: Dictionary = specs[1]
	_check(brute.get("facing") == Vector2i(1, -1) and brute.get("home") == Vector2i(2, 1),
			"level.json's facing and the home tile in the spec (%s, %s)" % [brute.get("facing"), brute.get("home")])
	_check(brute.get("idle", {}).get("mode") == "patrol" and brute["idle"].get("route") == [Vector2i(2, 1), Vector2i(5, 1)]
			and brute["idle"].get("loop") == false, "and its idling, route and all (%s)" % [brute.get("idle")])
	_check(not imp.has("idle") and (level["warnings"] as Array).any(func(w: String) -> bool: return "unknown idle mode" in w),
			"an unknown idle mode is warned of and left out")
	var e := _build(["#######", "#b.i.i#", "#######"], {"b": {"facing": Vector2i(1, -1)}})
	var set_one: Monster = e["b"][0]
	_check(set_one.facing == Vector2i(1, -1) and set_one.home_facing == Vector2i(1, -1), "spawned facing it (%s)" % set_one.facing)
	var own: Array = e["i"].map(func(m: Monster) -> Vector2i: return m.facing)
	var entries := Snapshot._entries([set_one] as Array[GridEntity])
	var parsed := Snapshot._parse_entry(JSON.parse_string(JSON.stringify(entries[0])))
	_check(parsed["facing"] == Vector2i(1, -1), "saved and loaded with it (%s)" % parsed["facing"])
	var again := _build(["#######", "#b.i.i#", "#######"])
	_check(again["i"].map(func(m: Monster) -> Vector2i: return m.facing) == own and own.all(func(f: Vector2i) -> bool: return f in Monster.AROUND),
			"none set: one of its own, the same each time (%s)" % [own])
	var config_ok := false
	for node in again["b"][0].find_children("*", "MultiplayerSynchronizer", true, false):
		var replication := (node as MultiplayerSynchronizer).replication_config
		config_ok = replication.has_property(NodePath(".:facing")) and replication.property_get_spawn(NodePath(".:facing")) \
				and replication.has_property(NodePath(".:pose")) and replication.has_property(NodePath(".:raised")) \
				and replication.has_property(NodePath(".:raised_tick")) and replication.has_property(NodePath(".:hands")) \
				and replication.property_get_spawn(NodePath(".:hands")) and not replication.has_property(NodePath(".:slots"))
	_check(config_ok, "replicated to every peer, from its spawn on (facing, its pose, its bow drawn or guard up and since when, its hands but not its pack)")


func _test_guard() -> void:
	print("\n== guard: stays put, faces its way, glances aside now and then and back ==")
	var e := _build(["#######", "#.....#", "#..b..#", "#.....#", "#######"], {"b": {"facing": Vector2i(1, 0)}})
	var brute: Monster = e["b"][0]
	var home := brute.tile
	var turns := {}
	var moved := false
	var back := 0
	for i in 400:
		World.step()
		moved = moved or brute.tile != home
		if brute.facing != Vector2i(1, 0):
			turns[brute.facing] = true
		elif not turns.is_empty():
			back += 1
	var steps := turns.keys().map(func(f: Vector2i) -> int: return absi(Monster.AROUND.find(f) - Monster.AROUND.find(Vector2i(1, 0))))
	_check(not moved, "never off its tile")
	_check(turns.size() >= 2 and steps.all(func(s: int) -> bool: return s >= 1 and s <= Monster.GLANCE_STEPS_MAX),
			"glances either way, no more than 90 degrees (%s)" % [turns.keys()])
	_check(back > 0, "and turns back to its way between")


func _test_wander() -> void:
	print("\n== wander: strolls to spots near home, pausing between ==")
	var e := _build(["###########", "#.........#", "#.........#", "#....i....#", "#.........#", "#.........#", "###########"])
	var imp: Monster = e["i"][0]
	var home := imp.tile
	var spots := {}
	var furthest := 0
	var still := 0
	var longest_still := 0
	var last := imp.tile
	for i in 600:
		World.step()
		furthest = maxi(furthest, World.distance(home, imp.tile))
		spots[imp.tile] = true
		still = still + 1 if imp.tile == last else 0
		longest_still = maxi(longest_still, still)
		last = imp.tile
	_check(spots.size() >= 6, "about the place (%d tiles stood on)" % spots.size())
	_check(furthest <= Monster.WANDER_RADIUS, "never more than %d from home (%d)" % [Monster.WANDER_RADIUS, furthest])
	_check(longest_still >= Monster.WANDER_PAUSE_TICKS.x, "pausing between (%d ticks at most in one spot)" % longest_still)


func _test_patrol() -> void:
	print("\n== patrol: waypoint to waypoint, a pause at each; a loop, or back and forth ==")
	var room: Array[String] = ["#########", "#.......#", "#s......#", "#.......#", "#########"]
	var route: Array[Vector2i] = [Vector2i(1, 1), Vector2i(7, 1), Vector2i(7, 3)]
	for loop: bool in [true, false]:
		var e := _build(room, {"s": {"idle": {"mode": "patrol", "route": route, "loop": loop}}})
		var sneak: Monster = e["s"][0]
		var visits: Array[Vector2i] = []
		var paused := 0
		var still := 0
		for i in 900:
			World.step()
			if sneak.tile in route and (visits.is_empty() or visits.back() != sneak.tile):
				visits.append(sneak.tile)
			still = still + 1 if sneak.tile in route else 0
			paused = maxi(paused, still)
		var expect := [route[0], route[1], route[2], route[0], route[1]] if loop \
				else [route[0], route[1], route[2], route[1], route[0]]
		_check(visits.slice(0, 5) == expect, "%s: %s" % ["a loop" if loop else "back and forth", visits.slice(0, 6)])
		_check(paused >= Monster.PATROL_PAUSE_TICKS.x, "a pause at each (%d ticks)" % paused)
	var e := _build(["###########", "#.........#", "#.........#", "#....s....#", "#.........#", "#.........#", "###########"])
	var sneak: Monster = e["s"][0]
	var stood := {}
	for i in 900:
		World.step()
		if sneak.tile in sneak.route:
			stood[sneak.tile] = true
	_check(sneak.route.size() >= 3 and stood.size() == sneak.route.size(),
			"a sneak with no route set walks a short loop of its own (%s, all %d stood on)" % [sneak.route, stood.size()])


func _test_gather() -> void:
	print("\n== gather: round a point, each in a place of its own, facing it ==")
	var point := Vector2i(5, 3)
	var e := _build(["###########", "#.........#", "#.........#", "#....~....#", "#.........#", "#iiii.....#", "###########"],
			{"i": {"idle": {"mode": "gather", "point": point}}})
	for i in 300:
		World.step()
	var imps: Array = e["i"]
	var places := imps.map(func(m: Monster) -> Vector2i: return m.tile)
	var near := imps.all(func(m: Monster) -> bool: return World.distance(m.tile, point) <= Monster.GATHER_RADIUS and m.tile != point)
	var facing_it := imps.all(func(m: Monster) -> bool:
		var toward := point - m.tile
		return m.facing == Vector2i(signi(toward.x), signi(toward.y)))
	_check(near, "all round it, none in the fire (%s)" % [places])
	_check(_set_of(places).size() == places.size(), "each its own place")
	_check(facing_it, "facing it (%s)" % [imps.map(func(m: Monster) -> Vector2i: return m.facing)])
	var poses := imps.map(func(m: Monster) -> int: return m.pose)
	_check(poses.all(func(p: int) -> bool: return p == Monster.Pose.SIT or p == Monster.Pose.STAND), "sitting or standing (%s)" % [poses])


func _test_idle_pace() -> void:
	print("\n== idling it walks slower than it chases ==")
	var e := _build(["#############", "#...........#", "#.i.........#", "#...........#", "#############"])
	var imp: Monster = e["i"][0]
	_bold(imp)
	imp.sight_range = 0
	for i in 40:
		World.step()
	var idling := imp.move_ticks
	imp.sight_range = 12
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(10, 2)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(10, 2))
	for i in 3:
		World.step()
	_check(idling > imp.move_ticks * 1.4, "a step %.2f ticks idling, %.2f chasing" % [idling, imp.move_ticks])


func _test_home_after_a_fight() -> void:
	print("\n== after a fight it walks back home and goes on as before ==")
	var e := _build(["#############", "#...........#", "#.b.........#", "#...........#", "#############"], {"b": {"facing": Vector2i(0, 1)}})
	var brute: Monster = e["b"][0]
	_bold(brute)
	var home := brute.tile
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(8, 2)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(8, 2))
	var left := false
	for i in 80:
		World.step()
		left = left or World.distance(brute.tile, home) >= 3
	_check(left and brute.target == player, "it goes for whoever it sees (at %s)" % brute.tile)
	World.despawn(player)
	var back_at := -1
	for i in 300:
		World.step()
		if brute.tile == home and back_at < 0:
			back_at = i
	_check(back_at >= 0, "home again (%d ticks on)" % back_at)
	_check(brute.facing == brute.home_facing or brute._glancing, "facing its way again (%s)" % brute.facing)
	var e2 := _build(["#########", "#.......#", "#...s...#", "#########"],
			{"s": {"idle": {"mode": "patrol", "route": [Vector2i(1, 1), Vector2i(7, 1)], "loop": true}}})
	var sneak: Monster = e2["s"][0]
	sneak._returning = true
	var on_route := false
	for i in 300:
		World.step()
		on_route = on_route or sneak.tile in sneak.route
	_check(on_route and not sneak._returning, "a patrol takes up its route again")


func _set_of(values: Array) -> Dictionary:
	var out := {}
	for value: Variant in values:
		out[value] = true
	return out


## No hanging back, no pause, no delay: what a test is after, at once.
func _bold(monster: Monster) -> void:
	monster.boldness = 1.0
	monster.temper = Monster.Temper.BOLD
	monster.pause_chance = 0.0
	monster.reaction_ticks = 0
	monster.sight_range = 12
	monster.senses.cone_cos = -1.0  # All round: these test how it fights, not what it sees.


## [param extra]: per symbol, more for its spawn spec ({"b": {"facing": ...}}).
func _test_roster() -> void:
	print("\n== what a monster looks for: the zone's players and companions, its monsters, kept up ==")
	var e := _build(["#######", "#PicmP#", "#.....#", "#######"])
	var players: Array = e["P"]
	var imp: Monster = e["i"][0]
	var other: Monster = e["m"][0]
	_check(World.sought() == players, "the players, in id order (%s)" % [World.sought()])
	_check(World.monsters() == [other, imp], "the monsters, in id order (spawned m then i), not the crate (%s)" % [World.monsters()])
	World.despawn(imp)
	_check(World.monsters() == [other], "a monster gone is gone from them (%s)" % [World.monsters()])
	var late := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "Late", "tile": Vector2i(1, 2)})
	_room.add_child(late)
	World.spawn(late, Vector2i(1, 2))
	_check(World.monsters() == [other, late], "a monster come is in them (%s)" % [World.monsters()])
	var elsewhere := World.add_zone("roster_elsewhere")
	var was := World.enter(elsewhere)
	_check(World.sought().is_empty() and World.monsters().is_empty(), "another zone has its own: none here")
	World.enter(was)
	_check(World.sought() == players and World.monsters() == [other, late], "and back, this zone's again")
	World.zones.erase("roster_elsewhere")


## A long hall: the player at one end, an imp NEAR (out of sight), one MID
## and one FAR from it (World.Tier).
func _tier_hall() -> Dictionary:
	var floor := ".".repeat(78)
	return _build(["#".repeat(80), "#" + floor + "#", "#P" + ".".repeat(9) + "i" + ".".repeat(34) + "i"
			+ ".".repeat(29) + "i" + "...#", "#" + floor + "#", "#".repeat(80)])


func _test_tiers() -> void:
	print("\n== far from everyone a monster thinks less often, or not at all ==")
	var e := _tier_hall()
	var player: Player = e["P"][0]
	var imps: Array = e["i"]
	var near: Monster = imps[0]
	var mid: Monster = imps[1]
	var far: Monster = imps[2]
	var homes: Array = imps.map(func(m: Monster) -> Vector2i: return m.tile)
	World.step()
	var woke_at := World.tick
	_check(near._idle_from == woke_at + near.id % World.WAKE_SPREAD_TICKS and mid._idle_from >= woke_at
			and mid._idle_from < woke_at + World.WAKE_SPREAD_TICKS + World.TIER_EVERY_TICKS and far._idle_from == 0,
			"woken by someone near, each idles from a moment of its own (%d, %d after %d); the far one is not woken" % [
			near._idle_from, mid._idle_from, woke_at])
	var moved := [0, 0, 0]
	var thought := [0, 0, 0]
	var origins := World._tier_origins()
	for i in 400:
		for j in 3:
			if World._thinks(imps[j], origins):
				thought[j] += 1
		World.step()
		origins = World._tier_origins()
		for j in 3:
			moved[j] = maxi(moved[j], World.distance(homes[j], imps[j].tile))
	_check(not near.beyond_view and mid.beyond_view, "beyond %d tiles of everyone (the mid one at %d), on nobody's screen" % [
			World.VIEW_TILES, World.distance(mid.tile, player.tile)])
	_check([near.tier, mid.tier, far.tier] == [World.Tier.NEAR, World.Tier.MID, World.Tier.FAR],
			"near, mid and far by distance (%s)" % [[near.tier, mid.tier, far.tier]])
	_check(thought[0] == 400 and absi(thought[1] * World.MID_EVERY_TICKS - 400) <= World.MID_EVERY_TICKS and thought[2] == 0,
			"near thinks every tick, mid one in %d, far never (%s)" % [World.MID_EVERY_TICKS, thought])
	_check(moved[0] > 0 and moved[1] > 0 and moved[2] == 0, "near and mid wander, far stands (%s)" % [moved])
	far.target = player
	_check(World._tier(far, origins) == World.Tier.NEAR, "one in a fight thinks every tick, however far")
	far.target = null
	far.tier_tick = -1  # Looked at again at once, not on its next turn.
	World.despawn(player)
	_check(World._tier_origins() == origins and World._tier(far, World._tier_origins()) == World.Tier.FAR,
			"the player dead and gone: measured from where they last stood (%s)" % [World._tier_origins()])
	_build(["#####", "#.i.#", "#####"])
	_check(World._tier_origins().is_empty() and World._thinks(World.monsters()[0], []),
			"a room nobody has stood in thinks at the full rate")


func _test_straight_beyond_view() -> void:
	print("\n== on nobody's screen an idler walks only straight; on someone's it finds a way round ==")
	var e := _build(["#######", "#..#..#", "#.i#..#", "#.....#", "#######"])
	var imp: Monster = e["i"][0]
	var goal := Vector2i(4, 2)
	var from := imp.tile
	_check(not imp._idle_step(goal, Monster.IDLE_SEARCH_TILES, true) and imp.tile == from,
			"straight at a wall, out of view: it does not search, it waits (%s)" % [imp.tile])
	imp.next_move_tick = 0
	_check(imp._idle_step(goal, Monster.IDLE_SEARCH_TILES, false) and imp.tile != from,
			"in someone's view: a way round the wall (%s)" % [imp.tile])


func _test_look_skipped_far() -> void:
	print("\n== far beyond its sight it does not look; someone come beside it is seen at once ==")
	var e := _build(["#" + "#".repeat(60) + "#", "#P" + ".".repeat(48) + "m" + ".".repeat(10) + "#", "#" + "#".repeat(60) + "#"])
	var m: Monster = e["m"][0]
	m.sight_range = 7
	m.senses.sight_range = 7
	for i in World.TIER_EVERY_TICKS:
		World.step()
	_check(m.nearest_sought > m.sight_range + Monster.LOOK_MARGIN_TILES and m._nearest_visible_target() == null,
			"the nearest player %d tiles off: nobody to look at" % m.nearest_sought)
	var late := EntityFactory.build({"script": "res://sim/player.gd", "shape": "capsule", "name": "Late", "tile": m.tile + Vector2i(2, 0)})
	_room.add_child(late)
	World.spawn(late, m.tile + Vector2i(2, 0))
	late.protected = false
	_check(m._nearest_visible_target() == late, "a player come two tiles off is seen at once, its measure old or not")


func _test_monsters_write_no_log() -> void:
	print("\n== a fight among monsters writes no log lines: blows on one too heavy to shift, doors they open ==")
	var e := _build(["#########", "#.......#", "#..iPi..#", "#...b...#", "#########"])
	var player: Player = e["P"][0]
	player.mass = 10000.0
	player.max_hp = 100000
	player.hp = player.max_hp
	for m: Monster in e["i"] + e["b"]:
		_bold(m)
	var door := Door.build({"script": "res://sim/door.gd", "name": "Door", "edge": [1, 1, Terrain.EAST],
		"props": {"max_hp": 20, "body_material": GridEntity.BodyMaterial.WOOD}})
	_room.add_child(door)
	var before := World.logged
	for i in 80:
		World.step()
	World.try_toggle_door(e["i"][0], Vector3i(1, 1, Terrain.EAST))
	World._set_door(door, true, e["i"][0])
	var hits := _damage_log.filter(func(d: Dictionary) -> bool: return d["entity"] == player).size()
	# Each blow on the player is one hurt line (544 amended (2)); nothing else.
	_check(hits > 0 and World.logged == before + hits, "%d blows landed on the player, a door opened, %d log lines (one hurt line a blow)" % [hits, World.logged - before])
	World._set_door(door, false, player)
	_check(World.logged == before + hits + 1, "a player shutting it is logged")


func _test_world_tick() -> void:
	print("\n== the world tick moves a far monster on: back where it idles after a fight ==")
	var e := _tier_hall()
	var far: Monster = e["i"][2]
	var near: Monster = e["i"][0]
	var far_home := far.home
	var near_home := near.home
	World.step()
	for m: Monster in [far, near]:
		World._relocate(m, m.home + Vector2i(-2, 1))
		m._returning = true
	World.world_tick()
	_check(far.tile == far_home and not far._returning,
			"the far one has walked home in the time (%s, home %s)" % [far.tile, far_home])
	_check(near.tile == near_home + Vector2i(-2, 1) and near._returning,
			"a near one is left to walk back (%s)" % [near.tile])
	var blocker := EntityFactory.build({"script": "res://sim/pushable.gd", "shape": "cube", "name": "Blocker", "tile": far_home})
	_room.add_child(blocker)
	World._relocate(far, far_home + Vector2i(-2, 1))
	far._returning = true
	World.spawn(blocker, far_home)
	World.world_tick()
	_check(far.tile == far_home + Vector2i(-2, 1) and far._returning, "home taken: it waits for the next")
	World.despawn(blocker)
	for i in World.WORLD_TICK_STEPS:
		World.step()
	_check(far.tile == far_home and not far._returning,
			"the step's own world tick, every %d steps, takes it home once it is free" % World.WORLD_TICK_STEPS)
	# Ten tiles off, and two seconds: only as far as it walks in that time.
	World._relocate(far, far_home + Vector2i(-10, 0))
	far._returning = true
	far._world_tick(2.0)
	var steps := floori(2.0 * World.TICK_RATE / World.step_ticks(far, Vector2i(1, 0)))
	_check(far.tile == far_home + Vector2i(-10 + steps, 0) and far._returning,
			"a short time, a short way: %d steps toward home, to %s" % [steps, far.tile])
	far._world_tick(30.0)
	_check(far.tile == far_home and not far._returning, "and the rest of the way the next time (%s)" % [far.tile])


func _test_plans_per_step() -> void:
	print("\n== a crowd that comes near at once works its patrols out over a few steps ==")
	var rows: Array[String] = ["#".repeat(42)]
	for y in 4:
		rows.append("#" + ("s......." if y % 2 == 0 else "........").repeat(5) + "#")
	rows.append("#" + ".".repeat(40) + "#")
	rows.append("#".repeat(42))
	var e := _build(rows)
	var sneaks: Array = e["s"]
	var planned: Array[int] = []
	for i in 4:
		World.step()
		planned.append(sneaks.filter(func(m: Monster) -> bool: return not m.route.is_empty()).size())
	_check(sneaks.size() == 10 and planned[0] <= World.PLANS_PER_STEP and planned[-1] == sneaks.size(),
			"%d patrols, routes worked out by step: %s (%d a step at most)" % [sneaks.size(), planned, World.PLANS_PER_STEP])


func _test_walk_round_held_ground() -> void:
	print("\n== a far monster walking back does not walk over ground another faction holds ==")
	# A hall with the town's farm across it at x 15 (radius 1: the whole
	# column, and the cells beside its middle), an imp (the goblins') home at x 5, sent back from x 25.
	var floor := "#" + ".".repeat(30) + "#"
	var e := _build(["#".repeat(32), floor, "#" + ".".repeat(24) + "i" + ".".repeat(5) + "#", floor, "#".repeat(32)])
	var imp: Monster = e["i"][0]
	var block_rows: Array[String] = []
	for y in 9:
		block_rows.append(".".repeat(63))
	Level.register("held_hall", Level.image_from_rows(block_rows), null, {"places": {
		"farm": {"at": [15, 2], "kind": "farm", "radius": 1, "holder": "town"}}})
	var names: Array[String] = ["held_hall"]
	var was_holdings := World.holdings
	var was_name := World.zone.name
	World.holdings = Holdings.new(WorldMap.build(names), Factions.read())
	World.zone.name = "held_hall"
	var home := Vector2i(5, 2)
	imp.home = home
	imp._returning = true
	imp._world_tick(60.0)
	_check(imp.tile.x == 16 and not World.held_against(imp).has(imp.tile) and imp._returning,
			"it walks to the edge of the town's farm and stops there (%s)" % [imp.tile])
	World.holdings.take("held_hall/farm", "goblins")
	imp._world_tick(60.0)
	_check(imp.tile == home and not imp._returning, "the goblins take the farm: it is theirs to cross, and it is home (%s)" % [imp.tile])
	World.holdings.take("held_hall/farm", "town")
	World._relocate(imp, Vector2i(15, 2))
	imp._returning = true
	imp._world_tick(60.0)
	_check(imp.tile == Vector2i(15, 2), "standing in the town's ground, it has met them there and does not walk (%s)" % [imp.tile])
	World.holdings = was_holdings
	World.zone.name = was_name


## [param edges]: walls ("#") and doors ("+", each with its Door) at
## positions of the expanded rows (Terrain.expand: the edge east of cell
## (x, y) is at (2x + 1, 2y)).
## [param zone_name]: the zone named so before anything spawns (a level
## registered under it gives its level.json: graves, anchors).
func _build(rows: Array[String], extra := {}, edges := {}, zone_name := "") -> Dictionary:
	World.reset()
	if _room != null:
		_room.free()
	_damage_log.clear()
	_room = Node2D.new()
	add_child(_room)
	var cell_rows: Array[String] = []
	var spawns: Array[Array] = []
	for y in rows.size():
		var cells := ""
		for x in rows[y].length():
			var symbol := rows[y][x]
			if symbol in ["#", ".", "~"]:
				cells += symbol
			else:
				cells += "."
				spawns.append([symbol, Vector2i(x, y)])
		cell_rows.append(cells)
	var expanded := Terrain.expand(cell_rows)
	for at: Vector2i in edges:
		var row := expanded[at.y]
		while row.length() <= at.x:
			row += " "
		expanded[at.y] = row.substr(0, at.x) + str(edges[at]) + row.substr(at.x + 1)
	World.load_terrain(Terrain.parse(expanded))
	if zone_name != "":
		World.zone.name = zone_name
	for at: Vector2i in edges:
		if edges[at] == "+":
			var key := Vector3i((at.x - 1) / 2, at.y / 2, Terrain.EAST) if at.x % 2 == 1 \
					else Vector3i(at.x / 2, (at.y - 1) / 2, Terrain.SOUTH)
			_room.add_child(Door.build({"script": "res://sim/door.gd", "name": "Door%d_%d" % [key.x, key.y],
				"edge": [key.x, key.y, key.z], "props": {"max_hp": 20, "body_material": GridEntity.BodyMaterial.WOOD}}))
	var out := {}
	for symbol: String in SPECS:
		out[symbol] = []
		for spawn in spawns:
			if spawn[0] != symbol:
				continue
			var spec: Dictionary = SPECS[symbol].duplicate(true)
			if spec.has("kind"):
				var kind_props: Dictionary = Level.MONSTER_TYPES[spec["kind"]]
				spec["props"] = kind_props.duplicate()
			spec.merge(extra.get(symbol, {}), true)
			spec["name"] = "%s%d" % [NAMES[symbol], out[symbol].size() + 1]
			spec["tile"] = spawn[1]
			var entity := EntityFactory.build(spec)
			_room.add_child(entity)
			if entity is Monster:
				entity.sight_range = 0  # Stands still unless a test turns it on.
			World.spawn(entity, spawn[1])
			out[symbol].append(entity)
	return out


func _test_cover() -> void:
	print("\n== tall grass hides one still in it; a mover is glimpsed far off, seen near or followed (decision 508) ==")
	Monster.idling = false
	var e := _build(["#############", "#...........#", "#...........#", "#.b.....P...#", "#...........#", "#...........#", "#############"],
			{"b": {"facing": Vector2i(1, 0)}})
	var brute: Monster = e["b"][0]
	var player: GridEntity = e["P"][0]
	brute.sight_range = 7
	var grass: Array[Vector2i] = []
	for x in range(6, 11):
		for y in range(1, 6):
			grass.append(Vector2i(x, y))
	World._load_cover({"tall_grass": grass})
	var d := World.distance(brute.tile, player.tile)
	player.emit_light = 0.0  # No lantern (its own case below).
	player.last_step_tick = World.tick - Senses.STILL_TICKS
	World.step()
	_check(World.cover_at(player.tile) > 0.0 and brute.target == null and not brute.senses.sees(player, d, false),
			"still in the grass %d off, it is not seen, nor kept by one that had it" % d)
	player.last_step_tick = World.tick
	_check(not brute.senses.sees(player, d) and brute.senses.glimpses(player, d),
			"moving in it far off: not seen, but glimpsed (the grass stirs)")
	_check(brute.senses.sees(player, d, false), "but one already following it keeps it while it moves")
	_move_to(player, Vector2i(6, 3))
	player.last_step_tick = World.tick
	_check(not brute.senses.sees(player, 4), "moving 4 off in 0.7 grass, sight 7: still past 7 x 0.3, not seen")
	brute.sight_range = 14
	_check(brute.senses.sees(player, 4), "within its sight x (1 - cover), seen")
	brute.sight_range = 7
	player.last_step_tick = World.tick - Senses.STILL_TICKS
	_move_to(player, Vector2i(3, 3))
	_check(brute.senses.sees(player, 1), "beside it, seen still or not")
	_move_to(player, Vector2i(5, 3))
	_check(brute.senses.sees(player, 3), "out of the grass, seen still")
	_move_to(player, Vector2i(8, 3))
	player.emit_light = Player.LANTERN
	_check(World.light_at(player.tile, false) >= Senses.DARK and not brute.senses.sees(player, d),
			"its lantern lit by day gives nothing away (in the dark it would: Senses.hidden_by_cover)")
	player.last_step_tick = World.tick
	_check(not brute.senses.sees(player, d) and brute.senses.glimpses(player, d), "moving, lantern and all, it is glimpsed")
	player.last_step_tick = World.tick - Senses.STILL_TICKS
	player.emit_light = 0.0
	var companion := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow",
		"props": {"max_hp": 10}}) as Companion
	_room.add_child(companion)
	World.spawn(companion, Vector2i(3, 1))
	companion.facing = Vector2i(1, 0)
	_check(not companion.senses.sees(player), "a companion not hers does not see the still player in the grass")
	companion.keeper = player
	_check(companion.senses.sees(player), "her own player she sees in the grass, still or moving")
	World._load_cover({})


func _test_sight_cone() -> void:
	print("\n== a monster of a kind sees in a cone before it; one of no kind all round ==")
	Monster.idling = false
	var north := {"facing": Vector2i(0, -1)}
	var e := _build(["#######", "#.....#", "#..b..#", "#.....#", "#..P..#", "#.....#", "#######"], {"b": north})
	var brute: Monster = e["b"][0]
	var player: GridEntity = e["P"][0]
	brute.sight_range = 7
	World.step()
	_check(brute.target == null, "facing north, it does not see the player behind it")
	_move_to(player, Vector2i(3, 1))
	World.step()
	_check(brute.target == player, "in front of it, it does (%s)" % [brute.target])
	_move_to(player, Vector2i(3, 5))
	World.step()
	_check(brute.target == player, "and once it has someone it keeps them, behind it or not")
	_check(brute.senses.last_seen(player).get("at") == Vector2i(3, 5), "it remembers where it saw them (%s)" % [brute.senses.last_seen(player)])
	e = _build(["#######", "#.....#", "#..m..#", "#.....#", "#..P..#", "#######"], {"m": north})
	var plain: Monster = e["m"][0]
	plain.sight_range = 7
	World.step()
	_check(plain.target == e["P"][0], "a monster of no kind sees all round, as monsters did")
	e = _build(["#######", "#.....#", "#..b..#", "#..P..#", "#######"], {"b": north})
	(e["b"][0] as Monster).sight_range = 7
	World.step()
	_check((e["b"][0] as Monster).target == e["P"][0], "right behind it, it notices them anyway")
	Monster.idling = true


## A camp's fire lights, never burns (523 amended (2), enemy-ai's case): in
## the dark a cell 2 from it is lit and one 4 off is not; it is no fire
## cell and gives no heat.
func _test_camp_fire_light() -> void:
	print("\n== a camp's fire lights the dark round it and burns nobody ==")
	World.reset()
	var rows: Array[String] = ["###########"]
	for y in 9:
		rows.append("#.........#")
	rows.append("###########")
	var terrain := Terrain.parse(rows)
	var camp := {"kind": "camp", "rect": Rect2i(4, 3, 3, 3), "facing": Vector2i(0, 1)}
	terrain["buildings"] = [camp]
	World.load_terrain(terrain)
	World.fields.ambient = 0.0
	World.fields_changed()
	var fire := Level.camp_fire(camp)
	# A camp laid as a town plot is lit the same (enemy-ai's review): the
	# client draws plot buildings' fires too.
	var plotted := Terrain.parse(rows)
	plotted["plot_buildings"] = [camp]
	var plot_fields := Fields.new()
	plot_fields.load(plotted)
	_check(plot_fields._camp_fires == ([fire] as Array[Vector2i]), "a camp laid as a town plot has its fire lit too")
	_check(Fields.camp_fires_of([camp, {"kind": "hut", "rect": Rect2i(0, 0, 2, 2)}]) == ([fire] as Array[Vector2i]),
		"a camp's fire is a light source, nothing else's (%s)" % fire)
	_check(Senses.is_lit(fire + Vector2i(2, 0)) and not Senses.is_lit(fire + Vector2i(4, 0)),
		"at night a body 2 cells from it is lit (%.2f), 4 off not (%.2f)" % [Senses.light_level(fire + Vector2i(2, 0)), Senses.light_level(fire + Vector2i(4, 0))])
	_check(not World.is_fire(fire) and World.heat_at(fire) == 0.0 and World.heat_at(fire + Vector2i(1, 0)) == 0.0,
		"it is no fire cell and gives no heat: it burns nobody")
	World.fields.ambient = 1.0
	World.fields_changed()


func _test_sight_by_light() -> void:
	print("\n== in the dark it sees only what is lit, or carries a light ==")
	Monster.idling = false
	var e := _build(["#########", "#.......#", "#.......#", "#...b...#", "#.......#", "#########"], {"b": {"facing": Vector2i(0, -1)}})
	World.fields.ambient = 0.0
	World.fields_changed()
	var brute: Monster = e["b"][0]
	brute.sight_range = 7
	var player: Player = EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(4, 1)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 1))
	player.toggle_lantern()
	World.step()
	_check(player.emit_light == 0.0 and brute.target == null, "its lantern covered, in the dark before it: unseen")
	player.toggle_lantern()
	World.step()
	_check(player.emit_light > 0.0 and brute.target == player, "its lantern lit: seen")
	_check(Senses.is_lit(Vector2i(5, 1)), "its lantern lights the cells by it")
	player.toggle_lantern()
	brute.target = null
	var friend: Player = EntityFactory.build(SPECS["P"].merged({"name": "Player2", "tile": Vector2i(2, 1)}))
	_room.add_child(friend)
	World.spawn(friend, Vector2i(2, 1))
	World.step()
	_check(brute.senses.sees(player), "covered, but beside one with a lantern lit: seen")
	friend.toggle_lantern()
	brute.target = null
	World.step()
	_check(brute.target == null, "both covered: neither seen")
	_check(Senses.is_lit(Vector2i(4, 1)) == false, "nothing lights the dark then")
	_check(Senses.light_level(Vector2i(4, 1)) == 0.0 and brute.senses.sees_cell(Vector2i(4, 1), 0.0)
			and not brute.senses.sees_cell(Vector2i(4, 1)), "how light it is there, and a cell seen by a threshold of the asker's")
	World.fields.ambient = 1.0
	World.fields_changed()
	World.step()
	_check(brute.target != null, "in the light, seen covered or not")
	Monster.idling = true


func _test_weather() -> void:
	print("
== outdoors, fog shortens sight and a storm covers noise; not indoors, not a lantern ==")
	Monster.idling = false
	var e := _build(["#########", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", "#...b...#", "#########"],
			{"b": {"facing": Vector2i(0, -1)}})
	var brute: Monster = e["b"][0]
	brute.sight_range = 7
	var player: Player = EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(4, 2)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 2))
	player.toggle_lantern()
	World.step()
	_check(brute.senses.sees(player), "indoors, in the light, five cells off: seen")
	World.fields.outdoor = true
	Weather.overrides = {Level.DEFAULT_REGION: {"kind": "fog", "from": -1000000, "until": 1000000}}
	World.step()
	_check(World.weather_sight_at(brute.tile) < 0.6, "outdoors in fog, sight is cut (%.2f)" % World.weather_sight_at(brute.tile))
	_check(not brute.senses.sees(player) and not brute.senses.sees_cell(player.tile), "in fog, five cells off: unseen, its cell too")
	player.toggle_lantern()
	_check(brute.senses.sees(player), "a lantern in the fog still shows")
	player.toggle_lantern()
	Weather.overrides = {Level.DEFAULT_REGION: {"kind": "storm", "from": -1000000, "until": 1000000}}
	World.step()
	var near := brute.tile + Vector2i(0, -2)
	brute.senses.heard.clear()
	World.noise(near, 3, &"step", player)
	_check(brute.senses.heard.is_empty(), "in a storm a step two cells off is not heard (cover %.2f)" % World.weather_hearing_at(near))
	World.noise(near, 3, &"speech", player)
	_check(not brute.senses.heard.is_empty(), "speech keeps its reach")
	World.fields.outdoor = false
	World.step()
	near = brute.tile + Vector2i(0, -2)
	brute.senses.heard.clear()
	World.noise(near, 3, &"step", player)
	_check(World.weather_hearing_at(near) == 1.0 and not brute.senses.heard.is_empty(),
			"indoors the same storm is nothing: the step is heard")
	Weather.overrides = {}
	Monster.idling = true


func _test_hearing() -> void:
	print("\n== a monster hears steps, turns, and sees who made them ==")
	var e := _build(["#######", "#.....#", "#..b..#", "#.....#", "#.....#", "#..P..#", "#######"], {"b": {"facing": Vector2i(0, -1)}})
	var brute: Monster = e["b"][0]
	var player: GridEntity = e["P"][0]
	brute.sight_range = 7
	World.step()
	_check(brute.target == null, "behind it, unseen")
	var moved := false
	var start := player.tile
	for i in 5:
		if not moved:
			World.free_input(player, Vector2(0, -1), World.TICK_DT)  # Walked free: a cell's claim is a step.
		World.step()
		moved = player.tile != start
	_check(moved and not brute.senses.heard.is_empty() and brute.senses.heard.back()["kind"] == &"step",
			"its step is heard (%s)" % [brute.senses.heard])
	_check(brute.target == player, "it turned to the noise, and saw them (facing %s)" % [brute.facing])
	_check(brute.senses.heard_since(0).back()["source"] == player, "who made it, now it sees them")
	brute.senses.forget()
	_check(brute.senses.heard_since(0).is_empty() and brute.senses.last_seen(player).is_empty(), "forget lets go of all of it")
	_check(Senses.way_toward(Vector2i(0, 0), Vector2i(5, 1)) == Vector2i(1, 0)
			and Senses.way_toward(Vector2i(0, 0), Vector2i(-3, -3)) == Vector2i(-1, -1), "a noise's way is the nearest of the eight")


func _test_noise_reach() -> void:
	print("\n== a noise carries its radius, half that through a wall; words further in capitals ==")
	var e := _build(["#########", "#b..#..b#", "#...#...#", "#...#...#", "#########"])
	var near: Monster = e["b"][0]
	var walled: Monster = e["b"][1]
	World.noise(Vector2i(3, 1), 6, &"test")
	_check(near.senses.heard.size() == 1, "heard in the same room")
	_check(walled.senses.heard.is_empty(), "not through the wall, 4 off (half of 6 is 3)")
	World.noise(Vector2i(3, 1), 10, &"test")
	_check(walled.senses.heard.size() == 1, "a louder one, through the wall")
	World.noise(Vector2i(1, 1), 3, &"test", near)
	_check(near.senses.heard.size() == 2, "its own noise it does not hear")
	_check(Senses.speech_radius("HELP ME") == Senses.NOISE_SHOUT and Senses.speech_radius("Help me") == Senses.NOISE_SPEECH
			and Senses.speech_radius("OK") == Senses.NOISE_SPEECH and Senses.speech_radius("WHO? 123!") == Senses.NOISE_SHOUT,
			"capitals are a shout, a short word is not")
	var sneak: GridEntity = EntityFactory.build(SPECS["s"].merged({"name": "S", "props": Level.MONSTER_TYPES["sneak"]}))
	var player: GridEntity = EntityFactory.build(SPECS["P"].merged({"name": "P"}))
	var heavy: GridEntity = EntityFactory.build(SPECS["c"].merged({"name": "C", "props": {"mass": 200.0}}))
	_check(Senses.step_radius(player) == Senses.NOISE_STEP and Senses.step_radius(sneak) == 2 and Senses.step_radius(heavy) == 4,
			"steps carry by mass: a player's 3, a sneak's 2, a heavy thing's 4")
	for entity: GridEntity in [sneak, player, heavy]:
		entity.free()
	e = _build(["#########", "#b.c....#", "#########"])
	near = e["b"][0]
	World.damage(e["c"][0], 999, null, &"impact")
	_check(not near.senses.heard.is_empty() and near.senses.heard.back()["kind"] == &"break", "a crate smashed is heard: break")


func _test_downed_not_hunted() -> void:
	print("
== its target downed (Mortally Wounded): not lost but fallen; no hunt, back to its idle ==")
	Monster.idling = true
	var e := _build(["##########", "#........#", "#.i......#", "#........#", "#....P...#", "##########"], {"i": {"facing": Vector2i(1, 1)}})
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	World.step()
	_check(imp.target == player and imp.alert == Monster.Alert.FIGHTING, "it sees them: fighting")
	World.lay_downed(player, 300)
	World.step()
	_check(imp.target == null and imp.alert != Monster.Alert.HUNTING and imp.alert != Monster.Alert.FIGHTING,
		"downed: no target, and no hunt over the body (%s)" % Monster.Alert.keys()[imp.alert])
	World.raise_downed(player, player.max_hp)  # World.reset keeps its downed: none left behind.


func _test_hunt() -> void:
	print("\n== out of sight, it hunts: to where it last saw them and on, looks round, gives up, goes back ==")
	Monster.idling = true
	var e := _build(["################", "#.........#....#", "#.i.......#....#", "#.........#....#", "#....P....#....#",
		"################"], {"i": {"facing": Vector2i(1, 1)}})
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	World.step()
	_check(imp.target == player and imp.alert == Monster.Alert.FIGHTING, "it sees them: fighting")
	var home := imp.home
	# They step east twice, then are gone (out of its sight, far off).
	for x in [6, 7]:
		_move_to(player, Vector2i(x, 4))
		World.step()
	_move_to(player, Vector2i(13, 2))  # Into a room it cannot see into.
	World.step()
	_check(imp.alert == Monster.Alert.HUNTING and imp.target == null, "lost from sight: hunting (%s)" % Monster.Alert.keys()[imp.alert])
	_check(imp._lead == Vector2i(9, 4), "making for where it last saw them, and on the way they went (%s)" % imp._lead)
	var lead := imp._lead
	var reached := false
	var faced := {}
	for i in 80:
		World.step()
		reached = reached or imp.tile == lead
		if reached and imp.tile == lead:
			faced[imp.facing] = true
	_check(reached and imp.alert == Monster.Alert.HUNTING, "it gets there, still hunting (at %s)" % imp.tile)
	_check(faced.size() >= 3, "and looks round (%d ways)" % faced.size())
	for i in Monster.HUNT_TICKS + Monster.SUSPICIOUS_TICKS:
		World.step()
	_check(imp.alert == Monster.Alert.IDLE, "in time it gives up (%s)" % Monster.Alert.keys()[imp.alert])
	for i in 80:
		World.step()
	_check(World.distance(imp.tile, home) <= imp.wander_radius, "and goes back home (%s, home %s)" % [imp.tile, home])


func _test_leash() -> void:
	print("\n== too far from where it took up the chase, it gives up, and lets them be a while ==")
	Monster.idling = false
	var e := _build(["##################################", "#i...............................#",
		"#................................#", "#...............................P#", "##################################"],
			{"i": {"facing": Vector2i(1, 0)}})
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	imp.sight_range = 40
	imp.reaction_ticks = 0
	imp.senses.cone_cos = -1.0  # All round: this tests the leash.
	for i in World.MID_EVERY_TICKS:
		World.step()  # Far from the player, it thinks one tick in so many.
	_check(imp.alert == Monster.Alert.FIGHTING and imp._post == Vector2i(1, 1), "fighting, from (1, 1)")
	World._relocate(imp, Vector2i(1 + Monster.LEASH + 1, 1))
	World.step()
	_check(imp.alert == Monster.Alert.IDLE and imp.target == null, "past its leash: it gives up (%s)" % Monster.Alert.keys()[imp.alert])
	World.step()
	_check(imp.target == null, "and does not take them up again, in sight as they are")
	World._relocate(imp, Vector2i(15, 1))  # Walked back (idling is off here).
	for i in World.MID_EVERY_TICKS:
		World.step()
	_check(imp.target == null, "walking back, still not")
	_move_to(player, Vector2i(5, 3))
	for i in World.MID_EVERY_TICKS:
		World.step()
	_check(imp.target == player, "until they come near where it took up the chase")
	e = _build(["##################################", "#i...............................#",
		"#................................#", "#...............................P#", "##################################"],
			{"i": {"facing": Vector2i(1, 0)}})
	imp = e["i"][0]
	imp.sight_range = 40
	imp.reaction_ticks = 0
	imp.senses.cone_cos = -1.0
	for i in World.MID_EVERY_TICKS:
		World.step()
	World._relocate(imp, Vector2i(1 + Monster.LEASH + 1, 1))
	World.step()
	World._relocate(imp, Vector2i(5, 1))
	for i in Monster.GIVE_UP_TICKS + World.MID_EVERY_TICKS:
		World.step()
	_check(imp.target == e["P"][0], "or the while is over")
	Monster.idling = true


func _test_roused() -> void:
	print("\n== a noise sends it to look; a fight, or a blow from one unseen, to hunt; a glimpse to look ==")
	Monster.idling = false
	var e := _build(["##########", "#........#", "#...b....#", "#........#", "#........#", "#.......P#", "##########"],
			{"b": {"facing": Vector2i(0, -1)}})
	var brute: Monster = e["b"][0]
	var player: GridEntity = e["P"][0]
	brute.sight_range = 3
	World.noise(Vector2i(6, 2), Senses.NOISE_DOOR, &"door", null)
	World.step()
	_check(brute.alert == Monster.Alert.SUSPICIOUS and brute._lead == Vector2i(6, 2), "a door: it goes to look (%s, %s)" % [
		Monster.Alert.keys()[brute.alert], brute._lead])
	World.noise(Vector2i(1, 4), Senses.NOISE_FIGHT, &"fight", null)
	World.step()
	_check(brute.alert == Monster.Alert.HUNTING and brute._lead == Vector2i(1, 4), "a fight: it hunts (%s)" % Monster.Alert.keys()[brute.alert])
	e = _build(["#######", "#.b#..#", "#######"], {"b": {"facing": Vector2i(-1, 0)}})
	brute = e["b"][0]
	World.noise(Vector2i(4, 1), Senses.NOISE_FIGHT, &"fight", null)
	World.step()
	_check(brute.senses.heard.back()["muffled"] and brute.alert == Monster.Alert.SUSPICIOUS,
			"a fight heard through a wall: it goes to look, no more (%s)" % Monster.Alert.keys()[brute.alert])
	e = _build(["##########", "#........#", "#...b....#", "#........#", "#........#", "#.......P#", "##########"],
			{"b": {"facing": Vector2i(0, -1)}})
	brute = e["b"][0]
	player = e["P"][0]
	World.noise(brute.tile, Senses.NOISE_FIGHT, &"fight", player)
	World.step()
	_check(brute.alert == Monster.Alert.HUNTING and brute._lead == player.tile and brute._quarry == player,
			"struck by one it does not see: after them (%s)" % brute._lead)
	e = _build(["##########", "#........#", "#...b....#", "#........#", "#........#", "#...P....#", "##########"],
			{"b": {"facing": Vector2i(0, 1)}})
	brute = e["b"][0]
	player = e["P"][0]
	brute.sight_range = 7
	(player as Player).toggle_lantern()
	World.fields.ambient = 0.2
	World.fields_changed()
	World.step()
	_check(brute.target == null and brute.alert == Monster.Alert.SUSPICIOUS and brute._lead == Vector2i(4, 5),
			"dimly lit before it: a glimpse, it goes to look (%s, %s)" % [Monster.Alert.keys()[brute.alert], brute._lead])
	World.fields.ambient = 1.0
	World.fields_changed()
	brute._world_tick(1.0)
	_check(brute.alert == Monster.Alert.IDLE, "the world tick (far off) calms it")
	Monster.idling = true

## Two rooms split between x = 6 and 7, a door at (6, 3) east: the rows,
## and the edges for _build.
const SPLIT: Array[String] = ["##############", "#............#", "#............#", "#............#",
	"#............#", "#............#", "##############"]
const SPLIT_DOOR := Vector3i(6, 3, Terrain.EAST)


func _split_edges() -> Dictionary:
	var edges := {}
	for y in range(1, 6):
		edges[Vector2i(13, y * 2)] = "+" if y == 3 else "#"
	return edges


func _test_door_openers() -> void:
	print("\n== doors: imps and sneaks open them, brutes do not; the way and the world tick's walk know it ==")
	Monster.idling = false
	var rows := SPLIT.duplicate()
	rows[2] = "#.b..........#"
	rows[4] = "#.i..........#"
	var e := _build(rows, {}, _split_edges())
	var brute: Monster = e["b"][0]
	var imp: Monster = e["i"][0]
	var door: Door = World.door_on(SPLIT_DOOR)
	_check(door != null and not door.open, "a shut door between the rooms")
	_check(imp.opens_doors and not brute.opens_doors, "an imp opens doors, a brute does not")
	_check(World.find_path(brute.tile, Vector2i(10, 2), false, null, 400, false, {}, false).is_empty(),
			"no way through a shut door for one that does not open it")
	_check(not World.find_path(imp.tile, Vector2i(10, 4), false, null, 400, false, {}, true).is_empty(),
			"a way through for one that does")
	_check(not World.walk(brute, Vector2i(10, 2), 200.0) and brute.tile.x <= 6, "a brute's world-tick walk stops at the door (%s)" % brute.tile)
	_check(World.walk(imp, Vector2i(10, 4), 200.0) and imp.tile == Vector2i(10, 4), "an imp's goes through (%s)" % imp.tile)
	World._relocate(brute, Vector2i(6, 3))
	World.step()
	_check(not World.try_move(brute, Vector2i(1, 0)) and not door.open, "a brute walking into it does not open it")
	World._relocate(imp, Vector2i(6, 3))
	World.step()
	_check(World.try_move(imp, Vector2i(1, 0)) and door.open, "an idle imp walking into it opens it")
	Monster.idling = true


func _test_hiding() -> void:
	print("\n== behind a shut door, quiet, you can hide; a noise from there brings it in ==")
	Monster.idling = false
	var rows := SPLIT.duplicate()
	rows[3] = "#..i.........#"
	var e := _build(rows, {"i": {"facing": Vector2i(1, 0)}}, _split_edges())
	var imp: Monster = e["i"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	var door: Door = World.door_on(SPLIT_DOOR)
	var player: Player = EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(10, 1)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(10, 1))
	# It saw them in its room, running for the door; then they were gone
	# through it, and it is shut.
	imp.alert = Monster.Alert.FIGHTING
	imp._post = imp.tile
	imp._quarry_from = Vector2i(5, 3)
	imp._quarry_at = Vector2i(6, 3)
	imp._hunt(player)
	_check(imp.alert == Monster.Alert.HUNTING and imp._lead == Vector2i(6, 3),
			"it hunts to where it saw them, this side of the door: no seeing on past it (%s)" % imp._lead)
	var opened := false
	for i in 120:
		World.step()
		opened = opened or door.open
	_check(not opened and World.distance(imp.tile, Vector2i(6, 3)) <= 1, "it comes to the door, and does not open it (at %s)" % imp.tile)
	_check(imp.alert != Monster.Alert.FIGHTING, "it does not find them")
	for i in Monster.HUNT_TICKS + Monster.SUSPICIOUS_TICKS:
		World.step()
		opened = opened or door.open
	_check(not opened and imp.alert == Monster.Alert.IDLE, "and gives up, the door shut (%s)" % Monster.Alert.keys()[imp.alert])
	# Again, and this time a noise behind the door.
	imp._post = imp.tile
	imp.alert = Monster.Alert.FIGHTING
	imp._quarry_from = Vector2i(5, 3)
	imp._quarry_at = Vector2i(6, 3)
	World._relocate(imp, Vector2i(5, 3))
	imp._hunt(player)
	for i in 20:
		World.step()
	World.noise(Vector2i(8, 3), Senses.NOISE_SPEECH, &"speech", player)
	for i in 40:
		World.step()
		opened = opened or door.open
	_check(opened, "a voice behind the door: it opens it and comes in (at %s)" % imp.tile)
	# Seen beyond the door as it shut: after them, fresh, it opens it.
	e = _build(rows, {"i": {"facing": Vector2i(1, 0)}}, _split_edges())
	imp = e["i"][0]
	door = World.door_on(SPLIT_DOOR)
	player = EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(11, 5)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(11, 5))
	imp.alert = Monster.Alert.FIGHTING
	imp._post = imp.tile
	imp._quarry_from = Vector2i(7, 3)
	imp._quarry_at = Vector2i(8, 3)
	imp._hunt(player)
	opened = false
	for i in 60:
		World.step()
		opened = opened or door.open
	_check(opened, "seen beyond it as it shut: it opens it, the hunt fresh (at %s)" % imp.tile)
	Monster.idling = true


func _test_brute_breaks() -> void:
	print("\n== a brute with a reason behind the door breaks it down ==")
	Monster.idling = false
	var rows := SPLIT.duplicate()
	rows[3] = "#....b.......#"
	var e := _build(rows, {"b": {"facing": Vector2i(1, 0)}}, _split_edges())
	var brute: Monster = e["b"][0]
	var door: Door = World.door_on(SPLIT_DOOR)
	World.noise(Vector2i(9, 3), Senses.NOISE_FIGHT * 2, &"fight", null)
	var broke_at := -1
	for i in 120:
		World.step()
		if door.is_broken() and broke_at < 0:
			broke_at = i
	_check(broke_at > 0 and door.state() == "broken", "a fight behind it: it breaks the door down (in %d ticks)" % broke_at)
	_check(brute.tile.x >= 7, "and goes through (at %s)" % brute.tile)
	Monster.idling = true


func _test_locks() -> void:
	print("\n== a locked door opens only for one with its key (World.key_check, the items') ==")
	var rows := SPLIT.duplicate()
	rows[3] = "#...b.P......#"
	var e := _build(rows, {}, _split_edges())
	var player: Player = e["P"][0]
	var listener: Monster = e["b"][0]
	var door: Door = World.door_on(SPLIT_DOOR)
	door.lock = "keep"
	_check(door.state() == "locked", "shut with a lock: locked")
	var by_hand := World.try_toggle_door(player, SPLIT_DOOR)
	var held := player.tile
	for i in 4:
		World.free_input(player, Vector2(1, 0), World.TICK_DT)  # Walking free into it.
		World.step()
	_check(not by_hand and player.tile == held and not door.open,
			"no key: it will not open, by hand or walking into it")
	_check(listener.senses.heard.back()["kind"] == &"door_rattle", "and the rattle is heard")
	var was := World.key_check
	World.key_check = func(entity: GridEntity, lock: String) -> bool: return entity == player and lock == "keep"
	_check(World.try_toggle_door(player, SPLIT_DOOR) and door.open and door.state() == "open", "with the key it opens")
	World.key_check = was
	door.lock = ""
	door.open = false
	_check(door.state() == "closed" and Door.STATES.has("barred"), "unlocked and shut: closed (barred is kept for later)")

func _test_kinds_table() -> void:
	print("\n== a kind is a row of levels/monsters.json: body, tactic, idling, doors, temperaments ==")
	var kinds := Monster.kinds()
	_check(kinds.has("imp") and kinds.has("brute") and kinds.has("sneak"), "imp, brute and sneak are its rows")
	_check(kinds["imp"]["tactic"] == Monster.Tactic.DART and kinds["brute"]["tactic"] == Monster.Tactic.HEAVY
			and kinds["sneak"]["tactic"] == Monster.Tactic.FLANK, "each its tactic, as before")
	_check(Monster.idle_of("imp") == Monster.Idle.WANDER and Monster.idle_of("brute") == Monster.Idle.GUARD
			and Monster.idle_of("sneak") == Monster.Idle.PATROL and Monster.idle_of("nobody") == Monster.Idle.NONE,
			"and its idling, as before")
	_check(Level.MONSTER_TYPES["brute"]["mass"] == 70.0 and Level.MONSTER_TYPES["sneak"]["max_hp"] is int
			and Level.MONSTER_TYPES["brute"]["attack_ticks"] == 14,
			"Level.MONSTER_TYPES is each kind's body (%s)" % [Level.MONSTER_TYPES])
	var e := _build(["#######", "#i.b.s#", "#######"])
	_check(e["i"][0].opens_doors and not e["b"][0].opens_doors and e["b"][0].door_force == 3, "doors from the table")
	_check(Monster.read_kinds("res://levels/nothing_here.json").is_empty(), "a missing table gives no kinds (with a warning)")
	_check(str(kinds["robber"]["person"]).contains("headwear=hood") and str(kinds["imp"]["person"]) == "",
			"a row's person words are kept (the robber's hood), none for an imp")
	_check(kinds["draugr"]["swing_stamina"] == true and kinds["draugr"]["stamina_regen_every"] > 1 and kinds["draugr"]["stamina_regen"] > 0
			and kinds["imp"]["swing_stamina"] == false and kinds["imp"]["stamina_regen_every"] == 1 and kinds["imp"]["stamina_regen"] == 0,
			"and its breath: the draugr pays his swings, %d back every %d ticks; an imp neither" % [kinds["draugr"]["stamina_regen"], kinds["draugr"]["stamina_regen_every"]])
	_check(kinds["draugr"]["blows"].has("battle_axe") and kinds["imp"]["blows"].is_empty(), "and the draugr's own blow with his axe (603 amended); an imp none")
	var robber := EntityFactory.build({"script": Level.MONSTER, "shape": "capsule", "props": {}, "kind": "robber", "name": "Robber", "tile": Vector2i(1, 1)})
	_check(Client3D.person_words(robber) == str(kinds["robber"]["person"]), "so the client draws a robber as a person, not a capsule")
	robber.free()


func _test_temperament() -> void:
	print("\n== each monster a temperament: its level entry's, else its kind's by name ==")
	var e := _build(["#########", "#i.i.i.b#", "#########"], {"b": {"temperament": "cowardly"}})
	var brute: Monster = e["b"][0]
	_check(brute.temper == Monster.Temper.COWARDLY, "a level entry's temperament")
	var span: Vector2 = Monster.BOLDNESS[Monster.Temper.COWARDLY]
	_check(brute.boldness >= span.x and brute.boldness <= span.y, "its boldness within its temperament's (%.2f)" % brute.boldness)
	var first: Array = e["i"].map(func(m: Monster) -> int: return m.temper)
	var again := _build(["#########", "#i.i.i.b#", "#########"])
	_check(again["i"].map(func(m: Monster) -> int: return m.temper) == first, "the same name, the same temperament (%s)" % [first])
	var drawn := {}
	for i in 60:
		var m: Monster = EntityFactory.build(SPECS["b"].merged({"name": "Brute%d" % i, "props": Level.MONSTER_TYPES["brute"]}))
		_room.add_child(m)
		drawn[m.temper] = drawn.get(m.temper, 0) + 1
	_check(not drawn.has(Monster.Temper.COWARDLY) and drawn.get(Monster.Temper.BOLD, 0) > drawn.get(Monster.Temper.CAUTIOUS, 0),
			"brutes are bold more than cautious, never cowardly (%s)" % [drawn])
	e = _build(["#########", "#b......#", "#########"], {"b": {"temperament": "bold"}})
	_check(e["b"][0].leash == roundi(Monster.LEASH * Monster.BOLD_LEASH), "a bold one's leash is longer (%d)" % e["b"][0].leash)


func _test_flee() -> void:
	print("\n== hurt past its temperament's mark it breaks and runs; nobody near, it comes back ==")
	Monster.idling = false
	var e := _build(["##############", "#............#", "#..P.i.......#", "#............#", "##############"],
			{"i": {"temperament": "cowardly", "facing": Vector2i(-1, 0)}})
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	imp.hp = 6  # Under 60% of 12.
	World.step()
	_check(imp.alert != Monster.Alert.FLEEING and imp._at_bay, "a coward at half hp with no place to run stands at bay (989 amended (a)) (%s)" % Monster.Alert.keys()[imp.alert])
	# With a lair (702 amended: its level its home): it breaks for it.
	Level.register("mt_lair", Level.image_from_rows(["..."]), null, {"home_kinds": ["imp"]})
	e = _build(["##############", "#............#", "#..P.i.......#", "#............#", "##############"],
			{"i": {"temperament": "cowardly", "facing": Vector2i(-1, 0)}})
	var was_name := World.zone.name
	World.zone.name = "mt_lair"
	imp = e["i"][0]
	player = e["P"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	imp.hp = 6
	imp.alert = Monster.Alert.SUSPICIOUS  # Its post not where it stands: its lair across the room.
	imp._post = Vector2i(12, 2)
	World.step()
	_check(imp.alert == Monster.Alert.FLEEING and imp.target == null and imp._place == Vector2i(12, 2),
		"with a lair, a coward at half hp sees them and breaks for it (%s, %s)" % [Monster.Alert.keys()[imp.alert], imp._place])
	var hits_before := _damage_log.size()
	for i in 30:
		World.step()
	_check(World.distance(imp.tile, player.tile) > 3, "and runs from them (%d off)" % World.distance(imp.tile, player.tile))
	_check(_damage_log.slice(hits_before).all(func(hit: Dictionary) -> bool: return hit["source"] != imp), "striking no one")
	World.despawn(player)
	for i in Monster.FLEE_TICKS + 10:
		World.step()
	_check(imp.alert != Monster.Alert.FLEEING, "with nobody near it recovers (%s)" % Monster.Alert.keys()[imp.alert])
	World.zone.name = was_name
	Level.unregister("mt_lair")
	e = _build(["##########", "#..P.b...#", "##########"], {"b": {"temperament": "bold", "facing": Vector2i(-1, 0)}})
	var brute: Monster = e["b"][0]
	brute.sight_range = 7
	brute.hp = 4  # A third of 12: over a bold one's 15%.
	World.step()
	_check(brute.alert == Monster.Alert.FIGHTING, "a bold one at a third of its hp fights on")
	Monster.idling = true


func _test_call_and_rout() -> void:
	print("\n== a call brings its side; one breaking breaks the cowards and the hurt ==")
	Monster.idling = false
	var e := _build(["################", "#..............#", "#.P.i..........#", "#..............#", "#..........i...#",
		"################"], {"i": {"temperament": "cautious", "facing": Vector2i(-1, 0)}})
	var caller: Monster = e["i"][0]
	var other: Monster = e["i"][1]
	other.facing = Vector2i(1, 0)  # Looking away.
	caller.sight_range = 7
	caller.reaction_ticks = 0
	var cries: Array[StringName] = []
	caller.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	World.step()
	World.step()
	_check(caller.alert == Monster.Alert.FIGHTING and other.senses.heard.any(func(n: Dictionary) -> bool: return n["kind"] == &"call"),
			"a cautious one that sees someone calls, and its side hears it")
	_check(cries == [&"call"], "and cries out, for views and sound (%s)" % [cries])
	_check(other.alert == Monster.Alert.HUNTING and other._lead == e["P"][0].tile,
			"and comes after whom it fights (%s, %s)" % [Monster.Alert.keys()[other.alert], other._lead])
	# Two near: the coward and the bold one no longer outnumber them (698).
	e = _build(["################", "#..............#", "#.PPi...i...b..#", "#..............#", "################"])
	var breaking: Monster = e["i"][0]
	var coward: Monster = e["i"][1]
	var bold: Monster = e["b"][0]
	coward.temper = Monster.Temper.COWARDLY
	bold.temper = Monster.Temper.BOLD
	var routs: Array[StringName] = []
	breaking.cried.connect(func(kind: StringName) -> void: routs.append(kind))
	breaking._flee(e["P"][0].tile)
	World.step()
	_check(coward.alert != Monster.Alert.FLEEING and coward._at_bay, "one breaking: a coward who hears it, with no place to run, stands at bay (989 amended (a))")
	_check(routs == [&"rout"], "the one breaking cries out (%s)" % [routs])
	_check(bold.alert != Monster.Alert.FLEEING, "a bold one does not")
	bold._world_tick(1.0)
	coward._world_tick(1.0)
	_check(coward.alert == Monster.Alert.IDLE, "the world tick calms a runner too")
	Monster.idling = true

## Moves [param entity] to [param to] at once (a test's hand).
func _move_to(entity: GridEntity, to: Vector2i) -> void:
	World.lay_again(entity, to)


## A raid group's raiders: spawned into the room as a level's are, and a
## town at [param town] (its ground the cells within 1).
func _raid_room(rows: Array[String], town: Vector2i) -> Raids:
	var room := _build(rows)
	World.raids.clear()
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		if not World.spawn(entity, spec["tile"]):
			entity.free()
			return null
		return entity
	var raids := World.raids
	raids.town_cell = func(_town: String, _area: String) -> Vector2i: return town
	raids.on_town = func(_town: String, cell: Vector2i) -> bool: return World.distance(cell, town) <= 1
	return raids


func _test_raid_march() -> void:
	print("\n== a raid group comes in as raiders of its faction, marches on the town, raids it and goes home ==")
	Monster.idling = true
	var raids := _raid_room(["##############################", "#............................#",
		"#............................#", "#............................#", "##############################"], Vector2i(26, 2))
	var arrived: Array[Dictionary] = []
	raids.arrive = func(town: String, group: Dictionary) -> Dictionary:
		arrived.append({"town": town, "group": group})
		return {"repelled": false, "took": {"food": 3, "items": []}, "captives": [{"id": "smith"}]}
	var done: Array[String] = []
	var left: Array[Dictionary] = []
	raids.raid_done.connect(func(id: String, _report: Dictionary) -> void: done.append(id))
	raids.raid_left.connect(func(id: String, strength: float, area: String, cell: Vector2i, carries: Dictionary) -> void:
		left.append({"id": id, "strength": strength, "area": area, "cell": cell, "carries": carries}))
	var count := raids.enter({"id": "g1", "faction": "goblins", "strength": 5.0, "town": "t"}, World.zone.name, Vector2i(2, 2))
	var kinds := {}
	for each in raids.raiders("g1"):
		kinds[each.spawn_spec["kind"]] = true
	_check(count >= 2 and kinds.keys().all(func(k: String) -> bool: return k in ["imp", "brute", "sneak"]),
			"its strength in goblins (%d: %s)" % [count, kinds.keys()])
	_check(is_equal_approx(raids.strength("g1"), 5.0), "their shares are its strength (%.2f)" % raids.strength("g1"))
	for i in 1500:
		World.step()
		if not done.is_empty():
			break
	_check(done == ["g1"] and arrived.size() == 1 and is_equal_approx(float(arrived[0]["group"]["strength"]), 5.0),
			"they reach the town, which is raided with the strength left (%s)" % [arrived])
	for i in 1500:
		World.step()
		if not left.is_empty():
			break
	_check(left.size() == 1 and World.distance(left[0]["cell"], Vector2i(2, 2)) <= Raids.ARRIVE_TILES + 1,
			"and go back the way they came, handed back to maps there (%s)" % [left])
	_check(not left.is_empty() and left[0]["carries"]["captives"] == ["smith"] and is_equal_approx(left[0]["strength"], 5.0),
			"with what they took and their strength")
	_check(raids.ids().is_empty() and World.monsters().is_empty(),
			"and off the map")


func _test_raid_beaten() -> void:
	print("\n== a raid group beaten drops what it carries; a zone gone to sleep hands it back ==")
	Monster.idling = true
	var raids := _raid_room(["##############################", "#............................#",
		"#............................#", "#............................#", "##############################"], Vector2i(26, 2))
	var beaten: Array[Dictionary] = []
	raids.raid_beaten.connect(func(id: String, area: String, cell: Vector2i) -> void:
		beaten.append({"id": id, "area": area, "cell": cell}))
	var sack := World.items.mint("sack", "raid test")
	raids.enter({"id": "g2", "faction": "goblins", "strength": 2.0, "town": "t", "carries": {"items": [sack], "captives": []}},
		World.zone.name, Vector2i(2, 2))
	_check(raids.raiders("g2").size() == 2, "two imps' worth, two raiders (%d)" % raids.raiders("g2").size())
	for i in 20:
		World.step()
	var first := raids.raiders("g2")[0]
	World.damage(first, 999)
	World.step()
	_check(beaten.is_empty() and is_equal_approx(raids.strength("g2"), 1.0), "one falls: half its strength (%.1f)" % raids.strength("g2"))
	var last := raids.raiders("g2")[0]
	var at := last.tile
	World.damage(last, 999)
	World.step()
	_check(beaten.size() == 1 and beaten[0]["cell"] == at, "the last falls: beaten where it fell (%s)" % [beaten])
	var dropped := false
	for cell: Vector2i in World.zone.ground:
		dropped = dropped or sack in World.zone.ground[cell]
	_check(dropped, "and what it carried lies there")
	var left: Array[String] = []
	raids.raid_left.connect(func(id: String, _s: float, _a: String, _c: Vector2i, _k: Dictionary) -> void: left.append(id))
	raids.enter({"id": "g3", "faction": "goblins", "strength": 2.0, "town": "t"}, World.zone.name, Vector2i(2, 2))
	raids.hand_back(World.zone.name)
	_check(left == ["g3"] and raids.ids().is_empty(), "its zone asleep, a group goes back to maps")


## The great bear's tells at reach and its party (780 amended (8)): a free
## body 2 cells off in its reach gets a tell, never a plain blow; each player
## who joins its fight raises its hp, 3 at most; asleep, its base again.
## Decision 793: the bandits' kinds are the grave robbers' rows under their
## own names, drawn as people in a vest; a client without the rows (an older
## build, a kind it has never heard of) draws such a monster plainly: no
## person, no model, no creature, and no error.
func _test_bandit_rows() -> void:
	print("== the bandits' rows (793) ==")
	var kinds := Monster.kinds()
	for pair: Array in [["bandit", "robber"], ["bandit_brute", "robber_brute"]]:
		var row: Dictionary = kinds.get(pair[0], {})
		var like: Dictionary = kinds.get(pair[1], {})
		_check(not row.is_empty() and row.get("body") == like.get("body") and row.get("tactic") == like.get("tactic")
				and row.get("wields") == like.get("wields") and row.get("strength") == like.get("strength"),
			"%s fights as a %s" % pair)
		_check(str(row.get("person", "")).contains("garb=vest") and str(row.get("label", "")).contains("andit"),
			"%s is drawn as a person in a vest and named for a bandit (%s)" % [pair[0], row.get("label", "")])
	var unknown := Monster.new()
	unknown.spawn_spec = {"kind": "kind_never_heard_of"}
	_check(Client3D.person_words(unknown) == "" and Client3D.model_for(unknown).is_empty()
			and Client3D.creature_slot_for(unknown) == "" and Monster.art_of("kind_never_heard_of") == "",
		"a kind a client lacks is drawn plainly")
	unknown.free()


## 790 amended (2): Hollowfell's chiefs, by their named rows.
## Grull holds his post: he takes up no one beyond it and a blow's reach, and
## his leash is the post's, not where he took up the chase. Skeech lurks: a
## player in plain sight is let be until its side engages near it (a blow's
## noise) or it is struck, then it fights; with nobody left it lurks again.
func _test_chiefs() -> void:
	print("
== Hollowfell's chiefs (790 amended): grull holds his post, skeech lurks ==")
	Monster.idling = false
	var grull_row := NamedEnemy.def("grull")
	var skeech_row := NamedEnemy.def("skeech")
	_check(grull_row.get("kind") == "brute" and skeech_row.get("kind") == "sneak"
			and grull_row.get("trophy") == "rot_hammer" and skeech_row.get("trophy") == "rot_spike"
			and not str(grull_row.get("name", "")).to_lower().contains("grull") and not str(skeech_row.get("name", "")).to_lower().contains("skeech"),
		"their rows: an orc brute with the chief's pick-hammer, a kobold sneak with the chief's spike, names off screen (%s, %s)" % [grull_row.get("name"), skeech_row.get("name")])
	var e := _build(["##############", "#............#", "#.b..........#", "#............#", "##############"], {"b": {"named": "grull", "facing": Vector2i(1, 0)}})
	var grull: Monster = e["b"][0]
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(9, 2))
	grull.sight_range = 9
	grull.facing = Vector2i(1, 0)
	_check(grull.holds_post == int(grull_row["holds"]) and grull.leash == grull.holds_post and grull.home == Vector2i(2, 2),
		"grull holds his post (%d cells, home %s)" % [grull.holds_post, grull.home])
	for i in 6:
		World.step()
	_check(grull.target == null, "a player 7 off, in his sight but beyond his post, is not taken up (%s)" % [grull.target])
	_move_to(player, Vector2i(5, 2))
	for i in 6:
		World.step()
	_check(grull.target == player, "3 off, at his post, he is (%s)" % [grull.target])
	_move_to(grull, Vector2i(7, 2))
	_check(grull._beyond_leash(), "5 from his post he is beyond his leash, wherever he took up the chase")
	_move_to(grull, Vector2i(4, 2))
	_check(not grull._beyond_leash(), "2 from it he is not")
	e = _build(["##############", "#............#", "#.s..b.......#", "#............#", "##############"], {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	var skeech: Monster = e["s"][0]
	var guard: Monster = e["b"][0]
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(6, 2))
	skeech.sight_range = 7
	skeech.facing = Vector2i(1, 0)
	_check(skeech.lurks and skeech.idle == Monster.Idle.GUARD and skeech.lurking(), "skeech lurks, standing where it was put")
	for i in 6:
		World.step()
	_check(skeech.target == null and skeech.tile == Vector2i(2, 2), "a player 4 off in plain sight is let be (%s at %s)" % [skeech.target, skeech.tile])
	World.noise(player.tile, Senses.NOISE_FIGHT, &"fight", guard)
	for i in 6:
		World.step()
	_check(skeech.target == player, "its guard strikes beside it: roused, it takes up the player (%s)" % [skeech.target])
	e = _build(["##############", "#............#", "#.s..........#", "#............#", "##############"], {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	skeech = e["s"][0]
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	skeech.note_struck(player)
	_check(not skeech.lurking(), "struck, it lurks no more")
	_test_ambush()
	Monster.idling = true


## The ambush's told cell(s) shown now (790 amended (4)): [] for none.
func _ambush_cells() -> Array:
	for id: int in World.telegraphs():
		var data: Dictionary = World.telegraphs()[id]
		if str(data["kind"]) == "ambush":
			return data["cells"]
	return []


## 790 amended (4): skeech's told strike from behind (enemy-ai chooses when;
## here begun by hand): told and cried, it lands on one who stays, a step
## out of it a miss and an opening, a stun breaks it; the chiefs' hp.
func _test_ambush() -> void:
	var grull_row := NamedEnemy.def("grull")
	var skeech_row := NamedEnemy.def("skeech")
	_check(is_equal_approx(float(grull_row["strength"]["hp"]), 1.2) and is_equal_approx(float(skeech_row["strength"]["hp"]), 1.15),
		"the chiefs make a longer fight of it: hp 1.2 and 1.15 on 823's kinds (%s, %s)" % [grull_row["strength"], skeech_row["strength"]])
	var rows: Array[String] = ["##############", "#............#", "#.s..........#", "#............#", "##############"]
	var e := _build(rows, {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	var skeech: Monster = e["s"][0]
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	_check(int(skeech.ambush.get("windup", 0)) == 8 and int(skeech.ambush.get("damage", 0)) == 5,
		"skeech has the ambush, its row's numbers (%s)" % [skeech.ambush])
	var cries: Array[StringName] = []
	skeech.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	var hp := player.hp
	_check(skeech.begin_ambush(player) and skeech.ambushing(), "begun on the player beside it")
	_check(Vector2i(3, 2) in _ambush_cells().map(func(c: Array) -> Vector2i: return Vector2i(c[0], c[1])),
		"the player's cell told (%s)" % [_ambush_cells()])
	_check(cries.has(&"ambush"), "its cue cried (%s)" % [cries])
	_check(not skeech.begin_ambush(player), "never two at once")
	for i in 7:
		World.tick += 1
		skeech._tend_ambush()
	_check(player.hp == hp and skeech.ambushing(), "held through its windup, nothing struck yet (%d)" % player.hp)
	World.tick += 1
	skeech._tend_ambush()
	_check(player.hp == hp - 5 and _ambush_cells().is_empty(), "the player who stayed: struck for 5, the tell gone (%d of %d)" % [player.hp, hp])
	_check(World.tick >= skeech._ambush_open_until, "struck home: no opening after")
	# A step out of it: a miss, and it stands open.
	e = _build(rows, {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	skeech = e["s"][0]
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	hp = player.hp
	_check(skeech.begin_ambush(player), "begun again")
	_move_to(player, Vector2i(3, 3))
	for i in 8:
		World.tick += 1
		skeech._tend_ambush()
	_check(player.hp == hp and skeech.ambushing() and _ambush_cells().is_empty(), "stepped out of it: missed, and it stands open (%d)" % player.hp)
	World.tick += int(skeech.ambush["recover"])
	_check(not skeech.ambushing(), "the opening past: it fights on")
	# A stun in its windup breaks it.
	_check(skeech.begin_ambush(player), "begun a third time")
	skeech.stunned_until_tick = World.tick + 5
	World.tick += 1
	_check(not skeech._tend_ambush() and not skeech.ambushing() and _ambush_cells().is_empty(), "staggered in its windup: broken, nothing told")
	_check(player.hp == hp, "and nothing struck (%d)" % player.hp)
	skeech.stunned_until_tick = 0
	# One with no ambush in its row never begins one.
	e = _build(rows, {"s": {"named": "grull", "facing": Vector2i(1, 0)}})
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	_check(not (e["s"][0] as Monster).begin_ambush(player) and (e["s"][0] as Monster).ambush.is_empty(), "grull has none")
	_test_lunge()
	_test_backstab_clearly_behind()
	_test_lunge_spares_mate()
	_test_struck_foe_fights_front()
	_test_dagger_open_after_miss()
	_test_told_weapons_only()
	_test_shield_wall()
	_test_plain_lead()
	_test_stop_to_strike()
	_test_heavy_cycle()
	_test_sneak_pack()
	_test_aim_struck_cell()
	_test_tell_through_rush()
	_test_boar_king()
	_test_boar_king_close()
	_test_boar_king_far_chase()
	_test_boar_king_rates()
	_test_old_wolf_lunge_line()
	_test_old_wolf_told_bite()
	_test_digger()
	_test_fight_endings()
	_test_at_work()
	_test_old_wolf_fights()
	_test_dagger_foes_pace()
	_test_old_wolf_fights_along()
	_test_told_runs_stop()
	_test_den_bite_per_blow()
	_test_den_pack_covers()
	_test_den_pack_stays()
	_test_den_walk_past_own()
	_test_den_walk_barred()
	_test_den_homeward()
	_test_boss_stand()
	_test_band_rally()
	_test_band_hold_off()
	_test_band_lone_player()
	_test_band_barks()
	_test_band_downed()
	_test_den_foe_order()
	_test_den_walk_refused()
	_test_freed_striker()
	_test_freed_striker_den_walk()
	_test_two_holders()
	_test_test_foe_temper()
	_test_alert_note()
	_test_despawn_forget()
	_test_link_slots()
	_test_corner_fight()
	_test_boar_king_aim()
	_test_boar_king_tell_through_rush()
	_test_boar_king_lair()
	_test_bold_comes_in()
	_test_given_strength()


func _telegraph_cells(kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id: int in World.telegraphs():
		var data: Dictionary = World.telegraphs()[id]
		if str(data["kind"]) == kind:
			for c: Array in data["cells"]:
				out.append(Vector2i(c[0], c[1]))
	return out


## 340 amended (4), weapons only (the coordinator's pick): a blow led
## TOLD_LEAD_TICKS or more is a told one, taken whole on a raised shield,
## but never a beast's (World.strikes_told): the wolves, the old grey, the
## bear and the boars keep their blows as on main.
func _test_told_weapons_only() -> void:
	print("\n== 340 amended (4): told blows are weapons' only ==")
	var kinds := {"w": false, "G": false, "B": false, "K": false, "x": true, "k": true, "g": true, "u": true}
	for key: String in kinds:
		var e := _build(["#########", "#.P%s....#" % key, "#########"])
		var foe: Monster = e[key][0]
		_check(World.strikes_told(foe) == kinds[key], "%s: its blows %s be told" % [foe.name, "can" if kinds[key] else "can't"])
	var someone := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player9"}))
	_check(World.strikes_told(someone), "a player's can")
	someone.free()
	# The same blow, led 6, on a raised buckler: a skeleton's whole, the grey's in part.
	var took := {}
	for run: String in ["k", "G", "k bare", "G bare"]:
		var key := run.left(1)
		var e := _build(["#########", "#.P%s....#" % key, "#########"])
		var foe: Monster = e[key][0]
		var player: Player = e["P"][0]
		World.face(player, Vector2i(1, 0))
		if not run.ends_with("bare"):
			player.slots[Items.LEFT_HAND] = "buckler"
			World.try_stance(player, "block")
		_bold(foe)
		foe.idle = Monster.Idle.NONE
		foe.target = player
		foe.lead_ticks = World.TOLD_LEAD_TICKS
		foe.attack_damage = 8
		foe.next_attack_tick = 0
		foe.next_move_tick = 0
		var hp := player.hp
		_check(World.try_wind_up(foe, player, World.TOLD_LEAD_TICKS), "%s draws back on the player (%s)" % [foe.name, run])
		for i in World.TOLD_LEAD_TICKS + 2:
			World.step()
		took[run] = hp - player.hp
	_check(int(took["k bare"]) == 8 and int(took["G bare"]) == 8, "both land bare (%d, %d)" % [took["k bare"], took["G bare"]])
	_check(int(took["k"]) == 0, "a skeleton's blow led 6 on a raised buckler: taken whole (%d through)" % took["k"])
	_check(int(took["G"]) > 0, "the grey's bite led 6 on it: in part, as on main (%d through)" % took["G"])


## 340 amended (4): raised only at the tell, Brand alone is beaten untouched
## with sword and shield. (A shield held up still, never striking, holds the
## draugr, Brand and a brute for ever: a known fault, 4b's breath rule that
## answered it dropped on the king's row; the decision says.)
func _test_shield_wall() -> void:
	print("\n== 340 amended (4): raised at the tell, Brand is beaten untouched ==")
	seed(2000)
	var pair := _shield_fight("robber_brute", "brand", "sword", "shield", false)
	var brand: Monster = pair[0]
	var player: Player = pair[1]
	var won := -1
	for t in 3000:
		_tell_bot(player, brand)
		World.step()
		if not World._alive(brand) or brand.hp <= 0:
			won = t
			break
		if player.hp < 99999:
			break
	_check(won >= 0 and player.hp == 99999, "Brand alone, sword and shield raised at his tell: beaten untouched (%s, %d hp lost)" % [
			"%.1f s" % (won / 10.0) if won >= 0 else "not beaten", 99999 - player.hp])


## A room 14 by 7: the player at (4,4), hp past counting, [param weapon]
## (if any) in her right hand and [param shield] in her left; a [param kind]
## (named [param named]) at (8,4), armed as a level arms it, after her
## (struck once first, [param provoke], so a lurker takes her up).
func _shield_fight(kind: String, named: String, weapon: String, shield: String, provoke: bool) -> Array:
	var rows: Array[String] = ["################"]
	for y in 7:
		rows.append("#...P..........#" if y == 3 else "#..............#")
	rows.append("################")
	var e := _build(rows)
	var player: Player = e["P"][0]
	player.max_hp = 99999
	player.hp = 99999
	if weapon != "":
		World.put_item(player, player, Player.RIGHT_HAND, World.items.mint(weapon, "built"))
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint(shield, "built"))
	var row: Dictionary = Monster.kinds()[kind]
	var at := Vector2i(8, 4)
	var spec := {"script": "res://sim/draugr.gd" if kind == "draugr" else "res://sim/monster.gd", "shape": "capsule", "kind": kind,
			"name": "Foe", "tile": at, "props": (row["body"] as Dictionary).duplicate()}
	if named != "":
		spec["named"] = named
	Level.arm(spec)  # Its kind's "wields", as a level arms it.
	var foe := EntityFactory.build(spec) as Monster
	_room.add_child(foe)
	World.spawn(foe, at)
	foe.acts = true
	foe.sight_range = 14
	if foe.has_method("start_pact"):
		player.player_id = "shield_test"
		foe.call("start_pact", player, "easy")
		if not foe.holds_cell:
			World.hold_cell(foe, at)
	for i in 3:
		World.step()
	if provoke:
		World.damage(foe, 1, player, &"attack")
	foe.target = player
	return [foe, player]


## A player who raises her shield at [param foe]'s tell (its blow drawn back
## at her 0.3 s, or its told cells under her) and lowers it after; between,
## if she has 40 stamina, she closes and strikes (combat's Brand table's
## thrifty answering bot).
func _tell_bot(player: Player, foe: Monster) -> void:
	var red := {}
	for id: int in World._telegraphs:
		if World._telegraphs[id]["source"] == foe:
			for c: Variant in World._telegraphs[id]["data"]["cells"]:
				red[c if c is Vector2i else Vector2i(int(c[0]), int(c[1]))] = true
	var drawn: bool = not foe.wind_up.is_empty() and foe.wind_up.get("target") == player and World.distance(player.tile, foe.tile) <= 3 \
			and World.tick - int(foe.wind_up.get("began", World.tick)) >= 3
	if drawn or red.has(player.tile):
		var way := Senses.way_toward(player.tile, foe.tile)
		if way != Vector2i.ZERO:
			World.face(player, way)
		if player.raised != "block":
			player.action_order = GridEntity.Order.NONE
			World.try_stance(player, "block")
		return
	if player.raised != "":
		World.try_stance(player, "")
	if player.stamina < 40:
		player.action_order = GridEntity.Order.NONE
		return
	if player.wind_up.is_empty() and not World.in_reach(player, foe, false):
		var best := Vector2i(-1, -1)
		var near := 999
		for way: Vector2i in World.DIRECTIONS:
			var c: Vector2i = foe.tile + way
			if World.is_walkable(c) and not (World._occupancy.has(c) and World._occupancy[c] != player) and World.distance(player.tile, c) < near:
				near = World.distance(player.tile, c)
				best = c
		if best != Vector2i(-1, -1):
			Walk.toward(player, best)
	if player.action_order == GridEntity.Order.NONE and player.wind_up.is_empty():
		World.command_attack(player, foe)


## A robber and a player in a row: the robber at (2,2) facing east, the
## player at (3,2) facing it.
func _lunge_room() -> Array:
	var rows: Array[String] = ["##############", "#............#", "#.x..........#", "#............#", "##############"]
	var e := _build(rows, {"x": {"facing": Vector2i(1, 0)}})
	var robber: Monster = e["x"][0]
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	player.facing = Vector2i(-1, 0)
	robber.target = player
	return [robber, player]


## 338 amended (4), "blows you can see": a monster's plain blow draws back
## its kind's lead_ticks (a skeleton's 6), told as a winding, before it lands; it stands
## through it, and strikes as often as before (the lead comes out of its
## cycle). A step out of reach in the lead spares; lead_ticks 0, at once.
func _test_plain_lead() -> void:
	print("
== 338 amended (4): a monster's plain blow is led ==")
	var rows: Array[String] = ["########", "#......#", "#.kP...#", "#......#", "########"]
	var e := _build(rows)
	var skeleton: Monster = e["k"][0]
	var player: Player = e["P"][0]
	_check(skeleton.lead_ticks == 6, "a skeleton's lead is its row's 6 (the crypt take, combat's design; the fight block's 3 before) (%d)" % skeleton.lead_ticks)
	_bold(skeleton)
	skeleton.idle = Monster.Idle.NONE  # A crypt skeleton's homeward idle fights only what is in its way.
	skeleton.target = player
	skeleton.next_attack_tick = 0
	var began: Array[int] = []
	var struck: Array[int] = []
	var hp := player.hp
	var at := skeleton.tile
	for i in 40:
		World.step()
		var w := World.winding(skeleton)
		if not w.is_empty() and (began.is_empty() or began[-1] != int(w["began"])):
			began.append(int(w["began"]))
		if player.hp < hp:
			struck.append(World.tick)
			hp = player.hp
	_check(began.size() >= 2 and struck.size() >= 2, "it led and struck more than once (began %s, struck %s)" % [began, struck])
	var led := true
	for k in mini(began.size(), struck.size()):
		led = led and struck[k] - began[k] >= skeleton.lead_ticks and struck[k] - began[k] <= skeleton.lead_ticks + 1
	_check(led, "each blow lands its lead (%d ticks) after it draws back (began %s, struck %s)" % [skeleton.lead_ticks, began, struck])
	_check(skeleton.tile == at, "it stood its ground through them (%s)" % skeleton.tile)
	var cycle := World.attack_ticks_of(skeleton)
	_check(struck.size() >= 2 and struck[1] - struck[0] <= cycle + skeleton.cooldown_spread + 1,
		"as often as before: %d ticks apart, its cycle %d" % [struck[1] - struck[0] if struck.size() >= 2 else -1, cycle])
	# Stepped out of reach in the lead: spared.
	e = _build(rows)
	skeleton = e["k"][0]
	player = e["P"][0]
	_bold(skeleton)
	skeleton.idle = Monster.Idle.NONE  # A crypt skeleton's homeward idle fights only what is in its way.
	skeleton.target = player
	skeleton.next_attack_tick = 0
	hp = player.hp
	for i in 10:
		World.step()
		if not World.winding(skeleton).is_empty():
			break
	_check(not World.winding(skeleton).is_empty(), "drawing back")
	_move_to(player, Vector2i(5, 2))
	World.step()
	World.step()
	World.step()
	_check(player.hp == hp, "stepped out of reach in its lead: spared (%d of %d)" % [player.hp, hp])
	# lead_ticks 0: at once, as before.
	e = _build(rows)
	skeleton = e["k"][0]
	player = e["P"][0]
	skeleton.lead_ticks = 0
	_bold(skeleton)
	skeleton.idle = Monster.Idle.NONE  # A crypt skeleton's homeward idle fights only what is in its way.
	skeleton.target = player
	skeleton.next_attack_tick = 0
	hp = player.hp
	var none := true
	for i in 20:
		World.step()
		none = none and World.winding(skeleton).is_empty()
	_check(none and player.hp < hp, "lead_ticks 0: struck at once, never wound (%d of %d)" % [player.hp, hp])


## 338 amended (4), enemy-ai's side, stop to strike: a monster stands
## settle_ticks where its step brought it before its blow begins, and takes
## no step till strike_recover_ticks after its blow lands, so it is seen to
## stop, strike and stand (combat's numbers, the fight block's 4 and 1).
func _test_stop_to_strike() -> void:
	print("\n== 338 amended (4), enemy-ai's side: stop to strike ==")
	var e := _build(["#########", "#.......#", "#.k..P..#", "#.......#", "#########"])
	var skeleton: Monster = e["k"][0]
	var player: Player = e["P"][0]
	_check(skeleton.strike_recover_ticks == 4 and skeleton.settle_ticks == 1,
		"the fight block's strike_recover_ticks 4 and settle_ticks 1 (%d, %d)" % [skeleton.strike_recover_ticks, skeleton.settle_ticks])
	_bold(skeleton)
	skeleton.idle = Monster.Idle.NONE  # A crypt skeleton's homeward idle fights only what is in its way.
	skeleton.target = player
	skeleton.next_attack_tick = 0
	var stepped := -1
	var began := -1
	var lands := -1
	var at := skeleton.tile
	for i in 60:
		World.step()
		if skeleton.tile != at:
			at = skeleton.tile
			stepped = World.tick
		var w := World.winding(skeleton)
		if not w.is_empty() and began < 0:
			began = int(w["began"])
			lands = int(w["lands"])
			break
	_check(stepped >= 0 and began >= 0, "it came in and drew back (stepped %d, began %d)" % [stepped, began])
	var stood := began - stepped
	_check(stood >= ceili(skeleton.move_ticks) + 1,
		"it stood its step's %d ticks and a settle before drawing back (%d ticks after the step)" % [ceili(skeleton.move_ticks), stood])
	# Its blow landed: the player steps off, and it stands its recover first.
	while World.tick < lands:
		World.step()
	_move_to(player, Vector2i(7, 2))
	var from := skeleton.tile
	var moved := -1
	for i in 30:
		World.step()
		if skeleton.tile != from:
			moved = World.tick
			break
	_check(moved >= lands + 4, "no step till 4 ticks after its blow (landed %d, stepped %d)" % [lands, moved])
	# strike_recover_ticks 0 and settle_ticks 0: as before.
	e = _build(["#########", "#.......#", "#.kP....#", "#.......#", "#########"])
	skeleton = e["k"][0]
	player = e["P"][0]
	skeleton.strike_recover_ticks = 0
	_bold(skeleton)
	skeleton.idle = Monster.Idle.NONE
	skeleton.target = player
	skeleton.next_attack_tick = 0
	lands = -1
	for i in 20:
		World.step()
		var w := World.winding(skeleton)
		if not w.is_empty():
			lands = int(w["lands"])
			break
	while World.tick < lands:
		World.step()
	_check(lands >= 0 and skeleton.next_move_tick < lands + 4,
		"strike_recover_ticks 0: free to step once it lands (next step %d, landed %d)" % [skeleton.next_move_tick, lands])


## 338 amended (5) (combat's numbers): a HEAVY one's own wind-up comes out
## of its cycle, as a lead does: its blows land attack_ticks_of apart, not
## that and its windup_ticks.
func _test_heavy_cycle() -> void:
	print("\n== 338 amended (5): a HEAVY one's wind-up out of its cycle ==")
	var e := _build(["#######", "#.Pb..#", "#######"])
	var brute: Monster = e["b"][0]
	var player: Player = e["P"][0]
	_bold(brute)
	brute.target = player
	brute.next_attack_tick = 0
	var struck: Array[int] = []
	var hp := player.hp
	for i in 80:
		World.step()
		if player.hp < hp:
			struck.append(World.tick)
			hp = player.hp
		if player.hp <= 0:
			break
	var cycle := World.attack_ticks_of(brute)
	var apart := struck[1] - struck[0] if struck.size() >= 2 else -1
	_check(struck.size() >= 2 and brute.tactic == Monster.Tactic.HEAVY and apart <= cycle + brute.cooldown_spread,
		"its blows land %d ticks apart: its cycle %d, not with its windup %d on top (struck %s)" % [apart, cycle, brute.windup_ticks, struck])


## 824, sneak packs: a pack (props "pack" on a kind whose row has a "pack"
## block) wakes as one with one whistle, comes at its target from different
## sides, never more than "in_reach" of it at it at once, and its last one
## flees; the prop on another kind (barrow_deep's grave guards) changes nothing.
func _test_sneak_pack() -> void:
	print("\n== 824: a sneak pack harries from several sides ==")
	var sneak_props: Dictionary = (Level.MONSTER_TYPES["sneak"] as Dictionary).duplicate()
	sneak_props["pack"] = "pack_9_4"
	var skeleton_props: Dictionary = (Level.MONSTER_TYPES["skeleton"] as Dictionary).duplicate()
	skeleton_props["pack"] = "pack_2_2"
	var e := _build(["###############", "#.............#", "#.k...........#", "#.............#", "#...P....s....#",
			"#........s....#", "#.........s...#", "#.............#", "###############"],
			{"s": {"props": sneak_props}, "k": {"props": skeleton_props}})
	var sneaks: Array = e["s"]
	var player: Player = e["P"][0]
	var skeleton: Monster = e["k"][0]
	_check((sneaks[0] as Monster).pack_id == "pack_9_4" and (sneaks[0] as Monster).band_fights
		and int((sneaks[0] as Monster).pack_rules["in_reach"]) == 2,
		"a sneak laid with a pack is of it, its row's rules (%s, %s)" % [(sneaks[0] as Monster).pack_id, (sneaks[0] as Monster).pack_rules])
	_check(skeleton.pack_id == "", "a skeleton laid with the prop is of no pack: its row has no block")
	player.max_hp = 999
	player.hp = 999
	var whistles: Array[StringName] = []
	for s: Monster in sneaks:
		s.cried.connect(func(kind: StringName) -> void: whistles.append(kind))
		s.temper = Monster.Temper.CAUTIOUS
	(sneaks[0] as Monster).sight_range = 8  # Only one sees: the rest take up its fight.
	var woke := -1
	var most_at := 0
	var sides := {}
	for i in 120:
		World.step()
		var fighting := sneaks.filter(func(s: Monster) -> bool: return s.target == player)
		if woke < 0 and fighting.size() == 3:
			woke = World.tick
		var at := 0
		for s: Monster in sneaks:
			if s._in_strike_reach(player):
				at += 1
				var way := Vector2i(signi(s.tile.x - player.tile.x), signi(s.tile.y - player.tile.y))
				sides[way] = true
		most_at = maxi(most_at, at)
	_check(woke >= 0, "the whole pack took up the one's fight (all three by tick %d)" % woke)
	var whistled := whistles.filter(func(kind: StringName) -> bool: return kind == &"whistle").size()
	_check(whistled == 1, "one whistle as it woke (%s)" % [whistles])
	_check(most_at >= 1 and most_at <= 2, "never more than 2 of the pack at it at once (%d)" % most_at)
	_check(sides.size() >= 2, "it came from more than one side (%s)" % [sides.keys()])
	# Two of them down: the last one flees.
	World.despawn(sneaks[1])
	World.despawn(sneaks[2])
	var last: Monster = sneaks[0]
	var fled := false
	for i in 10:
		World.step()
		fled = fled or last.alert == Monster.Alert.FLEEING
	_check(not fled and last._at_bay, "the last of its pack, with no place to run, fights on (989 amended (a))")


## 790 amended (4): the crypt robbers' told lunge, from in front or
## side-on: a line two cells long told before it lands, a step aside spares,
## a step back along it does not, a miss stands it open; from behind its
## plain poke as before; a raised guard still meets it.
func _test_lunge() -> void:
	var pair := _lunge_room()
	var robber: Monster = pair[0]
	var player: Player = pair[1]
	_check(int(robber.lunge.get("windup", 0)) == 10 and int(robber.lunge.get("damage", 0)) == 3 and int(robber.lunge.get("reach", 0)) == 2
			and int(robber.lunge.get("recover", 0)) == 9,
		"the robber has its row's lunge, told 10, open 9 (790 amended (6); %s)" % [robber.lunge])
	var cries: Array[StringName] = []
	robber.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	var hp := player.hp
	_check(robber.begin_lunge(player) and robber.ambushing(), "begun on the player in front")
	var told := _telegraph_cells("lunge")
	_check(Vector2i(3, 2) in told and Vector2i(4, 2) in told and not Vector2i(2, 2) in told,
		"its line told, two cells, not its own (%s)" % [told])
	_check(not robber.begin_lunge(player) and not robber.begin_ambush(player), "never two at once")
	for i in int(robber.lunge["windup"]) - 1:
		World.tick += 1
		robber._tend_ambush()
	_check(player.hp == hp and robber.ambushing() and cries.is_empty(), "held through its windup (%d)" % player.hp)
	World.tick += 1
	robber._tend_ambush()
	_check(player.hp == hp - 3 and _telegraph_cells("lunge").is_empty(), "stayed: struck for 3, the tell gone (%d of %d)" % [player.hp, hp])
	_check(robber._ambush_open_until == World.tick + 9 and robber.ambushing() and World.tick < robber.next_attack_tick,
		"struck home: overreached, he stands open 9 ticks as after a miss (790 amended (6))")
	_check(cries.size() == 1 and cries[0] == &"overreach", "and cries overreach as it opens (%s)" % [cries])
	var planted := robber.tile
	var held := true
	for i in 8:
		World.tick += 1
		held = held and robber._tend_ambush() and robber.tile == planted
	_check(held, "planted where he struck through all 9")
	World.tick += 1
	_check(not robber.ambushing(), "the opening past: it fights on")
	# A step back along the line is still struck.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	hp = player.hp
	_check(robber.begin_lunge(player), "begun again")
	_move_to(player, Vector2i(4, 2))
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(player.hp == hp - 3, "a step back along it: still struck (%d of %d)" % [player.hp, hp])
	# A step aside: missed, and it stands open.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	hp = player.hp
	_check(robber.begin_lunge(player), "begun a third time")
	_move_to(player, Vector2i(3, 3))
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(player.hp == hp and robber.ambushing(), "a step aside: missed, and it stands open (%d)" % player.hp)
	_check(robber._ambush_open_until == World.tick + 9, "open its recover, 9, as after a landed one")
	World.tick += int(robber.lunge["recover"])
	_check(not robber.ambushing(), "the opening past: it fights on")
	# Its blow from in front is told; from behind, its poke as before.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	robber._strike()
	_check(robber.ambushing() and not _telegraph_cells("lunge").is_empty(), "its blow from in front: a told lunge")
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	player.facing = Vector2i(1, 0)
	robber._strike()
	_check(not robber.ambushing() and _telegraph_cells("lunge").is_empty(), "from behind: its plain poke, untold")
	# A raised shield facing it still takes it, whole, the robber thrown back:
	# a told move that meets the guard as a plain blow keeps that path, never
	# told_guard's half (the coordinator's ruling on 340 amended (3)).
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	player.slots[Items.LEFT_HAND] = "shield"
	player.raised = "block"
	player.stamina = player.max_stamina
	hp = player.hp
	_check(robber.begin_lunge(player), "begun on a raised shield")
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(player.hp == hp and player.max_stamina - player.stamina <= World.parry_cap(player),
			"the shield took it whole, a told blow, a light blow's stamina at most (340 amended (4); %d of %d, %d paid)" % [
			player.hp, hp, player.max_stamina - player.stamina])
	_check(World.is_stunned(robber) and robber.stun_cause == &"guarded" and robber.stunned_until_tick - World.tick <= World.SHIELD_RECOIL_STUN
			and player.raised == "block",
			"340 amended: the robber thrown back off it, &\"guarded\" (%s, %d ticks left)" % [robber.stun_cause, robber.stunned_until_tick - World.tick])
	# A kind with no lunge never begins one.
	var e := _build(["#######", "#.sP..#", "#######"])
	_check(not (e["s"][0] as Monster).begin_lunge(e["P"][0]) and (e["s"][0] as Monster).lunge.is_empty(), "a sneak has none")


## 716 amended: a row's given strength past the rolled spans (a chief's),
## and winning over a record made before the tune; a rolled one kept.
func _test_given_strength() -> void:
	var rows: Array[String] = ["##############", "#............#", "#.s....b.....#", "#............#", "##############"]
	var e := _build(rows)
	var sneak_hp: int = (e["s"][0] as Monster).max_hp
	var brute_hp: int = (e["b"][0] as Monster).max_hp
	e = _build(rows, {"s": {"named": "skeech"}, "b": {"named": "grull"}})
	var skeech: Monster = e["s"][0]
	var grull: Monster = e["b"][0]
	_check(skeech.max_hp == roundi(sneak_hp * 1.15) and grull.max_hp == roundi(brute_hp * 1.2),
		"the chiefs as spawned: skeech %d (a sneak's %d x 1.15), grull %d (a brute's %d x 1.2; 823)" % [skeech.max_hp, sneak_hp, grull.max_hp, brute_hp])
	# A record made before the tune (the box's, from v0.1.206): its strength
	# taken from the row at the next spawn, the rest of it kept.
	var plain := EntityFactory.build(SPECS["s"].duplicate(true).merged({"name": "Sneak6"})) as Monster
	_room.add_child(plain)
	World.spawn(plain, Vector2i(9, 3))
	var built_hp := plain.max_hp  # Built here, not through _build: its own base.
	var record: Dictionary = World.named["skeech"]
	record["strength"] = {"hp": 1.2, "damage": 1.2, "speed": 1.1}
	record["lives"] = 3
	record["card"] = {"seen": "Player1"}
	var again := EntityFactory.build(SPECS["s"].duplicate(true).merged({"name": "Sneak9", "named": "skeech"})) as Monster
	_room.add_child(again)
	World.spawn(again, Vector2i(10, 1))
	_check(again.max_hp == roundi(built_hp * 1.15) and is_equal_approx(float(World.named["skeech"]["strength"]["hp"]), 1.15),
		"an older record's strength: the row's at the next spawn (%d, %s)" % [again.max_hp, World.named["skeech"]["strength"]])
	_check(int(World.named["skeech"]["lives"]) == 3 and World.named["skeech"]["card"] == {"seen": "Player1"} and str(World.named["skeech"]["name"]) == "Kobold chief",
		"and nothing else of the record touched (%s)" % [World.named["skeech"]])
	_check(is_equal_approx(NamedEnemy.given_strength("grull")["hp"], 1.2) and NamedEnemy.GIVEN_SPANS["hp"][1] > NamedEnemy.STRENGTH_SPANS["hp"][1],
		"a given strength is the row's, and may pass the rolled spans (823: grull's 1.2 within them)")
	# A rolled strength stays as it rolled.
	NamedEnemy.define_for_test("test_rolled", {"name": "Rolled One", "kind": "sneak"})
	var rolled := EntityFactory.build(SPECS["s"].duplicate(true).merged({"name": "Sneak8", "named": "test_rolled"})) as Monster
	_room.add_child(rolled)
	World.spawn(rolled, Vector2i(11, 1))
	var first := float(World.named["test_rolled"]["strength"]["hp"])
	_check(first >= 0.8 and first <= 1.6 and NamedEnemy.given_strength("test_rolled").is_empty(), "a row with none: rolled in the spans (%.2f)" % first)
	World.named["test_rolled"]["strength"]["hp"] = 0.9
	var rolled2 := EntityFactory.build(SPECS["s"].duplicate(true).merged({"name": "Sneak7", "named": "test_rolled"})) as Monster
	_room.add_child(rolled2)
	World.spawn(rolled2, Vector2i(12, 1))
	_check(rolled2.max_hp == roundi(built_hp * 0.9), "its stored strength kept at the next spawn (%d)" % rolled2.max_hp)
	NamedEnemy.reset_for_test()  # The test row gone; the file's read again.


## A named foe a player has struck fights that player (806 amended (12), the
## coordinator's ruling on combat's Brand the Ox: "a named foe who has been
## struck by a player fights that player, alone or not; a temper roll may
## shape how he fights, never whether"). Brand rolled cautious holds back
## from her till she strikes him; struck, he comes in and strikes back, and
## keeps at her when she steps off. An unnamed one of his roll still holds
## back as before (806 amended (9)).
func _test_named_struck_fights() -> void:
	print("%s== a named foe struck by a player fights her: his temper shapes how, never whether ==" % char(10))
	var rows: Array[String] = ["#".repeat(20)]
	for y in 9:
		rows.append("#" + ".".repeat(18) + "#")
	rows.append("#".repeat(20))
	for named: String in ["brand", ""]:
		_build(rows)
		var spec := Level._spec_for("monster_robber_brute", Level.MONSTER_TYPES)
		spec["name"] = "Brute"
		spec["tile"] = Vector2i(6, 5)
		if named != "":
			spec["named"] = named
		Level.arm(spec)
		var brute := EntityFactory.build(spec) as Monster
		_room.add_child(brute)
		World.spawn(brute, Vector2i(6, 5))
		brute.boldness = 0.05  # Rolled cautious: he holds back alone.
		brute.temper = Monster.Temper.CAUTIOUS
		brute.sight_range = 9
		var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(9, 5))
		player.max_hp = 1000
		player.hp = 1000
		player.protected = false
		_damage_log.clear()
		var by_him := func() -> int:
			var n := 0
			for d: Dictionary in _damage_log:
				if d["entity"] == player and d["source"] == brute:
					n += 1
			return n
		for i in 60:
			World.step()
			player.hp = 1000
		var before: int = by_him.call()
		# She walks in and strikes him.
		var struck := false
		for i in 40:
			if World.distance(player.tile, brute.tile) > 1:
				World.try_move(player, Senses.way_toward(player.tile, brute.tile))
			elif not struck:
				World.face(player, brute.tile - player.tile)
				struck = World.try_attack(player, brute)
			World.step()
			player.hp = 1000
			if struck:
				break
		# Then she steps back off him, 3 off, and stands.
		for i in 6:
			World.try_move(player, Senses.way_toward(brute.tile, player.tile))
			World.step()
		_damage_log.clear()
		for i in 120:
			World.step()
			player.hp = 1000
		var after: int = by_him.call()
		print("  %s (boldness %.2f, cautious): %d blows on her before she struck, struck %s, %d in the 12 s after" % [
			"Brand" if named != "" else "an unnamed one", brute.boldness, before, struck, after])
		if named != "":
			_check(before == 0 and struck and after >= 2,
				"Brand, rolled cautious, holds back till she strikes him; struck, he comes at her though she steps off (%d blows in 12 s)" % after)
		else:
			_check(struck and after == 0, "an unnamed one of his roll still holds back, struck or not (%d)" % after)


## A lone guard's standoff (806 amended (8); companions' barrow find: a timid
## robber on a cache's post, its band dead, held back FIGHTING for minutes).
func _test_lone_guard() -> void:
	print("\n== a lone guard never hangs: it presses in near its post, or watches from it ==")
	var room: Array[String] = ["##################", "#................#", "#.x..............#", "#................#", "##################"]
	var guard_spec := {"x": {"idle": {"mode": "guard"}, "facing": Vector2i(1, 0)}}
	var e := _build(room, guard_spec)
	var robber: Monster = e["x"][0]
	var post := robber.tile
	robber.boldness = 0.05  # Timid: it holds back alone.
	robber.temper = Monster.Temper.CAUTIOUS
	robber.sight_range = 9
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, post + Vector2i(3, 0))
	var struck_at := -1
	var start := World.tick
	for i in 200:
		World.step()
		if struck_at < 0 and _damage_log.any(func(d: Dictionary) -> bool: return d["entity"] == player and d["source"] == robber):
			struck_at = World.tick
			break
	_check(struck_at >= 0 and struck_at - start <= 90,
		"a player 3 from its post: alone, it comes in and strikes (806 amended (9); %d ticks)" % [struck_at - start])
	World.despawn(player)
	var home_at := -1
	for i in 300:
		World.step()
		if robber.tile == post and robber.target == null:
			home_at = World.tick
			break
	_check(home_at >= 0 and robber.alert != Monster.Alert.FIGHTING, "the player gone, it goes back to its post (%s, alert %d)" % [robber.tile, robber.alert])

	# Sealed off by crates (no way in), 3 from its post and in its sight.
	var sealed: Array[String] = ["##################", "#...c............#", "#.x.c............#", "#...c............#", "##################"]
	e = _build(sealed, guard_spec)
	robber = e["x"][0]
	post = robber.tile
	robber.boldness = 0.05
	robber.temper = Monster.Temper.CAUTIOUS
	robber.sight_range = 9
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, post + Vector2i(3, 0))
	var fought := false
	var watched_at := -1
	start = World.tick
	for i in 150:
		World.step()
		fought = fought or robber.alert == Monster.Alert.FIGHTING
		if fought and robber.alert != Monster.Alert.FIGHTING and robber.target == null:
			watched_at = World.tick
			break
	_check(fought and watched_at >= 0 and watched_at - start <= 80 and not robber._pressing and robber._watched >= 0,
		"no way in: it stops fighting within about 6 s and watches, not pressing (%d ticks)" % [watched_at - start])
	for i in 30:
		World.step()
	var way := Senses.way_toward(robber.tile, player.tile)
	_check(robber.tile == post and robber.target == null and robber.alert != Monster.Alert.FIGHTING and robber.facing == way,
		"at its post it watches them, facing them, 3 s on (%s facing %s, alert %d)" % [robber.tile, robber.facing, robber.alert])
	robber.note_struck(player)
	for i in 6:
		World.step()
	_check(robber.target == player, "watching, a blow rouses it (%s)" % [robber.target])

	e = _build(room, guard_spec)
	robber = e["x"][0]
	post = robber.tile
	robber.boldness = 0.05
	robber.temper = Monster.Temper.CAUTIOUS
	robber.sight_range = 9
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, post + Vector2i(8, 0))
	robber._watch(player)
	for i in 10:
		World.step()
	_check(robber.target == null, "watched, 8 from its post, the player is let be (%s)" % [robber.target])
	_move_to(player, post + Vector2i(4, 0))
	for i in 10:
		World.step()
	_check(robber.target == null, "4 from its post, still let be (%s)" % [robber.target])
	_move_to(player, post + Vector2i(2, 0))
	for i in 10:
		World.step()
	_check(robber.target == player, "2 from its post it takes them up again (%s)" % [robber.target])


## The crypt's robbers fight right (806 amended (9); Jeff: "fighting the
## robbers is not great right now"): alone, one comes in and strikes from the
## front; it goes round only while a mate holds the front, and never the long
## way round a sarcophagus; hurt, it runs only to call a mate, and comes back.
func _test_band_robbers() -> void:
	print("\n== the crypt's robbers fight right: alone straight in, round only with a mate, run only to call ==")
	var weights: Dictionary = Monster.kinds()["robber"]["temperament"]
	_check(weights[Monster.Temper.BOLD] == 1.0 and weights[Monster.Temper.CAUTIOUS] == 2.0 and weights[Monster.Temper.COWARDLY] == 0.0
			and bool(Monster.kinds()["robber"]["band_fights"]) and not bool(Monster.kinds()["sneak"]["band_fights"]),
		"the robber's temper roll is bold 1, cautious 2, cowardly 0, and it fights as a band (%s)" % [weights])
	var room: Array[String] = ["############", "#..........#", "#.x...P....#", "#..........#", "############"]
	var e := _build(room, {"x": {"facing": Vector2i(1, 0)}})
	var robber: Monster = e["x"][0]
	var player: GridEntity = e["P"][0]
	World.face(player, Vector2i(-1, 0))
	robber.sight_range = 9  # A lit crypt: it sees them.
	robber.boldness = 0.05  # Timid: it held back alone before.
	robber.temper = Monster.Temper.CAUTIOUS
	var struck_at := -1
	var start := World.tick
	var went_round := false
	for i in 120:
		World.step()
		went_round = went_round or robber._front_ticks > 0
		if _damage_log.any(func(d: Dictionary) -> bool: return d["entity"] == player and d["source"] == robber):
			struck_at = World.tick
			break
	_check(struck_at >= 0 and struck_at - start <= 45 and not went_round and robber._in_front(),
		"alone, a timid robber comes straight in and strikes from the front (%d ticks, went round %s)" % [struck_at - start, went_round])

	# A crypt's sarcophagi: the player's back is only the long way round.
	var crypt: Array[String] = ["############", "#..........#", "#.x...####.#", "#...xP.....#", "#.....####.#", "#..........#", "############"]
	e = _build(crypt, {"x": {"facing": Vector2i(1, 0)}})
	var flanker: Monster = e["x"][0]
	var mate: Monster = e["x"][1]
	player = e["P"][0]
	World.face(player, Vector2i(-1, 0))
	flanker.target = player
	mate.target = player
	_check(flanker._flanks_now(), "with a mate beside the player, it may go round (%s)" % [mate.tile])
	var picked := flanker._pick_slot()
	flanker.slot = picked
	_check(picked.x < player.tile.x and World.are_adjacent(picked, player.tile),
		"but the way to the player's back is long round the sarcophagi: the nearest free cell (%s)" % [picked])
	var open: Array[String] = ["############", "#..........#", "#.x........#", "#...xP.....#", "#..........#", "#..........#", "############"]
	e = _build(open, {"x": {"facing": Vector2i(1, 0)}})
	flanker = e["x"][0]
	mate = e["x"][1]
	player = e["P"][0]
	World.face(player, Vector2i(-1, 0))
	flanker.target = player
	mate.target = player
	picked = flanker._pick_slot()
	_check(picked.x > player.tile.x - 1 and picked != mate.tile,
		"in the open, with a mate in front, it makes for the player's side or back (%s)" % [picked])
	World.despawn(mate)
	flanker.slot = Monster.NO_TILE
	_check(not flanker._flanks_now(), "its mate gone, it no longer goes round")

	# Hurt, with a mate in the crypt: it runs to call, and comes back.
	e = _build(room, {"x": {"facing": Vector2i(1, 0)}})
	robber = e["x"][0]
	player = e["P"][0]
	var far_mate := EntityFactory.build(SPECS["x"].duplicate(true).merged({"name": "Mate"})) as Monster
	_room.add_child(far_mate)
	World.spawn(far_mate, Vector2i(10, 3))
	robber.sight_range = 9
	robber.temper = Monster.Temper.CAUTIOUS
	robber.hp = 3  # Under its flee_below (0.35 of 10).
	var cries: Array[StringName] = []
	robber.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	var ran := false
	for i in 40:
		World.step()
		if robber.alert == Monster.Alert.FLEEING:
			ran = true
			break
	_check(ran and cries.has(&"call") and not cries.has(&"rout") and robber._ran_to_call,
		"hurt, with a mate, it runs to call its band, never a rout (%s)" % [cries])
	var back := false
	for i in 200:
		World.step()
		if robber.target == player and robber.alert == Monster.Alert.FIGHTING:
			back = true
			break
	_check(back, "it comes back to fight (%s, alert %d)" % [robber.target, robber.alert])
	var ran_again := false
	for i in 80:
		World.step()
		ran_again = ran_again or robber.alert == Monster.Alert.FLEEING
	_check(not ran_again, "and fights on: it runs once a fight")

	# Hurt and alone: it never runs.
	e = _build(room, {"x": {"facing": Vector2i(1, 0)}})
	robber = e["x"][0]
	player = e["P"][0]
	robber.sight_range = 9
	robber.temper = Monster.Temper.CAUTIOUS
	robber.hp = 3
	ran = false
	struck_at = -1
	for i in 80:
		World.step()
		ran = ran or robber.alert == Monster.Alert.FLEEING
		if _damage_log.any(func(d: Dictionary) -> bool: return d["entity"] == player and d["source"] == robber):
			struck_at = World.tick
			break
	_check(not ran and struck_at >= 0, "hurt with no mate left, it never runs: it fights (struck %s)" % [struck_at >= 0])


## Skeech chooses his told strike (790 amended (4), enemy-ai's side): once a
## lurk-break, on his first blow from behind; never two; lurking again re-arms it.
func _test_ambush_choice() -> void:
	print("
== skeech's told strike: once a lurk-break, on his first blow from behind ==")
	var rows: Array[String] = ["##############", "#............#", "#.s.....b....#", "#............#", "##############"]
	var e := _build(rows, {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	var guard: Monster = e["b"][0]
	var skeech: Monster = e["s"][0]
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 2))
	World.face(player, Vector2i(1, 0))  # Its back to him.
	var cries: Array[StringName] = []
	skeech.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	_check(skeech.lurking() and skeech._ambush_armed, "lurking, his told strike armed")
	skeech.sight_range = 7
	for i in 6:
		World.step()
	World.noise(player.tile, Senses.NOISE_FIGHT, &"fight", guard)  # His side fights beside him.
	var plain := 0
	var hp := player.hp
	for i in 300:
		World.face(player, Vector2i(1, 0))
		World.step()
	for d: Dictionary in _damage_log:
		if d["entity"] == player and d["source"] == skeech and d["cause"] != &"ambush":
			plain += 1
	_check(cries.count(&"ambush") == 1 and not skeech._ambush_armed,
		"roused, his first blow from behind is the told strike, and only one (%d cues; %s at %s, target %s, alert %d, player at %s)" % [cries.count(&"ambush"), skeech.name, skeech.tile, skeech.target, skeech.alert, player.tile])
	_check(plain >= 1 and player.hp < hp, "his blows after it are his plain ones (%d)" % plain)
	World.despawn(player)
	for i in 400:
		World.step()
		if skeech.lurking():
			break
	World.step()
	_check(skeech.lurking() and skeech._ambush_armed, "nobody left, he lurks again, armed again")


## The lair rule (780 amended (13)): the great bear in its lair, out in its
## land, back, dead and risen, between two zones.
func _test_apex_lair() -> void:
	print("
== an apex in its lair and its land: laid at its den, out unattacked, beaten back through its door, dead its rise ==")
	# The real places: the den, the doors either side, the roaming grounds.
	Apex.clear()
	var real_row: Dictionary = Monster.kinds()["great_bear"]["lair"]
	var real := Apex._places_of("great_bear", real_row)
	var roads := Level.safe_paths(Level.load_level("hills")["terrain"])
	var clear_of_roads := (real.get("roam", []) as Array).all(func(cell: Vector2i) -> bool:
		for path: Vector2i in roads:
			if maxi(absi(path.x - cell.x), absi(path.y - cell.y)) <= int(real_row["path_margin"]):
				return false
		return true)
	_check(real.get("den") == Vector2i(6, 7) and real.get("lair_door") == Vector2i(4, 24) and real.get("land_door") == Vector2i(117, 104)
			and (real.get("roam", []) as Array).size() > 20 and clear_of_roads,
			"its den in bear_cave, the doors either side, and %d roaming grounds in the hills, every one off the safe paths" % (real.get("roam", []) as Array).size())
	_check(Apex.holds_marker({"spawn": 0, "kind": "great_bear"}, "bear_cave") and not Apex.holds_marker({"spawn": 0, "kind": "great_bear"}, "bear_yard")
			and not Apex.holds_marker({"kind": "great_bear"}, "bear_cave") and not Apex.holds_marker({"spawn": 0, "kind": "wolf"}, "bear_cave"),
			"its marker in its lair is its den, never a level entity; in the bear yard it is")
	# Two zones of our own: the land (here) and the lair.
	var land_rows: Array[String] = ["#".repeat(40)]
	for y in 8:
		land_rows.append("#" + ".".repeat(38) + "#")
	land_rows.append("#".repeat(40))
	_build(land_rows, {}, {}, "ap_land")
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		if not World.spawn(entity, spec["tile"]):
			entity.free()
			return null
		return entity
	var land := World.zone
	World.zones[land.name] = land
	var lair := World.add_zone("ap_lair")
	World.enter(lair)
	var lair_rows: Array[String] = ["#".repeat(20)]
	for y in 8:
		lair_rows.append("#" + ".".repeat(18) + "#")
	lair_rows.append("#".repeat(20))
	World.load_terrain(Terrain.parse(Terrain.expand(lair_rows)))
	World.enter(land)
	var kinds := Monster.kinds()
	var row_was: Dictionary = kinds["great_bear"]["lair"]
	var row: Dictionary = row_was.duplicate(true)
	row["zone"] = "ap_lair"
	row["land"] = ["ap_land"]
	kinds["great_bear"]["lair"] = row
	Apex.clear()
	World.apexes.clear()
	Apex._places["great_bear"] = {"den": Vector2i(14, 4), "lair_door": Vector2i(2, 4), "land_door": Vector2i(3, 4),
			"roam": [Vector2i(30, 4)] as Array[Vector2i]}
	DayNight.set_hour(12.0)
	var idling_was := Monster.idling
	Monster.idling = true
	var keeper := EntityFactory.build(SPECS["P"].merged({"name": "LairKeeper"})) as Player
	_room.add_child(keeper)
	World.enter(lair)
	World.spawn(keeper, Vector2i(2, 7))
	World.enter(land)
	Apex._check("great_bear", row)
	var bear := Apex.body_of("great_bear")
	var rec := Apex.record("great_bear")
	_check(bear != null and bear.zone == "ap_lair" and bear.tile == Vector2i(14, 4) and rec["state"] == "lair" and bear.hp == bear.max_hp,
		"in its lair, its zone awake: laid at its den, whole (%s)" % [rec])
	# Unattacked its wait, by day, nobody seeing it: out at once.
	World.enter(lair)
	World.despawn(keeper)
	World.enter(land)
	var walker := EntityFactory.build(SPECS["P"].merged({"name": "LandWalker"})) as Player
	_room.add_child(walker)
	World.spawn(walker, Vector2i(36, 8))
	rec["attacked"] = World.steps - Apex._steps(row, "venture_after_s", 1800.0)
	Apex._check("great_bear", row)
	_check(rec["state"] == "out" and (not is_instance_valid(bear) or not (bear as Monster).spawned), "unattacked its wait, by day, unseen: gone from its lair (%s)" % [rec["state"]])
	Apex._check("great_bear", row)
	bear = Apex.body_of("great_bear")
	_check(bear != null and bear.zone == "ap_land" and World.distance(bear.tile, Vector2i(3, 4)) <= 1 and (bear as GreatBear).apex_out
		and bear.home == Vector2i(30, 4), "out of its door in its land, off to roam its ground (%s)" % [bear.home if bear != null else null])
	for i in 120:
		World.step()
	_check(World.distance(bear.tile, Vector2i(30, 4)) <= 8 and not (bear as GreatBear).asleep, "it walks out to its ground and roams there (%s)" % bear.tile)
	# Beaten back, seen: it walks to its door, then is in its lair.
	World.lay_again(walker, bear.tile + Vector2i(-3, 0))
	bear.hp = roundi(bear.max_hp * 0.3)
	var hurt := bear.hp
	Apex._check("great_bear", row)
	_check((bear as GreatBear).apex_goal == Vector2i(3, 4) and rec["state"] == "out", "beaten down, seen: it makes for its door")
	for i in 400:
		World.step()
		if rec["state"] == "lair":
			break
	_check(rec["state"] == "lair" and not (is_instance_valid(bear) and bear.spawned) and int(rec["hp"]) == hurt,
		"at its door it is gone into its lair (%s, hp kept %d)" % [rec["state"], int(rec["hp"])])
	# In its lair again (a player there), struck on its way out: it stays.
	World.enter(lair)
	World.spawn(keeper, Vector2i(10, 4))
	World.enter(land)
	Apex._check("great_bear", row)
	bear = Apex.body_of("great_bear")
	_check(bear != null and bear.zone == "ap_lair", "back in its lair, laid at its den")
	rec["attacked"] = World.steps - Apex._steps(row, "venture_after_s", 1800.0)
	Apex._check("great_bear", row)
	_check(bear != null and (bear as GreatBear).apex_goal == Vector2i(2, 4), "its wait out, a player in its lair sees it go to its door")
	Apex.struck(bear)
	Apex._check("great_bear", row)
	_check(rec["state"] == "lair" and (bear as GreatBear).apex_goal == Monster.NO_TILE and bear.spawned, "struck on its way, it stays")
	# Killed: dead its rise, then in its lair.
	World.enter(lair)
	World.damage(bear, bear.hp + 10)
	World.enter(land)
	_check(rec["state"] == "dead" and int(rec["dead_until"]) == World.steps + Apex._steps(row, "rise_s", 1800.0),
		"killed: dead its rise_s (%s)" % [rec])
	Apex._check("great_bear", row)
	_check(rec["state"] == "dead", "and dead till then")
	rec["dead_until"] = World.steps
	Apex._check("great_bear", row)
	_check(rec["state"] == "lair", "then in its lair again")
	World.enter(lair)
	World.despawn(keeper)
	World.enter(land)
	World.despawn(walker)
	kinds["great_bear"]["lair"] = row_was
	Apex.clear()
	World.apexes.clear()
	World.zones.erase("ap_lair")
	World.zones.erase("ap_land")
	World.enter(land)
	Monster.idling = idling_was
	World.spawn_spec = Callable()


func _test_bear_party() -> void:
	print("
== the great bear: every blow told, a free body 2 off in reach too; its hp grows by who joins its fight, 3 at most ==")
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(40)]
	for y in 5:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	var row := rows[3]
	rows[3] = row.substr(0, 4) + "B" + row.substr(5)
	var e := _build(rows)
	var bear: GreatBear = e["B"][0]
	bear.sight_range = 8
	bear._next_swipe = World.tick + 100000
	bear._next_slam = World.tick + 100000
	bear._next_charge = World.tick + 100000
	var hunters: Array[GridEntity] = []
	for i in 4:
		var each := EntityFactory.build(SPECS["P"].merged({"name": "PartyHunter%d" % i})) as GridEntity
		_room.add_child(each)
		World.spawn(each, Vector2i(6 + 2 * i, 3 if i == 0 else 1))
		hunters.append(each)
	var near := hunters[0]
	near.free_pos = Vector2(bear.tile) + Vector2(1.4, 0.0)  # Its tile kept 2 off (FREE_HYSTERESIS), its body in the bear's reach.
	_check(World.distance(bear.tile, near.tile) == 2 and World.in_reach(bear, near),
			"a free body 2 cells off, its centre 1.4 away: in the bear's reach")
	World.damage(bear, 1, near)
	var before := near.hp
	for i in 40:
		World.step()
	_check(near.hp == before and bear.party_size == 1 and bear.max_hp == bear._base_hp,
			"its swipe and slam held back, it stands: no plain blow at reach (%d hp lost); one in the fight, its base %d hp" % [before - near.hp, bear.max_hp])
	var tells := func(kind: String) -> Array:
		return World.telegraphs().values().filter(func(t: Dictionary) -> bool: return t["kind"] == kind and t["source"] == str(bear.get_path()))
	bear._next_swipe = 0
	var told := false
	for i in 10:
		World.step()
		if not tells.call("swipe").is_empty():
			told = true
			break
	_check(told, "its swipe ready: a tell at the free body 2 off, as at one beside it")
	_check(bear.party.get("flank_guard_per_player") == 25.0 and bear.party.get("most") == 3.0 and Monster.kinds()["great_bear"]["party"] is Dictionary,
			"its party block as its row has it, all of it (combat's flank guard reads it: %s)" % [bear.party])
	var base: int = bear._base_hp
	var share := float(bear.hp) / float(bear.max_hp)
	World.damage(bear, 1, hunters[1])
	var two := bear.max_hp
	World.damage(bear, 1, hunters[2])
	var three := bear.max_hp
	World.damage(bear, 1, hunters[3])
	World.damage(bear, 1, near)
	var per := float(bear.party["hp_per_player"])
	_check(two == roundi(base * (1.0 + per)) and three == roundi(base * (1.0 + 2.0 * per)) and bear.max_hp == three and bear.party_size == 3,
			"each who strikes it joins its fight: %d, %d, then %d for a fourth and a second blow (3 at most; hp_per_player %s)" % [two, three, bear.max_hp, per])
	_check(absf(float(bear.hp) / float(bear.max_hp) - share) < 0.05, "its hp kept in the same share as it grows (%d/%d)" % [bear.hp, bear.max_hp])
	bear._sleep()
	_check(bear.party_size == 1 and bear.max_hp == base and bear.hp <= base, "asleep: its base again (%d/%d)" % [bear.hp, bear.max_hp])
	# 780 amended (10): a companion who joins counts companion_share of a player; party_size stays the players.
	bear.asleep = false
	var cshare := float(bear.party["companion_share"])
	var kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "BearKin",
		"props": {"max_hp": 10}}) as Companion
	_room.add_child(kin)
	World.spawn(kin, Vector2i(6, 5))
	World.damage(bear, 1, near)
	World.damage(bear, 1, kin)
	World.damage(bear, 1, kin)
	_check(cshare == 0.75 and bear.party_size == 1 and bear.companions == 1 and bear.max_hp == roundi(base * (1.0 + per * cshare)),
			"a player and a companion in its fight: party %d, companions %d, %d hp (companion_share %s)" % [bear.party_size, bear.companions, bear.max_hp, cshare])
	World.damage(bear, 1, hunters[1])
	_check(bear.party_size == 2 and bear.companions == 1 and bear.max_hp == roundi(base * (1.0 + per * (1.0 + cshare))),
			"a second player: party 2, the companion still counted (%d hp)" % bear.max_hp)
	bear._sleep()
	_check(bear.party_size == 1 and bear.companions == 0 and bear.max_hp == base, "asleep: companions forgotten too (%d)" % bear.max_hp)
	World.despawn(kin)
	# playtest's bear14E: one who leaves and comes back (a new body, the same player_id) is still one.
	bear.asleep = false
	var first := EntityFactory.build(SPECS["P"].merged({"name": "PartyBack"})) as GridEntity
	(first as Player).player_id = "party_back"
	_room.add_child(first)
	World.spawn(first, Vector2i(12, 5))
	World.damage(bear, 1, first)
	World.despawn(first)
	var again := EntityFactory.build(SPECS["P"].merged({"name": "PartyBack2"})) as GridEntity
	(again as Player).player_id = "party_back"
	_room.add_child(again)
	World.spawn(again, Vector2i(12, 5))
	World.damage(bear, 1, again)
	_check(bear.party_size == 1 and bear.max_hp == base, "one who comes back is the same one: party %d (%d hp)" % [bear.party_size, bear.max_hp])
	World.damage(bear, 1, hunters[1])
	_check(bear.party_size == 2, "a second player still joins: party %d" % bear.party_size)
	bear._sleep()
	World.despawn(again)
	Monster.idling = true


## The great bear (decision 780): its den at (4, 3), a long room.
## 898, TASK 39: a told run held for a mate in its line. World.telegraph
## answers 0 for a mate in the cells, and the great bear's charge then wrote
## its "toward" into an empty move, so every later tick its _tend_move failed
## on a move with no "move" (playtest's t24_bent1 on 16ee68c6b, two bears laid
## by --test-foe, 94 script errors). The old grey's spring wrote the same way.
## Now nothing is begun and no move is written; the beast comes on instead.
## Its mate a second of its kind (a mate by herd, Animal._same_side), held still.
func _test_charge_held_for_mate() -> void:
	print("
== a told run held for a mate in its line (898): nothing begun, no half-made move, the beast comes on ==")
	Monster.idling = false
	DayNight.set_hour(12.0)
	for case: Array in [["B", "the great bear", "charge", 8, 10], ["G", "the old grey", "lunge", 7, 9]]:
		var letter: String = case[0]
		var move: String = case[2]
		var rows: Array[String] = ["#".repeat(24)]
		for y in 7:
			rows.append("#" + ".".repeat(22) + "#")
		rows.append("#".repeat(24))
		var line := rows[4]
		line = line.substr(0, 6) + letter + line.substr(7)
		line = line.substr(0, int(case[3])) + letter + line.substr(int(case[3]) + 1)
		line = line.substr(0, int(case[4])) + "P" + line.substr(int(case[4]) + 1)
		rows[4] = line
		var e := _build(rows)
		var beast: Monster = null
		var mate: Monster = null
		for each: Monster in e[letter]:
			if each.tile.x == 6:
				beast = each
			else:
				mate = each
		var hunter: GridEntity = e["P"][0]
		mate.acts = false
		beast.sight_range = 14
		beast.target = hunter
		beast.set("_next_swipe", World.tick + 1000)
		var since := World.logged
		var start := beast.tile
		var half_made := 0
		var told := 0
		var through_mate := 0
		var mate_hp := mate.hp
		for i in 20:
			World.step()
			var m: Dictionary = beast.get("_move")
			if not m.is_empty() and not m.has("move"):
				half_made += 1
			for id: int in World._telegraphs:
				if World._telegraphs[id]["source"] == beast:
					told += 1
					if World.told_cells(id).has(mate.tile):
						through_mate += 1
		var held := _logged_since(since).any(func(l: String) -> bool: return l.contains("holds its %s, a mate in its line" % move))
		_check(held and half_made == 0 and through_mate == 0 and mate.hp == mate_hp,
				"%s, its mate in its %s line: held (logged %s), no move half-made (%d ticks), never told through the mate (%d), the mate unhurt" % [case[1], move, held, half_made, through_mate])
		_check(beast.tile != start or told > 0,
				"%s comes on instead over 20 ticks (from %s to %s, told %d ticks)" % [case[1], start, beast.tile, told])
	DayNight.reset()


func _test_great_bear() -> void:
	print("\n== the great bear: asleep by night at its den, woken by a blow; swipe, slam and charge on their tells; a broken tell; off its ground it breaks off ==")
	Monster.idling = true
	DayNight.set_hour(0.0)  # Night: it sleeps (780 amended (2)).
	var rows: Array[String] = ["#".repeat(40)]
	for y in 5:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	var row := rows[3]
	rows[3] = row.substr(0, 4) + "B" + row.substr(5)
	var e := _build(rows)
	var bear: GreatBear = e["B"][0]
	var row_moves: Dictionary = Monster.kinds()["great_bear"]["moves"]
	_check(int(bear.swipe["damage"]) == int(row_moves["swipe"]["damage"]) and int(bear.slam["windup"]) == int(row_moves["slam"]["windup"])
			and int(bear.charge["every"]) == int(row_moves["charge"]["every"]), "its moves' numbers are its monsters.json row's \"moves\" (tuning is data)")
	var drop_items: Array = (Monster.kinds()["great_bear"]["drops"] as Array).map(func(d: Dictionary) -> String: return str(d["item"]))
	_check(Monster.is_apex("great_bear") and not Monster.is_apex("wolf") and not Monster.is_apex("no_such_kind")
			and drop_items == ["bear_pelt", "bear_claw", "bear_grease"] and drop_items.all(func(item: String) -> bool: return Items.all().has(item)),
			"an apex creature by its row (Monster.is_apex), its pelt and claws its drops, and its grease now the medicine man's charms use it (780 amended (4), 789, the coordinator 11-06 and 11-08; %s)" % [drop_items])
	var cries: Array[StringName] = []
	bear.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	for i in 5:
		World.step()
	_check(bear.asleep and bear.pose == Monster.Pose.SIT and bear.den == Vector2i(4, 3), "by night, nobody about: it sleeps at its den")
	var hunter := EntityFactory.build(SPECS["P"].merged({"name": "BearHunter"})) as GridEntity
	_room.add_child(hunter)
	World.spawn(hunter, Vector2i(8, 3))
	for i in 10:
		World.step()
	_check(bear.asleep, "a hunter 4 off: it sleeps on (it sees %d asleep)" % GreatBear.SLEEP_SIGHT)
	World.lay_again(hunter, Vector2i(5, 3))
	World.damage(bear, 3, hunter)
	World.step()
	_check(not bear.asleep and &"roar" in cries, "struck asleep, it wakes with a roar (%s)" % [cries])
	_check(bear.engaged_with(hunter) and not bear.engaged_with(null), "engaged with whoever struck it (GreatBear.engaged_with, for companions)")
	bear._next_charge = World.tick + 100000  # Its charge waits for its own check below.
	# The swipe: a cone, then the blow and the push.
	var tells := func(kind: String) -> Array:
		return World.telegraphs().values().filter(func(t: Dictionary) -> bool: return t["kind"] == kind and t["source"] == str(bear.get_path()))
	var swiped := false
	for i in 10:
		World.step()
		if not tells.call("swipe").is_empty():
			swiped = true
			break
	_check(swiped and &"swipe" in cries, "the hunter beside it: a swipe's tell first (a cone), and its growl")
	var before := hunter.hp
	for i in bear.swipe["windup"] + 1:
		World.step()
	_check(hunter.hp == before - int(bear.swipe["damage"]) and World.distance(hunter.tile, bear.tile) == 1,
			"then the swipe lands: %d hp, and the hunter where it stood (%d off; 989: a sweep's blow moves nobody)" % [
			before - hunter.hp, World.distance(hunter.tile, bear.tile)])
	# A tell broken: knocked down mid-tell, the move is lost.
	World.lay_again(hunter, bear.tile + Vector2i(1, 0))
	bear._next_swipe = 0
	for i in 10:
		World.step()
		if not tells.call("swipe").is_empty():
			break
	before = hunter.hp
	World.knock_down(bear, hunter, 8)
	bear._next_swipe = World.tick + 100000  # No second swipe in the window.
	for i in bear.swipe["windup"] + 10:  # Down 8: its tell ends unlanded when it rises.
		World.step()
	_check(hunter.hp == before and tells.call("swipe").is_empty(), "knocked down mid-tell: the swipe is broken off, no blow")
	bear._next_swipe = World.tick + 100000
	for i in 30:
		World.step()
		if bear._move.is_empty():
			break
	# Flanked (combat's 780 side): a blow from behind mid-tell staggers it, the move lost.
	World.lay_again(hunter, bear.tile + Vector2i(1, 0))
	bear._next_swipe = 0
	bear._next_slam = World.tick + 100000  # No slam with the flanker beside it; the slam's own check sets it.
	for i in 20:
		World.step()
		if not tells.call("swipe").is_empty():
			break
	var flanker := EntityFactory.build(SPECS["P"].merged({"name": "BearFlanker"})) as GridEntity
	_room.add_child(flanker)
	World.spawn(flanker, bear.tile - bear.facing)
	var engaged_before := bear.engaged_with(flanker)
	var swipe_id := int(bear._move.get("telegraph", 0))
	var flank_marked := swipe_id != 0 and bool(World._telegraphs.get(swipe_id, {}).get("flank", false))
	var flanked := World._try_flank(flanker, bear)
	bear._next_swipe = World.tick + 100000
	before = hunter.hp
	for i in bear.swipe["windup"] + 6:
		World.step()
	_check(flank_marked and flanked and hunter.hp == before and tells.call("swipe").is_empty(),
			"its tells are flank-marked: struck from behind mid-swipe, it staggers and the swipe is lost (marked %s, flanked %s)" % [flank_marked, flanked])
	_check(not engaged_before and bear.engaged_with(hunter), "not engaged with one who has not struck it nor is its foe; its foe is")
	World.despawn(flanker)
	for i in 30:
		World.step()
		if bear._move.is_empty():
			break
	# 780 amended (40): one player and a companion beside it is no slam (she is
	# not counted); it swipes the player as it would alone.
	var beside_kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "BearSlamKin",
		"props": {"max_hp": 999}}) as Companion
	_room.add_child(beside_kin)
	World.lay_again(hunter, bear.tile + Vector2i(1, 0))
	World.spawn(beside_kin, bear.tile + Vector2i(0, 1) if World.is_free(bear.tile + Vector2i(0, 1)) else bear.tile + Vector2i(0, -1))
	beside_kin.keeper = hunter
	bear._next_slam = 0
	bear._next_swipe = World.tick + 1000
	var kin_slam := false
	var both_beside := 0
	for i in 20:
		World.step()
		if World.distance(bear.tile, beside_kin.tile) <= 1 and World.distance(bear.tile, hunter.tile) <= 1:
			both_beside += 1
		if not tells.call("slam").is_empty() or bear._move.get("move", "") == "slam":
			kin_slam = true
			break
	_check(not kin_slam and both_beside >= 10,
			"one player and a companion beside it: no slam, she is not counted (both beside it %d of 20 steps)" % both_beside)
	World.despawn(beside_kin)
	for i in 30:
		World.step()
		if bear._move.is_empty():
			break
	# The slam: two beside it.
	var second := EntityFactory.build(SPECS["P"].merged({"name": "BearHunter2"})) as GridEntity
	_room.add_child(second)
	World.lay_again(hunter, bear.tile + Vector2i(1, 0))
	World.spawn(second, bear.tile + Vector2i(0, 1) if World.is_free(bear.tile + Vector2i(0, 1)) else bear.tile + Vector2i(0, -1))
	bear._next_slam = 0
	bear._next_swipe = World.tick + 1000
	var slammed := false
	for i in 20:
		World.step()
		if not tells.call("slam").is_empty():
			slammed = true
			break
	var slam_cells: Array = tells.call("slam")[0]["cells"] if slammed else []
	_check(slammed and slam_cells.size() == 8, "two beside it: it rears, a ring's tell round it (%d cells)" % slam_cells.size())
	var hp_before := [hunter.hp, second.hp]
	for i in bear.slam["windup"] + 1:
		World.step()
	_check(hunter.hp < hp_before[0] and second.hp < hp_before[1] and World.is_down(hunter) and World.is_down(second),
			"the slam: both struck and knocked down")
	World.despawn(second)
	for i in 30:
		World.step()
	# The charge: a foe 5 off on a line, then the rush.
	bear._next_swipe = World.tick + 1000
	bear._next_slam = World.tick + 1000
	bear._next_charge = 0
	World.lay_again(hunter, bear.tile + Vector2i(5, 0))
	var charged := false
	for i in 20:
		World.step()
		if not tells.call("charge").is_empty():
			charged = true
			break
	_check(charged, "a foe 5 off: the charge's tell, a line to them")
	# Stepped off the line before it runs: the charge meets nobody; winded.
	var off := hunter.tile + Vector2i(0, 2) if World.is_free(hunter.tile + Vector2i(0, 2)) else hunter.tile + Vector2i(0, -2)
	World.lay_again(hunter, off)
	before = hunter.hp
	var winded := false
	for i in 60:
		World.step()
		if World.is_winded(bear):
			winded = true
			break
	_check(winded and hunter.hp == before, "dodged, the charge runs past and leaves it winded: the opening")
	# Off its ground: it breaks off and goes home.
	for i in 40:
		World.step()
	bear.den = Vector2i(-200, 3)
	for i in 5:
		World.step()
	_check(bear.target == null, "its foe off its ground (its den far off): it breaks off")
	World.despawn(hunter)
	bear._sleep()
	DayNight.set_hour(12.0)
	cries.clear()
	World.step()
	_check(not bear.asleep and &"roar" in cries, "at dawn it wakes with a roar, to roam by day")
	# Read from afar (780 amended (2)): its roar told past sight, its prints.
	var far: Array[StringName] = []
	var on_far := func(source: GridEntity, cry: StringName, reach: int) -> void:
		if source == bear and reach == GreatBear.ROAR_REACH:
			far.append(cry)
	World.far_cry.connect(on_far)
	bear._roar("test")
	World.far_cry.disconnect(on_far)
	_check(far == [&"roar"], "its roar goes out as a far cry, %d cells" % GreatBear.ROAR_REACH)
	var was_outdoor := World.fields.outdoor
	World.fields.outdoor = true
	World.tracks.clear()
	var marked: Array[PackedInt32Array] = []
	var on_tracks := func(_level: String, add: PackedInt32Array, _gone: PackedInt32Array, _full: bool) -> void: marked.append(add)
	World.tracks_changed.connect(on_tracks)
	bear._last_tile = Monster.NO_TILE
	bear._strides = 0  # Its count from the fight above's steps is its own, not this row's.
	for x in [20, 21, 22, 23, 24]:
		World.lay_again(bear, Vector2i(x, 3))
		bear._track()
	World.tracks_changed.disconnect(on_tracks)
	var level := World.fields.level
	var cells := World.track_cells(level)
	_check(marked.size() == 2 and cells.size() == 8 and cells[0] == 21 and cells[1] == 3 and cells[3] == 2 and cells[4] == 23 and cells[2] > 0,
			"walking east it leaves a print each %d cells, facing east (%s)" % [GreatBear.TRACK_STRIDE, cells])
	var saved := World.tracks_to_dict()
	World.tracks_from_dict(saved)
	_check(World.track_cells(level).size() == 8, "its prints keep in the snapshot")
	World.tracks.clear()
	World.fields.outdoor = was_outdoor
	# The bear yard (playtest's tour ground, a dev level): it reads clean.
	var yard := Level.load_level("bear_yard")
	var kinds: Array[String] = []
	for each: Dictionary in yard.get("entities", []):
		kinds.append(str(each.get("kind", each.get("name", ""))))
	_check(not yard.is_empty() and (yard["warnings"] as Array).is_empty() and bool(yard["terrain"]["outdoor"]) and "great_bear" in kinds
			and kinds.count("KitChest1") + kinds.count("KitChest2") + kinds.count("chest") >= 2 and "bear_yard" in Level.DEV_LEVELS,
			"the bear yard: outdoors, its bear and the kit's chests, no warnings, a dev level (%s, %s)" % [kinds, yard.get("warnings")])
	# Its level's "great_bear": {} merges over the row's body, never replaces it (playtest: 12/12).
	var bear_hp := -1
	for each: Dictionary in yard.get("entities", []):
		if str(each.get("kind", "")) == "great_bear":
			bear_hp = int((each.get("props", {}) as Dictionary).get("max_hp", -1))
	var row_hp := int(Monster.kinds()["great_bear"]["body"]["max_hp"])
	_check(bear_hp == row_hp and row_hp > 12, "the yard's bear has its row's %d hp, not a Monster's 12 (%d)" % [row_hp, bear_hp])
## The night watch's waves (decision 771, npc's Watch calls them): a town's
## ground about (4, 3), its guard post at (21, 3) out east on its spoke.
func _test_watch_wave() -> void:
	print("\n== a night watch's wave comes in out of sight on the post's spoke, cues, fights the watch, is beaten or breaks through ==")
	Monster.idling = true
	var rows: Array[String] = ["#".repeat(100)]
	for y in 5:
		rows.append("#" + ".".repeat(98) + "#")
	rows.append("#".repeat(100))
	var raids := _raid_room(rows, Vector2i(4, 3))
	raids.on_town = func(_town: String, cell: Vector2i) -> bool: return World.distance(cell, Vector2i(4, 3)) <= 2
	raids.town_area = func(_town: String) -> String: return World.zone.name
	var post := Rect2i(20, 2, 2, 2)
	var watcher := EntityFactory.build(SPECS["P"].merged({"name": "Watcher"})) as GridEntity
	_room.add_child(watcher)
	World.spawn(watcher, Vector2i(22, 3))
	var cues: Array[Dictionary] = []
	var ends := {"beaten": [], "broke": [], "faded": []}
	raids.wave_coming.connect(func(id: String, _area: String, kind: String, cell: Vector2i, at: Vector2i) -> void:
		cues.append({"id": id, "kind": kind, "cell": cell, "post": at}))
	raids.wave_beaten.connect(func(id: String, _town: String) -> void: ends["beaten"].append(id))
	raids.wave_broke.connect(func(id: String, _town: String) -> void: ends["broke"].append(id))
	raids.wave_faded.connect(func(id: String, _town: String) -> void: ends["faded"].append(id))
	_check(raids.wave("t", post, "ghosts", 3) == "", "a kind it has no monsters for: no wave")
	var id := raids.wave("t", post, "dead", 3)
	var dead := raids.raiders(id)
	var kinds := dead.map(func(each: Monster) -> String: return str(each.spawn_spec.get("kind", "")))
	_check(id != "" and dead.size() == 3 and kinds.all(func(k: String) -> bool: return k in ["skeleton", "skeleton_guard"]),
			"three of the dead come (%s: %s)" % [id, kinds])
	_check(dead.all(func(each: Monster) -> bool: return World.distance(each.tile, watcher.tile) > World.VIEW_TILES and each.tile.x > post.position.x),
			"out of the watcher's sight, out along the spoke past the post (%s)" % [dead.map(func(each: Monster) -> Vector2i: return each.tile)])
	_check(cues.size() == 1 and cues[0]["kind"] == "dead" and cues[0]["post"] == post.get_center() and raids.waves_at("t") == [id],
			"its cue as it comes in (%s)" % [cues])
	var met := false
	for i in 1500:
		World.step()
		if dead.any(func(each: Monster) -> bool: return is_instance_valid(each) and World.distance(each.tile, watcher.tile) <= 1):
			met = true
			break
	_check(met and cues.size() == 2 and World.distance(cues[1]["cell"], post.get_center()) < World.distance(cues[0]["cell"], post.get_center()),
			"they march on the post, cued again halfway, nearer (%s)" % [cues.map(func(c: Dictionary) -> Vector2i: return c["cell"])])
	_check(ends["broke"].is_empty(), "the watch stands in their way: no break-through yet")
	for each in raids.raiders(id):
		World.damage(each, 999)
	World.step()
	_check(ends["beaten"] == [id] and raids.waves_at("t").is_empty() and raids.raiders(id).is_empty(), "every one down: the wave is beaten (%s)" % [ends])
	# The post unwatched: wolves, more than a wave holds, go by it to the town.
	World.lay_again(watcher, Vector2i(2, 1))
	var wolves_id := raids.wave("t", post, "wolves", 20)
	var wolves := raids.raiders(wolves_id)
	_check(wolves.size() == Raids.WAVE_MOST and wolves.all(func(each: Monster) -> bool: return each is Animal),
			"twenty asked: a wave of %d wolves at most (%d)" % [Raids.WAVE_MOST, wolves.size()])
	for i in 2000:
		World.step()
		if not ends["broke"].is_empty():
			break
	_check(ends["broke"] == [wolves_id], "past the empty post they reach the town: a break-through (%s)" % [ends])
	raids.hand_back(World.zone.name)
	_check(ends["faded"] == [wolves_id] and raids.ids().is_empty() and World.monsters().is_empty(),
			"its zone asleep, the wave fades, off the map (%s)" % [ends])


## Decision 805 amended (2): a beast drawn to someone fishing
## (Wanderers; economy's wanderer_due says when).
func _test_wanderers() -> void:
	print("\n== a wanderer: a boar comes in out of sight to the one fishing, charges, is driven off and gone; wolves give up ==")
	Monster.idling = true
	var rows: Array[String] = ["#".repeat(100)]
	for y in 5:
		rows.append("#" + ".".repeat(98) + "#")
	rows.append("#".repeat(100))
	_raid_room(rows, Vector2i(4, 3))
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "Fisher", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(10, 3))
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	var cast := Vector2i(11, 3)
	_check(wanderers.come("pond_a", "p1", "deer", cast) == "" and wanderers.come("pond_a", "p9", "boar", cast) == "",
			"an unknown kind, or a player not here: none comes")
	var id := wanderers.come("pond_a", "p1", "boar", cast)
	var boars := wanderers.beasts(id)
	_check(id != "" and boars.size() == 1 and str(boars[0].spawn_spec.get("kind", "")) == "boar" and boars[0].drawn
			and boars[0].wanderer == id, "a boar comes, drawn (%s)" % [id])
	var boar: Animal = boars[0] if not boars.is_empty() else null
	if boar == null:
		return
	_check(World.distance(boar.tile, fisher.tile) > World.VIEW_TILES, "in at %s, out of the fisher's sight" % boar.tile)
	_check(Snapshot._entries([boar] as Array[GridEntity]).is_empty(), "never saved")
	var hurt := false
	var hp0 := fisher.hp
	for i in 1500:
		World.step()
		if fisher.hp < hp0:
			hurt = true
			break
	_check(hurt and World.distance(boar.tile, fisher.tile) <= 2, "it walks to the cast and goes at the fisher, not bolting (%d hp, at %s)" % [fisher.hp, boar.tile])
	World.damage(boar, boar.hp - boar.max_hp / 2 + 1, fisher)
	var gone := false
	for i in 1500:
		World.step()
		if not boar.spawned:
			gone = true
			break
	_check(not boar.drawn and gone and wanderers.ids().is_empty(), "under half its hp it is driven off, runs, and is gone out of sight; the wanderer is over")
	# 805 amended (12), the pond probe's two faults: one broken by its own
	# kind's flee rule is driven off though it ran unstruck (it came back for
	# the cast once its run was over), and once its run is over it marches
	# back the way it came, as it came in (a walk home in one search failed
	# on the wilds and it stood in sight).
	var ran_id := wanderers.come("pond_c", "p1", "boar", cast)
	var ran: Animal = wanderers.beasts(ran_id)[0] if not wanderers.beasts(ran_id).is_empty() else null
	if ran != null:
		ran.hp = ran.max_hp / 2 - 1
		ran._flee(fisher.tile)
		World.step()
		_check(not ran.drawn, "under half and running by its own rule, unstruck: driven off, not after the cast (drawn %s)" % ran.drawn)
		if ran.spawned:
			World.despawn(ran)
	wanderers.clear()
	var back_id := wanderers.come("pond_d", "p1", "boar", cast)
	var back: Animal = wanderers.beasts(back_id)[0] if not wanderers.beasts(back_id).is_empty() else null
	if back != null:
		var came_in: Vector2i = wanderers._in_play[back_id]["arrival"]
		World._relocate(back, fisher.tile + Vector2i(4, 0))
		back.drawn = false
		back.sight_range = 0  # Her no threat to it: its own way, not a bolt from her.
		World.step()
		_check(back.spawned and back.idle == Monster.Idle.MARCH and not back.route.is_empty() and back.route.back() == came_in,
			"driven off in her sight: it marches back to the cell it came in at %s (idle %s, route end %s)" % [came_in, Monster.Idle.keys()[back.idle],
				back.route.back() if not back.route.is_empty() else null])
		var back_gone := false
		for i in 1500:
			World.step()
			if not back.spawned:
				back_gone = true
				break
		_check(back_gone and not wanderers.ids().has(back_id), "and is gone out of sight, the wanderer over (at %s)" % back.tile)
	wanderers.clear()
	# 805 amended (12), the coordinator's rulings on the pond probe: a wolf
	# pair only to an armed bank, else a boar; one bitten twice who never
	# struck back is let be, and the beast goes the way it came.
	var bare_id := wanderers.come("pond_e", "p1", "wolf", cast)
	var bare_kinds: Array = wanderers.beasts(bare_id).map(func(b: Animal) -> String: return str(b.spawn_spec.get("kind", "")))
	_check(bare_kinds == ["boar"], "a bare fisher: the wolf pair waits, a boar comes (%s)" % [bare_kinds])
	for each in wanderers.beasts(bare_id):
		World.despawn(each)
	wanderers.clear()
	var held := fisher.slots.duplicate()
	held[Items.RIGHT_HAND] = "dagger"
	fisher.slots = held
	var armed_id := wanderers.come("pond_e", "p1", "wolf", cast)
	var armed_kinds: Array = wanderers.beasts(armed_id).map(func(b: Animal) -> String: return str(b.spawn_spec.get("kind", "")))
	_check(armed_kinds == ["wolf", "wolf"], "an armed fisher alone: the pair comes (%s)" % [armed_kinds])
	for each in wanderers.beasts(armed_id):
		World.despawn(each)
	wanderers.clear()
	var bare_kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "BankKin", "props": {"max_hp": 20}}) as Companion
	_room.add_child(bare_kin)
	World.spawn(bare_kin, fisher.tile + Vector2i(-2, 0))
	bare_kin.keeper = fisher
	var kin_id := wanderers.come("pond_e", "p1", "wolf", cast)
	var kin_kinds: Array = wanderers.beasts(kin_id).map(func(b: Animal) -> String: return str(b.spawn_spec.get("kind", "")))
	_check(kin_kinds == ["boar"], "an armed fisher with a bare companion beside him: a boar (%s)" % [kin_kinds])
	for each in wanderers.beasts(kin_id):
		World.despawn(each)
	World.despawn(bare_kin)
	wanderers.clear()
	var bitten := {"n": 0}
	var count_bites := func(target: GridEntity, amount: int, source: GridEntity, _cause: StringName) -> void:
		if target == fisher and amount > 0 and source is Animal and (source as Animal).wanderer != "":
			bitten["n"] += 1
	World.entity_damaged.connect(count_bites)
	var still_id := wanderers.come("pond_f", "p1", "boar", cast)
	var still: Animal = wanderers.beasts(still_id)[0] if not wanderers.beasts(still_id).is_empty() else null
	if still != null:
		for i in 1500:
			World.step()
			if int(bitten["n"]) >= 2:
				break
		World.step()
		_check(int(bitten["n"]) == 2 and not still.drawn, "a fisher who never strikes back: bitten twice, and it breaks off (%d bites, drawn %s)" % [bitten["n"], still.drawn])
		var still_gone := false
		for i in 1500:
			World.step()
			if not still.spawned:
				still_gone = true
				break
		_check(int(bitten["n"]) == 2 and still_gone and not wanderers.ids().has(still_id),
			"it never comes back to him that visit, and goes the way it came (%d bites, gone %s)" % [bitten["n"], still_gone])
	wanderers.clear()
	bitten["n"] = 0
	var fought_id := wanderers.come("pond_g", "p1", "boar", cast)
	var fought: Animal = wanderers.beasts(fought_id)[0] if not wanderers.beasts(fought_id).is_empty() else null
	if fought != null:
		var struck := false
		for i in 2000:
			World.step()
			if not struck and World.distance(fought.tile, fisher.tile) <= 1:
				World.damage(fought, 1, fisher)
				struck = true
			if int(bitten["n"]) >= 3:
				break
		_check(int(bitten["n"]) >= 3 and fought.drawn, "one who struck it once is no one it lets be: bitten past two (%d bites)" % bitten["n"])
		if fought.spawned:
			World.despawn(fought)
	World.entity_damaged.disconnect(count_bites)
	wanderers.clear()
	# Wolves, a pair, that never reach anyone before their time is up.
	var pair_id := wanderers.come("pond_a", "p1", "wolf", cast)
	var wolves := wanderers.beasts(pair_id)
	_check(wolves.size() == 2 and wolves.all(func(w: Animal) -> bool: return str(w.spawn_spec.get("kind", "")) == "wolf" and w.drawn),
			"\"wolf\" is a pair, drawn (%d)" % wolves.size())
	for w in wolves:
		w._bold_tick = -1
		w._settle_bold()
	_check(wolves.all(func(w: Animal) -> bool: return w._bold), "drawn wolves are bold by day")
	wanderers._in_play[pair_id]["start"] = World.tick - Wanderers.LINGER_TICKS
	World.step()
	_check(wanderers.ids().is_empty() and wolves.all(func(w: Animal) -> bool: return not w.spawned),
			"their time up and nobody in a fight, they turn back and are gone, out of sight")
	# 805 amended (12): a cast lands in water, never walkable (items' blind tour: none came at any water).
	var wet := Vector2i(11, 0)
	var wet_id := wanderers.come("pond_b", "p1", "boar", wet)
	var wet_boars := wanderers.beasts(wet_id)
	_check(wet_id != "" and wet_boars.size() == 1 and wet_boars[0].home == Vector2i(11, 1),
			"cast onto water: a boar still comes, for the dry cell by the cast (%s, home %s)" % [wet_id, wet_boars[0].home if not wet_boars.is_empty() else null])
	for each in wet_boars:
		World.despawn(each)
	wanderers.clear()
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()
	World.despawn(fisher)
	_wanderer_walled_in()
	_wanderer_leaves_no_din()
	_wanderer_shut_out()
	_wanderer_turns_on_a_miss()


## 805 amended (23): the one fishing walled in by his own companion, as at
## Snagfin's Fishin' Hole (water round him, she on his one way in). A come
## searches as him, so her body is no wall to his cell: before, each of its
## searches (_arrival_cell's, _route's) ran ROUTE_SEARCH_TILES out and fell
## back to the nearest cell, 40 to 125 ms of economy's turn on saturn.
## Here a room of about 5200 cells, his pocket at the end of a corridor she
## stands in.
func _wanderer_walled_in() -> void:
	var rows: Array[String] = ["#".repeat(100)]
	for y in range(1, 60):
		rows.append("#" + ".".repeat(88) + (".".repeat(7) + "####" if y == 30 else "#".repeat(11)))
	rows.append("#".repeat(100))
	_raid_room(rows, Vector2i(4, 3))
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "WalledFisher"})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(95, 30))
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	var cast := Vector2i(96, 30)  # The wall past him: his own cell the dry one by it.
	wanderers._made = 0
	var away_id := wanderers.come("pond_w", "p1", "boar", cast)
	var away_in: Variant = wanderers._in_play[away_id]["arrival"] if wanderers._in_play.has(away_id) else null
	for each in wanderers.beasts(away_id):
		World.despawn(each)
	wanderers.clear()
	var kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "WalledKin"}) as Companion
	_room.add_child(kin)
	World.spawn(kin, Vector2i(94, 30))
	kin.keeper = fisher
	wanderers._made = 0
	var closed := World.path_closed
	var id := wanderers.come("pond_w", "p1", "boar", cast)
	var searched := World.path_closed - closed
	var came_in: Variant = wanderers._in_play[id]["arrival"] if wanderers._in_play.has(id) else null
	_check(id != "" and searched < Wanderers.ROUTE_SEARCH_TILES and came_in != null and came_in == away_in,
		"his companion on his one way in: a come searches %d tiles in all (one bound %d) and comes in at %s, as with her away (%s)"
		% [searched, Wanderers.ROUTE_SEARCH_TILES, came_in, away_in])
	for each in wanderers.beasts(id):
		World.despawn(each)
	wanderers.clear()
	World.despawn(kin)
	# 805 amended (24): a stranger on his one way in, so no beast has a way to
	# him: the first search finds his cell walled in and the come ends there
	# (no nearest any more to pass a cell without a way), economy told.
	var stranger := EntityFactory.build(SPECS["P"].merged({"name": "WalledStranger"})) as GridEntity
	_room.add_child(stranger)
	World.spawn(stranger, Vector2i(94, 30))
	var economy_was := World.economy
	var told := FakeMissedEconomy.new()
	World.economy = told
	wanderers._made = 0
	closed = World.path_closed
	var t := Time.get_ticks_usec()
	var shut_id := wanderers.come("pond_w", "p1", "boar", cast)
	var took := (Time.get_ticks_usec() - t) / 1000.0
	searched = World.path_closed - closed
	_check(shut_id == "" and searched <= 2 * World.WALLED_CHECK_AT and told.missed == [["pond_w", "p1"]],
		"a stranger on his one way in: none comes, %d tiles searched in all (%.1f ms), economy told (%s)" % [searched, took, told.missed])
	World.economy = economy_was
	World.despawn(stranger)
	World.despawn(fisher)
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()


## 805 amended (24): driven off, a pond wanderer's way out through a din (a
## fire's, as Umbrage's town's held two of twenty in sight by the square) is
## no din of its: it marches on and is gone. Before, grazing un-drawn in it,
## Animal._leave_din set it returning to the march point it stood on, its
## pause began again each time, and it never took its next step.
func _wanderer_leaves_no_din() -> void:
	var rows: Array[String] = ["#".repeat(100)]
	for y in 5:
		rows.append("#" + ".".repeat(98) + "#")
	rows.append("#".repeat(100))
	_raid_room(rows, Vector2i(4, 3))
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "DinFisher", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(10, 3))
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	wanderers._made = 0
	var id := wanderers.come("pond_d", "p1", "boar", Vector2i(11, 3))
	var boar: Animal = wanderers.beasts(id)[0] if not wanderers.beasts(id).is_empty() else null
	if boar == null:
		_check(false, "a wanderer comes to the din room (none came)")
		return
	var arrival: Vector2i = wanderers._in_play[id]["arrival"]
	for i in 900:
		World.step()
		if World.distance(boar.tile, fisher.tile) <= 12:
			break
	boar.drawn = false  # Driven off, as under half its hp.
	boar.target = null
	# Two fires in the north wall over its way back, their dins (6 each) from
	# where it turns to past the edge of his sight.
	var fires: Array[Vector2i] = [Vector2i(boar.tile.x + 6, 0), Vector2i(boar.tile.x + 16, 0)]
	var gone := -1
	var longest := 0
	var still := 0
	var at := boar.tile
	for i in 1500:
		for fire in fires:
			World._fire[fire] = true
		World.step()
		if not wanderers.ids().has(id):
			gone = i
			break
		still = still + 1 if boar.tile == at else 0
		at = boar.tile
		longest = maxi(longest, still)
	for fire in fires:
		World._fire.erase(fire)
	World._din_tick = -1000000
	_check(gone >= 0 and longest < 100, "driven off, its way out through fires' din: it marches on and is gone (%s ticks; longest stand %d ticks, at %s; its arrival %s)"
		% [gone if gone >= 0 else "never", longest, at, arrival])
	for each in wanderers.beasts(id):
		World.despawn(each)
	wanderers.clear()
	World.despawn(fisher)
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()


## 805 amended (24): a come whose drawn side has no way within its searches'
## bound (a sealed half of the room, 4680 cells, too big for the pocket check
## and past ARRIVAL_MISS_TILES: a river with no ford near) brings none, and
## the pond's miss turns the next cast's draw (MISS_TURN), so a later cast
## tries another side and the first with a way brings it; before, the same
## draw failed the same way cast after cast.
func _wanderer_turns_on_a_miss() -> void:
	var rows: Array[String] = ["#".repeat(140)]
	for y in 60:
		rows.append("#" + ".".repeat(59) + "#" + ".".repeat(78) + "#")
	rows.append("#".repeat(140))
	_raid_room(rows, Vector2i(4, 3))
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "MissFisher", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(40, 30))
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	var at := Vector2i(41, 30)
	var made := -1
	for n in 64:
		var draw := RandomNumberGenerator.new()
		draw.seed = hash("%s/%d" % [at, n])
		if cos(draw.randf() * TAU) > 0.9:
			made = n  # Its first drawn side east, in the sealed half.
			break
	wanderers._made = made
	# Both halves searched once before the timing: find_path's step answers
	# (World._grid_steps) are made the first time a cell is met, so a room's
	# first searches are cold ones; the wilds' are long warm in play.
	World.find_path(Vector2i(20, 10), Vector2i(80, 50), true, null, 6000)
	World.find_path(Vector2i(100, 30), Vector2i(20, 30), true, null, 6000)
	var casts: Array = []
	var id := ""
	for cast_n in 8:
		var closed := World.path_closed
		var t := Time.get_ticks_usec()
		id = wanderers.come("pond_m", "p1", "boar", at)
		casts.append([id, World.path_closed - closed, (Time.get_ticks_usec() - t) / 1000.0])
		if id != "":
			break
	var arrival: Variant = wanderers._in_play[id]["arrival"] if wanderers._in_play.has(id) else null
	_check(made >= 0 and casts.size() >= 2 and str(casts[0][0]) == "" and id != "" and casts.size() <= 4 and arrival is Vector2i and (arrival as Vector2i).x < 60
			and casts.all(func(c: Array) -> bool: return int(c[1]) <= Wanderers.ARRIVAL_MISS_TILES + 1000) and wanderers._misses.is_empty(),
		"its drawn side sealed off: none at the first cast, one in at %s at cast %d; each come's tiles and ms %s"
		% [arrival, casts.size(), casts.map(func(c: Array) -> String: return "%d %.1f" % [c[1], c[2]])])
	for each in wanderers.beasts(id):
		World.despawn(each)
	wanderers.clear()
	World.despawn(fisher)
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()


## 805 amended (24): a pond wanderer's searches are a beast's, doors shut (a
## boar or a wolf opens none): an arrival behind a shut door is passed over
## for one with a way (one by the forge's door at Umbrage stood there and
## never came, 1 of 20). And one shut in a yard past its door, too big for
## the pocket check, costs the come ARRIVAL_MISS_TILES of searching and
## one search at most, and economy is told.
func _wanderer_shut_out() -> void:
	var rows: Array[String] = ["#".repeat(100)]
	for y in 5:
		rows.append("#" + ".".repeat(98) + "#")
	rows.append("#".repeat(100))
	var edges := {}
	for y in range(1, 6):
		edges[Vector2i(2 * 79 + 1, y * 2)] = "+" if y == 3 else "#"  # A wall east of x 79, its door shut.
	_build(rows, {}, edges)
	World.raids.clear()
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		if not World.spawn(entity, spec["tile"]):
			entity.free()
			return null
		return entity
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "DoorFisher", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(50, 3))
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	var arrivals: Array[Vector2i] = []
	for n in 12:
		wanderers._made = n
		var id := wanderers.come("pond_s", "p1", "boar", Vector2i(51, 3))
		if wanderers._in_play.has(id):
			arrivals.append(wanderers._in_play[id]["arrival"])
		for each in wanderers.beasts(id):
			World.despawn(each)
		wanderers.clear()
	_check(arrivals.size() == 12 and arrivals.all(func(c: Vector2i) -> bool: return c.x < 80),
		"twelve comes, none in at the far side of a shut door, each with a way (%s)" % [arrivals])
	# Him past the door, the yard (95 cells) too big to judge: no way for any.
	World._relocate(fisher, Vector2i(90, 3))
	var economy_was := World.economy
	var told := FakeMissedEconomy.new()
	World.economy = told
	wanderers._made = 0
	var closed := World.path_closed
	var t := Time.get_ticks_usec()
	var yard_id := wanderers.come("pond_y", "p1", "boar", Vector2i(91, 3))
	var took := (Time.get_ticks_usec() - t) / 1000.0
	var searched := World.path_closed - closed
	_check(yard_id == "" and searched <= Wanderers.ARRIVAL_MISS_TILES + 600 and told.missed == [["pond_y", "p1"]],
		"him in a yard past a shut door: none comes, %d tiles searched in all, ARRIVAL_MISS_TILES %d (%.1f ms), economy told (%s)"
		% [searched, Wanderers.ARRIVAL_MISS_TILES, took, told.missed])
	World.economy = economy_was
	wanderers.clear()
	World.despawn(fisher)
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()


## Decision 983, the bank boar (TASK 51; Wanderers.BANK_BOAR, on here
## only): a pond wanderer's boar goes for the one fishing, past his
## companion who stands nearer; she hears it coming once; any body under
## half its hp is broken off, so nobody is downed and his fish stay his;
## driven off or brought down with his part in it is told (overcome), and
## not without it; with the flag off its first target is whom it sees; one
## that cannot come tells economy (wanderer_missed), flag or none.
func _test_bank_boar() -> void:
	print("\n== the bank boar (983): it goes for the fisher, she hears it, nobody under half, its end told ==")
	Monster.idling = true
	var rows: Array[String] = ["#".repeat(100)]
	for y in 5:
		rows.append("#" + ".".repeat(98) + "#")
	rows.append("#".repeat(100))
	_raid_room(rows, Vector2i(4, 3))
	World.outdoor = true
	var wanderers := World.wanderers
	wanderers.clear()
	var was := Wanderers.BANK_BOAR
	Wanderers.BANK_BOAR = true
	var fisher := EntityFactory.build(SPECS["P"].merged({"name": "BankFisher", "props": {"max_hp": 20}})) as GridEntity
	_room.add_child(fisher)
	World.spawn(fisher, Vector2i(10, 3))
	fisher.max_hp = 20  # A newcomer's (the spec's props do not reach a player's max_hp).
	fisher.hp = 20
	var held := fisher.slots.duplicate()
	held[0] = "fish"
	fisher.slots = held
	var by := EntityFactory.build(SPECS["P"].merged({"name": "BankBystander", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(by)
	World.spawn(by, Vector2i(13, 3))  # Between him and where it comes in (east, the room's one way out of his sight).
	wanderers.player_of = func(id: String) -> Player: return fisher as Player if id == "p1" else null
	var cast := Vector2i(11, 3)
	var heard: Array = []
	var overcome: Array = []
	var on_heard := func(companion: Companion, _beast: Animal, id: String) -> void: heard.append([companion, id])
	var on_overcome := func(id: String, who: Player, how: String) -> void: overcome.append([id, who, how])
	wanderers.heard.connect(on_heard)
	wanderers.overcome.connect(on_overcome)
	var first_bitten: Array = []
	var watch := func(target: GridEntity, amount: int, source: GridEntity, _cause: StringName) -> void:
		if amount > 0 and source is Animal and (source as Animal).wanderer != "" and first_bitten.is_empty():
			first_bitten.append(target)
	World.entity_damaged.connect(watch)
	# 983 amended (1): every wanderer's bite in order, [target, hp after], and
	# each visit's count of them when overcome was told: a bite after it is
	# one past that count.
	var bites: Array = []
	var told_at := {}
	var note_bite := func(target: GridEntity, amount: int, source: GridEntity, _cause: StringName) -> void:
		if amount > 0 and source is Animal and (source as Animal).wanderer != "":
			bites.append([target, target.hp])
	var note_told := func(id: String, _who: Player, _how: String) -> void: told_at[id] = bites.size()
	World.entity_damaged.connect(note_bite)
	wanderers.overcome.connect(note_told)
	var bites_after := func(id: String) -> Array:
		return bites.slice(int(told_at[id])).map(func(b: Array) -> String: return "%s %d" % [b[0].name, b[1]]) if told_at.has(id) else ["never told"]
	# Driven off by him: he strikes it whenever it stands beside him.
	var id := wanderers.come("bank_a", "p1", "boar", cast)
	var boar: Animal = wanderers.beasts(id)[0] if not wanderers.beasts(id).is_empty() else null
	_check(boar != null and boar.drawn_to == fisher, "a boar comes, drawn to the one fishing (%s)" % [boar.drawn_to if boar != null else null])
	var lowest := fisher.hp
	if boar != null:
		for i in 3000:
			World.step()
			lowest = mini(lowest, fisher.hp)
			if boar.spawned and boar.hp > 0 and World.distance(boar.tile, fisher.tile) <= 1 and i % 12 == 0:
				World.damage(boar, 2, fisher)
			if not wanderers.ids().has(id):
				break
		_check(not first_bitten.is_empty() and first_bitten[0] == fisher,
			"its first bite is on him, past another nearer it (%s)" % [first_bitten.map(func(b: GridEntity) -> String: return b.name)])
		_check(lowest > 0 and not World.is_downed(fisher) and fisher.slots[0] == "fish",
			"he is never downed (lowest %d) and his fish stay his (%s)" % [lowest, fisher.slots[0]])
		_check(not wanderers.ids().has(id) and overcome.size() == 1 and overcome[0][1] == fisher and overcome[0][2] == "driven off",
			"over, and told: driven off, with him in it (%s)" % [overcome.map(func(o: Array) -> String: return o[2])])
		_check(bites_after.call(id).is_empty(), "he fights back: no bite on anyone after it is told (%s)" % [bites_after.call(id)])
	World.despawn(by)
	# She hears it coming, once.
	wanderers.clear()
	var kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "BankBoarKin", "props": {"max_hp": 20}}) as Companion
	_room.add_child(kin)
	World.spawn(kin, Vector2i(8, 3))
	kin.keeper = fisher
	var hear_id := wanderers.come("bank_h", "p1", "boar", cast)
	var hear_boar: Animal = wanderers.beasts(hear_id)[0] if not wanderers.beasts(hear_id).is_empty() else null
	var heard_at := -1
	if hear_boar != null:
		for i in 1500:
			World.step()
			if heard_at < 0 and not heard.is_empty():
				heard_at = World.distance(hear_boar.tile, kin.tile)
			if World.distance(hear_boar.tile, kin.tile) <= 2:
				break
		_check(heard.size() == 1 and heard[0][0] == kin and heard[0][1] == hear_id and heard_at >= 0 and heard_at <= Companion.HEARING_RANGE,
			"she hears it coming within her hearing, once (%d told, at %d cells)" % [heard.size(), heard_at])
	for each in wanderers.beasts(hear_id):
		World.despawn(each)
	World.despawn(kin)
	fisher.hp = fisher.max_hp
	# Brought down with his blow.
	wanderers.clear()
	overcome.clear()
	var down_id := wanderers.come("bank_b", "p1", "boar", cast)
	var down: Animal = wanderers.beasts(down_id)[0] if not wanderers.beasts(down_id).is_empty() else null
	if down != null:
		World.damage(down, down.hp, fisher)
		World.step()
		_check(not wanderers.ids().has(down_id) and overcome.size() == 1 and overcome[0][2] == "brought down",
			"killed by his blow: told brought down (%s)" % [overcome.map(func(o: Array) -> String: return o[2])])
	# Brought down by another alone, his part none: nothing told.
	wanderers.clear()
	overcome.clear()
	var other := EntityFactory.build(SPECS["P"].merged({"name": "BankOther", "props": {"max_hp": 400}})) as GridEntity
	_room.add_child(other)
	World.spawn(other, Vector2i(30, 3))
	var hers_id := wanderers.come("bank_c", "p1", "boar", cast)
	var hers: Animal = wanderers.beasts(hers_id)[0] if not wanderers.beasts(hers_id).is_empty() else null
	if hers != null:
		World.damage(hers, hers.hp, other)
		World.step()
		_check(not wanderers.ids().has(hers_id) and overcome.is_empty(), "brought down by another alone, his part none: nothing told (%d)" % overcome.size())
	World.despawn(other)
	# The floor: he never strikes; under half it breaks off him.
	wanderers.clear()
	fisher.hp = fisher.max_hp
	bites.clear()
	var floor_id := wanderers.come("bank_d", "p1", "boar", cast)
	var floor_boar: Animal = wanderers.beasts(floor_id)[0] if not wanderers.beasts(floor_id).is_empty() else null
	if floor_boar != null:
		for i in 3000:
			World.step()
			if fisher.hp * 2 < fisher.max_hp:
				World.step()
				break
		_check(fisher.hp * 2 < fisher.max_hp and fisher.hp > 0 and not World.is_downed(fisher) and not floor_boar.drawn,
			"he never strikes: under half (%d/%d) it breaks off him, not drawn (%s)" % [fisher.hp, fisher.max_hp, floor_boar.drawn])
		var bit_after := false
		var hp_then := fisher.hp
		for i in 600:
			World.step()
			if fisher.hp < hp_then:
				bit_after = true
				break
		_check(not bit_after, "and bites him no more (%d)" % fisher.hp)
		var his := bites.filter(func(b: Array) -> bool: return b[0] == fisher).map(func(b: Array) -> int: return b[1])
		_check(his == [17, 14, 11, 8], "a fisher who never strikes, alone: his hp bite by bite %s, the lowest 8 of 20" % [his])
		_check(bites_after.call(floor_id).is_empty(), "and no bite on anyone after it is told (%s)" % [bites_after.call(floor_id)])
	for each in wanderers.beasts(floor_id):
		World.despawn(each)
	# 983 amended (1) (playtest, joined): he never strikes, she fights it beside
	# him; then both fight it. Driven off under half its own hp, it is told
	# overcome, and no bite lands on him or her after (its charge at him ran
	# on, two bites more).
	for both in [false, true]:
		wanderers.clear()
		fisher.hp = fisher.max_hp
		World._relocate(fisher, Vector2i(10, 3))
		var her := EntityFactory.build(SPECS["P"].merged({"name": "BankHer", "props": {"max_hp": 400}})) as GridEntity
		_room.add_child(her)
		World.spawn(her, Vector2i(10, 4))
		bites.clear()
		var fight_id := wanderers.come("bank_g" if both else "bank_s", "p1", "boar", cast)
		var fought: Animal = wanderers.beasts(fight_id)[0] if not wanderers.beasts(fight_id).is_empty() else null
		if fought != null:
			for i in 3000:
				World.step()
				if fought.spawned and fought.hp > 0 and World.distance(fought.tile, her.tile) <= 2 and i % 12 == 0:
					World.damage(fought, 2, her)
				if both and fought.spawned and fought.hp > 0 and World.distance(fought.tile, fisher.tile) <= 1 and i % 12 == 6:
					World.damage(fought, 2, fisher)
				if not wanderers.ids().has(fight_id):
					break
			var his := bites.filter(func(b: Array) -> bool: return b[0] == fisher).map(func(b: Array) -> int: return b[1])
			_check(told_at.has(fight_id) and bites_after.call(fight_id).is_empty(),
				"%s: told overcome, and no bite on him or her after (%s; his hp bite by bite %s)"
				% ["he and she fight it" if both else "he never strikes, she fights it", bites_after.call(fight_id), his])
		for each in wanderers.beasts(fight_id):
			World.despawn(each)
		World.despawn(her)
	# Off: whom it sees first.
	wanderers.clear()
	Wanderers.BANK_BOAR = false
	var off_id := wanderers.come("bank_e", "p1", "boar", cast)
	var off: Animal = wanderers.beasts(off_id)[0] if not wanderers.beasts(off_id).is_empty() else null
	if off != null:
		_check(off._drawn_foe(null) == null and off.drawn_to == fisher, "flag off: its charge goes at whom it sees, as before 983")
		World.despawn(off)
	wanderers.clear()
	# One that cannot come tells economy (flag off as on).
	var economy_was := World.economy
	var told := FakeMissedEconomy.new()
	World.economy = told
	World._relocate(fisher, Vector2i(10, 3))
	var missed_id := wanderers.come("bank_f", "p1", "boar", Vector2i(-50, -50))
	_check(missed_id == "" and told.missed == [["bank_f", "p1"]],
		"no dry cell by the cast: none comes, and economy is told so (%s)" % [told.missed])
	World.economy = economy_was
	Wanderers.BANK_BOAR = was
	wanderers.heard.disconnect(on_heard)
	wanderers.overcome.disconnect(on_overcome)
	World.entity_damaged.disconnect(watch)
	World.entity_damaged.disconnect(note_bite)
	wanderers.overcome.disconnect(note_told)
	World.outdoor = false
	World.spawn_spec = Callable()
	wanderers.player_of = Callable()
	World.despawn(fisher)


## An economy that notes Wanderers' wanderer_missed (983).
class FakeMissedEconomy extends Economy:
	var missed: Array = []

	func wanderer_missed(pond: String, player_id: String) -> void:
		missed.append([pond, player_id])


## Decision 814: the hill cat. Its perch's place read (kind "perch",
## "watch"); laid on its perch, lying, unsaved; a player on its watch looking
## away is pounced on (a told line, hurt, never to 0); one looking its way
## spots it (once, World.cat_spotted) and is let be; one who steps off the
## line is missed and it lands open; under half it breaks off and is gone
## out of sight, its perch closed; killed, closed longer.
func _test_hill_cat() -> void:
	print("
== the hill cat (814): lies up, pounces on the unwary, lets be who spots it ==")
	Monster.idling = true
	var warnings: Array[String] = []
	var read := Level.places_from({"places": {"p": {"at": [1, 1], "kind": "perch", "watch": [[2, 2], [3, 3]]}}}, warnings)
	_check(read.get("p", {}).get("kind") == "perch" and read["p"].get("watch") == [Vector2i(2, 2), Vector2i(3, 3)] and warnings.is_empty(),
		"a perch place and its watch are read (%s; %s)" % [read.get("p", {}), warnings])
	var rows: Array[String] = ["#".repeat(40)]
	for y in 9:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	_raid_room(rows, Vector2i(35, 5))
	World.outdoor = true
	HillCat.clear_perches()
	var watch: Array = []
	for x in range(6, 10):
		for y in range(3, 8):
			watch.append(Vector2i(x, y))
	var place := {"key": "perch_t", "cell": Vector2i(5, 5), "watch": watch}
	var cat := HillCat._lay("t/perch_t", place)
	_check(cat != null and cat.tile == Vector2i(5, 5) and cat.lying() and HillCat.on_perch("t/perch_t") == cat
		and cat.watch.size() == watch.size(), "a cat lies up on its perch")
	if cat == null:
		return
	_check(Snapshot._entries([cat] as Array[GridEntity]).is_empty(), "never saved")
	cat.pounce["day_reach"] = cat.pounce["reach"]  # Its night reach, whatever the hour here.
	var walker := EntityFactory.build(SPECS["P"].merged({"name": "Walker", "props": {"max_hp": 20}})) as Player
	_room.add_child(walker)
	walker.player_id = "p1"
	World.spawn(walker, Vector2i(8, 5))
	walker.protected = false
	World.face(walker, Vector2i(1, 0))  # Eyes ahead, away from the rocks.
	var spotted: Array = []
	var on_spotted := func(c: GridEntity, pid: String) -> void: spotted.append([c, pid])
	World.cat_spotted.connect(on_spotted)
	var hp0 := walker.hp
	for i in 40:
		World.step()
		if walker.hp < hp0:
			break
	_check(walker.hp == hp0 - int(cat.pounce["damage"]) and not cat.lying() and World.distance(cat.tile, walker.tile) <= 1 and spotted.is_empty(),
		"one walking on below, eyes ahead, is pounced on: %d hurt, the cat beside them at %s" % [hp0 - walker.hp, cat.tile])
	# Off its perch it fights as a bold predator, alone: no cautious holding
	# back for mates who never come (its roll a cautious one's, its temper bold).
	cat.boldness = 0.1
	var after := walker.hp
	var struck_at := -1
	var from := World.tick
	for i in 60:
		World.step()
		if walker.hp < after:
			struck_at = World.tick - from
			break
	_check(struck_at >= 0 and struck_at <= 40, "after its pounce, off its perch, it fights on alone (struck again after %d ticks)" % struck_at)
	walker.hp = walker.max_hp
	# Never downed by it.
	World.despawn(cat)
	var cat2 := HillCat._lay("t/perch_t", place, true)
	cat2.pounce["day_reach"] = cat2.pounce["reach"]
	walker.hp = 3
	walker.protected = false
	for i in 40:
		World.step()
		if walker.hp < 3:
			break
	_check(walker.hp == 1 and not World.is_downed(walker), "a pounce never downs: left at %d" % walker.hp)
	World.despawn(cat2)
	walker.hp = walker.max_hp
	# Spotted first: let be.
	var cat3 := HillCat._lay("t/perch_t", place, true)
	cat3.pounce["day_reach"] = cat3.pounce["reach"]
	World.face(walker, Vector2i(-1, 0))  # Looking up at the rocks.
	for i in HillCat.SPOT_LOOK_TICKS - 1:
		World.step()
	_check(not cat3.spotted_by("p1") and walker.hp == walker.max_hp, "a look takes a while: not spotted at once, and not pounced on mid-look")
	for i in 60:
		World.step()
	_check(cat3.spotted_by("p1") and spotted.size() == 1 and walker.hp == walker.max_hp and cat3.lying(),
		"one looking its way spots it (once) and is let be (%s, %d hp)" % [spotted.size(), walker.hp])
	cat3.mark_spotted("p1")
	_check(spotted.size() == 1, "spotted once a cat a player")
	# Stepped off the line: missed, it lands open.
	World.despawn(cat3)
	var cat4 := HillCat._lay("t/perch_t", place, true)
	cat4.pounce["day_reach"] = cat4.pounce["reach"]
	World.face(walker, Vector2i(1, 0))
	for i in 10:
		World.step()
		if not cat4._move.is_empty():
			break
	_check(not cat4._move.is_empty(), "it crouches for the walker (a told pounce)")
	World._relocate(walker, Vector2i(8, 8))
	for i in 20:
		World.step()
		if cat4.tile != Vector2i(5, 5):
			break
	_check(walker.hp == walker.max_hp and cat4.tile == Vector2i(8, 5), "stepped off the line: missed, it lands where they stood (%s)" % cat4.tile)
	# A cell beside the aim, as a path bends round the rocks: still under its
	# paws (the told line 3 wide); two off, clear.
	for off in [1, 2]:
		World.despawn(cat4)
		cat4 = HillCat._lay("t/perch_t", place, true)
		cat4.pounce["day_reach"] = cat4.pounce["reach"]
		walker.hp = walker.max_hp
		walker.protected = false
		World._relocate(walker, Vector2i(8, 5))
		World.face(walker, Vector2i(1, 0))
		for i in 12:
			World.step()
			if not cat4._move.is_empty():
				break
		World._relocate(walker, Vector2i(8, 5 + off))
		for i in 20:
			World.step()
			if cat4._move.is_empty():
				break
		_check((walker.hp < walker.max_hp) == (off == 1),
			"one %d cell%s beside the aimed cell at the landing is %s (%d hp)" % [off, "" if off == 1 else "s", "hit" if off == 1 else "clear", walker.hp])
	# A walker who keeps on: it aims at where they will be (the lead), and
	# one walking on blind is hit there; one who stops at the tell is missed.
	for stops in [false, true]:
		World.despawn(cat4)
		cat4 = HillCat._lay("t/perch_t", place, true)
		cat4.pounce["day_reach"] = cat4.pounce["reach"]
		walker.hp = walker.max_hp
		walker.protected = false
		World._relocate(walker, Vector2i(8, 3))
		World.face(walker, Vector2i(1, 0))
		walker.move_ticks = 4.0
		walker.next_move_tick = 0
		var crouch_at: Vector2i = HillCat.NO_TILE
		for i in 60:
			if crouch_at == HillCat.NO_TILE and not cat4._move.is_empty():
				crouch_at = walker.tile
			var walking: bool = walker.tile.y < 9 and not (stops and crouch_at != HillCat.NO_TILE)
			if walking:
				World.try_move(walker, Vector2i(0, 1))  # A cell every 4 ticks, eyes down the way: its lead about 3 on.
			World.step()
			if walker.hp < walker.max_hp or (crouch_at != HillCat.NO_TILE and cat4._move.is_empty()):
				break
		if stops:
			_check(crouch_at != HillCat.NO_TILE and walker.hp == walker.max_hp,
				"one who stops at the tell is missed (crouched at them on %s, they stood at %s)" % [crouch_at, walker.tile])
		else:
			_check(crouch_at != HillCat.NO_TILE and crouch_at.y < 7 and walker.hp == walker.max_hp - int(cat4.pounce["damage"]),
				"a walker walking on blind is hit at their lead (crouched with them on %s, hit on %s)" % [crouch_at, walker.tile])
	World._relocate(walker, Vector2i(8, 5))
	walker.hp = walker.max_hp
	walker.move_ticks = 2.5
	# Beaten off: gone out of sight, its perch closed.
	World.damage(cat4, cat4.hp - cat4.max_hp / 2 + 1, walker)
	for i in 30:
		World.step()
		if cat4._broke_off:
			break
	World.step()
	var broken_pace: float = cat4.move_ticks
	var lay_hurt := false
	var slunk := false
	for i in 500:  # The walker stands where they were, the cat in their sight: not following.
		World.step()
		lay_hurt = lay_hurt or cat4._lying_hurt
		slunk = slunk or cat4._slinking
		if not cat4.spawned:
			break
	var cat_at := cat4.tile
	var walker_at := walker.tile
	World.despawn(walker)
	print("  (the cat at %s, the walker at %s)" % [cat_at, walker_at])
	_check(not cat4.spawned and lay_hurt and slunk and HillCat.on_perch("t/perch_t") == null and broken_pace == HillCat.BROKEN_PACE and int(HillCat._perches["t/perch_t"]["closed_until"]) > World.steps,
		"under half it breaks off, lies up hurt, and with nobody coming after it (one standing in sight) it limps off and is gone, its perch empty a while")
	# Followed: it runs a short way, bleeding, and lies up hurt; a walker who
	# follows the trail finds it there and it fights where it lies.
	HillCat.clear_perches()
	var fields_outdoor_was: bool = World.fields.outdoor
	World.fields.outdoor = true  # Blood is marked out of doors (764).
	var blood_was: Dictionary = World.blood.duplicate(true)
	var cat6 := HillCat._lay("t/perch_t", place, true)
	var chaser := EntityFactory.build(SPECS["P"].merged({"name": "Chaser", "props": {"max_hp": 20}})) as Player
	_room.add_child(chaser)
	chaser.player_id = "p2"
	World.spawn(chaser, Vector2i(6, 5))
	chaser.protected = false
	cat6._lying = false
	World.damage(cat6, cat6.hp - cat6.max_hp / 2 + 1, chaser)
	var broke_from := cat6.tile
	var bled := 0
	var found := false
	var fled_after := 0
	for i in 400:
		if cat6._lying_hurt and not found and World.distance(chaser.tile, cat6.tile) > 1:
			var way := (cat6.tile - chaser.tile).clamp(Vector2i(-1, -1), Vector2i(1, 1))
			World.try_move(chaser, way)
		World.step()
		if not cat6.spawned:
			break
		if cat6._roused and not found:
			found = true
			broke_from = cat6.tile
		if found:
			fled_after = maxi(fled_after, World.distance(cat6.tile, broke_from))
			if i % 6 == 0:
				World.damage(cat6, 3, chaser)
	for cell: Vector2i in World.blood.get(World.fields.level, {}):
		bled += 1
	_check(found and not cat6.spawned and fled_after <= 1 and bled >= 3,
		"broken, it runs a short way bleeding (%d marks), lies up hurt, and a walker who follows finds it and finishes it where it lies (moved %d once found)" % [bled, fled_after])
	World.despawn(chaser)
	World.fields.outdoor = fields_outdoor_was
	World.blood = blood_was  # Its trail is not the next test's.
	# Killed: closed longer.
	HillCat.clear_perches()
	var cat5 := HillCat._lay("t/perch_t", place, true)
	World.damage(cat5, cat5.hp + 5)
	_check(int(HillCat._perches.get("t/perch_t", {}).get("closed_until", 0)) >= World.steps + int(HillCat.KILLED_DAYS * DayNight.day_steps) - 1,
		"killed, its perch is empty for %.0f days" % HillCat.KILLED_DAYS)
	# The perches' own laying: Holdings' perch place (its watch carried), an
	# awake zone, the perch out of the player's sight.
	HillCat.clear_perches()
	var zone_name: String = World.zone.name
	Level.register(zone_name, Level.image_from_rows(rows), null, {"outdoor": true, "places": {
		"perch_z": {"at": [5, 5], "kind": "perch", "watch": [[6, 5], [7, 5]]}}})
	var held_was := World.holdings
	var names: Array[String] = [zone_name]
	World.holdings = Holdings.new(WorldMap.build(names), Factions.read(), {})
	var far := EntityFactory.build(SPECS["P"].merged({"name": "FarOff"})) as Player
	_room.add_child(far)
	World.spawn(far, Vector2i(38, 8))
	World.step()
	HillCat.step_perches()
	var laid := HillCat.on_perch("%s/perch_z" % zone_name)
	_check(laid != null and laid.tile == Vector2i(5, 5) and laid.watch.size() == 2 and laid.perch == "%s/perch_z" % zone_name,
		"step_perches lays a cat on an empty perch of an awake zone, its watch from Holdings")
	World.despawn(far)
	World.holdings = held_was
	World.cat_spotted.disconnect(on_spotted)
	HillCat.clear_perches()
	World.outdoor = false
	World.spawn_spec = Callable()


func _test_raid_takes() -> void:
	print("\n== a raider kills a player, but a companion it beats down is taken ==")
	Monster.idling = false
	var raids := _raid_room(["##########", "#........#", "#........#", "##########"], Vector2i(8, 1))
	raids.enter({"id": "g4", "faction": "goblins", "strength": 1.0, "town": "t"}, World.zone.name, Vector2i(2, 1))
	var raider := raids.raiders("g4")[0]
	var companion := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow",
		"props": {"max_hp": 10}}) as Companion
	companion.keeper_id = "p1"
	_room.add_child(companion)
	World.spawn(companion, Vector2i(5, 2))
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Pat", "props": {"max_hp": 10}})) as GridEntity
	_room.add_child(player)
	World.spawn(player, Vector2i(7, 2))
	var taken: Array = []
	var died: Array = []
	World.entity_taken.connect(func(e: GridEntity, by: String) -> void: taken.append([e, by]))
	var on_died := func(e: GridEntity, _cause: StringName) -> void: died.append(e)
	World.entity_died.connect(on_died)
	World.damage(companion, 999, raider)
	_check(taken.size() == 1 and taken[0][0] == companion and taken[0][1] == "g4" and companion.hp == 1
			and not died.has(companion), "a companion beaten down by a raider is taken, at 1 hp, not killed")
	_check(raids.carries("g4")["captives"] == ["companion:p1"], "and the group carries her off (%s)" % [raids.carries("g4")])
	World.damage(player, 999, raider)
	_check(died.has(player), "a player it beats down dies")
	var freed: Array[String] = []
	World.companion_freed = func(who: String, place: String) -> void: freed.append(who + "@" + place)
	World.damage(raider, 999)
	World.step()
	_check(freed == ["p1@"], "the group beaten, the companion it took is free, back beside her player (%s)" % [freed])
	World.companion_freed = Callable()
	World.entity_died.disconnect(on_died)
	World.spawn_spec = Callable()
	raids.clear()
	Monster.idling = true


## Wild: out of doors, under one kind of weather always (Weather.KINDS);
## the way the wind blows then.
func _outdoors(kind: String) -> Vector2:
	Weather.use({"default": {"weights": {kind: 1}}})
	World.fields.outdoor = true
	World.fields.update_weather(DayNight.now())
	return World.fields.weather.get("wind_dir", Vector2.ZERO)


func _indoors() -> void:
	World.fields.outdoor = false
	World.fields.update_weather(DayNight.now())
	Weather.reload()


func _test_wild_kinds() -> void:
	print("\n== animals are rows of monsters.json of side wild: Animals, of no side but their herd's ==")
	_check(Animal.is_wild("deer") and Animal.is_wild("wolf") and not Animal.is_wild("imp"), "deer and wolves are wild, imps not")
	var labels := ["deer", "stag", "boar", "rabbit", "wolf", "imp"].map(
			func(kind: String) -> String: return str(Level._spec_for("monster_" + kind, Level.MONSTER_TYPES).get("label", "")))
	# The plate row (11-13): an imp has its kind's label too, so a plate names
	# what a creature is, never a number: two imps both read "Imp", as two
	# wolves read "Wolf"; a named one (716) its own name.
	_check(labels == ["Wild doe", "Wild stag", "Wild boar", "Wild rabbit", "Wolf", "Imp"],
			"a spec is labelled by its kind, no number, an imp's too (%s)" % [labels])
	_check(["deer", "stag", "boar", "rabbit", "wolf"].all(func(kind: String) -> bool: return Monster.art_of(kind) == "creature." + kind),
			"each animal names its creature slot")
	_check(Level._spec_for("monster_deer", Level.MONSTER_TYPES)["script"] == Level.ANIMAL
			and Level._spec_for("monster_imp", Level.MONSTER_TYPES)["script"] == Level.MONSTER, "a level's deer is an Animal")
	var e := _build(["##########", "#d.D.o.i.#", "##########"])
	var doe: Animal = e["d"][0]
	_check(doe._same_side(e["D"][0]) and not doe._same_side(e["o"][0]) and not doe._same_side(e["i"][0]),
			"a doe's side: the stag (her herd), not a boar or an imp")
	_check(not (e["i"][0] as Monster)._same_side(e["o"][0]) and not (e["i"][0] as Monster)._same_side(doe),
			"an imp's side has no animals in it")


## A kind as a player reads it (voice, 11-13: the label wherever a player
## reads a kind, never its id): the plates' new labels in the tally, the bane
## mark and the win line; one of a kind ("The old grey") keeps its "the" and
## takes no count or plural, and is never "The the old grey".
func _test_kind_words() -> void:
	print("%s== a kind reads as its label: orcs, crypt guards, draugr, the old grey ==" % char(10))
	_check(World.kind_count("brute", 1) == "1 orc" and World.kind_count("sneak", 3) == "3 kobolds" and World.kind_count("imp", 2) == "2 imps"
		and World.kind_count("skeleton_guard", 2) == "2 crypt guards",
		"the tally names the label: %s, %s, %s" % [World.kind_count("brute", 1), World.kind_count("sneak", 3), World.kind_count("skeleton_guard", 2)])
	_check(World.kind_plural("wolf") == "wolves" and World.kind_plural("draugr") == "draugr" and World.kind_plural("person") == "people",
		"a given plural lower-cased, never \"draugrs\" (%s, %s)" % [World.kind_plural("wolf"), World.kind_plural("draugr")])
	_check(World.kind_count("old_wolf", 1) == "the old grey" and World.kind_count("old_wolf", 2) == "the old grey twice"
		and World.kind_plural("old_wolf") == "the old grey",
		"one of a kind: no count, no plural (%s; %s)" % [World.kind_count("old_wolf", 1), World.kind_count("old_wolf", 2)])
	_check(World.bane_mark("brute") == "orc-bane" and World.bane_mark("imp") == "imp-bane" and World.bane_mark("skeleton_guard") == "the bane of crypt guards"
		and World.bane_mark("old_wolf") == "the old grey's bane",
		"bane: one word hyphenates, two read \"the bane of\" (%s, %s, %s)" % [World.bane_mark("brute"), World.bane_mark("skeleton_guard"), World.bane_mark("old_wolf")])
	_check(World.the_label(str(Monster.kinds()["old_wolf"]["label"])) == "The old grey" and World.the_label("Imp") == "The imp",
		"the win line: \"%s\", never \"The the old grey\"" % World.the_label(str(Monster.kinds()["old_wolf"]["label"])))


func _test_wild_prey() -> void:
	print("\n== prey grazes; it bolts from whoever it sees, and the herd with it ==")
	Monster.idling = true
	var e := _build(["####################", "#..................#", "#.........d.D......#", "#..................#",
		"#..................#", "####################"], {"d": {"facing": Vector2i(-1, 0)}})
	var doe: Animal = e["d"][0]
	var stag: Animal = e["D"][0]
	doe.sight_range = 9
	stag.sight_range = 9
	for i in 80:
		World.step()
	_check(doe.alert == Monster.Alert.IDLE and (doe.pose == Monster.Pose.SIT or stag.pose == Monster.Pose.SIT),
			"nobody about: they graze (head down between strolls)")
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Hunter"})) as GridEntity
	_room.add_child(player)
	World.spawn(player, doe.tile + Vector2i(-4, 0))
	World.face(doe, Vector2i(-1, 0))
	doe.pose = Monster.Pose.STAND
	var cries: Array[StringName] = []
	doe.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	World.step()
	World.step()
	_check(doe.alert == Monster.Alert.FLEEING and cries == [&"rout"], "the doe sees a hunter and bolts, crying (%s %s)" % [Monster.Alert.keys()[doe.alert], cries])
	World.step()
	_check(stag.alert == Monster.Alert.FLEEING, "the stag of her herd bolts with her")
	var before := World.distance(doe.tile, player.tile)
	for i in 25:
		World.step()
	_check(World.distance(doe.tile, player.tile) > before, "away from the hunter (%d off)" % World.distance(doe.tile, player.tile))


func _test_wild_ears() -> void:
	print("\n== a step heard: head up, turned to it; a fight heard: off ==")
	Monster.idling = true
	var e := _build(["##############", "#............#", "#....r.......#", "#............#", "##############"],
		{"r": {"facing": Vector2i(1, 0)}})
	var rabbit: Animal = e["r"][0]
	rabbit.sight_range = 0  # Sees nothing: ears only.
	World.noise(rabbit.tile + Vector2i(-3, 0), 3, &"step", null)
	World.step()
	_check(rabbit.alert == Monster.Alert.SUSPICIOUS and rabbit.facing == Vector2i(-1, 0) and rabbit.pose == Monster.Pose.STAND,
			"a step behind it: it turns to it, head up, and stays (%s, %s)" % [Monster.Alert.keys()[rabbit.alert], rabbit.facing])
	World.noise(rabbit.tile + Vector2i(-3, 0), Senses.NOISE_FIGHT, &"fight", null)
	World.step()
	_check(rabbit.alert == Monster.Alert.FLEEING, "a fight: it bolts")


## Worn armour clanks (676 1b, physics' World.try_move; Jeff: "armor should
## add a clank sound that scares prey"): its own kind beside the step, so
## game bolts from it within its reach, turns only to a step, and a monster
## goes to look.
## A band counts its own (Jeff on v0.1.186, the barrow: "the grave robbers
## tend to scatter upon us entering the room not putting up a fight even
## though theres 4 of them"): four cowards spread over a room stand against
## a player and a companion; with two of them down, the rest may break. A
## pair is no band (band_min), and none closes on one in his spawn grace.
func _test_band_stands() -> void:
	print("\n== four robbers stand against two; two down, the rest may break; a pair holds back; the spawn grace holds ==")
	Monster.idling = false
	var e := _build(["##################", "#................#", "#.........x......#", "#............x...#", "#......P........#",
		"#......P........#", "#..........x.....#", "#.............x..#", "#................#", "##################"])
	var band: Array = e["x"]
	for robber: Monster in band:
		robber.temper = Monster.Temper.COWARDLY
		robber.sight_range = 8  # A lit room, eyes all round: they see the two come in.
		robber.senses.cone_cos = -1.0
	var broke := []
	for i in 40:
		World.step()
		for robber: Monster in band:
			if robber.alert == Monster.Alert.FLEEING and not robber in broke:
				broke.append(robber)
	var fighting := band.filter(func(r: Monster) -> bool: return r.alert == Monster.Alert.FIGHTING)
	var closed := band.filter(func(r: Monster) -> bool: return e["P"].any(func(p: GridEntity) -> bool: return World.are_adjacent(r.tile, p.tile)))
	_check(broke.is_empty() and fighting.size() == 4 and closed.size() >= 2,
			"four against two: none breaks, they close and fight (%d broke, %d fighting, %d at them)" % [broke.size(), fighting.size(), closed.size()])
	for robber: Monster in [band[0], band[1]]:
		robber.hp = robber.max_hp
		World.despawn(robber)
	var rest: Array = [band[2], band[3]]
	for robber: Monster in rest:
		robber.hp = robber.max_hp
	for i in 10:
		World.step()
	_check(rest.all(func(r: Monster) -> bool: return r.alert != Monster.Alert.FLEEING),
			"two down: the pair left is no band, but not alone either: they fight on, as a pair did")
	rest[0].hp = rest[0].max_hp / 2  # Under a coward's FLEE_BELOW: it breaks, crying a rout.
	for i in 10:
		World.step()
	_check(rest[0].alert == Monster.Alert.FLEEING and rest[0]._ran_to_call and rest[1].alert == Monster.Alert.FIGHTING,
			"one of them hurt: it runs to call, no rout, and the other fights on (806 amended (9); %s)" % [rest.map(func(r: Monster) -> String: return Monster.Alert.keys()[r.alert])])
	# A pair is no band (band_min 3): it holds back as before 698.
	e = _build(["##################", "#................#", "#.........x......#", "#......P.........#",
		"#......P.........#", "#..........x.....#", "#................#", "##################"])
	for robber: Monster in e["x"]:
		robber.temper = Monster.Temper.CAUTIOUS
		robber.sight_range = 8
		robber.senses.cone_cos = -1.0
	for i in 40:
		World.step()
	var pair_at := (e["x"] as Array).filter(func(r: Monster) -> bool: return e["P"].any(func(p: GridEntity) -> bool: return World.are_adjacent(r.tile, p.tile)))
	_check(pair_at.is_empty(), "a pair of cautious ones against two: they hold back, as before (%d at them)" % pair_at.size())
	# One just come back (spawn grace, Main.SPAWN_GRACE_TICKS): no band closes on him.
	e = _build(["############", "#..........#", "#..a...a...#", "#....P.....#", "#..a...a...#", "#....a.....#", "############"])
	var back: GridEntity = e["P"][0]
	for imp: Monster in e["a"]:
		imp.temper = Monster.Temper.CAUTIOUS
		imp.sight_range = 8
		imp.senses.cone_cos = -1.0
	World.protect(back, 30)
	var full: int = back.hp
	var aimed := false
	for i in 28:  # The grace ends on its 30th tick.
		World.step()
		aimed = aimed or (e["a"] as Array).any(func(m: Monster) -> bool: return m.target == back)
	_check(back.hp == full and not aimed, "five beside one in his spawn grace: none goes for him (%d of %d hp)" % [back.hp, full])
	for i in 30:
		World.step()
	_check((e["a"] as Array).any(func(m: Monster) -> bool: return m.target == back), "the grace over, they do")
	Monster.idling = true


func _test_clank() -> void:
	print("\n== a clank heard: game bolts, a monster goes to look; a step only turns it ==")
	Monster.idling = true
	var e := _build(["####################", "#P.................#", "#........r.........#", "#..................#",
		"####################"], {"r": {"facing": Vector2i(1, 0)}})
	var rabbit: Animal = e["r"][0]
	var player: GridEntity = e["P"][0]
	rabbit.sight_range = 0  # Sees nothing: ears only.
	var off := rabbit.tile + Vector2i(-6, 0)
	player.step_gap = Animal.STALK_STEP_TICKS + 1  # A stalk's slow step (764): unheeded.
	World.noise(off, 6, &"step", player)
	World.step()
	_check(rabbit.alert == Monster.Alert.IDLE, "a slow step 6 off (a stalk): unheeded (764)")
	player.step_gap = 3  # Walking on: hurried.
	World.noise(off, 6, &"step", player)
	World.step()
	_check(rabbit.alert == Monster.Alert.SUSPICIOUS and rabbit.facing == Vector2i(-1, 0),
			"a step 6 off, heard: it turns to it and stays (%s)" % Monster.Alert.keys()[rabbit.alert])
	World.noise(off, 5, &"clank", player)
	World.step()
	_check(rabbit.alert != Monster.Alert.FLEEING, "a clank that carries 5, from 6 off: not heard (%s)" % Monster.Alert.keys()[rabbit.alert])
	World.noise(off, 8, &"clank", player)
	World.step()
	_check(rabbit.alert == Monster.Alert.FLEEING, "a clank that carries 8: it bolts (%s)" % Monster.Alert.keys()[rabbit.alert])
	Monster.idling = false
	e = _build(["##########", "#........#", "#...b....#", "#........#", "#........#", "#.......P#", "##########"],
			{"b": {"facing": Vector2i(0, -1)}})
	var brute: Monster = e["b"][0]
	brute.sight_range = 3
	World.noise(Vector2i(8, 4), 8, &"clank", e["P"][0])
	World.step()
	_check(brute.alert == Monster.Alert.SUSPICIOUS and brute._lead == Vector2i(8, 4), "a monster hears it: it goes to look (%s, %s)" % [
		Monster.Alert.keys()[brute.alert], brute._lead])
	Monster.idling = true


## A miss lands with a thud (397 amended (2); Jeff's hunting: "you want to
## have distance"): game beside where the arrow fell bolts, far from the bow.
func _test_wild_shot_near() -> void:
	print("
== a shot that misses lands with a thud: game beside it bolts, far from the bow ==")
	Monster.idling = true
	var e := _build(["######################", "#....................#", "#.m..................#", "#....................#",
		"######################"])
	var archer: Monster = e["m"][0]
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
	var verb := Items.verb_of("bow")
	var step := (verb["steps"] as Array).size() - 1
	var aim: Dictionary = World.shot_aim(archer, 0.0, int(verb["steps"][step]))
	var fell: Vector2i = aim["cell"]
	var spec := {"script": "res://sim/animal.gd", "shape": "capsule", "kind": "rabbit", "name": "ShotRabbit", "tile": fell + Vector2i(0, 1)}
	var rabbit := EntityFactory.build(spec) as Animal
	_room.add_child(rabbit)
	World.spawn(rabbit, fell + Vector2i(0, 1))
	rabbit.sight_range = 0  # Ears only.
	_check(World.distance(archer.tile, rabbit.tile) > World.NOISE_BOW + 1, "the rabbit far beyond the bow's own noise (%d cells)" % World.distance(archer.tile, rabbit.tile))
	World.step()
	_check(rabbit.alert != Monster.Alert.FLEEING, "it grazes on")
	_check(World.shoot(archer, 0.0, step) == null, "a shot along the row, past it")
	World.step()
	_check(rabbit.alert == Monster.Alert.FLEEING, "the arrow falls beside it with a thud: it bolts (%s)" % Monster.Alert.keys()[rabbit.alert])
	World.despawn(rabbit)


## Smooth where it is seen (Jeff's hunting: "the stag started to run and
## phase glitch while at a distance"): past NEAR_TILES a monster on MID
## stepped only on its every MID_EVERY_TICKS think, a cell at twice its
## pace, the client's tween at its pace running and stopping. One fleeing
## keeps every tick, as one with a target does, and so does one walking
## within VIEW_TILES (238 amended (2)): its steps come at its pace.
func _test_far_pace() -> void:
	print("%s== past %d cells, a fleeing stag and a walking brute step at their own pace ==" % [char(10), World.NEAR_TILES])
	Monster.idling = true
	var rows: Array[String] = ["#".repeat(70)]
	for y in 5:
		rows.append("#" + ".".repeat(68) + "#")
	rows.append("#".repeat(70))
	var e := _build(rows)
	var hunter := EntityFactory.build(SPECS["P"].merged({"name": "FarHunter"})) as GridEntity
	_room.add_child(hunter)
	World.spawn(hunter, Vector2i(2, 3))
	var stag := EntityFactory.build({"script": "res://sim/animal.gd", "shape": "capsule", "kind": "stag", "name": "FarStag", "tile": Vector2i(12, 3)}) as Animal
	_room.add_child(stag)
	World.spawn(stag, Vector2i(12, 3))
	stag._pace = 4.4  # Its run a little over MID_EVERY_TICKS (its kind's spread rolls about it): on MID, a cell in 8.
	World.step()
	var gaps: Array[int] = []
	var last := stag.tile
	var at := World.tick
	var fled := true
	for i in 120:
		if i % 15 == 0 and stag.tile.x < 60:
			World.noise(stag.tile - Vector2i(2, 0), Senses.NOISE_FIGHT, &"fight", hunter)  # Kept on the run.
		World.step()
		fled = fled and stag.alert == Monster.Alert.FLEEING
		if stag.tile != last:
			if fled and World.distance(stag.tile, hunter.tile) > World.NEAR_TILES + 1 and World.distance(stag.tile, hunter.tile) <= World.VIEW_TILES:
				gaps.append(World.tick - at)
			last = stag.tile
			at = World.tick
			fled = stag.alert == Monster.Alert.FLEEING  # A flee run out, it stands a moment: not counted.
	_check(gaps.size() >= 4 and gaps.max() <= ceili(stag.move_ticks) + 1,
		"fleeing past %d cells: a cell every %s ticks, its pace %.2f (no MID gap of %d)" % [World.NEAR_TILES, gaps, stag.move_ticks, 2 * World.MID_EVERY_TICKS])
	World.despawn(stag)
	var walker := EntityFactory.build(SPECS["b"].merged({"name": "FarBrute", "tile": Vector2i(26, 3)})) as Monster
	_room.add_child(walker)
	World.spawn(walker, Vector2i(26, 3))
	walker.home = Vector2i(32, 3)  # Away home along its row, in view: it walks there.
	gaps.clear()
	last = walker.tile
	at = World.tick
	for i in 80:
		World.step()
		if walker.tile != last:
			gaps.append(World.tick - at)
			last = walker.tile
			at = World.tick
	var paced := gaps.slice(2)  # Its first steps wait for a think and its tier, as before.
	_check(paced.size() >= 2 and paced.max() < 2 * World.MID_EVERY_TICKS,
		"a brute walking home %d cells off, in view: a cell every %s ticks, its pace %.2f" % [World.distance(walker.tile, hunter.tile), gaps, walker.move_ticks])
	World.despawn(walker)
	World.despawn(hunter)


## A free body standing at the back of its cell (decision 699, enemy-ai's
## side): the cell beside it is out of reach by bodies, so a robber makes for
## a strike cell (World.strike_cells) and strikes from there, never waiting
## at the neighbour it could once strike from.
func _test_strike_cells() -> void:
	print("%s== a robber closes on a free body at the back of its cell from a strike cell ==" % char(10))
	Monster.idling = false
	var rows: Array[String] = ["############"]
	for y in 7:
		rows.append("#..........#")
	rows.append("############")
	var e := _build(rows)
	var player := EntityFactory.build(SPECS["P"].merged({"name": "BackOfCell"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(6, 4))
	player.free_pos = Vector2(6.58, 4.0)  # Its cell still (6, 4); (5, 4) is 1.58 off.
	var robber := EntityFactory.build(SPECS["x"].merged({"name": "Closer", "temperament": "bold", "props": Monster.bodies()["robber"]})) as Monster
	_room.add_child(robber)
	World.spawn(robber, Vector2i(2, 4))
	robber.sight_range = 12
	robber.senses.cone_cos = -1.0
	var struck_at := -1
	var from := World.NO_CELL
	var waited := 0
	var longest := 0
	for i in 80:
		var hp := player.hp
		player.free_pos = Vector2(6.58, 4.0)
		World.step()
		if player.hp < hp and struck_at < 0:
			struck_at = i
			from = robber.tile
		if World.are_adjacent(robber.tile, player.tile) and not World.in_reach(robber, player):
			waited += 1
			longest = maxi(longest, waited)
		else:
			waited = 0
	_check(struck_at >= 0 and struck_at < 60 and longest <= ceili(robber.move_ticks) + 1 and from != Vector2i(5, 4),
			"struck on tick %d from %s (%.2f off), at most %d ticks beside it out of reach (its pace %.1f)" % [struck_at, from, Vector2(from).distance_to(Vector2(6.58, 4.0)), longest, robber.move_ticks])
	World.despawn(robber)
	World.despawn(player)


## Routed in a dungeon (decision 702; Jeff on v0.1.187: "they dont know
## where to run to, they should run to the entrance"): robbers broken deep
## in the barrow run for its entrance, the link up to the wilds (never the
## hidden way down to the deep), and leave by it, gone, not dead; a skeleton
## (bound) and a robber outdoors flee as ever.
func _test_rout_way_out() -> void:
	print("%s== routed robbers run for the barrow's entrance and are gone by it ==" % char(10))
	Monster.idling = false
	var level := Level.load_level("barrow")
	var entrance := Vector2i(40, 1)
	_check(level["links"].any(func(l: Dictionary) -> bool: return l["tile"] == entrance and l["to_map"] == "wilds"),
			"the barrow's entrance, the link to the wilds, at %s" % entrance)
	var e := _build(["###"])
	World.load_terrain(level["terrain"])
	_check(World.ways_out() == [entrance, Vector2i(31, 52)] and World.is_link_cell(Vector2i(52, 16)),
			"its ways out %s: the entrance and the breach (832), the hidden way down not among them" % [World.ways_out()])
	var path: Array[Vector2i] = []
	for cell: Vector2i in level["terrain"]["floor"]:  # The deepest way in from the entrance.
		var way := World.find_path(entrance + Vector2i(0, 1), cell)
		if way.size() > path.size() and not World.is_link_cell(cell):
			path = way
	_check(path.size() >= 13, "a way in from the entrance %d cells deep" % path.size())
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Router"})) as GridEntity
	_room.add_child(player)
	World.spawn(player, path[11])
	var gone: Dictionary = {}
	var left := func(entity: GridEntity) -> void:
		gone[String(entity.name)] = entity.tile
	World.entity_despawned.connect(left)
	var robbers: Array[Monster] = []
	for i in 3:
		var robber := EntityFactory.build(SPECS["x"].merged({"name": "Fleer%d" % i, "props": Monster.bodies()["robber"]})) as Monster
		_room.add_child(robber)
		World.spawn(robber, path[9 - i])
		robbers.append(robber)
	var bones := EntityFactory.build(SPECS["k"].merged({"name": "Bones", "props": Monster.bodies()["skeleton"]})) as Monster
	_room.add_child(bones)
	World.spawn(bones, path[12])
	for robber in robbers:
		robber._flee(player.tile)
	bones._flee(player.tile)
	var ways := robbers.map(func(r: Monster) -> Vector2i: return r._way_out)
	var ticks := 0
	for i in 400:
		World.step()
		ticks += 1
		if gone.size() >= robbers.size():
			break
	_check(ways == [entrance, entrance, entrance] and gone.size() == 3 			and gone.values().all(func(at: Vector2i) -> bool: return World.distance(at, entrance) <= 1),
			"three robbers routed 8 to 10 cells in, the player deeper: making for %s, gone beside it by tick %d (%s)" % [ways, ticks, gone])
	_check(bones._way_out == Monster.NO_TILE and bones.spawned and not gone.has("Bones"),
			"a skeleton routed beside them (bound to its barrow): no way out, still there at %s" % bones.tile)
	World.entity_despawned.disconnect(left)
	# One routed beside the way out: its path there was a bare [] in a ternary,
	# untyped, and the assign failed (playtest's barrow tour, a camp robber at its door).
	var beside := EntityFactory.build(SPECS["x"].merged({"name": "Beside", "props": Monster.bodies()["robber"]})) as Monster
	_room.add_child(beside)
	World.spawn(beside, entrance + Vector2i(0, 1))
	beside._flee(player.tile)
	var sought_out := beside._way_out
	var out_by := -1
	for i in 40:
		World.step()
		if not beside.spawned:
			out_by = i + 1
			break
	_check(sought_out == entrance and out_by > 0,
			"a robber routed beside the entrance: making for it (%s), gone by it at tick %d (at %s)" % [sought_out, out_by, beside.tile])
	if beside.spawned:
		World.despawn(beside)
	World.outdoor = true
	var outside := EntityFactory.build(SPECS["x"].merged({"name": "Outside", "props": Monster.bodies()["robber"]})) as Monster
	_room.add_child(outside)
	World.spawn(outside, path[3])
	outside._flee(player.tile)
	_check(outside._way_out == Monster.NO_TILE and outside.alert == Monster.Alert.FLEEING,
			"a robber routed under the sky: the plain flee, no way out sought")
	World.outdoor = false
	# 702 amended: a level that is its kind's home ("home_kinds") keeps it.
	Level.register("mt_home", Level.image_from_rows(["..."]), null, {"home_kinds": ["robber"]})
	var was_name := World.zone.name
	World.zone.name = "mt_home"
	var homed := EntityFactory.build(SPECS["x"].merged({"name": "Homed", "props": Monster.bodies()["robber"]})) as Monster
	_room.add_child(homed)
	World.spawn(homed, path[8])
	homed._flee(player.tile)
	var sought := homed._way_out
	for i in 120:
		World.step()
	_check(homed.at_home() and sought == Monster.NO_TILE and homed._way_out == Monster.NO_TILE and homed.spawned,
			"a robber routed where robbers are at home: no way out, still there at %s" % homed.tile)
	World.zone.name = was_name
	Level.unregister("mt_home")
	World.despawn(homed)
	World.despawn(outside)
	World.despawn(bones)
	World.despawn(player)


func _test_named() -> void:
	print("\n== a named one (716): its own fixed strength, dies, rises days later with its weapon, never grows ==")
	NamedEnemy.define_for_test("test_named", {"name": "Gorm", "kind": "robber", "rise_days": 1.0,
		"strength": {"hp": 1.5, "damage": 2.0, "speed": 1.0}})
	var events: Array = []
	var on_event := func(id: String, kind: String, player_id: String) -> void: events.append([id, kind, player_id])
	World.named_event.connect(on_event)
	var e := _build(["#######", "#.Px..#", "#######"], {"x": {"named": "test_named"}})
	var gorm: Monster = e["x"][0]
	var player: Player = e["P"][0]
	player.player_id = "p1"
	var spec := gorm.spawn_spec.duplicate(true)
	var base_hp := int(Level.MONSTER_TYPES["robber"]["max_hp"])
	_check(gorm.named_id == "test_named" and str(gorm.spawn_spec.get("label")) == "Gorm", "its name over it (%s)" % gorm.spawn_spec.get("label"))
	_check(gorm.max_hp == roundi(base_hp * 1.5) and gorm.hp == gorm.max_hp, "its hp its kind's times its strength (%d)" % gorm.max_hp)
	var damage := gorm.attack_damage
	var slots := Items.tidy([], Items.CARRIED)  # A robber's hands, as Level arms it.
	slots[Items.RIGHT_HAND] = "dagger"
	gorm.slots = Items.tidy([], Items.CARRIED)
	World.set_slots(gorm, slots)
	spec["props"]["slots"] = Items.tidy([], Items.CARRIED)
	var dagger := World.slot_uid(gorm, Items.RIGHT_HAND)
	_check(dagger != 0 and World.holder_key(gorm) == "named:test_named" and World._names_things(gorm),
			"its dagger held by it by name, which can name it (365)")
	World.damage(gorm, 1, player)
	World.damage(gorm, 1, player)
	_check(events.count(["test_named", "fought", "p1"]) == 1, "fought told once a life (%s)" % [events])
	World.damage(gorm, 999, player)
	var record := World.named_record("test_named")
	_check(not gorm.spawned and not bool(record["alive"]) and events.has(["test_named", "killed_by", "p1"]), "it dies, killed_by told")
	_check(World.items.at_of(dagger) == NamedEnemy.KEPT % "test_named" and int(record["weapon_uid"]) == dagger,
			"its dagger kept for it, not dropped (%s)" % World.items.at_of(dagger))
	_check(not World.named_may_rise(spec), "it does not rise at once")
	World.steps = int(record["returns_at"])
	_check(World.named_may_rise(spec), "it may rise when its day is past")
	var due_was := int(record["returns_at"])
	record["returns_at"] = World.steps + NamedEnemy.rise_steps("test_named") + 100
	_check(World.named_may_rise(spec), "saved under a longer rise than its own now (758): it waits no longer than its rise")
	record["returns_at"] = due_was
	var strength: Dictionary = record["strength"].duplicate()
	for life in 10:
		var back := EntityFactory.build(spec.duplicate(true)) as Monster
		_room.add_child(back)
		World.spawn(back, Vector2i(3, 1))
		if life == 0 or life == 9:
			_check(back.max_hp == roundi(base_hp * 1.5) and back.attack_damage == damage and World.slot_uid(back, Items.RIGHT_HAND) == dagger,
					"life %d: the same numbers and its own dagger in hand" % (life + 2))
		World.damage(back, 999, player)
		World.steps = int(World.named_record("test_named")["returns_at"])
	record = World.named_record("test_named")
	_check(record["strength"] == strength and int(record["lives"]) == 11 and events.count(["test_named", "rose", ""]) == 10,
			"ten risings: strength untouched, lives %d" % int(record["lives"]))
	var faked := record.duplicate(true)
	faked["strength"] = {"hp": 9.0}
	World.set_named_record("test_named", faked)
	_check(World.named_record("test_named")["strength"] == strength, "npc's writes never change its strength")
	World.named_event.disconnect(on_event)
	NamedEnemy.reset_for_test()
	World.steps = 0

## One of the band (714) at [param at]: its kind's spawn, armed as a
## level's (Level.arm), named [param id].
func _band_one(id: String, kind: String, at: Vector2i) -> Monster:
	var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)
	spec["name"] = "Band%s%d" % [id.capitalize(), World.tick]
	spec["tile"] = at
	spec["named"] = id
	Level.arm(spec)
	var one := EntityFactory.build(spec) as Monster
	_room.add_child(one)
	World.spawn(one, at)
	return one


func _test_band() -> void:
	print("\n== the barrow's band (714): Brand the Ox wields the Tomb Sledge, due again 5 minutes after it is won (714 amended (2)); a maul (the hammer) till then; a plain robber cannot lift it ==")
	_build(["###########", "#.........#", "#.........#", "###########"], {}, {}, "mt_band")
	var host := Main.new()
	var trophy_was := NamedEnemy.trophy_s
	World.trophy_due = host.trophy_due
	World.trophy_taken = host.trophy_taken
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as Player
	player.player_id = "p1"
	_room.add_child(player)
	World.spawn(player, Vector2i(1, 1))
	var brand := _band_one("brand", "robber_brute", Vector2i(5, 1))
	var sledge := World.slot_uid(brand, Items.RIGHT_HAND)
	_check(str(brand.spawn_spec.get("label")) == "Brand the Ox" and brand.tactic == Monster.Tactic.HEAVY and World.wielded(brand) == "tomb_sledge"
			and World.holder_key(brand) == "named:brand", "Brand the Ox, a heavy, the Tomb Sledge in his hands (%s)" % World.wielded(brand))
	_check(brand.max_hp == 34, "806 amended (18): Brand at x1.0 hp, his kind's 34 (%d)" % brand.max_hp)
	var crake := _band_one("crake", "robber", Vector2i(8, 2))
	_check(str(crake.spawn_spec.get("label")) == "Crake" and World.wielded(crake) == "dagger", "Crake, a plain robber with his dagger")
	_check(brand.given_name == "Brand the Ox" and brand.boss and crake.given_name == "Crake" and not crake.boss
			and brand.sync.replication_config.has_property(NodePath(".:given_name")) and brand.sync.replication_config.has_property(NodePath(".:boss")),
			"752: their names shown over them, Brand a boss, Crake not, both replicated (%s %s, %s %s)" % [brand.given_name, brand.boss, crake.given_name, crake.boss])
	World.damage(brand, 999, player)
	var cell := World.NO_CELL
	for at: Vector2i in World.zone.ground:
		if sledge in World.ground_uids(at):
			cell = at
	_check(not brand.spawned and cell != World.NO_CELL, "struck down by a player, the Sledge falls where he fell, not kept (%s)" % World.items.at_of(sledge))
	_check(int(World.named_record("brand").get("trophy_won", -1)) == World.steps and not host.trophy_due("p1", "brand", "tomb_sledge")
			and int(World.named_record("brand")["returns_at"]) - World.steps == roundi(300 * World.TICK_RATE),
			"won now: not due again yet, and he rises 5 minutes on (rise_s 300)")
	for kind: String in ["robber", "robber_brute"]:
		var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)  # Unarmed: both hands free.
		spec["name"] = "Bare" + kind.capitalize().replace(" ", "")
		spec["tile"] = cell + Vector2i(0, 1) if World.is_free(cell + Vector2i(0, 1)) else cell + Vector2i(0, -1)
		var one := EntityFactory.build(spec) as Monster
		_room.add_child(one)
		World.spawn(one, spec["tile"])
		_check(World.weapon_near(one) == (World.NO_CELL if kind == "robber" else cell),
				"beside the Sledge, hands free: a %s %s lift it (lifts %.0f kg, it %.0f)" % [kind, "cannot" if kind == "robber" else "can", one.lifts, Items.weight_of("tomb_sledge")])
		World.despawn(one)
	NamedEnemy.trophy_s = 900.0  # Three of his risings, to see him rise twice without it.
	var record := World.named_record("brand")
	World.steps = int(record["returns_at"])
	brand = _band_one("brand", "robber_brute", Vector2i(5, 1))
	_check(World.wielded(brand) == "hammer", "risen before it is due: his maul (the hammer), not a second Sledge (%s)" % World.wielded(brand))
	var maul := World.slot_uid(brand, Items.RIGHT_HAND)
	World.damage(brand, 999, player)
	_check(World.items.at_of(maul) == NamedEnemy.KEPT % "brand", "his maul kept for him, as any named one's (716)")
	World.steps = int(World.named_record("brand")["returns_at"])
	brand = _band_one("brand", "robber_brute", Vector2i(5, 1))
	_check(World.slot_uid(brand, Items.RIGHT_HAND) == maul, "and back in his hands when he rises")
	World.damage(brand, 999, player)
	World.steps = int(World.named_record("brand")["returns_at"])
	brand = _band_one("brand", "robber_brute", Vector2i(5, 1))
	var second := World.slot_uid(brand, Items.RIGHT_HAND)
	_check(World.wielded(brand) == "tomb_sledge" and second != sledge, "trophy_s past since it was won: a Sledge is his again, to be won once more")
	World.damage(brand, 999, null)
	_check(World.items.at_of(second) == NamedEnemy.KEPT % "brand", "felled by no player: the Sledge kept for him, not dropped")
	World.steps = int(World.named_record("brand")["returns_at"])
	brand = _band_one("brand", "robber_brute", Vector2i(5, 1))
	_check(World.slot_uid(brand, Items.RIGHT_HAND) == second, "and he rises with that same Sledge")
	World.damage(brand, 999, player)
	NamedEnemy.trophy_s = trophy_was
	World.steps = int(World.named_record("brand")["returns_at"])
	brand = _band_one("brand", "robber_brute", Vector2i(5, 1))
	_check(World.wielded(brand) == "tomb_sledge" and World.slot_uid(brand, Items.RIGHT_HAND) != second,
			"as set (300 s, his rise's own): won, he is back in 5 minutes with a new Sledge")
	World.trophy_due = Callable()
	World.trophy_taken = Callable()
	host.free()
	World.steps = 0


func _test_din() -> void:
	print("
== wildlife keeps out of the din: a town's, a fire's, a fight's; a doe walks out, a wolf heeds a player's none (740) ==")
	Monster.idling = true
	var rows: Array[String] = ["#".repeat(32)]
	for y in 11:
		rows.append("#" + ".".repeat(30) + "#")
	rows.append("#".repeat(32))
	var town_at := Vector2i(5, 6)
	var cells: Array[String] = []
	for y in 2 * rows.size() - 1:
		cells.append(".".repeat(2 * 32 - 1))
	Level.register("mt_din", Level.image_from_rows(cells), null, {"outdoor": true, "places": {
		"square": {"at": [town_at.x, town_at.y], "kind": "stockpile", "holder": "town", "radius": 2, "worth": 0}}})
	_build(rows, {}, {}, "mt_din")
	var was_holdings := World.holdings
	var was_towns := World.towns
	var names: Array[String] = ["mt_din"]
	World.holdings = Holdings.new(WorldMap.build(names), Factions.read(), {})
	World.towns = null
	World._din_tick = -1000000
	var town := World.din_at(town_at + Vector2i(3, 0))
	_check(town.get("kind") == "town" and is_equal_approx(float(town["radius"]), float(World.din_rules["town_base"]))
			and World.din_at(Vector2i(25, 6)).is_empty(), "a town's din: its base radius with nobody living there (%s)" % [town])
	var doe := EntityFactory.build(SPECS["d"].merged({"name": "TownDoe", "props": Level.MONSTER_TYPES["deer"], "tile": town_at + Vector2i(3, 1)})) as Animal
	_room.add_child(doe)
	World.spawn(doe, doe.spawn_spec["tile"])
	doe.sight_range = 0
	var ran := false
	for i in 400:
		World.step()
		ran = ran or doe.alert == Monster.Alert.FLEEING
	var off := Vector2(doe.tile - town_at).length()
	_check(off > float(World.din_rules["town_base"]) and not ran,
			"a doe grazing in it walks out and grazes past its edge, never running (%.1f off)" % off)
	var hunter := EntityFactory.build(SPECS["P"].merged({"name": "Hunter"})) as Player
	_room.add_child(hunter)
	World.spawn(hunter, Vector2i(25, 3))
	World._din_tick = -1000000
	_check(World.din_at(Vector2i(26, 3)).get("kind") == "player" and World.din_at(Vector2i(26, 3), true).is_empty()
			and World.din_at(town_at + Vector2i(3, 0), true).get("kind") == "town",
			"a player's din keeps prey off; a wolf heeds it not, but heeds a town's")
	World.noise(Vector2i(20, 9), 10, &"fight")
	World._din_tick = -1000000
	_check(World.din_at(Vector2i(22, 9)).get("kind") == "fight", "a fight's din where it was heard")
	World.tick += roundi(float(World.din_rules["fight_seconds"]) * World.TICK_RATE) + 1
	World._din_tick = -1000000
	_check(World.din_at(Vector2i(22, 9)).get("kind") != "fight", "gone once fight_seconds have passed")
	World._fire[Vector2i(28, 10)] = true
	World._din_tick = -1000000
	_check(World.din_at(Vector2i(26, 10)).get("kind") == "fire" and World.din_at(Vector2i(26, 10), true).get("kind") == "fire",
			"a fire's din, heeded by prey and wolf alike")
	World._fire.erase(Vector2i(28, 10))
	# 740 amended (1): a town's din reaches its farthest standing building and town_margin past it.
	var town_id := "mt_din/square"
	var inn := {"rect": Rect2i(10, 5, 3, 3), "use": "inn", "town_id": town_id}
	World.fields.town_buildings.append(inn)
	var reach := Vector2(Vector2i(12, 7) - town_at).length()
	World._din_tick = -1000000
	var grown := World.din_at(town_at)
	_check(is_equal_approx(float(grown.get("radius", -1.0)), reach + float(World.din_rules["town_margin"]))
			and World.din_at(town_at + Vector2i(15, 0)).get("kind") == "town",
			"a town's din reaches its farthest standing building, %.1f off, and %.0f past it (%s)" % [reach, World.din_rules["town_margin"], grown])
	World.towns_seen[town_id] = {"inn": {"state": Towns.PLANNED}}
	World._din_tick = -1000000
	var planned := float(World.din_at(town_at).get("radius", -1.0))
	World.towns_seen[town_id] = {"inn": {"state": Towns.STANDING}}
	World._din_tick = -1000000
	var risen := float(World.din_at(town_at).get("radius", -1.0))
	_check(is_equal_approx(planned, float(World.din_rules["town_base"])) and is_equal_approx(risen, reach + float(World.din_rules["town_margin"])),
			"only planned, it counts for nothing (%.1f); risen, the din grows with it (%.1f)" % [planned, risen])
	# A grazing herd's home never in a town's or fire's din; a hunter's rules its own.
	var herd_rules := {"species": {"deer": {"size": [1, 1], "mix": {"deer": 1}}, "wolf": {"size": [1, 1], "mix": {"wolf": 1}, "prey": ["deer"]}}}
	var herd_areas := {"mt_din": {"floor": {}, "outdoor": true, "herds": {}, "peopled": [], "safe_paths": {}, "fords": {}}}
	var herds := Herds.new({}, herd_areas, herd_rules)
	var made_at: Array[Vector2i] = []
	herds.spawn = func(spec: Dictionary) -> Variant:
		made_at.append(spec["tile"])
		return true
	herds.free_near = func(cell: Vector2i, _reach: int) -> Vector2i: return cell
	var inside := town_at + Vector2i(3, 0)  # East of the store, where the room has floor past the din.
	var far := town_at + Vector2i(22, 0)
	_check(not herds.may_home("mt_din", "deer", inside) and herds.may_home("mt_din", "wolf", inside) and herds.may_home("mt_din", "deer", far),
			"a deer herd may not home in the town's din; a wolf's rules are its own; past the din it may")
	var group := herds._add_group("mt_din", "deer", inside, 1.0)
	herds._make_body(group)
	var home_off := Vector2(group["home"] - town_at).length()
	_check(home_off > risen and not made_at.is_empty() and Vector2(made_at[0] - town_at).length() > risen,
			"a herd whose home is in the din moves out with its first body (home %.1f off, body %s)" % [home_off, made_at])
	# A building risen on a herd's home: the din grows over it, and the herd moves out.
	World.fields.town_buildings.erase(inn)
	World._din_tick = -1000000
	var edge := town_at + Vector2i(11, 0)
	var under := herds._add_group("mt_din", "deer", edge, 1.0)
	var free_before := herds.may_home("mt_din", "deer", edge)
	World.fields.town_buildings.append(inn)
	World._din_tick = -1000000
	made_at.clear()
	herds._make_body(under)
	var under_off := Vector2(under["home"] - town_at).length()
	_check(free_before and under_off > risen and not made_at.is_empty() and Vector2(made_at[0] - town_at).length() > risen,
			"a building rising by a herd's home (%.1f off, past the base din) puts it in the din: the herd moves out (%.1f off)" % [Vector2(edge - town_at).length(), under_off])
	World.fields.town_buildings.erase(inn)
	World.towns_seen.erase(town_id)
	World.holdings = was_holdings
	World.towns = was_towns
	World._din_tick = -1000000


func _test_din_band() -> void:
	print("\n== a grazing herd's home keeps home_clear past a town's din: placed straight out, its bodies walk there (740 amended (2)) ==")
	Monster.idling = true
	var width := 60
	var rows: Array[String] = ["#".repeat(width)]
	for y in 11:
		rows.append("#" + ".".repeat(width - 2) + "#")
	rows.append("#".repeat(width))
	# A shut pocket in the band, (16..18, 8..10): a body homed there has no way out.
	for y in range(8, 11):
		rows[y] = rows[y].substr(0, 15) + "#...#" + rows[y].substr(20)
	for y in [7, 11]:
		rows[y] = rows[y].substr(0, 15) + "#####" + rows[y].substr(20)
	var town_at := Vector2i(5, 6)
	var cells: Array[String] = []
	for y in 2 * rows.size() - 1:
		cells.append(".".repeat(2 * width - 1))
	Level.register("mt_band", Level.image_from_rows(cells), null, {"outdoor": true, "places": {
		"square": {"at": [town_at.x, town_at.y], "kind": "stockpile", "holder": "town", "radius": 2, "worth": 0}}})
	_build(rows, {}, {}, "mt_band")
	var was_holdings := World.holdings
	var was_towns := World.towns
	var names: Array[String] = ["mt_band"]
	World.holdings = Holdings.new(WorldMap.build(names), Factions.read(), {})
	World.towns = null
	World._din_tick = -1000000
	var radius := float(World.din_at(town_at).get("radius", -1.0))
	var band := 12.0
	var herd_rules := {"home_clear": band, "species": {"deer": {"size": [1, 1], "mix": {"deer": 1}}, "wolf": {"size": [1, 1], "mix": {"wolf": 1}, "prey": ["deer"]}}}
	var herd_areas := {"mt_band": {"floor": {}, "outdoor": true, "herds": {}, "peopled": [], "safe_paths": {}, "fords": {}}}
	var herds := Herds.new({}, herd_areas, herd_rules)
	herds.spawn = func(spec: Dictionary) -> Variant:
		var doe := EntityFactory.build(SPECS["d"].merged({"name": spec["name"], "props": Level.MONSTER_TYPES["deer"], "tile": spec["tile"]})) as Animal
		_room.add_child(doe)
		World.spawn(doe, spec["tile"])
		doe.spawn_spec["group"] = spec["group"]
		doe.home = spec["home"]
		doe.sight_range = 0
		return doe
	herds.free_near = func(cell: Vector2i, _reach: int) -> Vector2i: return cell
	herds.bodies_in = func(_area: String) -> Variant: return World.entities()
	var in_band := town_at + Vector2i(roundi(radius + band / 2.0), 0)
	var past := town_at + Vector2i(roundi(radius + band + 2.0), 0)
	_check(not herds.may_home("mt_band", "deer", in_band) and herds.may_home("mt_band", "deer", past) and herds.may_home("mt_band", "wolf", in_band),
			"no deer home in the band, %.0f past the din's %.0f; past it, yes; a wolf's rules its own" % [band, radius])
	# Seeded in the din (as at boot, before the zone opened): placed straight out with its first body, not drawn.
	var seeded := herds._add_group("mt_band", "deer", town_at + Vector2i(3, 0), 1.0)
	herds._make_body(seeded)
	var aim := town_at + Vector2i(roundi(radius + band + 2.0), 0)
	var placed: Vector2i = seeded["home"]
	_check(Vector2(placed - town_at).length() > radius + band and World.distance(placed, aim) <= Herds.CLEAR_SEARCH + 1,
			"a herd seeded in the din is placed straight out past the band with its first body (%s, aimed %s)" % [placed, aim])
	# One in the band with a body out (the box's rim herds): at the day's turn its home moves and the body walks there.
	var rim := herds._add_group("mt_band", "deer", in_band + Vector2i(0, -4), 1.0)
	var made_before := World.entities().size()
	var saved_band: float = herds.rules["home_clear"]
	herds.rules["home_clear"] = 0.0  # Made where it stood, as main's code made it.
	herds._make_body(rim)
	herds.rules["home_clear"] = saved_band
	var doe: Animal = null
	for e in World.entities():
		if e is Animal and str((e as Animal).spawn_spec.get("group", "")) == rim["id"]:
			doe = e
	var rim_home: Vector2i = rim["home"]
	doe._idle_goal = rim_home + Vector2i(1, 0)  # A stroll chosen about its old home, as the turn finds it.
	herds.keep_clear("mt_band")
	var moved: Vector2i = rim["home"]
	var ran := false
	for i in 300:
		World.step()
		ran = ran or doe.alert == Monster.Alert.FLEEING
	var off := Vector2(doe.tile - town_at).length()
	var strayed := 0
	for i in 300:
		World.step()
		strayed = maxi(strayed, World.distance(doe.tile, moved))
	_check(strayed <= doe.wander_radius + 2, "and it grazes about its new home, not back to a stroll chosen about the old (%d at most from it)" % strayed)
	_check(made_before < World.entities().size() and doe != null and moved != rim_home and doe.home == moved and Vector2(moved - town_at).length() > radius + band
			and off > radius + band - 4.5 and not ran,
			"a rim herd's home moves past the band at the day's turn, and its body walks there, never running (home %s to %s, body %.1f off)" % [rim_home, moved, off])
	# A body with no way out: it grazes on, no error, and the next turn sends it again.
	var shut := herds._add_group("mt_band", "deer", Vector2i(17, 9), 1.0)
	herds.rules["home_clear"] = 0.0
	herds._make_body(shut)
	herds.rules["home_clear"] = saved_band
	var penned: Animal = null
	for e in World.entities():
		if e is Animal and str((e as Animal).spawn_spec.get("group", "")) == shut["id"]:
			penned = e
	herds.keep_clear("mt_band")
	for i in 100:
		World.step()
	var stuck: bool = penned != null and penned.tile.x >= 16 and penned.tile.x <= 18 and penned.tile.y >= 8 and penned.tile.y <= 10 and penned.home == shut["home"] and shut["home"] != Vector2i(17, 9)
	var astray: bool = penned != null and penned.astray()
	herds.keep_clear("mt_band")
	_check(stuck and astray and penned._returning and penned.alert != Monster.Alert.FLEEING,
			"a body penned in from its new home grazes on and is sent again at the next turn (at %s, home %s)" % [penned.tile if penned else Vector2i(-1, -1), shut["home"]])
	World.holdings = was_holdings
	World.towns = was_towns
	World._din_tick = -1000000


func _test_wild_scent() -> void:
	print("
== downwind of you it smells you before it sees you; upwind it does not ==")
	Monster.idling = false
	var rows: Array[String] = ["#########################"]
	for y in 23:
		rows.append("#.......................#")
	rows.append("#########################")
	for downwind in [true, false]:
		var e := _build(rows)
		var doe := EntityFactory.build(SPECS["d"].merged({"name": "Doe", "props": Level.MONSTER_TYPES["deer"]})) as Animal
		_room.add_child(doe)
		World.spawn(doe, Vector2i(12, 12))
		doe.sight_range = 9
		var blows := _outdoors("wind")
		var way := Vector2i(roundi(blows.x * 7.0), roundi(blows.y * 7.0))
		var player := EntityFactory.build(SPECS["P"].merged({"name": "Hunter"})) as GridEntity
		_room.add_child(player)
		World.spawn(player, doe.tile - way if downwind else doe.tile + way)
		# Looking away from the hunter.
		World.face(doe, Senses.way_toward(player.tile, doe.tile))
		World.step()
		World.step()
		if downwind:
			_check(doe.alert == Monster.Alert.FLEEING, "the wind from the hunter to the doe: she smells them, 7 off, and bolts")
		else:
			_check(doe.alert != Monster.Alert.FLEEING, "the wind the other way: she grazes on, none the wiser")
	_indoors()
	Monster.idling = true


func _test_wild_boar() -> void:
	print("\n== a boar struck charges whoever struck it, crying; then runs ==")
	Monster.idling = false
	var e := _build(["############", "#..........#", "#....Po....#", "#..........#", "############"],
		{"o": {"facing": Vector2i(1, 0)}})
	var boar: Animal = e["o"][0]
	var player: GridEntity = e["P"][0]
	boar.sight_range = 6
	var cries: Array[StringName] = []
	boar.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	World.damage(boar, 2, player)
	World.step()
	_check(boar.alert == Monster.Alert.FIGHTING and boar.target == player and cries == [&"charge"],
			"struck, it turns on the striker (%s, %s)" % [Monster.Alert.keys()[boar.alert], cries])
	for i in Animal.CHARGE_TICKS + 5:
		World.step()
	_check(boar.alert == Monster.Alert.FLEEING or World.distance(boar.tile, player.tile) > 1,
			"its charge spent, it runs (%s)" % Monster.Alert.keys()[boar.alert])
	Monster.idling = true


func _test_wild_wolf() -> void:
	print("\n== a wolf hunts deer; by day it lets a lone hunter be, by night it does not ==")
	Monster.idling = false
	var e := _build(["####################", "#..................#", "#..P.w.....d.......#", "#..................#",
		"####################"], {"w": {"facing": Vector2i(1, 0)}, "d": {"facing": Vector2i(1, 0)}})
	var wolf: Animal = e["w"][0]
	var doe: Animal = e["d"][0]
	wolf.sight_range = 8
	doe.sight_range = 6
	_outdoors("clear")
	DayNight.set_hour(12.0)
	for i in 3:
		World.step()
	_check(wolf.target == doe, "by day it goes for the doe, not the hunter behind it (%s)" % [wolf.target])
	for i in 30:
		World.step()
	_check(doe.alert == Monster.Alert.FLEEING, "she hears it coming and runs")
	e = _build(["####################", "#..................#", "#..P.w.............#", "#..................#",
		"####################"], {"w": {"facing": Vector2i(-1, 0)}})
	wolf = e["w"][0]
	wolf.sight_range = 8
	_outdoors("clear")
	DayNight.set_hour(12.0)
	for i in 3:
		World.step()
	_check(wolf.target == null, "by day, facing a lone hunter, it lets them be")
	DayNight.set_hour(0.0)
	# Its notice (784) fills before it knows them: a second or two at 2 cells.
	for i in Animal.PREY_LOOK_TICKS + 2 + 2 * int(Monster.NOTICE_FILL_TICKS):
		World.step()
	_check(wolf.target == e["P"][0] and wolf.temper == Monster.Temper.BOLD, "at night it is bold, and goes for them")
	DayNight.reset()
	_indoors()
	Monster.idling = true

## A zone fallen asleep (397 amended (3)): its herd bodies back into their
## counts at once, through Main's zone_slept hook (_retire_sleeping), so a
## sleeping zone holds counts only; a wounded one back whole; a level's own
## animal (no group) stays.
func _test_herd_sleeps() -> void:
	print("%s== a zone asleep: its herd bodies back into their counts (397 amended (3)) ==" % char(10))
	var e := _build(["##############", "#.............", "#.............", "#.............", "##############"])
	var floor := {}
	for cell in World.floor_cells():
		floor[cell] = true
	var herds := Herds.new({}, {"meadow": {"floor": floor, "outdoor": true}}, Production.read_rules().get("herds", {}), func() -> int: return 0)
	World.herds = herds
	World.keepers.append(herds)
	herds.here = func() -> String: return "meadow"
	herds.spawn = func(spec: Dictionary) -> GridEntity:
		var body := EntityFactory.build(spec) as GridEntity
		_room.add_child(body)
		if not World.spawn(body, spec["tile"]):
			body.free()
			return null
		return body
	herds.free_near = func(cell: Vector2i, _reach: int) -> Vector2i:
		for x in range(1, 13):
			for y in range(1, 4):
				if World.is_free(Vector2i(x, y)):
					return Vector2i(x, y)
		return cell
	var deer := herds._add_group("meadow", "deer", Vector2i(7, 2), 4.0)
	herds.recall_near(Vector2i(7, 2), 20)
	var made := World.monsters().filter(func(m: GridEntity) -> bool: return m is Animal and str((m as Animal).spawn_spec.get("group", "")) == deer["id"])
	_check(made.size() == 4 and int(deer["out"]) == 4 and float(deer["count"]) == 0.0, "4 bodies out, none kept (out %d)" % deer["out"])
	World.damage(made[0], 2, null)  # Wounded, alive.
	var plain := EntityFactory.build(Level._spec_for("monster_deer", Level.MONSTER_TYPES).merged({"name": "LevelDoe", "kind": "deer"})) as Animal
	_room.add_child(plain)
	World.spawn(plain, Vector2i(12, 3))
	var host := Main.new()
	host._retire_sleeping(World.zone)
	var left := World.monsters().filter(func(m: GridEntity) -> bool: return m is Animal and m.spawned and (m as Animal).spawn_spec.has("group"))
	_check(left.is_empty() and int(deer["out"]) == 0 and is_equal_approx(float(deer["count"]), 4.0),
		"asleep: no body left, out 0, kept 4 (the wounded one whole) (out %d, kept %.1f)" % [deer["out"], deer["count"]])
	_check(plain.spawned, "a level's own deer (no group) stays")
	host.free()
	World.despawn(plain)
	World.keepers.erase(herds)
	World.herds = null


func _test_herd_hunt() -> void:
	print("\n== a hunt (W4): a herd's bodies come out of the hunter's sight; a kill leaves the herd for good; a deer run off the east edge goes to the next area's herd ==")
	Monster.idling = true
	const W := 34
	var rows: Array[String] = ["#".repeat(W)]
	for y in 5:
		rows.append("#" + ".".repeat(W - 1))  # Open to the east: the map's edge.
	rows.append("#".repeat(W))
	var e := _build(rows)
	_outdoors("clear")
	DayNight.set_hour(12.0)
	var hunter := EntityFactory.build(SPECS["P"].merged({"name": "Hunter"})) as GridEntity
	_room.add_child(hunter)
	World.spawn(hunter, Vector2i(14, 3))
	var floor := {}
	for cell in World.floor_cells():
		floor[cell] = true
	var areas := {"meadow": {"floor": floor, "outdoor": true}, "fields": {"floor": floor, "outdoor": true}}
	var herds := Herds.new({}, areas, Production.read_rules().get("herds", {}), func() -> int: return 0)
	World.herds = herds
	herds.here = func() -> String: return "meadow"
	herds.spawn = func(spec: Dictionary) -> GridEntity:
		var body := EntityFactory.build(spec) as GridEntity
		_room.add_child(body)
		if not World.spawn(body, spec["tile"]):
			body.free()
			return null
		return body
	herds.free_near = func(cell: Vector2i, reach: int) -> Vector2i:
		var draw := RandomNumberGenerator.new()
		draw.seed = hash(cell)
		var near: Array[Vector2i] = [hunter.tile]
		var unseen := Animal.unseen_cell(cell, reach, near, draw)
		return unseen if unseen != World.NO_CELL else cell
	var deer := herds._add_group("meadow", "deer", Vector2i(26, 3), 5.0)
	herds.recall_near(hunter.tile, W)
	var bodies: Array[Animal] = []
	for monster in World.monsters():
		if monster is Animal and str((monster as Animal).spawn_spec.get("group", "")) == deer["id"]:
			bodies.append(monster)
	_check(bodies.size() == 5 and int(deer["out"]) == 5, "the herd near the hunter made bodies (%d, out %d)" % [bodies.size(), deer["out"]])
	_check(bodies.all(func(body: Animal) -> bool: return World.distance(body.tile, hunter.tile) > Animal.UNSEEN_TILES),
			"each out of the hunter's sight (more than %d off)" % Animal.UNSEEN_TILES)
	var fell := bodies[0].tile
	World.damage(bodies[0], 999, hunter)
	_check(int(deer["out"]) == 4 and is_equal_approx(herds.total("meadow", "deer"), 4.0), "one killed: gone from the herd for good (out %d)" % deer["out"])
	# Its drops still spill, on open ground where it fell, for the hunter to take (Jeff's v0.1.150 playtest).
	var laid: Array[String] = []
	var open := true
	for cell: Vector2i in World.zone.ground:
		if World.distance(cell, fell) <= World.GROUND_SPILL:
			laid.append_array(World.ground_at(cell))
			open = open and World.is_free(cell)
	_check(laid.count("meat") >= 3 and laid.count("meat") <= 4 and laid.count("hide") == 1 and open,
			"its meat and hide lie on open ground where it fell (%s)" % [laid])
	# Hunted to the edge: the rest bolt east, and off it.
	var map := WorldMap.new()
	map.areas = {"meadow": {"size": Vector2i(W, rows.size()), "neighbours": {"east": "fields"}},
		"fields": {"size": Vector2i(W, rows.size()), "neighbours": {}}}
	var crossed: Array[Dictionary] = []
	var off := func(entity: GridEntity, direction: Vector2i) -> void:
		if entity is Animal:
			var cross := Animal.crossing_off(entity as Animal, direction, map, "meadow")
			if not cross.is_empty():
				crossed.append(cross)
				herds.moved(str((entity as Animal).spawn_spec["group"]), cross["to"], cross["at"])
				World.despawn(entity)  # As Main's _animal_crossed: kept, not dead.
	World.walked_off.connect(off)
	World.lay_again(hunter, Vector2i(22, 3))
	for i in 120:
		World.step()
		if crossed.size() >= 2:
			break
	World.walked_off.disconnect(off)
	_check(not crossed.is_empty() and crossed[0]["to"] == "fields" and crossed[0]["side"] == "east" and (crossed[0]["at"] as Vector2i).x == 0,
			"a deer runs off the east edge into fields, at its west edge (%s)" % [crossed.slice(0, 1)])
	var there := herds.groups_in("fields", "deer")
	_check(not there.is_empty() and is_equal_approx(float(there[0]["count"]), float(crossed.size())) and int(there[0]["out"]) == 0
			and int(deer["out"]) == 4 - crossed.size(), "its unit is kept in the fields' deer now (%d moved)" % crossed.size())
	# One of no group (a level's own) at the edge stays.
	var plain := EntityFactory.build(Level._spec_for("monster_deer", Level.MONSTER_TYPES).merged({"name": "LevelDoe", "kind": "deer"})) as Animal
	_room.add_child(plain)
	World.spawn(plain, Vector2i(W - 1, 1))
	plain.alert = Monster.Alert.FLEEING
	_check(Animal.crossing_off(plain, Vector2i(1, 0), map, "meadow").is_empty(), "a level's own deer (no group) never leaves")
	World.herds = null
	DayNight.reset()
	_indoors()


func _test_wolf_den() -> void:
	print("\n== a wolf keeps to its den by day and ranges by night ==")
	Monster.idling = true
	var e := _build(["##########", "#...w....#", "##########"])
	var wolf: Animal = e["w"][0]
	_outdoors("clear")
	DayNight.set_hour(12.0)
	for i in Animal.PREY_LOOK_TICKS + 2:
		World.step()
	_check(wolf.wander_radius == Animal.DEN_RADIUS, "by day it wanders %d from home" % wolf.wander_radius)
	DayNight.set_hour(0.0)
	for i in Animal.PREY_LOOK_TICKS + 2:
		World.step()
	_check(wolf.wander_radius == Monster.WANDER_RADIUS * 2, "by night %d" % wolf.wander_radius)
	DayNight.reset()
	_indoors()


func _test_noticing() -> void:
	print("
== Monster.noticing off (a test staging a level): nobody is noticed ==")
	Monster.idling = false
	var e := _build(["#########", "#.P..i..#", "#########"], {"i": {"facing": Vector2i(-1, 0)}})
	var imp: Monster = e["i"][0]
	imp.sight_range = 7
	imp.reaction_ticks = 0
	Monster.noticing = false
	for i in 5:
		World.step()
	_check(imp.target == null and imp.alert == Monster.Alert.IDLE, "an imp facing a player lets them be")
	Monster.noticing = true
	World.step()
	_check(imp.alert == Monster.Alert.FIGHTING, "on again, it goes for them")
	Monster.idling = true



## Decision 784: a kind's "senses" (the wave kinds and the bear): sight in the
## dark by its night, a cone, an ear, and a notice that fills before it knows
## whom it sees; a kind with none as before.
func _test_senses() -> void:
	print("\n== senses (784): a robber's notice fills by how near, its ear by its hearing; an imp as before ==")
	Monster.idling = true
	DayNight.set_hour(12.0)
	var imp: Monster = _build(["#####", "#.i.#", "#####"])["i"][0]
	_check(imp.notice_rate == 0.0 and imp.senses.night < 0.0 and imp.hearing == 1.0, "an imp (no \"senses\") as before: knows whom it sees at once")
	var e := _build(["##############", "#............#", "#.....P...x..#", "#............#", "##############"], {"x": {"facing": Vector2i(-1, 0)}})
	var robber: Monster = e["x"][0]
	var player: GridEntity = e["P"][0]
	robber.reaction_ticks = 0
	robber.sight_range = 5  # _build stills it (sight 0); its row's 5.
	Monster.idling = false  # Standing, not wandering off out of its own cone.
	_outdoors("clear")  # By daylight: its notice, not the dark, is what this measures.
	var row: Dictionary = Monster.kinds()["robber"]["senses"]
	_check(robber.notice_rate > 0.0 and is_equal_approx(robber.senses.night, float(row["night"])) and absf(robber.senses.cone_cos - 0.5) < 0.01
			and robber.alert_sight == int(row["alert_sight"]) and robber.senses.alert_cone_cos < robber.senses.cone_cos,
			"a robber's senses are its row's: night %.1f, a 120-degree cone, wider looking about" % robber.senses.night)
	_check(Monster.cone_cos_of(360.0) == -1.0 and Monster.hearing_most() >= 1.5, "all round at 360; the keenest ear is the wolf's 1.5")
	# Any agent's eyes from the same block (784 amended: npc's guards).
	var eyes := Senses.new(player, 7)
	eyes.take({})
	var unchanged := eyes.night < 0.0 and eyes.extra_sight == 0
	eyes.take({"night": 0.45})
	_check(unchanged and is_equal_approx(eyes.night, 0.45) and eyes.cone_cos == -1.0 and eyes.extra_sight == 0,
			"Senses.take: an empty block changes nothing; {night: 0.45} sets its night, all round, nothing more")
	# Woken by them near, it looks from a moment of its own (a few ticks).
	var first := 0.0
	var waited := 0
	while first <= 0.0 and waited < 12:
		World.step()
		waited += 1
		first = robber.notice_of(player)
	_check(robber.target == null and first > 0.0 and first < 1.0,
			"a player 4 off in its cone: it notices them, not yet knowing them (%.2f after %d; sees %s, %s)"
			% [first, waited, robber.senses.sees(player), robber.senses.dark_reach(player.tile, robber.sight_range)])
	var known := -1
	for i in 120:
		World.step()
		if robber.notice_of(player) >= Monster.NOTICE_FULL:
			known = i + 1
			break
	_check(known > 2, "it knows them after %d ticks more, past a glance (turning to look on the way; %.2f)" % [known, robber.notice_of(player)])
	_check(World.tick_parts.has("senses"), "its look is a part of the tick by name, \"senses\" (%s)" % [World.tick_parts.keys()])
	# Its ear: a noise 4 off with a reach of 5 is heard by an ear of 1, not by one of 0.5.
	World.despawn(player)
	robber.target = null
	var heard := robber.senses.heard.size()
	robber.hearing = 0.5
	World.noise(robber.tile + Vector2i(-4, 0), 5, &"thud")
	var dull := robber.senses.heard.size() == heard
	robber.hearing = 1.0
	World.noise(robber.tile + Vector2i(-4, 0), 5, &"thud")
	_check(dull and robber.senses.heard.size() == heard + 1, "a noise 4 off, reach 5: a dull ear (0.5) misses it, a plain one hears it")
	# Gone from its sight: its notice fades and goes, never growing.
	for i in 120:
		World.step()
	_check(robber._notice.is_empty(), "the player gone: its notice fades to nothing (%s)" % [robber._notice])
	_indoors()
	Monster.idling = true



## Decision 784 amended (2): a crouched player creeps at World.crouch_pace,
## heard half as far and seen from 0.8 as far (never under 2 cells).
func _test_crouch() -> void:
	print("
== crouch (784 amended (2)): it creeps, quieter and harder to see ==")
	DayNight.set_hour(12.0)
	var e := _build(["##########", "#........#", "#.P....x.#", "#........#", "##########"], {"x": {"facing": Vector2i(-1, 0)}})
	var player := e["P"][0] as Player
	var robber: Monster = e["x"][0]
	robber.sight_range = 6
	_outdoors("clear")
	var walk := World.step_ticks(player, Vector2i(1, 0))
	var noise := World.step_noise(player)
	var seen := robber.senses.sees(player)
	player.crouched = true
	var creep := World.step_ticks(player, Vector2i(1, 0))
	_check(is_equal_approx(creep, walk / World.crouch_pace(player)), "crouched it creeps at %.2f of a walk (%.1f ticks a step, %.1f walking)" % [World.crouch_pace(player), creep, walk])
	_check(World.step_noise(player) == maxi(1, roundi(noise * 0.5)), "its steps carry half as far (%d, %d standing)" % [World.step_noise(player), noise])
	_check(seen and not robber.senses.sees(player), "5 cells off a robber that sees 6: seen standing, not crouched (6 x 0.8 = 4.8)")
	player.crouched = false
	var f := _build(["#####", "#P.x#", "#####"], {"x": {"facing": Vector2i(-1, 0)}})
	var near: Monster = f["x"][0]
	near.sight_range = 2
	var low := f["P"][0] as Player
	low.crouched = true
	_check(near.senses.sees(low), "2 off, crouched, is still seen: never under 2 cells")
	low.crouched = false
	_indoors()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


func _test_wild_remains() -> void:
	print("
== a slain animal leaves its kind's drops on the ground; an imp leaves nothing ==")
	Monster.idling = true
	var e := _build(["############", "#..........#", "#..D....i..#", "#..........#", "############"])
	var stag: Animal = e["D"][0]
	var imp: Monster = e["i"][0]
	var at := stag.tile
	World.damage(stag, stag.hp)
	var laid: Array[String] = []
	for cell: Vector2i in World.zone.ground:
		if World.distance(cell, at) <= World.GROUND_SPILL:
			for id in World.ground_at(cell):
				laid.append(id)
	var meat := laid.count("meat")
	_check(not stag.spawned and meat >= 4 and meat <= 5 and laid.count("hide") == 1 and laid.count("antlers") == 1
			and laid.size() == meat + 2, "the stag: 4-5 meat, a hide, its antlers, about where it fell (%s)" % [laid])
	var uid: int = World.ground_uids(World.zone.ground.keys().filter(
			func(cell: Vector2i) -> bool: return "antlers" in World.ground_at(cell))[0])[0]
	_check(World.items.history(uid)["events"][0]["kind"] == "remains", "the antlers' history begins as its remains")
	var before := World.zone.ground.duplicate()
	World.damage(imp, imp.hp)
	var fell: Array[String] = []
	for cell: Vector2i in World.zone.ground:
		for each in World.ground_uids(cell):
			if not each in before.get(cell, PackedInt32Array()):
				fell.append(World.items.id_of(each))
	_check(not imp.spawned and fell.is_empty(),
			"an imp's row drops no meat or hide, and its gold is a count, not a thing (601 amended; %s)" % [fell])


func _test_kobold_dagger_and_pick() -> void:
	print("\n== a kobold fights with a dagger, armed in a raid too; it drops a pick 1 time in 5 (decision 481) ==")
	var spec := Level._spec_for("monster_sneak", Level.MONSTER_TYPES)
	spec["tile"] = Vector2i(3, 3)
	Level.arm(spec)
	var slots: Array = spec.get("props", {}).get("slots", [])
	_check(slots.size() == Items.CARRIED and slots[Items.RIGHT_HAND] == "dagger" and slots[Items.LEFT_HAND] == "",
			"a sneak spawned outside a level (a raider) holds its kind's dagger (%s)" % [slots])
	_check(Items.verb_of("dagger").get("kind") == "backstab", "a backstabber's weapon, for a flanker")
	# Its hands follow its slots, and a client's slots follow its hands (decision 483).
	var server := Monster.new()
	var held := Items.tidy(["meat"], Items.CARRIED)
	held[Items.RIGHT_HAND] = "dagger"
	server.slots = held
	var bare := Monster.new()
	bare.slots = PackedStringArray(["meat"])
	var client := Monster.new()
	client.hands = PackedStringArray(["", "bow"])
	_check(server.hands == PackedStringArray(["dagger", ""]) and bare.hands.is_empty(),
			"a monster's hands follow its slots, right then left; none without hands (%s)" % [server.hands])
	_check(client.slots.size() == Items.CARRIED and client.slots[Items.LEFT_HAND] == "bow" and client.slots[Items.RIGHT_HAND] == ""
			and client.slots[0] == "" and World.drawn_with(client) == "bow",
			"on a client its hands are written into its slots, the pack empty, so a drawn bow is found (%s)" % [client.slots])
	for each: Monster in [server, bare, client]:
		each.free()
	var roll := RandomNumberGenerator.new()
	roll.seed = 471
	var picks := 0
	for i in 1000:
		picks += Monster.dropped({"item": "pick", "count": [1, 1], "chance": 0.2}, roll)
	var always := 0
	var never := 0
	for i in 100:
		always += Monster.dropped({"item": "meat", "count": [1, 1]}, roll)
		never += Monster.dropped({"item": "meat", "count": [1, 1], "chance": 0.0}, roll)
	_check(picks >= 150 and picks <= 250 and always == 100 and never == 0,
			"a chance of 0.2 drops about 1 in 5 (%d of 1000), no chance always, 0 never" % picks)
	var drops: Array = Monster.kinds()["sneak"]["drops"]
	_check(drops.size() == 1 and drops[0]["item"] == "pick" and is_equal_approx(float(drops[0]["chance"]), 0.2),
			"the sneak's row: a pick, 1 in 5 (%s)" % [drops])


func _test_lead_occupied() -> void:
	print("
== its lead stood on (a crate): round the wall to beside it, on the door search's way ==")
	Monster.idling = false
	var e := _build(["##########", "#i.#.....#", "#..#..c..#", "#..#.....#", "#........#", "##########"])
	var monster: Monster = e["i"][0]
	var crate: GridEntity = e["c"][0]
	monster._follow(crate.tile, Monster.Alert.SUSPICIOUS, 400)
	var closest := World.distance(monster.tile, crate.tile)
	for i in 150:
		World.step()
		closest = mini(closest, World.distance(monster.tile, crate.tile))
	_check(closest <= 1, "it got beside the crate on its lead (%d off at best)" % closest)
	Monster.idling = true


func _test_raid_townsfolk() -> void:
	print("\n== a raider goes for a town's resident too, and takes one it beats down; other monsters let them be ==")
	Monster.idling = false
	var raids := _raid_room(["############", "#..........#", "#......i...#", "#..........#", "############"], Vector2i(10, 1))
	var imp: Monster = World.monsters()[0]
	raids.enter({"id": "g5", "faction": "goblins", "strength": 1.0, "town": "t"}, World.zone.name, Vector2i(2, 2))
	var raider := raids.raiders("g5")[0]
	var smith := EntityFactory.build({"script": "res://sim/resident.gd", "shape": "capsule", "name": "Smith"}) as Resident
	smith.worker_id = "w1"
	_room.add_child(smith)
	World.spawn(smith, Vector2i(4, 2))
	_bold(raider)
	_bold(imp)
	World.step()
	World.step()
	_check(raider.target == smith, "the raider goes for the resident (%s)" % [raider.target])
	_check(imp.target == null, "the imp that is no raider lets the resident be")
	var taken: Array = []
	var on_taken := func(e: GridEntity, by: String) -> void: taken.append([e, by])
	World.entity_taken.connect(on_taken)
	World.damage(smith, 999, raider)
	_check(taken.size() == 1 and taken[0][0] == smith and taken[0][1] == "g5", "beaten down, the resident is taken")
	_check("resident:w1" in raids.carries("g5")["captives"], "the group carries them off (%s)" % [raids.carries("g5")])
	var resting := EntityFactory.build({"script": "res://sim/resident.gd", "shape": "capsule", "name": "Garrow"}) as Resident
	resting.worker_id = "companion:p1"  # A companion resting in town.
	_room.add_child(resting)
	World.spawn(resting, Vector2i(5, 3))
	World.damage(resting, 999, raider)
	_check("companion:p1" in raids.carries("g5")["captives"] and "resident:companion:p1" not in raids.carries("g5")["captives"],
			"a companion resting in town goes as a companion (%s)" % [raids.carries("g5")])
	World.entity_taken.disconnect(on_taken)
	World.spawn_spec = Callable()
	raids.clear()
	Monster.idling = true


func _test_sides_on_sight() -> void:
	print("
== sides (decision 545): the barrow's dead and robbers fight each other and the residents on sight; others let them be ==")
	Monster.idling = false
	var was_holdings := World.holdings
	World.holdings = null
	var folder: String = preload("res://tests/test_ports.gd").scratch("monster_test/")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "factions.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"dead": {"monsters": ["imp"], "hostile_to": ["robbers", "town"], "on_sight": ["robbers", "town"], "holds": false},
		"robbers": {"monsters": ["sneak"], "hostile_to": ["dead", "town"], "on_sight": ["dead", "town"], "holds": false},
		"town": {"monsters": []}}))
	file.close()
	var sides := Factions.read(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Monster._read_factions = sides
	var e := _build(["#############", "#...........#", "#.i.......s.#", "#...........#", "#############"])
	var dead: Monster = e["i"][0]
	var robber: Monster = e["s"][0]
	_check(dead.foes == _strings(["robbers", "town"]) and robber.foes == _strings(["dead", "town"]), "each kind's foes, from its faction")
	_bold(dead)
	_bold(robber)
	World.step()
	_check(dead.target == robber and robber.target == dead, "they go for each other (%s, %s)" % [dead.target, robber.target])
	var hurt := false
	for i in 200:
		World.step()
		if robber.hp < robber.max_hp or dead.hp < dead.max_hp:
			hurt = true
			break
	_check(hurt, "and come to blows")
	e = _build(["#############", "#...........#", "#.i.........#", "#...........#", "#############"])
	dead = e["i"][0]
	_bold(dead)
	var pip := EntityFactory.build({"script": "res://sim/resident.gd", "shape": "capsule", "name": "Pip"}) as Resident
	pip.worker_id = "w-pip"
	_room.add_child(pip)
	World.spawn(pip, Vector2i(7, 2))
	World.step()
	_check(dead.target == pip, "the dead go for a resident walking the barrow (%s)" % [dead.target])
	Monster._read_factions = null
	e = _build(["#############", "#...........#", "#.i.......s.#", "#...........#", "#############"])
	_bold(e["i"][0])
	_bold(e["s"][0])
	World.step()
	World.step()
	_check(e["i"][0].foes.is_empty() and e["i"][0].target == null and e["s"][0].target == null,
		"an imp and a sneak (the Blood Rot's, levels/factions.json) let each other be")
	World.holdings = was_holdings
	Monster.idling = true


func _test_homeward() -> void:
	print("
== the barrow's dead rest standing on the cell they were laid on and walk back to it; they fight only who is in the way, or strikes them (decision 547; 631 amended) ==")
	Monster.idling = true
	var rows: Array[String] = ["###############", "#.............#", "#.k...........#", "#.............#", "###############"]
	Level.register("mt_barrow", Level.image_from_rows(rows), null, {"graves": [[3, 3, 2], [12, 1, 0], [12, 3, 1]]})  # Listed, no longer read.
	var e := _build(rows, {}, {}, "mt_barrow")
	var walker: Monster = e["k"][0]
	var laid_on := walker.tile
	_check(walker.idle == Monster.Idle.HOMEWARD and walker.fearless and not walker._should_flee(), "a skeleton walks home and never flees")
	walker.hp = 1
	_check(not walker._should_flee(), "not even at 1 hp")
	walker.hp = walker.max_hp
	for i in 400:
		World.step()
		if walker.laid:
			break
	_check(walker.laid and walker.grave == laid_on and walker.tile == laid_on, "its grave is the cell it was laid on, not a listed one, and it rests there at once (%s)" % [walker.grave])
	_check(not World.is_down(walker) and walker.down_until <= World.tick and walker.facing == walker.home_facing, "resting, it stands: never knocked down, turned its home's way")
	var props: Dictionary = walker.spawn_spec["props"]
	_check(props.get("laid") == true and not props.get("grave") is Vector2i, "a save keeps it resting, and no grave cell in its props (555's grave goods keep the key) (%s)" % [props])
	World.damage(walker, 1, null)
	for i in 5:
		World.step()
	_check(walker.laid and walker.tile == laid_on and not World.is_down(walker), "struck, it stands still")
	walker.rise()
	_check(not walker.laid and walker.idle == Monster.Idle.GUARD and walker.home == laid_on and walker.down_until <= World.tick, "risen, it guards its cell, with no getting up")
	# Led away and left (631 amended; the coordinator): back to its laid cell, standing.
	walker.idle = Monster.Idle.HOMEWARD
	_move_to(walker, Vector2i(12, 3))
	for i in 400:
		World.step()
		if walker.laid:
			break
	for i in 10:
		World.step()
	_check(walker.laid and walker.tile == laid_on and not World.is_down(walker) and walker.facing == walker.home_facing,
		"led away and left, it walks back to the cell it was laid on and stands there, turned its home's way (%s)" % [walker.tile])
	# A foe in sight (580 amended): it sits up as one passes; stilled by the
	# draugr's rest, never.
	var passer := EntityFactory.build(SPECS["P"].merged({"name": "Passer"})) as Player
	passer.player_id = "pp"
	_room.add_child(passer)
	World.spawn(passer, Vector2i(13, 1))
	walker.lay_down()
	walker.sight_range = 5
	walker.senses.dark_sight = true
	World.step()
	_check(walker.laid, "one 11 off, past its sight: it rests on")
	_move_to(passer, Vector2i(5, 2))
	World.dead_rest["mt_barrow"] = {"until": World.steps + 100, "side": walker._factions().of_kind(World.kind_of(walker))}
	World.step()
	_check(walker.laid, "stilled by the draugr's rest, it rests on with one near")
	World.dead_rest.clear()
	World.step()  # His rest over: it gets up of itself.
	walker.lay_down()
	World.step()
	var went := false
	for i in 10:
		World.step()
		went = went or walker.target == passer
	_check(not walker.laid and walker.idle == Monster.Idle.GUARD and went,
		"resting at its grave, one within its sight: it wakes and goes for them (target %s)" % [walker.target])
	passer.queue_free()
	World.despawn(passer)

	rows = ["###########", "#k.....P..#", "###########"]
	Level.register("mt_barrow", Level.image_from_rows(rows), null, {})
	e = _build(rows, {}, {}, "mt_barrow")
	walker = e["k"][0]
	walker.home = Vector2i(9, 1)  # Its laid cell down the way: led off it.
	var player: GridEntity = e["P"][0]
	walker.sight_range = 7
	walker.senses.cone_cos = -1.0
	var met := false
	for i in 200:
		World.step()
		if walker.target == player:
			met = true
			break
	_check(met and World.distance(walker.tile, player.tile) == 1, "one standing in its way it fights (%s)" % [walker.tile])

	rows = ["#############", "#.....P.....#", "#k..........#", "#...........#", "#############"]
	Level.register("mt_barrow", Level.image_from_rows(rows), null, {})
	e = _build(rows, {}, {}, "mt_barrow")
	walker = e["k"][0]
	walker.home = Vector2i(11, 2)
	player = e["P"][0]
	walker.sight_range = 7
	walker.senses.cone_cos = -1.0
	var bothered := false
	for i in 300:
		World.step()
		bothered = bothered or walker.target != null
		if walker.laid:
			break
	_check(walker.laid and not bothered, "one standing beside its way it passes by, and rests at home (laid %s, bothered %s, at %s, grave %s)" % [walker.laid, bothered, walker.tile, walker.grave])
	walker.rise()
	walker.idle = Monster.Idle.HOMEWARD
	walker.grave = Vector2i(1, 2)
	World.damage(walker, 1, player)
	World.step()
	_check(walker.target == player, "struck, it fights back (%s)" % [walker.target])

	Monster._read_factions = null
	e = _build(["########", "#k.k.xP#", "########"])
	_check(not e["k"][0]._may_fight(e["k"][1]) and e["k"][0]._may_fight(e["x"][0]) and e["k"][0]._may_fight(e["P"][0]),
		"a fellow of its side in its way it waits behind; a robber it fights, as a player")
	rows = ["###############", "#k............#", "###############"]
	Level.register("mt_barrow", Level.image_from_rows(rows), null, {})
	e = _build(rows, {}, {}, "mt_barrow")
	walker = e["k"][0]
	walker.home = Vector2i(13, 1)
	walker._world_tick(60.0)
	_check(walker.laid and walker.tile == Vector2i(13, 1) and not World.is_down(walker), "far from everyone, it walks home all the same and rests standing (%s)" % [walker.tile])
	Level.unregister("mt_barrow")


func _test_room_guard() -> void:
	print("
== the altar's guards see and fight only who is in their room, and never leave it (decision 547) ==")
	Monster.idling = true
	var rows: Array[String] = ["############", "#..........#", "#.g........#", "#..........#", "############"]
	Level.register("mt_altar", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 4, 3], "name": "altar"}]}})
	var e := _build(rows, {}, {}, "mt_altar")
	var guard: Monster = e["g"][0]
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as GridEntity
	_room.add_child(player)
	World.spawn(player, Vector2i(7, 2))
	_bold(guard)
	_check(guard.keeps_room and guard._room == Rect2i(1, 1, 4, 3), "its room is the anchor round its post (%s)" % [guard._room])
	World.step()
	World.step()
	_check(guard.target == null, "one outside the room it lets be")
	_move_to(player, Vector2i(4, 2))
	World.step()
	_check(guard.target == player, "one inside it, it goes for")
	_move_to(player, Vector2i(9, 2))
	var left := false
	for i in 60:
		World.step()
		left = left or not guard._room.has_point(guard.tile)
	_check(guard.target == null and not left, "gone out of the room, it is let go, and the guard never left the room")
	Level.unregister("mt_altar")
	Monster.idling = true


## Jeff: "barrow guards aren't aggro enough sometimes just stand and take
## hits". A guard struck answers the one who struck it within a few ticks:
## from behind it (out of its cone), and from just outside the room it keeps
## (a doorway, a spear's reach).
func _test_struck_answers() -> void:
	print("%s== a struck guard answers who struck it: from behind, from outside its room ==" % char(10))
	Monster.idling = true
	var rows: Array[String] = ["############", "#..........#", "#...g......#", "#..........#", "############"]
	Level.register("mt_struck", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 4, 3], "name": "altar"}]}})
	for case: Array in [["behind it, inside its room", Vector2i(3, 2), Vector2i(1, 0)], ["just outside its room", Vector2i(5, 2), Vector2i(-1, 0)],
			["outside its room, a reach of two", Vector2i(6, 2), Vector2i(-1, 0)]]:
		var e := _build(rows, {"g": {"facing": case[2]}}, {}, "mt_struck")
		var guard: Monster = e["g"][0]
		var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as GridEntity
		_room.add_child(player)
		World.spawn(player, case[1])
		_bold(guard)
		World.face(guard, case[2])
		World.step()
		var answered := -1
		var landed := -1
		for i in 40:
			if i % 8 == 0:
				World.damage(guard, 1, player)
			World.step()
			if answered < 0 and guard.target == player:
				answered = i
			if landed < 0 and _damage_log.any(func(hit: Dictionary) -> bool: return hit["source"] == guard):
				landed = i
		_check(answered >= 0 and answered <= 5 and landed >= 0 and landed <= 30,
				"%s: it turns on them (tick %d) and strikes (tick %d)" % [case[0], answered, landed])
		_move_to(player, Vector2i(10, 2))
		for i in Monster.ANSWER_TICKS + 60:
			World.step()
		_check(guard.target == null and guard._room.has_point(guard.tile), "%s: let be once the blows stop, back in its room (%s)" % [case[0], guard.tile])
	Level.unregister("mt_struck")


## Paid once, fought again (548 amended; Jeff: "as long as you paid once you
## get unlimited attempts"): npc's record through World.paid_deal and
## World.deal_paid, stubbed here.
## The barrow's seal (666, enemy-ai's side): the draugr says ossuary_sealed
## at his first tick and on each change, true while a skeleton or grave
## guard of his zone stands, false once every one is dead or laid.
func _test_ossuary_sealed() -> void:
	print("%s== the draugr's ossuary_sealed: sealed while his zone's dead stand (666) ==" % char(10))
	Monster.idling = true
	var e := _build(["###########", "#.........#", "#.k..u..g.#", "#.........#", "###########"])
	var draugr := e["u"][0] as Draugr
	var bones := e["k"][0] as Monster
	var guard := e["g"][0] as Monster
	var said: Array = []
	draugr.ossuary_sealed.connect(func(sealed: bool) -> void: said.append(sealed))
	World.step()
	_check(said == [true], "his first tick: sealed, the dead stand (%s)" % [said])
	World.step()
	_check(said == [true], "said once, not each tick")
	World.damage(bones, 9999, null)
	World.step()
	_check(said == [true], "one dead, the grave guard stands: still sealed (%s)" % [said])
	guard.lay_down()
	World.step()
	_check(said == [true, false], "the guard laid at rest, none stands: unsealed (%s)" % [said])
	guard.rise()
	World.step()
	_check(said == [true, false, true], "it rises: sealed again (%s)" % [said])
	for body: GridEntity in [draugr, bones, guard]:
		if is_instance_valid(body) and body.spawned:
			World.despawn(body)


func _test_draugr_paid() -> void:
	print("\n== the draugr: paid once, a payer fights him again for no gold till won (548 amended) ==")
	if not "paid_deal" in World:
		print("  (skipped: npc's World.paid_deal and deal_paid are not in yet)")
		return
	Monster.idling = true
	var rows: Array[String] = ["#############", "#...........#", "#.....u.....#", "#...........#", "#...........#", "#############"]
	Level.register("mt_paidlair", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 8, 4], "name": "lair"}]}})
	var e := _build(rows, {}, {}, "mt_paidlair")
	var draugr := e["u"][0] as Draugr
	# Her node "Payer", her shown name Tove (548 amended (2): a line names the plate's name).
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Payer", "label": "Tove"})) as Player
	player.player_id = "p1"
	_room.add_child(player)
	World.spawn(player, Vector2i(7, 2))
	var was_economy := World.economy
	World.economy = Economy.new({"purses": {"p1": 200, "p2": 200}})
	var book := {}
	World.set("paid_deal", func(player_id: String, zone_name: String) -> Dictionary:
		return book.get("%s|%s" % [player_id, zone_name], {}))
	World.set("deal_paid", func(player_id: String, zone_name: String, level: String) -> void:
		if level.is_empty():
			book.erase("%s|%s" % [player_id, zone_name])
		else:
			book["%s|%s" % [player_id, zone_name]] = {"level": level, "paid_step": World.steps})
	var taken := draugr.accept_offer(player, draugr.offers_for("p1")[0], 60)
	_check(taken["ok"] and draugr.state == Draugr.State.PACT and book.get("p1|mt_paidlair", {}).get("level") == "normal",
		"60 gold buys the normal pact, and the payer's deal is kept (%s)" % [book])
	_check(taken["you_line"] == "You pay the draugr 60 gold for a pact worth 10 risings." and str(taken["line"]) == "Tove pays the draugr 60 gold for a pact worth 10 risings.",
		"its line said of them to the others, its you-form to them (133 amended (2)): %s" % taken["you_line"])
	_move_to(player, Vector2i(11, 2))
	World.step()
	var offers := draugr.offers_for("p1")
	_check(draugr.state == Draugr.State.SEATED and book.has("p1|mt_paidlair") and offers.size() == 2
		and offers[1]["id"] == "deal:%d:refuse" % draugr.id and offers[0]["id"] == "deal:%d:again" % draugr.id and offers[0]["cost"] == 0 and offers[0]["what"]["level"] == "normal"
		and offers[0]["words"] == Draugr.AGAIN_WORDS,
		"the pact lost, the gold forfeit: his deal kept, and to the payer he offers the fight again, no gold (%s)" % [offers])
	_check(draugr.offers_for("p2")[0]["cost"] == 10, "to one who never paid, his gold deal as ever")
	var gold_was := World.gold_of("p1")
	var twice := draugr.accept_offer(player, {"id": "deal:%d" % draugr.id}, 50)
	_check(not twice["ok"] and World.gold_of("p1") == gold_was and draugr.state == Draugr.State.SEATED,
		"the payer never pays twice: a gold deal is refused, the gold kept")
	_move_to(player, Vector2i(7, 2))
	var again := draugr.accept_offer(player, offers[0], 0)
	_check(again["ok"] and draugr.state == Draugr.State.PACT and draugr.difficulty == "normal" and World.gold_of("p1") == gold_was
		and again["you_line"] == "You take up the draugr's pact again.",
		"the fight again, at the level paid for, for no gold (%s)" % again)
	World.damage(draugr, 9999, player)
	_check(draugr.state == Draugr.State.AT_REST and draugr.blessed_last == ["p1"] and not book.has("p1|mt_paidlair"),
		"won: blessed, and the paid deal is spent (%s)" % [book])
	World.set("paid_deal", Callable())
	World.set("deal_paid", Callable())
	World.dead_rest.clear()
	World.economy = was_economy
	World.despawn(draugr)
	World.despawn(player)
	Level.unregister("mt_paidlair")


## The panel's "monsters" source (673 step 2; Main registers it on a host):
## its rows listed, a value set reaching the next spawn, reset back.
func _test_fight_panel() -> void:
	print("\n== the fight's feel on combat's tuning panel: the monsters source (673 step 2) ==")
	var mode := Net.mode
	Net.mode = Net.Mode.HOST
	Monster.set_fight_block(null)
	Tuning.register_source("monsters", Monster.tuning_value, Monster.set_tuning_value, Monster.tuning_fields)
	var rows: Array = Tuning.fields().filter(func(r: Dictionary) -> bool: return str(r["path"]).begins_with("monsters."))
	var windup: Array = rows.filter(func(r: Dictionary) -> bool: return r["path"] == "monsters.fight.windup_ticks")
	_check(rows.size() == 20 and windup.size() == 1 and windup[0]["kind"] == "int" and windup[0]["takes"] == "spawn",
		"20 rows listed (698's band_min, 338 amended (4)'s lead_ticks, strike_recover_ticks and settle_ticks too), windup_ticks an int taken at spawn (%s)" % [windup])
	_check(Tuning.apply("monsters.fight.windup_ticks", 9) and Tuning.apply("monsters.fight.flee_below.bold", 0.2),
		"windup_ticks and the bold one's flee_below set")
	var e := _build(["#####", "#.b.#", "#####"])
	var brute := e["b"][0] as Monster
	_check(brute.windup_ticks == 9 and is_equal_approx(brute.flee_below[Monster.Temper.BOLD], 0.2)
		and is_equal_approx(brute.flee_below[Monster.Temper.COWARDLY], 0.6), "the next spawn fights with them, the rest as they were")
	_check(Tuning.reset("monsters.fight.windup_ticks") and Tuning.reset("monsters.fight.flee_below.bold")
		and Monster.fight_for("brute")["windup_ticks"] == 6 and is_equal_approx(Monster.fight_for("brute")["flee_below"]["bold"], 0.15),
		"reset: the file's values again")
	World.despawn(brute)
	Tuning._sources.erase("monsters")
	Monster.set_fight_block(null)
	Net.mode = mode


## The fight's feel as data (673 step 2; release: "the move must not change
## any fight"): every kind's fight from levels/monsters.json is the old
## in-code constants', its row's overrides included, and a spawned one
## carries them; the tuning panel's block reaches new spawns, and null
## reads the file again.
func _test_fight_data() -> void:
	print("\n== the fight's feel as data: every kind's as the constants were (673 step 2) ==")
	Monster.set_fight_block(null)
	var old := {"windup_ticks": 6, "charge_range": 4, "charge_pace": 0.5, "dart_after_ticks": 3, "backstab_damage": 1,
		"pace_spread": 0.15, "cooldown_spread": 2, "flank_patience_ticks": 20, "flee_ticks": 60, "flee_tiles": 6,
		"flee_near_tiles": 4, "rout_hurt": 0.7, "dread_flee_below": 0.5, "flee_below": {"bold": 0.15, "cautious": 0.35, "cowardly": 0.6},
		"band_min": 3}
	var differ: Array[String] = []
	# Rows tuned since (each its decision's): the hill cat's dart (814, combat's).
	var tuned := {"hill_cat.dart_after_ticks": 6}
	for kind: String in Monster.kinds():
		var rules := Monster.fight_for(kind)
		for key: String in old:
			var at := "%s.%s" % [kind, key]
			if tuned.has(at):
				if rules.get(key) != tuned[at]:
					differ.append("%s: %s, not its tuned %s" % [at, rules.get(key), tuned[at]])
				continue
			if str(rules.get(key)) != str(old[key]) or typeof(rules.get(key)) != typeof(old[key]):
				differ.append("%s.%s: %s" % [kind, key, rules.get(key)])
	_check(differ.is_empty() and Monster.kinds().size() > 10 and not Monster.kinds().has("fight"),
		"each of %d kinds fights as the constants did, overrides included, and \"fight\" is no kind (%s)" % [Monster.kinds().size(), differ])
	var rows: Array[String] = ["#####", "#.b.#", "#####"]
	var e := _build(rows)
	var brute := e["b"][0] as Monster
	_check(brute.windup_ticks == Monster.WINDUP_TICKS and brute.charge_range == Monster.CHARGE_RANGE and is_equal_approx(brute.charge_pace, Monster.CHARGE_PACE)
		and brute.flee_ticks == Monster.FLEE_TICKS and is_equal_approx(brute.flee_below[Monster.Temper.CAUTIOUS], 0.35),
		"a spawned brute carries them (windup %d, charge %d)" % [brute.windup_ticks, brute.charge_range])
	Monster.set_fight_block({"windup_ticks": 9, "flee_below": {"bold": 0.2}})
	var later := Monster.fight_for("brute")
	_check(later["windup_ticks"] == 9 and is_equal_approx(later["flee_below"]["bold"], 0.2) and is_equal_approx(later["flee_below"]["cowardly"], 0.6)
		and brute.windup_ticks == Monster.WINDUP_TICKS, "the panel's block reaches new spawns, the rest as they were, the spawned one unchanged")
	Monster.set_fight_block(null)
	_check(Monster.fight_for("brute")["windup_ticks"] == 6, "null reads the file again")
	# The tuning panel's source "monsters" (673 step 2; combat's Tuning.register_source).
	var rows_listed := Monster.tuning_fields()
	_check(rows_listed.size() == Monster.FIGHT_DEFAULTS.size() + 2 and rows_listed.all(func(r: Dictionary) -> bool:
			return r["group"] == "Monsters" and r["owner"] == "enemy-ai" and r["takes"] == "spawn" and Monster.tuning_value(r["path"]) != null),
		"the panel lists each fight value, flee_below by temper, every one read (%d rows)" % rows_listed.size())
	_check(Monster.tuning_value("monsters.fight.windup_ticks") == 6 and Monster.tuning_value("monsters.fight.flee_below.cautious") == 0.35
		and Monster.tuning_value("monsters.imp.fight.windup_ticks") == null and Monster.tuning_value("monsters.fight.nothing") == null
		and Monster.tuning_value("monsters.nobody.fight.windup_ticks") == null, "each value read; a kind's own null where it has none, an unknown one null")
	_check(Monster.set_tuning_value("monsters.fight.windup_ticks", 8.0) and Monster.set_tuning_value("monsters.fight.flee_below.bold", 0.3)
		and Monster.set_tuning_value("monsters.imp.fight.windup_ticks", 12) and not Monster.set_tuning_value("monsters.fight.nothing", 1)
		and not Monster.set_tuning_value("monsters.fight.flee_below.brave", 0.1),
		"set through the source; an unknown one refused")
	var imp_rules := Monster.fight_for("imp")
	var brute_rules := Monster.fight_for("brute")
	_check(brute_rules["windup_ticks"] == 8 and typeof(brute_rules["windup_ticks"]) == TYPE_INT and is_equal_approx(brute_rules["flee_below"]["bold"], 0.3)
		and imp_rules["windup_ticks"] == 12 and Monster.tuning_value("monsters.imp.fight.windup_ticks") == 12,
		"the block for every kind, an int kept an int, and the imp's own over it (%s, %s)" % [brute_rules["windup_ticks"], imp_rules["windup_ticks"]])
	Monster.set_fight_block(null)
	Monster.kinds()["imp"]["fight"] = {}
	World.despawn(brute)


func _test_draugr() -> void:
	print("
== the draugr: talks first, a pact for gold at a deal, his level by the charges in his zone, the living's coming heals him, yields at 1 hp, rests and stills the dead, rises again (decisions 548, 573) ==")
	Monster.idling = true
	var rows: Array[String] = ["#############", "#...........#", "#.....u.....#", "#...........#", "#..........k#", "#############"]
	Level.register("mt_lair", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 8, 4], "name": "lair"}]}})
	var e := _build(rows, {}, {}, "mt_lair")
	var draugr := e["u"][0] as Draugr
	var skeleton: Monster = e["k"][0]
	_check(draugr != null and Level._spec_for("monster_draugr", Level.MONSTER_TYPES)["script"] == "res://sim/draugr.gd",
		"a draugr marker spawns a Draugr (his kind's script)")
	_check(draugr.boss and draugr.given_name == "" and not skeleton.boss and skeleton.given_name == "",
		"752: the draugr a boss by his kind, no name given; a skeleton neither")
	_check(int(draugr.blows.get("battle_axe", {}).get("recover", 0)) == 3,
		"his plain heavy blow with his axe plants him 3 ticks after it (750's recover, through World.blow_verb)")
	# Her node "Player1" as Main names it, her shown name Tove (548 amended (2), voice's find on
	# look_draugrwall3: "Why have you entered my Hall, Player1?" under her plate's own name).
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1", "label": "Tove"})) as Player
	player.player_id = "p1"
	_room.add_child(player)
	World.spawn(player, Vector2i(11, 2))
	draugr.sight_range = 8
	draugr.senses.cone_cos = -1.0
	var was_economy := World.economy
	World.economy = Economy.new({"purses": {"p1": 200}})
	var spawned: Array[GridEntity] = []
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var risen := EntityFactory.build(spec)
		_room.add_child(risen)
		World.spawn(risen, spec["tile"])
		spawned.append(risen)
		return risen
	var spoken: Array = []
	draugr.offer_spoken.connect(func(id: String, offer: Dictionary) -> void: spoken.append([id, offer]))
	var said: Array = []
	draugr.said.connect(func(text: String) -> void: said.append(text))
	var doors: Array = []
	draugr.hall_door.connect(func(open: bool) -> void: doors.append(open))
	var unpaid_by: Array = []
	draugr.beaten_unpaid.connect(func(ids: Array) -> void: unpaid_by.append(ids))
	var offers := draugr.offers_for("p1")
	_check(draugr.talks and offers.size() == 2 and offers[0]["kind"] == "deal" and offers[0]["cost"] == 10
		and offers[0]["what"]["most"] == 100 and offers[0]["what"]["steps"] == [10, 50, 100] and offers[1]["id"] == "deal:%d:refuse" % draugr.id,
		"he talks, and offers a pact at the deals' steps (Jeff: the least 10 gold), and the refusal after (%s)" % [offers])
	World.step()
	_check(spoken.is_empty(), "outside his lair he says nothing")
	_move_to(player, Vector2i(7, 2))
	World.step()
	_check(doors == [false] and said == ["Why have you entered my Hall, Tove?"] and spoken.is_empty() and draugr.hall_shut,
		"come into his lair: his Hall shuts, and he asks why (%s, %s)" % [doors, said])
	for i in Draugr.ASK_DELAY_TICKS + 5:
		World.step()
	_check(spoken.size() == 1 and spoken[0][0] == "p1" and spoken[0][1]["words"] == Draugr.WORDS and said.size() == 1,
		"after a pause he asks for the gold, once, and explains nothing more (%s)" % [spoken.size()])
	_check(draugr.target == null and player.hp == player.max_hp, "seated, he fights nobody unasked")
	var zones_asked: Array = []
	World.charges_in = func(zone_name: String) -> int:
		zones_asked.append(zone_name)
		return 10
	var taken := draugr.accept_offer(player, offers[0], 60)
	_check(taken["ok"] and draugr.state == Draugr.State.PACT and draugr.difficulty == "normal" and World.gold_of("p1") == 140,
		"60 gold: the normal deal (50 reached, not 100), and the gold his (%s, %s)" % [taken, World.gold_of("p1")])
	var waves := World.has_method("try_spin")  # The waves ride with combat's moves (603).
	_check(zones_asked.size() == 1 and draugr.charges_met == 10 and draugr.max_hp == roundi(30 * (1.5 + 10 * Draugr.CHARGE_SCALE)) and draugr.hp == draugr.max_hp
		and spawned.size() == (0 if waves else 2) and draugr._risen_left == (2 if waves else 0) and draugr.offers_for("p1").is_empty(),
		"10 charges in his zone: he grows to normal's and a step a charge, his dead (normal's one and one more) %s, and offers nothing while it is on (%d hp)" % ["to rise in waves" if waves else "risen", draugr.max_hp])
	World.charges_in = Callable()
	World.damage(draugr, 16, player)
	_check(spawned.size() == (1 if waves else 2), "past three quarters of his hp: the first wave (%d)" % spawned.size())
	World.damage(draugr, 24, player)
	_check(spawned.size() == 2 and draugr._risen_left == 0, "past a half, the rest (%d)" % spawned.size())
	var hurt := draugr.hp
	draugr.living_came(player)
	_check(draugr.hp == mini(hurt + roundi(draugr.max_hp * Draugr.LIVING_HEAL), draugr.max_hp) and draugr.hp > hurt and draugr.max_hp == 60,
		"the living come in: half his most back at once, his level as it was (%d to %d of %d)" % [hurt, draugr.hp, draugr.max_hp])
	var before := draugr.hp
	World.lay_downed(player, 50)
	World.step()
	World.step()
	_check(draugr.state == Draugr.State.PACT and draugr.hp == before and draugr.challenger_id == "p1",
		"his challenger downed in his lair: the pact holds, and he does not heal (Mortally Wounded)")
	World.raise_downed(player, player.max_hp)
	var fought := false
	for i in 20:
		World.step()
		if draugr.target == player:
			fought = true
			break
	_check(fought, "he fights his challenger")
	_check(said.count(Draugr.ANGER) == 1, "taking up the fight he says his anger, once (%s)" % [said])
	World.knock_down(draugr, player, 10)
	_check(not World.is_down(draugr) and draugr.down_until <= World.tick and World.is_stunned(draugr),
		"knocked down, he only staggers: never on the floor (573 amended (4))")
	var fell := draugr.tile
	World.damage(draugr, 999, player)
	_check(draugr.spawned and draugr.hp == draugr.max_hp and draugr.max_hp == 30 and draugr.blessed_last == ["p1"],
		"beaten, he yields, never dies: the players in his lair are blessed (%s)" % [draugr.blessed_last])
	_check(unpaid_by.is_empty(), "a pact won: beaten_unpaid never said (714 amended (3); %s)" % [unpaid_by])
	_check(said.back() == Draugr.WON and doors.back() == true and not draugr.hall_shut, "\"%s\", and his Hall opens" % said.back())
	_check(draugr.state == Draugr.State.AT_REST and draugr.rests_until == World.steps + Draugr.rest_steps()
		and draugr.spawn_spec["props"].get("rests_until") == draugr.rests_until and not World.is_down(draugr),
		"and rests rise_s (300 s, 714 amended (2)), standing (573 amended (3): never lying), kept in his props")
	_check(draugr.gone and not draugr.holds_cell and draugr.pile_at == fell and draugr.tile == draugr.home
		and World.get_entity_at(draugr.home) != draugr and World.get_entity_at(fell) != draugr and not World.can_target(player, draugr)
		and draugr.pile_facing in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
		and draugr.spawn_spec["props"].get("pile") == [fell.x, fell.y],
		"beaten, he is gone (573 amended (4)): his remains where he fell (%s, facing %s), he at his seat holding no cell, struck by nothing" % [draugr.pile_at, draugr.pile_facing])
	_check(Main.talk_cell(draugr) == fell, "the one who would talk to him talks at his remains")
	_check(draugr.peaceable and draugr.resting() and draugr.offers_for("p1").is_empty() and draugr.rest_words() == "He rests. Come back in 5 minutes.",
		"at rest a click talks, he offers nothing, and the one who asks hears how long (%s)" % draugr.rest_words())
	_check(spawned.all(func(r: GridEntity) -> bool: return not r.spawned) and skeleton.laid, "his risen gone, the barrow's dead lie still")
	var resting_till := draugr.rests_until
	var purse := World.gold_of("p1")
	var refused := draugr.accept_offer(player, {"id": "deal:%d" % draugr.id}, 20)
	_check(not refused["ok"] and draugr.state == Draugr.State.AT_REST and World.gold_of("p1") == purse and draugr.rests_until == resting_till
		and str(refused["line"]) == draugr.rest_words(), "no pact is bought while he rests: the gold kept, his rest's words (%s)" % refused["line"])
	var heard := spoken.size()
	_move_to(player, Vector2i(11, 2))
	World.step()
	_move_to(player, Vector2i(7, 2))
	for i in Draugr.ASK_DELAY_TICKS + 2:
		World.step()
	_check(spoken.size() == heard and not draugr.hall_shut, "at rest he is silent: no deal spoken to one come in, no hall shut")
	draugr.home = Vector2i(2, 2)
	World.step()
	_check(draugr.tile == draugr.home and draugr.gone and World.get_entity_at(draugr.home) == null and draugr.state == Draugr.State.AT_REST,
		"at rest he is kept at his seat, holding no cell (%s)" % draugr.tile)
	_move_to(player, draugr.home)
	_check(player.tile == draugr.home, "his seat is free to stand on while he is gone")
	World.steps = draugr.rests_until
	World.step()
	_check(draugr.state == Draugr.State.SEATED and not skeleton.laid and draugr.rests_until == -1, "rested, he rises, and the dead stir")
	_check(not draugr.gone and draugr.holds_cell and World.get_entity_at(draugr.tile) == draugr and World.distance(draugr.tile, draugr.home) == 1
		and draugr.pile_at == Draugr.NO_TILE and draugr.spawn_spec["props"].get("pile") == null,
		"back, his seat taken: he stands beside it, his remains gone (%s)" % draugr.tile)
	draugr.blessed_last = []
	_move_to(player, Vector2i(7, 2))
	for i in Draugr.ASK_DELAY_TICKS + 2:
		World.step()
	# Jeff on v0.1.192 ("got stuck in draugr room because i dont have gold
	# and can't attack him"; "instead of no just put the word "refuse""):
	# under the least deal, the refusal is his first deal, free, and taking
	# it provokes him as a strike does, with his line, not ANGER.
	var held_gold := World.gold_of("p1")
	World.add_gold("p1", -held_gold, "test")
	var poor := draugr.offers_for("p1")
	_check(poor.size() == 2 and poor[0]["id"] == "deal:%d:refuse" % draugr.id and int(poor[0]["cost"]) == 0 and (poor[0]["what"]["steps"] as Array).is_empty()
		and poor[0]["title"] == "Refuse" and poor[0]["words"] == "%s %s" % [Draugr.WORDS, Draugr.POOR_WORDS] and int(poor[1]["cost"]) == 10 and DealPanel.no_deal(poor) == poor[0]
		and DealPanel.first_deal(poor) == poor[1] and poor[1]["words"] == Draugr.WORDS,
		"no gold: his first deal is the free refusal (what an older panel shows), the panel's Refuse, his demand then the short purse its words (608 amended (3)), his gold deal after with his demand (%s)" % [poor.map(func(o: Dictionary) -> String: return str(o["id"]))])
	var anger_was := said.count(Draugr.ANGER)
	var drawn := draugr.accept_offer(player, poor[0], 0)
	World.step()
	_check(drawn["ok"] and draugr.target == player and draugr._provoked == player and not draugr.peaceable and World.gold_of("p1") == 0
		and said.back() == Draugr.REFUSED and said.count(Draugr.ANGER) == anger_was and drawn["you_line"] == "You refuse the draugr. He laughs, and rises to strike.",
		"refused: \"Then I'll take it from you by force!\", and he fights them, no gold paid, no ANGER after (%s, %s)" % [drawn, said.slice(-2)])
	draugr._provoked = null
	draugr.target = null
	draugr._angered = false
	World.add_gold("p1", held_gold, "test")
	var gold_was := World.gold_of("p1")
	var short := draugr.accept_offer(player, draugr.offers_for("p1")[0], 9)
	World.step()
	_check(short["ok"] and World.gold_of("p1") == gold_was - 9 and draugr.state == Draugr.State.SEATED and draugr.target == player and draugr.max_hp == 30
		and short["you_line"] == "You give the draugr 9 gold, too little: he attacks."
		and short["line"] == "Tove gives the draugr 9 gold, too little: he attacks.",
		"9 gold, under the least deal (10): he keeps it and attacks, at his own level; the others read her shown name (%s)" % short["line"])
	_check(said.count(Draugr.ANGER) == 2, "a new fight: his anger once more (%d)" % said.count(Draugr.ANGER))
	World.damage(draugr, 999, player)
	_check(draugr.blessed_last.is_empty() and draugr.state == Draugr.State.AT_REST and draugr.hp == 30 and said.back() == Draugr.RESPECT
		and doors.back() == true and skeleton.laid,
		"beaten unpaid, his \"death\": his respect, no blessing, laid to rest with the dead stilled, his Hall open")
	_check(unpaid_by == [["p1"]], "and beaten_unpaid names the lair's living, for the knight's remains (714 amended (3); %s)" % [unpaid_by])
	var words_were := said.size()
	var rest_was := draugr.rests_until
	World.damage(draugr, 999, player)
	World.damage(draugr, 999, player)
	_check(said.size() == words_were and draugr.hp == 30 and draugr.state == Draugr.State.AT_REST and draugr.rests_until == rest_was,
		"a stray blow at rest finds nothing: gone, silent, his rest as it was (said %d more, %d hp)" % [said.size() - words_were, draugr.hp])
	draugr.hp = draugr.max_hp
	draugr.living_came(player)
	_check(draugr.hp == 30, "seated, the living's coming gives him nothing")
	_check(Draugr.deal_for(500)["name"] == "hard" and Draugr.deal_for(99)["name"] == "normal" and Draugr.deal_for(10)["name"] == "easy" and Draugr.deal_for(9).is_empty(),
		"a hundred or more, hard; between steps, the lower")
	# Put back from the level's table (a room reset, a restart, a regeneration: its props never had his
	# rest), he rests on by World.dead_rest, which Main saves (573 amended (3)).
	var rest_left := draugr.rests_until
	var pile := draugr.pile_at
	var pile_way := draugr.pile_facing
	_check(World.dead_rest.get("mt_lair", {}).get("pile") == [pile.x, pile.y], "his remains kept in his zone's rest (%s)" % [World.dead_rest.get("mt_lair")])
	var spec := draugr.spawn_spec.duplicate(true)
	for key in ["rests_until", "pile", "pile_facing"]:
		(spec["props"] as Dictionary).erase(key)
	spec["name"] = "DraugrAgain"
	var at := draugr.tile
	World.despawn(draugr)
	var again := EntityFactory.build(spec) as Draugr
	_room.add_child(again)
	World.spawn(again, at)
	_check(again.state == Draugr.State.AT_REST and again.rests_until == rest_left and again.peaceable and again.offers_for("p1").is_empty(),
		"put back without his props, he rests on by his zone's rest (till %d)" % again.rests_until)
	World.step()
	_check(again.gone and not again.holds_cell and again.pile_at == pile and again.pile_facing == pile_way and World.get_entity_at(at) == null,
		"and is gone again, his remains laid where they were (%s)" % again.pile_at)
	World.dead_rest.clear()
	World.despawn(again)
	World.economy = was_economy
	World.spawn_spec = Callable()
	Level.unregister("mt_lair")


func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _test_charging() -> void:
	print("\n== charging(): a brute closing its last tiles, a boar in its charge ==")
	Monster.idling = false
	var e := _build(["##############", "#P..........b#", "##############"])
	var brute: Monster = e["b"][0]
	_bold(brute)
	var charged := false
	for i in 40:
		World.step()
		if brute.charging():
			charged = World.distance(brute.tile, e["P"][0].tile) <= Monster.CHARGE_RANGE
			break
	_check(charged, "the brute charges its last CHARGE_RANGE tiles")
	e = _build(["############", "#..........#", "#....Po....#", "#..........#", "############"])
	var boar: Animal = e["o"][0]
	_check(not boar.charging(), "a boar grazing is not charging")
	World.damage(boar, 2, e["P"][0])
	World.step()
	_check(boar.charging(), "struck, the boar charges")
	Monster.idling = true


func _test_archer() -> void:
	print("\n== an archer stands off, draws and shoots; holds while someone is in the way; steps back from one close ==")
	Monster.idling = false
	var verb := Items.verb_of("bow")
	var spread: Array = verb["spread"]
	verb["spread"] = []  # Straight, as before the cone (decision 620): these check its standing off and drawing, not its aim.
	var e := _build(["##############", "#............#", "#.P......a...#", "#............#", "##############"])
	var archer: Monster = e["a"][0]
	var player: GridEntity = e["P"][0]
	_bold(archer)
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])  # As Level arms one wielding a bow (and its arrows, decision 375).
	_check(World.off_hand(archer) == "draw", "a bow in its hands: it draws")
	var from := archer.tile
	var shot: Dictionary = {}
	var drawn := false
	for i in 40:
		World.step()
		drawn = drawn or archer.raised == "draw"
		for hit: Dictionary in _damage_log:
			if hit["cause"] == &"shot" and hit["source"] == archer:
				shot = hit
		if not shot.is_empty():
			break
	_check(drawn and not shot.is_empty() and shot["entity"] == player and archer.tile == from,
			"it draws where it stands and shoots the player 7 off (%s)" % [shot])
	_check(not shot.is_empty() and int(shot["tick"]) >= 4, "once its draw's step reaches it, 7 cells, at the pull's 4 ticks (decisions 583, 928; tick %s)" % shot.get("tick"))
	# Struck as it draws (928: the pull is one tick, so struck in the nock): the draw starts again.
	for i in 12:
		World.step()
		if archer.raised == "draw" and World.draw_step(archer) < 0:
			break
	var nocking := archer.raised == "draw" and World.draw_step(archer) < 0
	var began := archer.raised_tick
	World.damage(archer, 1, player)
	World.step()
	_check(nocking and (archer.raised != "draw" or archer.raised_tick > began),
			"struck while nocking, its draw is spoilt and begun again (raised %s, from %d, was %d)" % [archer.raised, archer.raised_tick, began])
	# Someone in the way (a friend would be; a crate stays put): it does
	# not shoot from there, but moves till it has a clear line.
	e = _build(["##############", "#............#", "#.P...c..a...#", "#............#", "##############"])
	archer = e["a"][0]
	_bold(archer)
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])  # As Level arms one wielding a bow (and its arrows, decision 375).
	from = archer.tile
	var shot_from := Vector2i(-1, -1)
	for i in 60:
		World.step()
		if shot_from == Vector2i(-1, -1) and _damage_log.any(func(hit: Dictionary) -> bool: return hit["cause"] == &"shot"):
			shot_from = archer.tile
	_check(shot_from != Vector2i(-1, -1) and shot_from != from and shot_from.y != from.y,
			"a crate on its line: it moves off it (to %s), then shoots" % [shot_from])
	# One too close.
	e = _build(["##############", "#............#", "#....P.a.....#", "#............#", "##############"])
	archer = e["a"][0]
	player = e["P"][0]
	_bold(archer)
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])  # As Level arms one wielding a bow (and its arrows, decision 375).
	for i in 10:
		World.step()
	_check(World.distance(archer.tile, player.tile) >= Monster.KEEP_NEAR, "2 off, it steps back to %d" % World.distance(archer.tile, player.tile))
	# Its arrows spent (blunt blows wear them, decision 375): it can't draw,
	# and comes on as its kind does.
	e = _build(["##############", "#............#", "#.P......a...#", "#............#", "##############"])
	archer = e["a"][0]
	player = e["P"][0]
	_bold(archer)
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
	World.items.set_condition(World.slot_uid(archer, Items.LEFT_HAND), 0)
	_check(World.off_hand(archer) == "", "its arrows spent, it can't draw")
	var closed := false
	for i in 40:
		World.step()
		closed = closed or World.are_adjacent(archer.tile, player.tile)
	_check(closed and archer.raised != "draw", "it comes on to fight hand to hand")
	Monster.idling = true
	verb["spread"] = spread


## Ticks an archer held its draw when it loosed, and whether its arrow
## struck [param avoid] (decision 620, enemy-ai's side); -1 for no loose.
func _held_at_loose(e: Dictionary, archer: Monster, ticks: int, avoid: GridEntity = null) -> Array:
	var held := [-1]
	var on_loose := func(by: GridEntity, _angle: float, _step: int) -> void:
		if by == archer and held[0] < 0:
			held[0] = World.tick - archer.raised_tick
	World.loosed.connect(on_loose)
	var struck := false
	for i in ticks:
		World.step()
		struck = struck or (avoid != null and _damage_log.any(func(hit: Dictionary) -> bool: return hit["entity"] == avoid))
		if held[0] >= 0:
			break
	World.loosed.disconnect(on_loose)
	return [held[0], struck]


func _test_archer_hold() -> void:
	print("
== an archer holds its draw till its cone closes to its kind's aim_spread, or its hold cap; a friend on an edge holds it (decision 620) ==")
	Monster.idling = false
	var kinds := Monster.kinds()
	_check(is_equal_approx(float(kinds["imp"]["aim_spread"]), 16.0) and int(kinds["imp"]["aim_hold_max"]) == 12
			and is_equal_approx(float(kinds["skeleton"]["aim_spread"]), 4.0) and is_equal_approx(float(kinds["skeleton_guard"]["aim_spread"]), 4.0) and float(kinds["wolf"]["aim_spread"]) == 0.0,
			"the rows' holds read: imp 16/12, skeleton and guard 4/30 (full draw, 669), none for a wolf")
	var folder: String = preload("res://tests/test_ports.gd").scratch("monster_test/")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "aim_kinds.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"steady": {"aim_spread": 0.5, "aim_hold_max": 40}}))
	file.close()
	var read := Monster.read_kinds(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(is_equal_approx(float(read["steady"]["aim_spread"]), float(Items.verb_of("bow")["spread_floor"])),
			"an aim_spread under the bow's floor is raised to it, with a warning (%s)" % read["steady"]["aim_spread"])
	# Three off, its first step reaches: the draw's cone says when it looses.
	for hold: Array in [[0.0, 0, 4, "no hold: as soon as the pull, 4 ticks (928)"], [16.0, 0, 6, "16 degrees: the aim closing, 6 ticks (928)"],
			[6.0, 0, 10, "6 degrees: at the aimed step, 10 ticks (928)"], [2.0, 25, 25, "under the floor, capped at 25: at the cap, 25 ticks"]]:
		var e := _build(["##########", "#........#", "#..P..a..#", "#........#", "##########"])
		var archer: Monster = e["a"][0]
		_bold(archer)
		archer.reaction_ticks = 0
		archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
		archer.aim_spread = hold[0]
		archer.aim_hold_max = hold[1]
		var held: int = _held_at_loose(e, archer, 60)[0]
		_check(held == hold[2], "%s (held %d)" % [hold[3], held])
	# Five off, a crate beside its line two cells out, inside its cone as it
	# draws: it holds past its cap (4, not firing while blocked) till the
	# cone clears it (about 11 degrees, 7 ticks; decision 669's draw).
	var e := _build(["#############", "#...........#", "#....P....a.#", "#.......c...#", "#############"])
	var archer: Monster = e["a"][0]
	var crate: GridEntity = e["c"][0]
	_bold(archer)
	archer.reaction_ticks = 0
	archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
	archer.aim_spread = 16.0
	archer.aim_hold_max = 4
	var r := _held_at_loose(e, archer, 80, crate)
	_check(int(r[0]) > archer.aim_hold_max, "a crate on its cone's edge: it holds past its cap (held %d)" % r[0])
	_check(int(r[0]) >= 0 and not r[1], "then looses once the cone clears it, the crate unstruck")
	Monster.idling = true


func _test_worn_bundles() -> void:
	print("\n== archers' arrows: some come worn (4 to 9 of 10), most whole; a saved bundle keeps its wear ==")
	Monster.idling = false
	var rows: Array[String] = ["######################"]
	for y in 3:
		rows.append("#aaaaaaaaaaaaaaaaaaaa#")
	rows.append("######################")
	var e := _build(rows)
	var worn := 0
	var whole := 0
	var odd := 0
	for archer: Monster in e["a"]:
		archer.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
	World.step()
	for archer: Monster in e["a"]:
		var condition := World.items.condition_of(World.slot_uid(archer, Items.LEFT_HAND))
		if condition == Items.condition_max("arrows"):
			whole += 1
		elif condition >= Monster.WORN_BUNDLE.x and condition <= Monster.WORN_BUNDLE.y:
			worn += 1
		else:
			odd += 1
	_check(odd == 0 and worn >= 9 and worn <= 27, "of 60, %d worn, %d whole, %d neither" % [worn, whole, odd])
	# One from a save: its bundle's instance came with it.
	e = _build(["#####", "#.a.#", "#####"])
	var saved: Monster = e["a"][0]
	saved.slots = PackedStringArray(["", "", "", "", "bow", "arrows"])
	var uid := World.slot_uid(saved, Items.LEFT_HAND)
	World.items.set_condition(uid, 2)
	for i in 3:
		World.step()
	_check(World.items.condition_of(uid) == 2, "a saved bundle keeps its wear (%d)" % World.items.condition_of(uid))
	Monster.idling = true


func _test_shield() -> void:
	print("\n== a shield is up, turned to its foe, while it is near; down far off or out of breath; a sneak goes round a raised one ==")
	Monster.idling = false
	var e := _build(["############", "#..........#", "#.P......i.#", "#..........#", "############"])
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	_bold(imp)
	imp.slots = PackedStringArray(["", "", "", "", "", "shield"])  # As Level arms one wielding a shield.
	World.step()
	_check(World.off_hand(imp) == "block" and imp.raised.is_empty(), "far off, its shield is down")
	for i in 40:
		World.step()
		if World.distance(imp.tile, player.tile) <= Monster.GUARD_TILES:
			break
	World.step()
	_check(imp.raised == "block" and not World.guarding(imp, player).is_empty(),
			"near, it is up and turned to the player (%s, facing %s)" % [imp.raised, imp.facing])
	imp.stamina = 5
	World.step()
	_check(imp.raised.is_empty(), "out of breath, it lowers it")
	# A sneak against a player's raised shield: it strikes round it.
	e = _build(["############", "#..........#", "#....P.s...#", "#..........#", "############"])
	player = e["P"][0]
	var sneak: Monster = e["s"][0]
	_bold(sneak)
	player.slots[Items.LEFT_HAND] = "shield"
	World.face(player, Vector2i(1, 0))
	World.try_stance(player, "block")
	var struck := 0
	for i in 60:
		World.step()
		for hit: Dictionary in _damage_log:
			if hit["source"] == sneak and int(hit["tick"]) == World.tick:
				struck += 1
	_check(struck > 0, "the sneak gets blows in (%d) round the shield" % struck)
	Monster.idling = true


## A blow at [param target] from [param by], at once (no lead, no AI), resolved.
func _blow_at(by: Monster, target: GridEntity) -> void:
	by.lead_ticks = 0
	by.next_attack_tick = 0
	by.next_move_tick = 0
	World.try_attack(by, target)
	World.step()


## 340 amended: a blow a raised shield takes whole throws its attacker back,
## stunned SHIELD_RECOIL_STUN (cause &"guarded"), the holder's opening; a
## sword's parry, a broken guard, and the buckler too.
func _test_shield_recoil() -> void:
	print("
== 340 amended: a blow taken on a raised shield throws its attacker back ==")
	var had_noticing := Monster.noticing
	Monster.noticing = false  # These test what a blow does, not how a monster picks one.
	for shield: String in ["shield", "buckler"]:
		for kind: String in ["i", "x"]:
			var e := _build(["#######", "#.P%s..#" % kind, "#######"])
			var foe: Monster = e[kind][0]
			var player: GridEntity = e["P"][0]
			player.slots[Items.LEFT_HAND] = shield
			World.face(player, Vector2i(1, 0))
			World.try_stance(player, "block")
			var told: Array = []
			foe.stunned.connect(func(ticks: int, cause: StringName) -> void: told.append([ticks, cause]))
			var hp := player.hp
			_blow_at(foe, player)
			_check(World.is_stunned(foe) and foe.stun_cause == &"guarded" and told == [[World.SHIELD_RECOIL_STUN, &"guarded"]]
					and player.raised == "block",
					"%s's blow on a raised %s: thrown back %d ticks, &\"guarded\", the guard held (%s, %s, hp %d of %d)" % [
					foe.name, shield, World.SHIELD_RECOIL_STUN, told, player.raised, player.hp, hp])
	# A sword's parry: no recoil.
	var e := _build(["#######", "#.Pi..#", "#######"])
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	player.slots[Items.RIGHT_HAND] = "sword"
	World.face(player, Vector2i(1, 0))
	player.next_attack_tick = 0
	_blow_at(imp, player)
	_check(not World.is_stunned(imp), "a sword's parry throws nothing back")
	# A shield that gives out (340 amended (2): short of the stamina; no blow breaks a
	# player's): no recoil, and the holder not stunned.
	e = _build(["#######", "#.Pi..#", "#######"])
	imp = e["i"][0]
	player = e["P"][0]
	player.slots[Items.LEFT_HAND] = "shield"
	World.face(player, Vector2i(1, 0))
	World.try_stance(player, "block")
	imp.attack_damage = 4
	player.stamina = 2
	_blow_at(imp, player)
	_check(not World.is_stunned(imp) and not World.is_stunned(player) and player.raised == "",
			"a shield that gives out: no recoil, the holder not stunned, the shield down")
	Monster.noticing = had_noticing


## 340 amended: a lowered shield guards its arm's side (the holder's left)
## at half its absorb, with no recoil; the other side, nothing.
func _test_lowered_shield() -> void:
	print("
== 340 amended: a lowered shield half-guards its own side ==")
	var had_noticing := Monster.noticing
	Monster.noticing = false
	var taken := {}
	for at: Vector2i in [Vector2i(3, 1), Vector2i(3, 3)]:  # Facing east: north is its left, south its right.
		var e := _build(["#######", "#.....#", "#.....#", "#.....#", "#######"])
		var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(3, 2))
		player.slots[Items.LEFT_HAND] = "shield"
		World.face(player, Vector2i(1, 0))
		var imp := EntityFactory.build(SPECS["i"].duplicate(true).merged({"name": "Imp9"})) as Monster
		_room.add_child(imp)
		World.spawn(imp, at)
		_check(World.guarding(player, imp).is_empty(), "lowered, guarding (the AI's) sees no guard from %s" % at)
		var hp := player.hp
		_blow_at(imp, player)
		taken[at] = hp - player.hp
		_check(not World.is_stunned(imp), "no recoil off a lowered shield (from %s)" % at)
	_check(int(taken[Vector2i(3, 1)]) == 0 and int(taken[Vector2i(3, 3)]) >= 1,
			"an imp's poke from its shield side: %d taken; from the other: %d" % [taken[Vector2i(3, 1)], taken[Vector2i(3, 3)]])
	var e := _build(["#######", "#.....#", "#.....#", "#######"])
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	player.slots[Items.LEFT_HAND] = "shield"
	World.face(player, Vector2i(1, 0))
	var imp := EntityFactory.build(SPECS["i"].duplicate(true).merged({"name": "Imp9"})) as Monster
	_room.add_child(imp)
	World.spawn(imp, Vector2i(3, 1))
	var lowered := World.lowered_guard(player, imp)
	_check(is_equal_approx(float(lowered.get("absorb", 0.0)), 0.5) and lowered.get("lowered", false),
			"the round shield lowered: absorb 0.5 of its 1.0 (%s)" % [lowered.get("absorb")])
	player.winded = true
	_check(World.lowered_guard(player, imp).is_empty(), "winded, nothing")
	Monster.noticing = had_noticing


## 340 amended, the coordinator's check: recoil goes both ways, so a
## skeleton guard's raised shield meets a sword player's blows; a sword still
## beats it from the front in fair time (its blow weighs past 3.5 and breaks
## the guard), no stalemate.
func _test_sword_beats_guard() -> void:
	print("
== 340 amended: a sword beats a skeleton guard's shield from the front ==")
	Monster.idling = false
	var e := _build(["#########", "#.......#", "#..Pg...#", "#.......#", "#########"])  # Toe to toe: a guard holds its post.
	var guard: Monster = e["g"][0]
	var player: GridEntity = e["P"][0]
	_bold(guard)
	guard.slots = PackedStringArray(["", "", "", "", "", "shield"])  # As Level arms one with a shield.
	player.slots[Items.RIGHT_HAND] = "sword"
	player.max_hp = 999
	player.hp = 999
	var thrown: Array[int] = [0]  # Arrays: a lambda takes ints by value.
	var broken: Array[int] = [0]
	var swings: Array[int] = [0]
	var on_stun := func(_ticks: int, cause: StringName) -> void:
		if cause == &"guarded":
			thrown[0] += 1
	player.stunned.connect(on_stun)
	var on_break := func(target: GridEntity, _source: GridEntity, was_broken: bool) -> void:
		if target == guard and was_broken:
			broken[0] += 1
	World.guard_met.connect(on_break)
	var ticks := 0
	while ticks < 600 and guard.spawned and guard.hp > 0:
		if World.distance(player.tile, guard.tile) <= 1:
			World.face(player, guard.tile - player.tile)
			swings[0] += 1 if World.try_attack(player, guard) else 0
		World.step()
		ticks += 1
	World.guard_met.disconnect(on_break)
	_check(not guard.spawned or guard.hp <= 0,
			"a sword brings a shielded skeleton guard down in %.1f s (%d swings, its guard broken %d times, the player thrown back %d, raised %s)" % [ticks / 10.0, swings[0], broken[0], thrown[0], guard.raised])
	_check(ticks <= 300, "in fair time, no stalemate (%d ticks)" % ticks)
	Monster.idling = true


## 379 amended: the one bashed is told so, which way and by whom, and its
## stun carries &"bash".
func _test_bash_told() -> void:
	print("
== 379 amended: a bash told to the one bashed ==")
	var had_noticing := Monster.noticing
	Monster.noticing = false
	var e := _build(["########", "#.Pi...#", "########"])
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	player.slots[Items.LEFT_HAND] = "shield"
	World.face(player, Vector2i(1, 0))
	World.try_stance(player, "block")
	var told: Array = []
	imp.bashed.connect(func(direction: Vector2i, by: NodePath) -> void: told.append([direction, by]))
	_check(World.try_bash(player, imp), "the player bashes the imp")
	World.step()
	_check(told.size() == 1 and told[0][1] == player.get_path() and (told[0][0] == Vector2i(1, 0) or told[0][0] == Vector2i.ZERO),
			"told once, by the player, driven east or held (%s)" % [told])
	_check(imp.stun_cause == &"bash", "its stagger's cause: &\"%s\"" % imp.stun_cause)
	Monster.noticing = had_noticing


func _test_monster_bash() -> void:
	print("
== a shield-bearer bashes a guard up against it, then strikes; never an open foe; cornered, it bashes free (decision 411) ==")
	Monster.idling = false
	var bashes: Array[Dictionary] = []
	var on_bash := func(by: GridEntity, target: GridEntity, opened: bool) -> void:
		bashes.append({"by": by, "target": target, "opened": opened, "tick": World.tick})
	World.shield_bashed.connect(on_bash)
	# An open foe: blows, no bash.
	var e := _build(["#######", "#.Pi..#", "#######"])
	var imp: Monster = e["i"][0]
	var player: GridEntity = e["P"][0]
	_bold(imp)
	imp.slots = PackedStringArray(["", "", "", "", "", "shield"])
	var struck := 0
	for i in 60:
		World.step()
		for hit: Dictionary in _damage_log:
			if hit["source"] == imp and int(hit["tick"]) == World.tick:
				struck += 1
	_check(struck > 0 and bashes.is_empty(), "at an open foe it strikes (%d blows) and never bashes (%d)" % [struck, bashes.size()])
	# A foe behind a raised shield: bashed open, then struck.
	e = _build(["#######", "#.Pi..#", "#######"])
	imp = e["i"][0]
	player = e["P"][0]
	_bold(imp)
	imp.slots = PackedStringArray(["", "", "", "", "", "shield"])
	player.slots[Items.LEFT_HAND] = "shield"
	World.face(player, Vector2i(1, 0))
	World.try_stance(player, "block")
	_check(not World.guarding(player, imp).is_empty(), "the player's shield is up against it")
	var bashed_at := -1
	var struck_after := 0
	for i in 60:
		World.step()
		if bashed_at < 0 and not bashes.is_empty():
			bashed_at = World.tick
		if player.raised.is_empty() and player.guard_broken_until <= World.tick:
			World.try_stance(player, "block")  # The player raises it again as soon as it may.
		for hit: Dictionary in _damage_log:
			if hit["source"] == imp and int(hit["tick"]) == World.tick and bashed_at >= 0:
				struck_after += 1
	_check(not bashes.is_empty() and bashes[0]["by"] == imp and bashes[0]["target"] == player and bashes[0]["opened"],
		"it bashes the guard open (%s)" % [bashes.slice(0, 1)])
	_check(struck_after > 0, "and its blows land after (%d)" % struck_after)
	# Cornered while it flees: a bash to break free.
	bashes.clear()
	e = _build(["######", "#iP..#", "######"])
	imp = e["i"][0]
	player = e["P"][0]
	_bold(imp)
	imp.slots = PackedStringArray(["", "", "", "", "", "shield"])
	imp._flee(player.tile)
	for i in 30:
		World.step()
	_check(not bashes.is_empty() and bashes[0]["by"] == imp, "cornered, it bashes the one hemming it in (%d)" % bashes.size())
	# And without a shield it only waits.
	bashes.clear()
	e = _build(["######", "#iP..#", "######"])
	imp = e["i"][0]
	player = e["P"][0]
	_bold(imp)
	imp._flee(player.tile)
	for i in 30:
		World.step()
	_check(bashes.is_empty(), "no shield, no bash")
	World.shield_bashed.disconnect(on_bash)
	Monster.idling = true


func _test_monster_wind_up() -> void:
	print("
== a monster with a giant axe winds its blow up (World.try_wind_up) and stands till it falls; a brute with one uses only that ==")
	Monster.idling = false
	for symbol in ["i", "b"]:
		var e := _build(["#######", "#.P" + symbol + "..#", "#######"])
		var monster: Monster = e[symbol][0]
		var player: GridEntity = e["P"][0]
		_bold(monster)
		monster.slots = PackedStringArray(["", "", "", "", "giant_axe", ""])  # As Level arms one wielding it.
		var wound := {}
		var stood := true
		var struck_at := -1
		for i in 40:
			World.step()
			if wound.is_empty():
				wound = World.winding(monster).duplicate()
			elif World.tick <= int(wound["lands"]) and monster.tile != wound["from"]:
				stood = false
			for hit: Dictionary in _damage_log:
				if hit["source"] == monster and int(hit["tick"]) == World.tick and struck_at < 0:
					struck_at = World.tick
			if struck_at >= 0:
				break
		_check(not wound.is_empty() and wound["target"] == player and monster._windup.is_empty(),
			"the %s winds up through World (%s), not its own wind-up" % [monster.name, wound])
		_check(stood and not wound.is_empty() and struck_at >= int(wound["lands"]),
			"it stands while winding and the blow falls when due (tick %d, due %s)" % [struck_at, wound.get("lands")])
	Monster.idling = true


func _test_meets_wind_up() -> void:
	print("
== a foe winding a heavy blow up at it: the cautious step out of reach, a shield-bearer bashes, the bold fight on ==")
	Monster.idling = false
	for case in ["cautious", "shield", "bold", "sword"]:
		var e := _build(["########", "#.Pi...#", "########"])
		var imp: Monster = e["i"][0]
		var player: GridEntity = e["P"][0]
		_bold(imp)
		if case == "cautious" or case == "sword":
			imp.temper = Monster.Temper.CAUTIOUS
		if case == "shield" or case == "sword":
			imp.slots = PackedStringArray(["", "", "", "", "", "shield"])
		if case == "bold":
			# Not a dart's step out after its own blow (392 amended (5)'s 6-tick
			# wind-up lands in the imp's dart, an 8-tick one did not).
			imp.tactic = Monster.Tactic.PLAIN
		player.slots[Items.RIGHT_HAND] = "sword" if case == "sword" else "giant_axe"
		for i in 30:
			World.step()
			if imp.target == player and World.try_wind_up(player, imp):
				break
		var wound := World.winding(player).duplicate()
		_check(not wound.is_empty(), "%s: the player winds up at it" % case)
		var hits_on_imp := 0
		var reached_when_due := false
		var stood := true
		for i in World.windup_ticks(player) + 2:
			if World.tick < int(wound.get("lands", -1)):
				stood = stood and imp.tile == Vector2i(3, 1)
			World.step()
			if World.tick == int(wound.get("lands", -1)):
				reached_when_due = World.in_reach(player, imp)
			for hit: Dictionary in _damage_log:
				if hit["source"] == player and hit["entity"] == imp and int(hit["tick"]) == World.tick:
					hits_on_imp += 1
		match case:
			"cautious":
				# 874: a wound-up axe follows a foe up to windup_slack past reach; one cell
				# back down this one-row room is 2.0 apart, under 1.8 + 0.5.
				_check(hits_on_imp == 1 and not reached_when_due, "a cautious one steps out, the blow follows (874) (%d blows)" % hits_on_imp)
			"shield":
				_check(hits_on_imp == 0 and World.winding(player).is_empty() and player.next_bash_tick == 0 and imp.next_bash_tick > 0,
					"a shield-bearer bashes it: the wind-up given up, no blow")
			"bold":
				_check(hits_on_imp == 1 and imp.tile == Vector2i(3, 1), "a bold one stands and takes it (%d blows)" % hits_on_imp)
			"sword":
				_check(hits_on_imp == 1 and stood and imp.next_bash_tick == 0,
					"a sword's lead (338 amended (2)) is no heavy blow: a cautious shield-bearer neither steps out nor bashes, and takes it (%d blows)" % hits_on_imp)
	Monster.idling = true


func _test_bane_and_grudge() -> void:
	print("\n== its kind's bane: dreaded whatever its temper, seen and heard farther; a grudge against its kind: sought first (decision 420) ==")
	Monster.idling = false
	var far := float(Items.growth()["bane_notice"])
	for bane in [false, true]:
		var e := _build(["###################", "#i...............P#", "###################"])  # 16 apart.
		var imp: Monster = e["i"][0]
		var player: GridEntity = e["P"][0]
		_bold(imp)
		player.slots[Items.RIGHT_HAND] = "dagger"
		var uid := World.slot_uid(player, Items.RIGHT_HAND)
		if bane:
			World.items.set_bane(uid, "imp")
		var d := World.distance(imp.tile, player.tile)
		for i in 3:
			World.step()
		if bane:
			_check(imp.target == player and d > imp.sight_range and d <= imp.sight_range * far,
				"its bane's bearer %d off (sight %d): seen" % [d, imp.sight_range])
			_check(imp._dreads_target(), "and dreaded, bold as it is")
		else:
			_check(imp.target == null, "a plain dagger's bearer %d off (sight %d): not seen" % [d, imp.sight_range])
		# Heard: a fight's noise 6 round the bearer, the imp 8 off.
		imp.senses.forget()
		World.lay_again(imp, player.tile - Vector2i(8, 0))
		var heard_before := imp.senses.heard.size()
		World.noise(player.tile, 6, &"fight", player)
		var heard := imp.senses.heard.size() > heard_before
		_check(heard == bane, "a noise of radius 6, 8 off: %s" % ("heard (its bane's bearer)" if bane else "not heard"))
	# A beast's bane too, and one not of its kind changes nothing.
	var e := _build(["#########", "#P..w...#", "#########"])
	var wolf: Animal = e["w"][0]
	var player: GridEntity = e["P"][0]
	player.slots[Items.RIGHT_HAND] = "dagger"
	World.items.set_bane(World.slot_uid(player, Items.RIGHT_HAND), "imp")
	wolf.target = player
	_check(not wolf._dreads_target(), "an imp-bane is nothing to a wolf")
	player.slots[Items.RIGHT_HAND] = "sword"
	World.items.set_bane(World.slot_uid(player, Items.RIGHT_HAND), "wolf")
	_check(wolf._dreads_target(), "a wolf-bane it dreads, beast as it is")
	# A grudge: the far bearer before the near one.
	e = _build(["############", "#P.i......P#", "############"])
	var imp: Monster = e["i"][0]
	var near: GridEntity = e["P"][0]
	var wronged: GridEntity = e["P"][1]
	_bold(imp)
	wronged.slots[Items.RIGHT_HAND] = "sword"
	World.items.give_character(World.slot_uid(wronged, Items.RIGHT_HAND), "named")  # Only a thing with character grows (items' 472).
	World.items.set_grudge(World.slot_uid(wronged, Items.RIGHT_HAND), "imp")
	World.step()
	_check(imp.target == wronged, "both seen, it goes for the one whose sword holds a grudge against imps (%s), not the nearer" % [imp.target])
	Monster.idling = true


func _test_boar_turns() -> void:
	print("\n== a boar running from a hunter, struck from afar, turns and charges ==")
	Monster.idling = false
	var e := _build(["####################", "#..................#", "#..P.....o.........#", "#..................#",
		"####################"], {"o": {"facing": Vector2i(-1, 0)}})
	var boar: Animal = e["o"][0]
	var player: GridEntity = e["P"][0]
	boar.sight_range = 8
	for i in 3:
		World.step()
	_check(boar.alert == Monster.Alert.FLEEING, "it sees the hunter and runs")
	for i in 5:
		World.step()
	World.damage(boar, 1, player, &"shot")
	World.step()
	_check(boar.alert == Monster.Alert.FIGHTING and boar.target == player and boar.charging(),
			"an arrow in it, it turns on the hunter (%s)" % Monster.Alert.keys()[boar.alert])
	Monster.idling = true


func _test_pick_up() -> void:
	print("\n== one of a kind that picks up takes up a dagger at its feet, idle or fighting bare-handed; others leave it ==")
	Monster.idling = true
	var e := _build(["##########", "#........#", "#...i....#", "#........#", "##########"])
	var imp: Monster = e["i"][0]
	World.put_on_ground(World.items.mint("dagger", "built", "test"), imp.tile + Vector2i(1, 0))
	for i in Monster.PICK_UP_EVERY + 2:
		World.step()
	_check(World.wielded(imp).is_empty(), "an imp of a kind that does not pick up leaves it")
	imp.picks_up = true
	for i in Monster.PICK_UP_EVERY + 2:
		World.step()
	_check(World.wielded(imp) == "dagger", "one that picks up takes it up (%s)" % World.wielded(imp))
	Monster.idling = false
	e = _build(["############", "#..........#", "#.P....i...#", "#..........#", "############"])
	imp = e["i"][0]
	_bold(imp)
	imp.picks_up = true
	World.put_on_ground(World.items.mint("dagger", "built", "test"), imp.tile + Vector2i(-1, 1))
	var armed_at := -1
	var first_blow := -1
	for i in 40:
		World.step()
		if armed_at < 0 and World.wielded(imp) == "dagger":
			armed_at = World.tick
		if first_blow < 0 and _damage_log.any(func(hit: Dictionary) -> bool: return hit["source"] == imp):
			first_blow = World.tick
	_check(armed_at >= 0 and (first_blow < 0 or armed_at < first_blow),
			"fighting bare-handed, it takes up the dagger beside it before it closes (tick %d, first blow %d)" % [armed_at, first_blow])
	Monster.idling = true


func _test_art_slots() -> void:
	print("
== a row's art names an ArtKit slot its view draws from ==")
	_check(Monster.art_of("boar") == "creature.boar" and Monster.art_of("imp") == "", "the boar's is creature.boar; an imp has none")
	var unknown: Array[String] = []
	for kind: String in Monster.kinds():
		var slot := Monster.art_of(kind)
		if not slot.is_empty() and not ArtKit.has(slot):
			unknown.append("%s: %s" % [kind, slot])
	_check(unknown.is_empty(), "every row's art is a slot ArtKit knows (%s)" % [unknown])


func _test_threatens() -> void:
	print("
== threatens(): whom a monster would fight, for companions' guide (decision 551) ==")
	Monster.idling = false
	Monster._read_factions = null
	var rows: Array[String] = ["#############", "#P.....i.k.x#", "#.g.........#", "#############"]
	Level.register("mt_threat", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 3, 2], "name": "altar"}]}})
	var e := _build(rows, {}, {}, "mt_threat")
	var player: GridEntity = e["P"][0]
	var imp: Monster = e["i"][0]
	var skeleton: Monster = e["k"][0]
	var guard: Monster = e["g"][0]
	var robber: Monster = e["x"][0]
	player.protected = false
	_check(imp.threatens(player) and skeleton.threatens(player) and robber.threatens(player), "a player, to any of them (a skeleton walking home too)")
	_check(not imp.threatens(skeleton) and skeleton.threatens(robber) and robber.threatens(skeleton) and not skeleton.threatens(guard),
		"a monster of its foes alone: the dead and robbers each other, never their own, and the imp neither")
	_check(guard.threatens(player), "a room keeper, one in its room")
	_move_to(player, Vector2i(5, 2))
	_check(not guard.threatens(player) and imp.threatens(player), "and not one outside it")
	player.protected = true
	_check(not imp.threatens(player), "nobody in their spawn grace")
	player.protected = false
	var pip := EntityFactory.build({"script": "res://sim/resident.gd", "shape": "capsule", "name": "Pip"}) as Resident
	pip.worker_id = "w-pip"
	_room.add_child(pip)
	World.spawn(pip, Vector2i(6, 2))
	World.step()
	_check(pip in World.townsfolk() and skeleton.threatens(pip) and robber.threatens(pip) and not imp.threatens(pip),
		"a resident, to a side that fights the town, not the imp")
	imp.raid = "mt_raid"
	_check(imp.threatens(pip), "and to a raider")
	imp.raid = ""
	skeleton.lay_down()
	_check(not skeleton.threatens(player) and not skeleton.threatens(robber), "lying in its grave, nobody")
	Level.unregister("mt_threat")

	rows = ["#############", "#.....u.....#", "#...........#", "#..........P#", "#############"]
	Level.register("mt_threat_lair", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 8, 3], "name": "lair"}]}})
	e = _build(rows, {}, {}, "mt_threat_lair")
	var draugr := e["u"][0] as Draugr
	var challenger := e["P"][0] as Player
	challenger.player_id = "p1"
	challenger.protected = false
	_move_to(challenger, Vector2i(4, 2))
	_check(not draugr.threatens(challenger), "the draugr seated: nobody unasked")
	draugr._provoked = challenger
	_check(draugr.threatens(challenger), "one that struck him, in his lair")
	draugr._provoked = null
	draugr.state = Draugr.State.PACT
	draugr.challenger_id = "p1"
	_check(draugr.threatens(challenger), "his pact's challenger in his lair")
	_move_to(challenger, Vector2i(10, 3))
	_check(not draugr.threatens(challenger), "but not out of it")
	_move_to(challenger, Vector2i(4, 2))
	draugr.state = Draugr.State.AT_REST
	_check(not draugr.threatens(challenger), "resting, nobody")
	draugr.state = Draugr.State.SEATED
	draugr.challenger_id = ""
	Level.unregister("mt_threat_lair")

	e = _build(["##############", "#P..w..r..d..#", "##############"])
	var wolf: Animal = e["w"][0]
	var hunter: GridEntity = e["P"][0]
	hunter.protected = false
	wolf._bold = false
	wolf.hurt_tick = -100000
	_check(not wolf.threatens(hunter) and wolf.threatens(e["d"][0]) and not e["r"][0].threatens(hunter) and not e["d"][0].threatens(hunter),
		"a wolf by day: its diet, not a hunter; prey nobody")
	wolf._bold = true
	_check(wolf.threatens(hunter), "a bold wolf, the hunter")
	Monster.idling = true


func _test_quieter() -> void:
	print("
== the barrow made quieter (decision 561; 631 amended): the dead rest at once where they were laid, a blocked one waits, nearer sight and calls, longer respawns ==")
	Monster.idling = true
	Monster._read_factions = null
	var rows: Array[String] = ["###############", "#k.k.k.k......#", "#.............#", "#.............#", "###############"]
	Level.register("mt_quiet", Level.image_from_rows(rows), null, {"graves": [[2, 2, 2], [6, 2, 2], [13, 1, 0], [13, 3, 0]],
		"respawn_s": {"skeleton": 600, "robber": 300}})
	var e := _build(rows, {}, {}, "mt_quiet")
	for i in 400:
		World.step()
	_check(e["k"].all(func(each: Monster) -> bool: return each.laid and each.tile == each.grave and each.grave == each.home),
		"all four rest at once on the cells they were laid on (631 amended: none walks to a listed grave)")
	_check(Monster.respawn_ticks("skeleton", 600) == 6000 and Monster.respawn_ticks("robber", 600) == 3000 and Monster.respawn_ticks("imp", 600) == 600,
		"the level's respawn_s by kind, in ticks; a kind it does not name waits as ever")
	Level.unregister("mt_quiet")
	Level.register("mt_quiet", Level.image_from_rows(rows), null, {"respawn_s": 30})
	_build(rows, {}, {}, "mt_quiet")
	_check(Monster.respawn_ticks("imp", 600) == 300, "one number, every kind")
	Level.unregister("mt_quiet")
	# 979: "respawn_clear", the ring no player may stand in for a kind to come back (the wilds' diggers 14).
	Level.register("mt_quiet", Level.image_from_rows(rows), null, {"respawn_clear": {"digger": 14, "imp": 2}})
	_build(rows, {}, {}, "mt_quiet")
	_check(Monster.respawn_clear("digger", 6) == 14 and Monster.respawn_clear("imp", 6) == 6 and Monster.respawn_clear("robber", 6) == 6,
		"respawn_clear by kind: the digger's 14; never under the ring as ever (an imp's 2 reads 6); a kind it does not name as ever")
	Level.unregister("mt_quiet")

	rows = ["###########", "#k.....P..#", "###########"]
	Level.register("mt_quiet", Level.image_from_rows(rows), null, {})
	e = _build(rows, {}, {}, "mt_quiet")
	var walker: Monster = e["k"][0]
	walker.home = Vector2i(9, 1)  # Its laid cell down the way: led off it.
	var player: GridEntity = e["P"][0]
	walker.sight_range = 7
	walker.senses.cone_cos = -1.0
	var met := -1
	var backed := false
	var fought := -1
	for i in 300:
		World.step()
		if met < 0 and World.distance(walker.tile, player.tile) == 1:
			met = World.tick
		backed = backed or (met >= 0 and World.distance(walker.tile, player.tile) > 1)
		if walker.target == player:
			fought = World.tick
			break
	_check(met >= 0 and backed and fought - met >= Monster.BLOCKED_WAIT_TICKS,
		"blocked, it steps back and waits %d ticks before it fights (met %d, fought %d, stepped back %s)" % [Monster.BLOCKED_WAIT_TICKS, met, fought, backed])
	Level.unregister("mt_quiet")

	e = _build(["###########", "#x.g.k.u.i#", "###########"])
	_check(e["x"][0].call_reach == 6 and e["i"][0].call_reach == Senses.NOISE_CALL, "a robber calls 6 cells, an imp as ever")
	_check(["robber", "skeleton_guard", "skeleton", "draugr"].all(func(kind: String) -> bool: return Monster.bodies()[kind].get("sight_range") == 5)
			and e["x"][0].leash == 14,
		"the barrow's kinds see 5 cells; a robber goes 14 from home (580; 10 in 561)")
	Monster.idling = true


## [param draugr]'s axe out of his hands onto [param cell], him disarmed
## there (as combat's stopped charge leaves it).
func _disarm(draugr: Draugr, cell: Vector2i) -> void:
	var slot := World._axe_slot(draugr)
	if slot < 0:
		return
	var uid: int = World._take_out(draugr, slot)
	var lay := World.put_on_ground(uid, cell)
	World._axes[draugr] = {"uid": uid, "cell": lay, "disarmed": true}


## The counts of [param waves], in order.
func _counts(waves: Array[Dictionary]) -> Array:
	return waves.map(func(w: Dictionary) -> int: return int(w["count"]))


func _test_draugr_waves() -> void:
	print("
== his waves of the dead, the fight's difficulty (603 amended, Jeff): his row's table, today's numbers by default ==")
	var row: Array = Monster.kinds()["draugr"]["waves"]
	_check(row.size() == 3 and float(row[0]["at"]) == 0.75, "his row's waves are read (%d)" % row.size())
	var normal := Draugr.plan_waves(row, "normal", 0, 1)
	var hard := Draugr.plan_waves(row, "hard", 0, 1)
	_check(_counts(normal) == [1, 0, 0] and _counts(hard) == [1, 1, 0] and _counts(Draugr.plan_waves(row, "easy", 0, 1)) == [0, 0, 0],
		"alone: normal's one at three quarters, hard's at three quarters and a half, easy's none (%s, %s)" % [_counts(normal), _counts(hard)])
	_check(_counts(Draugr.plan_waves(row, "normal", 1, 1)) == [1, 1, 0] and _counts(Draugr.plan_waves(row, "normal", 3, 1)) == [2, 1, 1]
		and _counts(Draugr.plan_waves(row, "hard", 3, 1)) == [2, 2, 1],
		"the charges' extra dead each to the wave with fewest, as the pool split them")
	_check(Draugr.plan_waves(row, "hard", 0, 1) == Draugr.plan_waves(Draugr.DEFAULT_WAVES, "hard", 0, 1), "the row's table is the default one")
	var party := [{"at": 0.5, "count": {"normal": 1}, "kinds": ["skeleton", "skeleton_guard"], "per_player": 1},
		{"at": 0.9, "count": {"normal": 0}, "per_player": 0.5}]
	var four := Draugr.plan_waves(party, "normal", 0, 4)
	_check(four[0]["at"] == 0.9 and _counts(four) == [2, 4] and four[1]["kinds"] == ["skeleton", "skeleton_guard"] and four[0]["kinds"] == ["skeleton"],
		"a party of four: per player past the first, earliest wave first, skeletons by default (%s)" % [_counts(four)])
	_check(_counts(Draugr.plan_waves(party, "normal", 0, 1)) == [0, 1], "alone, the same table: only its base")


func _test_room_leash() -> void:
	print("
== a room keeper's leash is its room: the draugr walks to one 17 off at his hall's far end (decision 645; Jeff: \"draugr no longer walks\") ==")
	Monster.idling = true
	var rows: Array[String] = ["######################", "#....................#", "#.u..................#", "#....................#", "######################"]
	Level.register("mt_long", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 20, 3], "name": "lair"}]}})
	var e := _build(rows, {}, {}, "mt_long")
	var draugr := e["u"][0] as Draugr
	draugr.sight_range = 20
	draugr.senses.cone_cos = -1.0
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as Player
	player.player_id = "p1"
	_room.add_child(player)
	World.spawn(player, Vector2i(19, 2))
	World.damage(draugr, 1, player)  # Struck unasked, from his hall's far end.
	var reached := -1
	var gave_up := false
	for i in 200:
		World.step()
		gave_up = gave_up or draugr._returning
		if World.are_adjacent(draugr.tile, player.tile):
			reached = i
			break
	_check(draugr.leash < 17 and reached > 0 and not gave_up,
		"his leash %d, the player 17 off in his room: he walks the whole way, never turning back (beside them at tick %d)" % [draugr.leash, reached])
	Level.unregister("mt_long")


func _test_two_zones_charge() -> void:
	print("
== with another zone awake far ahead, his throw and charge keep his steps on his lair's clock (604 amended, physics; Jeff: \"draugr no longer walks\") ==")
	if not World.has_method("try_axe_charge"):
		print("  (combat's moves not in: skipped)")
		return
	Monster.idling = true
	var rows: Array[String] = ["##############", "#............#", "#............#", "#.....u......#", "#............#", "#............#", "##############"]
	Level.register("mt_far", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 12, 5], "name": "lair"}]}})
	World.clear_zones()
	var lair := World.add_zone("mt_far")
	var other := World.add_zone("mt_other")
	World.enter(other)
	World.load_terrain(Terrain.parse(Terrain.expand(["#####", "#...#", "#####"])))
	var away := EntityFactory.build(SPECS["P"].merged({"name": "Away"})) as Player
	var away_room := Node2D.new()  # Not _room, which _build frees.
	add_child(away_room)
	away_room.add_child(away)
	World.spawn(away, Vector2i(1, 1))
	World.tick = 50000  # The box's overworld, awake since boot.
	World.enter(lair)
	var draugr := _build(rows, {}, {}, "mt_far")["u"][0] as Draugr
	draugr.max_stamina = 100
	draugr.pays_swings = true
	draugr.slots = Items.tidy(["", "", "", "", "", ""], Items.CARRIED)
	draugr.stamina = 100
	draugr.sight_range = 12
	draugr.senses.cone_cos = -1.0
	World.set_slots(draugr, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))
	var a := EntityFactory.build(SPECS["P"].merged({"name": "PlayerA"})) as Player
	a.player_id = "pa"
	_room.add_child(a)
	World.spawn(a, Vector2i(12, 3))
	var was_economy := World.economy
	World.economy = Economy.new({"purses": {"pa": 200}})
	draugr.accept_offer(a, draugr.offers_for("pa")[0], 20)
	draugr.target = a
	draugr.next_move_tick = World.tick + 1000  # He holds his ground till he has thrown.
	for i in 30:
		World.step()
		if World.boss_busy(draugr) and draugr._next_throw > World.tick:
			break
	draugr.next_move_tick = World.tick
	var charged := false
	var stepped := false
	var worst := 0
	var at := Vector2i.ZERO
	for i in 200:
		World.step()
		worst = maxi(worst, draugr.next_move_tick - World.tick)
		if str(World.axe_state(draugr)["where"]) == "ground" and World.boss_busy(draugr):
			charged = true
		if charged and not World.boss_busy(draugr) and str(World.axe_state(draugr)["where"]) == "hand":
			if at == Vector2i.ZERO:
				at = draugr.tile
				World._relocate(a, Vector2i(2, 3))  # The player off across his hall.
			elif draugr.tile != at:
				stepped = true
				break
	_check(other.awake and lair.awake and charged, "both zones awake, and he threw and charged for his axe")
	_check(worst <= 30, "his next step never past his lair's clock by more than a step's wait (worst %d ahead; the lair at %d, the other at %d)" % [worst, World.tick, other.tick])
	_check(stepped, "his axe back in hand, the player off across his hall: he walks after them (from %s to %s)" % [at, draugr.tile])
	World.economy = was_economy
	World.dead_rest.clear()
	World._axes.erase(draugr)
	World.clear_zones()
	away_room.free()
	Level.unregister("mt_far")


func _test_hall_waits() -> void:
	print("
== his Hall waits for the first one's companion coming along, up to 5 s; never for one told to wait (573 amended) ==")
	Monster.idling = true
	var rows: Array[String] = ["###############", "#.............#", "#.....u.......#", "#.............#", "#.............#", "###############"]
	Level.register("mt_hall", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 8, 4], "name": "lair"}]}})
	for case in ["coming", "flat", "waits"]:
		var e := _build(rows, {}, {}, "mt_hall")
		var draugr := e["u"][0] as Draugr
		var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as Player
		player.player_id = "p1"
		_room.add_child(player)
		World.spawn(player, Vector2i(7, 2))
		var pet := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow",
			"props": {"max_hp": 10}}) as Companion
		_room.add_child(pet)
		World.spawn(pet, Vector2i(12, 3))
		pet.keeper = player
		if case == "waits":
			pet.order = "wait"
		var doors: Array = []
		draugr.hall_door.connect(func(open: bool) -> void: doors.append(open))
		var shut_at := -1
		var in_at := -1
		var from := World.tick
		for i in 70:
			if case == "coming":
				_move_to(pet, Vector2i(maxi(12 - i / 3, 8), 3))  # A cell nearer every third tick.
				if in_at < 0 and pet.tile.x <= 8:
					in_at = World.tick - from
			else:
				_move_to(pet, Vector2i(12, 3))
			World.step()
			if shut_at < 0 and draugr.hall_shut:
				shut_at = World.tick - from
		match case:
			"coming":
				_check(in_at > 0 and shut_at >= in_at and shut_at <= in_at + 2 and doors == [false],
					"she comes along 4 off: it waits till she is in (in at %d, shut at %d)" % [in_at, shut_at])
			"flat":
				_check(shut_at >= Draugr.DOOR_WAIT_TICKS and shut_at <= Draugr.DOOR_WAIT_TICKS + 2,
					"she stands 4 off, no farther: it waits its 50 ticks, then shuts (%d)" % shut_at)
			"waits":
				_check(shut_at >= 0 and shut_at <= 2, "she was told to wait: it shuts at once (%d)" % shut_at)
	Level.unregister("mt_hall")


func _test_draugr_mind() -> void:
	print("
== the draugr's mind in his fight (603): crowded he spins, spent he backs off with his dead, one standing off takes the axe, then he charges for it ==")
	if not World.has_method("try_spin"):
		print("  (combat's moves not in: skipped)")
		return
	Monster.idling = true
	var rows: Array[String] = ["##############", "#............#", "#............#", "#.....u......#", "#............#", "#............#", "##############"]
	Level.register("mt_mind", Level.image_from_rows(rows), null, {"regenerate": {"anchors": [{"rect": [1, 1, 12, 5], "name": "lair"}]}})
	var e := _build(rows, {}, {}, "mt_mind")
	var draugr := e["u"][0] as Draugr
	draugr.max_stamina = 100
	draugr.stamina = 100
	draugr.pays_swings = true
	draugr.sight_range = 8
	draugr.senses.cone_cos = -1.0
	draugr.slots = Items.tidy(["", "", "", "", "", ""], Items.CARRIED)
	World.set_slots(draugr, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))
	var a := EntityFactory.build(SPECS["P"].merged({"name": "PlayerA"})) as Player
	a.player_id = "pa"
	_room.add_child(a)
	World.spawn(a, Vector2i(5, 3))
	var b := EntityFactory.build(SPECS["P"].merged({"name": "PlayerB"})) as Player
	b.player_id = "pb"
	_room.add_child(b)
	World.spawn(b, Vector2i(6, 2))
	var was_economy := World.economy
	World.economy = Economy.new({"purses": {"pa": 200, "pb": 0}})
	var risen: Array[GridEntity] = []
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var made := EntityFactory.build(spec)
		_room.add_child(made)
		World.spawn(made, spec["tile"])
		risen.append(made)
		return made
	draugr.accept_offer(a, draugr.offers_for("pa")[0], 50)
	draugr.target = a
	var spun := false
	for i in 10:
		World.step()
		if World.boss_busy(draugr) and draugr._next_spin > World.tick:
			spun = true
			break
	_check(spun, "two of them within his sweep: he winds up the spin")
	var backed := false
	for i in 40:
		World.step()
		if draugr.backing_off:
			backed = true
			break
	_check(backed and draugr.stamina <= Draugr.BACK_OFF_STAMINA + 5 and risen.size() == 1,
		"the sweep spends him: he backs off, and his dead (normal's one) rise to cover him (stamina %d, %d risen)" % [draugr.stamina, risen.size()])
	World.dead_rest.clear()

	# One standing off, nobody beside him, his breath back: the throw, then the charge.
	e = _build(rows, {}, {}, "mt_mind")
	draugr = e["u"][0] as Draugr
	draugr.max_stamina = 100
	draugr.stamina = 100
	draugr.pays_swings = true
	draugr.sight_range = 8
	draugr.senses.cone_cos = -1.0
	draugr.slots = Items.tidy(["", "", "", "", "", ""], Items.CARRIED)
	World.set_slots(draugr, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))
	a = EntityFactory.build(SPECS["P"].merged({"name": "PlayerA"})) as Player
	a.player_id = "pa"
	_room.add_child(a)
	_move_to(draugr, Vector2i(5, 3))
	World.spawn(a, Vector2i(12, 3))
	draugr.accept_offer(a, draugr.offers_for("pa")[0], 20)
	draugr.target = a
	draugr.next_move_tick = World.tick + 1000  # He holds his ground while it closes.
	World.step()
	_move_to(a, Vector2i(11, 3))
	var threw := false
	for i in Draugr.CLOSING_TICKS:
		World.step()
		threw = threw or World.boss_busy(draugr)
	_check(not threw, "one closing on him, 7 off to 6: no throw (the coordinator's ruling)")
	draugr.next_move_tick = World.tick
	for i in 10:
		World.step()
		if World.boss_busy(draugr) and draugr._next_throw > World.tick:
			threw = true
			break
	_check(threw and World.distance(draugr.tile, a.tile) >= Draugr.THROW_NEAR, "one standing %d off: he winds up the throw" % World.distance(draugr.tile, a.tile))
	var charged := false
	for i in 60:
		World.step()
		if str(World.axe_state(draugr)["where"]) == "ground" and World.boss_busy(draugr):
			charged = true
			break
	_check(charged, "the axe flown and lying: he charges for it")
	if World.has_method("recall_axe"):
		# Disarmed (combat's stopped charge), his axe lying 4 off: he walks back
		# for it, with a foe beside him only after FISTS_BEFORE_AXE blows.
		for i in 200:
			World.step()
			if not World.boss_busy(draugr) and str(World.axe_state(draugr)["where"]) == "hand":
				break
		_move_to(a, Vector2i(12, 1))
		_move_to(draugr, Vector2i(5, 3))
		_disarm(draugr, Vector2i(9, 3))
		draugr.target = a
		var walked := false
		for i in 120:
			World.step()
			if str(World.axe_state(draugr)["where"]) == "hand":
				walked = true
				break
		_check(walked and not World.is_disarmed(draugr) and World.distance(draugr.tile, Vector2i(9, 3)) <= 1,
			"disarmed, nobody beside him: he walks back to his axe and takes it up (%s)" % draugr.tile)
		_move_to(draugr, Vector2i(5, 3))
		_move_to(a, Vector2i(6, 3))
		_disarm(draugr, Vector2i(9, 3))
		draugr._fists = 0
		draugr._fist_seen = -1
		draugr.next_attack_tick = 0
		var stayed := true
		for i in 4:
			World.step()
			stayed = stayed and draugr.tile == Vector2i(5, 3)
		_check(stayed and World.is_disarmed(draugr), "a foe beside him: his fists first, he stays")
		a.hp = a.max_hp
		var went := false
		for i in 200:
			a.hp = a.max_hp
			World.step()
			if draugr.tile != Vector2i(5, 3):
				went = true
				break
		_check(went and draugr._fists >= Draugr.FISTS_BEFORE_AXE,
			"after %d blows of his fists he goes for it, the foe beside him or not (%d blows)" % [Draugr.FISTS_BEFORE_AXE, draugr._fists])
		_disarm(draugr, Vector2i(9, 3))
		draugr._end_pact()
		_check(str(World.axe_state(draugr)["where"]) == "hand" and not World.is_disarmed(draugr), "his fight over, his axe comes back to his hands")
	World.economy = was_economy
	World.spawn_spec = Callable()
	World.dead_rest.clear()
	Level.unregister("mt_mind")


func _test_barrow_layers() -> void:
	print("
== the barrow in layers (580): a hand-drawn lair's own anchors; his rest stills the dead of the zones his level names, asleep or not, and lifts on time ==")
	Monster.idling = true
	var rows: Array[String] = ["##############", "#............#", "#.....u......#", "#............#", "#...........k#", "##############"]
	Level.register("mt_handlair", Level.image_from_rows(rows), null, {"anchors": [{"rect": [1, 1, 9, 4], "name": "lair"}], "stills": ["mt_deep"]})
	var e := _build(rows, {}, {}, "mt_handlair")
	var draugr := e["u"][0] as Draugr
	var skeleton: Monster = e["k"][0]
	_check(Monster.room_of(Vector2i(3, 2)) == Rect2i(1, 1, 9, 4) and Monster.room_of(Vector2i(12, 4)) == Rect2i(),
		"a level drawn by hand: its top-level anchors are its rooms (%s)" % Monster.room_of(Vector2i(3, 2)))
	_check(draugr._in_lair_cell(Vector2i(9, 4)) and not draugr._in_lair_cell(Vector2i(12, 4)), "his lair is that anchor, not a leash circle")
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1"})) as Player
	player.player_id = "p1"
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 2))
	var was_economy := World.economy
	World.economy = Economy.new({"purses": {"p1": 100}})
	var risen: Array[GridEntity] = []
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var made := EntityFactory.build(spec)
		_room.add_child(made)
		World.spawn(made, spec["tile"])
		risen.append(made)
		return made
	draugr.accept_offer(player, draugr.offers_for("p1")[0], 100)
	World.damage(draugr, roundi(draugr.max_hp * 0.8), player)  # Past every wave but the last: all hard's dead up.
	var near_seen := true
	for r in risen:
		near_seen = near_seen and World.distance(draugr.tile, r.tile) <= Draugr.RETINUE_REACH and World.has_line_of_sight(draugr.tile, r.tile)
	_check(risen.size() == 2 and near_seen, "hard: two rise within %d of him, in his sight" % Draugr.RETINUE_REACH)
	World.damage(draugr, 9999, player)
	var until := draugr.rests_until
	var side := Monster._factions().of_kind("draugr")
	_check(World.dead_rest.get("mt_handlair", {}).get("until") == until and World.dead_rest.get("mt_deep", {}).get("until") == until
		and World.dead_rest["mt_deep"]["side"] == side, "laid to rest: his rest is laid over his zone and the deep (%s)" % [World.dead_rest])
	World.step()
	_check(skeleton.laid and skeleton.stilled, "his own zone's dead lie still")
	var rest_kept := World.dead_rest.duplicate(true)

	# The deep, another level: its dead lie as they think, his zone asleep or gone.
	Level.register("mt_deep", Level.image_from_rows(["#######", "#.k.x.#", "#######"]), null, {})
	e = _build(["#######", "#.k.x.#", "#######"], {}, {}, "mt_deep")
	World.dead_rest = rest_kept
	var deep: Monster = e["k"][0]
	var robber: Monster = e["x"][0]
	World.steps = until - 10
	World.step()
	_check(deep.laid and deep.stilled and deep.spawn_spec["props"].get("stilled") == true and not robber.laid,
		"in the deep his side's dead lie still, kept in its props; a robber does not")
	World.steps = until
	World.step()
	_check(not deep.laid and not deep.stilled, "his rest run out, the deep's dead rise without him")
	World.dead_rest.clear()
	World.economy = was_economy
	World.spawn_spec = Callable()
	Level.unregister("mt_handlair")
	Level.unregister("mt_deep")

	# The lair's oldest dead: its level's word on them (barrow_lair's "dead").
	var dark_rows: Array[String] = ["#######", "#.k.x.#", "#######"]
	Level.register("mt_dark", Level.image_from_rows(dark_rows), null, {"dead": {"temper": "bold", "sees_in_dark": true, "graves": false}})
	e = _build(dark_rows, {}, {}, "mt_dark")
	var old: Monster = e["k"][0]
	var thief: Monster = e["x"][0]
	_check(old.temper == Monster.Temper.BOLD and old.idle == Monster.Idle.WANDER and old.senses.dark_sight,
		"on a level with a word on its dead: bold, wandering, no grave, seeing in the dark")
	_check(not thief.senses.dark_sight, "a robber there as ever")
	Level.unregister("mt_dark")
	e = _build(dark_rows, {}, {}, "mt_plain")
	_check(e["k"][0].idle == Monster.Idle.HOMEWARD and not e["k"][0].senses.dark_sight, "elsewhere the dead walk home to their graves, and need light")


## Decision 761, enemy-ai's side, in a room whose herds say "balance": a
## wolf smells meat lying and eats it (Balance.eat); a fed one lets the fold
## be at night, a hungry one (Herds.fed) is bold and takes one sheep a night
## (Balance.take_sheep); a town's wolf goes to the store and takes one
## thing (night_take), never goes at people, and killed is one fewer to come.
func _test_balance_wolves() -> void:
	print("\n== keeping the balance (761, enemy-ai's side): meat, the fold, the town's night ==")
	Monster.idling = true
	var rows: Array[String] = ["######################", "#....................#", "#.w..................#",
		"#....................#", "#....................#", "#....................#", "######################"]
	var e := _build(rows)
	var wolf: Animal = e["w"][0]
	_outdoors("clear")
	DayNight.set_hour(12.0)
	var area := World.zone.name
	var open := {}
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != "#":
				open[Vector2i(x, y)] = true
	var stock := Stockpile.new({}, World.steps_now)
	var herds := Herds.new({}, {area: {"floor": open, "outdoor": true, "herds": {"balance": true}}}, {}, World.steps_now)
	herds.camps = func() -> Array: return []
	var balance := Balance.new({}, herds, stock, {}, World.steps_now)
	herds.balance = balance
	balance.id_of = func(_uid: int) -> String: return "meat"
	var removed: Array[int] = []
	balance.remove = func(_area: String, _cell: Vector2i, uid: int, _why: String) -> bool:
		removed.append(uid)
		return true
	var fold_at := Vector2i(18, 4)
	balance.folds = func() -> Array: return [{"id": "t/fold", "area": area, "cell": fold_at, "town": "t/town", "farmer": "Asa"}]
	World.herds = herds
	World.balance = balance
	# Meat lying 10 cells off, by day: it goes and eats.
	balance.cell_changed(area, Vector2i(12, 2), PackedInt32Array([901]), {901: "Asa"})
	var ate := false
	for i in 300:
		World.step()
		if 901 in removed:
			ate = true
			break
	_check(ate and balance.lying(area) == 0 and World.distance(wolf.tile, Vector2i(12, 2)) <= 1,
			"it smells the meat 10 off and eats it where it lies (at %s)" % wolf.tile)
	# The fold, at night: fed, it lets it be; hungry, one sheep, once a night.
	var pack := herds._add_group(area, "wolf", wolf.tile, 1.0)
	wolf.spawn_spec["group"] = str(pack["id"])
	stock.deposit("t/fold", "sheep", 5, "Asa", "a test flock")
	DayNight.set_hour(0.0)
	for i in 200:
		World.step()
	_check(stock.count("t/fold", "sheep") == 5 and not wolf._hungry, "fed, at night it lets the fold be")
	# Herds' first tick turns its day (new budgets, the pack fed again), and World ticks herds every
	# WORLD_TICK_STEPS: on whatever step the rows before left it, it fell in the 400 below. Turned now.
	herds.tick()
	herds._pack_fed["%s/wolf" % area] = 0.2
	var took := false
	for i in 400:
		World.step()
		if stock.count("t/fold", "sheep") < 5:
			took = true
			break
	_check(took and wolf._hungry and wolf._bold, "hungry it is bold, and takes a sheep from the fold at night")
	for i in 300:
		World.step()
	_check(stock.count("t/fold", "sheep") == 4, "one a night: %d left" % stock.count("t/fold", "sheep"))
	# A town's wolf of a night.
	e = _build(["######################", "#....................#", "#.w..................#",
		"#....................#", "#.......P............#", "#....................#", "######################"])
	World.herds = herds
	World.balance = balance
	var town_wolf: Animal = e["w"][0]
	var player: GridEntity = e["P"][0]
	town_wolf.town_wolf = "t/town"
	town_wolf.town_store = [18, 2]
	_outdoors("clear")
	DayNight.set_hour(0.0)
	balance._threats["t/town"] = {"kind": "wolves", "left": 2, "nights": 3}
	stock.deposit("t/town", "meat", 3, "Asa", "a test store")
	var taken := false
	var went_at := false
	for i in 400:
		World.step()
		went_at = went_at or town_wolf.target == player or town_wolf.threatens(player)
		if stock.count("t/town", "meat") < 3:
			taken = true
			break
	_check(taken and stock.count("t/town", "meat") == 2 and not went_at,
			"a town's wolf goes to the store and takes one thing, past a player it lets be")
	town_wolf.remains()
	_check(balance.wolves_at("t/town") == 1, "killed, it is one fewer to come")
	herds.balance = null
	World.herds = null
	World.balance = null
	DayNight.reset()
	_indoors()


## Decision 764: a deer bolts in a burst, then trots; wounded it bleeds
## (never to death) and rests after each burst; low, it goes down and can
## be finished, and gets up in time; a slow stalk from behind goes unheard
## to its side, where it startles a moment before it bolts; a hurried
## approach is heard.
func _test_deer_hunted() -> void:
	print("\n== hunting a deer (764): burst then trot, wounded it tires and goes down, a stalk ==")
	Monster.idling = false
	var rows: Array[String] = ["##############################################"]
	for y in 5:
		rows.append("#............................................#")
	rows.append("##############################################")
	var setup := func(hp: int, doe_at: Vector2i, hunter_at: Vector2i) -> Array:
		_build(rows)
		var doe := EntityFactory.build(SPECS["d"].merged({"name": "Doe", "props": Level.MONSTER_TYPES["deer"]})) as Animal
		_room.add_child(doe)
		World.spawn(doe, doe_at)
		var hunter := EntityFactory.build(SPECS["P"].merged({"name": "Hunter"})) as GridEntity
		_room.add_child(hunter)
		World.spawn(hunter, hunter_at)
		_outdoors("clear")
		World.fields.weather["wind"] = 0.0  # No scent: sight and hearing only.
		DayNight.set_hour(12.0)
		World.face(doe, Vector2i(1, 0))  # Looking away from the hunter (west of her).
		doe.hp = hp
		World.step()
		return [doe, hunter]
	# The burst, then the trot.
	var pair: Array = setup.call(14, Vector2i(10, 3), Vector2i(4, 3))
	var doe: Animal = pair[0]
	var pace := doe._pace
	doe._flee(Vector2i(4, 3))
	World.step()
	_check(is_equal_approx(doe.move_ticks, pace * Animal.BURST_PACE), "she bolts in a burst (%.2f a cell)" % doe.move_ticks)
	for i in Animal.BURST_TICKS + 1:
		World.step()
	_check(doe.alert == Monster.Alert.FLEEING and is_equal_approx(doe.move_ticks, pace), "then trots at her pace (%.2f)" % doe.move_ticks)
	# Wounded: after her burst, a slower trot.
	pair = setup.call(6, Vector2i(10, 3), Vector2i(4, 3))
	doe = pair[0]
	doe._flee(Vector2i(4, 3))
	for i in Animal.BURST_TICKS + 2:
		World.step()
	_check(doe.alert == Monster.Alert.FLEEING and is_equal_approx(doe.move_ticks, pace * Animal.WOUNDED_TROT),
			"wounded, after her burst she trots slower (%.2f a cell)" % doe.move_ticks)
	var trail := World.blood_cells(World.fields.level)
	var fresh := trail.size() >= 3 and trail[2] > 200 and trail[2] <= int(ceil(World.BLOOD_DAYS * DayNight.day_steps / World.TICK_RATE))
	_check(trail.size() / 3 >= 5 and fresh, "and leaves a trail of blood behind her (%d cells, %d s left on one)" % [trail.size() / 3, trail[2] if trail.size() >= 3 else -1])
	World.blood.clear()
	# Bleeding, never to death.
	pair = setup.call(6, Vector2i(30, 3), Vector2i(2, 1))
	doe = pair[0]
	for i in Animal.BLEED_TICKS + 2:
		World.step()
	var bled := doe.hp
	doe.hp = 1
	for i in Animal.BLEED_TICKS * 2 + 2:
		World.step()
	_check(bled == 5 and doe.hp == 1 and doe.spawned, "wounded, she bleeds (6 to %d), never to death (%d)" % [bled, doe.hp])
	# Low: down after her burst, finishable; up in time.
	pair = setup.call(3, Vector2i(10, 3), Vector2i(4, 3))
	doe = pair[0]
	doe._flee(Vector2i(4, 3))
	for i in Animal.BURST_TICKS + 3:
		World.step()
	var down_at := doe.tile
	var hunter: GridEntity = pair[1]
	for i in 60:
		World.step()
	_check(World.tick < doe._down_until and doe.tile == down_at and doe.pose == Monster.Pose.DOWN,
			"low, she goes down after her burst and stays down")
	for i in Animal.DOWN_TICKS:
		World.step()
	_check(doe._down_until < 0 and doe.pose != Monster.Pose.DOWN, "left be, she gets up in time")
	# A slow stalk from behind: unheard to her side, a start, then she bolts.
	pair = setup.call(14, Vector2i(20, 3), Vector2i(14, 3))
	doe = pair[0]
	hunter = pair[1]
	var heeded := false
	while hunter.tile.x < 19:
		for i in Animal.STALK_STEP_TICKS + 2:
			World.step()
			heeded = heeded or doe.alert != Monster.Alert.IDLE
		World.try_move(hunter, Vector2i(1, 0))
	World.step()
	World.step()
	var startled := doe.alert == Monster.Alert.SUSPICIOUS and doe.tile == Vector2i(20, 3)
	for i in Animal.STARTLE_TICKS + 3:
		World.step()
	_check(not heeded and startled and doe.alert == Monster.Alert.FLEEING,
			"stalked slowly from behind she hears nothing; at her side she starts, then bolts (%s)" % Monster.Alert.keys()[doe.alert])
	# Hurried: heard.
	pair = setup.call(14, Vector2i(20, 3), Vector2i(14, 3))
	doe = pair[0]
	hunter = pair[1]
	heeded = false
	while hunter.tile.x < 19 and not heeded:
		for i in 3:
			World.step()
			heeded = heeded or doe.alert != Monster.Alert.IDLE
		World.try_move(hunter, Vector2i(1, 0))
	_check(heeded and hunter.tile.x < 19, "walked up on, she hears it first (at %d)" % hunter.tile.x)
	# Struck: a long burst (a wounding shot costs a chase).
	pair = setup.call(14, Vector2i(10, 3), Vector2i(4, 3))
	doe = pair[0]
	hunter = pair[1]
	World.damage(doe, 6, hunter)
	for i in Animal.BURST_TICKS + 5:
		World.step()
	_check(doe.alert == Monster.Alert.FLEEING and World.tick < doe._burst_until and is_equal_approx(doe.move_ticks, pace * Animal.BURST_PACE),
			"struck, she bolts in a long burst (still at %.2f a cell after %d ticks)" % [doe.move_ticks, Animal.BURST_TICKS + 5])
	# A kill seen: the herd wary, every step heeded, home moved off.
	pair = setup.call(14, Vector2i(20, 3), Vector2i(2, 3))
	doe = pair[0]
	var sister := EntityFactory.build(SPECS["d"].merged({"name": "Sister", "props": Level.MONSTER_TYPES["deer"]})) as Animal
	_room.add_child(sister)
	World.spawn(sister, Vector2i(24, 3))
	World.step()
	var sight := sister.sight_range
	var home_was := sister.home
	doe.remains()
	World.step()
	_check(sister._wary_until > World.tick and sister.sight_range == sight + Animal.WARY_SIGHT and sister.alert == Monster.Alert.FLEEING
			and (home_was == Monster.NO_TILE or World.distance(sister.home, Vector2i(20, 3)) > World.distance(home_was, Vector2i(20, 3))),
			"her herd saw the kill: wary, sees %d farther, runs, and moves its home off" % Animal.WARY_SIGHT)
	for i in Animal.WARY_TICKS:
		World.step()
	_check(not sister.wary(), "in time, calm again")
	# One struck crying out: her herd 35 off is wary too.
	pair = setup.call(14, Vector2i(5, 3), Vector2i(1, 1))
	doe = pair[0]
	hunter = pair[1]
	var far_sister := EntityFactory.build(SPECS["d"].merged({"name": "FarSister", "props": Level.MONSTER_TYPES["deer"]})) as Animal
	_room.add_child(far_sister)
	World.spawn(far_sister, Vector2i(40, 3))
	World.step()
	World.damage(doe, 2, hunter)
	World.step()
	_check(far_sister.wary() and Animal.WARY_REACH == 40, "a deer struck cries out: her herd %d cells off is wary" % World.distance(doe.tile, far_sister.tile))
	# A blow on her unawares, from her side: felled, to be finished; from
	# afar, or on a boar, not.
	pair = setup.call(14, Vector2i(20, 3), Vector2i(19, 3))
	doe = pair[0]
	hunter = pair[1]
	World.damage(doe, 2, hunter)
	for i in 30:
		World.step()
	_check(World.tick < doe._down_until and doe.tile == Vector2i(20, 3) and doe.hp == 12,
			"struck unawares from her side, she is felled where she stood, to be finished")
	var boar := EntityFactory.build(SPECS["o"].merged({"name": "Boar", "props": Level.MONSTER_TYPES["boar"]})) as Animal
	_room.add_child(boar)
	World.spawn(boar, Vector2i(30, 3))
	World.step()
	var boar_hunter := EntityFactory.build(SPECS["P"].merged({"name": "Hunter2"})) as GridEntity
	_room.add_child(boar_hunter)
	World.spawn(boar_hunter, Vector2i(31, 3))
	World.damage(boar, 2, boar_hunter)
	World.step()
	_check(boar._down_until < 0 and not bool(Monster.kinds()["boar"]["felled_by_surprise"]), "a boar so struck is not felled: it turns on them")
	# Chased and struck low, she goes down then, not after another burst.
	pair = setup.call(5, Vector2i(20, 3), Vector2i(17, 3))
	doe = pair[0]
	hunter = pair[1]
	doe._flee(hunter.tile)
	World.step()
	World.damage(doe, 2, hunter)
	World.step()
	_check(World.tick < doe._down_until and doe.hp == 3, "fleeing and struck low (3 of 14), she goes down at once")
	# Her companion stalks with a stalking player.
	pair = setup.call(14, Vector2i(20, 3), Vector2i(14, 3))
	doe = pair[0]
	hunter = pair[1]
	var rhea := Companion.new()
	rhea.keeper = hunter
	rhea.tile = Vector2i(13, 3)
	rhea.step_gap = 3  # Walking at her own pace...
	hunter.step_gap = Animal.STALK_STEP_TICKS + 4  # ...behind a creeping keeper.
	var judged := doe._walker_of(rhea)
	hunter.step_gap = 3
	_check(judged == hunter and doe._walker_of(rhea).step_gap <= Animal.STALK_STEP_TICKS,
			"a companion's step is judged by her keeper's pace: she stalks with him")
	rhea.free()
	# Cornered: along the wall, not standing (playtest's doe stood 4 minutes).
	pair = setup.call(14, Vector2i(1, 1), Vector2i(2, 2))
	doe = pair[0]
	hunter = pair[1]
	var far := World.distance(doe.tile, hunter.tile)
	for i in 40:
		World.step()
		far = maxi(far, World.distance(doe.tile, hunter.tile))
	_check(far >= 4, "in a corner, the hunter at her side, she slips along the wall and away (%d off at most)" % far)
	DayNight.reset()
	_indoors()
	Monster.idling = true


func _test_wolf_pack_bold() -> void:
	print("
== wolves by day: a pack of 3 lets a hunter be, of 4 it is bold (397 amended) ==")
	Monster.idling = false
	var e := _build(["##############", "#..w.w.w.....#", "#.P..........#", "##############"])
	_outdoors("clear")
	DayNight.set_hour(12.0)
	for i in Animal.PREY_LOOK_TICKS + 2:
		World.step()
	_check(e["w"].all(func(wolf: Animal) -> bool: return not wolf._bold and not wolf.threatens(e["P"][0])), "three by day: none bold")
	e = _build(["##############", "#..w.w.w.w...#", "#.P..........#", "##############"])
	_outdoors("clear")
	DayNight.set_hour(12.0)
	for i in Animal.PREY_LOOK_TICKS + 2:
		World.step()
	_check(e["w"].all(func(wolf: Animal) -> bool: return wolf._bold), "four by day: bold")
	_check(Monster.kinds()["wolf"]["leash"] == 15 and Animal.NIGHT_SIGHT == 1, "it chases 15 from its den, and sees 1 farther at night")
	DayNight.reset()
	_indoors()
	Monster.idling = true


## Striking distance, enemy-ai's side (699 amended; combat's spec): on a
## free body a monster takes the strike cell nearest its reach (0.85 of its
## weapon's span), never one chest to chest (under 0.5 + FOE_GAP of the
## body's centre), unless that is all there is.
func _test_strike_reach() -> void:
	print("%s== on a free body a monster strikes from near its reach, not chest to chest; a longer weapon farther; a close cell only when it is all ==" % char(10))
	Monster.idling = false
	var open: Array[String] = ["############"]
	for y in 5:
		open.append("#..........#")
	open.append("############")
	var bare := _strike_from(open, Vector2i(3, 2), Vector2(3.4, 2.0), Vector2i(9, 2), "")
	_check(bare["struck"] and bare["gap"] >= 0.5 + World.FOE_GAP - 0.01,
		"bare-handed (span %.1f), on a free player at the back of its cell: strikes from %s, %.2f off its centre" % [World.span_of({}), bare["from"], bare["gap"]])
	var axe := _strike_from(open, Vector2i(3, 2), Vector2(3.4, 2.0), Vector2i(9, 2), "battle_axe")
	_check(axe["struck"] and axe["wields"] == "battle_axe" and bare["wields"] == "" and axe["gap"] > bare["gap"],
		"with a battle axe (span 1.8) it strikes from farther: %s, %.2f off" % [axe["from"], axe["gap"]])
	var pocket: Array[String] = ["#######", "#######", "#.....#", "#######", "#######"]
	var close := _strike_from(pocket, Vector2i(1, 2), Vector2(1.4, 2.0), Vector2i(5, 2), "")
	_check(close["struck"] and close["from"] == Vector2i(2, 2),
		"in a dead end with only a close cell open, it takes that cell and strikes (%s, %.2f off)" % [close["from"], close["gap"]])
	Monster.idling = true


## A bold robber (armed with [param weapon] alone, or bare-handed) from [param from] on a
## free player held at [param free_pos] in [param cell]: whether it struck,
## from where, and how far that cell is from the player's centre.
func _strike_from(rows: Array[String], cell: Vector2i, free_pos: Vector2, from: Vector2i, weapon: String) -> Dictionary:
	_build(rows)
	var player := EntityFactory.build(SPECS["P"].merged({"name": "HeldFree"})) as Player
	_room.add_child(player)
	World.spawn(player, cell)
	player.free_pos = free_pos
	var reacher := EntityFactory.build(SPECS["x"].merged({"name": "Reacher", "temperament": "bold", "props": Monster.bodies()["robber"]})) as Monster
	_room.add_child(reacher)
	World.spawn(reacher, from)
	reacher._bundle_rolled = true  # Armed as the test says, not from its kind's bundle.
	var hands := Items.tidy([], Items.CARRIED)
	hands[Items.RIGHT_HAND] = weapon
	reacher.slots = Items.tidy([], Items.CARRIED)
	World.set_slots(reacher, hands)
	reacher.sight_range = 12
	reacher.senses.cone_cos = -1.0
	var out := {"struck": false, "from": World.NO_CELL, "gap": 0.0, "wields": World.wielded(reacher)}
	for i in 120:
		var hp := player.hp
		player.free_pos = free_pos
		World.step()
		if player.hp < hp:
			out = {"struck": true, "from": reacher.tile, "gap": Vector2(reacher.tile).distance_to(free_pos), "wields": World.wielded(reacher)}
			break
	World.despawn(reacher)
	World.despawn(player)
	return out


## The old grey (780 amended (15)): he hangs back while his pack lives and
## comes in at an opening; his howl sends his pack in at once, and a blow
## breaks it off; his told lunge bites and he pants after; never into a
## downing; his pack fights his target.
func _test_old_wolf() -> void:
	print("\n== the old grey: hangs back behind his pack, the howl and its rush (broken by a blow), the told lunge and the pant, never into a downing ==")
	Monster.idling = false
	DayNight.set_hour(12.0)
	var row: Dictionary = Monster.kinds()["old_wolf"]
	_check(Monster.is_apex("old_wolf") and str(row["escort"]["kind"]) == "wolf" and int(row["escort"]["count"][0]) == 2 and int(row["lair"]["fall_back_escort"]) == 1
			and (row["drops"] as Array).map(func(d: Dictionary) -> String: return str(d["item"])) == ["grey_pelt", "grey_fang"]
			and not (row["moves"] as Dictionary).has("lunge"),
		"an apex, two wolves his escort, beaten back at one left; his pelt and fang; his spring is his own, not combat's told lunge")
	var rows: Array[String] = ["#".repeat(30)]
	for y in 7:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	for put: Array in [[4, 4, "w"], [5, 3, "w"], [5, 5, "w"], [7, 4, "G"], [15, 4, "P"]]:
		rows[put[1]] = rows[put[1]].substr(0, put[0]) + str(put[2]) + rows[put[1]].substr(put[0] + 1)
	var e := _build(rows)
	var grey: OldWolf = e["G"][0]
	var player: GridEntity = e["P"][0]
	var pack: Array = e["w"]
	_check(int(grey.spring["windup"]) == int(row["moves"]["spring"]["windup"]) and int(grey.howl["every"]) == int(row["moves"]["howl"]["every"]),
		"his moves' numbers are his row's (tuning is data)")
	grey.sight_range = 12
	for wolf: Animal in pack:
		wolf.sight_range = 12
		wolf.escort_lead = grey
	World.face(player, Vector2i(-1, 0))  # Facing him: no opening.
	grey._next_howl = World.tick + 100000
	grey._next_spring = World.tick + 100000
	var nearest := 99
	var struck := false
	var pack_fights := false
	for i in 120:
		World.step()
		World.face(player, Senses.way_toward(player.tile, grey.tile))
		if grey.target == player:
			nearest = mini(nearest, World.distance(grey.tile, player.tile))
		struck = struck or _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == grey)
		pack_fights = pack_fights or pack.all(func(wolf: Animal) -> bool: return wolf.target == player)
	_check(grey.target == player and nearest >= int(OldWolf.HANG[0]) - 1 and not struck,
		"while his pack lives he keeps off at the fight's edge (nearest %d) and strikes nobody" % nearest)
	_check(pack_fights, "his pack fights his target")
	World.face(player, Senses.way_toward(grey.tile, player.tile))
	_check(grey._opening(), "his target turned away: his opening")
	World.face(player, Senses.way_toward(player.tile, grey.tile))
	_check(not grey._opening(), "facing him: none")
	# The howl: his pack sent in at once; a blow while he howls breaks it off.
	var cries: Array[StringName] = []
	grey.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	grey._begin_howl()
	_check(cries.has(&"howl") and str(grey._move.get("move", "")) == "howl", "his howl, told (a cry, his head up)")
	for i in int(grey.howl["windup"]) + 1:
		World.step()
	var rushed := pack.filter(func(wolf: Animal) -> bool: return wolf.spawned and wolf._burst_until > World.tick)
	_check(grey._move.is_empty() and rushed.size() >= 2, "at its end his pack about his target darts in at once (%d)" % rushed.size())
	grey._begin_howl()
	grey.note_struck(player)
	_check(grey._move.is_empty(), "struck while he howls, he breaks it off")
	# No lunge into a downing.
	var near_wolf: Animal = pack[0]
	player.hp = player.max_hp / 2 - 1
	World.lay_again(near_wolf, _free_beside(player.tile))
	_check(not grey._may_lunge(grey.pack()), "his target under half hp with his pack beside them: no lunge")
	player.hp = player.max_hp
	_check(grey._may_lunge(grey.pack()), "whole: he may")
	# Alone, the told lunge: a line, the bite, then the pant.
	for wolf: Animal in pack:
		if wolf.spawned:
			World.despawn(wolf)
	World.lay_again(grey, player.tile + Vector2i(-3, 0))
	World.face(grey, Vector2i(1, 0))
	grey._move = {}
	grey._next_spring = World.tick
	grey.target = player
	_damage_log.clear()
	var told := false
	var bitten := -1
	for i in 40:
		World.step()
		told = told or str(grey._move.get("move", "")) == "lunge"
		if _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == grey and d["entity"] == player):
			bitten = World.tick
			break
	_check(told and bitten >= 0, "alone, his lunge told on a line, then the bite (%s, %d)" % [told, bitten])
	var at := grey.tile
	var stood := 0
	for i in int(grey.pant["ticks"]) - 2:
		World.step()
		if grey.tile == at and str(grey._move.get("move", "")) == "pant":
			stood += 1
	_check(stood >= int(grey.pant["ticks"]) - 3 and not _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == grey and int(d["tick"]) > bitten),
		"after it he pants, standing, striking nobody: the opening (%d ticks)" % stood)
	DayNight.reset()
	Monster.idling = true


## A told line drawn to where a blow strikes (810 amended): the great
## bear's charge and the old grey's spring at a body off its cell's middle
## (its free centre in the next cell) are told through that cell, not held
## back (the boar king's hold run found the line to the tile missing it).
## A told charge's line stays down until the rush it warns of has stopped
## (810 amended (2); the coordinator's rule, from playtest's king hold run):
## it ended as the rush began, so a rush's far cells were struck unmarked.
func _test_tell_through_rush() -> void:
	print("%s== a told rush's line stays down until the rush stops: the great bear's charge, the old grey's spring (810 amended (2)) ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for kind: String in ["B", "G"]:
		var rows: Array[String] = ["#".repeat(20)]
		for y in 9:
			rows.append("#" + ".".repeat(18) + "#")
		rows.append("#".repeat(20))
		var at := Vector2i(9, 5) if kind == "B" else Vector2i(8, 5)
		rows[5] = rows[5].substr(0, 5) + kind + rows[5].substr(6)
		rows[at.y] = rows[at.y].substr(0, at.x) + "P" + rows[at.y].substr(at.x + 1)
		var e := _build(rows)
		var beast: Monster = e[kind][0]
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 100
		player.hp = 100
		beast.sight_range = 12
		beast.target = player
		if kind == "B":
			beast.set("_roared_fight", true)
			beast.set("_next_charge", 0)
		else:
			beast.set("_next_howl", World.tick + 100000)
			beast.set("_next_spring", 0)
		beast.call("_special_tick")
		var id := int((beast.get("_move") as Dictionary).get("telegraph", 0))
		var rush_ticks := 0
		var live := 0
		var over := false
		for i in 60:
			World.step()
			if World.rushing(beast):
				rush_ticks += 1
				live += 1 if World.telegraphs().has(id) else 0
			elif rush_ticks > 0:
				over = true
				break
		_check(id != 0 and rush_ticks > 0 and live == rush_ticks and over and not World.telegraphs().has(id),
			"the %s's told line live at every tick of its rush (%d of %d), ended once it stopped" % ["great bear" if kind == "B" else "old grey", live, rush_ticks])
	DayNight.reset()
	Monster.idling = true


func _test_aim_struck_cell() -> void:
	print("%s== the great bear's charge and the old grey's spring at a body off its cell's middle: told through where it is struck (810 amended) ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for kind: String in ["B", "G"]:
		var rows: Array[String] = ["#".repeat(20)]
		for y in 9:
			rows.append("#" + ".".repeat(18) + "#")
		rows.append("#".repeat(20))
		var at := Vector2i(9, 5) if kind == "B" else Vector2i(8, 5)
		rows[5] = rows[5].substr(0, 5) + kind + rows[5].substr(6)
		rows[at.y] = rows[at.y].substr(0, at.x) + "P" + rows[at.y].substr(at.x + 1)
		var e := _build(rows)
		var beast: Monster = e[kind][0]
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 100
		player.hp = 100
		beast.sight_range = 12
		beast.target = player
		player.free_pos = Vector2(at) + Vector2(0.0, 0.6)
		var struck := World.struck_cell(player)
		var move := "charge" if kind == "B" else "lunge"
		if kind == "B":
			beast.set("_roared_fight", true)
			beast.set("_next_charge", 0)
		else:
			beast.set("_next_howl", World.tick + 100000)
			beast.set("_next_spring", 0)
		beast.call("_special_tick")
		var begun: Dictionary = beast.get("_move")
		var told: Array[Vector2i] = []
		if begun.has("shape"):
			told = World.telegraph_cells(begun["shape"])
		_check(struck != player.tile and str(begun.get("move", "")) == move and struck in told,
			"the %s's %s at a body struck at %s (its tile %s): told, through it" % ["great bear" if kind == "B" else "old grey", move, struck, player.tile])
		if int(begun.get("telegraph", 0)) != 0:
			World.end_telegraph(int(begun["telegraph"]), false)
	# The base told strikes (combat's ruling: a told blow strikes its told
	# cells, who is in one World.struck_cell): an ambush and a lunge at a body
	# off its cell's middle tell the cell it is struck in.
	var rows: Array[String] = ["##############", "#............#", "#.s..........#", "#............#", "##############"]
	var e := _build(rows, {"s": {"named": "skeech", "facing": Vector2i(1, 0)}})
	var skeech: Monster = e["s"][0]
	var someone := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(someone)
	World.spawn(someone, Vector2i(3, 2))
	someone.free_pos = Vector2(3.0, 2.6)
	var at := World.struck_cell(someone)
	var begun := skeech.begin_ambush(someone)
	var cells: Array = skeech._ambush.get("cells", [])
	_check(at != someone.tile and begun and at in cells,
		"the ambush at a body struck at %s (its tile %s): its told cell is that one (%s)" % [at, someone.tile, cells])
	if begun:
		World.end_telegraph(int(skeech._ambush["telegraph"]), false)
	var pair := _lunge_room()
	var robber: Monster = pair[0]
	var player: Player = pair[1]
	player.free_pos = Vector2(3.0, 2.6)
	at = World.struck_cell(player)
	begun = robber.begin_lunge(player)
	cells = robber._ambush.get("cells", [])
	_check(at != player.tile and begun and at in cells,
		"the lunge at a body struck at %s (its tile %s): told through it (%s)" % [at, player.tile, cells])
	if begun:
		World.end_telegraph(int(robber._ambush["telegraph"]), false)
	DayNight.reset()
	Monster.idling = true


## The boar king (780 amended (16)): off while his lair is held back; his
## told charge lands, gores and knocks aside; a miss skids him, a wall stuns
## him (&"crash"); never at a foe under a third of their hp, and never
## below 1 hp; his sounder joins his charge, and holds off a low foe while
## he charges.
func _test_boar_king() -> void:
	print("
== the boar king: the told charge, the skid, the crash, never into a downing, his sounder ==")
	Monster.idling = false
	DayNight.set_hour(12.0)
	var row: Dictionary = Monster.kinds()["boar_king"]
	_check(Monster.is_apex("boar_king") and str(row["escort"]["kind"]) == "boar" and int(row["escort"]["count"][0]) == 3
			and int(row["lair"]["fall_back_escort"]) == 0 and str(row["lair"]["zone"]) == "boar_lair"
			and (row["drops"] as Array).map(func(d: Dictionary) -> String: return str(d["item"])) == ["boar_king_tusk", "boar_king_hide", "meat"],
		"an apex, a sounder of three boars his escort, beaten back with it cleared; his tusk, hide and meat")
	_check(Apex.rows().has("boar_king") == not Level.SHELVED.has("boar_lair") and Apex.rows().has("old_wolf"),
		"while the boar's lair is held back (SHELVED) Apex holds no boar king: he is in the world only with his lair")
	var arena: Array[String] = ["#".repeat(30)]
	for y in 9:
		arena.append("#" + ".".repeat(28) + "#")
	arena.append("#".repeat(30))
	var put := func(rows: Array[String], at: Vector2i, symbol: String) -> void:
		rows[at.y] = rows[at.y].substr(0, at.x) + symbol + rows[at.y].substr(at.x + 1)
	# The charge told, then run: the foe met gored and knocked aside.
	var rows := arena.duplicate()
	put.call(rows, Vector2i(5, 5), "K")
	put.call(rows, Vector2i(11, 5), "P")
	var e := _build(rows)
	var king: BoarKing = e["K"][0]
	var player: GridEntity = e["P"][0]
	_check(int(king.charge["windup"]) == int(row["moves"]["charge"]["windup"]) and float(king.charge["not_below"]) == float(row["moves"]["charge"]["not_below"]),
		"his charge's numbers are his row's (tuning is data)")
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	var cries: Array[StringName] = []
	king.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	var told := -1
	var gored := -1
	var from_y := player.tile.y
	for i in 60:
		World.step()
		if told < 0 and str(king._move.get("move", "")) == "charge":
			told = World.tick
		if _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == king and d["entity"] == player):
			gored = World.tick
			break
	_check(told >= 0 and cries.has(&"snort") and gored > told + int(king.charge["windup"]) - 2 and cries.has(&"charge"),
		"his charge told (a snort, a line) and run (its cry), then the blow (told %d, struck %d)" % [told, gored])
	for i in 4:
		World.step()
	_check(player.tile.y != from_y, "the one he met knocked aside off his line (row %d to %d)" % [from_y, player.tile.y])
	# A miss: he runs to its end and skids, standing, his flank open.
	rows = arena.duplicate()
	put.call(rows, Vector2i(4, 5), "K")
	put.call(rows, Vector2i(9, 5), "P")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	cries = []
	king.cried.connect(func(kind: StringName) -> void: cries.append(kind))
	var stepped_off := false
	var skidded := -1
	for i in 60:
		World.step()
		if not stepped_off and str(king._move.get("move", "")) == "charge":
			stepped_off = true
			World.lay_again(player, Vector2i(9, 8))  # Aside, off his line.
		if str(king._move.get("move", "")) == "skid":
			skidded = World.tick
			break
	_check(skidded >= 0 and cries.has(&"skid") and not _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == king),
		"stepped aside, his charge meets nobody: he skids (%d)" % skidded)
	var at := king.tile
	var stood := 0
	for i in int(king.charge["skid"]) - 2:
		World.step()
		if king.tile == at:
			stood += 1
	_check(stood >= int(king.charge["skid"]) - 3, "skidding he stands (%d ticks): the opening" % stood)
	# A wall at its end: stunned, its cause the crash.
	rows = arena.duplicate()
	put.call(rows, Vector2i(20, 5), "K")
	put.call(rows, Vector2i(27, 5), "P")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	var crashed := false
	stepped_off = false
	for i in 60:
		World.step()
		if not stepped_off and str(king._move.get("move", "")) == "charge":
			stepped_off = true
			World.lay_again(player, Vector2i(27, 8))
		if World.is_stunned(king) and king.stun_cause == &"crash":
			crashed = true
			break
	_check(crashed, "run into the wall, he is stunned, its cause the crash")
	# His sounder (the coordinator's ruling after playtest's run): one boar at
	# his target at a time, the rest ringing; nobody at a dodge's opening; a
	# dodged charge sends nobody, a hit one the one; at a low foe, one of them.
	rows = arena.duplicate()
	put.call(rows, Vector2i(5, 5), "K")
	put.call(rows, Vector2i(11, 5), "P")
	put.call(rows, Vector2i(10, 3), "o")
	put.call(rows, Vector2i(12, 3), "o")
	put.call(rows, Vector2i(11, 8), "o")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	var sounder: Array = e["o"]
	for boar: Animal in sounder:
		boar.escort_lead = king
		boar.sight_range = 12
	player.max_hp = 200
	player.hp = 200
	player.protected = false
	king.sight_range = 12
	king._next_charge = World.tick + 100000  # His plain fight, no charge.
	var striking := {}
	var ringed := 0
	_damage_log.clear()
	for i in 150:
		World.step()
		if i > 40:
			ringed = maxi(ringed, sounder.filter(func(b: Animal) -> bool:
				return b.spawned and World.distance(b.tile, player.tile) >= Animal.SOUNDER_RING.x and World.distance(b.tile, player.tile) <= Animal.SOUNDER_RING.y + 1).size())
	for d: Dictionary in _damage_log:
		if sounder.has(d["source"]):
			striking[d["source"]] = true
	_check(striking.size() == 1 and ringed >= 2,
		"one boar of his sounder at his target at a time (%d struck), the rest ringing it (%d)" % [striking.size(), ringed])
	# His opening: skidding, nobody strikes.
	king._move = {"move": "skid", "telegraph": 0, "lands": World.tick + 15, "from": World.tick}
	_damage_log.clear()
	for i in 14:
		World.step()
	_check(not _damage_log.any(func(d: Dictionary) -> bool: return sounder.has(d["source"]) or d["source"] == king),
		"while he skids, nobody strikes: the dodge's opening is whole")
	# A dodged charge sends nobody; a hit one sends the one.
	for boar: Animal in sounder:
		boar._burst_until = -1
	king.target = player
	king._move = {"move": "rush", "toward": Vector2(1, 0)}
	World.rush_ended.emit(king, "arrived", king.tile, {"struck": []})
	_check(sounder.all(func(b: Animal) -> bool: return b._burst_until < 0), "a dodged charge: none of his sounder sent in")
	king._move = {"move": "rush", "toward": Vector2(1, 0)}
	World.rush_ended.emit(king, "body", king.tile, {"struck": [{"body": player}]})
	_damage_log.clear()
	var hushed := true
	for i in int(king.charge["quiet"]) - 1:
		World.step()
		hushed = hushed and not _damage_log.any(func(d: Dictionary) -> bool: return sounder.has(d["source"]))
	var early := sounder.filter(func(b: Animal) -> bool: return b._burst_until > World.tick).size()
	for i in 3:
		World.step()
	_check(hushed and early == 0 and sounder.filter(func(b: Animal) -> bool: return b._burst_until > World.tick).size() == 1,
		"a charge that hits: no boar strikes for %d ticks (the charge is the hit), then the one sent in (%d early)" % [int(king.charge["quiet"]), early])
	# Never into a downing: no charge at a third, and one of them at such a foe.
	king._move = {}
	player.hp = 50
	_check(not king.may_charge(player), "a foe under a third of their hp: no charge")
	_damage_log.clear()
	var piled := 0
	for i in 80:
		World.step()
		player.hp = 50
		var king_in := king._in_strike_reach(player) or World.distance(king.tile, player.tile) <= 1
		if king_in and _damage_log.any(func(d: Dictionary) -> bool: return sounder.has(d["source"]) and int(d["tick"]) == World.tick):
			piled += 1
	_check(piled == 0, "at a low foe his sounder strikes not while he can (%d ticks of both)" % piled)
	player.hp = 2
	king._gore(player, Vector2(1, 0))
	_check(player.hp == 1, "his charge's blow never takes a player below 1 hp (%d)" % player.hp)
	DayNight.reset()
	Monster.idling = true


## His aim at a body off its cell's middle (playtest's hold run, the
## coordinator's forcing of its cause): mid back-off at the run's two clear
## spots, the bot's free centre set off its tile's middle; each offset
## charges, none paws again.
## His told line stays down until his run stops (810 amended (2), his half;
## the coordinator: before he is unshelved).
func _test_boar_king_tell_through_rush() -> void:
	print("%s== the boar king's told line live at every tick of his run (810 amended (2)) ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(30)]
	for y in 14:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	rows[7] = rows[7].substr(0, 6) + "K" + rows[7].substr(7, 5) + "P" + rows[7].substr(13)
	var e := _build(rows)
	var king: BoarKing = e["K"][0]
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	king.target = player
	king._next_charge = 0
	king._move = {"move": "back", "telegraph": 0, "lands": World.tick + 14, "from": World.tick}
	var id := 0
	var rush_ticks := 0
	var live := 0
	var over := false
	for i in 80:
		World.step()
		if id == 0 and str(king._move.get("move", "")) == "charge":
			id = int(king._move.get("telegraph", 0))
		if World.rushing(king):
			rush_ticks += 1
			live += 1 if World.telegraphs().has(id) else 0
		elif rush_ticks > 0:
			over = true
			break
	_check(id != 0 and rush_ticks > 0 and live == rush_ticks and over and not World.telegraphs().has(id),
		"his told line live at every tick of his run (%d of %d), ended once it stopped" % [live, rush_ticks])
	DayNight.reset()
	Monster.idling = true


func _test_boar_king_aim() -> void:
	print("%s== the boar king's aim at a body off its cell's middle: clear, he charges ==" % char(10))
	var pawed: Array[String] = []
	var charged := 0
	Monster.idling = false
	DayNight.set_hour(12.0)
	var arena: Array[String] = ["#".repeat(30)]
	for y in 14:
		arena.append("#" + ".".repeat(28) + "#")
	arena.append("#".repeat(30))
	var put := func(rows: Array[String], at: Vector2i, symbol: String) -> void:
		rows[at.y] = rows[at.y].substr(0, at.x) + symbol + rows[at.y].substr(at.x + 1)
	var offs: Array[Vector2] = [Vector2.ZERO, Vector2(0.6, 0.0), Vector2(-0.6, 0.0), Vector2(0.0, 0.6), Vector2(0.0, -0.6),
		Vector2(0.6, 0.6), Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.45, 0.0), Vector2(0.0, 0.45)]
	for spot: Array in [[Vector2i(9, 11), Vector2i(12, 8)], [Vector2i(9, 4), Vector2i(12, 7)]]:
		for off: Vector2 in offs:
			var rows := arena.duplicate()
			put.call(rows, spot[0], "K")
			put.call(rows, spot[1], "P")
			var e := _build(rows)
			var king: BoarKing = e["K"][0]
			var player: GridEntity = e["P"][0]
			player.protected = false
			player.max_hp = 100
			player.hp = 100
			king.sight_range = 12
			king.target = player
			king._next_charge = 0
			player.free_pos = Vector2(spot[1]) + off
			var sc := World.struck_cell(player)
			king._move = {"move": "back", "telegraph": 0, "lands": World.tick + 14, "from": World.tick}
			var result := "none"
			for i in 10:
				World.step()
				var mv := str(king._move.get("move", ""))
				if mv == "charge" or mv == "paw":
					result = mv
					break
			if result == "charge":
				charged += 1
			else:
				pawed.append("%s %s" % [spot[0], off])
			print("  PROBE-AIM %s->%s off %s struck %s tile %s after %s: %s (king at %s)" % [spot[0], spot[1], off, sc, player.tile, World.struck_cell(player), result, king.tile])
	_check(pawed.is_empty(), "clear at both spots, every offset of the body: a told charge (%d), no paw again %s" % [charged, pawed])
	DayNight.reset()
	Monster.idling = true


## The boar king up close (780 amended (16), his back-off; playtest's run:
## a foe kept close never saw a charge): his charge ready, a foe under
## "from" off, he stands pawing on his snort, backs off facing them, and
## charges from "from" clear; followed step for step, the short charge from
## where he stands; his bite one each 30 ticks, 3 hp.
func _test_boar_king_close() -> void:
	print("%s== the boar king up close: he backs off and charges; followed, the short charge; his bite slow ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var row: Dictionary = Monster.kinds()["boar_king"]
	var arena: Array[String] = ["#".repeat(30)]
	for y in 9:
		arena.append("#" + ".".repeat(28) + "#")
	arena.append("#".repeat(30))
	var put := func(rows: Array[String], at: Vector2i, symbol: String) -> void:
		rows[at.y] = rows[at.y].substr(0, at.x) + symbol + rows[at.y].substr(at.x + 1)
	for follow: bool in [false, true]:
		var rows := arena.duplicate()
		put.call(rows, Vector2i(14, 5), "K")
		put.call(rows, Vector2i(15, 5), "P")
		var e := _build(rows)
		var king: BoarKing = e["K"][0]
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 100
		player.hp = 100
		king.sight_range = 12
		king.target = player
		var cries: Array[StringName] = []
		king.cried.connect(func(kind: StringName) -> void: cries.append(kind))
		var start := World.tick
		var pawed := -1
		var paw_tile := Vector2i(-1, -1)
		var still := true
		var faced := true
		var backed := 0
		var told := -1
		var run := 0
		for i in 60:
			World.step()
			var move := str(king._move.get("move", ""))
			if move == "paw":
				if pawed < 0:
					pawed = World.tick
					paw_tile = king.tile
				still = still and king.tile == paw_tile
			if move == "back":
				backed = maxi(backed, World.distance(king.tile, paw_tile))
				faced = faced and king.facing == Senses.way_toward(king.tile, player.tile)
			if move == "charge":
				told = World.tick
				run = int(king._move["cells"])
				break
			if follow and World.distance(player.tile, king.tile) > 1:
				World.try_move(player, Senses.way_toward(player.tile, king.tile))
		var snorts := cries.count(&"snort")
		if not follow:
			_check(pawed >= 0 and still and snorts == 1 and backed >= int(king.charge["from"]) - 1 and faced,
				"a foe at his side: he stands pawing on one snort, then backs off facing them (%d cells, still %s, faced %s, %d snorts)" % [backed, still, faced, snorts])
			_check(told >= 0 and told - start <= 30 and run >= int(king.charge["from"]),
				"and charges from clear of them, told within 3 s (%d ticks, a run of %d)" % [told - start, run])
		else:
			_check(told >= 0 and told - start <= int(king.charge["paw"]) + int(king.charge["back"]) + 3 and run <= int(king.charge["from"]),
				"followed step for step, he gets no room: the short charge from where he stands (%d ticks, a run of %d)" % [told - start, run])
	# His bite, close, his charge not ready: one each 30 ticks, 3 hp.
	var rows := arena.duplicate()
	put.call(rows, Vector2i(14, 5), "K")
	put.call(rows, Vector2i(15, 5), "P")
	var e := _build(rows)
	var king: BoarKing = e["K"][0]
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	king.target = player
	king._next_charge = World.tick + 100000
	_damage_log.clear()
	for i in 150:
		World.step()
	var bites: Array = _damage_log.filter(func(d: Dictionary) -> bool: return d["source"] == king and d["entity"] == player)
	var gap := 1 << 30
	for k in range(1, bites.size()):
		gap = mini(gap, int(bites[k]["tick"]) - int(bites[k - 1]["tick"]))
	_check(int(row["body"]["attack_ticks"]) == 30 and int(row["body"]["attack_damage"]) == 3 and bites.size() >= 2 and gap >= 28
			and bites.all(func(d: Dictionary) -> bool: return int(d["amount"]) <= 3),
		"his bite slow and light: %d in 15 s, the shortest gap %d ticks, %s hp" % [bites.size(), gap, bites.map(func(d: Dictionary) -> int: return int(d["amount"]))])
	# His charge's hit: "damage" in all, its knock-aside's impact part of it.
	player.hp = 100
	king.hp = king.max_hp
	_damage_log.clear()
	king._gore(player, Vector2(1, 0))
	for i in 4:
		World.step()
	var gored := 100 - player.hp
	_check(gored == int(king.charge["damage"]),
		"his charge's hit, knock-aside and all, is %d hp, not more (%d)" % [int(king.charge["damage"]), gored])
	# Low, in his lair: he breaks off to his wallow, never fleeing; struck on
	# the way, he bites back at the one beside him, but neither chases nor
	# charges.
	rows = arena.duplicate()
	put.call(rows, Vector2i(20, 5), "K")
	put.call(rows, Vector2i(21, 5), "P")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.den = Vector2i(4, 5)
	king.sight_range = 12
	king.hp = int(float(king.max_hp) * float(king.charge["wallow_below"])) - 1
	king.target = player
	king.note_struck(player)
	_damage_log.clear()
	var fled := false
	var charged := false
	var from_den := World.distance(king.tile, king.den)
	for i in 12:
		World.step()
		fled = fled or king.alert == Monster.Alert.FLEEING
		charged = charged or str(king._move.get("move", "")) in ["paw", "back", "charge", "rush"]
	var bit := _damage_log.any(func(d: Dictionary) -> bool: return d["source"] == king and d["entity"] == player)
	for i in 80:
		World.step()
		fled = fled or king.alert == Monster.Alert.FLEEING
		charged = charged or str(king._move.get("move", "")) in ["paw", "back", "charge", "rush"]
	_check(not fled and not charged and king.target == null and World.distance(king.tile, king.den) <= from_den - 8,
		"under his wallow line he breaks off home, never fleeing nor charging (%d to %d from his den)" % [from_den, World.distance(king.tile, king.den)])
	_check(bit and World.distance(player.tile, Vector2i(21, 5)) == 0,
		"struck on his way, he bites back at the one beside him, not chasing them (bit %s)" % bit)
	# Aimed where a blow strikes: a free body off its cell's middle (its
	# centre in the next cell) still gets the charge (playtest's hold run).
	rows = arena.duplicate()
	put.call(rows, Vector2i(10, 4), "K")
	put.call(rows, Vector2i(14, 4), "P")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	king.target = player
	player.free_pos = Vector2(14.0, 4.6)
	var off_cell := World.struck_cell(player)
	var aimed := king._try_charge(World.distance(king.tile, off_cell) + int(king.charge["past"]), true)
	_check(off_cell != player.tile and aimed and off_cell in king.told_line,
		"a body off its cell's middle (struck at %s, its tile %s): his charge told through where it is struck" % [off_cell, player.tile])
	World.end_telegraph(int(king._move.get("telegraph", 0)), false)
	# A rock behind him: he backs off aside and still charges a held foe.
	rows = arena.duplicate()
	put.call(rows, Vector2i(14, 5), "K")
	put.call(rows, Vector2i(15, 5), "P")
	for at: Vector2i in [Vector2i(13, 4), Vector2i(13, 5), Vector2i(13, 6), Vector2i(12, 5)]:
		put.call(rows, at, "#")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.sight_range = 12
	king.target = player
	var start := World.tick
	var told := -1
	var paws := 0
	for i in 60:
		World.step()
		if str(king._move.get("move", "")) == "paw" and int(king._move["from"]) == World.tick - 1:
			paws += 1
		if str(king._move.get("move", "")) == "charge":
			told = World.tick
			break
	_check(told >= 0 and told - start <= 30 and paws <= 1,
		"a rock behind him, a foe held at his side: one paw, a charge told (%d ticks, %d paws)" % [told - start, paws])
	# His move windows are his: no boar of his sounder strikes while he paws,
	# backs off, tells, runs, skids or lies stunned, nor "quiet" after a hit;
	# held still, a told charge at least once in 100 ticks.
	rows = arena.duplicate()
	put.call(rows, Vector2i(14, 5), "K")
	put.call(rows, Vector2i(15, 5), "P")
	for at: Vector2i in [Vector2i(17, 3), Vector2i(17, 7), Vector2i(13, 8)]:
		put.call(rows, at, "o")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	var boars: Array = e["o"]
	for boar: Animal in boars:
		boar.escort_lead = king
		boar.escort_follow = 4
	player.protected = false
	player.max_hp = 200
	player.hp = 200
	king.sight_range = 12
	king.target = player
	_damage_log.clear()
	var in_window := 0
	var tells: Array[int] = []
	var boar_hp := 0
	var all_hp := 0
	var was := ""
	for i in 300:
		var windowed := king.in_move_window() or World.tick < king._quiet_until
		World.step()
		player.hp = maxi(player.hp, 150)
		var move := str(king._move.get("move", ""))
		if move == "charge" and was != "charge":
			tells.append(World.tick)
		was = move
		for d: Dictionary in _damage_log:
			if int(d["tick"]) != World.tick or d["entity"] != player:
				continue
			all_hp += int(d["amount"])
			if boars.has(d["source"]):
				boar_hp += int(d["amount"])
				if windowed:
					in_window += 1
	var gaps_ok := tells.size() >= 3
	for k in range(1, tells.size()):
		gaps_ok = gaps_ok and tells[k] - tells[k - 1] <= 100
	_check(in_window == 0, "no boar of his sounder strikes in his move windows or the quiet after a hit (%d)" % in_window)
	_check(gaps_ok and (all_hp == 0 or float(boar_hp) / float(all_hp) < 0.4),
		"held still, a told charge at least each 100 ticks (%s), his boars under 40%% of the harm (%d of %d)" % [tells, boar_hp, all_hp])
	# A foe by his den: going home is no retreat; away and alone, the far
	# way, never through their reach.
	rows = arena.duplicate()
	put.call(rows, Vector2i(8, 5), "K")
	put.call(rows, Vector2i(7, 6), "P")
	e = _build(rows)
	king = e["K"][0]
	player = e["P"][0]
	player.protected = false
	player.max_hp = 100
	player.hp = 100
	king.den = Vector2i(6, 5)
	king.sight_range = 12
	king.hp = int(float(king.max_hp) * float(king.charge["wallow_below"])) - 1
	king.target = player
	var nearest := 99
	for i in 80:
		World.step()
		if i >= 3:
			nearest = mini(nearest, World.distance(king.tile, player.tile))
	_check(king._wallow_far and World.distance(king.tile, player.tile) >= BoarKing.WALLOW_CLEAR and nearest >= 2
			and king.target == null,
		"a foe by his den: he goes the far way, %d off them, never back through their reach (nearest %d), and stands alone" % [World.distance(king.tile, player.tile), nearest])
	DayNight.reset()
	Monster.idling = true


## Broken off the far way and followed (the coordinator, for his unshelve):
## a plain walker at a player's pace who follows him step for step from his
## first step away corners him, and a fight is his again, inside 150 ticks;
## striking him too, it ends him inside 150. In the open: his roam of his den
## lies clear of every wall, and none is beside him when cornered.
func _test_boar_king_far_chase() -> void:
	print("%s== the boar king broken off the far way, followed: cornered and ended inside 15 s, no wall ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var arena: Array[String] = ["#".repeat(46)]
	for y in 25:
		arena.append("#" + ".".repeat(44) + "#")
	arena.append("#".repeat(46))
	var den := Vector2i(23, 13)
	for strikes: bool in [false, true]:
		var rows := arena.duplicate()
		rows[13] = rows[13].substr(0, 24) + "K" + rows[13].substr(25)
		rows[13] = rows[13].substr(0, 22) + "P" + rows[13].substr(23)
		var e := _build(rows)
		var king: BoarKing = e["K"][0]
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 100
		player.hp = 100
		king.den = den
		king.sight_range = 12
		king.hp = int(float(king.max_hp) * float(king.charge["wallow_below"])) - 1
		king.target = player
		king.note_struck(player)
		var reach := king.wander_radius * 2 + 2
		var open := den.x - reach >= 2 and den.x + reach <= 43 and den.y - reach >= 2 and den.y + reach <= 24
		var from_tile := king.tile
		var first_away := -1
		var cornered := -1
		var died := -1
		var walled := false
		var far := false
		var steps := 0
		var last_tile := king.tile
		var next_strike := 0
		_damage_log.clear()
		for i in 400:
			if strikes and World.distance(player.tile, king.tile) <= 1 and World.tick >= next_strike:
				World.face(player, king.tile - player.tile)
				if World.try_attack(player, king):
					next_strike = World.tick + World.attack_ticks_of(player)
			elif World.distance(player.tile, king.tile) > 1:
				World.try_move(player, Senses.way_toward(player.tile, king.tile))
			World.step()
			far = far or king._wallow_far
			if not king.spawned or king.hp <= 0:
				died = World.tick
				break
			if king.tile != last_tile:
				steps += 1
				last_tile = king.tile
				if first_away < 0 and king.tile != from_tile:
					first_away = World.tick
			if first_away >= 0 and cornered < 0 and king._wallow_far and (king.target != null or str(king._move.get("move", "")) != ""):
				cornered = World.tick
				for way: Vector2i in World.DIRECTIONS:
					walled = walled or not World.is_walkable(king.tile + way)
				if not strikes:
					break
		if not strikes:
			_check(far and open and first_away >= 0 and cornered >= 0 and cornered - first_away <= 150 and not walled,
				"followed by a walker, the far way, he is cornered and fights in %d ticks from his first step away (%d steps; roam clear of walls %s, a wall beside him %s)" % [cornered - first_away if cornered >= 0 else -1, steps, open, walled])
		else:
			_check(far and first_away >= 0 and died >= 0 and died - first_away <= 150,
				"followed and struck, the far way, he falls %d ticks after his first step away (%d steps)" % [died - first_away if died >= 0 else -1, steps])
	DayNight.reset()
	Monster.idling = true


## The rate checks' one step (the coordinator's ruling, 780 amended (27)):
## [param player] steps to the free cell off [param line] furthest from
## [param boss], at least [param reach] off him when given (out of his
## bite); false if there is none or the step is refused. Every boss's rate
## check reads and answers with it, so the tables compare, and no test
## player walks herself into a corner by DIRECTIONS order.
func _step_clear(player: GridEntity, boss: GridEntity, line: Array[Vector2i], reach := 0) -> bool:
	var best := Vector2i.ZERO
	var best_d := -1
	for way: Vector2i in World.DIRECTIONS:
		var cell := player.tile + way
		var d := World.distance(cell, boss.tile)
		if d >= reach and d > best_d and not cell in line and World.is_walkable(cell) and World.is_free(cell):
			best_d = d
			best = way
	return best != Vector2i.ZERO and World.try_move(player, best)


## A told run never passes its red (780 amended (27), 602's promise): the
## old grey's lunge, the great bear's charge and the boar king's charge tell
## a straight line of their run's length, and World._lunge_cell steps a run
## along its slant (toward over its longer axis), which on a slant is longer
## than the line told. With its telegraph's cells as "within" the run stops
## at the told end. Over every aim each would begin (his reach, his told
## line taking in the aim, open ground): a body standing at the first cell
## past the told end is never struck, and the run enters no cell its mark
## didn't show; without "within" the same sweep strikes there. Then each
## on his own body: she steps back along his slant past the told end
## during his tell, and nothing strikes her.
func _test_told_runs_stop() -> void:
	print("%s== a told run stops at its told end, at every angle: the grey's lunge, the bear's and the king's charge ==" % char(10))
	var ended := {}
	var on_end := func(entity: GridEntity, _reason: String, _at: Vector2i, result: Dictionary) -> void:
		ended[entity] = result
	World.rush_ended.connect(on_end)
	var grey_row: Dictionary = Monster.kinds()["old_wolf"]["moves"]["spring"]
	var bear_row: Dictionary = Monster.kinds()["great_bear"]["moves"]["charge"]
	var king_row: Dictionary = Monster.kinds()["boar_king"]["moves"]["charge"]
	# [who, nearest aim, furthest aim, his run's cells for an aim (his told length the same)].
	var movers: Array = [
		["the grey's lunge", 2, int(grey_row["cells"]), func(_d: int) -> int: return int(grey_row["cells"])],
		["the bear's charge", int(bear_row["from"]), int(bear_row["cells"]), func(_d: int) -> int: return int(bear_row["cells"])],
		["the king's charge", int(king_row["from"]), int(king_row["cells"]), func(d: int) -> int: return d + int(king_row["past"])]]
	var rows: Array[String] = ["#".repeat(40)]
	for y in 38:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	var origin := Vector2i(19, 19)
	for each: Array in movers:
		var reach: int = each[2]
		var aims := 0
		var past := {true: 0, false: 0}
		var left := 0
		for within: bool in [false, true]:
			for y in range(-reach, reach + 1):
				for x in range(-reach, reach + 1):
					var aim := Vector2i(x, y)
					var d := maxi(absi(x), absi(y))
					if d < int(each[1]) or d > reach:
						continue
					var run: int = (each[3] as Callable).call(d)
					var toward := Vector2(aim).normalized()
					var told := Telegraph.cells(Telegraph.line(origin, toward, float(run), 1))
					if not origin + aim in told:
						if each[0] != "the king's charge" or not origin + aim in Telegraph.cells(Telegraph.line(origin, toward, float(run + 1), 1)):
							continue
						run += 1  # As his _try_charge: a cell longer when his line falls just short.
						told = Telegraph.cells(Telegraph.line(origin, toward, float(run), 1))
					var line := toward / maxf(absf(toward.x), absf(toward.y))
					var beyond := World.NO_CELL
					for k in range(1, run + 1):
						var cell := origin + Vector2i((line * k).round())
						if not cell in told:
							beyond = cell
							break
					if within:
						aims += 1
					if beyond == World.NO_CELL:
						continue
					var e := _build(rows)
					var mover := EntityFactory.build(SPECS["P"].merged({"name": "Mover", "tile": origin})) as Player
					_room.add_child(mover)
					World.spawn(mover, origin)
					var stand := EntityFactory.build(SPECS["P"].merged({"name": "Stand", "tile": beyond})) as Player
					_room.add_child(stand)
					World.spawn(stand, beyond)
					ended.clear()
					var opts := {"blow": {"impulse": 0.0}}
					if within:
						opts["within"] = told
					var went := World.rush(mover, toward, run, opts)
					var outside := false
					for i in 80:
						World.step()
						if mover.tile != origin and not mover.tile in told:
							outside = true
						if ended.has(mover) or not World.rushing(mover):
							break
					var struck: Array = (ended.get(mover, {}) as Dictionary).get("struck", [])
					if went and struck.any(func(s: Variant) -> bool: return s is Dictionary and (s as Dictionary).get("body") == stand):
						past[within] += 1
					if within and outside:
						left += 1
					e.clear()
		print("  %s: %d aims he'd begin; struck past the told end %d without its told cells, %d with; runs leaving the told cells %d" % [each[0], aims, past[false], past[true], left])
		_check(past[false] > 0 and past[true] == 0 and left == 0,
			"%s never passes its red: of %d aims, %d struck past the told end (%d before)" % [each[0], aims, past[true], past[false]])
	World.rush_ended.disconnect(on_end)
	# Each on his own body, a slanted aim: she stands on his line's last told
	# cell and steps back along his slant during his tell, past its end.
	Monster.idling = false
	DayNight.set_hour(12.0)
	for who: String in ["old_wolf", "great_bear", "boar_king"]:
		var aim := Vector2i(2, 2) if who == "old_wolf" else Vector2i(4, 4)
		var e := _build(rows)
		var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": origin + aim})) as Player
		_room.add_child(player)
		World.spawn(player, origin + aim)
		player.protected = false
		player.max_hp = 1000
		player.hp = 1000
		var spec := Level._spec_for("monster_" + who, Level.MONSTER_TYPES)
		spec["name"] = ("Apex_" + who).validate_node_name()
		spec["tile"] = origin
		Level.arm(spec)
		var boss := EntityFactory.build(spec) as Monster
		_room.add_child(boss)
		World.spawn(boss, origin)
		boss.sight_range = 12
		boss.target = player
		World.face(boss, Vector2i(1, 1))
		_damage_log.clear()
		var told: Array[Vector2i] = []
		for i in 60:
			World.step()
			for id: int in World.telegraphs():
				if World._telegraphs[id]["source"] == boss and str(World.telegraphs()[id]["kind"]) in ["lunge", "charge"]:
					told = World.told_cells(id)
			if not told.is_empty():
				break
		var back := origin + aim + Vector2i(1, 1)
		var stepped := false
		for i in 8:
			if World.try_move(player, Vector2i(1, 1)):
				stepped = true
				break
			World.step()
		var harm := 0
		for i in 60:
			World.step()
			if not World.rushing(boss) and str(boss.get("_move").get("move", "")) not in ["lunge", "charge", "rush"]:
				break
		for d: Dictionary in _damage_log:
			if d["entity"] == player and d["source"] == boss:
				harm += int(d["amount"])
		_check(not told.is_empty() and origin + aim in told and not back in told and stepped and player.tile == back and harm == 0
			and boss.tile in told,
			"%s's told run at a slant stops at its told end: she stepped back past it to %s and took %d; he stopped at %s" % [who, back, harm, boss.tile - origin])
		e.clear()
	DayNight.reset()
	Monster.idling = true


## The old grey as the server lays him (Apex._lay names him "Apex_old_wolf",
## and his name seeds his roll: Monster's _rng) at [param at] in this room.
## His roll is asserted where he's measured, so a rename or a change to the
## seed fails a test rather than quietly changing him.
func _live_grey(at: Vector2i) -> OldWolf:
	var spec := Level._spec_for("monster_old_wolf", Level.MONSTER_TYPES)
	spec["name"] = ("Apex_" + "old_wolf").validate_node_name()
	spec["tile"] = at
	Level.arm(spec)
	var grey := EntityFactory.build(spec) as OldWolf
	_room.add_child(grey)
	World.spawn(grey, at)
	return grey


## His bite is told (the coordinator's ruling, 2026-11-15; combat's cap of a
## 7-tick lead): as it begins, his target's struck cell is told, flank-marked,
## for its whole lead, and stays where it was laid; standing on it as it lands
## she is bitten, stepped off it she is clear though still beside him. His den
## bite (Apex.to_den's) is untold, as before.
func _test_old_wolf_told_bite() -> void:
	print("%s== the old grey's told bite: his target's cell told for his 7-tick lead, fixed; off it you're clear ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for case: String in ["stays", "steps", "den"]:
		var rows: Array[String] = ["#".repeat(20)]
		for y in 11:
			rows.append("#" + ".".repeat(18) + "#")
		rows.append("#".repeat(20))
		rows[5] = rows[5].substr(0, 10) + "P" + rows[5].substr(11)
		var e := _build(rows)
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 1000
		player.hp = 1000
		var grey := _live_grey(Vector2i(11, 5))
		grey.acts = false  # Only the bite begun here.
		grey.next_attack_tick = 0
		var her := World.struck_cell(player)
		var began := grey._den_bite(player) if case == "den" else World.try_wind_up(grey, player, grey.lead_ticks)
		_check(began, "%s: his bite begins" % case)
		var tell := int(grey.wind_up.get("tell", 0))
		if case == "den":
			_check(tell == 0 and World.telegraphs().is_empty(), "den: his den bite lays no told cell, as before (%s)" % World.telegraphs())
			continue
		var shown: Dictionary = World.telegraphs().get(tell, {})
		var cells: Array[Vector2i] = []
		for c: Array in shown.get("cells", []):
			cells.append(Vector2i(int(c[0]), int(c[1])))
		_check(cells == [her] and str(shown.get("kind", "")) == "bite" and int(shown.get("lands_tick", 0)) - int(shown.get("from_tick", 0)) == 7
				and bool(World._telegraphs[tell]["flank"]),
			"%s: his target's cell told as it begins, a bite, 7 ticks, flank-marked (%s, %s)" % [case, cells, shown])
		if case == "steps":
			Walk.step(player, Vector2i(0, 1), 5)
			_check(World.struck_cell(player) != her and World.distance(player.tile, grey.tile) <= 1,
				"steps: she stands off the told cell, still beside him, at %s" % player.tile)
			var still: Array[Vector2i] = World.told_cells(tell)
			_check(still == [her], "steps: the told cell stays where it was laid (%s)" % still)
		_damage_log.clear()
		for i in 10:
			World.step()
		var bit := 0
		for d: Dictionary in _damage_log:
			if d["entity"] == player and d["source"] == grey:
				bit += int(d["amount"])
		_check(not World._telegraphs.has(tell), "%s: the tell over as the bite lands" % case)
		if case == "stays":
			_check(bit > 0, "stays: on the told cell as it lands, she is bitten (%d)" % bit)
		else:
			_check(bit == 0, "steps: off it, she is clear (%d)" % bit)
	DayNight.reset()
	Monster.idling = true


## A kobold digger as a level lays it (Level._spec_for, armed as a level arms
## it): at [param at], its placing's "idle" [param idle] if any.
func _live_digger(at: Vector2i, idle := {}) -> Monster:
	var spec := Level._spec_for("monster_digger", Level.MONSTER_TYPES)
	spec["name"] = "Digger%d_%d" % [at.x, at.y]
	spec["tile"] = at
	if not idle.is_empty():
		spec["idle"] = idle
	Level.arm(spec)
	var digger := EntityFactory.build(spec) as Monster
	_room.add_child(digger)
	World.spawn(digger, at)
	return digger


## A foe at work at a laid spot (Monster.WORKS; the digger's at_work made
## general, the coordinator's build order after 807 amended (11)): level.json's
## idle "work" kept on a guard and warned of elsewhere; it walks to its point,
## faces its laid way and works there with no glance aside (a watcher glances);
## at_work once still WORK_STILL_S on the point at peace, not a cell off, not
## fighting, not with no work; after a fight back on its point, facing its way,
## at work again.
func _test_at_work() -> void:
	print("%s== a foe at work at its laid spot ==" % char(10))
	var was_idling := Monster.idling
	Monster.idling = true
	_check(Level.WORKS == Monster.WORKS, "level.json's works are the monster's (%s)" % [Level.WORKS])
	var config := {"entities": [
		{"at": [2, 1], "facing": [1, 0], "idle": {"mode": "guard", "point": [3, 1], "work": "cook"}},
		{"at": [4, 1], "idle": {"mode": "guard", "work": "juggle"}},
		{"at": [6, 1], "idle": {"mode": "patrol", "work": "cook"}},
	]}
	var markers := {Vector2i(2, 1): "monster_brute", Vector2i(4, 1): "monster_imp", Vector2i(6, 1): "monster_imp"}
	var layout := Level.image_from_rows(["#############", "#.#.#.#.#.#.#", "#############"], markers)
	Level.register("work_test", layout, null, config)
	var level := Level.load_level("work_test")
	Level.unregister("work_test")
	var specs: Array = level["entities"]
	var warned: Array = level["warnings"]
	_check(specs[0].get("idle", {}).get("work") == "cook" and specs[0]["idle"].get("point") == Vector2i(3, 1) and Monster.laid_work(specs[0]) == "cook",
		"a guard's work kept with its point (%s)" % [specs[0].get("idle")])
	_check(not specs[1].get("idle", {}).has("work") and warned.any(func(w: String) -> bool: return "unknown work \"juggle\"" in w),
		"an unknown work warned of and left out (%s)" % [specs[1].get("idle")])
	_check(not specs[2].get("idle", {}).has("work") and specs[2]["idle"].get("mode") == "patrol" and warned.any(func(w: String) -> bool: return "a work is a guard's" in w),
		"a work on a patrol warned of and left out, the patrol kept (%s)" % [specs[2].get("idle")])
	var rows: Array[String] = ["#############", "#...........#", "#.b.........#", "#...........#", "#############"]
	var spot := Vector2i(4, 2)
	var e := _build(rows, {"b": {"facing": Vector2i(1, 0), "idle": {"mode": "guard", "point": spot, "work": "cook"}}})
	var cook: Monster = e["b"][0]
	_bold(cook)
	_check(Monster.work_of(cook) == "cook" and cook.work_spot() == spot and cook.home == spot,
		"its work, its spot, and the spot its home (%s, %s, %s)" % [Monster.work_of(cook), cook.work_spot(), cook.home])
	var there := -1
	var turned_aside := false
	for i in 300:
		World.step()
		if there < 0 and cook.tile == spot:
			there = i
		if there >= 0 and i > there + 10 and cook.facing != cook.home_facing:
			turned_aside = true
	_check(there >= 0 and cook.tile == spot and cook.facing == Vector2i(1, 0) and not turned_aside,
		"it walks to its spot (%d ticks) and keeps its laid way, no glance aside (%s)" % [there, cook.facing])
	var working := Monster.at_work(cook, cook.still_s())
	var short := Monster.at_work(cook, Monster.WORK_STILL_S - 0.1)
	cook.tile = spot + Vector2i(0, 1)  # Read only: no world move.
	var off := Monster.at_work(cook, 10.0)
	cook.tile = spot
	cook.alert = Monster.Alert.FIGHTING
	var fighting := Monster.at_work(cook, 10.0)
	cook.alert = Monster.Alert.IDLE
	_check(working and not short and not off and not fighting,
		"at work on its spot, still and at peace; not short of WORK_STILL_S, a cell off, nor fighting (%s)" % [[working, short, off, fighting]])
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": Vector2i(9, 2)}))
	_room.add_child(player)
	World.spawn(player, Vector2i(9, 2))
	var left := false
	for i in 80:
		World.step()
		left = left or World.distance(cook.tile, spot) >= 3
	_check(left and cook.target == player, "it leaves its work for a fight (at %s)" % cook.tile)
	World.despawn(player)
	var back_at := -1
	for i in 300:
		World.step()
		if cook.tile == spot and back_at < 0:
			back_at = i
	for i in 20:
		World.step()
	_check(back_at >= 0 and cook.facing == Vector2i(1, 0) and Monster.at_work(cook, cook.still_s()),
		"back on its spot after the fight (%d ticks on), facing its way, at work again (%s)" % [back_at, cook.facing])
	e = _build(rows, {"b": {"facing": Vector2i(1, 0), "idle": {"mode": "guard", "point": spot, "work": "watch"}}})
	var watcher: Monster = e["b"][0]
	_bold(watcher)
	var glanced := false
	for i in 400:
		World.step()
		glanced = glanced or (watcher.tile == spot and watcher.facing != watcher.home_facing)
	_check(glanced and Monster.work_of(watcher) == "watch", "a watcher at its spot glances aside, as a guard does")
	e = _build(["#######", "#.b...#", "#######"])
	var plain: Monster = e["b"][0]
	plain.alert = Monster.Alert.IDLE
	plain.pose = Monster.Pose.STAND
	_check(Monster.work_of(plain).is_empty() and not Monster.at_work(plain, 10.0), "a monster laid at no work is never at work")
	Monster.idling = was_idling


## The kobold digger (package a first fight, the coordinator's pass 11-16):
## its row (label "Kobold digger", drawn as the kobold, the kobolds' side, its
## pick left at the sneak's chance), its burrow (its placing's idle point, else its
## tile; none for a sneak), at_work (up, standing, IDLE, still DIG_STILL_S,
## within DIG_HOME_CELLS of its burrow) and still_s, its long pauses, its told
## stab (its target's cell, "stab", its 10-tick lead: stay and be struck, step
## off and be clear), and its run to its burrow and back once a fight.
func _test_digger() -> void:
	print("%s== the kobold digger: at work by its burrow, its stab told, to its burrow and back once ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var row: Dictionary = Monster.kinds().get(Monster.DIGGER_KIND, {})
	var factions := Monster._factions()
	_check(str(row.get("label", "")) == "Kobold digger" and Monster.drawn_kind("digger") == "sneak" and Monster.drawn_kind("sneak") == "sneak"
			and factions.of_kind("digger") == factions.of_kind("sneak") and factions.on_sight(factions.of_kind("digger")).is_empty(),
		"its row: Kobold digger, drawn as the kobold, of the kobolds' side, on nobody at sight (%s)" % row.get("label", ""))
	var pick_drop: Array = (row.get("drops", []) as Array).filter(func(drop: Variant) -> bool: return str(drop.get("item", "")) == "pick")
	var sneak_drop: Array = (Monster.kinds()["sneak"]["drops"] as Array).filter(func(drop: Variant) -> bool: return str(drop.get("item", "")) == "pick")
	_check(pick_drop.size() == 1 and not sneak_drop.is_empty() and is_equal_approx(float(pick_drop[0].get("chance", 1.0)), float(sneak_drop[0].get("chance", 1.0)))
			and int(row.get("purse", [0, 0])[1]) > 0,
		"it leaves its pick at the sneak's chance (the coordinator, till economy's word), and a few coins (%s)" % [pick_drop])
	_check(not Raids._kinds_of("goblins").has("digger") and Raids._kinds_of("goblins").has("sneak"),
		"never in a raid: the goblins raid with the sneak, not the digger (%s)" % [Raids._kinds_of("goblins")])
	var rows: Array[String] = ["#".repeat(20)]
	for y in 11:
		rows.append("#" + ".".repeat(18) + "#")
	rows.append("#".repeat(20))
	rows[5] = rows[5].substr(0, 12) + "P" + rows[5].substr(13)
	var e := _build(rows)
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var plain := _live_digger(Vector2i(3, 9))
	var pointed := _live_digger(Vector2i(8, 9), {"mode": "patrol", "point": Vector2i(6, 9)})
	var sneak_spec := Level._spec_for("monster_sneak", Level.MONSTER_TYPES)
	sneak_spec["name"] = "SneakNear"
	sneak_spec["tile"] = Vector2i(16, 9)
	var sneak := EntityFactory.build(sneak_spec) as Monster
	_room.add_child(sneak)
	World.spawn(sneak, Vector2i(16, 9))
	_check(plain.burrow_cell() == Vector2i(3, 9) and pointed.burrow_cell() == Vector2i(6, 9) and sneak.burrow_cell() == Monster.NO_TILE,
		"its burrow: its tile, else its placing's point; a sneak has none (%s, %s, %s)" % [plain.burrow_cell(), pointed.burrow_cell(), sneak.burrow_cell()])
	_check(plain.idle_pause == Vector2i(200, 400) and sneak.idle_pause == Monster.PATROL_PAUSE_TICKS and World.wielded(plain) == "pick",
		"its patrol pauses 20 to 40 s at its digging (%s), its pick in hand (%s); a sneak's pauses as ever" % [plain.idle_pause, World.wielded(plain)])
	plain.alert = Monster.Alert.IDLE
	plain.pose = Monster.Pose.STAND
	var work := Monster.at_work(plain, 3.0)
	var short := Monster.at_work(plain, 2.9)
	plain.alert = Monster.Alert.FIGHTING
	var fighting := Monster.at_work(plain, 10.0)
	plain.alert = Monster.Alert.SUSPICIOUS
	var wary := Monster.at_work(plain, 10.0)
	plain.alert = Monster.Alert.IDLE
	plain.pose = Monster.Pose.SIT
	var sitting := Monster.at_work(plain, 10.0)
	plain.pose = Monster.Pose.STAND
	plain.tile = Vector2i(3, 6)  # Three off its burrow: still by it (read only: no world move).
	var near := Monster.at_work(plain, 10.0)
	plain.tile = Vector2i(3, 5)  # Four off: on its way home.
	var far := Monster.at_work(plain, 10.0)
	plain.tile = Vector2i(3, 9)
	plain.hp = 0
	var down := Monster.at_work(plain, 10.0)
	plain.hp = plain.max_hp
	sneak.alert = Monster.Alert.IDLE
	_check(work and not short and not fighting and not wary and not sitting and near and not far and not down and not Monster.at_work(sneak, 10.0),
		"at work: still 3 s, IDLE, standing, within 3 of its burrow; not at 2.9 s, fighting, wary, sitting, 4 off, down, nor a sneak (%s)"
			% [[work, short, fighting, wary, sitting, near, far, down]])
	plain.acts = false
	plain.last_step_tick = World.tick
	var still0 := plain.still_s()
	for i in 5:
		World.step()
	_check(is_equal_approx(still0, 0.0) and is_equal_approx(plain.still_s(), 0.5), "still_s: 0 as it steps, 0.5 five ticks after (%.2f, %.2f)" % [still0, plain.still_s()])
	# Its stab told: stay and be struck; step off and be clear.
	for case: String in ["stays", "steps"]:
		e = _build(rows)
		player = e["P"][0]
		player.protected = false
		player.max_hp = 1000
		player.hp = 1000
		var digger := _live_digger(Vector2i(13, 5))
		digger.acts = false
		digger.next_attack_tick = 0
		var her := World.struck_cell(player)
		_check(World.try_wind_up(digger, player, digger.lead_ticks), "%s: its stab begins" % case)
		var tell := int(digger.wind_up.get("tell", 0))
		var shown: Dictionary = World.telegraphs().get(tell, {})
		var cells: Array[Vector2i] = []
		for c: Array in shown.get("cells", []):
			cells.append(Vector2i(int(c[0]), int(c[1])))
		_check(tell > 0 and cells == [her] and str(shown.get("kind", "")) == "stab" and int(shown.get("lands_tick", 0)) - int(shown.get("from_tick", 0)) == 10,
			"%s: her cell told as it begins, a stab, 10 ticks (%s, %s)" % [case, cells, shown])
		if case == "steps":
			Walk.step(player, Vector2i(0, 1), 5)
		_damage_log.clear()
		for i in 14:
			World.step()
		var struck := 0
		for d: Dictionary in _damage_log:
			if d["entity"] == player and d["source"] == digger:
				struck += int(d["amount"])
		_check(not World._telegraphs.has(tell) and ((struck > 0) if case == "stays" else (struck == 0)),
			"%s: the tell over as it lands; %s (%d)" % [case, "on it, struck" if case == "stays" else "off it, clear", struck])
	# Hurt to its flee_below: to its burrow, a while there, back at her; hurt again, it fights on.
	e = _build(rows)
	player = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var runner := _live_digger(Vector2i(11, 5), {"mode": "patrol", "point": Vector2i(5, 5)})
	runner.temper = Monster.Temper.CAUTIOUS
	runner.hp = 8  # Under a third of its 28.
	var burrow := runner.burrow_cell()
	var fled := -1
	var last_at := runner.tile
	var gone := -1
	for i in 200:
		World.step()
		if fled < 0 and runner.alert == Monster.Alert.FLEEING:
			fled = i
		if not runner.spawned:
			gone = i
			break
		last_at = runner.tile
	_check(fled >= 0 and gone > fled and World.distance(last_at, burrow) <= 1,
		"hurt, it runs to its burrow (fled at %d) and, she out of reach, goes to ground there (gone at %d, last at %s; 989 amended (b))" % [fled, gone, last_at])
	DayNight.reset()
	Monster.idling = true


## How a fight ends (989 amended; combat's design (a) to (e), the
## coordinator's call): (a) a foe with no place to run fights on to the
## death; a pack member runs from nobody while its pack lives; (b) a digger
## at its burrow turns at bay on a foe within reach of it, and at its burrow
## already never runs; (c) caught as it runs, by a blow or a foe beside it
## CAUGHT_TICKS, it turns at bay; (d) a wanderer driven off runs from nobody
## and strikes nobody; (e) a lone coward does not break at the sight of two
## foes until hurt; and a fight to the death at one tent leaves a camp member
## beyond the call's reach asleep (the coordinator's bound, Jeff's "spread
## out as so not to aggro the entire camp").
func _test_fight_endings() -> void:
	print("%s== how a fight ends (989 amended): a place to run to, at bay, caught, driven off, the lone coward ==" % char(10))
	var was_idling := Monster.idling
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(30)]
	for y in 11:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	rows[5] = rows[5].substr(0, 12) + "P" + rows[5].substr(13)
	var fresh := func() -> Player:
		var e := _build(rows)
		World.outdoor = true
		var her: Player = e["P"][0]
		her.protected = false
		her.max_hp = 1000
		her.hp = 1000
		return her
	var newcomer := func(name: String, at: Vector2i) -> Player:
		var body := EntityFactory.build(SPECS["P"].merged({"name": name, "tile": at})) as Player
		_room.add_child(body)
		World.spawn(body, at)
		body.protected = false
		body.max_hp = 1000
		body.hp = 1000
		return body
	var monster := func(letter: String, name: String, at: Vector2i) -> Monster:
		var body := EntityFactory.build(SPECS[letter].merged({"name": name, "tile": at})) as Monster
		_room.add_child(body)
		World.spawn(body, at)
		return body
	var fled_in := func(body: Monster, ticks: int) -> bool:
		var fled := false
		for i in ticks:
			World.step()
			fled = fled or (body.spawned and body.alert == Monster.Alert.FLEEING)
		return fled
	# (a) Out of doors, with no place: hurt beside her, it fights on.
	var player: Player = fresh.call()
	var imp: Monster = monster.call("i", "Imp989a", Vector2i(11, 5))
	imp.temper = Monster.Temper.CAUTIOUS
	imp.hp = 2
	var ran: bool = fled_in.call(imp, 60)
	_check(not ran and imp._at_bay and (not imp.spawned or imp.target == player or imp.hp > 0),
		"(a) no place to run: hurt under its flee_below beside her, it fights on (ran: %s, at bay: %s)" % [ran, imp._at_bay])
	# (a) A pack member runs from nobody while its pack lives.
	player = fresh.call()
	var first: Monster = monster.call("i", "Imp989p1", Vector2i(11, 5))
	var second: Monster = monster.call("i", "Imp989p2", Vector2i(11, 7))
	for body: Monster in [first, second]:
		body.pack_id = "t989"
		body.temper = Monster.Temper.CAUTIOUS
	first.hp = 2
	first.target = player
	_check(first._pack_alive() > 0 and not first._breaks(), "(a) a pack member hurt with its pack alive does not run (its pack is its place)")
	# (b) A digger whose burrow is its own cell, hurt beside her: at its place, it never runs.
	player = fresh.call()
	var home_digger := _live_digger(Vector2i(11, 5))
	home_digger.temper = Monster.Temper.CAUTIOUS
	home_digger.hp = 8
	ran = fled_in.call(home_digger, 60)
	_check(not ran and home_digger._at_bay, "(b) its burrow its own cell: hurt beside her it turns at bay there, never hides (ran: %s; combat's look)" % ran)
	# (b) A newcomer within reach of its burrow as it gets there: it turns at bay on him and runs no more.
	player = fresh.call()
	var runner := _live_digger(Vector2i(11, 5), {"mode": "patrol", "point": Vector2i(5, 5)})
	runner.temper = Monster.Temper.CAUTIOUS
	runner.hp = 8
	var by_burrow: Player = null
	var at_bay_on: GridEntity = null
	for i in 200:
		World.step()
		if by_burrow == null and runner.alert == Monster.Alert.FLEEING:
			by_burrow = newcomer.call("Player989b", Vector2i(5, 7))
		if by_burrow != null and runner._at_bay and runner.alert == Monster.Alert.FIGHTING:
			at_bay_on = runner.target
			break
	ran = fled_in.call(runner, 60)
	_check(by_burrow != null and at_bay_on == by_burrow and runner.spawned and not ran and World.distance(runner.tile, Vector2i(5, 5)) <= 3,
		"(b) at its burrow with a foe within reach it turns at bay on him and runs no more (at bay on %s, at %s, ran after: %s)" % [at_bay_on, runner.tile, ran])
	# (c) Struck as it runs: it turns on who struck it.
	player = fresh.call()
	var struck := _live_digger(Vector2i(11, 5), {"mode": "patrol", "point": Vector2i(2, 10)})
	struck.temper = Monster.Temper.CAUTIOUS
	struck.hp = 8
	for i in 40:
		World.step()
		if struck.alert == Monster.Alert.FLEEING:
			break
	var was_fleeing := struck.alert == Monster.Alert.FLEEING
	World.damage(struck, 1, player, &"attack")
	_check(was_fleeing and struck.alert == Monster.Alert.FIGHTING and struck.target == player and struck._at_bay,
		"(c) struck as it runs, it turns at bay on the one who struck it (fleeing: %s, now %s)" % [was_fleeing, Monster.Alert.keys()[struck.alert]])
	# (c) A foe beside it CAUGHT_TICKS as it runs: caught.
	player = fresh.call()
	var chased := _live_digger(Vector2i(11, 5), {"mode": "patrol", "point": Vector2i(2, 10)})
	chased.temper = Monster.Temper.CAUTIOUS
	chased.hp = 8
	for i in 40:
		World.step()
		if chased.alert == Monster.Alert.FLEEING:
			break
	newcomer.call("Player989c", chased.tile + Vector2i(0, 1) if World.is_free(chased.tile + Vector2i(0, 1)) else chased.tile + Vector2i(0, -1))
	var caught_at := -1
	for i in Monster.CAUGHT_TICKS + 2:
		if chased._caught():
			caught_at = i + 1
			break
	_check(caught_at == Monster.CAUGHT_TICKS and chased.target != null and World.distance(chased.tile, chased.target.tile) <= 1 and chased.alert == Monster.Alert.FIGHTING,
		"(c) a foe beside it %d ticks as it runs: it turns at bay on him (caught at %d)" % [Monster.CAUGHT_TICKS, caught_at])
	# (d) A wanderer driven off runs from nobody and strikes nobody.
	var bank_was := Wanderers.BANK_BOAR
	Wanderers.BANK_BOAR = true
	player = fresh.call()
	var boar := EntityFactory.build(SPECS["o"].merged({"name": "Boar989", "tile": Vector2i(11, 5)})) as Animal
	_room.add_child(boar)
	World.spawn(boar, Vector2i(11, 5))
	boar.wanderer = "t989"
	boar.drawn = true
	boar.drawn_to = player
	boar.hp = maxi(1, boar.max_hp / 2 - 1)
	var hp_before := player.hp
	var boar_ran := false
	var boar_targets := false
	for i in 80:
		World.step()
		boar_ran = boar_ran or boar.alert == Monster.Alert.FLEEING
		boar_targets = boar_targets or boar.target != null
	_check(not boar.drawn and boar.turned_away() and not boar_ran and not boar_targets and player.hp == hp_before,
		"(d) a wanderer driven off goes: it runs from nobody and strikes nobody (ran: %s, a target: %s, her hp %d of %d)" % [boar_ran, boar_targets, player.hp, hp_before])
	Wanderers.BANK_BOAR = bank_was
	# (e) A lone coward at the sight of two: it stands till it is hurt.
	player = fresh.call()
	var second_player: Player = newcomer.call("Player989e", Vector2i(13, 7))
	var coward: Monster = monster.call("i", "Imp989e", Vector2i(9, 5))
	coward.temper = Monster.Temper.COWARDLY
	coward.flee_below = {}
	coward.hp = coward.max_hp
	coward.target = player
	var whole := coward._should_flee()
	coward.hp = coward.max_hp - 1
	var hurt := coward._should_flee()
	_check(not whole and hurt, "(e) a lone coward does not break at the sight of two foes; once hurt it does (whole %s, hurt %s)" % [whole, hurt])
	# The camp's bound: a fight to the death at one tent; a mate beyond the call's reach stays asleep.
	player = fresh.call()
	var fighter: Monster = monster.call("i", "Imp989t1", Vector2i(11, 5))
	var sleeper: Monster = monster.call("i", "Imp989t2", Vector2i(27, 10))
	fighter.temper = Monster.Temper.CAUTIOUS
	fighter.hp = 3
	sleeper.sight_range = 0
	var woke := false
	for i in 80:
		World.step()
		woke = woke or sleeper.alert != Monster.Alert.IDLE
	_check(World.distance(fighter.tile, sleeper.tile) > Senses.NOISE_CALL and not woke and fighter._at_bay,
		"a fight to the death at one tent leaves a mate %d cells off, beyond the call's %d, asleep (woke: %s)" % [World.distance(Vector2i(11, 5), sleeper.tile), Senses.NOISE_CALL, woke])
	Monster.idling = was_idling
	DayNight.reset()


## His lunge strikes only who its told line shows (780 amended (23), the
## coordinator's ruling: step off the red and you're clear): a player who
## steps one cell off the line before it lands takes nothing from it though
## his run ends beside her, and he pants all the same (the missed lunge the
## reader's opening); one left on it is bitten and dragged toward his pack.
func _test_old_wolf_lunge_line() -> void:
	print("%s== the old grey's lunge: off its told line you're clear; on it you're bitten and dragged ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for case: String in ["on", "beside"]:
		var rows: Array[String] = ["#".repeat(20)]
		for y in 11:
			rows.append("#" + ".".repeat(18) + "#")
		rows.append("#".repeat(20))
		rows[5] = rows[5].substr(0, 10) + "P" + rows[5].substr(11)
		var e := _build(rows)
		var player: GridEntity = e["P"][0]
		player.protected = false
		player.max_hp = 1000
		player.hp = 1000
		var grey := _live_grey(Vector2i(7, 5))
		var mate_spec := Level._spec_for("monster_wolf", Level.MONSTER_TYPES)
		mate_spec["name"] = "Mate"
		mate_spec["tile"] = Vector2i(10, 10)
		var mate := EntityFactory.build(mate_spec) as Monster
		_room.add_child(mate)
		World.spawn(mate, Vector2i(10, 10))
		mate.acts = false  # His one mate stands off: a drag's way, and no howl (that takes two).
		grey.target = player
		grey.sight_range = 12
		grey._next_spring = 0
		_damage_log.clear()
		var told: Array[Vector2i] = []
		for i in 60:
			World.step()
			if str(grey._move.get("move", "")) == "lunge":
				var shown: Dictionary = World.telegraphs().get(int(grey._move["telegraph"]), {})
				for c: Array in shown.get("cells", []):
					told.append(Vector2i(int(c[0]), int(c[1])))
				break
		_check(not told.is_empty() and player.tile in told, "%s: he tells his lunge at her (%s)" % [case, told])
		if case == "beside":
			var aside := Vector2i(0, 1) if not player.tile + Vector2i(0, 1) in told else Vector2i(0, -1)
			for i in 6:
				if World.try_move(player, aside):
					break
				World.step()
			_check(not World.struck_cell(player) in told, "beside: she stands one cell off his line, at %s" % player.tile)
		var before := player.tile
		var panted := false
		for i in 40:
			World.step()
			if str(grey._move.get("move", "")) == "pant":
				panted = true
				break
		var bit := 0
		for d: Dictionary in _damage_log:
			if d["entity"] == player and d["source"] == grey:
				bit += int(d["amount"])
		if case == "on":
			_check(bit > 0 and World.distance(player.tile, mate.tile) < World.distance(before, mate.tile),
				"on his line she's bitten (%d) and dragged toward his mate (%s to %s)" % [bit, before, player.tile])
		else:
			_check(bit == 0 and World.distance(grey.tile, player.tile) <= 1,
				"one cell off it she takes nothing (%d), though his run ends beside her" % bit)
		_check(panted, "%s: his lunge ends in his pant, landed or not" % case)
	DayNight.reset()
	Monster.idling = true


## The old grey alone on one player, fought to the end (780 amended (35), the
## coordinator's ruling: the 2-minute rate model it replaces measured a winded
## player, her sword striking faster than her stamina's 10-tick pause, over a
## time no fight reaches). The live body as the server lays him (_live_grey,
## his roll asserted), her 20 hp counted down by his harm, 32 fixed starts in a
## 20x13 room (her cell, his 4-7 off, both facings, her first move 0-8 ticks
## late) for each bot with fists, a dagger and a sword: careless (walks to him
## and strikes, never reads the red), chaser (clicks him from where she is and
## is walked in, as the game's client does) and reader (careless, but steps off
## a red cell GREY_REACT ticks after it lies on her), as combat's yard harness
## plays them. The whole table prints every run (won, fell, both down, harm, of
## it told), so a tuner sees what moved while it passes. It asserts what the
## design means and the table holds (the coordinator's rulings, 2026-11-14 and,
## with his bite told at a 7-tick lead, 2026-11-15): with fists the reader
## takes at least GREY_READ_SAVES less harm a fight than the careless one and
## wins at least GREY_READ_WINS more of the starts; with the sword (her own
## wind-up holds her under a told bite, the sword's, not the tell's) and the
## dagger (since 923's dagger, 2 ticks, trades at a sword's rate: a careless
## dagger wins 30 of 32, the reader can win no more; the coordinator's ruling
## (a), 11-16) no more than the careless one plus GREY_HARM_SLACK; careless fists win at most
## GREY_FISTS_WINS and a careless sword GREY_SWORD_WINS; and the careless one's
## harm stays within GREY_CARELESS_DRIFT of GREY_MAIN_CARELESS, main's table
## before the bite was told, with every weapon: he stays as dangerous to a
## player who doesn't read him. Under the players who do not read (780 amended
## (37)), each wins at least its GREY_UNREAD_FLOORS, re-set by this change to six
## under its own lead-7 figure.
const GREY_STARTS := 32
## Of GREY_STARTS: at lead 7 careless sword 28, chaser sword 29 (the same each run); six under each
## (780 amended (37): main's 22 and 26 under its untold bite's 27 and 32). A change that sets the
## table again re-sets each to six under its own figure.
const GREY_UNREAD_FLOORS := {"careless sword": 22, "chaser sword": 23}
const GREY_HARM_SLACK := 0.5  # Hp a fight (the sword, the dagger).
const GREY_READ_SAVES := 4.0  # Hp a fight (fists): at lead 7, 4.07.
const GREY_READ_WINS := 4  # Of GREY_STARTS (fists): at lead 7, +23.
const GREY_FISTS_WINS := 4  # Of GREY_STARTS: at lead 7, 3.
const GREY_SWORD_WINS := [24, 30]  # Of GREY_STARTS: at lead 7, 28.
const GREY_CARELESS_DRIFT := 1.0  # Hp a fight: at lead 7, -0.06, -0.25, 0.00.
## Main's careless harm a fight on 29451d8cd, his bite untold (6-tick lead): won 2, 4, 27 of 32;
## the dagger's re-set by 923 to its own figure at 2 ticks (16.69, won 30 of 32; main's 19.75 before).
const GREY_MAIN_CARELESS := {"fists": 19.69, "dagger": 16.69, "sword": 14.34}
const GREY_REACT := 6  # A person's reaction to the red, ticks (the harness's DF_REACT).
const GREY_HER_HP := 20
const GREY_MAX_TICKS := 900


func _test_old_wolf_fights() -> void:
	print("%s== the old grey alone on one player, fought to the end: the reader does better than the careless; careless fists lose ==" % char(10))
	var began := Time.get_ticks_msec()
	Monster.idling = false
	DayNight.set_hour(12.0)
	var row: Dictionary = Monster.kinds()["old_wolf"]
	_check(int(row["body"]["attack_ticks"]) == 30 and int(row["body"]["attack_damage"]) == 5 and int(row["fight"]["lead_ticks"]) == 7,
		"his bite slow and told: 5 a bite (780 amended (33)), a 7-tick lead, its cell told, one each 3 s (the coordinator's rulings)")
	_check(int(row["moves"]["spring"]["damage"]) == 8,
		"his told lunge hurts more than his bite: 8 (780 amended (34)), against 5 (%d)" % int(row["moves"]["spring"]["damage"]))
	var table := {}
	var rolled := false
	for bot: String in ["careless", "chaser", "reader"]:
		for weapon: String in ["fists", "dagger", "sword"]:
			var acc := {"won": 0, "fell": 0, "both": 0, "timed": 0, "harm": 0, "told": 0, "won_t": 0, "lunges": 0, "pet": 0, "pet_down": 0}
			for start in GREY_STARTS:
				var out := _grey_fight(bot, weapon, start, not rolled)
				rolled = true
				for k: String in out:
					acc[k] = int(acc[k]) + int(out[k])
			table["%s %s" % [bot, weapon]] = acc
			var f := float(GREY_STARTS)
			print("  %s, %s: won %d/%d (in %.1f s), fell %d, both down %d, timed out %d; harm %.2f of %d a fight (%.2f of it from told lunges; %.2f lunges)" % [
				bot, weapon, acc["won"], GREY_STARTS, float(acc["won_t"]) / 10.0 / maxf(1.0, float(acc["won"])), acc["fell"], acc["both"], acc["timed"],
				float(acc["harm"]) / f, GREY_HER_HP, float(acc["told"]) / f, float(acc["lunges"]) / f])
	for weapon: String in ["fists", "dagger", "sword"]:
		var careless: Dictionary = table["careless " + weapon]
		var reader: Dictionary = table["reader " + weapon]
		var r_harm := float(reader["harm"]) / GREY_STARTS
		var c_harm := float(careless["harm"]) / GREY_STARTS
		if weapon == "sword" or weapon == "dagger":
			var harm_ok := r_harm <= c_harm + GREY_HARM_SLACK
			_check(harm_ok,
				"with %s the reader takes no more harm than the careless one (%.1f slack): %.2f against %.2f a fight%s" % [weapon, GREY_HARM_SLACK, r_harm, c_harm,
				"" if harm_ok else _grey_moved("reader %s harm %.2f, bound careless %.2f + %.1f" % [weapon, r_harm, c_harm, GREY_HARM_SLACK])])
		else:
			var saves_ok := r_harm <= c_harm - GREY_READ_SAVES
			_check(saves_ok,
				"with %s reading his told bite saves harm: the reader %.2f against the careless %.2f a fight (at least %.1f less)%s" % [weapon, r_harm, c_harm, GREY_READ_SAVES,
				"" if saves_ok else _grey_moved("reader %s harm %.2f, bound careless %.2f - %.1f" % [weapon, r_harm, c_harm, GREY_READ_SAVES])])
			var wins_ok := int(reader["won"]) >= int(careless["won"]) + GREY_READ_WINS
			_check(wins_ok,
				"with %s the reader wins more: %d against %d of %d (at least %d more)%s" % [weapon, reader["won"], careless["won"], GREY_STARTS, GREY_READ_WINS,
				"" if wins_ok else _grey_moved("reader %s won %d, bound careless %d + %d" % [weapon, reader["won"], careless["won"], GREY_READ_WINS])])
		var was := float(GREY_MAIN_CARELESS[weapon])
		var drift_ok := absf(c_harm - was) <= GREY_CARELESS_DRIFT
		_check(drift_ok,
			"with %s he is as dangerous to the careless one as before his bite was told: %.2f a fight against main's %.2f (within %.1f)%s" % [weapon, c_harm, was, GREY_CARELESS_DRIFT,
			"" if drift_ok else _grey_moved("careless %s harm %.2f, bound main's %.2f +- %.1f" % [weapon, c_harm, was, GREY_CARELESS_DRIFT])])
	var fists_ok := int(table["careless fists"]["won"]) <= GREY_FISTS_WINS
	_check(fists_ok,
		"careless fists all but never beat him: won %d of %d (at most %d)%s" % [table["careless fists"]["won"], GREY_STARTS, GREY_FISTS_WINS,
		"" if fists_ok else _grey_moved("careless fists won %d of %d, bound at most %d" % [table["careless fists"]["won"], GREY_STARTS, GREY_FISTS_WINS])])
	var sword_won := int(table["careless sword"]["won"])
	var sword_ok := sword_won >= int(GREY_SWORD_WINS[0]) and sword_won <= int(GREY_SWORD_WINS[1])
	_check(sword_ok,
		"a careless sword wins as before: %d of %d (%d to %d)%s" % [sword_won, GREY_STARTS, GREY_SWORD_WINS[0], GREY_SWORD_WINS[1],
		"" if sword_ok else _grey_moved("careless sword won %d of %d, bound %d to %d" % [sword_won, GREY_STARTS, GREY_SWORD_WINS[0], GREY_SWORD_WINS[1]])])
	for cell: String in GREY_UNREAD_FLOORS:
		var won := int(table[cell]["won"])
		var floor_at := int(GREY_UNREAD_FLOORS[cell])
		_check(won >= floor_at,
			"a player who does not read still beats him with a sword: %s won %d of %d (at least %d)%s" % [cell, won, GREY_STARTS, floor_at,
			"" if won >= floor_at else _grey_moved("%s won %d of %d, floor %d" % [cell, won, GREY_STARTS, floor_at])])
	_grey_alone = table
	print("  (the table's %d fights in %d ms)" % [GREY_STARTS * 9, Time.get_ticks_msec() - began])
	DayNight.reset()
	Monster.idling = true


## A dagger foe's blow is its row's own, not the item's (the coordinator's
## ruling, package "Rolf's small blades", 2026-11-16: the dagger's speed may
## change for players and companions; no foe's blow changes with it). Each row
## that wields a dagger (sneak, robber, bandit) carries "blows" with today's
## dagger verb; with the item's speed set to 0.4 its pace stays as it was
## (World.attack_ticks_of 7 for a bandit of attack_ticks 12, 5 for a sneak's 9
## and a robber's 8), where a body with no entry reads the new speed; and a
## bandit leading by nothing (lead_ticks 0) lands every 7 ticks, not 5.
func _test_dagger_foes_pace() -> void:
	print("%s== a dagger foe's blow is its row's own: the dagger's speed at 0.4 leaves its pace as it was ==" % char(10))
	Monster.idling = false
	# The entries hold the dagger's verb as it was when they were written (603 amended (10)), as numbers: the item's
	# own may move (combat's small blades) and they must not move with it.
	var verb := {"kind": "backstab", "behind": 2.0, "speed": 0.6, "damage": 0.5}
	var item_speed := float(Items.verb_of("dagger").get("speed", 0.6))  # Put back as it was, at the end.
	Items.set_verb("dagger", "speed", 0.6)
	var rows: Array[String] = ["#".repeat(16)]
	for y in 7:
		rows.append("#" + ".".repeat(14) + "#")
	rows.append("#".repeat(16))
	rows[4] = rows[4].substr(0, 8) + "P" + rows[4].substr(9)
	var e := _build(rows)
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var bases := {"bandit": 12, "sneak": 9, "robber": 8}
	var foes := {}
	var at := 2
	for kind: String in bases:
		var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)
		spec["name"] = "Pace_" + kind
		spec["tile"] = Vector2i(at, 1)
		Level.arm(spec)
		var foe := EntityFactory.build(spec) as Monster
		_room.add_child(foe)
		World.spawn(foe, Vector2i(at, 1))
		foe.acts = false
		foe.attack_ticks = int(bases[kind])
		foes[kind] = foe
		at += 3
	var bare_spec := Level._spec_for("monster_bandit", Level.MONSTER_TYPES)  # A bandit with its entry taken away: the item's own verb.
	bare_spec["name"] = "Pace_bare"
	bare_spec["tile"] = Vector2i(12, 6)
	Level.arm(bare_spec)
	var bare := EntityFactory.build(bare_spec) as Monster
	_room.add_child(bare)
	World.spawn(bare, Vector2i(12, 6))
	bare.acts = false
	bare.blows = {}
	bare.attack_ticks = 12
	var own := {}
	var today := {}
	for kind: String in foes:
		var theirs: Dictionary = World.blow_verb(foes[kind])
		own[kind] = theirs.get("kind") == verb.get("kind") and is_equal_approx(float(theirs.get("behind", 0.0)), float(verb.get("behind", -1.0))) \
				and is_equal_approx(float(theirs.get("speed", 0.0)), float(verb.get("speed", -1.0))) and is_equal_approx(float(theirs.get("damage", 0.0)), float(verb.get("damage", -1.0)))
		today[kind] = World.attack_ticks_of(foes[kind])
	_check(own.values().all(func(b: bool) -> bool: return b) and World.wielded(foes["bandit"]) == "dagger",
		"each dagger row's blow is its own entry, the dagger's verb of 603 amended (10) whole: backstab, behind 2.0, speed 0.6, damage 0.5 (%s)" % [own])
	_check(today == {"bandit": 7, "sneak": 5, "robber": 5}, "the dagger at 0.6: attack_ticks_of bandit 7, sneak 5, robber 5 (%s)" % [today])
	var bare_today := World.attack_ticks_of(bare)
	Items.set_verb("dagger", "speed", 0.4)
	var later := {}
	for kind: String in foes:
		later[kind] = World.attack_ticks_of(foes[kind])
	var bare_later := World.attack_ticks_of(bare)
	_check(later == {"bandit": 7, "sneak": 5, "robber": 5}, "the dagger at 0.4: bandit 7, sneak 5, robber 5 still (%s)" % [later])
	_check(World.wielded(bare) == "dagger" and bare_today == 7 and bare_later == 5,
		"a bandit with no entry reads the item's speed: 7 at 0.6, 5 at 0.4 (%d, %d; holds %s)" % [bare_today, bare_later, World.wielded(bare)])
	# The one cadence that moves: a bandit leading by nothing lands every attack_ticks_of.
	e = _build(rows)
	player = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var spec := Level._spec_for("monster_bandit", Level.MONSTER_TYPES)
	spec["name"] = "Pace_lead0"
	spec["tile"] = player.tile + Vector2i(-1, 0)
	Level.arm(spec)
	var bandit := EntityFactory.build(spec) as Monster
	_room.add_child(bandit)
	World.spawn(bandit, player.tile + Vector2i(-1, 0))
	bandit.attack_ticks = 12
	bandit.lead_ticks = 0
	bandit.sight_range = 7
	bandit.facing = Vector2i(1, 0)
	bandit.next_attack_tick = 0
	_damage_log.clear()
	for i in 120:
		World.step()
	var lands: Array[int] = []
	for d: Dictionary in _damage_log:
		if d["entity"] == player and d["source"] == bandit and (lands.is_empty() or lands[-1] != int(d["tick"])):
			lands.append(int(d["tick"]))
	var gaps: Array[int] = []
	for i in range(1, lands.size()):
		gaps.append(lands[i] - lands[i - 1])
	Items.set_verb("dagger", "speed", item_speed)
	_check(gaps.size() >= 3 and gaps.all(func(g: int) -> bool: return g == 7),
		"the dagger at 0.4, a bandit at lead 0 lands every 7 ticks (lands %s, gaps %s)" % [lands, gaps])
	Monster.idling = true


## The old grey's table with her companion along (780 amended (38), the
## coordinator's rulings (a), 2026-11-16, on the live body, the one players
## meet): the same 32 starts, the careless one and the reader with fists, a
## dagger and a sword, Rhea (20 hp) a cell off her. Per weapon the player
## with her along takes less harm a fight than alone (_test_old_wolf_fights'
## table). Nothing is asserted of her harm: every blow of his is told and she
## dodges each (663 amended (2)), which the coordinator takes to companions to
## bound; whoever bounds her dodge sees what moved here. Along, main 7009f0bea
## untold (lead 6) -> told (lead 7), fists / dagger / sword:
##   her companion's harm a fight: careless 5.47 / 5.94 / 5.16 -> 0.00 / 0.00 / 0.16;
##     reader 6.41 / 6.09 / 5.31 -> 0.00 / 0.00 / 0.00
##   the player's harm along: careless 7.56 / 7.00 / 4.31 -> 6.88 / 6.72 / 4.41;
##     reader 5.78 / 5.63 / 4.22 -> 3.44 / 3.38 / 3.38
##   won along: 32 of 32 every row, both (main's already)
##   the player alone: careless 19.69 / 19.75 / 14.34 -> 19.63 / 19.50 / 14.81;
##     reader 18.59 / 19.22 / 14.25 -> 15.56 / 15.09 / 13.50
var _grey_alone := {}


func _test_old_wolf_fights_along() -> void:
	print("%s== the old grey on one player, her companion along: the player takes less than alone ==" % char(10))
	var began := Time.get_ticks_msec()
	Monster.idling = false
	DayNight.set_hour(12.0)
	_check(not _grey_alone.is_empty(), "the alone table ran first (_test_old_wolf_fights)")
	var along := {}
	for bot: String in ["careless", "reader"]:
		for weapon: String in ["fists", "dagger", "sword"]:
			var acc := {"won": 0, "fell": 0, "both": 0, "timed": 0, "harm": 0, "told": 0, "won_t": 0, "lunges": 0, "pet": 0, "pet_down": 0}
			for start in GREY_STARTS:
				var out := _grey_fight(bot, weapon, start, false, true)
				for k: String in out:
					acc[k] = int(acc[k]) + int(out[k])
			along["%s %s" % [bot, weapon]] = acc
			var f := float(GREY_STARTS)
			print("  along, %s, %s: won %d/%d, fell %d; her harm %.2f a fight; her companion's %.2f, down %d" % [bot, weapon, acc["won"], GREY_STARTS, acc["fell"],
				float(acc["harm"]) / f, float(acc["pet"]) / f, acc["pet_down"]])
	if not _grey_alone.is_empty():
		for weapon: String in ["fists", "dagger", "sword"]:
			for bot: String in ["careless", "reader"]:
				var cell := "%s %s" % [bot, weapon]
				var with_her := float(along[cell]["harm"]) / GREY_STARTS
				var alone := float(_grey_alone[cell]["harm"]) / GREY_STARTS
				var less_ok := with_her < alone
				_check(less_ok, "%s: with her companion along the player takes less than alone: %.2f against %.2f a fight%s" % [cell, with_her, alone,
					"" if less_ok else _grey_moved("%s along, the player's harm %.2f, bound under alone %.2f" % [cell, with_her, alone])])
	print("  (the along rows' %d fights in %d ms)" % [GREY_STARTS * 6, Time.get_ticks_msec() - began])
	DayNight.reset()
	Monster.idling = true


## The words a failed grey assert ends with (the coordinator's, 11-14): which
## cell, its figure and bound, and what to do. A bound is changed only by
## enemy-ai on the coordinator's ruling, with the table before and after.
func _grey_moved(cell: String) -> String:
	return " [fight balance moved: %s. The take that changed combat or a foe sends the printed table above to enemy-ai and the coordinator; do not loosen the bound]" % cell


## One fight of the old grey's table: [param bot] with [param weapon] from
## start [param start] (seeded), to his fall, her 20th hp of harm, or 90 s;
## [param along], her companion beside her ("pet": his harm to the companion).
func _grey_fight(bot: String, weapon: String, start: int, check_roll: bool, along := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + start
	seed(3000 + start)
	var her := Vector2i(rng.randi_range(5, 16), rng.randi_range(4, 10))
	var his := her + Vector2i(4, 0)
	for i in 40:
		var a := rng.randf() * TAU
		var d := float(rng.randi_range(4, 7))
		var c := Vector2i(clampi(her.x + roundi(cos(a) * d), 1, 20), clampi(her.y + roundi(sin(a) * d), 1, 13))
		if c != her and World.distance(her, c) >= 4:
			his = c
			break
	var hold := rng.randi_range(0, 8)
	var rows: Array[String] = []
	for y in 15:
		rows.append("#".repeat(22) if y == 0 or y == 14 else "#" + ".".repeat(20) + "#")
	rows[her.y] = rows[her.y].substr(0, her.x) + "P" + rows[her.y].substr(her.x + 1)
	var e := _build(rows)
	World.load_combat_rules(FileAccess.get_file_as_string(World.COMBAT_RULES))
	var player: GridEntity = e["P"][0]
	var grey := _live_grey(his)
	var pet: Companion = null
	if along:
		pet = EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Rhea", "props": {"max_hp": 20}}) as Companion
		_room.add_child(pet)
		World.spawn(pet, her + Vector2i(-1, 0))
		pet.keeper = player
	if check_roll:
		_check(World.attack_ticks_of(grey) == 31 and absf(grey.boldness - 0.75) < 0.005 and grey.reaction_ticks == 5,
			"his roll as the server lays him (%s): attack_ticks 31 (his row's 30, rolled), boldness 0.75, reaction 5 (%d, %.3f, %d)" % [
			grey.name, World.attack_ticks_of(grey), grey.boldness, grey.reaction_ticks])
	player.protected = false
	player.max_hp = 99999
	player.hp = 99999
	player.facing = World.DIRECTIONS[rng.randi_range(0, 3)]
	if weapon != "fists":
		World.put_item(player, player, Player.RIGHT_HAND, World.items.mint(weapon, "built"))
	grey.acts = true
	grey.sight_range = 14
	grey.target = player
	grey.facing = World.DIRECTIONS[rng.randi_range(0, 3)]
	var harm := 0
	var told := 0
	var lunges := 0
	var pet_harm := 0
	var was := ""
	var red_since := -1
	var t := 0
	while t < GREY_MAX_TICKS:
		if World.tick >= hold:
			red_since = _grey_drive(bot, player, grey, red_since)
		var n0 := _damage_log.size()
		var t0 := World.tick
		World.step()
		t += 1
		var move := str(grey._move.get("move", ""))
		var lunge_landed := move == "pant" and int(grey._move.get("from", -1)) >= t0
		for k in range(n0, _damage_log.size()):
			var d: Dictionary = _damage_log[k]
			if along and d["entity"] == pet and d["source"] == grey:
				pet_harm += int(d["amount"])
			if d["entity"] == player and d["source"] == grey:
				harm += int(d["amount"])
				if lunge_landed:
					told += int(d["amount"])
		if move == "lunge" and was != "lunge":
			lunges += 1
		was = move
		if harm >= GREY_HER_HP or not (World._alive(grey) and grey.hp > 0):
			break
	var down := not (World._alive(grey) and grey.hp > 0)
	var fell := harm >= GREY_HER_HP
	return {"won": 1 if down and not fell else 0, "fell": 1 if fell and not down else 0, "both": 1 if down and fell else 0,
		"timed": 1 if not down and not fell else 0, "harm": mini(harm, GREY_HER_HP), "told": mini(told, GREY_HER_HP),
		"won_t": t if down and not fell else 0, "lunges": lunges, "pet": pet_harm,
		"pet_down": 1 if along and (not is_instance_valid(pet) or pet.hp <= 0 or World.is_downed(pet)) else 0}


## Her bot's tick in the grey's table (combat's yard harness, zz_duel5's
## careless, chaser and reader): returns the tick the red first lay on her.
func _grey_drive(bot: String, player: GridEntity, grey: GridEntity, red_since: int) -> int:
	if bot == "reader":
		var red := {}
		for id: int in World._telegraphs:
			if World._telegraphs[id]["source"] == grey:
				for c: Variant in World._telegraphs[id]["data"]["cells"]:
					red[c if c is Vector2i else Vector2i(int(c[0]), int(c[1]))] = true
		var me := World.struck_cell(player)  # Where a told blow takes her (810).
		if not red.has(me):
			red_since = -1
		elif red_since < 0:
			red_since = World.tick
		if red.has(me) and player.wind_up.is_empty() and World.tick - red_since >= GREY_REACT:
			for way: Vector2i in World.DIRECTIONS:
				var c: Vector2i = me + way
				if not red.has(c) and World.is_walkable(c) and not World._occupancy.has(c):
					player.action_order = GridEntity.Order.NONE
					Walk.toward(player, c)
					return red_since
	if not player.wind_up.is_empty():
		return red_since
	if bot == "chaser":
		# A click on him from wherever she is; her client walks her in, stopped
		# at 0.85 of her weapon's span or once a blow has halted her in reach.
		if player.action_order == GridEntity.Order.NONE or player.action_target != grey:
			World.command_attack(player, grey)
		var at: Vector2 = player.free_pos
		var verb := World.blow_verb(player)
		var halted: bool = player.free_halt_until > World.tick and World._body_reach(at, World.body_centre(grey), player, grey, verb)
		if halted or World._body_reach(at, World.body_centre(grey), player, grey, verb, -(1.0 - 0.85) * World.span_of(verb)):
			return red_since
		var path: Array = World.walk_path(player.tile, grey.tile, player)
		var next: Vector2 = Vector2(path[0]) if not path.is_empty() else Vector2(grey.tile)
		var way := next - at
		if way.length() > 0.0001:
			var speed := 1.0 / World.step_ticks(player, World._free_axis(way))
			World.free_input(player, way / maxf(way.length(), speed), World.TICK_DT)
		return red_since
	if not World.in_reach(player, grey, false):
		var best := Vector2i(-1, -1)
		var bd := 999
		for way: Vector2i in World.DIRECTIONS:
			var c: Vector2i = grey.tile + way
			if not World.is_walkable(c) or (World._occupancy.has(c) and World._occupancy[c] != player):
				continue
			var d := World.distance(player.tile, c)
			if d < bd:
				bd = d
				best = c
		if best != Vector2i(-1, -1):
			Walk.toward(player, best)
		return red_since
	if player.action_order == GridEntity.Order.NONE:
		World.command_attack(player, grey)
	return red_since


## His harm per minute alone on one player (the coordinator, for his
## unshelve), 2 minutes each in the open: held still; circling him 1-2 off;
## a reader stepping off every told line and striking him when beside; and
## one missing every 2nd told line, held still through it; and a reader who
## also steps out of his bite's wind-up. Every blow of his that hurts is told:
## the reader takes no charge, the still and the missing ones do, and one who
## answers his bite too takes nothing. On his live body, laid and named as
## Apex._lay lays him (his name seeds his roll; asserted), his told run
## stopped at its told end (780 amended (27)). Rates printed for the tuning
## (today: still 75 hp/min, circling 12, reader 24, every 2nd missed 48,
## answering 0).
func _test_boar_king_rates() -> void:
	print("%s== the boar king's harm per minute, alone on one player: told charges read are never struck ==" % char(10))
	var rate := {}
	Monster.idling = false
	DayNight.set_hour(12.0)
	var arena: Array[String] = ["#".repeat(46)]
	for y in 25:
		arena.append("#" + ".".repeat(44) + "#")
	arena.append("#".repeat(46))
	for cfg: Array in [[int(Monster.kinds()["boar_king"]["body"]["attack_damage"]), int(BoarKing.CHARGE["every"]), "today"]]:
		for mode: String in ["still", "circling", "reader", "miss2", "answers"]:
			var rows := arena.duplicate()
			rows[13] = rows[13].substr(0, 23) + "P" + rows[13].substr(24)
			var e := _build(rows)
			var kspec := Level._spec_for("monster_boar_king", Level.MONSTER_TYPES)
			kspec["name"] = ("Apex_" + "boar_king").validate_node_name()  # As Apex._lay names him: his name seeds his roll.
			kspec["tile"] = Vector2i(18, 13)
			Level.arm(kspec)
			var king := EntityFactory.build(kspec) as BoarKing
			_room.add_child(king)
			World.spawn(king, Vector2i(18, 13))
			if mode == "still":
				_check(World.attack_ticks_of(king) == 28 and absf(king.boldness - 0.73) < 0.005 and king.reaction_ticks == 6,
					"his roll as the server lays him (%s): attack_ticks 28, boldness 0.73, reaction 6 (%d, %.3f, %d)" % [
					king.name, World.attack_ticks_of(king), king.boldness, king.reaction_ticks])
			var player: GridEntity = e["P"][0]
			player.protected = false
			player.max_hp = 1000
			player.hp = 1000
			king.max_hp = 100000
			king.hp = 100000
			king.sight_range = 12
			king.attack_damage = int(cfg[0])
			king.charge["every"] = int(cfg[1])
			king.target = player
			_damage_log.clear()
			var tells := 0
			var was := ""
			var bites := 0
			var bite_hp := 0
			var hits := 0
			var hit_hp := 0
			var spin := 1
			var reader_next := 0
			var leads_answered := 0
			var ignoring := false
			var strikes := 0
			var ticks := 1200
			for i in ticks:
				var before := str(king._move.get("move", ""))
				if mode == "answers" and not king._windup.is_empty() and king._windup.get("target") == player:
					# His bite's lead seen: a step out of his reach, away from him.
					if _step_clear(player, king, king.told_line, 2):
						leads_answered += 1
				elif mode == "reader" or mode == "miss2" or mode == "answers":
					# Reads every tell (miss2: every 2nd missed, held still through it): off his told line at once; else at him, striking when beside and ready.
					if player.tile in king.told_line and not ignoring:
						_step_clear(player, king, king.told_line)
					elif World.distance(player.tile, king.tile) <= 1:
						if World.tick >= reader_next:
							World.face(player, king.tile - player.tile)
							if World.try_attack(player, king):
								reader_next = World.tick + World.attack_ticks_of(player)
								strikes += 1
					elif king.told_line.is_empty() and not ignoring:
						World.try_move(player, Senses.way_toward(player.tile, king.tile))
				elif mode == "circling":
					var d := World.distance(player.tile, king.tile)
					if d > 2:
						World.try_move(player, Senses.way_toward(player.tile, king.tile))
					else:
						var v := player.tile - king.tile
						var way := Vector2i(clampi(-v.y * spin, -1, 1), clampi(v.x * spin, -1, 1))
						if not World.try_move(player, way) and World.tick >= player.next_move_tick:
							spin = -spin
				World.step()
				var move := str(king._move.get("move", ""))
				if move == "charge" and was != "charge":
					tells += 1
					ignoring = mode == "miss2" and tells % 2 == 0
				if move == "" and was == "rush" or move == "skid":
					ignoring = false
				was = move
				for dd: Dictionary in _damage_log:
					if int(dd["tick"]) != World.tick or dd["entity"] != player or dd["source"] != king:
						continue
					if before == "rush" or move == "rush" or before == "charge":
						hits += 1
						hit_hp += int(dd["amount"])
					else:
						bites += 1
						bite_hp += int(dd["amount"])
				player.hp = maxi(player.hp, 900)
			var per := 600.0 / float(ticks)
			rate[mode] = [hit_hp * per, (hit_hp + bite_hp) * per, strikes * per]
			if mode == "answers":
				print("  his bite's wind-up %d ticks; steps out of it %d" % [king.windup_ticks, leads_answered])
			print("  rate %s, %s: per minute %.1f tells, %.1f charge hits (%.1f hp), %.1f bites (%.1f hp), harm %.1f hp/min; its strikes %.1f/min" % [cfg[2], mode,
				tells * per, hits * per, hit_hp * per, bites * per, bite_hp * per, (hit_hp + bite_hp) * per, strikes * per])
	_check(rate["reader"][0] == 0.0 and rate["still"][0] > 0.0 and rate["miss2"][0] > 0.0,
		"his charge strikes only one in its told line: a reader %.0f hp/min of charge, held still %.0f, every 2nd tell missed %.0f" % [rate["reader"][0], rate["still"][0], rate["miss2"][0]])
	_check(rate["answers"][1] == 0.0 and rate["answers"][2] > 0.0,
		"his bite is answered too: one who also steps out of its %d-tick wind-up takes %.0f hp/min, striking %.0f times a minute" % [int(Monster.WINDUP_TICKS), rate["answers"][1], rate["answers"][2]])
	_check(rate["still"][1] > rate["miss2"][1] and rate["miss2"][1] > rate["reader"][1],
		"each misread costs: harm a minute held still %.0f, every 2nd tell missed %.0f, reading every one %.0f, circling %.0f" % [rate["still"][1], rate["miss2"][1], rate["reader"][1], rate["circling"][1]])
	DayNight.reset()
	Monster.idling = true


## The boar king's lair and land (780 amended (16), the switch-on): his den
## in the open boar_lair, his door to the forest, roaming grounds off its
## pads; laid with his sounder about him; out with it following; his sounder
## cleared, beaten back (apex_beaten, once), home with nobody.
func _test_boar_king_lair() -> void:
	print("
== the boar king's lair: open, his den and doors, his sounder laid with him and following, beaten back by clearing it ==")
	if not Level.playable("boar_lair"):
		print("  the boar's lair held back (Level.SHELVED): his lair's checks shelved, skipped")
		return
	Apex.clear()
	var real_row: Dictionary = Monster.kinds()["boar_king"]["lair"]
	var real := Apex._places_of("boar_king", real_row)
	var roam: Array = real.get("roam", [])
	print("  his places: den %s, lair door %s, land door %s, %d roaming grounds" % [real.get("den"), real.get("lair_door"), real.get("land_door"), roam.size()])
	_check(Level.playable("boar_lair") and Apex.rows().has("boar_king") and Apex.holds_marker({"spawn": 0, "kind": "boar_king"}, "boar_lair"),
		"the boar's lair open (out of Level.SHELVED): Apex holds the boar king, his marker in it his den")
	_check(real.get("den") == Vector2i(14, 5) and real.get("lair_door") is Vector2i and real.get("land_door") is Vector2i and roam.size() > 20
			and roam.all(func(cell: Vector2i) -> bool: return World.distance(cell, real["land_door"]) <= int(real_row["range"]) + 1),
		"his den in the lair, its door and the forest's, and %d roaming grounds within his range" % roam.size())
	var land_rows: Array[String] = ["#".repeat(40)]
	for y in 8:
		land_rows.append("#" + ".".repeat(38) + "#")
	land_rows.append("#".repeat(40))
	_build(land_rows, {}, {}, "bk_land")
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		if not World.spawn(entity, spec["tile"]):
			entity.free()
			return null
		return entity
	var land := World.zone
	World.zones[land.name] = land
	var lair := World.add_zone("bk_lair")
	World.enter(lair)
	var lair_rows: Array[String] = ["#".repeat(20)]
	for y in 8:
		lair_rows.append("#" + ".".repeat(18) + "#")
	lair_rows.append("#".repeat(20))
	World.load_terrain(Terrain.parse(Terrain.expand(lair_rows)))
	World.enter(land)
	var kinds := Monster.kinds()
	var row_was: Dictionary = kinds["boar_king"]["lair"]
	var row: Dictionary = row_was.duplicate(true)
	row["zone"] = "bk_lair"
	row["land"] = ["bk_land"]
	kinds["boar_king"]["lair"] = row
	Apex.clear()
	World.apexes.clear()
	Apex._places["boar_king"] = {"den": Vector2i(14, 4), "lair_door": Vector2i(2, 4), "land_door": Vector2i(3, 4),
			"roam": [Vector2i(30, 4)] as Array[Vector2i]}
	DayNight.set_hour(2.0)  # By night too: boars keep no hours.
	var idling_was := Monster.idling
	Monster.idling = true
	var beaten: Array = []
	var on_beaten := func(kind: String, _body: GridEntity, at: Vector2i) -> void: beaten.append([kind, at])
	World.apex_beaten.connect(on_beaten)
	var keeper := EntityFactory.build(SPECS["P"].merged({"name": "WallowKeeper"})) as Player
	_room.add_child(keeper)
	World.enter(lair)
	World.spawn(keeper, Vector2i(2, 7))
	World.enter(land)
	Apex._check("boar_king", row)
	var king := Apex.body_of("boar_king")
	var sounder: Array = Apex._escorts.get("boar_king", [])
	_check(king is BoarKing and king.zone == "bk_lair" and Apex.living_escort("boar_king") == 3
			and sounder.all(func(b: Animal) -> bool: return b.escort_lead == king and b.zone == "bk_lair" and World.distance(b.tile, king.tile) <= 3 and Apex.is_body(b)),
		"in his lair: laid at his den with his three boars about him, none ever saved")
	World.enter(lair)
	World.despawn(keeper)
	World.enter(land)
	var walker := EntityFactory.build(SPECS["P"].merged({"name": "Forager"})) as Player
	_room.add_child(walker)
	World.spawn(walker, Vector2i(37, 8))
	var rec := Apex.record("boar_king")
	rec["attacked"] = World.steps - Apex._steps(row, "venture_after_s", 2700.0)
	Apex._check("boar_king", row)
	_check(rec["state"] == "out", "left alone his while, by night as by day, he goes out (%s)" % rec["state"])
	Apex._check("boar_king", row)
	king = Apex.body_of("boar_king")
	sounder = Apex._escorts.get("boar_king", [])
	_check(king != null and king.zone == "bk_land" and Apex.living_escort("boar_king") == 3, "out of his door in his land, his sounder with him")
	for i in 150:
		World.step()
	var far := 0
	for b: Animal in sounder:
		if b.spawned:
			far = maxi(far, World.distance(b.tile, king.tile))
	_check(World.distance(king.tile, Vector2i(30, 4)) <= 10 and far <= int(Monster.kinds()["boar_king"]["escort"]["follow"]) + 3,
		"he walks out to his ground, his boars following, never bolting (%s, farthest %d)" % [king.tile, far])
	for b: Animal in sounder.duplicate():
		World.damage(b, 999)
	World.step()
	Apex._check("boar_king", row)
	_check(Apex.living_escort("boar_king") == 0 and beaten.size() == 1 and beaten[0][0] == "boar_king",
		"his sounder cleared: beaten back, apex_beaten once (%s)" % [beaten])
	for i in 700:
		World.step()
		if rec["state"] == "lair":
			break
	_check(rec["state"] == "lair" and beaten.size() == 1, "gone home to his lair (%s)" % rec["state"])
	World.apex_beaten.disconnect(on_beaten)
	World.despawn(walker)
	kinds["boar_king"]["lair"] = row_was
	Apex.clear()
	World.apexes.clear()
	World.zones.erase("bk_lair")
	World.zones.erase("bk_land")
	World.enter(land)
	Monster.idling = idling_was
	World.spawn_spec = Callable()
	DayNight.reset()


## A beast made bold at run time (Animal._settle_bold: a wolf by night)
## keeps no cautious holding back, alone (its spawn roll a cautious one's):
## bold means it comes in.
func _test_bold_comes_in() -> void:
	print("
== a wolf bold by night comes in alone: no cautious holding back ==")
	var idling_was := Monster.idling
	Monster.idling = false
	var e := _build(["##########", "#........#", "#.w...P..#", "#........#", "##########"], {"w": {"facing": Vector2i(1, 0)}})
	_outdoors("clear")
	DayNight.set_hour(1.0)
	var wolf: Animal = e["w"][0]
	var player: GridEntity = e["P"][0]
	player.max_hp = 100
	player.hp = 100
	wolf.sight_range = 8
	wolf.boldness = 0.1  # A cautious roll (wolves' temperament is cautious).
	player.protected = false
	var struck := -1
	for i in 120:
		World.step()
		if player.hp < 100:
			struck = World.tick
			break
	_check(wolf.temper == Monster.Temper.BOLD and struck >= 0, "bold by night, it comes in and strikes, alone (tick %d, temper %d, target %s)" % [struck, wolf.temper, wolf.target])
	DayNight.reset()
	_indoors()
	Monster.idling = idling_was


func _free_beside(at: Vector2i) -> Vector2i:
	for way in World.DIRECTIONS:
		if World.is_walkable(at + way) and World.is_free(at + way):
			return at + way
	return World.NO_CELL


## No lair heal while one who struck it in this fight is in its lair (780
## amended (20); the coordinator's ruling on playtest's boar king den-side
## runs: broken off the far way, out of the fight, he was whole again 30 s
## on with the player still by his den). Whole once they have all been out
## of it LAIR_HEAL_STEPS; one fresh, or downed and back, counts once they strike.
func _test_apex_heal_fighters() -> void:
	print("%s== an apex is not whole again while one who struck it stands in its lair: the great bear, the old grey (780 amended (20)) ==" % char(10))
	var idling_was := Monster.idling
	Monster.idling = true
	DayNight.set_hour(12.0)
	for kind: String in ["great_bear", "old_wolf"]:
		Apex.clear()
		var land_rows: Array[String] = ["#".repeat(40)]
		for y in 8:
			land_rows.append("#" + ".".repeat(38) + "#")
		land_rows.append("#".repeat(40))
		_build(land_rows, {}, {}, "ah_land")
		World.spawn_spec = func(spec: Dictionary) -> GridEntity:
			var entity := EntityFactory.build(spec)
			_room.add_child(entity)
			if not World.spawn(entity, spec["tile"]):
				entity.free()
				return null
			return entity
		var land := World.zone
		World.zones[land.name] = land
		var lair := World.add_zone("ah_lair")
		World.enter(lair)
		var lair_rows: Array[String] = ["#".repeat(20)]
		for y in 8:
			lair_rows.append("#" + ".".repeat(18) + "#")
		lair_rows.append("#".repeat(20))
		World.load_terrain(Terrain.parse(Terrain.expand(lair_rows)))
		World.enter(land)
		var kinds := Monster.kinds()
		var row_was: Dictionary = kinds[kind]["lair"]
		var row: Dictionary = row_was.duplicate(true)
		row["zone"] = "ah_lair"
		row["land"] = ["ah_land"]
		kinds[kind]["lair"] = row
		World.apexes.clear()
		Apex._places[kind] = {"den": Vector2i(14, 4), "lair_door": Vector2i(2, 4), "land_door": Vector2i(3, 4),
				"roam": [Vector2i(30, 4)] as Array[Vector2i]}
		var fighter := EntityFactory.build(SPECS["P"].merged({"name": "Fighter"})) as Player
		_room.add_child(fighter)
		var fresh := EntityFactory.build(SPECS["P"].merged({"name": "Fresh"})) as Player
		_room.add_child(fresh)
		World.enter(lair)
		World.spawn(fighter, Vector2i(2, 7))
		World.enter(land)
		Apex._check(kind, row)
		var body := Apex.body_of(kind)
		var rec := Apex.record(kind)
		var who := "great bear" if kind == "great_bear" else "old grey"
		if body == null:
			_check(false, "the %s laid in its lair" % who)
			kinds[kind]["lair"] = row_was
			continue
		# Struck, then 30 s with its fighter out of its sight but in its lair.
		Apex.struck(body, fighter)
		var half := roundi(body.max_hp * 0.5)
		body.hp = half
		body.target = null
		rec["attacked"] = World.steps - Apex.LAIR_HEAL_STEPS
		Apex._check(kind, row)
		_check(body.hp == half, "the %s struck, its foe out of its sight 30 s but still in its lair: not whole (%d of %d)" % [who, body.hp, body.max_hp])
		# The fighter gone, a fresh one come: whole once the fighter has been gone the while.
		World.enter(lair)
		World.despawn(fighter)
		World.spawn(fresh, Vector2i(5, 7))
		World.enter(land)
		Apex._check(kind, row)
		var soon := body.hp
		Apex._fight_seen[kind] = World.steps - Apex.LAIR_HEAL_STEPS
		Apex._check(kind, row)
		_check(soon == half and body.hp == body.max_hp,
			"its foe just gone: not yet (%d); gone the while, one who never struck it there: whole (%d of %d)" % [soon, body.hp, body.max_hp])
		# The fresh one strikes: their fight; downed and back, out of it till they strike again.
		Apex.struck(body, fresh)
		body.hp = half
		body.target = null
		rec["attacked"] = World.steps - Apex.LAIR_HEAL_STEPS
		Apex._check(kind, row)
		var fought := body.hp
		World.enter(lair)
		fresh.protected = false
		World.damage(fresh, fresh.hp + 10)
		if fresh.spawned:
			World.despawn(fresh)
		fresh.hp = fresh.max_hp
		World.spawn(fresh, Vector2i(5, 7))
		World.enter(land)
		Apex._fight_seen[kind] = World.steps - Apex.LAIR_HEAL_STEPS
		Apex._check(kind, row)
		_check(fought == half and body.hp == body.max_hp,
			"one who struck it there: not whole (%d); they fell and came back, not striking: whole (%d of %d)" % [fought, body.hp, body.max_hp])
		World.enter(lair)
		if fresh.spawned:
			World.despawn(fresh)
		World.enter(land)
		kinds[kind]["lair"] = row_was
		Apex.clear()
		World.apexes.clear()
		World.zones.erase("ah_lair")
		World.zones.erase("ah_land")
		World.enter(land)
	Monster.idling = idling_was
	World.spawn_spec = Callable()
	DayNight.reset()


## The old grey's lair and land (780 amended (15)): his den in grey_den, off
## the land's pads; laid with his escort; out with it following him; his
## escort cleared, beaten back (apex_beaten, once); those killed stay dead
## till his pack is whole again.
func _test_old_wolf_lair() -> void:
	print("\n== the old grey's lair: his den and doors, his escort laid with him and following, beaten back by clearing it, the dead staying dead ==")
	Apex.clear()
	var real_row: Dictionary = Monster.kinds()["old_wolf"]["lair"]
	var real := Apex._places_of("old_wolf", real_row)
	var roam: Array = real.get("roam", [])
	var off_pads := roam.all(func(cell: Vector2i) -> bool:
		return Vector2(cell - Vector2i(128, 0)).length() > 30.0 and Vector2(cell - Vector2i(128, 95)).length() > 30.0)
	_check(real.get("den") == Vector2i(18, 4) and real.get("lair_door") == Vector2i(4, 20) and real.get("land_door") == Vector2i(97, 33)
			and roam.size() > 20 and off_pads,
		"his den in grey_den, the doors either side, and %d roaming grounds in the foothills, all 30 off the castle's and the wilds' pads" % roam.size())
	_check(Apex.holds_marker({"spawn": 0, "kind": "old_wolf"}, "grey_den") and Level.playable("grey_den"),
		"his marker in his den is his den; the den is open (out of Level.SHELVED)")
	var land_rows: Array[String] = ["#".repeat(40)]
	for y in 8:
		land_rows.append("#" + ".".repeat(38) + "#")
	land_rows.append("#".repeat(40))
	_build(land_rows, {}, {}, "gw_land")
	World.spawn_spec = func(spec: Dictionary) -> GridEntity:
		var entity := EntityFactory.build(spec)
		_room.add_child(entity)
		if not World.spawn(entity, spec["tile"]):
			entity.free()
			return null
		return entity
	var land := World.zone
	World.zones[land.name] = land
	var lair := World.add_zone("gw_lair")
	World.enter(lair)
	var lair_rows: Array[String] = ["#".repeat(20)]
	for y in 8:
		lair_rows.append("#" + ".".repeat(18) + "#")
	lair_rows.append("#".repeat(20))
	World.load_terrain(Terrain.parse(Terrain.expand(lair_rows)))
	World.enter(land)
	var kinds := Monster.kinds()
	var row_was: Dictionary = kinds["old_wolf"]["lair"]
	var row: Dictionary = row_was.duplicate(true)
	row["zone"] = "gw_lair"
	row["land"] = ["gw_land"]
	kinds["old_wolf"]["lair"] = row
	Apex.clear()
	World.apexes.clear()
	Apex._places["old_wolf"] = {"den": Vector2i(14, 4), "lair_door": Vector2i(2, 4), "land_door": Vector2i(3, 4),
			"roam": [Vector2i(30, 4)] as Array[Vector2i]}
	DayNight.set_hour(12.0)
	var idling_was := Monster.idling
	Monster.idling = true
	var beaten: Array = []
	var on_beaten := func(kind: String, _body: GridEntity, at: Vector2i) -> void: beaten.append([kind, at])
	World.apex_beaten.connect(on_beaten)
	var keeper := EntityFactory.build(SPECS["P"].merged({"name": "DenKeeper"})) as Player
	_room.add_child(keeper)
	World.enter(lair)
	World.spawn(keeper, Vector2i(2, 7))
	World.enter(land)
	Apex._check("old_wolf", row)
	var grey := Apex.body_of("old_wolf")
	var escort: Array = Apex._escorts.get("old_wolf", [])
	_check(grey is OldWolf and grey.zone == "gw_lair" and Apex.living_escort("old_wolf") == 2
			and escort.all(func(w: Animal) -> bool: return w.escort_lead == grey and w.zone == "gw_lair" and World.distance(w.tile, grey.tile) <= 3 and Apex.is_body(w)),
		"in his lair: laid at his den with his two wolves about him, none ever saved")
	# Out: his pack with him, following.
	World.enter(lair)
	World.despawn(keeper)
	World.enter(land)
	var walker := EntityFactory.build(SPECS["P"].merged({"name": "HillWalker"})) as Player
	_room.add_child(walker)
	World.spawn(walker, Vector2i(37, 8))
	var rec := Apex.record("old_wolf")
	rec["attacked"] = World.steps - Apex._steps(row, "venture_after_s", 1800.0)
	Apex._check("old_wolf", row)
	_check(rec["state"] == "out" and not Apex._escorts.has("old_wolf"), "out unseen: gone from his lair, his pack with him")
	Apex._check("old_wolf", row)
	grey = Apex.body_of("old_wolf")
	escort = Apex._escorts.get("old_wolf", [])
	_check(grey != null and grey.zone == "gw_land" and Apex.living_escort("old_wolf") == 2, "out of his door in his land, two wolves with him")
	for i in 150:
		World.step()
	var far := 0
	for w: Animal in escort:
		far = maxi(far, World.distance(w.tile, grey.tile))
	_check(World.distance(grey.tile, Vector2i(30, 4)) <= 10 and far <= int(Monster.kinds()["old_wolf"]["escort"]["follow"]) + 3,
		"he walks out to his ground, his pack following within reach (%s, farthest %d)" % [grey.tile, far])
	# His escort cleared to one: beaten back, once.
	World.damage(escort[0], 999)
	World.step()
	_check(int(rec.get("escort_down", 0)) == 1 and Apex.living_escort("old_wolf") == 1, "one of his wolves killed: down, one lives")
	Apex._check("old_wolf", row)
	_check(beaten.size() == 1 and beaten[0][0] == "old_wolf", "his pack cleared to one: beaten back, apex_beaten once (%s)" % [beaten])
	for i in 700:
		World.step()
		if rec["state"] == "lair":
			break
	_check(rec["state"] == "lair" and beaten.size() == 1 and not Apex._escorts.has("old_wolf"), "gone into his lair, his last wolf with him (%s)" % rec["state"])
	# Back in his lair: those killed stay dead till his pack is whole again.
	World.enter(lair)
	World.spawn(keeper, Vector2i(2, 7))
	World.enter(land)
	Apex._check("old_wolf", row)
	grey = Apex.body_of("old_wolf")
	_check(grey != null and Apex.living_escort("old_wolf") == 1 and str(rec["state"]) == "lair" and grey.get("apex_goal") == Monster.NO_TILE,
		"laid in his lair with the one left, and there he waits, his wait out or not, till his pack is whole (%d)" % Apex.living_escort("old_wolf"))
	rec["attacked"] = World.steps - Apex.LAIR_HEAL_STEPS
	rec["escort_whole_at"] = World.steps
	rec["escort_fell"] = World.steps - 1
	Apex._check("old_wolf", row)
	_check(Apex.living_escort("old_wolf") == 1 and int(rec["escort_down"]) == 1,
		"one of his pack just fallen, his target lapsed between foes: no new wolf till the fight is over (%d)" % Apex.living_escort("old_wolf"))
	rec["escort_fell"] = World.steps - Apex.LAIR_HEAL_STEPS
	Apex._check("old_wolf", row)
	_check(Apex.living_escort("old_wolf") == 2 and int(rec["escort_down"]) == 0, "his rise_s after: his pack whole again (%d)" % Apex.living_escort("old_wolf"))
	# Killed: his pack, its fight over, is gone with him.
	World.enter(lair)
	World.damage(grey, grey.hp + 10)
	World.enter(land)
	World.step()
	_check(rec["state"] == "dead" and not Apex._escorts.has("old_wolf"), "killed: dead his rise, his pack gone (%s)" % rec["state"])
	World.apex_beaten.disconnect(on_beaten)
	World.enter(lair)
	World.despawn(keeper)
	World.enter(land)
	World.despawn(walker)
	kinds["old_wolf"]["lair"] = row_was
	Apex.clear()
	World.apexes.clear()
	World.zones.erase("gw_lair")
	World.zones.erase("gw_land")
	World.enter(land)
	Monster.idling = idling_was
	World.spawn_spec = Callable()
	DayNight.reset()


## His own never bar his walk home (780 amended (26), the coordinator's
## ruling on the pack-held run, where his two filled the two-wide way north
## of his lair's door and he stood 90 s on its spawn cell): in his real lair,
## laid on his live name, his pack in front of him and she beside him
## (where Apex lays them, the lair's spawn cell), he changes places with
## each in his way (World.swap_places) and reaches his den; each he passes
## ends on his old cell, never on hers.
func _test_den_walk_past_own() -> void:
	print("%s== the old grey's walk home: past his own pack, never through her ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var level := Level.load_level("grey_den")
	var places := Apex._places_of("old_wolf", Monster.kinds()["old_wolf"]["lair"])
	var den: Vector2i = places["den"]
	_build(["#####", "#...#", "#####"] as Array[String])
	World.load_terrain(level["terrain"])
	var start := Vector2i(4, 20)  # The lair's spawn cell (from_foothills), by its link.
	var grey := _live_grey(start)
	grey.den = den
	var pack: Array[Monster] = []
	for cell: Vector2i in [Vector2i(4, 19), Vector2i(5, 19)]:  # The two-wide way north, both cells.
		var ws := Level._spec_for("monster_wolf", Level.MONSTER_TYPES)
		ws["name"] = ("Apex_old_wolf_escort_%d" % (World.steps * 10 + pack.size())).validate_node_name()
		ws["tile"] = cell
		ws["home"] = cell
		var w := EntityFactory.build(ws) as Monster
		_room.add_child(w)
		World.spawn(w, cell)
		(w as Animal).escort_lead = grey
		pack.append(w)
	var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": Vector2i(5, 20)})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(5, 20))
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var held := int(floor(0.14 * grey.max_hp))
	grey.hp = held
	grey.target = player
	var moves: Array[Dictionary] = []
	var on_move := func(entity: GridEntity, from: Vector2i, to: Vector2i) -> void:
		moves.append({"entity": entity, "from": from, "to": to, "tick": World.tick})
	World.entity_moved.connect(on_move)
	var reached := -1
	for i in 600:
		World.step()
		player.hp = 1000
		if grey.hp > 0 and grey.hp < held:
			grey.hp = held
		if grey._wallow_from != null and World.distance(grey.tile, den) <= int(OldWolf.DEN_RULE["near"]):
			reached = i
			break
	World.entity_moved.disconnect(on_move)
	var swaps := 0
	var astray := 0
	for m: Dictionary in moves:
		if m["entity"] != grey:
			continue
		for n: Dictionary in moves:
			if n["tick"] == m["tick"] and n["entity"] in pack and n["from"] == m["to"]:
				swaps += 1
				if n["to"] != m["from"] or n["to"] == player.tile:
					astray += 1
	print("  from %s to his den %s: reached %s; %d swaps with his own, %d of them astray" % [
		start, den, "at %.1f s" % (reached / 10.0) if reached >= 0 else "never (60 s)", swaps, astray])
	_check(reached >= 0 and swaps >= 1 and astray == 0,
		"his own in his way: he changes places with them and reaches his den (%d swaps, each on his old cell, none on hers: %d astray)" % [swaps, astray])
	DayNight.reset()
	Monster.idling = true


## A foe barring his walk home corners him (780 amended (26), the
## coordinator's ruling: barred from his den is cornered, the same rule as
## at it): she and another fill a two-wide way between him and his den; he
## does not wait there for ever but turns at bay where he stands, his whole
## set, within a second or two; once they are gone his way is open and he
## goes on home.
func _test_den_walk_barred() -> void:
	print("%s== the old grey's walk home: barred by foes, at bay where he stands ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(20), "#" + ".".repeat(18) + "#", "#" + ".".repeat(18) + "#", "#".repeat(20)]
	_build(rows)
	var grey := _live_grey(Vector2i(14, 1))
	grey.den = Vector2i(2, 1)
	var foes: Array[Player] = []
	for cell: Vector2i in [Vector2i(12, 1), Vector2i(12, 2)]:
		var p := EntityFactory.build(SPECS["P"].merged({"name": "P%d" % (foes.size() + 1), "tile": cell})) as Player
		_room.add_child(p)
		World.spawn(p, cell)
		p.protected = false
		p.max_hp = 1000
		p.hp = 1000
		foes.append(p)
	var held := int(floor(0.14 * grey.max_hp))
	grey.hp = held
	grey.target = foes[0]
	var at_bay := -1
	for i in 60:
		World.step()
		for p in foes:
			p.hp = 1000
		if grey.hp > 0 and grey.hp < held:
			grey.hp = held
		if grey._wallow_at_bay:
			at_bay = i
			break
	var fighting := false
	for i in 20 if at_bay >= 0 else 0:
		World.step()
		for p in foes:
			p.hp = 1000
		if grey.hp > 0 and grey.hp < held:
			grey.hp = held
		fighting = fighting or grey.target != null
	for p in foes:
		World.despawn(p)
	var home := -1
	for i in 300:
		World.step()
		if grey.hp > 0 and grey.hp < held:
			grey.hp = held
		if World.distance(grey.tile, grey.den) <= int(OldWolf.DEN_RULE["near"]):
			home = i
			break
	print("  barred by two in a two-wide way: at bay %s, fighting %s; they gone, home %s" % [
		"at %.1f s" % (at_bay / 10.0) if at_bay >= 0 else "never (6 s)", fighting, "at %.1f s" % (home / 10.0) if home >= 0 else "never (30 s)"])
	_check(at_bay >= 0 and at_bay <= 20 and fighting, "barred from his den by foes he turns at bay where he stands, fighting (%s)" % ("%.1f s" % (at_bay / 10.0) if at_bay >= 0 else "never"))
	_check(home >= 0, "his way open again, he goes on home (%s)" % ("%.1f s" % (home / 10.0) if home >= 0 else "never"))
	DayNight.reset()
	Monster.idling = true


## His foe on the den rule (780 amended (29), the coordinator's order, from
## companions' finding: at his den he charged a broken-off companion trapped
## beside him): at bay or walking home, whoever struck him last within his
## set's reach first; then anyone fighting him; a broken-off companion who has
## not struck him only when nobody else is a foe at all; one who strikes him
## is a striker like anyone. For the grey and the bear, at his den on the den
## rule, three frames.
func _test_den_foe_order() -> void:
	print("%s== on the den rule: his foe by the order, striker first, a broken-off companion last ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for kind: String in ["old_wolf", "great_bear"]:
		var picks: Array[String] = []
		for frame: String in ["striker beside her", "nobody else", "she strikes"]:
			var rows: Array[String] = ["#".repeat(40)]
			for y in 11:
				rows.append("#" + ".".repeat(38) + "#")
			rows.append("#".repeat(40))
			_build(rows)
			var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)
			spec["name"] = ("Apex_" + kind).validate_node_name()
			spec["tile"] = Vector2i(10, 6)
			Level.arm(spec)
			var boss := EntityFactory.build(spec) as Monster
			_room.add_child(boss)
			World.spawn(boss, Vector2i(10, 6))
			boss.set("den", Vector2i(10, 6))  # At his den: cornered there, on the den rule.
			# Her player 2 off (within his set's reach), or out of the way.
			var at := Vector2i(12, 6) if frame != "nobody else" else Vector2i(37, 1)
			var player := EntityFactory.build(SPECS["P"].merged({"name": "Player1", "tile": at})) as Player
			_room.add_child(player)
			World.spawn(player, at)
			player.protected = false
			var pet := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow",
				"props": {"max_hp": 10}}) as Companion
			_room.add_child(pet)
			World.spawn(pet, Vector2i(9, 6))  # Trapped beside him.
			pet.keeper = player
			pet.protected = false
			pet._apex_broke = true  # Broken off (companions' state).
			boss.hp = int(floor(0.14 * boss.max_hp))
			boss.set("_wallow_from", player)
			for i in 10:  # A moment at his den: he has looked about him.
				World.step()
				pet.hp = pet.max_hp
				player.hp = player.max_hp
				boss.hp = int(floor(0.14 * boss.max_hp))
			if frame == "striker beside her":
				boss.note_struck(player)
			elif frame == "she strikes":
				boss.note_struck(pet)
			var pick: GridEntity = boss.call("_nearest_visible_target")
			picks.append("%s -> %s" % [frame, pick.name if pick != null else "nobody"])
			match frame:
				"striker beside her":
					_check(Apex.homeward(boss) == Vector2i(10, 6) and pick == player,
						"%s at his den, struck by her player 2 off, a broken-off companion beside him: he takes the striker (%s)" % [kind, pick.name if pick != null else "nobody"])
				"nobody else":
					_check(pick == pet, "%s, nobody else a foe at all: he may take the broken-off companion (%s)" % [kind, pick.name if pick != null else "nobody"])
				"she strikes":
					_check(pick == pet, "%s, she strikes him: a striker like anyone, broken off or not (%s)" % [kind, pick.name if pick != null else "nobody"])
		print("  %s: %s" % [kind, ", ".join(picks)])
	DayNight.reset()
	Monster.idling = true


## A level link's cell beside a player (571 amended (1); 571 refuses it to all but players) is
## never a monster's fight slot, nor its wander, loop, gather or flee goal.
## Before, a slot there was picked, refused, and picked again in place, so a
## player by a stair or doorway could not be reached (the coordinator, 11-12).
## Beside a stair it fights her from another cell; with the link the only
## open cell beside her it has no way to her (879: a route crosses a link's
## cell only as its goal), so it keeps off the link, minds her and strikes
## nobody, as with any target it has no way to.
func _test_link_slots() -> void:
	print("%s== a link's cell beside a player: never its slot; with no other way in, it keeps off it and strikes nobody ==" % char(10))
	Monster.idling = false
	# An imp (plain) and a robber (flanks): kinds, so wary, and out of sight
	# round the wall's end they hunt her (a kindless monster forgets her there;
	# a skeleton lays itself down at its cell).
	for symbol: String in ["i", "x"]:
		# Beside a stair in a wall's gap: the link (5, 3) is the nearest cell beside
		# her from the west; the others are round the wall's ends.
		var e := _build(["###########", "#.........#", "#....#....#", "#.........#", "#....#....#", "#.........#", "###########"])
		World.fields.link_cells[Vector2i(5, 3)] = true
		var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": Vector2i(6, 3)})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(6, 3))
		var spec: Dictionary = SPECS[symbol].duplicate(true)
		if spec.has("kind"):
			spec["props"] = (Level.MONSTER_TYPES[spec["kind"]] as Dictionary).duplicate()
		spec.merge({"name": "Foe", "tile": Vector2i(1, 3)}, true)
		var foe := EntityFactory.build(spec) as Monster
		_room.add_child(foe)
		World.spawn(foe, Vector2i(1, 3))
		_bold(foe)
		var on_link := 0
		var first := -1
		for i in 150:
			World.step()
			if foe.slot == Vector2i(5, 3):
				on_link += 1
			if first < 0 and _damage_log.any(func(d: Dictionary) -> bool: return d["entity"] == player and d["source"] == foe):
				first = i
		_check(on_link == 0 and first >= 0 and first <= 100,
				"%s, beside a stair: never its slot on the link (%d ticks), it strikes her from another cell (first blow at %.1f s, from %s; at the end %s, slot %s, tactic %s)" % [
				NAMES[symbol], on_link, first / 10.0, foe.tile, Monster.Alert.keys()[foe.alert], foe.slot, Monster.Tactic.keys()[foe.tactic]])
		World.fields.link_cells.erase(Vector2i(5, 3))
		# The link (4, 3) the only open cell beside her, at the end of a way.
		e = _build(["#########", "#.......#", "#.......#", "####.####", "####.####", "#########"])
		World.fields.link_cells[Vector2i(4, 3)] = true
		player = EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": Vector2i(4, 4)})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(4, 4))
		player.max_hp = 1000
		player.hp = 1000
		foe = EntityFactory.build(spec.merged({"tile": Vector2i(4, 1)}, true)) as Monster  # In sight of her, down the way.
		_room.add_child(foe)
		World.spawn(foe, Vector2i(4, 1))
		_bold(foe)
		on_link = 0
		for i in 40:
			World.step()
			if foe.slot == Vector2i(4, 3):
				on_link += 1
		var held := foe.tile
		var cells := {}
		var faced := 0
		var minded := 0
		for i in 30:
			World.step()
			cells[foe.tile] = true
			if foe.slot == Vector2i(4, 3):
				on_link += 1
			if foe.facing == Vector2i(0, 1):
				faced += 1
			if foe.target == player or foe._watched == player.get_instance_id():
				minded += 1
		_check(on_link == 0 and not cells.has(Vector2i(4, 3)) and cells.size() == 1 and minded == 30 and player.hp == player.max_hp,
				"%s, the link the only cell beside her: keeps off it at %s (cells over 30 ticks %s; facing her %d of 30), minding her %d of 30; never its slot on the link (%d ticks); no blow (at the end: %s, tactic %s, facing %s, slot %s, dreads %s, pressing %s, next move %d at tick %d, way in %s)" % [
				NAMES[symbol], held, cells.keys(), faced, minded, on_link, Monster.Alert.keys()[foe.alert], Monster.Tactic.keys()[foe.tactic],
				foe.facing, foe.slot, foe._dreads_target(), foe._pressing, foe.next_move_tick, World.tick,
				World.find_path(foe.tile, player.tile, true, null, 50, false, {}, foe.opens_doors_now())])
		World.fields.link_cells.erase(Vector2i(4, 3))
	Monster.idling = true


## Across a wall's corner (806 amended (16); the crypt camp's probe, gen 3
## seed 4, the coordinator 11-12): a fighter diagonal to a free body with the
## corner's wall between is adjacent but can strike nobody (no clear line by
## bodies). A cautious robber of a band held back there for his mate ten
## minutes, FIGHTING and never a blow (his stand-off ran out, he watched her,
## her nearness roused him, he held again). Beside her, he never holds back:
## he takes a cell he can strike from.
func _test_corner_fight() -> void:
	print("%s== across a wall's corner: a fighter beside her never holds back: it takes a cell it can strike from ==" % char(10))
	Monster.idling = false
	for symbol: String in ["x", "m"]:
		# As in the camp: a robber of the row's own temper (not made bold), a
		# mate of his band four cells off round the wall, out of her sight.
		var rows: Array[String] = ["##########", "#........#", "#........#", "#.###" + symbol + "...#", "#.###....#", "#.###..." + symbol + "#", "##########"]
		var e := _build(rows)
		var foe: Monster = e[symbol][0]
		foe.sight_range = 12
		foe.senses.cone_cos = -1.0
		foe.reaction_ticks = 0
		foe.pause_chance = 0.0
		# Cautious and fighting for his band, as Crake was, so he would hold back
		# for his mate, who keeps his post (nobody besets her).
		foe.boldness = 0.25
		foe.temper = Monster.Temper.CAUTIOUS
		foe.band_fights = true
		var post: Monster = e[symbol][1]
		post.acts = false
		post.band_fights = true
		var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": Vector2i(4, 2)})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(4, 2))
		player.max_hp = 1000
		player.hp = 1000
		var corner := World.can_melee(foe.tile, player.tile) or World.in_reach(foe, player)
		var first := -1
		var cells := {}
		for i in 100:
			World.step()
			cells[foe.tile] = true
			if first < 0 and _damage_log.any(func(d: Dictionary) -> bool: return d["entity"] == player and d["source"] == foe):
				first = i
		var mate: Monster = e[symbol][1]
		_check(not corner and first >= 0 and first <= 50,
				"%s (boldness %.2f, temper %s) diagonal across the corner (no strike from there: %s): it moves to strike (first blow at %.1f s; cells %s; its mate %s at %s)" % [
				NAMES[symbol], foe.boldness, Monster.Temper.keys()[foe.temper], not corner, first / 10.0, cells.keys(), Monster.Alert.keys()[mate.alert], mate.tile])
	Monster.idling = true


## A walk home refused for something other than a body in the cell (780
## amended (30), the coordinator's approval): a monster may not step onto a
## link's cell (World.try_move), though a way home is planned across it; his
## two-wide way home is all link cells, empty. A step that fails BARRED_TICKS
## on end is barred however it fails: he turns at bay where he stands, not
## waiting there for ever.
func _test_den_walk_refused() -> void:
	print("%s== the old grey's walk home: a step refused with no body in the cell, at bay all the same ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(20), "#" + ".".repeat(18) + "#", "#" + ".".repeat(18) + "#", "#".repeat(20)]
	_build(rows)
	World.fields.link_cells[Vector2i(10, 1)] = true
	World.fields.link_cells[Vector2i(10, 2)] = true
	var grey := _live_grey(Vector2i(14, 1))
	grey.den = Vector2i(2, 1)
	var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": Vector2i(17, 1)})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(17, 1))
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var held := int(floor(0.14 * grey.max_hp))
	grey.hp = held
	grey.target = player
	World.step()
	World.despawn(player)  # Nobody to fight: only the way.
	var at_bay := -1
	var empty := true
	for i in 80:
		World.step()
		if grey.hp > 0 and grey.hp < held:
			grey.hp = held
		for cell: Vector2i in [Vector2i(10, 1), Vector2i(10, 2)]:
			empty = empty and not World._occupancy.has(cell)
		if grey._wallow_at_bay:
			at_bay = i
			break
	var flicks := 0
	for i in 60 if at_bay >= 0 else 0:
		World.step()
		if not grey._wallow_at_bay:
			flicks += 1
	print("  refused at %s with nobody in the link cells (%s): at bay %s; then %d of 60 ticks not at bay" % [
		grey.tile, empty, "at %.1f s" % (at_bay / 10.0) if at_bay >= 0 else "never (8 s)", flicks])
	_check(empty and at_bay >= 0 and at_bay <= 30, "a step home refused with no body in the cell turns him at bay all the same (%s)" % ("%.1f s" % (at_bay / 10.0) if at_bay >= 0 else "never"))
	World.fields.link_cells.erase(Vector2i(10, 1))
	World.fields.link_cells.erase(Vector2i(10, 2))
	DayNight.reset()
	Monster.idling = true


## Where he makes his stand (Apex.homeward, companions' read for a berth off
## his way home and his den; 780 amended (26)'s follow-up): nothing before he
## breaks off; his den once he turns for home, on his walk and at his den
## alike; nothing again once he is whole enough to fight on (back over
## DEN_BELOW), or on the boar king's far way (no den to keep).
func _test_boss_stand() -> void:
	print("
== a boss's stand: Brand low and off his ground goes back to it and fights there, never fleeing ==")
	Monster.idling = false
	var rows: Array[String] = ["######################", "#....................#", "#.x..................#", "#....................#",
		"#.................P..#", "######################"]
	for stand in [true, false]:
		var e := _build(rows, {"x": {"named": "brand", "kind": "robber_brute", "props": Level.MONSTER_TYPES["robber_brute"].duplicate()}})
		var brand: Monster = e["x"][0]
		var player: GridEntity = e["P"][0]
		var ground := brand.tile
		if stand:
			_check(brand.stands, "Brand's row stands")
		else:
			brand.stands = false
			brand.flee_below = {Monster.Temper.BOLD: 0.15, Monster.Temper.CAUTIOUS: 0.35, Monster.Temper.COWARDLY: 0.6}
			brand.dread_flee_below = Monster.DREAD_FLEE_BELOW
		brand.sight_range = 12
		brand.senses.cone_cos = -1.0
		World.step()  # His ground taken where he stands.
		World._relocate(brand, player.tile + Vector2i(-2, 0))
		brand.free_pos = Vector2(brand.tile)
		for i in 10:
			World.step()
		brand.hp = maxi(2, roundi(brand.max_hp * 0.1) + 1)
		World.damage(brand, 1, player)  # Struck low: where a robber's flight is weighed.
		var fled := false
		var home_at := -1
		for i in 200:
			World.step()
			fled = fled or brand.alert == Monster.Alert.FLEEING
			if home_at < 0 and World.distance(brand.tile, ground) <= 2:
				home_at = i
		if stand:
			_check(not fled and home_at >= 0, "low, he never flees and is back on his ground (%s, %s from it; fled %s)" % [brand.tile, World.distance(brand.tile, ground), fled])
			World._relocate(player, brand.tile + Vector2i(1, 0))
			player.free_pos = Vector2(player.tile)
			var hurt := player.hp
			for i in 80:
				World.step()
			_check(brand.alert == Monster.Alert.FIGHTING and player.hp < hurt and World.distance(brand.tile, ground) <= 2,
				"come at there, he fights on his ground (%s, the player %d of %d)" % [Monster.Alert.keys()[brand.alert], player.hp, hurt])
		else:
			_check(not fled and brand._at_bay, "the stand off: low, with no place to run he fights on as any robber (989 amended (a)) (%s)" % [brand.tile])
	Monster.idling = true


func _test_band_rally() -> void:
	print("
== the band's rally: a mate within a walk of ten comes to the fight, one at a time; one behind a wall keeps his post ==")
	Monster.idling = false
	var rows: Array[String] = ["##################", "#................#", "#.P.x.....x.x....#", "#................#",
		"##############...#", "#...x............#", "##################"]
	for rally in [true, false]:
		Monster.rallies = rally
		var e := _build(rows)
		var band: Array = e["x"]
		var fighter: Monster = band[0]
		var near: Monster = band[1]
		var next: Monster = band[2]
		var walled: Monster = band[3]
		for robber: Monster in band:
			robber.temper = Monster.Temper.BOLD
		fighter.sight_range = 8
		fighter.senses.cone_cos = -1.0
		var came := {}
		for i in 120:
			World.step()
			for robber: Monster in [near, next, walled]:
				if not came.has(robber) and robber.alert != Monster.Alert.IDLE:
					came[robber] = i
		var walk_walled := World.find_path(walled.tile, fighter.tile, true, walled, 400).size()
		if rally:
			_check(came.has(near) and came.has(next) and int(came[next]) - int(came[near]) >= Monster.RALLY_GAP,
				"the two within a walk come, the nearer first, %d ticks apart (%s, %s)" % [int(came.get(next, -1)) - int(came.get(near, -1)), came.get(near, -1), came.get(next, -1)])
			_check(not came.has(walled) and walk_walled > Monster.RALLY_WALK and World.distance(walled.tile, fighter.tile) <= 3,
				"one three cells off behind a wall, %d by the way round, keeps his post" % walk_walled)
		else:
			_check(came.is_empty(), "the rally off: none comes (%s)" % [came.keys().map(func(r: Monster) -> String: return r.name)])
	Monster.rallies = true
	# Six within a walk, posted out of sight of her: the rally sends them till
	# RALLY_MOST are at her or on their way, never more (the probe's crypt
	# rows had five to seven on a pair while the ones coming went uncounted).
	var crowd: Array[String] = ["##################", "#.......x.x......#", "#.P.x............#", "#................#",
		"#.....x.x.x.x....#", "##################"]
	var c := _build(crowd)
	var her: GridEntity = c["P"][0]
	her.protected = false
	her.max_hp = 100000
	her.hp = 100000
	var gang: Array = c["x"]
	for robber: Monster in gang:
		robber.temper = Monster.Temper.BOLD
		robber.sight_range = 2
	gang[0].sight_range = 8
	gang[0].senses.cone_cos = -1.0
	var most := 0
	var most_counted := 0
	for i in 400:
		World.step()
		her.hp = 100000
		var at_her := gang.filter(func(r: Monster) -> bool: return r.spawned and r.alert == Monster.Alert.FIGHTING and r.target == her).size()
		var counted := gang.filter(func(r: Monster) -> bool: return r.spawned and (r.alert == Monster.Alert.FIGHTING and r.target == her 				or r.alert == Monster.Alert.HUNTING and r._rally_for != 0)).size()
		most = maxi(most, at_her)
		most_counted = maxi(most_counted, counted)
	_check(most == Monster.RALLY_MOST and most_counted <= Monster.RALLY_MOST,
		"seven of a band, six within a walk: at most %d at her at once (%d, %d with those on their way)" % [Monster.RALLY_MOST, most, most_counted])
	Monster.idling = true
	_test_rally_knows()


## The rally answers only a fight one knows of (806 amended (17), the
## coordinator's ruling 11-12): seen within RALLY_SEE (a wall or a shut door
## stops sight), or heard within RALLY_HEAR through anything; and walked to
## within RALLY_WALK, doors opened. 806 amended (14)'s own fault stays mended:
## one in plain sight of a lone mate being fought comes.
func _test_rally_knows() -> void:
	print("%s== the rally answers a fight one sees or hears: in plain sight at 9, round a wall at 7 not, a shut door at 5 heard, at 7 not ==" % char(10))
	Monster.idling = false
	# [what, rows, door edge or none, whether the mate comes]
	var cases: Array = [
		["in plain sight 9 off (806 amended (14)'s fault)", ["###############", "#.............#", "#..Px........x#", "#.............#", "###############"], null, true],
		["round a wall's end, 7 off, out of sight, a walk of 10", ["##############", "#............#", "#..Px........#", "###########.##", "#............#", "#..........x.#", "##############"], null, false],
		["through a shut door 5 off: heard", ["##############", "#......#.....#", "#..Px....x...#", "#......#.....#", "##############"], Vector2i(13, 4), true],
		["through a shut door 7 off: not seen, not heard", ["##############", "#......#.....#", "#..Px......x.#", "#......#.....#", "##############"], Vector2i(13, 4), false],
	]
	for case: Array in cases:
		var edges := {} if case[2] == null else {case[2]: "+"}
		var rows: Array[String] = []
		rows.assign(case[1])
		var e := _build(rows, {}, edges)
		var fighter: Monster = e["x"][0]
		var mate: Monster = e["x"][1]
		for robber: Monster in e["x"]:
			robber.temper = Monster.Temper.BOLD
		fighter.sight_range = 8
		fighter.senses.cone_cos = -1.0
		var doors := _room.get_children().filter(func(n: Node) -> bool: return n is Door)
		var shut := doors.all(func(d: Door) -> bool: return not d.is_open())
		var knows := Monster.knows_of_fight(mate.tile, fighter.tile)
		var walk := World.find_path(mate.tile, fighter.tile, true, mate, 400, false, {}, mate.opens_doors).size()
		var came := -1
		for i in 150:
			World.step()
			if came < 0 and mate.alert != Monster.Alert.IDLE:
				came = i
		_check((came >= 0) == bool(case[3]) and knows == bool(case[3]) and walk <= Monster.RALLY_WALK and shut,
				"%s: %s (knows %s; %d apart; walk %d; doors shut %s)" % [case[0], "comes at %.1f s" % (came / 10.0) if came >= 0 else "keeps his post",
				knows, World.distance(mate.tile, fighter.tile), walk, shut])
	Monster.idling = true


## The band's hold-off (the coordinator's ruling on enemy-ai's crypt rows):
## six in sight of a solo player, never more than her share in reach of her
## over a minute (one since 806 amended (22): she is alone); the next in
## within 1.5 s of a fall; one she strikes from his hold fights her.
func _test_band_hold_off() -> void:
	print("%s== the band's hold-off: six robbers in sight of one player, never more than her share (one, alone) on her; the next in when one falls ==" % char(10))
	Monster.idling = false
	_check(Monster._hold_share(1) == 3 and Monster._hold_share(2) == 3 and Monster._hold_share(3) == 4,
		"806 amended (18): the share is 3 on one body and on two, 4 on three (%d, %d, %d)" % [Monster._hold_share(1), Monster._hold_share(2), Monster._hold_share(3)])
	var rows: Array[String] = ["##############", "#............#", "#.x...x...x..#", "#............#", "#............#",
		"#.....P......#", "#............#", "#............#", "#.x...x...x..#", "#............#", "##############"]
	var e := _build(rows)
	var her: GridEntity = e["P"][0]
	her.protected = false
	her.max_hp = 100000
	her.hp = 100000
	var band: Array = e["x"]
	var alone: Array[GridEntity] = [her]
	var share := Monster._share_on(alone)
	for robber: Monster in band:
		robber.temper = Monster.Temper.BOLD
		robber.sight_range = 8
		robber.senses.cone_cos = -1.0
		robber.max_hp = 100000  # None falls but the one this test fells.
		robber.hp = 100000
	_check(band.size() == 6 and band.all(func(r: Monster) -> bool: return r.holds_off and r.band_fights),
		"six of the band, each holding off by its row (\"holds_off\")")
	var most := 0
	var holders_seen := 0
	for i in 600:
		World.step()
		her.hp = 100000
		var near_her := band.filter(func(r: Monster) -> bool: return r.spawned and World.in_reach(r, her)).size()
		most = maxi(most, near_her)
		holders_seen = maxi(holders_seen, band.filter(func(r: Monster) -> bool: return r.spawned and r._holding).size())
	var holders := band.filter(func(r: Monster) -> bool: return r.spawned and r._holding)
	var held_off := true
	for held: Monster in holders:
		var d := World.distance(held.tile, her.tile)
		held_off = held_off and d >= Monster.HOLD_NEAR and d <= Monster.HOLD_FAR + 1 and World.has_line_of_sight(held.tile, her.tile)
	_check(share == 1 and most <= share and holders_seen >= 2 and held_off,
		"over a minute at most %d in reach of her (%d), %d holding off 3 to 4 cells away in sight (%s)" \
		% [share, most, holders_seen, holders.map(func(r: Monster) -> int: return World.distance(r.tile, her.tile))])
	# One of those at her falls: a holder takes his place within 1.5 s.
	var at_her: Array = band.filter(func(r: Monster) -> bool: return r.spawned and not r._holding and r.target == her)
	var fallen: Monster = at_her[0]
	World.damage(fallen, 1000000, her)
	var back := -1
	for i in 30:
		World.step()
		her.hp = 100000
		var near_her := band.filter(func(r: Monster) -> bool: return r.spawned and World.in_reach(r, her)).size()
		if near_her >= share and back < 0:
			back = i + 1
	_check(not fallen.spawned and back > 0 and back <= 15,
		"the one at her falls: the next is in reach of her %d ticks after (within 15)" % back)
	# A holder she strikes fights her (her choice), over the share.
	var holder: Monster = null
	for i in 200:
		World.step()
		her.hp = 100000
		var now: Array = band.filter(func(r: Monster) -> bool: return r.spawned and r._holding)
		if not now.is_empty():
			holder = now[0]
			break
	var struck := false
	if holder != null:
		World.damage(holder, 1, her)
		for i in 3:
			World.step()
			her.hp = 100000
		struck = not holder._holding and holder.alert == Monster.Alert.FIGHTING
	_check(holder != null and struck, "a holder she strikes fights her (holding now: %s)" % [holder._holding if holder != null else null])
	Monster.idling = true


## 806 amended (22) (the coordinator's pick of enemy-ai's B, 11-14): a player
## alone has one of the band on him. Two robbers on her: never both FIGHTING
## within 2 cells of her while the first is above his stand; the second steps
## in within LONE_STEP_IN ticks of the first falling, fleeing or being cut
## under his stand; with a companion of hers up the party's share stands (3)
## and the second fights, her or her companion. The holder's [band] lines
## never name her.
const LONE_STEP_IN := 25


func _lone_band(pet: bool, first_stands := false) -> Dictionary:
	var rows: Array[String] = ["##############", "#............#", "#............#", "#............#", "#............#",
		"#.....P...x..#", "#............#", "#............#", "#............#", "#..........x.#", "##############"]
	var e := _build(rows)
	var her: GridEntity = e["P"][0]
	her.protected = false
	her.max_hp = 100000
	her.hp = 100000
	(her as Player).label = "Tove"
	var band: Array = e["x"]
	band.sort_custom(func(a: Monster, b: Monster) -> bool: return World.distance(a.tile, her.tile) < World.distance(b.tile, her.tile))
	for robber: Monster in band:
		robber.temper = Monster.Temper.BOLD
		robber.sight_range = 10
		robber.senses.cone_cos = -1.0
		robber.max_hp = 100000
		robber.hp = 100000
	if first_stands:
		(band[0] as Monster).stands = true
	var kin: Companion = null
	if pet:
		kin = EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "LoneKin", "props": {"max_hp": 100000}}) as Companion
		kin.keeper = her
		_room.add_child(kin)
		World.spawn(kin, her.tile + Vector2i(0, 1))
		kin.hp = 100000
	return {"her": her, "first": band[0], "second": band[1], "kin": kin}


## Steps the room [param ticks] times, her (and her companion's) hp kept;
## returns the most of the band FIGHTING within 2 of her at once while the
## first is above his stand, the second's held ticks, and the tick the second
## first stood FIGHTING in her reach unheld (-1 never), and the [band] lines.
func _lone_steps(room: Dictionary, ticks: int) -> Dictionary:
	var her: GridEntity = room["her"]
	var first: Monster = room["first"]
	var second: Monster = room["second"]
	var both := 0
	var held := 0
	var in_at := -1
	var told: Array[String] = []
	for i in ticks:
		var logged := World.logged
		World.step()
		for line: String in World.recent_logs.slice(World.recent_logs.size() - mini(World.logged - logged, World.recent_logs.size())):
			if line.contains("[band]"):
				told.append(line)
		her.hp = 100000
		if room["kin"] != null:
			(room["kin"] as GridEntity).hp = 100000
		var near := 0
		for r: Monster in [first, second]:
			if r.spawned and r.hp > 0 and r.alert == Monster.Alert.FIGHTING and World.distance(r.tile, her.tile) <= 2:
				near += 1
		if first.spawned and first.hp > 0 and float(first.hp) >= float(first.max_hp) * Monster.STAND_BELOW:
			both = maxi(both, near)
		if second._holding:
			held += 1
		if in_at < 0 and not second._holding and second.alert == Monster.Alert.FIGHTING and World.in_reach(second, her):
			in_at = i + 1
	return {"both": both, "held": held, "in_at": in_at, "told": told}


func _test_band_lone_player() -> void:
	print("%s== a player alone has one of the band on him: the second holds off till the first falls, flees or is cut under his stand (806 amended (22)) ==" % char(10))
	Monster.idling = false
	var shares: Array[int] = []
	for plan: Array in [["###############", "#P...........P#", "###############"], ["###############", "#P...P........#", "###############"]]:
		var rows: Array[String] = []
		rows.assign(plan)
		var two := _build(rows)
		var one: Array[GridEntity] = [two["P"][0]]
		shares.append(Monster._share_on(one))
	var kin := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "ShareKin"}) as GridEntity
	var pair: Array[GridEntity] = [EntityFactory.build(SPECS["P"].duplicate(true)) as GridEntity, kin]
	shares.append(Monster._share_on(pair))
	for body in pair:
		body.free()
	_check(shares == [1, Monster._hold_share(1), Monster._hold_share(2)] and Monster._hold_share(1) == 3 and Monster._hold_share(2) == 3,
		"the share: one on a player alone (another player 12 off), a party's 3 with another player 4 off or a companion of hers (%s)" % [shares])
	var outcomes := {}
	for how: String in ["falls", "flees", "under his stand"]:
		var room := _lone_band(false, how == "under his stand")
		var first: Monster = room["first"]
		var second: Monster = room["second"]
		var before := _lone_steps(room, 200)
		var told: Array[String] = before["told"]
		match how:
			"falls":
				World.damage(first, 1000000, room["her"])
			"flees":
				first._flee((room["her"] as GridEntity).tile)
			_:
				first.hp = int(floor(0.14 * first.max_hp))
		var after := _lone_steps(room, 60)
		outcomes[how] = [before, after]
		print("  %s: over 20 s first, at most %d FIGHTING within 2 of her, the second held %d ticks; he stepped in %d ticks after; his lines %s" % [
			how, before["both"], before["held"], after["in_at"], told])
		_check(before["both"] <= 1 and before["held"] >= 100 and before["in_at"] < 0,
			"%s case, before: never both FIGHTING within 2 of her, the second held off (%d of 200 ticks held, at most %d near)" % [how, before["held"], before["both"]])
		_check(after["in_at"] > 0 and after["in_at"] <= LONE_STEP_IN,
			"the first %s: the second fights in her reach %d ticks after (within %d)" % [how, after["in_at"], LONE_STEP_IN])
		if how == "falls":
			var named := told.filter(func(l: String) -> bool: return l.contains("Tove") or l.contains("Player"))
			_check(not told.is_empty() and named.is_empty() and told.any(func(l: String) -> bool: return l.contains("holds off a player, his turn next")),
				"806 amended (22): a [band] line as he takes up his hold, never her name (%s)" % [told])
	# With her companion up: the party's share, so the second never holds off; he fights one of them.
	var with := _lone_band(true)
	var steps := _lone_steps(with, 200)
	var second_at: GridEntity = (with["second"] as Monster).target
	print("  with her companion up: the second held %d ticks; at %s; at most %d FIGHTING within 2 of her" % [steps["held"], second_at.name if second_at != null else "nobody", steps["both"]])
	_check(steps["held"] == 0 and (with["second"] as Monster).alert == Monster.Alert.FIGHTING and (second_at == with["her"] or second_at == with["kin"]),
		"with her companion up the second never holds off and fights her or her companion (held %d, at %s)" % [steps["held"], second_at.name if second_at != null else "nobody"])
	Monster.idling = true


## The band's barks (806, voice's lines in the robber row's "barks"): a
## robber says one as it takes up its hold, steps in, or leaves it; once a
## fight for each pool of his; one voice a tick for each pool across the band;
## no line of a pool said twice at a fight while it has one unsaid.
func _test_band_barks() -> void:
	print("%s== the band's barks: hold, step in, leave; one a tick a pool, no line twice while one is unsaid (806) ==" % char(10))
	Monster.idling = false
	var said: Array = []
	var was_said: Callable = World.band_said
	World.band_said = func(body: Monster, words: String) -> void: said.append([World.tick, body.name, words])
	var rows: Array[String] = ["##############", "#............#", "#............#", "#............#", "#.....P...x..#",
		"#............#", "#..........x.#", "#............#", "#........x...#", "##############"]
	var e := _build(rows)
	var band: Array = e["x"]
	var pools: Dictionary = (band[0] as Monster).barks
	_check(pools.get("hold", []).size() == 3 and pools.get("step_in", []).size() == 4 and pools.get("leave", []).size() == 3,
		"the robber's row carries voice's three pools (%s)" % [pools.keys()])
	# Three of the band at one fight, two taking up the hold on one tick: one speech.
	for robber: Monster in band:
		robber._joined_party = 4242
	World.step()
	(band[0] as Monster)._band_bark("hold")
	(band[1] as Monster)._band_bark("hold")
	var same_tick := said.size()
	World.step()
	(band[2] as Monster)._band_bark("hold")
	(band[0] as Monster)._band_bark("hold")  # His once a fight: said.
	var holds := said.map(func(l: Array) -> String: return str(l[2]))
	print("  hold: %d said on the tick two took it up; then %s" % [same_tick, holds])
	_check(same_tick == 1 and said.size() == 2 and holds[0] != holds[1] and holds.all(func(w: String) -> bool: return w in pools["hold"]),
		"two holders on one tick: one speech; the third's line the next tick a different one; the first's second hold silent (%s)" % [holds])
	# Two step in: two different lines, each from the pool.
	said.clear()
	World.step()
	(band[0] as Monster)._band_bark("step_in")
	World.step()
	(band[1] as Monster)._band_bark("step_in")
	var ins := said.map(func(l: Array) -> String: return str(l[2]))
	_check(ins.size() == 2 and ins[0] != ins[1] and ins.all(func(w: String) -> bool: return w in pools["step_in"]),
		"two step-ins at one fight: two different lines (%s)" % [ins])
	# A pool all said at a fight begins again, and another fight is its own.
	said.clear()
	for i in 4:
		World.step()
		var extra := Monster.new()
		extra.name = "Barker%d" % i
		extra.barks = pools
		extra._joined_party = 4242
		extra._band_bark("leave")
		extra.free()
	World.step()
	(band[0] as Monster)._joined_party = 4343
	(band[0] as Monster)._band_bark("hold")
	var leaves := said.slice(0, 3).map(func(l: Array) -> String: return str(l[2]))
	leaves.sort()
	var pool_sorted: Array = (pools["leave"] as Array).duplicate()
	pool_sorted.sort()
	_check(said.size() == 5 and leaves == pool_sorted and str(said[3][2]) in pools["leave"] and str(said[4][2]) in pools["hold"],
		"each leave line once before any again; a fourth after all three; another fight's hold his own (%s)" % [said.map(func(l: Array) -> String: return str(l[2]))])
	# In the fight: a player alone, the second holds then steps in as the first falls; its lines never name her.
	said.clear()
	World.band_barks.clear()
	var room := _lone_band(false)
	_lone_steps(room, 200)
	World.damage(room["first"], 1000000, room["her"])
	_lone_steps(room, 60)
	var second: Monster = room["second"]
	var his: Array = said.filter(func(l: Array) -> bool: return str(l[1]) == second.name).map(func(l: Array) -> String: return str(l[2]))
	var named := said.filter(func(l: Array) -> bool: return str(l[2]).contains("Tove"))
	print("  in the fight: %s" % [said])
	_check(his.size() == 2 and str(his[0]) in pools["hold"] and str(his[1]) in pools["step_in"] and named.is_empty(),
		"a player alone: the second says a hold line, then a step-in line as the first falls, never her name (%s)" % [his])
	World.band_said = was_said
	World.band_barks.clear()
	Monster.idling = true


## The lines World logged since its count read [param since] (recent_logs keeps the last cases' too).
func _logged_since(since: int) -> Array:
	var n := mini(World.logged - since, World.recent_logs.size())
	return World.recent_logs.slice(World.recent_logs.size() - n) if n > 0 else []


## 806 amended (24): the one he held off downed by another's hand, the holder
## leaves his hold and says a line of the "downed" pool; gone (freed), a line
## of the "leave". Logged "[band] <him> leaves its hold, a player downed",
## never her name. After, he is out of the fight as any fight's end (seek and
## _hunt pass over the downed): not FIGHTING, no target. And her fall plays out
## the same with the bark and without it (the band's tiles, alerts and hp, hers,
## her lying and the ticks after).
const DOWNED_LIE := 100


## Her downed by the first after the second has held [param ticks]; then
## [param after] ticks. With [param barks] off World.band_said is no Callable.
func _downed_run(barks: bool, after: int) -> Dictionary:
	var said: Array = []
	World.band_said = (func(body: Monster, words: String) -> void: said.append([World.tick, body.name, words])) if barks else Callable()
	World.band_barks.clear()
	var room := _lone_band(false)
	_lone_steps(room, 200)
	var her: GridEntity = room["her"]
	var first: Monster = room["first"]
	var second: Monster = room["second"]
	var held_before := second._holding
	her.hp = 20
	her.max_hp = 20
	World.lay_downed(her, DOWNED_LIE, first, &"attack")
	var downed_at := World.tick
	var told: Array[String] = []
	var out_at := -1
	var trail: Array[String] = []
	for i in after:
		var logged := World.logged
		World.step()
		for line: String in _logged_since(logged):
			if line.contains("[band]"):
				told.append(line)
		if out_at < 0 and second.alert != Monster.Alert.FIGHTING and second.target == null:
			out_at = World.tick - downed_at
		if i % 10 == 9:
			trail.append("%s %s %s %d | %s %s %d | %s %d %s" % [first.tile, first.alert, first.target != null, first.hp, second.tile, second.alert, second.hp,
				her.tile, her.hp, World.is_downed(her)])
	return {"said": said, "told": told, "held_before": held_before, "out_at": out_at, "trail": trail, "second": second.name,
		"her_end": [her.tile, her.hp, World.is_downed(her), her.downed_until - downed_at]}


func _test_band_downed() -> void:
	print("%s== the one he held off downed: he leaves his hold with a downed line; gone, a leave line; her fall the same with or without (806 amended (24)) ==" % char(10))
	Monster.idling = false
	var was_said: Callable = World.band_said
	var run := _downed_run(true, 40)
	var pools: Dictionary = Monster.read_kinds(Monster.KINDS_PATH).get("robber", {}).get("barks", {})
	var his: Array = (run["said"] as Array).filter(func(l: Array) -> bool: return str(l[1]) == run["second"]).map(func(l: Array) -> String: return str(l[2]))
	var left: Array = (run["told"] as Array).filter(func(l: String) -> bool: return l.contains("leaves its hold"))
	print("  downed: held %s; his lines %s; [band] %s; out of the fight %d ticks after" % [run["held_before"], his, run["told"], run["out_at"]])
	_check(pools.get("downed", []).size() == 3, "the robber's row carries voice's downed pool (%s)" % [pools.get("downed", [])])
	_check(run["held_before"] and his.size() == 2 and str(his[0]) in pools.get("hold", []) and str(his[1]) in pools.get("downed", []),
		"her downed by the first: the second, holding, says a hold line then a downed line (%s)" % [his])
	_check(left.size() == 1 and str(left[0]).contains("leaves its hold, a player downed") and not str(left[0]).contains("Tove")
			and (run["said"] as Array).all(func(l: Array) -> bool: return not str(l[2]).contains("Tove")),
		"logged \"leaves its hold, a player downed\", never her name (%s)" % [left])
	_check(int(run["out_at"]) >= 0 and int(run["out_at"]) <= 2, "he is out of the fight at once: not FIGHTING, no target (%d ticks)" % run["out_at"])
	# Gone: freed while he holds.
	var said: Array = []
	World.band_said = func(body: Monster, words: String) -> void: said.append([World.tick, body.name, words])
	World.band_barks.clear()
	var room := _lone_band(false)
	_lone_steps(room, 200)
	var second: Monster = room["second"]
	var held := second._holding
	var her: GridEntity = room["her"]
	var gone_from := World.logged
	World.despawn(her)
	her.free()
	for i in 10:
		World.step()
	var told: Array = _logged_since(gone_from).filter(func(l: String) -> bool: return l.contains("[band]"))
	var gone: Array = said.filter(func(l: Array) -> bool: return str(l[1]) == second.name).map(func(l: Array) -> String: return str(l[2]))
	print("  gone: held %s; his lines %s; [band] %s" % [held, gone, told])
	_check(held and gone.size() == 2 and str(gone[1]) in pools.get("leave", []) and told.any(func(l: String) -> bool: return l.ends_with("leaves its hold")),
		"her freed while he holds: he says a leave line, logged \"leaves its hold\" (%s)" % [gone])
	# The same fall with the bark and without it.
	var with_bark := _downed_run(true, DOWNED_LIE + 60)
	var without := _downed_run(false, DOWNED_LIE + 60)
	print("  with the bark: %s, her %s" % [(with_bark["trail"] as Array).slice(-3), with_bark["her_end"]])
	print("  without:       %s, her %s" % [(without["trail"] as Array).slice(-3), without["her_end"]])
	_check(with_bark["trail"] == without["trail"] and with_bark["her_end"] == without["her_end"] and (without["said"] as Array).is_empty(),
		"her fall plays out the same with the bark and without: the band's cells, alerts and hp, hers, her lying %d ticks and 60 after" % DOWNED_LIE)
	World.band_said = was_said
	World.band_barks.clear()
	Monster.idling = true


func _test_den_homeward() -> void:
	print("%s== Apex.homeward: his den while he is on the den rule, else nothing ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(30)]
	for y in 11:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	rows[6] = rows[6].substr(0, 21) + "P" + rows[6].substr(22)
	var e := _build(rows)
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var grey := _live_grey(Vector2i(20, 6))
	grey.den = Vector2i(3, 6)
	grey.target = player
	World.step()
	var before := Apex.homeward(grey)
	grey.hp = int(floor(0.14 * grey.max_hp))
	var walking := Monster.NO_TILE
	var at_den := Monster.NO_TILE
	for i in 300:
		World.step()
		player.hp = 1000
		if grey._wallow_from != null and walking == Monster.NO_TILE:
			walking = Apex.homeward(grey)
		if World.distance(grey.tile, grey.den) <= int(OldWolf.DEN_RULE["near"]):
			at_den = Apex.homeward(grey)
			break
	grey.hp = grey.max_hp
	World.step()
	var whole := Apex.homeward(grey)
	grey._wallow_from = player
	grey._wallow_far = true
	var far := Apex.homeward(grey)
	print("  before %s, walking %s, at his den %s, whole %s, the far way %s (den %s)" % [before, walking, at_den, whole, far, grey.den])
	_check(before == Monster.NO_TILE and walking == grey.den and at_den == grey.den and whole == Monster.NO_TILE and far == Monster.NO_TILE,
		"homeward: nothing till he turns, his den walking and at his den, nothing whole again or the far way")
	DayNight.reset()
	Monster.idling = true


## His pack already on her when he turns for home stays on her (780 amended
## (26), the coordinator's check): his turn neither calls them off nor resets
## their foe, through his walk and at his den, though nobody strikes him on
## the way.
func _test_den_pack_stays() -> void:
	print("%s== the old grey's walk home: a pack already on her stays on her ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(30)]
	for y in 11:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	rows[6] = rows[6].substr(0, 21) + "P" + rows[6].substr(22)
	var e := _build(rows)
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	var grey := _live_grey(Vector2i(20, 6))
	grey.den = Vector2i(3, 6)
	var pack: Array[Monster] = []
	for i in 2:
		var cell := Vector2i(19, 5 + i * 2)
		var ws := Level._spec_for("monster_wolf", Level.MONSTER_TYPES)
		ws["name"] = ("Apex_old_wolf_escort_%d" % (World.steps * 10 + i)).validate_node_name()
		ws["tile"] = cell
		ws["home"] = cell
		var w := EntityFactory.build(ws) as Monster
		_room.add_child(w)
		World.spawn(w, cell)
		(w as Animal).escort_lead = grey
		w.target = player
		pack.append(w)
	grey.target = player
	for i in 10:  # The fight on: he and his pack on her.
		World.step()
		player.hp = 1000
		for w in pack:
			if w.target == null:
				w.target = player
	grey.hp = int(floor(0.14 * grey.max_hp))
	var walk_ticks := 0
	var off_her := 0
	var den_ticks := 0
	var off_at_den := 0
	for i in 400:
		World.step()
		player.hp = 1000
		if grey.hp > 0 and grey.hp < int(floor(0.14 * grey.max_hp)):
			grey.hp = int(floor(0.14 * grey.max_hp))
		var home := World.distance(grey.tile, grey.den) <= int(OldWolf.DEN_RULE["near"])
		if grey._wallow_from == null and not home:
			continue
		for w in pack:
			if not home:
				walk_ticks += 1
				if w.target != player:
					off_her += 1
			else:
				den_ticks += 1
				if w.target != player:
					off_at_den += 1
		if home and den_ticks >= 20:
			break
	print("  his walk: %d pack ticks, %d off her; at his den: %d pack ticks, %d off her" % [walk_ticks, off_her, den_ticks, off_at_den])
	_check(walk_ticks > 0 and off_her == 0 and den_ticks > 0 and off_at_den == 0,
		"his pack on her when he turns stays on her, on his walk and at his den (%d and %d ticks off her)" % [off_her, off_at_den])
	DayNight.reset()
	Monster.idling = true


## His pack covers his walk home (780 amended (26), the coordinator's ruling
## on the pack-held run, where his two stood by 1798 walk ticks while she
## struck him 127 times): turned for his den under 15%, fighting nobody, his
## escorts take whoever struck him since he turned as their foe; before any
## blow they are on nobody new. So a player who drives him under 15% with his
## pack alive faces the pack, and a companion broken off from him keeps her
## berth (Companion._escort_on_us reads their target).
func _test_den_pack_covers() -> void:
	print("%s== the old grey's walk home: his pack covers it, on whoever strikes him ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rows: Array[String] = ["#".repeat(30)]
	for y in 11:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	rows[6] = rows[6].substr(0, 21) + "P" + rows[6].substr(22)
	var e := _build(rows)
	var player: GridEntity = e["P"][0]
	player.protected = false
	player.max_hp = 1000
	player.hp = 1000
	player.slots[Items.RIGHT_HAND] = "sword"
	var grey := _live_grey(Vector2i(20, 6))
	grey.den = Vector2i(3, 6)
	var pack: Array[Monster] = []
	for i in 2:
		var cell := Vector2i(19, 5 + i * 2)
		var ws := Level._spec_for("monster_wolf", Level.MONSTER_TYPES)
		ws["name"] = ("Apex_old_wolf_escort_%d" % (World.steps * 10 + i)).validate_node_name()
		ws["tile"] = cell
		ws["home"] = cell
		var w := EntityFactory.build(ws) as Monster
		_room.add_child(w)
		World.spawn(w, cell)
		(w as Animal).escort_lead = grey
		pack.append(w)
	grey.hp = int(floor(0.14 * grey.max_hp))
	grey.target = player
	grey._pace = 8.0  # Slowed, so she keeps up and her blow lands: the rule here is his pack's, not his speed.
	var turned := false
	for i in 20:
		World.step()
		player.hp = 1000
		if grey._wallow_from != null:
			turned = true
			break
	var on_her_before := 0
	for w in pack:
		if w.target == player:
			on_her_before += 1
	var struck := false
	for i in 30:
		if World.distance(player.tile, grey.tile) > 1:
			var path := World.find_path(player.tile, grey.tile, true, null, 2000, false, {}, false)
			if not path.is_empty():
				World.try_move(player, path[0] - player.tile)
		elif World.tick >= player.next_attack_tick:
			World.face(player, grey.tile - player.tile)
			World.try_attack(player, grey)
		_damage_log.clear()
		World.step()
		player.hp = 1000
		for d: Dictionary in _damage_log:
			struck = struck or d["entity"] == grey and d["source"] == player  # Her blow landed, not only begun.
		if grey.hp > 0 and grey.hp < int(floor(0.14 * grey.max_hp)):
			grey.hp = int(floor(0.14 * grey.max_hp))
		if struck:
			break
	for i in 5:
		World.step()
		player.hp = 1000
	var on_her_after := 0
	for w in pack:
		if is_instance_valid(w) and w.target == player:
			on_her_after += 1
	print("  turned for home %s, his pack on her %d of 2 before her blow; struck %s, %d of 2 after; still walking %s" % [
		turned, on_her_before, struck, on_her_after, grey._wallow_from != null])
	_check(turned and on_her_before == 0 and struck and on_her_after == 2,
		"his walk home: struck since he turned, both of his pack take her (%d of 2; %d before her blow)" % [on_her_after, on_her_before])
	DayNight.reset()
	Monster.idling = true


## The den walk's bite back (780 amended (26), the coordinator's ruling on
## the bear's walk: 3 blows landed on him, 7 bites back, untold): one bite
## owed for each blow of hers that lands on the walk, never more than one,
## each his own told move (the bear's swipe, the grey's led bite), so she can
## step out of it. On his real level, laid on his live name (his roll
## asserted), at 14% of his hp and held there so the whole walk is seen, she
## chases and strikes him whenever beside him: careless (never minds a tell),
## his bites back are no more than her blows that landed, each told the tick
## before it struck; answering (steps out of each tell), none lands on her,
## her blows still landing.
func _test_den_bite_per_blow() -> void:
	print("%s== the den walk: one told bite back for each blow that lands ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	var rolls := {"old_wolf": [31, 0.75, 5], "great_bear": [8, 0.83, 6]}
	for kind: String in ["old_wolf", "great_bear"]:
		for mode: String in ["careless", "answering"]:
			var level := Level.load_level({"old_wolf": "grey_den", "great_bear": "bear_cave"}[kind])
			var places := Apex._places_of(kind, Monster.kinds()[kind]["lair"])
			var den: Vector2i = places["den"]
			var door: Vector2i = places["lair_door"]
			_build(["#####", "#...#", "#####"] as Array[String])
			World.load_terrain(level["terrain"])
			# He stands at the far side of his lair from his den: the walkable
			# cell nearest its door at least 8 off his den.
			var start := door
			var best := 999
			for y in range(0, 64):
				for x in range(0, 64):
					var c := Vector2i(x, y)
					if World.is_walkable(c) and World.is_free(c) and World.distance(c, den) >= 8 and World.distance(c, door) < best:
						best = World.distance(c, door)
						start = c
			var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)
			spec["name"] = ("Apex_" + kind).validate_node_name()  # As Apex._lay names him: his name seeds his roll.
			spec["tile"] = start
			spec["home"] = den
			Level.arm(spec)
			var boss := EntityFactory.build(spec) as Monster
			_room.add_child(boss)
			World.spawn(boss, start)
			if mode == "careless":
				var roll: Array = rolls[kind]
				_check(World.attack_ticks_of(boss) == int(roll[0]) and absf(boss.boldness - float(roll[1])) < 0.005 and boss.reaction_ticks == int(roll[2]),
					"%s: his roll as the server lays him: attack_ticks %d, boldness %.2f, reaction %d (%d, %.3f, %d)" % [
					boss.name, roll[0], roll[1], roll[2], World.attack_ticks_of(boss), boss.boldness, boss.reaction_ticks])
			var at := Apex._free_near(start)
			var player := EntityFactory.build(SPECS["P"].merged({"name": "P", "tile": at})) as Player
			_room.add_child(player)
			World.spawn(player, at)
			player.protected = false
			player.max_hp = 1000
			player.hp = 1000
			player.slots[Items.RIGHT_HAND] = "sword"
			var held := int(floor(0.14 * boss.max_hp))
			boss.hp = held
			boss.target = player
			if boss is OldWolf:
				boss._pace = 8.0  # The grey outwalks her (home in 6.3 s, no blow landed): slowed so she keeps beside him; the rule here is his bite, not his speed.
			_damage_log.clear()
			var next_strike := 0
			var started := false
			var walked := 0
			var blows := 0
			var bites := 0
			var untold := 0
			for i in 900:
				var line: Array[Vector2i] = []
				for id: int in World._telegraphs:
					if World._telegraphs[id]["source"] == boss:
						line.append_array(World.told_cells(id))
				var winding := World.winding(boss)
				var told := not line.is_empty() or not winding.is_empty()
				if mode == "answering" and not line.is_empty() and World.struck_cell(player) in line:
					_step_clear(player, boss, line)
				elif mode == "answering" and not winding.is_empty() and winding["target"] == player:
					var way := Senses.way_toward(boss.tile, player.tile)
					if not World.try_move(player, way):
						_step_clear(player, boss, [World.struck_cell(player)] as Array[Vector2i])
				elif World.distance(player.tile, boss.tile) <= 1:
					if World.tick >= next_strike:
						World.face(player, boss.tile - player.tile)
						if World.try_attack(player, boss):
							next_strike = World.tick + World.attack_ticks_of(player)
				elif World.tick >= player.next_move_tick and (mode == "careless" or not told):
					var path := World.find_path(player.tile, boss.tile, true, null, 6000, false, {}, false)
					if not path.is_empty():
						World.try_move(player, path[0] - player.tile)
				var n0 := _damage_log.size()
				# On his walk: broken off, not yet at his den (within its "near")
				# nor barred from it (at bay): cornered, he fights his whole set.
				var on_walk: bool = boss.get("_wallow_from") != null and World.distance(boss.tile, den) > int((OldWolf.DEN_RULE if boss is OldWolf else GreatBear.DEN_RULE)["near"]) 						and not bool(boss.get("_wallow_at_bay"))
				World.step()
				if on_walk:
					started = true
					walked += 1
				elif started:
					break  # At his den: cornered, he fights; the walk is over.
				for k in range(n0, _damage_log.size()):
					var d: Dictionary = _damage_log[k]
					if not on_walk:
						continue
					if d["entity"] == boss and d["source"] == player:
						blows += 1
					elif d["entity"] == player and d["source"] == boss:
						bites += 1
						if not told:
							untold += 1
				if boss.hp > 0 and boss.hp < held:
					boss.hp = held  # Held: the whole walk seen.
				player.hp = maxi(player.hp, 900)
			print("  %s, %s: walked %.1f s, her blows on him %d, his bites back %d (%d untold)" % [kind, mode, walked / 10.0, blows, bites, untold])
			if mode == "careless":
				_check(started and blows >= 2 and bites >= 1 and bites <= blows and untold == 0,
					"%s's walk, careless: %d bites back for %d blows that landed, every one told (%d untold)" % [kind, bites, blows, untold])
			else:
				_check(started and blows >= 1 and bites == 0,
					"%s's walk, answering: each told bite stepped out of, none lands (%d), her blows landing (%d)" % [kind, bites, blows])
	DayNight.reset()
	Monster.idling = true


## 806 amended (20): a striker freed mid-fight (a companion felled and taken
## home, a player gone) is nobody, and the struck body's tick runs on
## (playtest's joined crypt run, 11-12: Brand's stand handed the freed one to
## Apex.to_den's typed argument and stopped every tick after).
func _test_freed_striker() -> void:
	print("%s== a striker freed mid-fight: forgotten, and Brand's tick runs on ==" % char(10))
	Monster.idling = false
	var rows: Array[String] = ["############", "#..........#", "#.x...P....#", "#..........#", "############"]
	var e := _build(rows, {"x": {"named": "brand", "kind": "robber_brute", "props": Level.MONSTER_TYPES["robber_brute"].duplicate()}})
	var brand: Monster = e["x"][0]
	var player: GridEntity = e["P"][0]
	_check(brand.stands, "Brand's row stands")
	brand.sight_range = 7  # _build leaves its monsters blind (sight 0): he must be able to see her.
	brand.senses.cone_cos = -1.0
	var striker := EntityFactory.build(SPECS["P"].merged({"name": "Striker", "tile": Vector2i(2, 1)})) as Player
	_room.add_child(striker)
	World.spawn(striker, Vector2i(2, 1))
	brand.hp = maxi(2, roundi(brand.max_hp * 0.1))  # Low: his stand's rule is weighed every tick.
	World.damage(brand, 1, striker)
	_check(brand.struck_by == striker, "struck: the striker kept")
	World.despawn(striker)
	striker.free()
	_check(brand.struck_by == null, "the striker freed: struck_by reads nobody")
	var fought := -1
	for i in 30:
		World.step()
		if fought < 0 and brand.target == player:
			fought = i
	_check(fought >= 0, "his tick runs on: he takes up the one he sees (tick %d; target %s)" % [fought, brand.target])
	# The same read in the great bear's and the old grey's den walk (Apex.to_den with struck_by, every tick;
	# shipped in v0.1.211), the boar king's (_bit_by), and, through the same field, Apex.den_foe's
	# _den_able and a pack's escort (_covers): each struck by one then freed, its ticks run after.
	DayNight.set_hour(12.0)
	for symbol: String in ["B", "G", "K"]:
		var arena: Array[String] = ["##############", "#............#", "#............#", "#............#", "#............#", "##############"]
		arena[2] = "#..%s....P....#" % symbol
		var f := _build(arena)
		var beast: Monster = f[symbol][0]
		var her: GridEntity = f["P"][0]
		beast.sight_range = 8  # _build leaves its monsters blind (sight 0).
		beast.senses.cone_cos = -1.0
		her.max_hp = 9999
		her.hp = 9999
		var hitter := EntityFactory.build(SPECS["P"].merged({"name": "Hitter" + symbol, "tile": Vector2i(4, 1)})) as Player
		_room.add_child(hitter)
		World.spawn(hitter, Vector2i(4, 1))
		World.damage(beast, 1, hitter)
		var kept: bool = beast.struck_by == hitter and (symbol != "K" or beast.get("_bit_by") == hitter)
		World.despawn(hitter)
		hitter.free()
		var none: bool = beast.struck_by == null and (symbol != "K" or beast.get("_bit_by") == null)
		var took := -1
		for i in 60:
			World.step()
			if took < 0 and beast.target == her:
				took = i
		_check(kept and none and took >= 0,
			"%s: struck, then its striker freed: struck_by%s reads nobody, and its tick runs on to the one it sees (kept %s, none %s, tick %d, target %s)"
			% [str(beast.spawn_spec.get("kind", "")), " and _bit_by" if symbol == "K" else "", kept, none, took, beast.target])
	# A target freed while a room keeper stands outside its room (a skeleton guard, the draugr; live since
	# v0.1.190): its leash handed the freed one to _answering's typed argument, every tick someone was in sight.
	var yard: Array[String] = ["##############", "#............#", "#.g......P...#", "#............#", "##############"]
	var y := _build(yard)
	var guard: Monster = y["g"][0]
	var seer: GridEntity = y["P"][0]
	guard.keeps_room = true
	guard._room = Rect2i(1, 1, 3, 3)
	World._relocate(guard, Vector2i(6, 2))
	guard.free_pos = Vector2(guard.tile)
	var fled := EntityFactory.build(SPECS["P"].merged({"name": "Fled", "tile": Vector2i(6, 1)})) as Player
	_room.add_child(fled)
	World.spawn(fled, Vector2i(6, 1))
	guard.target = fled
	World.despawn(fled)
	fled.free()
	_check(guard._beyond_leash() == true and seer.spawned,
		"a room keeper outside its room, its target freed: its leash reads it beyond, and nobody freed is handed on")
	# A pack's escort whose own foe was freed while its lead walks home (live since v0.1.211): _covers(target).
	var den_walk: Array[String] = ["##############", "#............#", "#.G..w..P....#", "#............#", "##############"]
	var d := _build(den_walk)
	var lead: Monster = d["G"][0]
	var wolf: Animal = d["w"][0]
	var hers: GridEntity = d["P"][0]
	wolf.escort_lead = lead
	lead._wallow_from = hers
	lead._wallow_tick = World.tick
	lead.target = null
	var foe_gone := EntityFactory.build(SPECS["P"].merged({"name": "FoeGone", "tile": Vector2i(6, 1)})) as Player
	_room.add_child(foe_gone)
	World.spawn(foe_gone, Vector2i(6, 1))
	wolf.target = foe_gone
	World.despawn(foe_gone)
	foe_gone.free()
	wolf.struck_by = hers
	wolf.struck_tick = World.tick
	wolf.hurt_tick = World.tick
	wolf.senses.heard.append({"tick": World.tick, "kind": &"fight", "at": wolf.tile, "radius": 1, "source": hers})
	var covered := wolf._escort_target()
	_check(covered == hers, "an escort whose own foe was freed while its lead walks home: it covers on whoever struck it (%s)" % [covered])


## 806 amended (19): a monster leaving idle says why in the server log, once,
## naming nobody but monsters (playtest's joined crypt walk, 11-12).
func _test_alert_note() -> void:
	print("%s== a monster leaving idle says why, once, and names no player ==" % char(10))
	Monster.idling = false
	var e := _build(["###########", "#.........#", "#.........#", "#.........#", "#.........#", "###########"])
	var player := EntityFactory.build(SPECS["P"].merged({"name": "Tourbot", "tile": Vector2i(7, 2)})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(7, 2))
	var spec: Dictionary = SPECS["x"].duplicate(true)
	spec["props"] = (Level.MONSTER_TYPES[spec["kind"]] as Dictionary).duplicate()
	spec.merge({"name": "Robber9", "tile": Vector2i(5, 2)}, true)
	var foe := EntityFactory.build(spec) as Monster
	_room.add_child(foe)
	World.spawn(foe, Vector2i(5, 2))
	World.face(foe, Vector2i(1, 0))
	for i in 20:
		World.step()
		if foe.alert_notes > 0:
			break
	for i in 20:
		World.step()
	_check(foe.alert_why in ["sees a player (2 cells)", "glimpses something at (7, 2) (2 cells)"] and foe.alert_notes == 1 and not foe.alert_why.contains("Tourbot"),
		"in sight of her: one line, what it saw and where, no name, nothing more while it fights (%d, %s)" % [foe.alert_notes, foe.alert_why])
	_check(Monster.alert_who(foe) == "Robber9" and Monster.alert_who(player) == "a player",
		"a monster by its name, a player as a player (%s, %s)" % [Monster.alert_who(foe), Monster.alert_who(player)])
	World.despawn(player)
	player.queue_free()
	var ear := EntityFactory.build(spec.merged({"name": "Robber8", "tile": Vector2i(2, 4)}, true)) as Monster
	_room.add_child(ear)
	World.spawn(ear, Vector2i(2, 4))
	World.face(ear, Vector2i(-1, 0))
	World.noise(Vector2i(6, 4), Senses.NOISE_DOOR_STRUCK, &"door_struck", null)
	for i in 10:
		World.step()
	_check(ear.alert_notes == 1 and ear.alert_why == "hears door struck at (6, 4) (4 cells)",
		"a door struck out of its sight: one line, what and where (%d, %s)" % [ear.alert_notes, ear.alert_why])


## Decision 897's holders not yet forgetting, each its tree's own take on
## 897 (the coordinator's order): class -> fields. The drift check fails on a
## field that no forget() clears and is not listed here, and on one listed
## here that is now cleared, so the list only shrinks.
const DESPAWN_PENDING := {
}


## Decision 897: whatever leaves the world (World.despawn), every entity that
## held it forgets it, in every loaded zone; a despawn mid-step is told at
## the step's end; no field typed as an entity escapes forget() (drift).
func _test_despawn_forget() -> void:
	print("%s== 897: whatever leaves the world, every holder forgets it ==" % char(10))
	Monster.idling = false
	var rows: Array[String] = ["##########", "#........#", "#.x.w.B..#", "#...kP...#", "#.u...K..#", "##########"]
	var e := _build(rows)
	var robber: Monster = e["x"][0]
	var wolf: Animal = e["w"][0]
	var skel: Monster = e["k"][0]
	var player: GridEntity = e["P"][0]
	var draugr: Draugr = e["u"][0]
	var king: BoarKing = e["K"][0]
	var leaver := EntityFactory.build(SPECS["P"].merged({"name": "Leaver", "tile": Vector2i(7, 1)})) as Player
	_room.add_child(leaver)
	World.spawn(leaver, Vector2i(7, 1))
	robber.target = leaver
	robber._provoked = leaver
	robber._blocked_by = leaver
	robber._rally = leaver
	robber.struck_by = leaver
	robber._quarry = leaver
	wolf._foe = leaver
	wolf._prey = leaver
	wolf.shelter_lead = leaver
	king._bit_by = leaver
	player.action_order = GridEntity.Order.ATTACK
	player.action_target = leaver
	World.despawn(leaver)  # Outside a step: told at once.
	var held: Array[String] = []
	for pair: Array in [[robber, "target"], [robber, "_provoked"], [robber, "_blocked_by"], [robber, "_rally"], [robber, "struck_by"],
			[robber, "_quarry"], [wolf, "_foe"], [wolf, "_prey"], [wolf, "shelter_lead"], [king, "_bit_by"], [player, "action_target"]]:
		if (pair[0] as Object).get(pair[1]) != null:
			held.append("%s.%s" % [(pair[0] as Node).name, pair[1]])
	_check(held.is_empty() and player.action_order == GridEntity.Order.NONE,
			"a player leaving: every hold on her let go at once (still held: %s; her order %s)" % [held, player.action_order])
	leaver.free()
	# A beast gone: the king's engager and the draugr's retinue let it go.
	king._engager = wolf
	draugr._retinue.append(wolf)
	World.despawn(wolf)
	_check(king._engager == null and not draugr._retinue.has(wolf), "a wolf gone: the king's engager and the draugr's retinue let it go")
	wolf.free()
	# Mid-step: her blow kills the skeleton inside World.step; the one holding
	# it is told at the step's end, never mid-tick.
	skel.hp = 1
	robber.shelter_lead = skel
	World.order_attack(player, skel)
	var gone_at := -1
	for i in 30:
		World.step()
		if not skel.spawned:
			gone_at = i
			break
	_check(gone_at >= 0 and robber.shelter_lead == null and World._gone_this_step.is_empty() and not World._stepping,
			"a skeleton killed inside a step: gone at tick %d, its holder told by the step's end (held %s)" % [gone_at, robber.shelter_lead])
	_test_despawn_drift()
	_test_despawn_cost()
	Monster.idling = true


## 897's drift check: every class of sim/ under GridEntity, each field typed as
## an entity (or an array or dictionary of them): set to one, forget(it), cleared.
func _test_despawn_drift() -> void:
	var classes := {}
	for row: Dictionary in ProjectSettings.get_global_class_list():
		classes[str(row["class"])] = row
	var failing: Array[String] = []
	var checked := 0
	for name: String in classes:
		if not _entity_class(name, classes) or not str(classes[name]["path"]).begins_with("res://sim/"):
			continue
		var script: Script = load(str(classes[name]["path"]))
		if script == null or not script.can_instantiate():
			continue
		var holder: Object = script.new()
		for prop: Dictionary in holder.get_property_list():
			if not (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var field := str(prop["name"])
			var held := ""
			var shape := ""
			if int(prop["type"]) == TYPE_OBJECT and _entity_class(str(prop["class_name"]), classes):
				held = str(prop["class_name"])
				shape = "field"
			elif int(prop["type"]) == TYPE_ARRAY and _entity_class(str(prop["hint_string"]).get_slice(":", str(prop["hint_string"]).get_slice_count(":") - 1), classes):
				held = str(prop["hint_string"]).get_slice(":", str(prop["hint_string"]).get_slice_count(":") - 1)
				shape = "array"
			elif int(prop["type"]) == TYPE_DICTIONARY and _entity_class(str(prop["hint_string"]).get_slice(";", 0).get_slice(":", str(prop["hint_string"]).get_slice(";", 0).get_slice_count(":") - 1), classes):
				held = str(prop["hint_string"]).get_slice(";", 0).get_slice(":", str(prop["hint_string"]).get_slice(";", 0).get_slice_count(":") - 1)
				shape = "dictionary"
			if held == "" or not classes.has(held) and held != "GridEntity":
				continue
			var dummy: GridEntity = (load(str(classes[held]["path"])) as Script).new()
			match shape:
				"field":
					holder.set(field, dummy)
				"array":
					(holder.get(field) as Array).append(dummy)
				"dictionary":
					(holder.get(field) as Dictionary)[dummy] = null
			holder.call("forget", dummy)
			var still := false
			match shape:
				"field":
					still = holder.get(field) == dummy
				"array":
					still = (holder.get(field) as Array).has(dummy)
				"dictionary":
					still = (holder.get(field) as Dictionary).has(dummy)
			checked += 1
			if still:
				failing.append("%s.%s" % [name, field])
			match shape:
				"field":
					holder.set(field, null)
				"array":
					(holder.get(field) as Array).erase(dummy)
				"dictionary":
					(holder.get(field) as Dictionary).erase(dummy)
			dummy.free()
		if holder is Node:
			(holder as Node).free()
	var drift: Array[String] = []
	for each in failing:
		var cls := each.get_slice(".", 0)
		var fld := each.get_slice(".", 1)
		if not (DESPAWN_PENDING.has(cls) and fld in DESPAWN_PENDING[cls]):
			drift.append(each)
	var stale: Array[String] = []
	for cls: String in DESPAWN_PENDING:
		for fld: String in DESPAWN_PENDING[cls]:
			if not ("%s.%s" % [cls, fld]) in failing:
				stale.append("%s.%s" % [cls, fld])
	print("[897] drift: %d entity-typed fields checked; not forgotten %s" % [checked, failing])
	_check(checked > 20 and drift.is_empty() and stale.is_empty(),
			"every entity-typed field is forgotten (%d checked; new fields not forgotten %s; pending now forgotten, take them off DESPAWN_PENDING: %s)" % [checked, drift, stale])


func _entity_class(name: String, classes: Dictionary) -> bool:
	var at := name
	for i in 12:
		if at == "GridEntity":
			return true
		if not classes.has(at):
			return false
		at = str(classes[at]["base"])
	return false


## 897's cost, a bound (perf's ask): 1,000 despawns over a zone of a few hundred.
func _test_despawn_cost() -> void:
	var rows: Array[String] = []
	for y in 18:
		rows.append("#" + ("c".repeat(18) if y > 0 and y < 17 else "#".repeat(18)) + "#")
	rows[1] = "#P" + "c".repeat(16) + ".#"
	_build(rows)
	var at := Vector2i(18, 1)
	var spent := 0
	for i in 1000:
		var crate := EntityFactory.build(SPECS["c"].merged({"name": "Gone%d" % i, "tile": at}))
		_room.add_child(crate)
		World.spawn(crate, at)
		var t := Time.get_ticks_usec()
		World.despawn(crate)
		spent += Time.get_ticks_usec() - t
		crate.free()
	var each := spent / 1000.0
	print("[897] cost: %.1f us a despawn over %d entities in the zone" % [each, World._entities.size()])
	_check(each < 5000.0, "a despawn's pass over %d entities: %.1f us (bound 5000)" % [World._entities.size(), each])


## 806 amended (20)'s walk home (the coordinator's ask, 11-12: playtest's
## bots cannot wear a bear under 11 hp, so the joined walk was dropped): the
## great bear and the old grey under DEN_BELOW, their striker gone (left and
## freed), walk to their den. Twice each: the striker freed mid-walk (the
## box's case: the one it broke off from), and freed before it saw anyone.
func _test_freed_striker_den_walk() -> void:
	print("%s== under 15%%, its striker gone (freed): it walks to its den ==" % char(10))
	Monster.idling = false
	DayNight.set_hour(12.0)
	for symbol: String in ["B", "G"]:
		for mid_walk: bool in [true, false]:
			var arena: Array[String] = ["##########################", "#........................#", "#........................#",
				"#........................#", "#........................#", "##########################"]
			arena[2] = "#" + ".".repeat(19) + symbol + "P...#"
			var f := _build(arena)
			var beast: Monster = f[symbol][0]
			var striker: GridEntity = f["P"][0]
			var den := Vector2i(2, 2)
			beast.set("den", den)
			beast.sight_range = 8  # _build leaves its monsters blind (sight 0).
			beast.senses.cone_cos = -1.0
			striker.max_hp = 9999
			striker.hp = 9999
			var held := int(floor(0.14 * beast.max_hp))
			beast.hp = held
			World.damage(beast, 1, striker)
			held = beast.hp
			var broke := not mid_walk
			if mid_walk:
				beast.target = striker
				for i in 20:
					World.step()
					if beast.get("_wallow_from") == striker:
						broke = true
						break
			World.despawn(striker)
			striker.free()
			var cleared: bool = beast.struck_by == null and beast.get("_wallow_from") == null
			var start := beast.tile
			var near := int((GreatBear.DEN_RULE if symbol == "B" else OldWolf.DEN_RULE)["near"])
			var reached := -1
			for i in 600:
				World.step()
				if beast.hp > 0 and beast.hp < held:
					beast.hp = held
				if World.distance(beast.tile, den) <= near:
					reached = i
					break
			_check(broke and cleared and reached >= 0,
				"%s at %d of %d, its striker freed %s: struck_by and its walk's foe read nobody, and it walks home from %s to its den %s (%s)" % [
					str(beast.spawn_spec.get("kind", "")), held, beast.max_hp, "mid-walk" if mid_walk else "before it saw anyone",
					start, den, "in %.1f s" % (reached / 10.0) if reached >= 0 else "never in 60 s, at %s" % beast.tile])
	DayNight.reset()
	Monster.idling = true


## 790 amended (10) (playtest's open-air crouch run, 11-13: a robber due east of a
## player facing south backstabbed her 26 minutes and never lunged, the rear
## half's edge read through the bodies' drift): a robber chooses his backstab
## only when clearly behind her, past about 110 degrees from her facing;
## side-on he lunges, told; a hair either side of side-on, on ten seeds, is
## the lunge every time; once chosen for a strike the choice stands.
func _test_backstab_clearly_behind() -> void:
	print("%s== 790 amended (10): a robber backstabs only when clearly behind; side-on he lunges ==" % char(10))
	# Side-on: she faces south, he stands due beside her (the hills' run).
	var pair := _lunge_room()
	var robber: Monster = pair[0]
	var player: Player = pair[1]
	player.facing = Vector2i(0, 1)
	robber.next_attack_tick = 0
	robber._strike()
	var id := int(robber._ambush.get("telegraph", 0))
	_check(str(robber._ambush.get("move", "")) == "lunge" and World._telegraphs.has(id) and World.winding(robber).is_empty(),
		"side-on he lunges, told (%s), the crouch's tell" % robber._ambush.get("move", "nothing"))
	# Clearly behind: she faces away from him.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	player.facing = Vector2i(1, 0)
	robber.next_attack_tick = 0
	robber._strike()
	_check(robber._ambush.is_empty() and int(World.winding(robber).get("bonus", 0)) == robber.backstab_damage and robber.backstab_damage > 0,
		"behind her he winds up his backstab, told (bonus %d)" % int(World.winding(robber).get("bonus", 0)))
	# A hair either side of side-on, ten seeds: never the backstab.
	var rng := RandomNumberGenerator.new()
	var backstabs := 0
	for k in 10:
		rng.seed = k
		var hair := rng.randf_range(0.001, 0.05)
		for side: float in [-1.0, 1.0]:
			for way: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
				var across := Vector2(-way.y, way.x)
				if Monster.clearly_behind_offset(across + Vector2(way) * side * hair, way):
					backstabs += 1
	_check(backstabs == 0, "a hair either side of side-on, ten seeds and four facings: the lunge every time (%d backstabs)" % backstabs)
	# The edge itself, about 110 degrees: 100 is not behind, 120 is.
	var at := func(degrees: float) -> Vector2: return Vector2.RIGHT.rotated(deg_to_rad(degrees))
	_check(not Monster.clearly_behind_offset(at.call(100.0), Vector2i(1, 0)) and Monster.clearly_behind_offset(at.call(120.0), Vector2i(1, 0))
		and Monster.clearly_behind_offset(at.call(180.0) * 3.0, Vector2i(1, 0)),
		"past about 110 degrees from her facing he is behind, short of it not, at any distance")
	# Chosen once a strike: she turns her back after he chose; he keeps the lunge till it lapses.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	player.facing = Vector2i(0, 1)
	_check(not robber._chooses_backstab(), "side-on: he chooses the lunge")
	player.facing = Vector2i(1, 0)
	World.tick += Monster.STRIKE_CHOICE_TICKS - 1
	var kept := not robber._chooses_backstab()
	World.tick += 2
	_check(kept and robber._chooses_backstab(), "she turned: he keeps the lunge for that strike, then chooses again (the backstab)")


## Decision 898 (ui-design's dry run of two robbers, 11-12: one's lunge
## through her struck his mate behind her, and the second killed him): a told
## strike never begins through a mate. (1) His mate behind her on his line:
## no lunge begun (World.telegraph refuses it); in play a blow winds up or he
## goes round within 20 ticks, never a lunge through him, and the mate
## unhurt over 60. (2) A mate never steps into a told line from outside it
## (World._into_mates_tell), but steps elsewhere; one put into it (a shove)
## is struck, as decision 810 has it. (3) The draugr spares nobody.
func _test_lunge_spares_mate() -> void:
	print("%s== 898: a told strike never begins through a standing mate ==" % char(10))
	var rows: Array[String] = ["##############", "#............#", "#.x.x........#", "#............#", "##############"]
	var e := _build(rows, {"x": {"facing": Vector2i(1, 0)}})
	var robber: Monster = null
	var mate: Monster = null
	for each: Monster in e["x"]:
		if each.tile == Vector2i(2, 2):
			robber = each
		else:
			mate = each
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	player.facing = Vector2i(-1, 0)
	robber.target = player
	_check(robber._mate_of(mate) and robber.tell_cuts_mate([Vector2i(3, 2), Vector2i(4, 2)] as Array[Vector2i]),
		"his mate at (4, 2), behind her on his line, is one")
	_check(not robber.begin_lunge(player) and _telegraph_cells("lunge").is_empty() and not robber.ambushing(),
		"no lunge begun through him, nothing told")
	# In play: a blow or a way round, never the lunge; the mate unhurt.
	Monster.idling = false
	robber.temper = Monster.Temper.BOLD
	robber.boldness = 1.0
	robber.sight_range = 8
	robber.senses.cone_cos = -1.0
	mate.acts = false  # He stands in the line; he never steps out of it.
	player.max_hp = 1000
	player.hp = 1000
	player.protected = false
	var mate_hp := mate.hp
	var start := robber.tile
	var acted := -1
	var lunged := false
	for i in 60:
		World.step()
		player.hp = 1000
		lunged = lunged or not _telegraph_cells("lunge").is_empty() and robber.tell_cuts_mate(_telegraph_cells("lunge"))
		if acted < 0 and (not World.winding(robber).is_empty() or robber.tile != start or robber.ambushing()):
			acted = i
	_check(not lunged and mate.hp == mate_hp, "over 60 ticks no lunge through his mate, and the mate unhurt (%d of %d)" % [mate.hp, mate_hp])
	_check(acted >= 0 and acted <= 20, "a blow wound up or a step round within 20 ticks, no standoff (at tick %d)" % acted)
	Monster.idling = true
	# A mate who walks into it after it is told: struck (810).
	e = _build(rows, {"x": {"facing": Vector2i(1, 0)}})
	for each: Monster in e["x"]:
		if each.tile == Vector2i(2, 2):
			robber = each
		else:
			mate = each
	_move_to(mate, Vector2i(4, 3))
	player = EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(3, 2))
	robber.target = player
	_check(robber.begin_lunge(player), "his line clear: begun")
	# 898's other half: his mate never steps into the told line from outside it; elsewhere he steps.
	mate.next_move_tick = 0
	_check(not World.try_move(mate, Vector2i(0, -1)) and mate.tile == Vector2i(4, 3), "his mate does not step into the told line (%s)" % mate.tile)
	_check(World.try_move(mate, Vector2i(1, 0)) and mate.tile == Vector2i(5, 3), "but steps elsewhere (%s)" % mate.tile)
	var before := World.tick
	World.tick = int(robber._ambush["lands"])
	mate.next_move_tick = 0
	_check(not World.try_move(mate, Vector2i(-1, -1)) and mate.tile == Vector2i(5, 3),
		"nor on the tick it lands, before it resolves (%s)" % mate.tile)
	World.tick = before
	_move_to(mate, Vector2i(4, 2))  # Put in it (a shove, a knock): struck, 810 whole.
	mate_hp = mate.hp
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(mate.hp == mate_hp - 3, "his mate put into the told line: struck, as 810 has it (%d of %d)" % [mate.hp, mate_hp])
	# The draugr spends his dead.
	var draugr := Draugr.new()
	_check(robber.spares(mate) and not draugr.spares(mate), "a robber spares his mate; the draugr spares nobody, his dead included (his override)")
	draugr.free()


## Decision 899 (ui-design's fists trial, 11-12: the robber she punched went
## round her 2.0 s, FLANK_PATIENCE_TICKS, and never swung): with a mate beside
## her, one struck within flank_patience_ticks never goes round her
## (_front_ticks 0): it fights from her front, a wind-up or a lunge begun
## within 15 ticks. The mate she does not strike still goes round.
func _test_struck_foe_fights_front() -> void:
	print("%s== 899: the robber she cuts fights from her front; his mate still goes round ==" % char(10))
	Monster.idling = false
	var rows: Array[String] = ["##########", "#........#", "#........#", "#........#", "#........#", "##########"]
	var e := _build(rows)
	var robbers: Array[Monster] = []
	for at: Vector2i in [Vector2i(3, 3), Vector2i(3, 2)]:
		var spec := Level._spec_for("monster_robber", Level.MONSTER_TYPES)
		spec["tile"] = at
		var robber := EntityFactory.build(spec) as Monster
		_room.add_child(robber)
		World.spawn(robber, at)
		robber.temper = Monster.Temper.BOLD
		robber.boldness = 1.0
		robber.max_hp = 1000
		robber.hp = 1000
		robber.sight_range = 8
		robber.senses.cone_cos = -1.0
		robbers.append(robber)
	var foe := robbers[0]  # In front of her, west: the one she cuts.
	var mate := robbers[1]  # Beside her, north-west, never struck.
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1"})) as Player
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 3))
	player.facing = Vector2i(-1, 0)
	player.max_hp = 100000
	player.hp = 100000
	player.protected = false
	# Not alone (806 amended (22): on a player alone the mate would hold off): a
	# second player 4 off, standing, so the band's share is a party's.
	var friend := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player2"})) as Player
	_room.add_child(friend)
	World.spawn(friend, Vector2i(8, 1))
	friend.max_hp = 100000
	friend.hp = 100000
	for robber in robbers:
		robber.target = player
	World.step()  # They take her up (their _noticed_tick).
	var struck_back := -1
	var foe_round := 0
	var mate_round := 0
	for i in 40:
		if i % 10 == 0:
			World.damage(foe, 1, player, &"attack")  # Her cut lands on him, every second.
		World.step()
		player.hp = 100000
		foe_round = maxi(foe_round, foe._front_ticks)
		mate_round = maxi(mate_round, mate._front_ticks)
		if struck_back < 0 and (not World.winding(foe).is_empty() or foe.ambushing()):
			struck_back = i
	_check(struck_back >= 0 and struck_back <= 15 and foe_round == 0,
		"the robber she cuts strikes from her front within 15 ticks, never going round (at %d, going round %d)" % [struck_back, foe_round])
	_check(mate_round > 0, "his mate, never struck, still goes round her (going round %d ticks)" % mate_round)
	Monster.idling = true


## Decision 899 (combat's dagger row, the coordinator's ruling 11-12): a
## dagger's double from behind also counts against a robber standing open
## after a lunge she stepped out of; after one that struck her, it does not.
func _test_dagger_open_after_miss() -> void:
	print("%s== 899: the dagger's double on a robber open after a lunge she stepped out of ==" % char(10))
	var cut := func(robber: Monster, player: Player) -> int:
		robber.max_hp = 1000
		robber.hp = 1000
		player.next_attack_tick = 0
		World._try_hit(player, robber, 10, false)
		World._resolve_hits()  # A blow is queued, and lands as the step resolves its hits.
		return 1000 - robber.hp
	# Missed: she stepped aside; open, and her dagger's cut doubles.
	var pair := _lunge_room()
	var robber: Monster = pair[0]
	var player: Player = pair[1]
	player.slots[Items.RIGHT_HAND] = "dagger"
	_check(robber.begin_lunge(player), "begun")
	_move_to(player, Vector2i(3, 3))
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(robber.open_after_miss() and not World.is_behind(player, robber), "missed: open after a miss, she is not behind him")
	var open_cut: int = cut.call(robber, player)
	World.tick += int(robber.lunge["recover"])
	_check(not robber.open_after_miss(), "the opening past: no longer")
	var plain_cut: int = cut.call(robber, player)
	_check(plain_cut > 0 and open_cut >= 2 * plain_cut - 1,
		"her dagger's cut doubled in the opening (%d against %d after it)" % [open_cut, plain_cut])
	# Landed: open too, but no double.
	pair = _lunge_room()
	robber = pair[0]
	player = pair[1]
	player.slots[Items.RIGHT_HAND] = "dagger"
	player.max_hp = 1000
	player.hp = 1000
	_check(robber.begin_lunge(player), "begun again")
	for i in int(robber.lunge["windup"]):
		World.tick += 1
		robber._tend_ambush()
	_check(robber.ambushing() and not robber.open_after_miss(), "landed: he stands open, but not after a miss")
	var landed_cut: int = cut.call(robber, player)
	_check(landed_cut < open_cut, "so her cut is plain (%d against %d)" % [landed_cut, open_cut])


## 806 amended (21) (the coordinator's ruling on combat's duel7 pair, 11-12):
## Crake and Mott both rolled cautious, on a player who stands 3 off them.
## Each held back for another at her (806 amended (16)), so they stared five
## seconds and walked home. Now the one who held first presses (in reach of
## her within the standoff's 50 ticks), and, she alone, the other holds off his
## turn (806 amended (22): one of the band on a player alone), never in her
## reach. A lone holder, a mate near but not in it, holds as before; and a pair
## on two players holds as before ("a pair of cautious ones against two",
## unchanged).
func _test_two_holders() -> void:
	print("%s== two cautious robbers on one standing player: the first holder presses, the other holds off his turn ==" % char(10))
	var rows: Array[String] = ["#".repeat(16)]
	for y in 9:
		rows.append("#" + ".".repeat(14) + "#")
	rows.append("#".repeat(16))
	for pair: bool in [true, false]:
		_build(rows)
		var robbers: Array[Monster] = []
		for each: Array in [["crake", Vector2i(8, 3)], ["mott", Vector2i(8, 7)]]:
			var spec := Level._spec_for("monster_robber", Level.MONSTER_TYPES)
			spec["name"] = str(each[0]).capitalize()
			spec["tile"] = each[1]
			spec["named"] = each[0]
			Level.arm(spec)
			var robber := EntityFactory.build(spec) as Monster
			_room.add_child(robber)
			World.spawn(robber, each[1])
			robber.boldness = 0.05  # Rolled cautious: each holds back for another at her.
			robber.temper = Monster.Temper.CAUTIOUS
			robber.sight_range = 9
			robber.senses.cone_cos = -1.0
			robbers.append(robber)
		if not pair:
			robbers[1].acts = false  # Near (his mate), but never in it: blind, a call would bring him (806am16's lone holder).
		var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1", "label": "Tove"})) as Player
		_room.add_child(player)
		World.spawn(player, Vector2i(5, 5))  # 3 off each, and she stands.
		player.max_hp = 1000
		player.hp = 1000
		player.protected = false
		var in_reach := [-1, -1]
		var band_held := [0, 0]  # 806 amended (22): ticks each held off his turn.
		var held := 0
		var first_held := -1
		var lines: Array[String] = []  # 392 amended (9): its [hold] and [press] lines.
		for i in 50:
			var before := World.logged
			World.step()
			for line: String in World.recent_logs.slice(World.recent_logs.size() - mini(World.logged - before, World.recent_logs.size())):
				if line.begins_with("[hold]") or line.begins_with("[press]"):
					lines.append("%d %s" % [i, line])
			player.hp = 1000
			for k in 2:
				if in_reach[k] < 0 and World.in_reach(robbers[k], player):
					in_reach[k] = i
				if robbers[k]._holding:
					band_held[k] += 1
			if robbers[0]._held_back_last == World.tick:
				held += 1
				if first_held < 0:
					first_held = i
		print("  %s: in her reach at ticks %s, the first held back %d ticks from tick %d, pressing %s, held off his turn %s ticks" % [
			"two holders" if pair else "a lone holder", in_reach, held, first_held, [robbers[0]._pressing, robbers[1]._pressing], band_held])
		print("  its lines: %s" % [lines])
		var named := lines.filter(func(line: String) -> bool: return "Tove" in line or "Player1" in line)
		_check(named.is_empty(), "392 amended (9): no [hold] or [press] line names the player (%s)" % [named])
		var holds := lines.filter(func(line: String) -> bool: return "[hold]" in line)
		var presses := lines.filter(func(line: String) -> bool: return "[press]" in line)
		if pair:
			var pressed := 0 if robbers[0]._pressing else 1
			_check(robbers[pressed]._pressing and in_reach[pressed] >= 0 and in_reach[1 - pressed] < 0 and band_held[1 - pressed] > 0,
					"two holders on her: one presses and is in her reach within 50 ticks, the other holds off his turn, never in it (806 amended (22); reach %s, held off %s)" % [in_reach, band_held])
			_check(presses.size() == 1 and holds.size() >= 1 and holds.size() <= 2 and lines[0].contains("[hold]")
					and presses[0].contains("presses in on a player"),
					"392 amended (9): a [hold] line as each holds off, then one [press] as the first holder presses in on a player (%s)" % [lines])
		else:
			_check(holds.size() == 1 and presses.is_empty() and holds[0].ends_with("[hold] Crake holds off a player"),
					"392 amended (9): a lone holder, one [hold] line and no [press] (%s)" % [lines])
			# Seen, roused and walked to his ring first (about 13 ticks); from then on he holds every tick.
			_check(in_reach[0] < 0 and first_held >= 0 and first_held <= 20 and held == 50 - first_held and not robbers[0]._pressing,
					"a lone holder, his mate near but not in it: he holds back as 806 amended (16) has it, every tick from his ring (held %d of 50, from tick %d)" % [held, first_held])


## 392 amended (9) (the coordinator's approval, for playtest's joined look of
## 806 amended (21)): --test-foe's kinds may carry a temperament, laid as a
## level entry's "temperament" in place of the draw by name; a bad one is no
## plan. A server line names a body by what it is, never a player's name.
func _test_test_foe_temper() -> void:
	print("%s== --test-foe=robber:cautious: the foe's temperament, told ==" % char(10))
	var plan := Main.test_foe_plan(PackedStringArray(["robber:cautious+robber:cautious", "sword", "2"]))
	_check(plan.get("kinds") == ["robber", "robber"] and plan.get("tempers") == ["cautious", "cautious"]
			and plan.get("offsets") == [Vector2i(3, 0), Vector2i(11, 0)],
			"robber:cautious+robber:cautious,sword,2: two robbers, both told cautious, 8 apart (%s)" % [plan])
	var mixed := Main.test_foe_plan(PackedStringArray(["robber+wolf:bold", "sword", "3"]))
	_check(mixed.get("kinds") == ["robber", "wolf", "wolf"] and mixed.get("tempers") == ["", "bold", "bold"],
			"robber+wolf:bold,sword,3: the robber drawn, each wolf bold (%s)" % [mixed])
	_check(Main.test_foe_plan(PackedStringArray(["robber:brave", "sword"])).is_empty()
			and Main.test_foe_plan(PackedStringArray(["robber:", "sword"])).is_empty()
			and Main.test_foe_plan(PackedStringArray(["robber:cautious:bold", "sword"])).is_empty()
			and Main.test_foe_plan(PackedStringArray([":cautious", "sword"])).is_empty(),
			"a temperament that isn't bold, cautious or cowardly, or a malformed one: no plan")
	_build(["#####", "#...#", "#####"])
	for temper: String in ["cautious", "bold"]:
		var spec := Level._spec_for("monster_robber", Level.MONSTER_TYPES)
		spec["name"] = "Foe"
		spec["temperament"] = temper
		var robber := EntityFactory.build(spec) as Monster
		_room.add_child(robber)
		World.spawn(robber, Vector2i(1, 1))
		_check(robber.temper == Monster.TEMPER_NAMES[temper], "a Foe told %s is %s, whatever its name draws" % [temper, temper])
		World.despawn(robber)
	var player := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Player1", "label": "Tove"})) as Player
	_room.add_child(player)
	var wolf_spec := Level._spec_for("monster_wolf", Level.MONSTER_TYPES)
	wolf_spec["name"] = "Wolf1"
	var wolf := EntityFactory.build(wolf_spec) as Monster
	_room.add_child(wolf)
	_check(World.plain_name(player) == "a player" and World.plain_name(wolf) == "a wolf",
			"World.plain_name: a player is 'a player', never her name; a wolf 'a wolf' (%s, %s)" % [World.plain_name(player), World.plain_name(wolf)])
