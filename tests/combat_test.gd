extends Node
## Swings cost stamina and being winded (decision 597): the cost by the
## weapon's weight against the wielder's own mass, a whiff's more, a
## wind-up's paid as it begins; winded from 0 until back at recover_at,
## with slower steps, weaker blows, no bash and a longer wait for regen; a
## monster pays only by its row's switch. Scripted like physics_test: small
## rooms, World stepped by hand.
##
## Numbers from levels/combat.json: swing_base 3, swing_per_kg 2, ref_mass
## 70, whiff_scale 1.25, recover_at 25, winded_move_scale 1.5,
## winded_blow_scale 0.5, winded_regen_delay 20. A player is 80 kg with 100
## stamina: fists 3, a sword (1.5 kg) ceil(3 + 2 x 1.5 x 70 / 80) = 6, the
## giant axe (5 kg) 12.

const SPECS := {
	"P": {"script": "res://sim/player.gd", "shape": "capsule"},
	"m": {"script": "res://sim/monster.gd", "shape": "capsule"},
	"B": {"script": "res://sim/great_bear.gd", "shape": "capsule", "kind": "great_bear"},
}
const Walk := preload("res://tests/walk.gd")
const NAMES := {"P": "Player", "m": "Dummy", "B": "Bear"}

var _failures := 0
var _room: Node2D


func _ready() -> void:
	World.set_process(false)

	_test_rules_file()
	_test_costs()
	_test_paid_on_a_blow()
	_test_small_blades_tire()
	_test_committed_axe()
	_test_striking_distance()
	_test_winded()
	_test_monsters_switch()
	_test_telegraph_shapes()
	_test_telegraph_outline()
	_test_telegraph_ground()
	_test_telegraph_lifecycle()
	_test_arc_spares_friends()
	_test_axe_arcs()
	_test_flank()
	_test_downed_fire()
	_test_flank_party()
	_test_steadied()
	_test_steadied_axes()
	_test_steadied_chief()
	_test_fight_won()
	_test_tell_truth()
	_test_hurt_line()
	_test_spin()
	_test_spin_throws()
	_test_throws_into_walls()
	_test_test_foe_plan()
	_test_wind_up_range()
	_test_spin_broken()
	_test_dropped_moves()
	_test_throw_and_charge()
	_test_bound_axe()
	_test_level_draugr_armed()
	_test_own_blow()
	_test_other_zone_waits()
	_test_cone_spread()
	_test_draw_held()
	_test_snap_draw()
	_test_lob()
	_test_lob_tap()
	_test_free_blows()
	_test_click_away()
	_test_red_hold()
	_test_wind_up_kept()
	_test_hammer_shove()
	_test_free_chase()
	_test_body_reach()
	_test_free_wind_up_given_up()
	_test_sledge_recover()
	_test_sword_lead()
	_test_windup_slack()
	_test_windup_step()
	_test_down_grace()
	_test_weapon_memory()
	_test_guard_rework()
	_test_told_guard()
	_test_guard_miss_line()
	_test_flanked()
	_test_arts_marks()
	_test_lob_aim_on_client()
	_test_armour()

	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_rules_file() -> void:
	print("\n== the numbers come from levels/combat.json ==")
	_check(is_equal_approx(World.swing_base, 3.0) and is_equal_approx(World.whiff_scale, 1.25) and World.recover_at == 25,
			"swing_base 3, whiff_scale 1.25, recover_at 25 (%s, %s, %s)" % [World.swing_base, World.whiff_scale, World.recover_at])
	World.load_combat_rules('{"swing_base": 5, "recover_at": 40}')
	_check(is_equal_approx(World.swing_base, 5.0) and World.recover_at == 40, "a rules text sets them (5, 40)")
	World.load_combat_rules('{"swing_base": -1, "recover_at": "soon"}')
	_check(is_equal_approx(World.swing_base, 5.0) and World.recover_at == 40, "a value under 0 or not a number keeps what was")
	World.load_combat_rules(FileAccess.get_file_as_string(World.COMBAT_RULES))
	_check(is_equal_approx(World.swing_base, 3.0) and World.recover_at == 25, "the file again: 3, 25")


func _test_costs() -> void:
	print("\n== a swing's cost: the weapon's weight against the wielder's own mass ==")
	var e := _build(["#######", "#P.m..#", "#######"])
	var player: GridEntity = e["P"][0]
	_check(World.swing_cost(player) == 3, "fists: 3 (%d)" % World.swing_cost(player))
	_give(player, "sword")
	_check(World.swing_cost(player) == 6 and World.swing_cost(player, true) == 8,
			"a sword: 6, a whiff 8 (%d, %d)" % [World.swing_cost(player), World.swing_cost(player, true)])
	_clear(player)
	_give(player, "giant_axe")
	_check(World.swing_cost(player) == 12, "the giant axe: 12 (%d)" % World.swing_cost(player))
	var own := player.base_mass
	player.base_mass = 50.0
	var light := World.swing_cost(player)
	player.base_mass = 90.0
	var heavy := World.swing_cost(player)
	player.base_mass = own
	_check(light == 17 and heavy == 11, "a 50 kg build pays 17 for it, a 90 kg one 11 (%d, %d)" % [light, heavy])


func _test_paid_on_a_blow() -> void:
	print("\n== a blow, a whiff and a wind-up are paid for ==")
	var e := _build(["#######", "#Pm...#", "#######"])
	var player: GridEntity = e["P"][0]
	var dummy: GridEntity = e["m"][0]
	_give(player, "sword")
	_blow(player, dummy)
	_check(player.stamina == 94, "a sword blow: 100 -> 94 (%d)" % player.stamina)
	player.next_attack_tick = 0
	World.try_swing(player, Vector2i(-1, 0))
	_check(player.stamina == 86, "a swing at the air: 8 more, 86 (%d)" % player.stamina)
	_clear(player)
	_give(player, "giant_axe")
	player.stamina = 100
	player.next_attack_tick = 0
	_check(World.try_wind_up(player, dummy) and player.stamina == 88, "the giant axe's wind-up pays 12 as it begins (%d)" % player.stamina)
	for i in World.windup_ticks(player) + 2:
		World.step()
	_check(player.stamina >= 88 and player.wind_up.is_empty(), "and its blow lands without paying again (%d)" % player.stamina)


## 923: the small blades (dagger and knife, a stab every 2 ticks) pay a share of a swing's cost, their
## verb's "tire" (the dagger 2/3, the knife 0.4: each the stamina a second it cost before), the
## remainder carried by each body for the weapon it swings; every other verb pays the whole.
func _test_small_blades_tire() -> void:
	print("\n== 923: the small blades' share of a swing's stamina, carried ==")
	_check(is_equal_approx(float(Items.verb_of("dagger")["speed"]), 0.4) and is_equal_approx(float(Items.verb_of("knife")["speed"]), 0.4),
			"the dagger and the knife strike at speed 0.4 (%s, %s)" % [Items.verb_of("dagger")["speed"], Items.verb_of("knife")["speed"]])
	_check(is_equal_approx(float(Items.verb_of("dagger")["behind"]), 2.0) and is_equal_approx(float(Items.verb_of("knife")["behind"]), 1.0),
			"the dagger keeps its double from behind, the knife has none")
	var untouched := []
	for id: String in ["sword", "hammer", "battle_axe", "giant_axe", "spear", "pick", "rot_spike", "rot_hammer", "tomb_sledge"]:
		if not is_equal_approx(float(Items.verb_of(id).get("tire", 1.0)), 1.0):
			untouched.append(id)
	_check(untouched.is_empty(), "every other verb pays the whole swing, the Chief's spike among them (%s)" % [untouched])
	var e := _build(["#######", "#Pm.Pm#", "#######"])
	var a: GridEntity = e["P"][0]
	var b: GridEntity = e["P"][1]
	var a_foe: GridEntity = e["m"][0]
	var b_foe: GridEntity = e["m"][1]
	_give(a, "dagger")
	_give(b, "dagger")
	_check(World.swing_cost(a) == 4 and World.attack_ticks_of(a) == 2, "a dagger's swing is 4 whole, a stab every 2 ticks (%d, %d)" % [World.swing_cost(a), World.attack_ticks_of(a)])
	a.stamina = 100
	b.stamina = 100
	var paid := {a: [], b: []}
	for i in 3:
		for who: GridEntity in [a, b]:
			var before := who.stamina
			_blow(who, a_foe if who == a else b_foe)
			paid[who].append(before - who.stamina)
	_check(paid[a] == [2, 3, 3] and paid[b] == [2, 3, 3] and a.stamina == 92 and b.stamina == 92,
			"two bodies stabbing in turn keep their own remainders: 2, 3, 3 each, 8 for three (2/3 of 12; %s, %s)" % [paid[a], paid[b]])
	_blow(a, a_foe)
	_check(a.stamina == 90 and is_equal_approx(a.swing_owed, 2.0 / 3.0), "a fourth stab pays 2, a part owed (%d, %.3f)" % [a.stamina, a.swing_owed])
	_clear(a)
	_give(a, "sword")
	var before_sword := a.stamina
	_blow(a, a_foe)
	_check(before_sword - a.stamina == 6 and is_zero_approx(a.swing_owed), "then a sword blow pays its whole 6, the dagger's part not carried into it (%d)" % [before_sword - a.stamina])
	_clear(a)
	_give(a, "dagger")
	var before_again := a.stamina
	_blow(a, a_foe)
	_check(before_again - a.stamina == 2, "and the dagger again starts afresh: 2 (%d)" % [before_again - a.stamina])
	_clear(b)
	_give(b, "knife")
	b.stamina = 100
	var knife_paid := []
	for i in 5:
		var before_knife := b.stamina
		_blow(b, b_foe)
		knife_paid.append(before_knife - b.stamina)
	_check(knife_paid == [1, 2, 1, 2, 2] and b.stamina == 92, "a knife pays 0.4 of its 4: 1, 2, 1, 2, 2, 8 for five (%s)" % [knife_paid])


## 392 amended (5): the great axe hits for 6 (5 before 908), and its wind-up stands
## through a blow lighter than 3 (hurt, not pushed or staggered); a heavier
## one, or a stun, spoils it as ever.
func _test_committed_axe() -> void:
	print("
== 392 amended (5): the great axe's wind-up is committed ==")
	var e := _build(["#########", "#..Pm...#", "#########"])
	var player: GridEntity = e["P"][0]
	var foe: GridEntity = e["m"][0]
	_give(player, "giant_axe")
	_check(_blow_damage(player, foe) == 6, "the great axe hits for 6 (908; 5 before), a sword's 3 outdone (%d)" % _blow_damage(player, foe))
	_check(World.windup_ticks(player) == 6, "its wind-up 6 ticks (%d)" % World.windup_ticks(player))
	e = _build(["#########", "#..Pm...#", "#########"])  # Afresh: the blows above knocked it down.
	player = e["P"][0]
	foe = e["m"][0]
	_give(player, "giant_axe")
	player.next_attack_tick = 0
	player.next_move_tick = 0
	player.stamina = 100
	var at := player.tile
	var hp := player.hp
	_check(World.try_wind_up(player, foe), "wound up on the foe")
	foe.next_attack_tick = 0
	foe.next_move_tick = 0
	World.try_attack(foe, player, 2)
	World._resolve_hits()
	_check(player.hp == hp - 2 and player.tile == at and not World.is_stunned(player) and not player.wind_up.is_empty(),
		"a blow of 2 in it: hurt, not moved or staggered, still winding (%d, %s, %s)" % [player.hp, player.tile, player.wind_up])
	var foe_hp := foe.hp
	for i in World.windup_ticks(player) + 1:
		World.step()
	_check(player.wind_up.is_empty() and foe.hp < foe_hp, "and its blow lands (%d of %d)" % [foe.hp, foe_hp])
	# A heavier blow, or a stun, spoils it as ever.
	e = _build(["#########", "#..Pm...#", "#########"])
	player = e["P"][0]
	foe = e["m"][0]
	_give(player, "giant_axe")
	_check(World.try_wind_up(player, foe), "wound up again")
	_check(not World.braces_against(player, 3) and World.braces_against(player, 2), "a blow of 3 is no light one")
	World._stun_for(player, 5)
	World.step()
	_check(player.wind_up.is_empty(), "stunned in it: spoilt")
	_clear(player)
	_give(player, "sword")
	player.next_attack_tick = 0
	player.next_move_tick = 0
	_check(not World.braces_against(player, 1), "a sword's lead is never committed")


## 699 amended: striking distance. A weapon's span, body to body: a sword's
## 1.6, an axe's 1.8, fists' 1.5 as before, a spear's 2.5; a free body stands
## off a foe's cell so the two are at least 1.0 apart, but not off a crate's.
func _test_striking_distance() -> void:
	print("
== 699 amended: striking distance ==")
	_check(is_equal_approx(World.span_of(Items.verb_of("sword")), 1.6) and is_equal_approx(World.span_of({}), 1.5)
		and is_equal_approx(World.span_of(Items.verb_of("giant_axe")), 1.8) and is_equal_approx(World.span_of(Items.verb_of("spear")), 2.5)
		and is_equal_approx(World.span_of(Items.verb_of("dagger")), 1.5),
		"spans: sword 1.6, fists 1.5, great axe 1.8, spear 2.5, dagger 1.5 (%.2f %.2f %.2f %.2f %.2f)" % [World.span_of(Items.verb_of("sword")),
		World.span_of({}), World.span_of(Items.verb_of("giant_axe")), World.span_of(Items.verb_of("spear")), World.span_of(Items.verb_of("dagger"))])
	var e := _build(["#########", "#..P.m..#", "#########"])
	var player: GridEntity = e["P"][0]
	var foe: GridEntity = e["m"][0]
	var foe_at := World.body_centre(foe)
	var from := foe_at - Vector2(1.55, 0.0)
	_check(World._body_reach(from, foe_at, player, foe, Items.verb_of("sword")) and not World._body_reach(from, foe_at, player, foe, {}),
		"1.55 apart: in a sword's reach, not a fist's")
	_check(World._body_reach(foe_at - Vector2(1.75, 0.0), foe_at, player, foe, Items.verb_of("giant_axe")), "1.75 apart: in the great axe's")
	var stood := World._free_off_cell(player, foe_at - Vector2(0.75, 0.0), foe.tile, Vector2(1, 0), false)
	_check(stood.distance_to(foe_at) >= 0.999, "a free body against a foe's cell stands 1.0 off its centre (%.2f)" % stood.distance_to(foe_at))
	var crate := EntityFactory.build({"script": "res://sim/pushable.gd", "shape": "cube", "name": "ReachCrate"}) as GridEntity
	_room.add_child(crate)
	World.spawn(crate, Vector2i(2, 1))
	if crate.spawned:
		var by := World._free_off_cell(player, Vector2(2.75, 1.0), crate.tile, Vector2(-1, 0), false)
		_check(absf(by.distance_to(Vector2(2, 1)) - 0.8) < 0.01, "a crate's cell: FREE_RADIUS's 0.8 as before (%.2f)" % by.distance_to(Vector2(2, 1)))


func _test_winded() -> void:
	print("\n== whiffs till winded: slower, weaker, no bash; back at 25 ==")
	var e := _build(["#######", "#.Pm..#", "#######"])
	var player: GridEntity = e["P"][0]
	var dummy: GridEntity = e["m"][0]
	_give(player, "sword")
	var fresh := _blow_damage(player, dummy)
	var swings := 0
	while player.stamina > 0 and swings < 50:
		player.next_attack_tick = 0
		World.try_swing(player, Vector2i(-1, 0))
		swings += 1
	_check(player.stamina == 0 and swings == 13, "13 sword whiffs (8 each) empty 100 (%d swings, %d left)" % [swings, player.stamina])
	World.step()
	_check(World.is_winded(player), "out of stamina: winded")
	var step := World.step_ticks(player, Vector2i(-1, 0))
	_check(is_equal_approx(step, player.move_ticks * 1.5), "a step takes 1.5 times the ticks (%.2f of %.2f)" % [step, player.move_ticks])
	var tired := _blow_damage(player, dummy)
	_check(tired == maxi(1, roundi(fresh * 0.5)), "a blow does half (%d, fresh %d)" % [tired, fresh])
	_clear(player)
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint("shield", "built"))
	player.stamina = 10
	_check(not World.bash_ready(player), "a shield and 10 stamina, but winded: no bash")
	player.stamina = 0
	var at := World.tick
	while player.stamina == 0 and World.tick < at + 40:
		World.step()
	_check(World.tick - at > 20, "regen waits out winded_regen_delay, 20 ticks (%d)" % (World.tick - at))
	while player.stamina < 24:
		World.step()
	_check(World.is_winded(player), "still winded at %d" % player.stamina)
	while player.stamina < 25:
		World.step()
	World.step()
	_check(not World.is_winded(player), "back at 25: not winded (%d)" % player.stamina)


func _test_monsters_switch() -> void:
	print("\n== a monster pays only by its row's swing_stamina ==")
	var e := _build(["#######", "#Pm...#", "#######"])
	var player: GridEntity = e["P"][0]
	var dummy: GridEntity = e["m"][0]
	dummy.max_stamina = 60
	dummy.stamina = 60
	dummy.attack_damage = 1
	_check(not dummy.pays_swings, "a monster with no row: off")
	_blow(dummy, player)
	_check(dummy.stamina == 60, "its blow costs nothing (%d)" % dummy.stamina)
	dummy.pays_swings = true
	_blow(dummy, player)
	_check(dummy.stamina < 60, "switched on, it pays (%d)" % dummy.stamina)


func _test_telegraph_shapes() -> void:
	print("
== the telegraph's shapes (decision 602): a cone with a gap behind, a line, a ring ==")
	var o := Vector2i(10, 10)
	var cone := Telegraph.cells(Telegraph.cone(o, Vector2(1, 0), 2.0, 150.0))
	_check(o not in cone and Vector2i(11, 10) in cone and Vector2i(12, 11) in cone and Vector2i(9, 9) in cone,
			"a 2-cell cone of 150 degrees either side: ahead, the knight's cell, back corners (%d cells)" % cone.size())
	_check(Vector2i(9, 10) not in cone and Vector2i(8, 10) not in cone and Vector2i(12, 12) not in cone,
			"not straight behind (the gap), nor the far corner")
	_check(cone.size() == 16, "16 cells: 20 within reach, 4 in the gap behind (%d)" % cone.size())
	var line := Telegraph.cells(Telegraph.line(o, Vector2(1, 0), 8.0))
	_check(line.size() == 8 and Vector2i(18, 10) in line and Vector2i(19, 10) not in line, "a line of 8 east: 8 cells (%d)" % line.size())
	var slant := Telegraph.cells(Telegraph.line(o, Vector2(1, 1), 8.0))
	_check(Vector2i(11, 11) in slant and Vector2i(15, 15) in slant and Vector2i(16, 16) not in slant,
			"a slanting line: the diagonal cells within 8 (%s)" % [slant])
	var ring := Telegraph.cells({"kind": "ring", "origin": [10, 10], "facing": [1, 0], "length": 2.0, "inner": 1.5})
	_check(Vector2i(11, 10) not in ring and Vector2i(12, 10) in ring, "a ring: the inner cells left out")
	_check(Telegraph.cells({"kind": "blob", "origin": [0, 0], "facing": [1, 0], "length": 2}).is_empty()
			and Telegraph.cells({"kind": "cone", "origin": [0, 0], "facing": [0, 0], "length": 2}).is_empty(),
			"a shape that does not read: no cells")

## Smooth telegraphs (Jeff: "draugr abilities should be in a smooth pattern
## like a cone similar to archery, not blocky tiles"): the drawn outline holds
## exactly the struck cells' centres, cones, rings and lines at every angle;
## only a centre within a hundredth of a cell of the drawn edge is let be.
func _test_telegraph_outline() -> void:
	print("
== the telegraph drawn smooth: a centre inside the outline is struck, outside is not ==")
	var shapes: Array[Dictionary] = []
	for turn in 72:
		var facing := Vector2.from_angle(turn * TAU / 72.0 + 0.013)
		for length in [1.0, 2.0, 5.0, 8.0, 12.0]:
			for half in [20.0, 45.0, 90.0, 150.0, 180.0]:
				shapes.append(Telegraph.cone(Vector2i.ZERO, facing, length, half))
			for width in [1, 3]:
				shapes.append(Telegraph.line(Vector2i.ZERO, facing, length, width))
	for axis: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(2, 1), Vector2(-1, 2)]:
		shapes.append(Telegraph.cone(Vector2i.ZERO, axis, 2.0, 150.0))
		shapes.append(Telegraph.cone(Vector2i.ZERO, axis, 3.0, 45.0))
		shapes.append(Telegraph.line(Vector2i.ZERO, axis, 8.0))
		shapes.append(Telegraph.line(Vector2i.ZERO, axis, 12.0))
	shapes.append({"kind": "ring", "origin": [0, 0], "facing": [1, 0], "length": 2.0, "inner": 1.5})
	shapes.append({"kind": "ring", "origin": [0, 0], "facing": [0, 1], "length": 5.0, "inner": 2.0})
	shapes.append({"kind": "ring", "origin": [0, 0], "facing": [1, 1], "length": 4.0, "inner": 2.0, "half_angle": 120.0})
	var wrong := []
	var close := 0
	for shape in shapes:
		var drawn := Telegraph.outline(shape)
		var struck := {}
		for cell in Telegraph.cells(shape):
			struck[cell] = true
		var reach := ceili(float(shape["length"])) + 2
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var centre := Vector2(x, y)
				if _edge_distance(drawn, centre) < 0.01:
					close += 1
					continue
				# The origin only in a whole disc (603 amended (7)).
				var whole := str(shape["kind"]) == "cone" and float(shape.get("half_angle", 180.0)) >= 180.0
				var inside := _crossed(drawn, centre) and (centre != Vector2.ZERO or whole)
				if inside != struck.has(Vector2i(x, y)) and wrong.size() < 5:
					wrong.append([shape, Vector2i(x, y), inside])
	_check(wrong.is_empty(), "%d shapes at every angle: inside the outline exactly the struck centres (%d centres on an edge let be) %s" % [shapes.size(), close, wrong])
	var slant := Telegraph.cells(Telegraph.line(Vector2i.ZERO, Vector2.from_angle(0.5236), 8.0))
	var way := Vector2.from_angle(0.5236)
	var ordered := true
	var joined := true
	var banded := true
	for i in slant.size():
		banded = banded and absf(Vector2(-way.y, way.x).dot(Vector2(slant[i]))) < 0.5
		if i > 0:
			ordered = ordered and way.dot(Vector2(slant[i])) >= way.dot(Vector2(slant[i - 1]))
			joined = joined and slant.slice(0, i).any(func(c: Vector2i) -> bool: return (c - slant[i]).abs().x <= 1 and (c - slant[i]).abs().y <= 1)
	_check(ordered and joined and banded and slant.size() >= 7,
			"a line at 30 degrees: the centres within half a cell of it, in order along it, no gap (%s)" % [slant])

## Whether [param point] is inside [param polygon] by the even-odd rule
## (Geometry2D.is_point_in_polygon misreads some fine circles).
func _crossed(polygon: PackedVector2Array, point: Vector2) -> bool:
	var inside := false
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if (a.y > point.y) != (b.y > point.y) and point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
	return inside


## How near [param point] is to [param polygon]'s edge.
func _edge_distance(polygon: PackedVector2Array, point: Vector2) -> float:
	var nearest := INF
	for i in polygon.size():
		var on := Geometry2D.get_closest_point_to_segment(point, polygon[i], polygon[(i + 1) % polygon.size()])
		nearest = minf(nearest, on.distance_to(point))
	return nearest



func _test_telegraph_ground() -> void:
	print("
== on the ground: walls clip it, a line ends at one ==")
	var e := _build(["##########", "#P......##", "#....#...#", "##########"])
	var player: GridEntity = e["P"][0]
	var line := World.telegraph_cells(Telegraph.line(player.tile, Vector2(1, 0), 8.0))
	_check(line.size() == 6 and Vector2i(7, 1) in line and Vector2i(8, 1) not in line,
			"a line east from (1,1) stops at the wall at (8,1): 6 cells (%s)" % [line])
	var cone := World.telegraph_cells(Telegraph.cone(Vector2i(4, 1), Vector2(1, 0), 2.0, 150.0))
	_check(Vector2i(5, 2) not in cone and Vector2i(4, 0) not in cone and Vector2i(5, 1) in cone,
			"a cone keeps to the floor: no wall cell (%s)" % [cone])


func _test_telegraph_lifecycle() -> void:
	print("
== shown, landed or given up; its source gone ends it ==")
	var e := _build(["#######", "#Pm...#", "#######"])
	var dummy: GridEntity = e["m"][0]
	var started := []
	var ended := []
	var on_start := func(id: int, data: Dictionary) -> void: started.append([id, data])
	var on_end := func(id: int, landed: bool) -> void: ended.append([id, landed])
	World.telegraph_started.connect(on_start)
	World.telegraph_ended.connect(on_end)
	var id := World.telegraph(dummy, "spin", Telegraph.cone(dummy.tile, Vector2(-1, 0), 2.0, 150.0), 15)
	_check(id > 0 and started.size() == 1 and World.telegraphs().has(id), "shown: an id, told, kept")
	var data: Dictionary = started[0][1]
	var cells: Array = data["cells"]
	var want := World.telegraph_cells(data["shape"])
	_check(data["kind"] == "spin" and int(data["lands_tick"]) - int(data["from_tick"]) == 15 and cells.size() == want.size()
			and [Vector2i(1, 1).x, Vector2i(1, 1).y] in cells, "its data: kind, 15 ticks, the very cells it strikes (%s)" % [cells])
	World.end_telegraph(id, true)
	_check(ended == [[id, true]] and not World.telegraphs().has(id), "landed: told, gone")
	World.end_telegraph(id, true)
	_check(ended.size() == 1, "ended twice: told once")
	var second := World.telegraph(dummy, "throw", Telegraph.line(dummy.tile, Vector2(1, 0), 8.0), 12)
	World.despawn(dummy)
	_check(ended.back() == [second, false], "its source gone: given up (%s)" % [ended.back()])
	_check(World.telegraph(e["P"][0], "spin", {"kind": "cone"}, 15) == 0, "a shape that does not read: no telegraph")
	World.telegraph_started.disconnect(on_start)
	World.telegraph_ended.disconnect(on_end)

## The cone of flight (decisions 620, 669; combat's design): what a hold
## buys, 400 rolls at each of 0.5 s (the first step, 5 cells), 1.2 s (full
## draw, 9) and 3.3 s (the last band, 15) held. The miss is how far the line
## flown passes from the aimed line at the step's range, in cells (a third
## of the cone's half-angle times the range): 0.43, 0.21, then 0.35, the
## cone held at full draw's but the range longer.
func _test_cone_spread() -> void:
	print("
== the cone of flight: a snap shot scattered, full draw true, a long lob strays farther out (decisions 620, 669) ==")
	var e := _build(["#####", "#.P.#", "#####"])
	var host: GridEntity = e["P"][0]
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	_check(World.try_stance(host, "draw"), "a bow drawn")
	var salt := World.shot_salt
	var means := []
	var inside := true
	var centred := true
	for held in [5, 12, 33]:
		host.raised_tick = World.tick - held
		var cone := World.spread_of(host)
		var cells := World.range_of(host)
		var miss := 0.0
		var signed := 0.0
		for each in 400:
			World.shot_salt = each
			var off := World.scatter(host, 0.5, cone) - 0.5
			inside = inside and absf(off) <= cone + 0.0001
			miss += absf(cells * sin(off))
			signed += off
		means.append(snappedf(miss / 400.0, 0.01))
		centred = centred and absf(signed / 400.0) < cone * 0.1
	World.shot_salt = salt
	var table := [0.90, 0.21, 0.35]  # 928: the snap's open cone at 9 cells, then aimed.
	var near := true
	for i in 3:
		near = near and absf(means[i] - table[i]) <= 0.05
	_check(near and means[0] > means[1] and means[2] > means[1],
			"the mean miss at 0.5, 1.2 and 3.3 s held, within 0.05 cells of 0.90 (the snap's open cone at 9 cells, 928), 0.21 (aimed), 0.35 (15 cells): least aimed (%s)" % [means])
	_check(inside and centred, "every roll inside the cone, centred on the aim")
	var plain := Items.verb_of("bow").duplicate()
	plain.erase("spread")
	_check(is_zero_approx(Items.spread_at(plain, 60.0)) and World.scatter(host, 0.5, 0.0) == 0.5,
			"a bow verb without a spread: no cone, the aim flown")
	host.raised = ""

## A client's own free body aims its lob and shots from where its view
## draws it, not from free_pos, which a client never moves (677 amended;
## Jeff on v0.1.184: "right click archery gives a red line with free move":
## aimed from the cell it joined on, the circle fell in the wall).
func _test_lob_aim_on_client() -> void:
	print("
== a client's own free body aims from its view, not its stale free_pos (677 amended) ==")
	var e := _build(["############", "#P.........#", "#..........#", "############"])
	var host: Player = e["P"][0]
	host.tile = Vector2i(7, 2)  # Replicated there; free_pos left at the join cell (1, 1). Lob and shot aim both start at shot_origin.
	host.free_pos = Vector2(1, 1)
	host.pack_free()  # Its state, as the server sends it: a client's free body is one with its state (693).
	var mode := Net.mode
	Net.mode = Net.Mode.CLIENT
	_check(World.shot_origin(host) == Vector2(7, 2), "no view yet: its cell (%s)" % World.shot_origin(host))
	var own: RefCounted = (preload("res://net/free_net.gd") as GDScript).Own.new()
	own.base = Vector2(7.3, 2.2)
	own.held = host.tile
	host.free_view = own
	_check(World.shot_origin(host).distance_to(Vector2(7.3, 2.2)) < 0.01, "its view's centre (%s)" % World.shot_origin(host))
	Net.mode = mode
	_check(World.shot_origin(host) == Vector2(1, 1), "the server's own reckoning: free_pos")
	host.free_view = null


## Reach by bodies where a free body is in it (699, combat's side; enemy-
## ai's audit: blows landed at centres 1.62-1.83 apart, a player who had
## stepped away still struck): centres at most melee_reach + 2 x 0.3 apart
## (1.5), a clear line, the same both ways; checked as the blow lands, so a
## wind-up is stepped out of; a spear 2.5; strike_cells for where to stand.
func _test_body_reach() -> void:
	print("\n== reach by bodies under free walk: 1.5 centre to centre, both ways, a clear line (699, combat's side) ==")
	var cases := [  # [the free player's cell, its centre, hit?, what]
		[Vector2i(4, 2), Vector2(3.75, 2.0), true, "straight at 1.25"],
		[Vector2i(4, 2), Vector2(3.45, 2.0), false, "straight at 1.55, its cell still beside (today: hit)"],
		[Vector2i(4, 3), Vector2(3.95, 2.95), true, "diagonal at 1.48"],
		[Vector2i(4, 3), Vector2(3.6, 3.6), false, "diagonal at 2.13, its cell still beside (today: hit)"],
	]
	for each: Array in cases:
		var e := _build(_room_with(each[0], Vector2i(5, 2)))
		var host: Player = e["P"][0]
		var foe: GridEntity = e["m"][0]
		host.free_pos = each[1]
		var both := World.in_reach(host, foe) and World.in_reach(foe, host)
		var neither := not World.in_reach(host, foe) and not World.in_reach(foe, host)
		_check(both if each[2] else neither, "%s: %s both ways" % [each[3], "struck" if each[2] else "missed"])
	# A wall's corner between the centres, in reach: no blow.
	var e := _build(["#######", "#...P##", "#...#m#", "#######"])
	var host: Player = e["P"][0]
	var foe: GridEntity = e["m"][0]
	host.free_pos = Vector2(4.2, 1.2)
	_check(not World.in_reach(host, foe) and not World.in_reach(foe, host), "a wall's corner between, 1.13 apart: no blow either way")
	# A wind-up stepped out of before it lands misses; stood in, it strikes.
	for steps_out: bool in [true, false]:
		e = _build(_room_with(Vector2i(4, 2), Vector2i(5, 2)))
		host = e["P"][0]
		foe = e["m"][0]
		_boss(foe)
		host.free_pos = Vector2(3.75, 2.0)
		var hp := host.hp
		_check(World.try_wind_up(foe, host), "(%s) the axe wound up at 1.25" % ("steps out" if steps_out else "stands"))
		if steps_out:
			host.free_pos = Vector2(3.1, 2.0)  # 1.9, past the axe's span 1.8 (699 amended).
		for i in World.windup_ticks(foe) + 2:
			World.step()
		_check(host.hp == hp if steps_out else host.hp < hp,
				"stepped out to 1.9 before it lands: missed" if steps_out else "stood at 1.25: struck (%d -> %d)" % [hp, host.hp])
	# A spear: 2.5, straight or at a slant with a clear line; a body between stops it.
	e = _build(_room_with(Vector2i(3, 2), Vector2i(5, 2)))
	host = e["P"][0]
	foe = e["m"][0]
	_give(host, "spear")
	host.free_pos = Vector2(2.7, 2.0)
	_check(World.in_reach(host, foe), "a spear at 2.3 straight: in reach")
	host.free_pos = Vector2(3.0, 2.9)
	_check(World.in_reach(host, foe) and not World.in_reach(foe, host), "a spear at 2.2 on a slant: in reach; the foe's fists not")
	e = _build(["##########", "#........#", "#..P.mm..#", "#........#", "##########"])
	host = e["P"][0]
	_give(host, "spear")
	host.free_pos = Vector2(3.3, 2.0)
	_check(not World.in_reach(host, e["m"][1]), "a body on the spear's line: refused")
	# Where to stand: strike_cells against a free body at the back of its cell.
	e = _build(["##########", "#........#", "#...P..m.#", "#........#", "##########"])
	host = e["P"][0]
	foe = e["m"][0]
	host.free_pos = Vector2(3.45, 2.0)
	var cells := World.strike_cells(foe, host)
	_check(Vector2i(5, 2) not in cells and Vector2i(4, 1) in cells and Vector2i(4, 3) in cells and Vector2i(4, 2) not in cells,
			"strike_cells for a body at the back of its cell: not the cell beside it (1.55), the ones above and below its centre (%s)" % [cells])
	_check(not cells.is_empty() and Vector2(cells[0] - foe.tile).length() <= Vector2(cells[-1] - foe.tile).length(), "nearest the attacker first")
	e = _build(["##########", "#........#", "#...m..m.#", "#........#", "##########"])  # Two on the grid (players walk free, 703).
	var grid := World.strike_cells(e["m"][1], e["m"][0])
	_check(grid.size() == 8 and Vector2i(5, 2) in grid, "a body on the grid: its eight neighbours (%d)" % grid.size())


## A room with a player at [param player] and a dummy at [param dummy].
func _room_with(player: Vector2i, dummy: Vector2i) -> Array[String]:
	var rows: Array[String] = ["##########", "#........#", "#........#", "#........#", "#........#", "##########"]
	for at: Vector2i in [player, dummy]:
		var row := rows[at.y]
		row[at.x] = "P" if at == player else "m"
		rows[at.y] = row
	return rows


## A free body's wind-up given up by walking off it (392 amended; ui and
## items: under free walk every heavy wind-up landed): a strong walk not
## within 30 degrees of the target ends it, nothing struck, and the body
## walks (392 amended (2): a diagonal key, 45, too); pressing on at the
## foe, or a weak sideways lean, keeps it.
func _test_free_wind_up_given_up() -> void:
	print("\n== a free body's wind-up given up by walking off it, kept pressing on (392 amended) ==")
	for each: Array in [[Vector2(0, 1), false, "a full step sideways"], [Vector2(-0.7, 0.7), false, "back and aside"],
			[Vector2(1, 1).normalized(), false, "a diagonal key, 45 degrees (392 amended (2))"], [Vector2(1, 0.5).normalized(), true, "pressing on 27 degrees off"],
			[Vector2(1, 0), true, "pressing on at the foe"], [Vector2(0.3, 0.3), true, "a weak lean aside (0.42)"]]:
		var e := _build(["#########", "#.......#", "#..P.m..#", "#.......#", "#########"])
		var host: Player = e["P"][0]
		var foe: GridEntity = e["m"][0]
		_give(host, "giant_axe")
		host.free_pos = Vector2(4.2, 2.0)
		var hp := foe.hp
		_check(World.windup_ticks(host) > 0 and World.try_wind_up(host, foe), "(%s) the giant axe wound up" % each[2])
		World.free_input(host, each[0], World.TICK_DT * 3)
		var kept := not host.wind_up.is_empty()
		var from := host.free_pos
		for i in World.windup_ticks(host) + 2:
			World.step()
		if each[1]:
			_check(kept and foe.hp < hp, "%s: kept, and it lands (%d -> %d)" % [each[2], hp, foe.hp])
		else:
			_check(not kept and foe.hp == hp and host.free_pos.distance_to(from) > 0.2,
					"%s: given up, nothing struck, and it walks (%s -> %s)" % [each[2], from, host.free_pos])


## The Tomb Sledge (decision 750; Jeff: "move like it has mass, slow at
## first, then faster with inertia"): wound up 9 ticks; after it lands, or
## strikes the air, its wielder stands planted recover (8) ticks; a
## player who carries it off is held at least as long (688 holds a free
## body till its next blow already).
func _test_sledge_recover() -> void:
	print("\n== the Tomb Sledge: wound up 9 ticks, planted 8 after (decision 750) ==")
	var e := _build(["#########", "#.......#", "#..Pm...#", "#.......#", "#########"])
	var host: Player = e["P"][0]
	var foe: GridEntity = e["m"][0]
	foe.slots = Items.tidy(["", "", "", "", "", ""], Items.CARRIED)  # Hands to hold it, as Brand's.
	World.set_slots(foe, Items.tidy(["", "", "", "", "tomb_sledge", ""], Items.CARRIED))
	_check(World.windup_ticks(foe) == 9 and World.recover_ticks(foe) == 8, "Brand's sledge: wound up 9, planted 8 (%d, %d)" % [World.windup_ticks(foe), World.recover_ticks(foe)])
	host.free_pos = Vector2(3.0, 2.0)
	foe.next_attack_tick = 0
	foe.next_move_tick = 0
	var hp := host.hp
	_check(World.try_wind_up(foe, host), "wound up at the player beside him")
	World.tick = int(foe.wind_up["lands"])
	var landed := World.tick
	World._tend_wind_ups()
	World._resolve_hits()
	_check(host.hp < hp and foe.next_move_tick >= landed + 8 and foe.next_move_tick < landed + 9,
			"it lands, and he can't step for 8 ticks (%d -> %d, steps from %.0f, landed %d)" % [hp, host.hp, foe.next_move_tick, landed])
	foe.next_attack_tick = 0
	foe.next_move_tick = 0
	World.tick += 1
	_check(World.try_wind_up(foe, host), "again")
	host.free_pos = Vector2(1.2, 2.0)
	World.tick = int(foe.wind_up["lands"])
	landed = World.tick
	World._tend_wind_ups()
	_check(foe.next_move_tick >= landed + 8, "stepped out of reach: it strikes the air, and he stands planted all the same")
	# A player who carries it off.
	var e2 := _build(["#########", "#.......#", "#..P.m..#", "#.......#", "#########"])
	var lifter: Player = e2["P"][0]
	var dummy: GridEntity = e2["m"][0]
	World.set_slots(lifter, Items.tidy(["", "", "", "", "tomb_sledge", ""], Items.CARRIED))
	lifter.free_pos = Vector2(4.2, 2.0)
	lifter.next_attack_tick = 0
	lifter.next_move_tick = 0
	_check(World.windup_ticks(lifter) == 9 and World.recover_ticks(lifter) == 8 and World.try_wind_up(lifter, dummy), "a player's Tomb Sledge: wound up 9 ticks")
	World.tick = int(lifter.wind_up["lands"])
	landed = World.tick
	World._tend_wind_ups()
	World._resolve_hits()
	_check(lifter.free_halt_until >= landed + 8 and World.free_held(lifter), "held at least 8 ticks after it lands (until %d, landed %d)" % [lifter.free_halt_until, landed])
	# 750, combat's side (2): the heavy axes' sweep, the giant axe's wound up 6,
	# planted 4 since 392 amended (5); the battle axe's the same since 908.
	for axe: Array in [["giant_axe", 6, 4], ["battle_axe", 6, 4]]:
		World.set_slots(lifter, Items.tidy(["", "", "", "", axe[0], ""], Items.CARRIED))
		_check(World.windup_ticks(lifter) == axe[1] and World.recover_ticks(lifter) == axe[2], "a %s: wound up %d, planted %d after (%d, %d)" % [axe[0], axe[1], axe[2], World.windup_ticks(lifter), World.recover_ticks(lifter)])
	World.set_slots(lifter, Items.tidy(["", "", "", "", "pick", ""], Items.CARRIED))
	_check(World.windup_ticks(lifter) == 4 and World.recover_ticks(lifter) == 0, "a pick: wound up, no recover of its own")


## The sword's lead (338 amended; the coordinator: "a 2-tick server
## wind-up, so the drawn swing can be slower to the hit, inside the 7-tick
## cycle"): wound up 2 ticks and struck, never crushing, its next blow 7
## after it began; no parry while it swings; struck on a target lead_slack
## past reach, so a sidestep doesn't slip it, a step straight back from the
## edge does; walking keys never give it up, a stun does.
## Weapon memory (decision 766): swordplay and the bow fill with use, three
## times as fast back to their peak, untouched by using another (766
## amended (4)), fade slowly idle past their grace; felt in the sword's cycle and parry arc
## and the bow's draw and cone, never its damage.
## The arts' marks (766 amended): told on a change only, the peak to the
## hundredth, fading once quiet past the grace and not at the next deed.
func _test_arts_marks() -> void:
	print("
== weapon memory's marks: the peak and fading, told on a change (766 amended) ==")
	var e := _build(["#######", "#.P...#", "#######"])
	var host: Player = e["P"][0]
	var told: Array = []
	var on_marks := func(player: Player, marks: Dictionary) -> void:
		if player == host:
			told.append(marks.duplicate(true))
	World.arts_marked.connect(on_marks)
	World.set_arts(host, {})
	_check(told.size() == 1 and told[0] == {}, "set_arts tells the marks, none yet (%s)" % [told])
	World.practise(host, "swordplay", World.ART_DEED_BLOW)
	_check(told.size() == 2 and told[1] == {"swordplay": [0.01, false]}, "a first deed: peak 0.01, not fading (%s)" % [told.back()])
	World.practise(host, "swordplay", World.ART_DEED_BLOW * 0.1)
	_check(told.size() == 2, "a deed that moves the peak under a hundredth tells nothing (%d told)" % told.size())
	var grace := World.art_grace_ticks(World.art_shape(host, "swordplay"))
	host.arts["swordplay"]["quiet"] = grace - 1
	World._tend_arts()
	_check(told.size() == 2, "quiet to its grace: not fading yet")
	World._tend_arts()
	_check(told.size() == 3 and told[2]["swordplay"][1] == true, "quiet past its grace: fading (%s)" % [told.back()])
	World._tend_arts()
	_check(told.size() == 3, "told once, not every tick it fades")
	World.practise(host, "swordplay", World.ART_DEED_BLOW)
	_check(told.size() == 4 and told[3]["swordplay"][1] == false, "the next deed: no longer fading (%s)" % [told.back()])
	World.arts_marked.disconnect(on_marks)
	World.set_arts(host, {})


## 340 amended (2), the coordinator's rulings on the guard table (Jeff's
## rule: a choice is a bonus, never a penalty): a player's guard is never
## broken by a blow and never stuns its holder; a blow's weight sets only
## its cost; short of the stamina a shield gives out, the blow whole; a
## crushing (told) blow on it a light blow's stamina at most, never given
## out to (340 amended (4)); the sword's parry never worse than a bare hand; a
## monster's guard as before (broken by weight or a crushing blow, stunned);
## the arc meets any of a striker's body.
func _test_guard_rework() -> void:
	print("\n== the guard: a player's never broken nor a stun, its weight only its cost, the parry never worse than a bare hand (340 amended (2)) ==")
	var e := _build(["#########", "#.......#", "#..Pm...#", "#.......#", "#########"])
	var holder: Player = e["P"][0]
	var striker: GridEntity = e["m"][0]
	var raise := func() -> void:
		holder.guard_broken_until = 0
		holder.stunned_until_tick = 0
		holder.facing = Vector2i(1, 0)
		World.try_stance(holder, "block")
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("shield", "built"))
	raise.call()
	_check(holder.raised == "block", "a round shield raised at a monster")
	holder.stamina = 100
	var met: Variant = World._meet_guard(holder, striker, 5, 0.5)
	_check(met == [0, 0.0] and holder.raised == "block" and not World.is_stunned(holder) and holder.stamina == 100 - 22,
			"a blow of 5.5, over the shield's 3.5: held, 4 stamina a point of it paid (%s, %d stamina)" % [met, holder.stamina])
	_check(World._meet_guard(holder, striker, 3, 0.4, true) == [0, 0.0] and holder.raised == "block", "a shot of 3.4: held")
	holder.stamina = 100
	var light := World.parry_cap(holder)
	met = World._meet_guard(holder, striker, 3, 1.2, false, true)
	_check(met == [0, 0.0] and holder.raised == "block" and not World.is_stunned(holder) and holder.stamina == 100 - mini(17, light),
			"a crushing blow (a wound-up one, 392, told) of 4.2: held whole, a light blow's stamina at most (340 amended (4); %s, %d paid, %d at most)" % [
			met, 100 - holder.stamina, light])
	_check(World.is_stunned(striker), "and thrown back off the shield as any blow it takes")
	striker.stunned_until_tick = 0
	holder.stamina = light - 1
	met = World._meet_guard(holder, striker, 3, 1.2, false, true)
	_check(met == [1, 0.6] and holder.raised == "block" and not World.is_stunned(holder) and holder.stamina == 0,
			"%d stamina for %d: never given out to a told blow, it takes half and stays up (%s)" % [light - 1, light, met])
	striker.stunned_until_tick = 0
	holder.stamina = 5
	met = World._meet_guard(holder, striker, 3, 0.0)
	_check(met == [3, 0.0] and holder.raised == "" and not World.is_stunned(holder) and holder.stamina == 5,
			"5 stamina for a block of 12: it gives out the same (%s)" % [met])
	# (A monster's guard keeps the old rule: monster_test's _test_sword_beats_guard, items_test.)
	World.items.end(World.take_item(holder, holder, Player.LEFT_HAND), "gone")
	# The parry: the sword's guard made without asking.
	_give(holder, "sword")
	holder.raised = ""
	holder.guard_broken_until = 0
	holder.stunned_until_tick = 0
	holder.next_attack_tick = 0
	holder.facing = Vector2i(1, 0)
	var cap := World.parry_cap(holder)
	_check(cap == World.swing_cost(holder) and cap < 15, "the parry costs at most a light blow of its own (%d)" % cap)
	holder.stamina = 100
	_check(World._meet_guard(holder, striker, 2, 0.5) == null and holder.stamina == 100 and not World.is_stunned(holder),
			"a blow of 2.5, over the sword's 2.0: not parried at all, nothing paid, no stun")
	_check(World._meet_guard(holder, striker, 1, 0.0, false, true) == null and holder.stamina == 100 and not World.is_stunned(holder),
			"a crushing blow: not parried, nothing paid, no stun")
	met = World._meet_guard(holder, striker, 1, 0.5)
	_check(met == [0, 0.25] and holder.stamina == 100 - cap and not World.is_stunned(holder),
			"a blow of 1.5: parried, half off, %d stamina where 15 was (%s)" % [100 - holder.stamina, met])
	holder.stamina = cap - 1
	_check(World._meet_guard(holder, striker, 1, 0.5) == null and holder.stamina == cap - 1 and not World.is_stunned(holder),
			"too little stamina for it: not parried, nothing paid, no stun")
	# The arc against the striker's body (the coordinator's: any of it).
	e = _build(["#########", "#.......#", "#..P.m..#", "#.......#", "#.....m.#", "#########"])
	holder = e["P"][0]
	var ahead: GridEntity = e["m"][0]
	var off: GridEntity = e["m"][1]
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("buckler", "built"))
	holder.facing = Vector2i(1, 0)
	holder.free_pos = Vector2(3.0, 2.3)
	World.try_stance(holder, "block")
	var centre_off := rad_to_deg(absf((World.body_centre(ahead) - World.body_centre(holder)).angle_to(Vector2(1, 0))))
	_check(centre_off > 5.0 and World.guarding(holder, ahead).get("kind") == "block",
			"a buckler (straight ahead only) meets a foe whose centre is %.1f degrees off: its body is on the line" % centre_off)
	_check(World.guarding(holder, off).is_empty() and rad_to_deg(World.off_facing(holder, off)) > 15.0,
			"and not one two cells down, its body %.1f degrees off at its nearest" % rad_to_deg(World.off_facing(holder, off)))
	World.items.end(World.take_item(holder, holder, Player.LEFT_HAND), "gone")


## 340 amended (5): a told blow or lunge reaching a raised shield that doesn't meet
## it logs why, naming its holder by kind only (the box's journal is read by
## grep): the degrees off, the facing, stunned when so. A blow met, an untold
## blow out of the arc and a lowered shield log no such line.
func _test_guard_miss_line() -> void:
	print("
== a told blow past a raised shield says why, no names (340 amended (5)) ==")
	var e := _build(["#########", "#.......#", "#.......#", "#..mPm..#", "#.......#", "#########"])
	var holder: Player = e["P"][0]
	var west: GridEntity = e["m"][0]
	var east: GridEntity = e["m"][1]
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("shield", "built"))
	holder.facing = Vector2i(1, 0)
	World.try_stance(holder, "block")
	holder.stamina = 100
	var before := World.logged
	var met: Variant = World._meet_guard(holder, west, 3, 0.0, true, false, true)  # A robber's lunge (monster.gd).
	var line := World.last_log
	_check(met == null and World.logged == before + 1 and line.begins_with("guard: a player's raised shield misses %s's told lunge (off " % west.name)
			and line.ends_with("°, facing E)") and not holder.name in line,
			"a told lunge from behind a shield raised east: one line, by kind, its degrees and facing (%s)" % line)
	var off := line.get_slice("(off ", 1).get_slice("°", 0).to_int()
	_check(off > 140 and off < 160, "behind, his body's near edge: about 150 degrees off (%d)" % off)
	before = World.logged
	_check(World._meet_guard(holder, west, 2, 0.0, false, false, true) == null and World.last_log.contains("'s told blow (off "),
			"a told blow likewise (%s)" % World.last_log)
	before = World.logged
	_check(World._meet_guard(holder, west, 2, 0.0) == null and World.logged == before, "an untold blow from behind: no line")
	before = World.logged
	met = World._meet_guard(holder, east, 3, 0.0, true, false, true)
	_check(met == [0, 0.0] and World.logged == before + 1 and World.last_log.begins_with("guard: %s takes " % holder.name),
			"one from ahead: met, the guard's own line, no miss (%s)" % World.last_log)
	holder.stunned_until_tick = World.tick + 10
	met = World._meet_guard(holder, east, 3, 0.0, true, false, true)
	_check(met == null and World.last_log.ends_with("facing E, stunned)") and World.last_log.contains("(off 0°"),
			"stunned, from ahead: missed, and the line says stunned (%s)" % World.last_log)
	holder.stunned_until_tick = 0
	World.try_stance(holder, "")
	before = World.logged
	World._meet_guard(holder, west, 3, 0.0, true, false, true)
	_check(World.logged == before or not World.last_log.contains("raised shield misses"), "lowered: no miss line (%s)" % World.last_log)
	World.items.end(World.take_item(holder, holder, Player.LEFT_HAND), "gone")


## 340 amended (5), the coordinator's (companions call it, voice words the shout):
## World.is_flanked is true when two or more foes fighting a shield's holder
## within their reach stand where no one facing of its shield covers them all
## (guarding's arc and body edge), raised or lowered; false with no shield,
## one foe, two on neighbouring sides (the diagonal covers both), or a foe out
## of reach or fighting someone else.
func _test_flanked() -> void:
	print("
== flanked: no one facing of her shield covers the foes on her (340 amended (5)) ==")
	var e := _build(["##########", "#........#", "#...m....#", "#..mPm..m#", "#...m....#", "##########"])
	var holder: Player = e["P"][0]
	var north: Monster = e["m"][0]
	var west: Monster = e["m"][1]
	var east: Monster = e["m"][2]
	var far: Monster = e["m"][3]
	var south: Monster = e["m"][4]
	var on := func(foes: Array) -> void:
		for each: Monster in [north, west, east, far, south]:
			each.target = holder if each in foes else null
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("shield", "built"))
	holder.facing = Vector2i(1, 0)
	World.try_stance(holder, "block")
	on.call([west])
	_check(not World.is_flanked(holder), "one foe: not flanked")
	on.call([west, south])
	_check(not World.is_flanked(holder), "two on neighbouring sides (west, south): not flanked, the south-west facing covers both")
	on.call([west, east])
	_check(World.is_flanked(holder), "two on opposite sides (west, east): flanked")
	on.call([west, east, north])
	_check(World.is_flanked(holder), "three around (west, east, north): flanked")
	on.call([west, far])
	_check(not World.is_flanked(holder), "a second three cells off, no lunge of its own: out of reach, not counted")
	far.lunge = Monster.LUNGE.duplicate()
	far.lunge["reach"] = 4
	_check(World.is_flanked(holder), "the same with a told lunge reaching 4: counted, flanked (west, far east)")
	far.lunge = {}
	on.call([west])
	east.target = null
	_check(not World.is_flanked(holder), "the east one fighting nobody: not counted")
	on.call([west, east])
	World.try_stance(holder, "")
	_check(World.is_flanked(holder), "lowered: flanked all the same (the shout comes before she raises it)")
	World.items.end(World.take_item(holder, holder, Player.LEFT_HAND), "gone")
	_check(not World.is_flanked(holder), "no shield: never flanked")
	_give(holder, "sword")
	_check(not World.is_flanked(holder), "a sword alone: never flanked")


## 340 amended (3), the coordinator's rule 2, as 340 amended (4) has it: a
## told move is stepped out of; a raised shield facing its line takes it
## whole for a light blow's stamina at most, never breaks, stuns no one and
## never gives out (short, half); a lowered shield or a sword meets none;
## told_hit meets the guard on the whole harm and takes a launch's impact
## out of what is left; the draugr's spin met on a shield still throws.
func _test_told_guard() -> void:
	print("\n== told moves: a raised shield facing the line takes it whole, never breaks, no stun (340 amended (3), (4)) ==")
	var e := _build(["#########", "#.......#", "#..P.m..#", "#.......#", "#########"])
	var holder: Player = e["P"][0]
	var by: GridEntity = e["m"][0]
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("shield", "built"))
	holder.facing = Vector2i(1, 0)
	World.try_stance(holder, "block")
	holder.stamina = 100
	var light := World.parry_cap(holder)
	var left := World.told_guard(holder, by, 6, Vector2(-1, 0))
	_check(left == 0 and holder.stamina == 100 - mini(24, light) and holder.raised == "block" and not World.is_stunned(holder) and not World.is_stunned(by),
			"6 along a line from ahead: taken whole, %d stamina (24 a point, a light blow's %d at most), the shield up, no stun either side (%d)" % [
			100 - holder.stamina, light, left])
	var had := holder.stamina
	_check(World.told_guard(holder, by, 6, Vector2(0, 1)) == 6 and holder.stamina == had, "from the side of its line: nothing met")
	_check(World.told_guard(holder, by, 6) == 0, "no line (a ring, a spin): by his body, ahead: met")
	holder.stamina = light - 1
	left = World.told_guard(holder, by, 6, Vector2(-1, 0))
	_check(left == 3 and holder.raised == "block" and not World.is_stunned(holder) and holder.stamina == 0,
			"%d stamina for %d: never given out, half taken, 3 left, the shield still up (340 amended (4))" % [light - 1, light])
	World.try_stance(holder, "")
	holder.stamina = 100
	_check(World.told_guard(holder, by, 6, Vector2(-1, 0)) == 6 and holder.stamina == 100, "lowered: no told move met")
	World.items.end(World.take_item(holder, holder, Player.LEFT_HAND), "gone")
	_give(holder, "sword")
	holder.next_attack_tick = 0
	_check(World.told_guard(holder, by, 6, Vector2(-1, 0)) == 6 and holder.stamina == 100, "a sword's parry: none")
	_clear(holder)
	# told_hit: the guard on the whole, the launch unchanged, its impact out of the rest.
	World.put_item(holder, holder, Player.LEFT_HAND, World.items.mint("shield", "built"))
	World.try_stance(holder, "block")
	var hp := holder.hp
	holder.stamina = 100
	var took := World.told_hit(by, holder, 8, Vector2.ZERO, 0.0, Vector2(-1, 0))
	_check(took == 0 and holder.hp == hp, "told_hit, 8 with no launch: none taken (%d)" % (hp - holder.hp))
	holder.max_hp = 500
	holder.hp = 500
	hp = holder.hp
	holder.stamina = 100
	World.try_stance(holder, "block")
	took = World.told_hit(by, holder, 8, Vector2(-1, 0), 240.0, Vector2(-1, 0))
	_check(took == hp - holder.hp and took > 0 and holder.tile != Vector2i(3, 2),
			"8 with a launch into the wall: the 8 taken whole, still thrown (%s), the wall's impact its own, %d in all" % [holder.tile, took])
	# The draugr's spin on a shield raised at him.
	e = _build(["#########", "#..P.P..#", "#########"])
	var boss := _real_draugr(Vector2i(4, 1))  # 603 amended (8).
	var bearer: Player = e["P"][0]  # (3,1), ahead of him.
	var bare: Player = e["P"][1]  # (5,1), behind.
	World.put_item(bearer, bearer, Player.LEFT_HAND, World.items.mint("shield", "built"))
	bearer.facing = Vector2i(1, 0)
	bearer.max_hp = 200
	bearer.hp = 200
	bare.max_hp = 200
	bare.hp = 200
	_check(World.try_spin(boss), "he winds up the spin")
	var taken := {}
	var on := func(entity: GridEntity, amount: int, source: GridEntity, cause: StringName) -> void:
		if source == boss and cause == &"attack":
			taken[entity] = int(taken.get(entity, 0)) + amount
	World.entity_damaged.connect(on)
	for i in 20:
		if bearer.raised != "block" and not World.is_down(bearer):
			bearer.facing = Vector2i(1, 0)
			World.try_stance(bearer, "block")
		World.step()
	World.entity_damaged.disconnect(on)
	var a := int(taken.get(bearer, 0))
	var b := int(taken.get(bare, 0))
	_check(b > 0 and a == 0 and World.is_down(bearer) and not World.is_stunned(boss),
			"the spin: the shield ahead takes it whole (%d against %d bare, 340 amended (4)), still thrown down, no break, he isn't thrown back" % [a, b])


func _test_weapon_memory() -> void:
	print("\n== weapon memory: swordplay and the bow fill with use, fade only idle (766) ==")
	var e := _build(["#########", "#.......#", "#..P.m..#", "#.......#", "#########"])
	var host: Player = e["P"][0]
	var foe: GridEntity = e["m"][0]
	_give(host, "sword")
	host.free_pos = Vector2(4.2, 2.0)
	_check(host.arts.is_empty() and World.art_feel(host, "swordplay") == 0.0 and World.attack_ticks_of(host) == 7,
			"fresh: no arts, a sword blow every 7 ticks")
	var damage_fresh := _blow_damage(host, foe)
	_check(float(host.arts.get("swordplay", {}).get("m", 0.0)) > 0.0099 and host.art_feel.get("swordplay", 0.0) == 0.01,
			"a sword blow landed on a monster: swordplay 0.01 (%s)" % [host.arts])
	World.set_arts(host, {})
	for i in 70:
		World.practise(host, "swordplay", World.ART_DEED_BLOW)
	var half := float(host.arts["swordplay"]["m"])
	_check(half > 0.45 and half < 0.55, "70 blows: about half (%.3f)" % half)
	for i in 160:
		World.practise(host, "swordplay", World.ART_DEED_BLOW)
	_check(float(host.arts["swordplay"]["m"]) > 0.88 and float(host.arts["swordplay"]["m"]) < 0.92, "230 blows: about 0.9 (%.3f)" % float(host.arts["swordplay"]["m"]))
	World.set_arts(host, {"swordplay": {"m": 1.0, "peak": 1.0, "quiet": 0}})
	_check(World.attack_ticks_of(host) == 6, "swordplay full: a blow every 6, not 7 (%d)" % World.attack_ticks_of(host))
	_check(_blow_damage(host, foe) == damage_fresh, "and its blow no harder (%d)" % damage_fresh)
	# The parry arc: a blow from 11 degrees off the facing (340 amended (2): the nearest of the
	# foe's body, its cell's circle, from (4.0, 2.705): 35.2 degrees to its centre, less 24.1).
	host.facing = Vector2i(1, 0)
	host.free_pos = Vector2(4.0, 2.705)
	_check(is_equal_approx(snappedf(rad_to_deg(World.off_facing(host, foe)), 0.1), 11.1), "the foe's cell 11 degrees off at its nearest (%.2f)" % rad_to_deg(World.off_facing(host, foe)))
	host.next_attack_tick = 0
	host.raised = ""
	World.set_arts(host, {})
	_check(World.guarding(host, foe).is_empty(), "fresh: a blow 11 degrees off straight ahead is not parried")
	World.set_arts(host, {"swordplay": {"m": 1.0, "peak": 1.0, "quiet": 0}})
	_check(World.guarding(host, foe).get("kind") == "block", "swordplay full: it is (the arc 15 degrees wider)")
	World.set_arts(host, {"swordplay": {"m": 0.5, "peak": 0.5, "quiet": 0}})
	_check(World.guarding(host, foe).is_empty(), "swordplay half: 7.5 degrees wider, not yet")
	_check(foe is Monster and World.art_feel(foe, "swordplay") == 0.0, "a monster has no arts")
	World.practise(foe, "swordplay", 1.0)
	_check(World.art_feel(foe, "swordplay") == 0.0, "nor gains them")
	# Back to the peak faster than it first grew.
	World.set_arts(host, {"swordplay": {"m": 0.2, "peak": 0.8, "quiet": 0}})
	World.practise(host, "swordplay", 1.0)
	_check(is_equal_approx(float(host.arts["swordplay"]["m"]), 0.2 + 0.01 * 0.8 * 3.0), "below its peak: three times the gain (%.4f)" % float(host.arts["swordplay"]["m"]))
	# Another art used takes nothing (766 amended (4)): swordplay past its grace, the bow practised.
	var grace := World.art_grace_ticks(World.art_shape(host, "swordplay"))
	World.set_arts(host, {"swordplay": {"m": 0.5, "peak": 0.5, "quiet": grace}})
	for i in 20:
		World.practise(host, "bow", World.ART_DEED_HIT)
	_check(float(host.arts["bow"]["m"]) > 0.1 and is_equal_approx(float(host.arts["swordplay"]["m"]), 0.5)
			and is_equal_approx(float(host.arts["swordplay"]["peak"]), 0.5) and int(host.arts["swordplay"]["quiet"]) == grace,
			"the bow practised: swordplay untouched, its quiet time its own (%s)" % [host.arts["swordplay"]])
	# The idle fade: a tenth of a percent a minute of play, past the grace.
	World.set_arts(host, {"swordplay": {"m": 0.5, "peak": 0.5, "quiet": grace}})
	for i in 600:
		World._tend_arts()
	_check(absf(float(host.arts["swordplay"]["m"]) - 0.5 * 0.999) < 0.00005, "a minute idle past its grace: 0.1%% faded (%.5f)" % float(host.arts["swordplay"]["m"]))
	World.set_arts(host, {"swordplay": {"m": 0.5, "peak": 0.5, "quiet": 0}})
	for i in 600:
		World._tend_arts()
	_check(is_equal_approx(float(host.arts["swordplay"]["m"]), 0.5) and int(host.arts["swordplay"]["quiet"]) == 600, "within its grace: none")
	# The bow: drawn quicker, its cone narrower, its damage the same.
	_clear(host)
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	World.set_arts(host, {})
	host.next_attack_tick = 0
	_check(World.try_stance(host, "draw"), "a bow drawn")
	host.raised_tick = World.tick - 12
	var full := World.draw_full_ticks(host)
	var cone := World.spread_of(host)
	var strength := World.shot_strength(host, 2, 3)
	World.set_arts(host, {"bow": {"m": 1.0, "peak": 1.0, "quiet": 0}})
	_check(is_equal_approx(World.draw_full_ticks(host), maxf(1.0, full * 0.85)), "the bow full: full draw 15%% sooner (%.2f, was %.2f)" % [World.draw_full_ticks(host), full])
	_check(World.spread_of(host) < cone, "and its cone narrower at the same hold (%.3f, was %.3f)" % [World.spread_of(host), cone])
	_check(is_equal_approx(World.shot_strength(host, 2, 3), strength), "and a shot no stronger")
	World.set_arts(host, {})
	host.raised_tick = World.tick - 30
	World.try_loose(host, PI)  # Away from the foe: a full draw let go, nothing hit.
	_check(is_equal_approx(float(host.arts.get("bow", {}).get("m", 0.0)), 0.005), "a full draw let go: the bow 0.005 (%s)" % [host.arts])
	World.set_arts(host, {})


func _test_sword_lead() -> void:
	print("\n== the sword's lead: 2 ticks inside its 7, never crushing, slack past reach, not walked off (338 amended) ==")
	var e := _build(["#########", "#.......#", "#.......#", "#..P.P..#", "#.......#", "#.......#", "#########"])
	var host: Player = e["P"][0]
	var foe: Player = e["P"][1]
	_give(host, "sword")
	_check(World.windup_ticks(host) == 2 and int(Items.verb_of("sword")["windup"]) == 0 and World.attack_ticks_of(host) == 7,
			"a sword leads 2 ticks, no heavy windup, a blow every 7")
	var paths := Tuning.fields().map(func(r: Dictionary) -> String: return str(r["path"]))
	_check(is_equal_approx(World.lead_slack, 0.5) and "combat.lead_slack" in paths,
			"lead_slack 0.5 from combat.json, on the F7 panel")
	host.free_pos = Vector2(3.0, 3.0)
	foe.free_pos = Vector2(4.2, 3.0)
	host.next_attack_tick = 0
	host.next_move_tick = 0
	var hp := foe.hp
	var began := World.tick
	_check(World.try_wind_up(host, foe), "wound up at the foe in reach")
	World.step()
	_check(foe.hp == hp and not host.wind_up.is_empty(), "one tick in: not yet struck")
	World.tick = int(host.wind_up["lands"])
	var first := World._hits.size()
	World._tend_wind_ups()
	_check(World._hits.size() > first and not World._hits[-1].crushing, "struck on its second tick, and not crushing")
	World._resolve_hits()
	_check(foe.hp < hp, "the foe struck (%d -> %d)" % [hp, foe.hp])
	_check(host.next_attack_tick == began + 7 and host.free_halt_until <= host.next_attack_tick,
			"its next blow 7 ticks after it began, not after it landed (%d, began %d)" % [host.next_attack_tick, began])
	# No parry mid-lead: a sword held ready guards, not while it swings.
	_give(foe, "sword")
	foe.facing = Vector2i(-1, 0)
	foe.next_attack_tick = 0
	_check(not World.guarding(foe, host).is_empty(), "(the foe's sword ready: it guards)")
	foe.next_move_tick = 0
	World.tick += 10
	_check(World.try_wind_up(foe, host) and World.guarding(foe, host).is_empty(), "mid-lead, it guards nothing")
	World.cancel_wind_up(foe)
	# The slack, and walking keys.
	for each: Array in [[1.45, Vector2(0, 1), true, "across from the edge of reach: struck, the slack's"],
			[1.45, Vector2(1, 0), false, "straight back from the edge: out of it, missed"],
			[1.1, Vector2(1, 0), true, "straight back from 1.1: struck"],
			[0.9, Vector2(-0.7, 0.7), true, "the striker's own keys back and aside: kept, and struck"]]:
		e = _build(["#########", "#.......#", "#.......#", "#..P.P..#", "#.......#", "#.......#", "#########"])
		host = e["P"][0]
		foe = e["P"][1]
		_give(host, "sword")
		host.free_pos = Vector2(3.0, 3.0)
		World._relocate(foe, Vector2i(4, 3))
		foe.free_pos = Vector2(3.0 + float(each[0]), 3.0)
		hp = foe.hp
		_check(World.try_wind_up(host, foe), "(%s) wound up" % each[3])
		var own_keys: bool = each[0] == 0.9
		for i in World.windup_ticks(host) + 1:
			if own_keys:
				World.free_input(host, each[1], World.TICK_DT)
			else:
				World.free_input(foe, each[1], World.TICK_DT)
			World.step()
		_check((foe.hp < hp) == each[2], "%s (%d -> %d, %.2f apart)" % [each[3], hp, foe.hp,
				World.body_centre(host).distance_to(World.body_centre(foe))])
	# A stun still gives it up (from where it stood: since 887 the last row's own keys walked it off).
	World._relocate(host, Vector2i(3, 3))
	host.free_pos = Vector2(3.0, 3.0)
	host.next_attack_tick = 0
	host.next_move_tick = 0
	foe.free_pos = Vector2(4.0, 3.0)
	_check(World.try_wind_up(host, foe), "(wound up again)")
	host.stunned_until_tick = World.tick + 5
	World.step()
	_check(host.wind_up.is_empty(), "stunned mid-lead: given up")


## A wound-up blow's slack (874, the whiff mend): a player's wind-up, begun
## in reach, lands on a foe who has shifted up to windup_slack past reach as
## it lands, and strikes the air past that; a monster's plain wind-up and a
## knockback verb's (the Tomb Sledge) take none.
func _test_windup_slack() -> void:
	print("
== a wound-up blow follows a half-cell shift, misses a whole one; not a monster's, not the Sledge's (874) ==")
	var e := _build(["#########", "#.......#", "#.......#", "#..P.P..#", "#.......#", "#.......#", "#########"])
	var paths := Tuning.fields().map(func(r: Dictionary) -> String: return str(r["path"]))
	_check(is_equal_approx(World.windup_slack, 0.5) and World.down_grace == 40 and "combat.windup_slack" in paths and "combat.down_grace" in paths,
			"windup_slack 0.5 and down_grace 40 from combat.json, on the F7 panel")
	for each: Array in [["battle_axe", 0.3, true, "a battle axe's, the foe 0.3 past reach as it lands: struck"],
			["battle_axe", 0.45, true, "0.45 past: struck"],
			["battle_axe", 1.0, false, "a whole cell past: the air"],
			["giant_axe", 0.3, true, "a giant axe's, 0.3 past: struck"],
			["tomb_sledge", 0.3, false, "the Tomb Sledge's (knockback), 0.3 past: the air, no slack"]]:
		e = _build(["#########", "#.......#", "#.......#", "#..P.P..#", "#.......#", "#.......#", "#########"])
		var host: Player = e["P"][0]
		var foe: Player = e["P"][1]
		_give(host, each[0])
		foe.max_hp = 100
		foe.hp = 100
		host.free_pos = Vector2(3.0, 3.0)
		foe.free_pos = Vector2(4.2, 3.0)
		host.next_attack_tick = 0
		host.next_move_tick = 0
		_check(World.try_wind_up(host, foe), "(%s) wound up in reach" % each[0])
		World.tick = int(host.wind_up["lands"])
		foe.free_pos = Vector2(3.0 + World.reach_limit(host) + float(each[1]), 3.0)
		World._tend_wind_ups()
		World._resolve_hits()
		_check((foe.hp < 100) == each[2], "%s (%d, %.2f apart, reach %.1f)" % [each[3], foe.hp,
				World.body_centre(host).distance_to(World.body_centre(foe)), World.reach_limit(host)])
	var m := _build(["#######", "#.P.m.#", "#######"])
	_check(World._takes_windup_slack(m["P"][0]) and not World._takes_windup_slack(m["m"][0]),
			"a player's wind-up takes it, a monster's doesn't (its leads take lead_slack)")


## One step back never dodges a wound-up blow (874 amended (1)): a player's
## heavy wind-up reaches a foe no more than WINDUP_STEP_GAIN (a diagonal
## cell) further apart than as it began (whoever moved), capped at
## WINDUP_STEP past reach, nothing
## between: from the edge of her reach or from beside him. Two steps, a
## wall or a body between, or her own push carrying him further, still miss.
func _test_windup_step() -> void:
	print("
== one step back never dodges a wound-up blow; two do, and a wall or a body between (874 amended (1)) ==")
	var room: Array[String] = ["#########", "#......P#", "#.......#", "#.P.....#", "#...#...#", "#.......#", "#########"]
	# [start x, start y, landing x, landing y, struck, what]; she stands at (2, 3), reach 1.8 (the battle axe's span).
	for each: Array in [[3.75, 3.0, 4.75, 3.0, true, "from the edge of her reach (1.75 apart), one step straight back (2.75): struck"],
			[3.75, 3.0, 5.75, 3.0, false, "from the edge, two steps back (3.75): the air"],
			[3.0, 3.0, 4.0, 3.0, true, "from beside him (1.0 apart), one step back (2.0): struck"],
			[3.0, 3.0, 5.0, 3.0, false, "from beside him, two steps back (3.0): the air"],
			[3.0, 3.0, 4.0, 2.0, true, "from beside him, a diagonal step away to (4, 2) (2.24, a gain of 1.24): struck"],
			[3.75, 2.9, 4.0, 4.6, false, "from the edge, a step round the wall at (4, 4), the wall between as it lands: the air"],
			[3.0, 3.0, 4.6, 3.0, false, "whoever moved: from beside him, her own push carrying him 1.6 further (2.6): the air"]]:
		var e := _build(room)
		var host: Player = e["P"][1] if (e["P"][0] as Player).tile == Vector2i(7, 1) else e["P"][0]
		var foe: Player = e["P"][0] if host == e["P"][1] else e["P"][1]
		_give(host, "battle_axe")
		foe.max_hp = 100
		foe.hp = 100
		host.free_pos = Vector2(2.0, 3.0)
		foe.free_pos = Vector2(float(each[0]), float(each[1]))
		host.next_attack_tick = 0
		host.next_move_tick = 0
		_check(World.try_wind_up(host, foe) and is_equal_approx(float(host.wind_up.get("apart", -1.0)), Vector2(2.0, 3.0).distance_to(foe.free_pos)),
				"wound up in reach, %.2f apart kept" % float(host.wind_up.get("apart", -1.0)))
		World.tick = int(host.wind_up["lands"])
		foe.free_pos = Vector2(float(each[2]), float(each[3]))
		World._tend_wind_ups()
		World._resolve_hits()
		_check((foe.hp < 100) == each[4], "%s (%d hp)" % [each[5], foe.hp])
	# A body between as it lands: a grid monster on (4, 3), the line from her (2, 3) to him at (4.75, 3).
	var e2 := _build(["#########", "#......P#", "#.......#", "#.P.m...#", "#.......#", "#########"])
	var her: Player = e2["P"][1] if (e2["P"][0] as Player).tile == Vector2i(7, 1) else e2["P"][0]
	var him: Player = e2["P"][0] if her == e2["P"][1] else e2["P"][1]
	_give(her, "battle_axe")
	him.max_hp = 100
	him.hp = 100
	her.free_pos = Vector2(2.0, 3.0)
	him.free_pos = Vector2(3.75, 2.6)
	her.next_attack_tick = 0
	her.next_move_tick = 0
	_check(World.try_wind_up(her, him), "wound up on him at the edge of her reach (%.2f apart)" % float(her.wind_up.get("apart", -1.0)))
	World.tick = int(her.wind_up["lands"])
	him.free_pos = Vector2(4.75, 3.0)
	World._tend_wind_ups()
	World._resolve_hits()
	_check(him.hp == 100, "one step on, but a body between as it lands: the air (%d hp)" % him.hp)
	# Not a monster's: its wind-up keeps no start (its leads take lead_slack).
	var m := _build(["#######", "#.P.m.#", "#######"])
	var mon: Monster = m["m"][0]
	var far := m["P"][0] as Player
	far.free_pos = Vector2(2.0 - 1.0, 1.0)  # Out of its reach: neither the slack nor a kept start lands it.
	_check(not World._takes_windup_slack(mon) and not World._wind_up_reaches(mon, far, false, 3.0),
			"a monster's wind-up takes neither the slack nor the step")


## The knock-down grace (343 amended (2)): knocked down, a body can't be
## again until down_grace ticks after that one began; a blow inside it lands
## with its harm, no down. A player's and a monster's alike; the draugr's
## stagger too; a fall never waits on it.
func _test_down_grace() -> void:
	print("
== the knock-down grace: one follow-up, never a lock; players and monsters; the stagger; falls exempt (343 amended (2)) ==")
	var e := _build(["#########", "#.P...m.#", "#########"])
	var host: Player = e["P"][0]
	var foe: Monster = e["m"][0]
	for body: GridEntity in [foe, host]:
		var began := World.tick
		World.knock_down(body, null, 15)
		_check(World.is_down(body) and body.downed_at == began, "%s knocked down (until %d)" % [body.name, body.down_until])
		World.tick = began + 20
		World.knock_down(body, null, 15)
		_check(not World.is_down(body) and body.down_until == began + 15, "up at 20 ticks, inside the grace: not knocked down again")
		World.tick = began + 39
		World.knock_down(body, null, 15)
		_check(not World.is_down(body), "at 39: still not")
		World.tick = began + 40
		World.knock_down(body, null, 15)
		_check(World.is_down(body) and body.downed_at == began + 40, "at 40: knocked down again")
		World.tick = began + 50
		World.knock_down(body, null, 20, true)
		_check(World.is_down(body) and body.down_until == began + 70, "a fall inside the grace still floors it")
		World.tick = began + 200
	# A giant axe's blows on one foe: the first knocks down, the next inside the grace only harms.
	e = _build(["#########", "#.......#", "#..Pm...#", "#.......#", "#########"])
	host = e["P"][0]
	foe = e["m"][0]
	_give(host, "giant_axe")
	foe.max_hp = 100
	foe.hp = 100
	_wound_blow(host, foe)
	var first_down := foe.down_until
	_check(World.is_down(foe), "a giant axe's blow knocks the foe down")
	World.tick = foe.down_until + 1
	var hp := foe.hp
	_wound_blow(host, foe)
	_check(foe.hp < hp and not World.is_down(foe) and foe.down_until == first_down, "its next, the foe up but inside the grace: harm (%d), no down" % (hp - foe.hp))
	# The draugr never lies: staggered, and not again inside the grace.
	e = _build(["#########", "#.P...m.#", "#########"])
	foe = e["m"][0]
	foe.never_lies = true
	var at := World.tick
	World.knock_down(foe, null, 10)
	_check(World.is_stunned(foe) and not World.is_down(foe) and foe.downed_at == at, "the draugr staggered, not lying")
	World.tick = at + 15
	World.knock_down(foe, null, 10)
	_check(not World.is_stunned(foe), "inside the grace: not staggered again")
	World.tick = at + 40
	World.knock_down(foe, null, 10)
	_check(World.is_stunned(foe), "at 40: staggered again")


## A free body's attack order is held while its own commands walk it (its
## client's chase, ui's half), struck once in reach, given up after
## Player.FREE_CHASE_TICKS; never a grid step, which snapped it from centre
## to centre (697, combat's side; Jeff on v0.1.186: "left click on grave robber
## does move to them, but quite choppy").
func _test_free_chase() -> void:
	print("
== a free body's attack order: held, no grid step, struck in reach, given up after 4 s (697, combat's side) ==")
	var e := _build(["###########", "#P.......m#", "###########"])
	var host: Player = e["P"][0]
	var foe: GridEntity = e["m"][0]
	foe.stunned_until_tick = 1 << 30  # Stands still: the test walks only the player.
	host.free_pos = Vector2(host.tile)
	var hp := foe.hp
	World.order_attack(host, foe)
	for i in 10:
		World.step()
	_check(host.tile == Vector2i(1, 1) and host.free_pos == Vector2(1, 1) and host.action_order == GridEntity.Order.ATTACK,
			"held: no grid step taken in 1 s (%s, %s)" % [host.tile, host.free_pos])
	for i in Player.FREE_CHASE_TICKS:
		World.step()
	_check(host.action_order == GridEntity.Order.NONE and foe.hp == hp, "out of reach past 4 s: given up, nothing struck")
	World.order_attack(host, foe)
	var reached := Walk.to(host, Vector2i(8, 1))
	for i in 3:
		World.step()
	_check(reached and foe.hp < hp and host.action_order == GridEntity.Order.NONE,
			"walked into reach by its own commands: struck (%d -> %d)" % [hp, foe.hp])


## A free body's blows and shots (688, combat's side; ui: "an attack or
## swing stops the body for its windup"): a swing mid-walk is taken, not
## refused, and stops the body until its attack is ready again; a wind-up
## until it lands; shots and lobs start from its own centre (shot_origin),
## so an arrow from the edge of its cell flies that line.
## Jeff on v0.1.208 (the great bear): "clicking to run away from the swipes
## took multiple clicks". The coordinator's bar: one click away from a told
## blow always moves you at once, or as soon as a short pin ends. Measured:
## the ticks from a move held away to the body's first step, after a blow
## landed, and after a blow landed with another attack still ordered (a
## player clicking the foe again before clicking away).
func _test_click_away() -> void:
	print("
== Jeff's lost clicks: a click away after a blow moves you within a short pin ==")
	for queued in [false, true]:
		var e := _build(["##########", "#........#", "#...Pm...#", "#........#", "##########"])
		var host: GridEntity = e["P"][0]
		var foe: GridEntity = e["m"][0]
		host.free_pos = Vector2(host.tile)
		foe.acts = false
		foe.max_hp = 999
		foe.hp = 999
		_give(host, "sword")
		host.next_attack_tick = 0
		host.wind_up = {}
		World.command_attack(host, foe)
		var struck_at := -1
		for i in 20:
			World.step()
			if host.next_attack_tick > World.tick and struck_at < 0:
				struck_at = World.tick
				break
		if queued:
			World.command_attack(host, foe)  # Clicked again before clicking away.
		var stood := host.free_pos
		var waited := 0
		while waited < 40 and host.free_pos.distance_to(stood) < 0.05:
			World.free_input(host, Vector2.LEFT, World.TICK_DT)
			World.step()
			waited += 1
		var stepped := host.free_pos
		for i in 10:
			World.free_input(host, Vector2.LEFT, World.TICK_DT)
			World.step()
		var pinned_again := World.free_held(host) or host.next_attack_tick > World.tick and host.free_pos.distance_to(stepped) < 0.5
		print("  measured: %s, blow at tick %d, first step %d ticks after the click away (attack ticks %d); 10 ticks on, %.2f cells further%s"
				% ["another attack ordered" if queued else "after one blow", struck_at, waited, World.attack_ticks_of(host),
				host.free_pos.distance_to(stepped), ", pinned again" if pinned_again else ""])
		_check(host.free_pos.distance_to(stepped) > 0.5 and not pinned_again, "%s: and it keeps walking away, no blow pinning it again" % ["another attack ordered" if queued else "after one blow"])
		_check(struck_at >= 0 and waited <= World.BLOW_STAND_TICKS + 1,
				"%s: a click away moves the body within the short pin (%d ticks, the bar %d)" % ["another attack ordered" if queued else "after one blow", waited, World.BLOW_STAND_TICKS + 1])


## Decision 942: a player's wind-up order given before a told cell on her began waits while that red is
## live on her cell and lands at or before her strike (kept, then begun the tick it is gone); one given once
## the red showed (a click on the foe with the red on her) is her own and begins; a red elsewhere holds
## nothing; a swing order waits as an attack does. Narrowed (the coordinator, on enemy-ai's grey rows): a
## blow with no wind-up (fists) is never held, nor a wind-up whose strike lands before the red does.
func _test_red_hold() -> void:
	print("
== a wind-up ordered before the red on her waits it out, unless it lands first; a press or fists begin (942) ==")
	for row: String in ["ordered before", "pressed in it", "red elsewhere", "a swing ordered before", "its strike lands first", "fists ordered before", "stepped out"]:
		var e := _build(["##########", "#........#", "#...Pm...#", "#........#", "##########"])
		var host: GridEntity = e["P"][0]
		var foe: GridEntity = e["m"][0]
		host.free_pos = Vector2(host.tile)
		foe.acts = false
		foe.max_hp = 999
		foe.hp = 999
		if row != "fists ordered before":
			_give(host, "giant_axe")  # A 6-tick wind-up.
		host.wind_up = {}
		var at := host.tile
		World.recent_logs.clear()  # This row's lines alone (World.reset keeps them).
		host.next_attack_tick = World.tick + 6  # Recovering from a blow before: the order waits its turn.
		# The red lands 8 ticks after it shows, before a wind-up begun at 6 strikes (12); 14 lands after it.
		var lead := 14 if row == "its strike lands first" else 8
		var told := 0
		var shape := Telegraph.line(foe.tile, Vector2(-1, 0), 3.0)
		if row == "red elsewhere":
			shape = Telegraph.line(foe.tile + Vector2i(0, 1), Vector2(-1, 0), 3.0)  # The row below hers.
		if row == "pressed in it":
			told = World.telegraph(foe, "swipe", shape, lead)
			World.step()
			World.command_attack(host, foe)
		elif row == "a swing ordered before":
			World.order_swing(host, Vector2i(1, 0))  # As Main does for the "swing" command (the WASD click).
			World.step()
			told = World.telegraph(foe, "swipe", shape, lead)
		else:
			World.command_attack(host, foe)
			World.step()
			told = World.telegraph(foe, "swipe", shape, lead)
		var lands := int(World.telegraphs().get(told, {}).get("lands_tick", -1))
		var cells := World.told_cells(told)
		_check(told != 0 and (cells.has(at) != (row == "red elsewhere")), "%s: the red %s her cell %s (%s)" % [row, "beside" if row == "red elsewhere" else "on", at, cells])
		if row == "stepped out":
			# Her own key out of it, off the way to him (Jeff's lost clicks, World._free_drop_order): the
			# order is dropped as ever, not kept for after the red.
			for i in 8:
				World.free_input(host, Vector2.UP, World.TICK_DT)
				World.step()
			_check(host.action_order == GridEntity.Order.NONE and host.wind_up.is_empty() and World.struck_cell(host) != at,
					"%s: a step off his way drops the order as before; no wind-up (at %s, order %d)" % [row, World.struck_cell(host), host.action_order])
			continue
		var began := -1
		while World.tick <= lands + 3 and began < 0:
			World.step()
			if not host.wind_up.is_empty() or foe.hp < 999:  # Wound up, or struck (fists wind up nothing).
				began = World.tick
		var held := World.recent_logs.filter(func(line: String) -> bool: return line.begins_with("red hold: "))
		match row:
			"ordered before", "a swing ordered before":
				_check(began > lands, "%s: nothing begun while the red lay on her; begun the tick after it landed (began %d, it lands %d)" % [row, began, lands])
				_check(held.size() == 2 and str(held[0]).begins_with("red hold: a player's") and str(held[1]).begins_with("red hold: ends after")
						and not held.any(func(line: String) -> bool: return line.contains(String(host.name))),
						"%s: the hold's two server lines, naming no player (%s)" % [row, held])
			_:
				_check(began >= 0 and began < lands and held.is_empty(), "%s: begun at once, her turn come, nothing held (began %d, it lands %d, %s)" % [row, began, lands, held])
		if told != 0:
			World.end_telegraph(told, false)

## A wind-up clicked with a walk key held is never given up by that walk (the coordinator's
## ruling on combat's finding): its plant holds through its landing tick, so it is struck
## before any step of his own. Measured over starting points spread evenly across his cell
## (10 by 10), a sword's lead walking past the foe and walking away, a giant axe's heavy
## pressed on at him, its walk 20 degrees off the way to him each tick (within
## WIND_UP_KEEP_ANGLE, so the walk keeps it; off it, 392 amended gives it up as ever): how
## many of the wind-ups begun were given up.
## 887 (the coordinator's pins): a sword's lead walked off its way now lets the body step, and
## its blow is judged as it lands: every one with the foe still in reach (lead_slack past it)
## lands, as 392 amended (6) had it; only one whose step took the striker out of reach is given
## up, never swung at the air, and its stamina is given back.
func _test_wind_up_kept() -> void:
	print("
== a wind-up clicked walking: his own walk never gives it up while he is in reach (392 amended (6), 887) ==")
	for row: Array in [["sword", Vector2.UP, "walking past"], ["sword", Vector2.LEFT, "walking away"], ["giant_axe", Vector2.ZERO, "pressing on at him"]]:
		var tally := {"began": 0, "given up": 0, "landed": 0, "struck the air": 0, "given up in reach": 0, "landed out of reach": 0, "paid for nothing": 0}
		for ix in 10:
			for iy in 10:
				var offset := Vector2(-0.45 + 0.1 * ix, -0.45 + 0.1 * iy)
				var out := _wind_up_kept_run(row[0], row[1], offset)
				var end: String = out["end"]
				if end == "":
					continue
				tally["began"] += 1
				tally[end] += 1
				if end == "given up" and bool(out["reach"]):
					tally["given up in reach"] += 1
				if end == "landed" and not bool(out["reach"]):
					tally["landed out of reach"] += 1
				if end == "given up" and not bool(out["stamina_back"]):
					tally["paid for nothing"] += 1
		print("  measured: %s, %s: of %d wind-ups begun, %d given up, %d landed, %d struck the air" % [row[0], row[2], tally["began"],
				tally["given up"], tally["landed"], tally["struck the air"]])
		if row[0] == "sword":
			_check(tally["began"] >= 50 and tally["given up in reach"] == 0 and tally["struck the air"] == 0,
					"%s %s: of %d, none given up with him in reach, none swung at the air (%d given up, all out of reach)" % [row[0], row[2], tally["began"], tally["given up"]])
			_check(tally["paid for nothing"] == 0, "%s %s: a lead given up costs no stamina (%d paid)" % [row[0], row[2], tally["paid for nothing"]])
		else:
			_check(tally["began"] >= 50 and tally["given up"] == 0, "%s %s: none of %d given up by his own walk (%d)" % [row[0], row[2], tally["began"], tally["given up"]])
	# The reader's step (887): from the edge of reach, straight away from him, the lead is let go.
	var e := _build(["#########", "#.......#", "#.......#", "#..P.m..#", "#.......#", "#.......#", "#########"])
	var host: GridEntity = e["P"][0]
	var foe: GridEntity = e["m"][0]
	foe.acts = false
	_give(host, "sword")
	# From the far edge of his reach (found 0.05 at a time), so a step of the lead's ticks takes her past lead_slack.
	var x := 4.0
	while x > 1.5:
		World._relocate(host, Vector2i(roundi(x), 3))
		host.free_pos = Vector2(x, 3.0)
		if not World.in_reach(host, foe):
			break
		x -= 0.05
	x += 0.05
	World._relocate(host, Vector2i(roundi(x), 3))
	host.free_pos = Vector2(x, 3.0)
	host.next_attack_tick = 0
	host.next_move_tick = 0
	var hp := foe.hp
	var stamina := host.stamina
	_check(World.try_wind_up(host, foe), "(the reader's step: wound up from the edge of reach)")
	var paid := stamina - host.stamina
	var stepped_at := -1
	for i in World.windup_ticks(host) + 1:
		World.free_input(host, Vector2.LEFT, World.TICK_DT)
		var was := host.free_pos
		World.step()
		if stepped_at < 0 and host.free_pos.distance_to(was) > 0.01:
			stepped_at = i
	_check(stepped_at == 0, "the reader's step: walked off the lead, the body steps the tick it is asked (step %d)" % stepped_at)
	_check(host.wind_up.is_empty() and foe.hp == hp and host.stamina == stamina and paid > 0,
			"out of reach as it fell due (from %.2f, now %.2f apart): given up, no blow, the %d stamina given back (%d -> %d)" % [
			World.body_centre(foe).x - x, World.body_centre(host).distance_to(World.body_centre(foe)), paid, stamina, host.stamina])


## One of _test_wind_up_kept's: [param weapon] in hand, from his cell's centre plus
## [param offset], the walk key [param way] held (ZERO: pressed on at him, 20 degrees off
## the way to him each tick) and the attack clicked the first tick: {"end": how his wind-up
## ended ("given up", "landed", "struck the air"; "" if none began), "reach": whether the foe
## was in its reach as it ended (lead_slack past it for a lead), "stamina_back": whether the
## stamina it cost was back by then}.
func _wind_up_kept_run(weapon: String, way: Vector2, offset: Vector2) -> Dictionary:
	var e := _build(["#########", "#.......#", "#.......#", "#....m..#", "#...P...#", "#.......#", "#########"])
	var host: GridEntity = e["P"][0]
	var foe: GridEntity = e["m"][0]
	if way != Vector2.UP:
		World._relocate(host, foe.tile - Vector2i(1, 0))
	host.free_pos = Vector2(host.tile) + offset
	foe.acts = false
	foe.max_hp = 999
	foe.hp = 999
	_give(host, weapon)
	host.next_attack_tick = 0
	host.wind_up = {}
	var hp0 := foe.hp
	var began := false
	var stamina0 := host.stamina
	var lead := false
	for i in 30:
		var walk := way
		if walk == Vector2.ZERO:
			walk = (World.body_centre(foe) - World.body_centre(host)).normalized().rotated(deg_to_rad(-20.0))
		World.free_input(host, walk, World.TICK_DT)
		if i == 0:
			stamina0 = host.stamina
			World.command_attack(host, foe)
		World.step()
		if not began:
			if host.wind_up.is_empty():
				return {"end": ""}
			began = true
			lead = bool(host.wind_up.get("lead", false))
		elif host.wind_up.is_empty():
			var reach := World._wind_up_reaches(host, foe, lead)
			var end := "landed" if foe.hp < hp0 else ("struck the air" if host.next_attack_tick > World.tick else "given up")
			return {"end": end, "reach": reach, "stamina_back": host.stamina >= stamina0}
	return {"end": "given up", "reach": World._wind_up_reaches(host, foe, lead), "stamina_back": host.stamina >= stamina0}


## Jeff on v0.1.208: the war hammer's knockback too high; the
## coordinator's ask: a stagger and a one-cell shove (its verb's
## "max_cells"). Measured: a player's hammer blow, standing and walking in,
## on foes of three weights: the cells slid and whether it is staggered.
func _test_hammer_shove() -> void:
	print("
== the war hammer's blow: a stagger and a one-cell shove (Jeff: knockback too high) ==")
	for walking in [false, true]:
		for mass: float in [40.0, 70.0, 120.0]:
			var e := _build(["##############", "#............#", "#..P.m.......#", "#............#", "##############"])
			var host: GridEntity = e["P"][0]
			var foe: GridEntity = e["m"][0]
			host.free_pos = Vector2(host.tile)
			foe.acts = false
			foe.max_hp = 999
			foe.hp = 999
			foe.mass = mass
			_give(host, "hammer")
			host.next_attack_tick = 0
			host.wind_up = {}
			if not walking:
				World._relocate(host, foe.tile - Vector2i(1, 0))
				host.free_pos = Vector2(host.tile)
			var from := foe.tile
			World.command_attack(host, foe)
			var landed := false
			for i in 30:
				if walking:
					World.free_input(host, Vector2.RIGHT, World.TICK_DT)
				World.step()
				if host.next_attack_tick > World.tick:
					landed = true
					break
			var staggered := World.is_stunned(foe)
			var cells := World.distance(from, foe.tile)
			var label := "%s, a %d kg foe" % ["walking in" if walking else "standing", int(mass)]
			print("  measured: %s: slid %d cells, %s" % [label, cells, "staggered" if staggered else "not staggered"])
			_check(landed and cells <= 1, "%s: the blow lands and shoves it a cell at most (%d)" % [label, cells])
			if mass <= 70.0:
				_check(cells == 1 and staggered, "%s: a cell, and staggered (%d, %s)" % [label, cells, staggered])


func _test_free_blows() -> void:
	print("\n== a free body: a swing mid-walk stops it for the blow; its shots fly from its own centre (688, combat's side) ==")
	var e := _build(["############", "#P.........#", "#.........m#", "############"])
	var host: GridEntity = e["P"][0]
	var foe: GridEntity = e["m"][0]
	host.free_pos = Vector2(host.tile)
	_check(World.free_body(host) and not World.free_body(foe), "(free_walk: the player a free body, the monster on its cells)")
	for i in 3:
		Walk.toward(host, Vector2i(6, 1))
		World.step()
	_check(host.free_way.length() > 0.0, "(walking: %s cells a tick)" % host.free_way)
	host.next_attack_tick = 0
	_check(World.try_swing(host, Vector2i.RIGHT) and host.free_way == Vector2.ZERO and World.free_held(host),
			"a swing mid-walk: taken, not refused, and the body stops")
	var stood := host.free_pos
	World.free_input(host, Vector2.RIGHT, World.TICK_DT)
	World.step()
	_check(host.free_pos == stood, "it stands for the blow: the walk keys do nothing (%s)" % host.free_pos)
	while World.tick < host.next_attack_tick:
		World.step()
	World.free_input(host, Vector2.RIGHT, World.TICK_DT)
	World.step()
	_check(host.free_pos.x > stood.x and not World.free_held(host), "its attack ready again: it walks on (%s)" % host.free_pos)
	# Shots from its own centre: drawn at the bottom edge of its cell, a shallow line crosses into the row below.
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	World._relocate(host, Vector2i(1, 1))
	host.free_pos = Vector2(1.0, 1.45)
	var angle := atan2(0.1, 8.0)
	var from_edge := World.shot_aim(host, angle, 9)
	var from_centre := World.shot_ray(host.tile, angle, 9)
	_check(World.shot_origin(host) == host.free_pos and from_edge["hit"] == foe and not foe.tile in from_centre["cells"],
			"from where it stands in its cell: the arrow on that line strikes the one in the row below, as one from the cell's centre would not (%s)" % [from_edge["hit"]])
	World.fields.outdoor = true
	World.try_stance(host, "draw", true)
	host.raised_tick = World.tick - 12  # Full draw: 9 cells.
	_check(World.lob_aim(host, Vector2i(10, 1)) == Vector2i((host.free_pos + Vector2(9.0, 0.0)).round()),
			"a lob is drawn in to its reach from the body's own centre (%s)" % World.lob_aim(host, Vector2i(10, 1)))
	World.try_stance(host, "")
	World.fields.outdoor = false


## The lob (decision 677; Jeff: "right click hold and release to fire. a hit
## would cause a knock down impact"): a draw aimed at the sky, its first step
## lob_draw_min in; its circle narrowing by the step; aimed in to the reach;
## loosed for lob_cost; from lob_ticks later a volley (677 amended (2)), a
## fall a tick, each on whoever stands where it falls then, the first
## knocking down (a draugr staggered); one that stepped out is missed; never
## onto a roof or a wall.
func _test_lob() -> void:
	print("\n== the lob: the bow at the sky, a circle, down on whoever stands there when it lands, knocked down (decision 677) ==")
	var e := _build(["####################", "#P.......m....m....#", "####################"])
	World.fields.outdoor = true
	var host: GridEntity = e["P"][0]
	var near: GridEntity = e["m"][0]  # 8 cells off.
	var far: GridEntity = e["m"][1]  # 13 cells off.
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var verb := Items.verb_of("bow")
	_check(World.try_stance(host, "draw", true) and host.raised == "draw" and host.lobbing, "the right button with a bow: drawn, at the sky")
	_check(not World.try_stance(host, "draw") and host.lobbing, "one draw at a time: a flat draw is refused while lobbing")
	_check(not World.try_loose(host, 0.0) and host.raised == "draw", "nor does a flat loose let a lob go")
	host.raised_tick = World.tick - 4
	_check(World.draw_step(host) == -1 and World.lob_radius(host) < 0.0, "4 ticks in: before its first step (lob_draw_min %d)" % int(verb["lob_draw_min"]))
	host.raised_tick = World.tick - 5
	_check(World.draw_step(host) == 0 and is_equal_approx(World.lob_radius(host), 2.5), "5 ticks: the first step, a circle 2.5 cells across")
	host.raised_tick = World.tick - 12
	_check(World.draw_step(host) == 1 and is_equal_approx(World.lob_radius(host), 1.0) and World.lob_aim(host, Vector2i(19, 1)) == Vector2i(10, 1),
			"the aimed step (928): 1 cell, and aimed past the reach it is drawn in to 9 cells (%s)" % World.lob_aim(host, Vector2i(19, 1)))
	host.raised_tick = World.tick - 40
	_check(is_equal_approx(World.lob_radius(host), 0.5), "held on: half a cell")
	# 677 amended (3): the circle by the aim's share of the reach.
	host.raised_tick = World.tick - 5
	_check(is_equal_approx(World.lob_circle_at(host, Vector2i(10, 1)), 2.5) and is_equal_approx(World.lob_circle_at(host, Vector2i(19, 1)), 2.5),
			"a first step's lob at its full reach (9 cells since 928's snap), or past it: the whole circle, 2.5")
	_check(is_equal_approx(World.lob_circle_at(host, Vector2i(3, 1)), 1.0) and is_equal_approx(World.lob_circle_at(host, Vector2i(6, 1)), 2.5 * 5.0 / 9.0),
			"nearer, the circle shrinks with the distance: 2 cells off 1.0 (lob_volley_min), 5 off 2.5 x 5/9")
	host.raised_tick = World.tick - 40
	_check(is_equal_approx(World.lob_circle_at(host, Vector2i(3, 1)), 1.0), "held on and near: never under lob_volley_min")
	var landed := []
	var on_landed := func(by: GridEntity, cell: Vector2i, hit: GridEntity) -> void: landed.append([cell, hit])
	World.lob_landed.connect(on_landed)
	host.stamina = 50
	near.max_hp = 100
	near.hp = 100
	var blow := roundi(host.attack_damage * float(verb["damage"]) * float(verb["lob_damage"]))
	var ticks := World.lob_ticks(verb, 8)
	_check(World.try_lob(host, near.tile) and host.raised == "" and not host.lobbing and host.stamina == 50 - int(verb["lob_cost"]),
			"let go: loosed, the stance ended, %d stamina paid (%d)" % [int(verb["lob_cost"]), host.stamina])
	var lob: Dictionary = World._lobs.back()
	var falls: PackedVector2Array = lob["falls"]
	var inside := true
	for point in falls:
		inside = inside and point.distance_to(Vector2(near.tile)) <= 1.0 + 0.001 and World.lob_open(Vector2i(point.round()))
	_check(falls.size() == int(verb["lob_volley"]) and inside,
			"a volley: %d falls, each within the circle (1.0, held on: lob_volley_min) and on open ground in the corridor (%s)" % [falls.size(), falls])
	# Two on it and one beside, to read each fall.
	var aside := near.tile + Vector2i(1, 0)
	lob["falls"] = PackedVector2Array([Vector2(near.tile), Vector2(near.tile) + Vector2(0.3, 0.2), Vector2(aside)])
	for i in ticks - 1:
		World.step()
	_check(near.hp == 100 and landed.is_empty(), "aloft %d ticks at 8 cells: nothing yet" % ticks)
	World.step()
	var down_until := near.down_until
	_check(near.hp == 100 - blow and World.is_down(near) and landed == [[near.tile, near]],
			"the first down on it: %d (lob_damage %.1f an arrow) and knocked down" % [100 - near.hp, float(verb["lob_damage"])])
	World.step()
	_check(near.hp == 100 - 2 * blow and near.down_until == down_until and landed.size() == 2,
			"the second, a tick on, a point off its centre in its cell: %d more, not knocked down again" % blow)
	World.step()
	_check(near.hp == 100 - 2 * blow and landed.size() == 3 and landed[2] == [aside, null] and World._lobs.is_empty(),
			"the third beside it: a thud in the ground, the volley done")
	var seen_outside := 0
	for n in 40:
		for point in World.volley_falls(Vector2i(10, 1), 1.0, 3, n):
			if point.distance_to(Vector2(10, 1)) > 1.001 or not World.lob_open(Vector2i(point.round())):
				seen_outside += 1
	_check(seen_outside == 0, "forty volleys rolled in a corridor: every fall in the circle and on open ground (%d not)" % seen_outside)
	# One that steps out before it comes down is missed.
	landed.clear()
	far.max_hp = 100
	far.hp = 100
	World.try_stance(host, "draw", true)
	host.raised_tick = World.tick - 60
	var aimed := far.tile
	_check(World.try_lob(host, aimed), "lobbed at the far one, 13 cells")
	World._lobs.back()["falls"] = PackedVector2Array([Vector2(aimed), Vector2(aimed), Vector2(aimed)])
	World._relocate(far, aimed + Vector2i(2, 0))
	for i in World.lob_ticks(verb, 13) + 2:
		World.step()
	_check(far.hp == 100 and landed == [[aimed, null], [aimed, null], [aimed, null]], "it stepped out: all three missed, in the ground (%s)" % [landed])
	# A draugr never lies: staggered.
	(far as Monster).never_lies = true
	World._relocate(far, aimed)
	World.try_stance(host, "draw", true)
	host.raised_tick = World.tick - 60
	World.try_lob(host, aimed)
	World._lobs.back()["falls"] = PackedVector2Array([Vector2(aimed), Vector2(aimed), Vector2(aimed)])
	for i in World.lob_ticks(verb, 13) + 2:
		World.step()
	_check(far.hp < 100 and not World.is_down(far) and World.is_stunned(far), "one that never lies is staggered instead")
	# Never onto a roof, nor before its first step.
	World.fields._roofed[Vector2i(6, 1)] = true
	World.try_stance(host, "draw", true)
	host.raised_tick = World.tick - 60
	_check(not World.try_lob(host, Vector2i(6, 1)) and host.raised == "" and not World.lob_open(Vector2i(6, 1)),
			"under a roof: nothing loosed, the stance ended")
	World.try_stance(host, "draw", true)
	host.raised_tick = World.tick - 2
	var lobs_before := World._lobs.size()
	_check(World.try_lob(host, Vector2i(5, 1)) and host.lob_held == Vector2i(5, 1) and host.raised == "draw" and host.lobbing and World._lobs.size() == lobs_before,
			"let go before its first step: held on its cell, still drawn, nothing up yet (677 amended (4); _test_lob_tap)")
	host.lob_held = World.NO_CELL
	World.try_stance(host, "")
	World.fields.outdoor = false
	_check(not World.lob_open(Vector2i(5, 1)), "indoors: nowhere to come down")
	World.lob_landed.disconnect(on_landed)
	var a := Vector3(0, 1.4, 0)
	var b := Vector3(10, 0, 0)
	_check(World.lob_point(a, b, 0.0) == a and World.lob_point(a, b, 1.0) == b and World.lob_point(a, b, 0.5).y > 3.0,
			"lob_point: from the bow to the ground, 2.5 m up at its middle over 10 m (%s)" % World.lob_point(a, b, 0.5))


## 677 amended (4): the lob takes the flat loose's 928 rule. A right tap let go before the
## first step keeps its cell and stance and lobs the tick that step counts, the step-0 lob
## exactly (an 8-tick hold is step 0 too; 12 ticks is step 1); a let-down after the release
## keeps it; a blow before then drops it; a closed aim lobs nothing and prints nothing; taps in
## a row never lob faster than the flat cycle looses; the other kind's tap inside a held shot
## waits whole and is replayed at what it was let go at (both crossings), cleared by a let-down
## before its release, dropped with nothing loosed by a blow or the bow leaving the hand.
func _test_lob_tap() -> void:
	print("\n== a quick right click lobs: held to the first step, the step-0 lob; the crossings with the flat shot wait whole (677 amended (4)) ==")
	var e := _build(["####################", "#P.......m.........#", "####################"])
	World.fields.outdoor = true
	var host: GridEntity = e["P"][0]
	var mark: GridEntity = e["m"][0]
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	World.set_arts(host, {})
	var verb := Items.verb_of("bow")
	var aim := Vector2i(7, 1)  # 6 cells east, inside the first step's 9.
	var flat := []
	var on_loose := func(by: GridEntity, angle: float, step: int) -> void:
		if by == host:
			flat.append([World.tick, step, angle])
	World.loosed.connect(on_loose)
	# The lob loose lines _log wrote since the last call (seen[0]: World.logged then).
	var seen := [World.logged]
	var lobs_since := func() -> Array:
		var fresh := mini(World.logged - int(seen[0]), World.recent_logs.size())
		seen[0] = World.logged
		var out := []
		for line: String in World.recent_logs.slice(World.recent_logs.size() - fresh):
			if line.begins_with("lob: ") and " falls in a circle " in line:  # The loose's line; a fall's hit reads "lob: X's hits".
				out.append(line)
		return out
	var ready := func() -> void:
		World.try_stance(host, "")
		host.loose_held = NAN
		host.lob_held = World.NO_CELL
		host.shot_queued = {}
		host.draw_queued = false
		host.stamina = host.max_stamina
		mark.hp = 500
		for i in 12:
			World.step()
		host.bow_ready_tick = World.tick
		flat.clear()
		lobs_since.call()
	var circle := func(line: String) -> String:
		var m := RegEx.create_from_string("falls in a circle ([0-9.]+) \\(step (\\d+)\\)").search(line)
		return "%s step %s" % [m.get_string(1), m.get_string(2)] if m != null else "?"
	var falls_of := func(line: String) -> int:
		var m := RegEx.create_from_string(", (\\d+) falls").search(line)
		return int(m.get_string(1)) if m != null else -1
	# (1) Taps let go at 1, 2, 3 and 4 ticks: each lobs at tick 5, on the cell let go at, as the step-0 lob.
	ready.call()
	host.raised_tick = World.tick
	var step0 := ""
	host.raised = "draw"
	host.lobbing = true
	host.raised_tick = World.tick - 5
	step0 = "%.1f step 0" % World.lob_circle_at(host, aim)
	host.raised = ""
	host.lobbing = false
	var taps := []
	for early: int in [1, 2, 3, 4]:
		ready.call()
		World.try_stance(host, "draw", true)
		var began := World.tick
		for i in early:
			World.step()
		var held := World.try_lob(host, aim) and host.lob_held == aim and host.raised == "draw"
		var at := -1
		var line := ""
		for i in 8:
			World.step()
			var got: Array = lobs_since.call()
			if not got.is_empty():
				at = World.tick - began
				line = got[0]
				break
		taps.append([early, held, at, circle.call(line), falls_of.call(line), ("at %s" % aim) in line])
	_check(taps.all(func(t: Array) -> bool: return t[1] and t[2] == 5 and t[3] == step0 and t[4] == int(verb.get("lob_volley", 3)) and t[5]),
			"a right tap let go at 1, 2, 3 or 4 ticks: held, and lobbed at tick 5 on the cell let go at, the step-0 lob exactly (%s falls in a circle %s) (%s)" % [verb.get("lob_volley", 3), step0, taps])
	# Holding still buys something: 8 ticks is still step 0; 12 is step 1, its circle narrower.
	var holds := []
	for hold: int in [8, 12]:
		ready.call()
		World.try_stance(host, "draw", true)
		for i in hold:
			World.step()
		World.try_lob(host, aim)
		var got: Array = lobs_since.call()
		holds.append([hold, circle.call(got[0] if not got.is_empty() else "")])
	host.raised = "draw"
	host.lobbing = true
	host.raised_tick = World.tick - 12
	var step1 := "%.1f step 1" % World.lob_circle_at(host, aim)
	host.raised = ""
	host.lobbing = false
	_check(holds[0][1] == step0 and holds[1][1] == step1 and step1 != step0,
			"an 8-tick hold is still step 0 (%s); 12 ticks is step 1, a narrower circle (%s) (%s)" % [step0, step1, holds])
	# A let-down after the release keeps it; a blow before tick 5 drops it.
	ready.call()
	World.try_stance(host, "draw", true)
	var began_down := World.tick
	World.step()
	World.try_lob(host, aim)
	World.try_stance(host, "")  # The right button's own let-down, or Shift let go.
	var kept_at := -1
	for i in 8:
		World.step()
		if not lobs_since.call().is_empty():
			kept_at = World.tick - began_down
			break
	_check(kept_at == 5, "let go, then let down: the lob still goes up at tick 5 (%d)" % kept_at)
	ready.call()
	World.try_stance(host, "draw", true)
	World.step()
	World.try_lob(host, aim)
	World.knock_down(host, mark, 1)
	var after_blow := []
	for i in 8:
		World.step()
		after_blow.append_array(lobs_since.call())
	_check(after_blow.is_empty() and host.lob_held == World.NO_CELL, "a blow before tick 5: dropped, nothing lobbed (%s)" % [after_blow])
	for i in 30:
		World.step()  # Up again.
	# (5) A closed aim lobs nothing and prints nothing.
	ready.call()
	World.fields._roofed[aim] = true
	World.try_stance(host, "draw", true)
	World.step()
	World.try_lob(host, aim)
	var logged_was := World.logged
	for i in 8:
		World.step()
	_check(lobs_since.call().is_empty() and World.logged == logged_was and host.raised == "" and host.lob_held == World.NO_CELL,
			"a tap at a roofed cell: at tick 5 nothing lobbed and nothing printed, the stance ended (logged %d -> %d)" % [logged_was, World.logged])
	World.fields._roofed.erase(aim)
	# (2) Cadence: right taps one after another, each pressed the first tick it may be and let go the next, never
	# lob closer together than the flat cycle looses (928: 6 ticks); a lob's first step is at 5, so 7.
	ready.call()
	var lob_ticks: Array[int] = []
	var pressed_at := -99
	for i in 40:
		if pressed_at == World.tick - 1:
			World.try_lob(host, aim)
		elif host.raised == "" and host.shot_queued.is_empty() and pressed_at < World.tick - 1:
			World.try_stance(host, "draw", true)
			pressed_at = World.tick
		World.step()
		if not lobs_since.call().is_empty():
			lob_ticks.append(World.tick)
	var gaps := []
	for i in range(1, lob_ticks.size()):
		gaps.append(lob_ticks[i] - lob_ticks[i - 1])
	_check(gaps.size() >= 3 and gaps.all(func(g: int) -> bool: return g >= 6), "right taps in a row: lobs %s ticks apart, none closer than the flat's 6" % [gaps])
	# (3) A right tap inside a held flat loose: the flat flies at 4; the lob waits whole, drawn when the string hand
	# is back (2 ticks) and lobbed at its first step (5) on the cell let go at.
	ready.call()
	World.try_stance(host, "draw")
	var drew_flat := World.tick
	World.step()
	World.try_loose(host, 0.0)
	var queued_lob := not World.try_stance(host, "draw", true) and not host.shot_queued.is_empty()
	World.step()
	var let_lob := World.try_lob(host, aim) and bool(host.shot_queued.get("let", false))
	World._relocate(host, Vector2i(2, 1))  # Stepped since: the lob still comes down on the cell let go at.
	var lob_at := -1
	var lob_line := ""
	for i in 16:
		World.step()
		var got: Array = lobs_since.call()
		if not got.is_empty():
			lob_at = World.tick
			lob_line = got[0]
			break
	World._relocate(host, Vector2i(1, 1))
	var flat_at: int = flat[0][0] if not flat.is_empty() else -1
	_check(queued_lob and let_lob and flat_at - drew_flat == 4 and lob_at - flat_at == 2 + 5 and ("at %s" % aim) in lob_line,
			"a right tap inside a held flat loose: the flat at 4 (%d), the lob waits and goes up 2 + 5 ticks after it (%d), on the cell let go at though the body stepped since (%s)" % [flat_at - drew_flat, lob_at - flat_at, lob_line])
	# A Shift-left tap inside a held lob: the lob at 5; the flat waits whole, drawn 2 ticks after, flown at its first step (4),
	# at the angle let go at though the body has turned since.
	ready.call()
	World.try_stance(host, "draw", true)
	var drew_lob := World.tick
	World.step()
	World.try_lob(host, aim)
	var queued_flat := not World.try_stance(host, "draw") and not host.shot_queued.is_empty()
	World.step()
	var let_flat := World.try_loose(host, 0.3) and bool(host.shot_queued.get("let", false))
	host._world_set_facing(Vector2i(-1, 0))  # Turned away since.
	lob_at = -1
	for i in 16:
		World.step()
		if lob_at < 0 and not lobs_since.call().is_empty():
			lob_at = World.tick
		if not flat.is_empty():
			break
	flat_at = flat[0][0] if not flat.is_empty() else -1
	_check(queued_flat and let_flat and lob_at - drew_lob == 5 and flat_at - lob_at == 2 + 4 and not flat.is_empty() and is_equal_approx(flat[0][2], 0.3),
			"a Shift-left tap inside a held lob: the lob at 5 (%d), the flat waits and flies 2 + 4 ticks after it (%d), at the angle let go at (%s)" % [lob_at - drew_lob, flat_at - lob_at, flat])
	# Let down before its release: nothing replayed.
	ready.call()
	World.try_stance(host, "draw", true)
	World.step()
	World.try_lob(host, aim)
	World.try_stance(host, "draw")
	World.try_stance(host, "")  # Shift let go before the left was.
	var late := World.try_loose(host, 0.0)
	for i in 16:
		World.step()
	_check(not late and flat.is_empty() and host.shot_queued.is_empty() and host.raised == "",
			"a queued tap let down before its release: the lob goes up, nothing replayed after it, the late release takes nothing (%s)" % [flat])
	# A blow, or the bow leaving the hand, between the two: the queued shot dropped, nothing loosed.
	var dropped := []
	for how: String in ["a blow", "the bow gone"]:
		ready.call()
		World.try_stance(host, "draw", true)
		World.step()
		World.try_lob(host, aim)
		World.try_stance(host, "draw")
		World.try_loose(host, 0.0)
		var bow := 0
		if how == "a blow":
			World.knock_down(host, mark, 1)
		else:
			bow = World.take_item(host, host, Player.RIGHT_HAND)
		for i in 16:
			World.step()
		dropped.append([how, flat.duplicate(), host.shot_queued.is_empty()])
		if bow != 0:
			World.put_item(host, host, Player.RIGHT_HAND, bow)
		for i in 30:
			World.step()
	_check(dropped.all(func(d: Array) -> bool: return d[1].is_empty() and d[2]), "a queued shot with a blow or the bow gone before its turn: dropped, nothing loosed (%s)" % [dropped])
	World.loosed.disconnect(on_loose)
	World.fields.outdoor = false


## The bow held (decision 669): at full draw or past it the holder's
## stamina drains, none coming back, and at 0 the arms give out (the bow let
## down, nothing loosed); below full draw nothing drains; the damage by the
## struck body's band past full draw.
func _test_draw_held() -> void:
	print("
== a bow held at full draw tires the arms; past it the reach grows, weaker the farther out (decision 669) ==")
	var e := _build(["####################", "#P.......m.....m...#", "####################"])
	var host: GridEntity = e["P"][0]
	var near: GridEntity = e["m"][0]  # 8 cells off.
	var far: GridEntity = e["m"][1]  # 14 cells off.
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var blow := host.attack_damage * float(Items.verb_of("bow")["damage"])
	near.max_hp = 100
	near.hp = 100
	far.max_hp = 100
	far.hp = 100
	World.shoot(host, 0.0, 4)
	_check(near.hp == 100 - roundi(blow * 1.6), "drawn to the last band, a body within 9 cells takes full strength (%d)" % (100 - near.hp))
	World.despawn(near)
	World.shoot(host, 0.0, 4)
	_check(far.hp == 100 - roundi(blow * 0.8), "one 14 cells out, in the last band, takes the least (669 amended: 0.8) (%d)" % (100 - far.hp))
	far.hp = 100
	World.shoot(host, 0.0, 3)
	_check(far.hp == 100, "drawn only to the second band (13 cells), the arrow falls short of it")
	_check(World.try_stance(host, "draw"), "drawn")
	host.stamina = 50
	for i in 5:
		World.step()
	_check(host.raised == "draw" and host.stamina >= 50, "before the aimed step nothing drains, though full from 4 ticks (928) (%d)" % host.stamina)
	host.raised_tick = World.tick - 12
	var given := []
	var shots := []
	var on_given := func(by: GridEntity) -> void: given.append(by)
	var on_loose := func(by: GridEntity, _angle: float, _step: int) -> void: shots.append(by)
	World.draw_given_up.connect(on_given)
	World.loosed.connect(on_loose)
	host.stamina = 5
	World.step()
	_check(host.stamina == 4 and host.raised == "draw", "aimed, 1 a tick (669 amended, 928) (%d)" % host.stamina)
	for i in 3:
		World.step()
	_check(host.stamina == 1 and host.raised == "draw", "none comes back while held (%d)" % host.stamina)
	World.step()
	_check(host.stamina == 0 and host.raised == "" and given == [host] and shots.is_empty(),
			"at 0 the arms give out: the bow let down, nothing loosed (%s)" % [given])
	World.step()
	_check(host.winded, "and winded")
	World.draw_given_up.disconnect(on_given)
	World.loosed.disconnect(on_loose)


## 928 (Jeff's report, 11-14: "you draw by explosively pulling"): a 3-tick
## nock, one tick's pull to full, then the time is the aim's; the hold drains
## from the aimed step; a loose at the snap's step holds the next draw 2 ticks.
func _test_snap_draw() -> void:
	print("
== the draw is one snap: nothing in the nock, full at 4 ticks in a 20 degree cone, 4 degrees by 10, no drain till aimed, 2 ticks after a snap loose, none after an aimed one (decision 928) ==")
	var e := _build(["##############", "#P.....m.....#", "##############"])
	var host: GridEntity = e["P"][0]
	var mark: GridEntity = e["m"][0]  # 6 cells off.
	_give(host, "bow")
	World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	World.set_arts(host, {})
	mark.max_hp = 100
	mark.hp = 100
	var shots := []
	var on_loose := func(_by: GridEntity, _angle: float, step: int) -> void: shots.append(step)
	World.loosed.connect(on_loose)
	var arrows := World.slot_count(host, Player.LEFT_HAND)
	_check(arrows > 0 and World.try_stance(host, "draw"), "a bow drawn, %d arrows" % arrows)
	# A loose let go at any tick of the nock is held and flies the tick the draw counts (hold_from 0):
	# full, at the snap's 20-degree cone, the arrow spent then and not before.
	var flew := []
	for early: int in [0, 1, 2, 3]:
		if early > 0:
			host.bow_ready_tick = World.tick
			_check(World.try_stance(host, "draw"), "drawn again for a loose at %d" % early)
		var began := World.tick
		for i in early:
			World.step()
		var held := World.try_loose(host, 0.0)
		var kept := host.raised == "draw" and shots.is_empty() and World.slot_count(host, Player.LEFT_HAND) == arrows and is_finite(host.loose_held)
		var at := -1
		for i in 8:
			if not shots.is_empty():
				break
			World.step()
			if not shots.is_empty():
				at = World.tick - began
		flew.append([early, held and kept, at, shots.duplicate(), host.raised])
		shots.clear()
		arrows = maxi(1, World.slot_count(host, Player.LEFT_HAND))
		if World.slot_count(host, Player.LEFT_HAND) <= 0:
			World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
			arrows = World.slot_count(host, Player.LEFT_HAND)
	_check(flew.all(func(f: Array) -> bool: return f[1] and f[2] == 4 and f[3] == [0] and f[4] == ""),
			"let go at 0, 1, 2 or 3 ticks, in the nock: held, the draw kept, and the arrow flies at 4 ticks at full draw (step 0) (928: hold_from 0) (%s)" % [flew])
	# The held loose's cycle is the snap's: the next draw 2 ticks after the shot (loose_recover); a draw
	# asked in the wait (Shift kept down: the client draws again at once) is kept and begins then.
	_check(not World.try_stance(host, "draw") and host.raised == "" and host.draw_queued,
			"the held shot's own tick: no draw yet, the ask kept")
	World.step()
	var one_on: String = host.raised
	World.step()
	_check(one_on == "" and host.raised == "draw" and World.tick - host.raised_tick == 0 and not host.draw_queued,
			"two ticks on: the kept ask sets the next arrow, a 0.6 s cycle as a loose at 4 (one tick on: \"%s\")" % one_on)
	# Tap after tap: a held loose flies at the snap's step (0), so it pays the snap's wait. Each tap drawn the
	# first tick the bow allows flies 6 ticks after the last, a 0.6 s cycle and no faster.
	World.try_stance(host, "")
	host.bow_ready_tick = World.tick
	mark.hp = 100
	var flown_at: Array[int] = []
	var on_tap := func(_by: GridEntity, _angle: float, step: int) -> void: flown_at.append(World.tick * 10 + step)
	World.loosed.connect(on_tap)
	for i in 20:
		if World.slot_count(host, Player.LEFT_HAND) <= 0:
			World.put_item(host, host, Player.LEFT_HAND, World.items.mint("arrows", "built"))
		if host.raised != "draw":
			World.try_stance(host, "draw")
		if host.raised == "draw" and is_nan(host.loose_held):
			World.try_loose(host, 0.0)
		World.step()
	World.loosed.disconnect(on_tap)
	for i in 8:  # The last tap's held loose is the shot's (a let-down no longer calls it off): flown before the next rows.
		if is_nan(host.loose_held):
			break
		World.step()
	var gaps := []
	for k in range(1, flown_at.size()):
		gaps.append((flown_at[k] - flown_at[k - 1]) / 10)
	_check(flown_at.size() == 3 and gaps == [6, 6] and flown_at.all(func(f: int) -> bool: return f % 10 == 0),
			"tap after tap: three shots in 2 s, each at the snap's step, 6 ticks apart (a 0.6 s cycle, no faster) (%s)" % [gaps])
	shots.clear()
	World.try_stance(host, "")
	host.bow_ready_tick = World.tick
	_check(World.try_stance(host, "draw"), "drawn again after the taps")
	# Shift kept down on the Shift path (ui-design's 928f counts: 1 of 32 loosed): the client lets go, draws
	# again at once with Shift still read down, and lets that draw down a frame later as Shift comes up. A loose
	# let go is the shot's: the second draw and its let-down only ask for, then call off, the draw after it.
	World.try_stance(host, "")
	var kept_down := []
	for early: int in [1, 2, 3]:
		host.bow_ready_tick = World.tick
		World.try_stance(host, "draw")
		var began := World.tick
		for i in early:
			World.step()
		World.try_loose(host, 0.0)
		World.try_stance(host, "draw")  # Shift still read down: drawn again at once.
		var asked := host.draw_queued
		World.try_stance(host, "")  # Shift up a frame later.
		var at := -1
		for i in 8:
			World.step()
			if not shots.is_empty():
				at = World.tick - began
				break
		kept_down.append([early, asked, at, shots.duplicate(), host.draw_queued])
		shots.clear()
		mark.hp = 100
	_check(kept_down.all(func(k: Array) -> bool: return k[1] and k[2] == 4 and k[3] == [0] and not k[4]),
			"let go at 1, 2 or 3 ticks, drawn again and let down at once (Shift up a frame late): the arrow still flies at 4, the draw after it called off (%s)" % [kept_down])
	# Shift kept down through the shot: the next draw begins as the wait ends, the client's stance and the server's one again.
	host.bow_ready_tick = World.tick
	World.try_stance(host, "draw")
	World.step()
	World.try_loose(host, 0.0)
	World.try_stance(host, "draw")
	var drawn_at := -1
	var flew_at := -1
	for i in 10:
		World.step()
		if flew_at < 0 and not shots.is_empty():
			flew_at = i + 2
		if flew_at > 0 and host.raised == "draw":
			drawn_at = i + 2
			break
	_check(flew_at == 4 and drawn_at == 6 and shots == [0], "Shift kept down: let go at 1, flown at 4, the next draw begun at 6 (flew %d, drawn %d)" % [flew_at, drawn_at])
	shots.clear()
	# A draw asked for after the shot does not begin with no arrow left in the hand, nor once struck reeling.
	var asked_after := []
	for how: String in ["no arrows", "knocked down"]:
		World.try_stance(host, "")
		host.bow_ready_tick = World.tick
		World.try_stance(host, "draw")
		World.step()
		World.try_loose(host, 0.0)
		World.try_stance(host, "draw")  # Shift kept down.
		for i in 6:
			World.step()
			if not shots.is_empty():
				break
		var asked := host.draw_queued
		var bundle := 0
		if how == "no arrows":
			bundle = World.take_item(host, host, Player.LEFT_HAND)  # The shot's was the last: none left in the hand.
		else:
			World.knock_down(host, mark, 1)
		for i in 4:
			World.step()
		asked_after.append([how, shots.duplicate(), asked, host.raised, host.draw_queued])
		if bundle != 0:
			World.put_item(host, host, Player.LEFT_HAND, bundle)
		shots.clear()
		mark.hp = 100
		for i in 4:
			World.step()
	_check(asked_after.all(func(k: Array) -> bool: return k[1] == [0] and k[2] and k[3] == "" and not k[4]),
			"the draw asked after a shot: none begun with no arrow left, none once knocked down (%s)" % [asked_after])
	# A let-down before any loose still lets the draw down, arrow kept.
	arrows = World.slot_count(host, Player.LEFT_HAND)
	World.try_stance(host, "")
	for i in 6:
		World.step()
	_check(shots.is_empty() and host.raised == "" and is_nan(host.loose_held) and not host.draw_queued and World.slot_count(host, Player.LEFT_HAND) == arrows,
			"drawn, then let down with nothing let go: nothing loosed, the arrow kept (%d of %d)" % [World.slot_count(host, Player.LEFT_HAND), arrows])
	_check(World.try_stance(host, "draw"), "a let-down draw holds nothing back: drawn again at once")
	World.set_arts(host, {})  # The held shots above practised the bow (766): back to an untried archer.
	mark.hp = 100  # And they struck the mark.
	host.raised_tick = World.tick - 4
	var blow := host.attack_damage * float(Items.verb_of("bow")["damage"])
	_check(World.draw_step(host) == 0 and World.draw_of(host) == 1.0 and World.range_of(host) == 9 and World.full_range_of(host) == 9
			and is_equal_approx(World.shot_strength(host, 0, 9), 1.6) and is_equal_approx(rad_to_deg(World.spread_of(host)), 20.0),
			"at 4 ticks, the pull's: full draw, full strength out to 9 cells, in a 20 degree cone (%.1f)" % rad_to_deg(World.spread_of(host)))
	World.shoot(host, 0.0, World.draw_step(host))
	_check(mark.hp == 100 - roundi(blow * 1.6), "the snap's arrow on the line strikes for full draw's %d (%d)" % [roundi(blow * 1.6), 100 - mark.hp])
	host.raised_tick = World.tick - 10
	_check(World.draw_step(host) == 1 and is_equal_approx(snappedf(rad_to_deg(World.spread_of(host)), 0.1), 4.0) and World.range_of(host) == 9,
			"at 10 ticks, aimed: the cone 4 degrees, the reach still 9 (%.1f, step %d, reach %d)" % [rad_to_deg(World.spread_of(host)), World.draw_step(host), World.range_of(host)])
	host.stamina = 50
	host.raised_tick = World.tick - 4
	for i in 4:
		World.step()
	_check(host.raised == "draw" and host.stamina >= 50, "full from 4 ticks to 8, no drain before the aimed step: the breath comes back (%d from 50)" % host.stamina)
	host.raised_tick = World.tick - 12
	var before := host.stamina
	World.step()
	_check(host.stamina < before, "aimed, the hold drains (%d from %d)" % [host.stamina, before])
	host.raised_tick = World.tick - 10
	_check(World.try_loose(host, 0.0) and shots.size() == 1 and host.raised == "", "loosed aimed (%s)" % [shots])
	World.step()
	_check(World.try_stance(host, "draw") and host.raised == "draw",
			"an aimed loose (step 1) pays no loose_recover: the next arrow set the tick after, as before 928 (the coordinator's bow1 rows: the aimer 0.1 s a shot slower)")
	World.loosed.disconnect(on_loose)
	host.raised = ""


## Armour, combat's side (decision 622): the worn kind's deflect_shot after
## a shield, deflect_pierce on a backstab's or a reach verb's blow after
## the guard (at least 1 through), and breath at 1 - its kg / 100.
func _test_armour() -> void:
	print("
== armour turns arrows and thrusts, and plate breathes slower (decision 622, combat's side) ==")
	var e := _build(["######", "#mP..#", "######"])
	var dummy: GridEntity = e["m"][0]
	var host: GridEntity = e["P"][0]
	var through := {}
	for worn in ["", "leather_armour", "mail_armour", "plate_armour", "robes"]:
		_wear(host, worn)
		through[worn if not worn.is_empty() else "none"] = [World.armour_turns(host, 10, "deflect_shot"),
				World.armour_turns(host, 10, "deflect_pierce"), World.armour_turns(host, 1, "deflect_shot")]
	_check(through == {"none": [10, 10, 1], "leather_armour": [10, 10, 1], "mail_armour": [7, 8, 1],
			"plate_armour": [5, 7, 1], "robes": [10, 10, 1]},
			"of a 10-point shot and thrust: mail lets 7 and 8 through, plate 5 and 7, the rest all; a 1-point shot still 1 (%s)" % [through])
	dummy.slots = Items.tidy([], Items.CARRIED)  # Hands to hold it.
	World.set_slots(dummy, Items.tidy(["", "", "", "", "spear", ""], Items.CARRIED))
	dummy.attack_damage = 10
	host.max_hp = 500
	host.hp = 500
	_wear(host, "")
	var bare := _blow_damage(dummy, host)
	_wear(host, "plate_armour")
	var plated := _blow_damage(dummy, host)
	World.set_slots(dummy, Items.tidy(["", "", "", "", "sword", ""], Items.CARRIED))
	_wear(host, "")
	var cut := _blow_damage(dummy, host)
	_wear(host, "plate_armour")
	var cut_plated := _blow_damage(dummy, host)
	_check(plated == bare - roundi(bare * 0.3) and plated < bare and cut_plated == cut,
			"a spear's thrust in plate: %d of %d; a sword's cut is not a thrust: %d of %d" % [plated, bare, cut_plated, cut])
	var gained := {}
	for worn in ["", "mail_armour", "plate_armour"]:
		_wear(host, worn)
		host.stamina = 0
		host.winded = false
		host._world_note_exertion(World.tick - 100)
		var start := World.tick
		for i in 30:
			World.tick += 1
			World._regen_stamina()
		gained[worn if not worn.is_empty() else "none"] = host.stamina
		World.tick = start
	# The breath reads the whole load (676, in place of 622's armour kg / 100):
	# mail's 10 of 80 is under the free 0.15; plate's 20 is 0.1 past, 1 / 1.05.
	_check(gained == {"none": 60, "mail_armour": 60, "plate_armour": 58},
			"30 ticks' breath from empty: 60 bare, mail (10 kg, under the free share) 60, plate (20 kg) 58 (%s)" % [gained])
	_wear(host, "")


## [param id] worn in [param entity]'s armour slot ("" takes it off).
func _wear(entity: GridEntity, id: String) -> void:
	if not entity.slots[Items.ARMOUR].is_empty():
		World.items.end(World.take_item(entity, entity, Items.ARMOUR), "gone")
	if not id.is_empty():
		World.put_item(entity, entity, Items.ARMOUR, World.items.mint(id, "built"))

## A boss's moves are tended by its own zone's step alone (603 amended;
## physics' finding, Jeff's "the draugr doesn't walk"): another awake zone,
## its tick far ahead, neither lands his spin nor strikes his wind-up nor
## hands him his axe; back in his own zone they go on as ever.
func _test_other_zone_waits() -> void:
	print("
== another zone's step leaves a boss's spin, wind-up and axe to his own ==")
	var e := _build(["#########", "#...P...#", "#..PmP..#", "#.......#", "#########"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	var front: GridEntity = e["P"][1]
	var hp := front.hp
	_check(World.try_spin(boss), "he winds up his spin")
	var elsewhere := World.add_zone("combat_elsewhere")
	elsewhere.tick = World.tick + 1000
	var home := World.enter(elsewhere)
	World._tend_boss_moves()
	World.enter(home)
	World.zones.erase("combat_elsewhere")  # (Else step() steps only the zones it holds.)
	_check(World.boss_busy(boss) and World.telegraphs().size() == 1 and front.hp == hp,
			"the other zone's step, 1000 ticks on: his spin still winding, nothing struck")
	for i in 16:
		World.step()
	_check(not World.boss_busy(boss) and front.hp < hp, "his own zone's steps: it lands as ever (%d -> %d)" % [hp, front.hp])
	var e2 := _build(["#######", "#.Pm..#", "#######"])
	boss = e2["m"][0]
	_boss(boss)
	boss.blows = Monster.kinds()["draugr"]["blows"]
	World.set_slots(boss, Items.tidy(["", "", "", "", "battle_axe", ""], Items.CARRIED))
	var player: GridEntity = e2["P"][0]
	hp = player.hp
	_check(World.try_wind_up(boss, player) and not boss.wind_up.is_empty(), "he winds up a blow")
	elsewhere = World.add_zone("combat_elsewhere")
	elsewhere.tick = World.tick + 1000
	home = World.enter(elsewhere)
	World._tend_wind_ups()
	World.enter(home)
	_check(not boss.wind_up.is_empty() and player.hp == hp, "the other zone's step: still winding, nobody struck")
	World.cancel_wind_up(boss)
	World._axes[boss] = {"uid": 0, "cell": boss.tile + Vector2i(1, 0), "disarmed": true}
	home = World.enter(elsewhere)
	World._tend_disarmed()
	World.enter(home)
	_check(not World.boss_busy(boss) and bool(World._axes[boss]["disarmed"]), "disarmed beside his axe, not busy: the other zone's step does not arm him")
	World._axes.erase(boss)
	World.zones.erase("combat_elsewhere")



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
			if symbol in ["#", "."]:
				cells += symbol
			else:
				cells += "."
				spawns.append([symbol, Vector2i(x, y)])
		cell_rows.append(cells)
	World.load_terrain(Terrain.parse(Terrain.expand(cell_rows)))
	var out := {}
	for kind: String in SPECS:
		out[kind] = []
		for spawn in spawns:
			if spawn[0] != kind:
				continue
			var spec: Dictionary = SPECS[kind].duplicate(true)
			spec["name"] = "%s%d" % [NAMES[kind], out[kind].size() + 1]
			spec["tile"] = spawn[1]
			if kind == "m":
				spec["props"] = {"mass": 200.0, "max_hp": 500}
			var entity := EntityFactory.build(spec)
			if entity is Monster:
				entity.sight_range = 0
			_room.add_child(entity)
			World.spawn(entity, spawn[1])
			if kind == "m":
				entity.hp = 500
			out[kind].append(entity)
	return out


func _give(entity: GridEntity, id: String) -> void:
	World.put_item(entity, entity, Player.RIGHT_HAND, World.items.mint(id, "built"))


func _clear(entity: GridEntity) -> void:
	for slot in [Player.RIGHT_HAND, Player.LEFT_HAND]:
		if not entity.slots[slot].is_empty():
			World.items.end(World.take_item(entity, entity, slot), "gone")


## A wound-up blow at a foe beside it (a grid body), from wind-up to landing.
func _wound_blow(attacker: GridEntity, target: GridEntity) -> void:
	attacker.next_attack_tick = 0
	attacker.next_move_tick = 0
	if not World.try_wind_up(attacker, target):
		_check(false, "%s wound up at %s" % [attacker.name, target.name])
		return
	World.tick = int(attacker.wind_up["lands"])
	World._tend_wind_ups()
	World._resolve_hits()


## A blow struck now and resolved.
func _blow(attacker: GridEntity, target: GridEntity) -> void:
	attacker.next_attack_tick = 0
	attacker.next_move_tick = 0
	World.try_attack(attacker, target)
	World._resolve_hits()


## The damage a blow does now, the target's hp put back after.
func _blow_damage(attacker: GridEntity, target: GridEntity) -> int:
	var hp := target.hp
	var stamina := attacker.stamina
	_blow(attacker, target)
	var done := hp - target.hp
	target.hp = hp
	attacker.stamina = stamina
	return done


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


## A boss for the moves (decision 603): the dummy made a 120 kg draugr's
## like, a two-handed weapon (the giant axe till items' battle axe), 100
## stamina it pays from, its blow 3.
func _boss(dummy: GridEntity) -> void:
	dummy.max_stamina = 100
	dummy.stamina = 100
	dummy.pays_swings = true
	dummy.attack_damage = 3
	dummy.strength = 6
	dummy.facing = Vector2i(-1, 0)
	dummy.slots = Items.tidy(["", "", "", "", "", ""], Items.CARRIED)  # Hands to hold it, as a kind's "wields".
	World.set_slots(dummy, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))


## The draugr as a level makes him (603 amended (8)): his monsters.json row's
## body and kind, armed with his kind's battle axe (Level.arm), rested, facing
## west, at [param at]. His strength is what a Monster has (6): the row's
## "strength" is raid power (raids.gd), which no body reads; the spin's tests
## once pinned it to 0 and so missed his real throw. His own class, as his
## row names it (906 reads its world_moves); his mind doesn't act here.
func _real_draugr(at: Vector2i) -> Monster:
	var row: Dictionary = Monster.kinds()["draugr"]
	var spec := {"script": str(Level._spec_for("monster_draugr", Level.MONSTER_TYPES)["script"]), "shape": "capsule", "kind": "draugr", "name": "Draugr",
		"tile": at, "props": (row["body"] as Dictionary).duplicate()}
	Level.arm(spec)
	var boss: Monster = EntityFactory.build(spec)
	_room.add_child(boss)
	World.spawn(boss, at)
	boss.stamina = boss.max_stamina
	boss.facing = Vector2i(-1, 0)
	return boss


## The spin throws whoever it strikes (603 amended (4); physics: an 80 kg
## rested player took 1.47, under knockback_min_force 1.5, and was never
## moved): its blow skips the floor (apply_blow's no_floor) and impulse_scale
## is 1.0, his 140 swing whole, so a rested,
## unarmoured 80 kg player ahead is thrown and one in plate moves less: mass
## still decides how far. One beside swept into the wall: Jeff's B (603
## amended (9)), impulse_scale 0.84 on the real draugr (8): rested and bare,
## 8 for the blow and 9 for the wall, 3 of 20 left, the one ahead still
## thrown three cells; in plate the wall costs less and leaves more, never
## worse than bare. Exhausted, the wall still kills from full (20, was 32):
## Jeff's pick was the rested player's.
func _test_spin_throws() -> void:
	print("\n== the spin throws an 80 kg player, rested and bare; plate moves less; a wall leaves a sliver (603 amended (4), (8), (9)) ==")
	var cells := {}
	var left := {}  # Armour -> the one beside's hp after the wall (0 down or killed).
	var walls := {}  # Armour -> the wall's impact on the one beside.
	for armour: String in ["", "plate_armour", "exhausted"]:
		var e := _build(["##############", "#........P...#", "#.......P.P..#", "#............#", "##############"])  # Room ahead to show the distance.
		var boss := _real_draugr(Vector2i(9, 2))  # 603 amended (8): strength 6, 120 kg, his 7 kg battle axe.
		var front: GridEntity = e["P"][1]
		var side: GridEntity = e["P"][0]
		for body: GridEntity in [front, side]:
			body.base_mass = 80.0
			if armour == "plate_armour":
				World.put_item(body, body, Items.ARMOUR, World.items.mint(armour, "made"))
			World._weigh(body)
			body.stamina = 0 if armour == "exhausted" else body.max_stamina
		var hp := side.hp
		var from := front.tile
		var speeds := {}  # A Dictionary: a lambda's ints are copies.
		var heard := func(_source: GridEntity, target: GridEntity, result: Dictionary) -> void:
			if target == front:
				speeds["speed"] = float(result["speed"])
		var walled := func(body: GridEntity, _mover: GridEntity, _direction: Vector2i, _tiles: int, impact: int, _stopped_by: String) -> void:
			if body == side:
				speeds["wall"] = impact
		World.blow_resolved.connect(heard)
		World.entity_pushed.connect(walled)
		World.try_spin(boss)
		for i in 16:
			if armour == "exhausted":
				for body: GridEntity in [front, side]:
					body.stamina = 0  # Held there through the wind-up: they breathe back otherwise.
			World.step()
		World.blow_resolved.disconnect(heard)
		World.entity_pushed.disconnect(walled)
		cells[armour] = [World.distance(from, front.tile), float(speeds.get("speed", 0.0))]
		left[armour] = side.hp if side.spawned else 0
		walls[armour] = int(speeds.get("wall", -1))
		print("    %s: %.1f kg, %d cell(s) at %.2f; beside, the wall's impact %d" % [armour if armour else "bare", front.mass, cells[armour][0],
				cells[armour][1], int(speeds.get("wall", -1))])
		if armour.is_empty():
			_check(is_equal_approx(front.mass, 80.0) and cells[armour][0] == 3 and World.is_down(front),
					"80 kg, rested, bare: thrown about three cells (%d at %.2f) and knocked down (603 amended (9): 3 at 1.87; 3 at 2.36 before)" % [
					cells[armour][0], cells[armour][1]])
			# Jeff's B (603 amended (9)): 8 for the blow, 9 for the wall, 3 of 20 left.
			_check(walls[armour] == 9 and left[armour] == 3 and hp == 20,
					"the one beside, swept into the wall from full: the wall's impact %d, 8 + that, alive at %d of %d (Jeff's B)" % [
					walls[armour], left[armour], hp])
		elif armour == "exhausted":
			print("    exhausted (stamina 0), 80 kg, bare: thrown %d cells at %.2f; swept into the wall from %d: %s" % [cells[armour][0], cells[armour][1], hp,
					"%d left" % side.hp if side.spawned and side.hp > 0 else "killed"])
	_check(walls["plate_armour"] < walls[""] and left["plate_armour"] >= left[""],
			"in plate, rested: the wall costs %d and leaves %d, never worse than bare (%d, %d left)" % [walls["plate_armour"], left["plate_armour"], walls[""], left[""]])
	_check(walls["exhausted"] > walls[""] and left["exhausted"] == 0,
			"exhausted, bare: the wall costs %d and still kills from full (603 amended (9): Jeff's pick was the rested player's)" % walls["exhausted"])
	_check(cells["plate_armour"][1] < cells[""][1] and cells["plate_armour"][0] >= 1 and cells["plate_armour"][0] <= cells[""][0],
			"in plate, heavier: slower and no farther, yet thrown (%.3f, %d cells; bare %.3f, %d)" % [cells["plate_armour"][1], cells["plate_armour"][0], cells[""][1], cells[""][0]])


## The axe's arc (343 amended; playtest: a player's giant axe knocked down
## their own companion beside them): a player's sweep spares a friend in a
## side cell as its arrow would (World.spares, 456) and still takes a
## monster there; a monster's sweep takes everyone.
func _test_arc_spares_friends() -> void:
	print("\n== the axe's arc spares a friend beside you, as an arrow does (343 amended) ==")
	var e := _build(["#######", "#...P.#", "#..Pm.#", "#...m.#", "#######"])
	var friend: Player = e["P"][0]  # (4,1), beside the one struck.
	var host: Player = e["P"][1]  # (3,2).
	var aimed: GridEntity = e["m"][0]  # (4,2), ahead.
	var other: GridEntity = e["m"][1]  # (4,3), beside on the other side.
	_give(host, "giant_axe")
	host.free_pos = Vector2(3.0, 2.0)
	host.next_attack_tick = 0
	host.next_move_tick = 0
	_check(World.try_wind_up(host, aimed), "the giant axe wound up at the one ahead")
	World.tick = int(host.wind_up["lands"])
	World._tend_wind_ups()
	World._resolve_hits()
	_check(World.is_down(aimed) and World.is_down(other) and not World.is_down(friend),
			"the one struck and the monster beside it knocked down, the player beside it spared (%s, %s, %s)" % [World.is_down(aimed), World.is_down(other), World.is_down(friend)])
	var e2 := _build(["#######", "#.P...#", "#.Pm..#", "#.P...#", "#######"])
	var boss: GridEntity = e2["m"][0]  # (3,2), facing west.
	_boss(boss)
	boss.next_attack_tick = 0
	boss.next_move_tick = 0
	_check(World.try_wind_up(boss, e2["P"][1]), "a monster's giant axe wound up at the player ahead")
	World.tick = int(boss.wind_up["lands"])
	World._tend_wind_ups()
	World._resolve_hits()
	_check(World.is_down(e2["P"][0]) and World.is_down(e2["P"][1]) and World.is_down(e2["P"][2]), "a monster's sweep: all three players knocked down")


## The two axes' sweeps (908, the coordinator's ruling on combat's axe
## proposal): the giant axe's arc 2 falls on five cells, the one struck,
## both diagonals and the two straight at her sides, for 6 a blow (2 x
## 3.0); the battle axe's arc 1 on three, for 5, at the giant axe's pace.
## Never the cell behind.
func _test_axe_arcs() -> void:
	print("\n== the axes' sweeps: the giant axe five cells side to side for 6, the battle axe three for 5 (908) ==")
	for row: Array in [["giant_axe", 5, 6], ["battle_axe", 3, 5]]:
		var e := _build(["#######", "#..mm.#", "#.mPm.#", "#..mm.#", "#######"])
		var host: Player = e["P"][0]  # (3,2), swinging east.
		var at := {}
		for dummy: GridEntity in e["m"]:
			at[dummy.tile] = dummy
		var aimed: GridEntity = at[Vector2i(4, 2)]
		var arc: Array[Vector2i] = [Vector2i(4, 2), Vector2i(4, 1), Vector2i(4, 3), Vector2i(3, 1), Vector2i(3, 3)]
		_give(host, row[0])
		host.free_pos = Vector2(3.0, 2.0)
		host.next_attack_tick = 0
		host.next_move_tick = 0
		_check(World.windup_ticks(host) == 6 and World.try_wind_up(host, aimed), "a %s wound up 6 ticks at the one ahead" % row[0])
		World.tick = int(host.wind_up["lands"])
		World._tend_wind_ups()
		World._resolve_hits()
		var downed: Array[Vector2i] = []
		var lost: Array[int] = []
		for cell: Vector2i in at:
			if World.is_down(at[cell]):
				downed.append(cell)
				lost.append(500 - (at[cell] as GridEntity).hp)
		var want: Array[Vector2i] = arc.slice(0, row[1])
		_check(downed.size() == row[1] and want.all(func(cell: Vector2i) -> bool: return cell in downed) and lost.all(func(n: int) -> bool: return n == row[2]),
				"a %s: %d knocked down for %d each, not the one behind (%s, lost %s)" % [row[0], row[1], row[2], downed, lost])


## Flanking (780, combat's side): a blow from behind on a body winding a
## flank-marked move staggers it, the move lost; not from the front, not an
## unmarked move, not a shove, and not again inside flank_guard.
func _test_flank() -> void:
	print("\n== flanking: struck from behind mid-tell, a flank move is lost (780, combat's side) ==")
	var e := _build(["#########", "#.......#", "#..PmP..#", "#.......#", "#########"])
	var back: Player = e["P"][0]  # (3,2), behind: the foe faces east.
	var front: Player = e["P"][1]  # (5,2), ahead.
	var foe: GridEntity = e["m"][0]
	foe.facing = Vector2i(1, 0)
	back.free_pos = Vector2(3.0, 2.0)
	front.free_pos = Vector2(5.0, 2.0)
	_check(World.flank_stagger == 4 and World.flank_guard == 50, "combat.json: flank_stagger 4, flank_guard 50")
	var heard := {}
	var on_flank := func(target: GridEntity, source: GridEntity, id: int) -> void:
		heard["n"] = int(heard.get("n", 0)) + 1
		heard["last"] = [target, source, id]
	World.flanked.connect(on_flank)
	var shape := {"kind": "cone", "origin": [foe.tile.x, foe.tile.y], "facing": [1, 0], "length": 2.0, "half_angle": 60.0}
	var plain := World.telegraph(foe, "swipe", shape, 10)
	_check(World.flankable(foe) == 0, "flankable: not on an unmarked move")
	_blow(back, foe)
	_check(not World.is_stunned(foe) and heard.is_empty(), "an unmarked move: a blow from behind staggers nothing")
	World.end_telegraph(plain, false)
	var marked := World.telegraph(foe, "swipe", shape, 10, true)
	_check(World.flankable(foe) == marked, "flankable: the marked move's id mid-tell (780 amended (5))")
	_blow(front, foe)
	_check(not World.is_stunned(foe) and heard.is_empty(), "a marked move struck from the front: nothing")
	back.next_attack_tick = 0
	back.next_move_tick = 0
	World.try_shove(back, foe)
	World._resolve_hits()
	_check(not World.is_stunned(foe) and heard.is_empty(), "nor a shove from behind")
	_blow(back, foe)
	_check(World.is_stunned(foe) and foe.stunned_until_tick == World.tick + 4 and int(heard.get("n", 0)) == 1 and heard["last"] == [foe, back, marked],
			"struck from behind mid-tell: staggered 4 ticks, flanked told (%s)" % [heard])
	World.end_telegraph(marked, false)
	foe.stunned_until_tick = 0
	World.tick += 10
	var again := World.telegraph(foe, "slam", shape, 10, true)
	_check(World.flankable(foe) == 0, "flankable: not inside flank_guard")
	_blow(back, foe)
	_check(not World.is_stunned(foe) and int(heard["n"]) == 1, "inside flank_guard: a second flank does nothing")
	World.end_telegraph(again, false)
	World.tick += 41
	var late := World.telegraph(foe, "slam", shape, 10, true)
	_blow(back, foe)
	_check(World.is_stunned(foe) and int(heard["n"]) == 2, "past flank_guard: flanked again")
	World.end_telegraph(late, false)
	foe.stunned_until_tick = 0
	World.tick += 60
	var landed := World.telegraph(foe, "slam", shape, 2, true)
	World.tick += 3
	_blow(back, foe)
	_check(not World.is_stunned(foe) and int(heard["n"]) == 2, "its tell over (landed): nothing")
	World.end_telegraph(landed, false)
	World.flanked.disconnect(on_flank)


## Steadied (843): a boss or apex out of a stagger can't be staggered again
## till a told move of his resolves or steady_ticks pass with none under
## way; harm as ever, a knockdown the push alone; a flank still staggers
## (its guard keeps it to one), his own crash still stuns; ordinary foes
## never steady. Each change told to the views as a quiet cry.
func _test_steadied() -> void:
	print("\n== steadied: a boss out of a stagger isn't staggered again till his told move (843) ==")
	var e := _build(["#########", "#.......#", "#..PmP..#", "#.......#", "#########"])
	var back: Player = e["P"][0]  # (3,2), behind: the foe faces east.
	var front: Player = e["P"][1]
	var foe: Monster = e["m"][0]
	foe.facing = Vector2i(1, 0)
	back.free_pos = Vector2(3.0, 2.0)
	front.free_pos = Vector2(5.0, 2.0)
	var cries: Array[StringName] = []
	var on_cry := func(kind: StringName) -> void:
		cries.append(kind)
	foe.cried.connect(on_cry)
	var shape := {"kind": "cone", "origin": [foe.tile.x, foe.tile.y], "facing": [1, 0], "length": 2.0, "half_angle": 60.0}
	_check(World.steady_ticks == 30, "combat.json: steady_ticks 30")

	World._stun_for(foe, 5)
	World.tick += 5
	World._tend_steady()
	_check(not World.steadies(foe) and not World.is_steadied(foe) and cries.is_empty(), "an ordinary foe out of a stagger: no steady")
	World._stun_for(foe, 5)
	_check(World.is_stunned(foe), "and staggered again at once")
	foe.stunned_until_tick = 0
	World._steady_after.clear()

	foe.boss = true
	World._stun_for(foe, 5)
	World._tend_steady()
	_check(World.steadies(foe) and not World.is_steadied(foe), "a boss mid-stagger: not steadied yet")
	World.tick += 5
	World._tend_steady()
	_check(World.is_steadied(foe) and cries == [&"steady"], "out of it: steadied, cried \"steady\" (%s)" % [cries])
	var t0 := World.tick
	World._stun_for(foe, 10)
	_check(not World.is_stunned(foe), "steadied: a stagger does nothing")
	var hp := foe.hp
	_give(back, "giant_axe")
	back.next_attack_tick = 0
	back.next_move_tick = 0
	_check(World.try_wind_up(back, foe), "a giant axe wound up at him")
	World.tick = int(back.wind_up["lands"])
	World._tend_wind_ups()
	World._resolve_hits()
	_check(foe.hp < hp and not World.is_stunned(foe) and not World.is_down(foe), "its blow: harm (%d), no stagger, no knockdown" % (hp - foe.hp))
	_clear(back)
	_blow(foe, front)
	_check(World.is_steadied(foe), "his own plain blow (a bite) doesn't end it")
	World.tick = t0 + 29
	World._tend_steady()
	_check(World.is_steadied(foe), "29 ticks on: still steadied")
	World.tick = t0 + 30
	World._tend_steady()
	_check(not World.is_steadied(foe) and cries == [&"steady", &"steady_over"], "30 with no told move: over, cried \"steady_over\" (%s)" % [cries])
	World._stun_for(foe, 5)
	_check(World.is_stunned(foe), "then staggered as ever")

	World.tick += 5
	World._tend_steady()
	World.tick += 10
	var told := World.telegraph(foe, "swipe", shape, 40)
	World.tick += 25
	World._tend_steady()
	_check(World.is_steadied(foe), "a told move begun inside the 30: steadied till it resolves (35 ticks on)")
	World.end_telegraph(told, true)
	_check(not World.is_steadied(foe) and cries.back() == &"steady_over", "it lands: over")

	World._stun_for(foe, 5)
	World.tick += 5
	World._tend_steady()
	told = World.telegraph(foe, "swipe", shape, 10)
	World.tick += 3
	World.end_telegraph(told, false)
	_check(not World.is_steadied(foe), "a told move given up ends it too, before the 30")

	World._stun_for(foe, 5)
	World.tick += 5
	World._tend_steady()
	World._stun_for(foe, 8, &"crash")
	_check(World.is_stunned(foe) and World.is_steadied(foe), "his own crash stuns him steadied")
	World.tick += 8
	World._tend_steady()
	_check(World.is_steadied(foe) and cries.count(&"steady") == cries.count(&"steady_over") + 1, "out of it, steadied afresh, no second cry (%s)" % [cries])

	var marked := World.telegraph(foe, "swipe", shape, 10, true)
	_blow(back, foe)
	_check(World.is_stunned(foe) and foe.stunned_until_tick == World.tick + World.flank_stagger, "steadied, flanked mid-tell: staggered as ever")
	World.end_telegraph(marked, false)
	_check(not World.is_steadied(foe), "the move it broke ends the steady")
	World.tick += World.flank_stagger
	World._tend_steady()
	_check(World.is_steadied(foe), "out of the flank's stagger: steadied afresh")
	marked = World.telegraph(foe, "slam", shape, 10, true)
	_blow(back, foe)
	_check(not World.is_stunned(foe), "a second flank inside the guard: nothing")
	World.end_telegraph(marked, false)

	World._stun_for(foe, 5)
	World.tick += 5
	World._tend_steady()
	World._axes[foe] = {"cell": Vector2i(6, 1), "uid": 0}
	foe.next_move_tick = 0
	_check(World.try_axe_charge(foe) and not World.is_steadied(foe), "his charge to his axe ends it as it begins (the draugr's, dungeon's)")
	World.end_telegraph(int(World._boss_moves[foe]["telegraph"]), false)
	World._boss_moves.erase(foe)
	World._axes.erase(foe)
	_check(cries.count(&"steady") == cries.count(&"steady_over"), "every \"steady\" told its \"steady_over\" (%d)" % cries.count(&"steady"))
	foe.cried.disconnect(on_cry)

	var ears := _build(["#######", "#.....#", "#.mm..#", "#.....#", "#######"])
	var loud: Monster = ears["m"][0]
	var listener: Monster = ears["m"][1]
	listener.senses.heard.clear()
	loud.boss = true
	World._stun_for(loud, 2)
	World.tick += 2
	World._tend_steady()
	_check(World.is_steadied(loud) and listener.senses.heard.is_empty(), "the cry is quiet: a foe beside him hears nothing")


## Two giant axes on the great bear (843): free 0 before (stagger after
## stagger, his told moves broken); now at most one stagger between his
## told moves, a flank aside, and he gets them in.
func _test_steadied_axes() -> void:
	print("\n== steadied: two giant axes on the great bear, one stagger between his moves (843) ==")
	World.reset()
	World.load_combat_rules(FileAccess.get_file_as_string(World.COMBAT_RULES))
	if _room != null:
		_room.free()
	_room = Node2D.new()
	add_child(_room)
	var rows: Array[String] = ["################", "#..............#", "#..............#", "#..............#",
			"#..............#", "#..............#", "#..............#", "#..............#", "################"]
	World.load_terrain(Terrain.parse(Terrain.expand(rows)))
	var players: Array[GridEntity] = []
	for at: Vector2i in [Vector2i(4, 3), Vector2i(4, 5)]:
		var player := EntityFactory.build({"script": "res://sim/player.gd", "shape": "capsule", "name": "P%d" % at.y, "tile": at})
		_room.add_child(player)
		World.spawn(player, at)
		player.max_hp = 99999
		player.hp = 99999
		_give(player, "giant_axe")
		players.append(player)
	var row: Dictionary = Monster.kinds()["great_bear"]
	var bear := EntityFactory.build({"script": "res://sim/great_bear.gd", "shape": "capsule", "kind": "great_bear", "name": "Bear",
			"tile": Vector2i(8, 4), "props": (row["body"] as Dictionary).duplicate()})
	_room.add_child(bear)
	World.spawn(bear, Vector2i(8, 4))
	bear.max_hp = 99999
	bear.hp = 99999
	bear.sight_range = 14
	var counts := {"told": 0, "staggers": 0, "flanks": 0, "most": 0, "steadied": 0}
	var on_told := func(id: int, _data: Dictionary) -> void:
		if World._telegraphs.has(id) and World._telegraphs[id]["source"] == bear:
			counts["most"] = maxi(int(counts["most"]), int(counts["staggers"]) - int(counts["flanks"]))
			counts["told"] = int(counts["told"]) + 1
			counts["staggers"] = 0
			counts["flanks"] = 0
	var on_flank := func(target: GridEntity, _source: GridEntity, _id: int) -> void:
		if target == bear:
			counts["flanks"] = int(counts["flanks"]) + 1
	World.telegraph_started.connect(on_told)
	World.flanked.connect(on_flank)
	var struck_back := 0
	var hp := {}
	for player in players:
		hp[player] = player.hp
	for t in 600:
		for player in players:
			if player.action_order == GridEntity.Order.NONE and player.wind_up.is_empty():
				World.command_attack(player, bear)
		var was := World.is_stunned(bear)
		World.step()
		if World.is_stunned(bear) and not was:
			counts["staggers"] = int(counts["staggers"]) + 1
		if World.is_steadied(bear):
			counts["steadied"] = int(counts["steadied"]) + 1
		for player in players:
			if player.hp < int(hp[player]):
				struck_back += 1
			hp[player] = player.hp
	counts["most"] = maxi(int(counts["most"]), int(counts["staggers"]) - int(counts["flanks"]))
	World.telegraph_started.disconnect(on_told)
	World.flanked.disconnect(on_flank)
	print("  measured: 60 s, told moves %d, his blows landed %d, steadied %d ticks, most staggers between told moves %d" % [
			counts["told"], struck_back, counts["steadied"], counts["most"]])
	_check(int(counts["most"]) <= 1, "at most one stagger between his told moves, a flank aside (%d)" % counts["most"])
	_check(int(counts["told"]) >= 6 and struck_back >= 6, "he gets his told moves in (%d) and strikes back (%d)" % [counts["told"], struck_back])


## A chief with no told moves under a giant axe (843): his steady ends on
## the 30-tick timer, not a told move. Live for 60 s: each stagger after the
## first starts no sooner than steady_ticks after the one before ended
## (unless a told move of his resolved between), and his plain blows land.
func _test_steadied_chief() -> void:
	print("\n== steadied: a giant axe on the orc chief, his steady on the timer (843) ==")
	World.reset()
	World.load_combat_rules(FileAccess.get_file_as_string(World.COMBAT_RULES))
	if _room != null:
		_room.free()
	_room = Node2D.new()
	add_child(_room)
	var rows: Array[String] = ["################", "#..............#", "#..............#", "#..............#",
			"#..............#", "#..............#", "#..............#", "#..............#", "################"]
	World.load_terrain(Terrain.parse(Terrain.expand(rows)))
	var player := EntityFactory.build({"script": "res://sim/player.gd", "shape": "capsule", "name": "Axe", "tile": Vector2i(4, 4)})
	_room.add_child(player)
	World.spawn(player, Vector2i(4, 4))
	player.max_hp = 99999
	player.hp = 99999
	_give(player, "giant_axe")
	var row: Dictionary = Monster.kinds()["brute"]
	var chief := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "kind": "brute", "named": "grull",
			"name": "Chief", "tile": Vector2i(8, 4), "props": (row["body"] as Dictionary).duplicate()})
	_room.add_child(chief)
	World.spawn(chief, Vector2i(8, 4))
	var wields: Dictionary = row.get("wields", {})
	if not wields.is_empty():
		World.set_slots(chief, Items.tidy(["", "", "", "", str(wields.values()[0]), ""], Items.CARRIED))
	chief.max_hp = 99999
	chief.hp = 99999
	chief.sight_range = 14
	_check(World.steadies(chief) and (chief as Monster).boss, "the orc chief is a boss: he steadies")
	var told := {"ended": -1, "n": 0}
	var on_ended := func(id: int, _landed: bool) -> void:
		told["ended"] = World.tick  # Any told move's end; his own are the only ones here.
		told["n"] = int(told["n"]) + 1
	World.telegraph_ended.connect(on_ended)
	var staggers := 0
	var too_soon: Array[String] = []
	var last_end := -1
	var hp := player.hp
	var struck_back := 0
	for t in 600:
		if player.action_order == GridEntity.Order.NONE and player.wind_up.is_empty():
			World.command_attack(player, chief)
		var was := World.is_stunned(chief)
		World.step()
		var now := World.is_stunned(chief)
		if now and not was:
			staggers += 1
			if last_end >= 0 and World.tick - last_end < World.steady_ticks and int(told["ended"]) < last_end:
				too_soon.append("%d after %d" % [World.tick - last_end, last_end])
		elif was and not now:
			last_end = World.tick
		if player.hp < hp:
			struck_back += 1
		hp = player.hp
	World.telegraph_ended.disconnect(on_ended)
	print("  measured: 60 s, staggers %d, his blows landed %d, told moves ended %d" % [staggers, struck_back, told["n"]])
	_check(staggers >= 2 and too_soon.is_empty(), "staggered again only 30 ticks after the last ended, with no told move between (%d staggers; too soon: %s)" % [staggers, too_soon])
	_check(struck_back >= 6, "his plain blows land between (%d)" % struck_back)


## A downed body's window runs out once (544 amended; playtest's A/B run): a
## fire's damage in the tick it ends, before _tend_downed bleeds it, never
## lays it downed again for a fresh window.
func _test_downed_fire() -> void:
	print("
== downed: one window, never re-armed by a fire (544 amended) ==")
	var e := _build(["#####", "#.P.#", "#####"])
	var p: Player = e["P"][0]
	var was := World.downed
	var laid := {"n": 0}
	World.downed = func(_target: GridEntity, _source: GridEntity, _cause: StringName) -> int:
		laid["n"] += 1
		return 100
	World.damage(p, p.hp, null, &"fire")
	_check(World.is_downed(p) and p.hp == 1 and int(laid["n"]) == 1, "burnt to 0: downed, 1 hp (%d laid)" % int(laid["n"]))
	var until := p.downed_until
	World.tick += 50
	World.damage(p, 3, null, &"fire")
	_check(p.hp == 1 and p.downed_until == until, "mid-window: the fire takes nothing, the window as it was")
	World.tick = until
	_check(not World.is_downed(p), "the window over, not yet tended")
	World.damage(p, 3, null, &"fire")
	_check(p.downed_until == until and int(laid["n"]) == 1, "the fire in the tick it ends: not downed again (%d laid, until %d)" % [int(laid["n"]), p.downed_until])
	World._tend_downed()
	_check(not is_instance_valid(p) or not p.spawned or p.hp == 0, "then its time runs out: it bleeds (hp %d)" % (p.hp if is_instance_valid(p) else -1))
	World.downed = was

## The flank guard grows with the party in the fight (780 amended (9)): the
## great bear's row "party" {flank_guard_per_player 25, most 3} over
## GreatBear.party_size (enemy-ai's 780 amended (8)); a body without one keeps
## flank_guard.
func _test_flank_party() -> void:
	print("
== flanking: the guard grows with the party in the fight (780 amended (9)) ==")
	var e := _build(["#########", "#....P..#", "#..PB..m#", "#....P..#", "#########"])
	var back: Player = null
	for each: Player in e["P"]:
		if each.tile == Vector2i(3, 2):
			back = each
	var bear: GridEntity = e["B"][0]
	var dummy: GridEntity = e["m"][0]
	bear.hp = bear.max_hp
	_check(World.flank_guard_for(dummy) == World.flank_guard, "a body with no party: flank_guard (%d)" % World.flank_guard_for(dummy))
	var party: Dictionary = bear.get("party")
	_check(int(party.get("flank_guard_per_player", 0)) == 25 and int(party.get("most", 0)) == 3, "the bear's row: party {flank_guard_per_player 25, most 3} (%s)" % [party])
	var want := {1: 50, 2: 75, 3: 100, 5: 100}
	for n: int in want:
		bear.set("party_size", n)
		_check(World.flank_guard_for(bear) == int(want[n]), "party of %d: guard %d ticks (%d)" % [n, want[n], World.flank_guard_for(bear)])
	bear.set("party_size", 1)
	for each: Player in e["P"]:
		bear.call("_join", each)  # Three players in its fight, as by striking it (780 amended (8)).
	_check(int(bear.get("party_size")) == 3, "three players joined: party of 3 (%d)" % int(bear.get("party_size")))
	bear.facing = Vector2i(1, 0)
	back.free_pos = Vector2(3.0, 2.0)
	var shape := {"kind": "cone", "origin": [bear.tile.x, bear.tile.y], "facing": [1, 0], "length": 2.0, "half_angle": 60.0}
	var marked := World.telegraph(bear, "swipe", shape, 10, true)
	_blow(back, bear)
	_check(World.is_stunned(bear), "a party of 3: flanked from behind mid-tell")
	World.end_telegraph(marked, false)
	bear.stunned_until_tick = 0
	World.tick += 60
	var inside := World.telegraph(bear, "slam", shape, 10, true)
	_check(World.flankable(bear) == 0, "60 ticks on, inside a party of 3's 100: not flankable (companions read the same)")
	World.end_telegraph(inside, false)
	World.tick += 41
	var past := World.telegraph(bear, "slam", shape, 10, true)
	_check(World.flankable(bear) == past, "past 100 ticks: flankable again")
	World.end_telegraph(past, false)
	bear.set("party_size", 1)


## A fight won (804, combat's side): the last foe on a player falls or
## routs, none other touched in FIGHT_FORGET_TICKS; each who fought it told
## once; an escape (the foe forgotten, never beaten) tells nothing.
## A fighter freed mid-fight (gone from the zone with no despawn of this
## world's) is let go quietly: World._tend_fights' typed loops threw on it
## every tick and stopped the zone's tick (v0.1.206). One despawned leaves
## the ledger at once.
func _test_fight_freed() -> void:
	var e := _build(["#######", "#.Pm..#", "#######"])
	var p: Player = e["P"][0]
	var m: GridEntity = e["m"][0]
	var gone := EntityFactory.build(SPECS["P"].duplicate(true).merged({"name": "Gone1"})) as Player
	_room.add_child(gone)
	World._mark_fight(gone, m)
	World._fight_beaten[gone] = [{"name": "The wolf", "fled": false, "hard": false, "at": Vector2i(3, 1), "id": 1}]
	World._fight_last_won[gone] = World.tick
	_blow(p, m)
	gone.free()
	var ticks := [0]
	var on_tick := func(_a: Variant = null, _b: Variant = null) -> void: ticks[0] += 1
	World.ticked.connect(on_tick)
	for i in 3:
		World.step()
	World.ticked.disconnect(on_tick)
	_check(int(ticks[0]) >= 3, "the zone ticks on with a freed fighter in the ledger (%d of 3)" % int(ticks[0]))
	_check(World._fight_foes.size() == 1 and World._fight_foes.has(p) and World._fight_beaten.is_empty() and World._fight_last_won.is_empty(),
		"the freed one dropped, the other's fight kept (%s, %s, %s)" % [World._fight_foes.size(), World._fight_beaten.size(), World._fight_last_won.size()])
	World._foe_beaten(m as Monster, false)
	_check(World._fight_beaten.size() == 1, "a foe beaten after: told to the one still here")
	World.despawn(p)
	_check(World._fight_foes.is_empty() and World._fight_beaten.is_empty() and World._fight_own.is_empty(), "one despawned leaves the ledger at once")
	for i in 2:
		World.step()


## The merge window waited out and the fights tended (804 amended (5)).
func _settle() -> void:
	World._tend_fights()
	World.tick += World.FIGHT_MERGE_TICKS
	World._tend_fights()


## 804 amended (5): a fight won paced, read through [param won] (fight_won's).
func _test_fight_paced(won: Array) -> void:
	# A pack that comes on one by one, within the window: one fight.
	won.clear()
	var e := _build(["#######", "#.mPm.#", "#######"])
	var p: Player = e["P"][0]
	var m1: GridEntity = e["m"][0]
	var m2: GridEntity = e["m"][1]
	_blow(p, m1)
	m1.hp = 1
	_blow(p, m1)
	World.tick += 25  # Half the window.
	World._tend_fights()
	_blow(p, m2)
	m2.hp = 1
	_blow(p, m2)
	_settle()
	_check(won.size() == 1 and (won[0][2] as Array).size() == 2, "a second foe within the window: one fight, both beaten (%s)" % [won])
	# A companion's fight alone: no deed for its keeper.
	won.clear()
	e = _build(["#######", "#.P.m.#", "#######"])
	p = e["P"][0]
	var m: GridEntity = e["m"][0]
	var pet: Companion = load("res://sim/companion.gd").new()
	pet.keeper = p
	World._mark_fight(pet, m)
	World._foe_beaten(m as Monster, false)
	_settle()
	_check(won.is_empty(), "the companion's fight alone: no deed (%s)" % [won])
	# Its fight with the player in it: the player's.
	e = _build(["#######", "#.Pm..#", "#######"])
	p = e["P"][0]
	m = e["m"][0]
	pet.keeper = p
	World._mark_fight(pet, m)
	_blow(p, m)
	World._foe_beaten(m as Monster, false)
	_settle()
	_check(won.size() == 1 and won[0][0] == p, "the player in it with its companion: a deed (%s)" % [won])
	pet.free()
	# A second win within the minute: held, then told with both counted.
	won.clear()
	e = _build(["#########", "#.Pm...m#", "#########"])
	p = e["P"][0]
	m1 = e["m"][0]
	m2 = e["m"][1]
	m1.hp = 1
	_blow(p, m1)
	_settle()
	_check(won.size() == 1, "the first fight: told")
	World._mark_fight(p, m2)
	World._foe_beaten(m2 as Monster, false)
	_settle()
	_check(won.size() == 1, "a second within the minute: held, not told yet")
	World.tick += World.FIGHT_WON_GAP_TICKS
	World._tend_fights()
	_check(won.size() == 2 and (won[1][2] as Array).size() == 1, "the minute past: told (%s)" % [won])
	# A hard foe never waits on the minute.
	won.clear()
	e = _build(["#########", "#.Pm..B.#", "#########"])
	p = e["P"][0]
	m = e["m"][0]
	var bear: GridEntity = e["B"][0]
	m.hp = 1
	_blow(p, m)
	_settle()
	World._mark_fight(p, bear)
	World._foe_beaten(bear as Monster, false)
	_settle()
	_check(won.size() == 2 and bool(won[1][2][0]["hard"]), "the great bear within the minute: told at once (%s)" % [won])
	# Routed, then felled before the win is told: brought down (804 amended (9)).
	won.clear()
	e = _build(["#######", "#.PB..#", "#######"])
	p = e["P"][0]
	bear = e["B"][0]
	_blow(p, bear)
	(bear as Monster).alert = Monster.Alert.FLEEING
	World._tend_fights()
	World._foe_beaten(bear as Monster, false)
	_settle()
	var reward := World.fight_reward(won[0][2] if won.size() == 1 else [], Vector2i.ZERO)
	_check(won.size() == 1 and (won[0][2] as Array).size() == 1 and not bool(won[0][2][0]["fled"])
			and str(reward.get("banner", "")) == "The great bear, brought down", "run off, then felled in the window: one foe, brought down (%s)" % [reward])
	# Routed and got away: driven off still.
	won.clear()
	e = _build(["#######", "#.PB..#", "#######"])
	p = e["P"][0]
	bear = e["B"][0]
	_blow(p, bear)
	(bear as Monster).alert = Monster.Alert.FLEEING
	_settle()
	_check(won.size() == 1 and bool(won[0][2][0]["fled"]), "run off and away: driven off (%s)" % [won])
	# Run off, then struck twice more as it runs: one foe beaten (804 amended (11)).
	won.clear()
	e = _build(["#######", "#.Pm..#", "#######"])
	p = e["P"][0]
	m = e["m"][0]
	_blow(p, m)
	(m as Monster).alert = Monster.Alert.FLEEING
	World._tend_fights()
	for i in 2:
		World._mark_fight(p, m)  # A blow on it as it runs.
		World.tick += 1
		World._tend_fights()
	_settle()
	reward = World.fight_reward(won[0][2] if won.size() == 1 else [], Vector2i.ZERO)
	_check(won.size() == 1 and (won[0][2] as Array).size() == 1 and str(reward.get("words", "")) == "a fight won",
			"run off and struck again: one foe, a fight won, not against many (%s)" % [won])


func _test_fight_won() -> void:
	print("
== a fight won: the last foe falls or routs (804, combat's side) ==")
	var won: Array = []
	var on_won := func(player: Player, at: Vector2i, beaten: Array) -> void:
		won.append([player, at, beaten])
	World.fight_won.connect(on_won)
	# A lone foe killed.
	var e := _build(["#######", "#.Pm..#", "#######"])
	var p: Player = e["P"][0]
	var m: GridEntity = e["m"][0]
	_blow(p, m)
	_check(won.is_empty(), "struck, still standing: no win yet")
	m.hp = 1
	_blow(p, m)
	_check(won.is_empty(), "the foe killed: held while another may come (804 amended (5))")
	_settle()
	_check(won.size() == 1 and won[0][0] == p and won[0][1] == Vector2i(3, 1) and (won[0][2] as Array).size() == 1
			and not bool(won[0][2][0]["fled"]) and not bool(won[0][2][0]["hard"]), "the foe killed: one win, where it fell, not hard (%s)" % [won])
	# Two players on one foe: both told.
	won.clear()
	e = _build(["#######", "#.PmP.#", "#######"])
	var a: Player = e["P"][0]
	var b: Player = e["P"][1]
	m = e["m"][0]
	_blow(a, m)
	_blow(b, m)
	m.hp = 1
	_blow(a, m)
	_settle()
	var told := won.map(func(w: Array) -> Player: return w[0])
	_check(won.size() == 2 and a in told and b in told, "two on one foe: both told (%d)" % won.size())
	# Two foes: one down while the other is still on you, no win; then both.
	won.clear()
	e = _build(["#######", "#.mPm.#", "#######"])
	p = e["P"][0]
	var m1: GridEntity = e["m"][0]
	var m2: GridEntity = e["m"][1]
	_blow(p, m2)
	m1.hp = 1
	_blow(p, m1)
	World._tend_fights()
	_check(won.is_empty(), "one of two down, the other struck just now: the fight goes on")
	m2.hp = 1
	_blow(p, m2)
	_settle()
	_check(won.size() == 1 and (won[0][2] as Array).size() == 2, "the second down: one win, both beaten (%s)" % [won])
	# A rout counts; an escape doesn't.
	won.clear()
	e = _build(["#######", "#.Pm..#", "#######"])
	p = e["P"][0]
	m = e["m"][0]
	_blow(p, m)
	(m as Monster).alert = Monster.Alert.FLEEING
	World._tend_fights()
	_settle()
	_check(won.size() == 1 and bool(won[0][2][0]["fled"]), "the foe broke and ran: a win, fled (%s)" % [won])
	won.clear()
	e = _build(["#######", "#.Pm..#", "#######"])
	p = e["P"][0]
	m = e["m"][0]
	_blow(p, m)
	World.tick += World.FIGHT_FORGET_TICKS + 1
	World._tend_fights()
	_check(won.is_empty(), "walked away from, %d ticks untouched: no win" % (World.FIGHT_FORGET_TICKS + 1))
	# A hard foe: the great bear, by its row's label.
	won.clear()
	e = _build(["#######", "#.PB..#", "#######"])
	p = e["P"][0]
	var bear: GridEntity = e["B"][0]
	_blow(p, bear)
	bear.hp = 1
	_blow(p, bear)
	_settle()
	_check(won.size() == 1 and bool(won[0][2][0]["hard"]) and str(won[0][2][0]["name"]) == "The great bear",
			"the great bear brought down: hard, named by its row (%s)" % [won])
	var plain := World.fight_reward([{"name": "The wolf", "fled": false, "hard": false}], Vector2i(4, 5))
	_check(plain == {"track": "deed", "amount": 1, "at": Vector2i(4, 5), "of": "a fight won", "words": "a fight won"}, "the reward: a fight won (%s)" % [plain])
	var plain3 := {"name": "The wolf", "fled": false, "hard": false}
	var many := World.fight_reward([plain3, plain3, plain3], Vector2i(4, 5))
	_check(str(many["of"]) == "against many" and not many.has("big"), "three beaten: against many (%s)" % [many])
	var hard := World.fight_reward([plain3, won[0][2][0]], Vector2i(4, 5))
	_check(bool(hard["big"]) and str(hard["banner"]) == "The great bear, brought down" and str(hard["of"]) == "", "a hard foe: the banner, the float bare (%s)" % [hard])
	var fled := World.fight_reward([{"name": "Grull", "fled": true, "hard": true}], Vector2i(4, 5))
	_check(str(fled["banner"]) == "Grull, driven off", "a hard foe fled: driven off (%s)" % [fled])
	_test_fight_paced(won)  # After the reward's checks, which read the bear from won.
	_test_fight_freed()
	World.fight_won.disconnect(on_won)


## A tell strikes the cells it draws, judged by the centre and in the
## player's favour (decision 810): a body seen out of the red is spared, its
## held cell notwithstanding, and so is one whose step out the server holds
## unwalked; where the commands end counts, not where they pass.
func _test_tell_truth() -> void:
	print("
== a tell strikes what it shows, lag in the player's favour (decision 810) ==")
	var cases: Array = [
		# [player's cell, its centre, commands [way, ticks], struck?, label]
		[4, Vector2(4.0, 2.0), [], true, "standing in the red: struck"],
		[6, Vector2(6.0, 2.0), [], false, "one cell outside the red: never struck"],
		[5, Vector2(5.55, 2.0), [], false, "centre just out, its held cell still in: spared"],
		[5, Vector2(5.0, 2.0), [[Vector2.RIGHT, 3.0]], false, "in, a step out already sent: spared"],
		[5, Vector2(5.0, 2.0), [[Vector2.RIGHT, 1.5], [Vector2.LEFT, 1.5]], true, "a step out sent, then one back in: struck"],
		[4, Vector2(4.0, 2.0), [[Vector2.RIGHT, 3.0], [Vector2.RIGHT, 3.0]], true, "two steps' worth sent: only FREE_BANK_TICKS counted, still in: struck"],
	]
	for each: Array in cases:
		var row := "#........#"
		row = row.substr(0, int(each[0])) + "P" + row.substr(int(each[0]) + 1)
		var e := _build(["##########", "#........#", "#..B" + row.substr(4), "#........#", "##########"])
		var host: Player = e["P"][0]
		var bear: GridEntity = e["B"][0]
		var cells := World.telegraph_cells(Telegraph.cone(bear.tile, Vector2(1, 0), 2.0, 60.0))
		if each[0] == 6:
			_check(Vector2i(6, 2) not in cells and Vector2i(5, 2) in cells, "the swipe's red: (5, 2) in, (6, 2) out")
		host.free_pos = each[1]
		World.free_drop(host)
		for command: Array in each[2]:
			World.free_input(host, command[0], World.TICK_DT * float(command[1]))
		var struck: Array = bear.call("_bodies", cells)
		_check((host in struck) == bool(each[3]), "%s (cell %s, centre %s, ends %s)" % [each[4], host.tile, host.free_pos, World.free_projected(host)])
		World.free_drop(host)
	# A robber's told lunge (790 amended (6), tell 8): aimed at her drawn body (struck_cell), it strikes
	# whoever's drawn body is on the cells it drew, at the tick it said, not by her held tile.
	var lunges: Array = [
		# [her tile, her centre at the tell, her centre when it lands, struck?, label]
		[Vector2i(6, 7), Vector2(6.0, 7.0), Vector2(6.0, 7.0), true, "a lunge: standing on its line, struck"],
		[Vector2i(6, 7), Vector2(6.0, 7.0), Vector2(6.0, 7.6), false, "a lunge: her tile on the line, her drawn body stepped clear, spared"],
		[Vector2i(6, 7), Vector2(6.0, 7.0), Vector2(6.0, 7.4), true, "a lunge: her drawn body still half on it, struck"],
		[Vector2i(6, 8), Vector2(6.0, 7.4), Vector2(6.0, 7.4), true, "a lunge: her tile off the line, her drawn body on it, struck"],
		[Vector2i(6, 8), Vector2(6.0, 7.6), Vector2(6.0, 7.3), false, "a lunge: drawn where she stood at the tell; onto a cell it never drew, spared"],
	]
	for each: Array in lunges:
		_lunge_truth(each[0], each[1], each[2], each[3], each[4])


## Decision 906: World.throws_into_walls, from the moves' numbers. True for
## the draugr (built from his real row, 603 amended (8)), the great bear and
## the boar king; false for the robber, the wolf, the hill cat and the old
## wolf, and for the draugr disarmed. Each one's dearest wall printed.
func _test_throws_into_walls() -> void:
	print("\n== throws into walls: a foe whose told moves make a wall at a player's back cost (decision 906) ==")
	_build(["#######", "#.....#", "#######"])
	var draugr := _real_draugr(Vector2i(3, 1))
	var dearest := func(body: GridEntity) -> int:
		var most := 0
		for impulse in World.told_impulses(body):
			most = maxi(most, World.wall_cost(impulse))
		return most
	_check(World.throws_into_walls(draugr) and dearest.call(draugr) == 10,
			"the draugr, his axe in hand: throws into walls, his dearest wall 10 (told on a rested 80 kg body met at once; 17 before 603 amended (9)) (%d)" % dearest.call(draugr))
	var pinned := {"great_bear": 9, "boar_king": 9}  # 603 amended (9) moved the draugr's spin alone: these stay.
	for kind: String in ["great_bear", "boar_king", "hill_cat", "old_wolf", "robber", "wolf"]:
		var spec := Level._spec_for("monster_" + kind, Level.MONSTER_TYPES)
		var script: Script = load(str(spec.get("script", "res://sim/monster.gd")))
		var body: GridEntity = script.new()
		var want := kind in ["great_bear", "boar_king"]
		_check(World.throws_into_walls(body) == want, "the %s: %s (its dearest wall %d, %s)" % [kind,
				"throws into walls" if want else "never", dearest.call(body), str(spec.get("script", "res://sim/monster.gd")).get_file()])
		if kind in pinned:
			_check(dearest.call(body) == int(pinned[kind]), "the %s's dearest wall still %d, the draugr's knob his spin's alone (%d)" % [kind, pinned[kind], dearest.call(body)])
		body.free()
	var slot := World._axe_slot(draugr)
	World.set_slots(draugr, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	_check(slot >= 0 and not World.throws_into_walls(draugr) and dearest.call(draugr) < World.WALL_COST_AT,
			"disarmed: his spin his fists', no wall worth naming (%d), till he has his axe again" % dearest.call(draugr))


## The two reads animation's drawn step takes from the sim (699 amended (4)):
## wind_up_range, a wound-up blow's reach to the body it aims at (reach_limit,
## plus windup_slack for a player's, not a knockback's nor a monster's), and
## blow_line_clear, a wall between or not.
func _test_wind_up_range() -> void:
	print("\n== wind_up_range and blow_line_clear: the sim's numbers for the drawn step (699 amended (4)) ==")
	var e := _build(["#######", "#P....#", "#..#..#", "#######"])
	var host: Player = e["P"][0]
	var had := host.slots.duplicate()
	World.set_slots(host, Items.tidy(["", "", "", "", "battle_axe", ""], Items.CARRIED))
	_check(is_equal_approx(World.wind_up_range(host), 2.3), "a player's battle axe: span 1.8 and the wind-up's 0.5, 2.3 (%.2f)" % World.wind_up_range(host))
	World.set_slots(host, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))
	_check(is_equal_approx(World.wind_up_range(host), 2.3), "a giant axe: 2.3 (%.2f)" % World.wind_up_range(host))
	World.set_slots(host, Items.tidy(["", "", "", "", "tomb_sledge", ""], Items.CARRIED))
	_check(is_equal_approx(World.wind_up_range(host), 1.8), "the tomb sledge, a knockback: its span alone, 1.8 (%.2f)" % World.wind_up_range(host))
	World.set_slots(host, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	_check(is_equal_approx(World.wind_up_range(host), World.melee_reach + 2.0 * World.FREE_RADIUS + World.windup_slack),
			"fists: melee reach and both radii, and the slack (%.2f)" % World.wind_up_range(host))
	World.set_slots(host, had)
	var draugr := _real_draugr(Vector2i(5, 1))
	_check(is_equal_approx(World.wind_up_range(draugr), World.reach_limit(draugr)), "the draugr, a monster: his reach alone, no slack (%.2f)" % World.wind_up_range(draugr))
	_check(World.blow_line_clear(Vector2(1, 1), Vector2(3, 1)) and World.blow_line_clear(Vector2(1, 1), Vector2(2.4, 2.0)),
			"open floor, straight or slanting: clear")
	_check(not World.blow_line_clear(Vector2(2, 2), Vector2(4, 2)) and not World.blow_line_clear(Vector2(1, 1), Vector2(1, 1)),
			"through the wall at (3,2): not clear; no line at all: not clear")


## One robber's lunge at a player whose drawn centre is moved without her tile (the lag).
func _lunge_truth(her_tile: Vector2i, centre_tell: Vector2, centre_land: Vector2, want: bool, label: String) -> void:
	var rows: Array[String] = []
	for y in 15:
		rows.append("#".repeat(22) if y == 0 or y == 14 else "#" + ".".repeat(20) + "#")
	rows[her_tile.y] = rows[her_tile.y].substr(0, her_tile.x) + "P" + rows[her_tile.y].substr(her_tile.x + 1)
	var e := _build(rows)
	var host: Player = e["P"][0]
	host.max_hp = 999
	host.hp = 999
	var row: Dictionary = Monster.kinds()["robber"]
	var spec := {"script": "res://sim/monster.gd", "shape": "capsule", "kind": "robber", "name": "Robber1", "tile": Vector2i(8, 7), "props": (row["body"] as Dictionary).duplicate()}
	Level.arm(spec)
	var robber: Monster = EntityFactory.build(spec)
	_room.add_child(robber)
	World.spawn(robber, Vector2i(8, 7))
	robber.acts = true
	robber.target = host
	host.free_pos = centre_tell
	var began := robber.begin_lunge(host)
	var drawn: Array[Vector2i] = []
	var lands := -1
	for id: int in World._telegraphs:
		if World._telegraphs[id]["source"] == robber:
			lands = int(World._telegraphs[id]["data"]["lands_tick"])
			for cell: Array in World._telegraphs[id]["data"]["cells"]:
				if Vector2i(int(cell[0]), int(cell[1])) != robber.tile:
					drawn.append(Vector2i(int(cell[0]), int(cell[1])))
	var cells: Array = (robber.get("_ambush") as Dictionary).get("cells", [])
	var hp := host.hp
	var at := -1
	for t in 12:
		host.free_pos = centre_land if t >= 1 else centre_tell
		World.step()
		if host.hp < hp and at < 0:
			at = World.tick
	var same := cells.size() == drawn.size()
	for cell: Vector2i in cells:
		same = same and cell in drawn
	_check(began and same and lands == int(robber.lunge["windup"]) and (host.hp < hp) == want and (at == lands or not want),
		"%s (drew %s, struck on %s; told for tick %d, struck at %d)" % [label, drawn, cells, lands, at])
	World.free_drop(host)


func _test_hurt_line() -> void:
	print("\n== a hurt line for every blow on a player, fire gathered (544 amended (2)) ==")
	var e := _build(["#######", "#.P.m.#", "#...m.#", "#######"])
	var host: Player = e["P"][0]
	var sneak: GridEntity = e["m"][0]
	var other: GridEntity = e["m"][1]
	var before := World.logged
	World.damage(host, 2, sneak, &"attack")
	_check(World.logged == before + 1 and World.last_log.begins_with("hurt: %s loses 2 to %s (attack" % [host.name, sneak.name]) \
			and World.last_log.ends_with("hp %d/%d" % [host.hp, host.max_hp]), "a blow on a player: one hurt line (%s)" % World.last_log)
	before = World.logged
	World.damage(other, 1, sneak, &"attack")
	_check(World.logged == before, "a blow among monsters: no line")
	before = World.logged
	World.damage(host, 1, null, &"fire")
	World.tick += 1
	World.damage(host, 1, null, &"fire")
	_check(World.logged == before, "fire gathered, not told a tick at a time")
	World.tick += World.HURT_FOLD_TICKS
	World.call("_flush_hurts")
	_check(World.logged == before + 1 and World.last_log.begins_with("hurt: %s loses 2 to fire over 0.2 s" % host.name), \
			"a second's fire told as one line (%s)" % World.last_log)
	World.lay_downed(host, 10, sneak, &"attack")
	_check(World.last_log.ends_with("(by %s, attack)" % sneak.name), "the downed line names what laid it there (%s)" % World.last_log)
	World.call("_tend_downed")


func _test_spin() -> void:
	print("\n== the spin: 1.5 s standing, the whole disc struck, then spent (decision 603; 603 amended (7): no gap behind) ==")
	var e := _build(["#########", "#...P...#", "#..P.P..#", "#.......#", "#########"])
	var boss := _real_draugr(Vector2i(4, 2))  # 603 amended (8): his real row.
	var front: GridEntity = e["P"][1]  # (3,2), the way he faces.
	var behind: GridEntity = e["P"][2]  # (5,2), straight behind.
	var side: GridEntity = e["P"][0]  # (4,1), beside.
	var hp := [front.hp, behind.hp, side.hp]
	_check(World.spin_targets(boss).size() == 3 and front in World.spin_targets(boss) and behind in World.spin_targets(boss),
			"the disc holds the one ahead, the one beside and the one behind")
	var shown: Array = World.telegraph_cells(World._spin_shape(boss))
	_check(boss.tile in shown and Vector2i(6, 2) in shown and Vector2i(2, 2) in shown,
			"drawn whole: his own cell in it, two behind as two ahead (%d cells)" % shown.size())
	_check(World.try_spin(boss) and World.boss_busy(boss) and World.telegraphs().size() == 1, "he winds up: busy, a telegraph shown")
	_check(not World.try_spin(boss), "not twice at once")
	for i in 14:
		World.step()
	_check(front.hp == hp[0], "nothing yet at 14 ticks")
	World.step()
	World.step()
	_check(front.hp < hp[0] and side.hp < hp[1 + 1] and behind.hp < hp[1],
			"at 15: ahead, beside and behind struck (%d, %d, %d)" % [front.hp, side.hp, behind.hp])
	_check(boss.spawned and boss.hp == boss.max_hp, "and never himself")
	_check(World.is_down(front) and front.tile != Vector2i(3, 2), "the one ahead knocked down and thrown (%s)" % front.tile)
	_check(side.hp > 0 and side.hp < hp[1 + 1], "the one beside, swept into the wall from full: hurt, alive (%d of %d; Jeff's B, 603 amended (9))" % [side.hp, hp[1 + 1]])
	_check(boss.stamina <= 10 and World.is_winded(boss), "spent: %d stamina, winded" % boss.stamina)
	_check(not World.try_spin(boss), "winded: no spin")
	_check(World.telegraphs().is_empty(), "its telegraph over")


func _test_spin_broken() -> void:
	print("\n== a shield bash in the wind-up breaks the spin; a sword blow does not ==")
	var e := _build(["#########", "#..PmP..#", "#########"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	var swordsman: GridEntity = e["P"][1]  # (5,1), behind him.
	var bearer: GridEntity = e["P"][0]  # (3,1), ahead.
	_give(swordsman, "sword")
	World.put_item(bearer, bearer, Player.LEFT_HAND, World.items.mint("shield", "built"))
	_check(World.try_spin(boss), "he winds up")
	_blow(swordsman, boss)
	World.step()
	_check(World.boss_busy(boss) and World.telegraphs().size() == 1, "a sword blow: still winding up")
	bearer.next_move_tick = 0
	_check(World.try_bash(bearer, boss), "the bearer bashes him")
	World._resolve_hits()
	var hp := bearer.hp
	for i in 20:
		World.step()
	_check(World.telegraphs().is_empty() and bearer.hp == hp and boss.stamina > 10,
			"the spin given up: nobody struck, not spent (%d)" % boss.stamina)


## 603 amended (3): a boss's move under way dropped (he yields or rests):
## nothing of it lands, its telegraph gone, his axe where it was.
func _test_dropped_moves() -> void:
	print("
== a move dropped as he yields: the spin, the throw and the charge land nothing (603 amended (3)) ==")
	var e := _build(["##############", "#P....m......#", "#.....P......#", "##############"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	var far: GridEntity = e["P"][0]  # (1,1), down his row.
	var near: GridEntity = e["P"][1]  # (6,2), beside him.
	var hp := [far.hp, near.hp]
	boss._world_set_facing(Vector2i(0, 1))
	_check(World.try_spin(boss) and World.telegraphs().size() == 1, "he winds up the spin")
	World.step()
	World.drop_boss_move(boss)
	_check(not World.boss_busy(boss) and World.telegraphs().is_empty(), "dropped: not busy, its telegraph gone")
	for i in 20:
		World.step()
	_check(near.hp == hp[1] and not World.is_down(near), "nobody swept (%d)" % near.hp)
	boss.stamina = 100
	boss.winded = false
	boss.next_move_tick = 0
	_check(World.try_axe_throw(boss, far.tile), "he winds up the throw")
	World.drop_boss_move(boss)
	for i in 20:
		World.step()
	_check(far.hp == hp[0] and World.axe_state(boss)["where"] == "hand" and World.telegraphs().is_empty(),
			"dropped: nobody struck, the axe still in his hands")
	# A charge, roaring and then under way, dropped.
	World._relocate(near, Vector2i(7, 2))  # Out of the row.
	_check(World.try_axe_throw(boss, Vector2i(1, 1)), "thrown down the row")
	for i in 13:
		World.step()
	_check(World.axe_state(boss)["where"] == "ground", "it lies at %s" % World.axe_state(boss)["cell"])
	_check(World.try_axe_charge(boss), "he roars")
	World.drop_boss_move(boss)
	_check(not World.boss_busy(boss) and World.telegraphs().is_empty(), "dropped in the roar: not busy, no telegraph")
	var at := boss.tile
	for i in 10:
		World.step()
	_check(boss.tile == at, "and he does not run (%s)" % boss.tile)
	World._axes[boss]["disarmed"] = false
	_check(World.try_axe_charge(boss), "he roars again")
	var ran := false
	for i in 30:
		World.step()
		if boss.tile != at:
			ran = true
			break
	at = boss.tile
	World.drop_boss_move(boss)
	_check(ran and not World.boss_busy(boss) and not World._rushers.has(boss), "dropped under way: the rush over, not busy")
	for i in 10:
		World.step()
	_check(boss.tile == at and World.axe_state(boss)["where"] == "ground", "he stops where he was, the axe still lying (%s)" % boss.tile)


func _test_throw_and_charge() -> void:
	print("\n== the throw down its line, the axe lying before the one struck; the charge stopped, then made ==")
	var e := _build(["##############", "#P....m......#", "#............#", "##############"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	var target: GridEntity = e["P"][0]  # (1,1), five cells west.
	_check(World.axe_line_hit(boss, target.tile) == target, "the line's first body: the target")
	var hp := target.hp
	_check(World.try_axe_throw(boss, target.tile) and boss.stamina == 60, "he winds up the throw: 40 stamina (%d)" % boss.stamina)
	for i in 13:
		World.step()
	var axe := World.axe_state(boss)
	_check(target.hp < hp and axe["where"] == "ground", "thrown: the target struck (%d -> %d), the axe on the ground at %s" % [hp, target.hp, axe["cell"]])
	_check(Vector2i(axe["cell"]).x >= 1 and World.ground_uids(axe["cell"]).has(int(axe["uid"])),
			"it lies before the one it struck, or at their feet (physics' hurl, 606)")
	# A body in the way: the charge is stopped, he is disarmed.
	var cell: Vector2i = axe["cell"]
	var blocker_at := boss.tile + Vector2i(-1, 0)
	World._relocate(target, blocker_at)
	_check(World.try_axe_charge(boss), "he roars and charges")
	for i in 12:
		World.step()
	_check(World.is_disarmed(boss) and World.axe_state(boss)["where"] == "ground" and not World.boss_busy(boss),
			"stopped by the body in his way: disarmed, the axe still lying")
	_check(not World.try_axe_charge(boss) and not World.try_axe_throw(boss, target.tile), "disarmed: no charge, no throw")
	# Again with the way clear (a fresh throw): he reaches it and takes it up.
	World._axes.erase(boss)
	World._relocate(target, Vector2i(12, 2))
	var uid := World.take_from_ground(cell, World.ground_uids(cell).find(int(axe["uid"])))
	World._hand_set(boss, Player.RIGHT_HAND, uid)
	boss.stamina = 100
	boss.winded = false
	_check(World.try_axe_throw(boss, Vector2i(1, 1)), "thrown again, nobody in the way")
	for i in 13:
		World.step()
	_check(World.axe_state(boss)["where"] == "ground", "it lies at the line's end (%s)" % World.axe_state(boss)["cell"])
	_check(World.try_axe_charge(boss), "he charges")
	var busy := 0
	var told := 0
	for i in 20:
		World.step()
		if World.boss_busy(boss):  # Its told line down till the charge is over (810 amended (2)).
			busy += 1
			told += 1 if not World.telegraphs().is_empty() else 0
	_check(World.axe_state(boss)["where"] == "hand" and not World.is_disarmed(boss), "he reached it: the axe in his hands again")
	_check(busy > int(World.moves["charge"]["roar"]) and told == busy and World.telegraphs().is_empty(),
			"his told line down every tick of the roar and the rush (%d of %d), gone once he has it" % [told, busy])


## His thrown axe bound to him while it lies (603 amended; Jeff: "player
## can't pick up the axe mid fight, its magically bound to him"): nobody
## picks it up; disarmed, he is armed again once he walks back to it; his
## fight over, it comes back to his hands; gone, it is free.
func _test_bound_axe() -> void:
	print("
== his axe bound to him: nobody takes it up; disarmed till he walks back to it; recalled; free once he is gone ==")
	var e := _build(["###########", "#.P...m...#", "#.........#", "###########"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	World.set_slots(boss, Items.tidy(["", "", "", "", "battle_axe", ""], Items.CARRIED))
	var player: GridEntity = e["P"][0]
	_check(World.try_axe_throw(boss, Vector2i(1, 1)), "he throws down the row")
	World._relocate(player, Vector2i(2, 2))  # Out of its line.
	for i in 13:
		World.step()
	var axe := World.axe_state(boss)
	var cell: Vector2i = axe["cell"]
	_check(axe["where"] == "ground" and World.axe_bound(int(axe["uid"])), "it lies at %s, bound to him" % cell)
	World._relocate(player, cell + Vector2i(0, 1))
	_check(not World.try_pick_up(player, cell) and World.ground_uids(cell).has(int(axe["uid"])) and player.slots[Player.RIGHT_HAND].is_empty(),
			"the player beside it cannot pick it up")
	var purse := World.items.mint("ration", "built")  # 601 amended: a coin purse is no thing now.
	World.zone.ground[cell] = PackedInt32Array([purse, int(axe["uid"])])  # A ration under his axe.
	_check(World.try_pick_up(player, cell) and player.slots.has("ration") and World.ground_uids(cell) == PackedInt32Array([int(axe["uid"])]),
			"a ration on the same cell is picked up past it; the axe stays")
	World._relocate(player, boss.tile + Vector2i(-1, 0))
	_check(World.try_axe_charge(boss), "he charges for it")
	for i in 12:
		World.step()
	_check(World.is_disarmed(boss), "the player in his way: disarmed")
	World._relocate(player, Vector2i(9, 2))
	for i in 3:
		World.step()
	_check(World.is_disarmed(boss) and World.axe_state(boss)["where"] == "ground", "away from it, he stays disarmed")
	World._relocate(boss, cell + Vector2i(1, 0))
	World.step()
	_check(not World.is_disarmed(boss) and World.axe_state(boss)["where"] == "hand", "walked back beside it: he takes it up, armed again")
	boss.stamina = 100
	boss.winded = false
	_check(World.try_axe_throw(boss, Vector2i(1, 1)), "thrown once more")
	for i in 13:
		World.step()
	World.recall_axe(boss)
	_check(World.axe_state(boss)["where"] == "hand" and not World.axe_bound(int(axe["uid"])), "his fight over: recalled to his hands")
	boss.stamina = 100
	_check(World.try_axe_throw(boss, Vector2i(1, 1)), "and thrown again")
	for i in 13:
		World.step()
	var last := World.axe_state(boss)
	World._forget_jobs(boss)  # As when he is killed and despawned.
	_check(not World.axe_bound(int(last["uid"])) and World.ground_uids(last["cell"]).has(int(last["uid"])), "he is gone: it lies free, loot")
	World._relocate(player, last["cell"] + Vector2i(0, 1))
	_check(World.try_pick_up(player, last["cell"]) and player.slots.has("battle_axe"), "and a player beside it picks it up")


## A draugr a level places is armed, looted and housed as a Monster is
## (Level._own_class): his class of his own once left him empty-handed, so
## the barrow's draugr had no axe to throw or charge for (v0.1.165).
func _test_level_draugr_armed() -> void:
	print("
== a level's draugr: his kind's battle axe in his hands, his home where he stands ==")
	var rows: Array[String] = ["#####", "#...#", "#####"]
	var markers := {Vector2i(2, 1): "monster_draugr", Vector2i(3, 1): "start"}
	var config := {"name": "draugr_arms_test", "legend": {"monster_draugr": "#5a6b5e"},
		"entities": [{"at": [2, 1], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	var level := Level.parse(Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	var draugr: Dictionary = {}
	for spec: Dictionary in level["entities"]:
		if spec.get("kind", "") == "draugr":
			draugr = spec
	var slots: PackedStringArray = draugr.get("props", {}).get("slots", PackedStringArray())
	_check(draugr.get("script", "") == "res://sim/draugr.gd", "his own class (%s)" % draugr.get("script", ""))
	_check(slots.size() == Items.CARRIED and slots[Items.RIGHT_HAND] == "battle_axe",
			"his kind's wields: the battle axe in his right hand (%s)" % slots)
	_check(draugr.get("home", null) == Vector2i(2, 1) and draugr.get("facing", null) == Vector2i(1, 0) and not draugr.get("idle", {}).is_empty(),
			"his home, facing and idle from the level, as a Monster's (%s, %s)" % [draugr.get("home", null), draugr.get("facing", null)])


## His kind's own blow with his axe (603 amended; the coordinator's (a)):
## the draugr's row makes his plain battle-axe blow a heavy strike, no
## knockdown (the spin floors alone); the axe in a player's hands is the
## catalog's.
func _test_own_blow() -> void:
	print("
== the draugr's own blow: his battle axe a heavy strike in his hands, the catalog's in a player's ==")
	var own: Dictionary = Monster.kinds()["draugr"].get("blows", {}).get("battle_axe", {})
	_check(own.get("kind", "") == "knockback" and not own.has("down_ticks") and is_equal_approx(float(own.get("speed", 0.0)), 2.2)
			and int(own.get("windup", 0)) == 8, "his row's blow, filled in as a catalog verb: %s" % own)
	var e := _build(["#####", "#PmP#", "#####"])
	var boss: GridEntity = e["m"][0]
	_boss(boss)
	boss.blows = Monster.kinds()["draugr"]["blows"]
	World.set_slots(boss, Items.tidy(["", "", "", "", "battle_axe", ""], Items.CARRIED))
	var player: GridEntity = e["P"][0]
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("battle_axe", "built"))
	_check(World.blow_verb(boss) == own and World.windup_ticks(boss) == 8, "his blow is his row's: %s" % World.blow_verb(boss).get("kind"))
	_check(World.blow_verb(player) == Items.verb_of("battle_axe"), "a player's is the axe's own (%s)" % World.blow_verb(player).get("kind"))
	boss.blows = {}
	World.set_slots(boss, Items.tidy(["", "", "", "", "giant_axe", ""], Items.CARRIED))
	_check(World.blow_verb(boss) == Items.verb_of("giant_axe"), "a thing his row names no blow for: its own verb")


## --test-foe's fields (392 amended (7), playtest's flank check of 891):
## kinds and hands joined by "+", a count, and "around" laying the foes
## beside her, east and west first; "held" (392 amended (8)) waiting for the
## foes verb; anything else is no plan.
func _test_test_foe_plan() -> void:
	print("\n== --test-foe's plan: several kinds, both hands, around her (392 amended (7)) ==")
	var plain := Main.test_foe_plan(PackedStringArray(["draugr", "giant_axe"]))
	_check(plain["kinds"] == ["draugr"] and plain["right"] == "giant_axe" and plain["left"] == "" and plain["offsets"] == [Vector2i(3, 0)] and not plain["around"],
			"kind,weapon: one foe 3 east, the weapon in her right hand (%s)" % [plain])
	var spaced := Main.test_foe_plan(PackedStringArray(["bandit", "sword", "2"]))
	_check(spaced["kinds"] == ["bandit", "bandit"] and spaced["offsets"] == [Vector2i(3, 0), Vector2i(11, 0)], "a count: each 8 past the last, as before (%s)" % [spaced["offsets"]])
	var flank := Main.test_foe_plan(PackedStringArray(["robber", "sword+shield", "2", "around"]))
	_check(flank["kinds"] == ["robber", "robber"] and flank["right"] == "sword" and flank["left"] == "shield"
			and flank["offsets"] == [Vector2i(1, 0), Vector2i(-1, 0)] and flank["around"],
			"around: two robbers beside her, east and west, the shield in her left hand (%s)" % [flank])
	var thrower := Main.test_foe_plan(PackedStringArray(["robber+robber+great_bear", "sword+shield", "1", "around"]))
	_check(thrower["kinds"] == ["robber", "robber", "great_bear"] and thrower["offsets"] == [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)],
			"kinds joined: the count at least the kinds named, the bear north (%s)" % [thrower])
	var many := Main.test_foe_plan(PackedStringArray(["wolf", "sword", "9", "around"]))
	_check(many["kinds"].size() == 4, "around: four at most (%d)" % many["kinds"].size())
	_check(Main.test_foe_plan(PackedStringArray(["robber", "sword", "2", "behind"])).is_empty() and Main.test_foe_plan(PackedStringArray(["robber"])).is_empty()
			and Main.test_foe_plan(PackedStringArray([])).is_empty(), "anything else: no plan")
	var held := Main.test_foe_plan(PackedStringArray(["robber+robber", "sword+shield", "2", "around", "held"]))
	var held_first := Main.test_foe_plan(PackedStringArray(["robber", "sword", "1", "held", "around"]))
	var held_alone := Main.test_foe_plan(PackedStringArray(["robber", "sword", "1", "held"]))
	_check(held["held"] and held["around"] and held["offsets"] == [Vector2i(1, 0), Vector2i(-1, 0)] and held_first["held"] and held_first["around"]
			and held_alone["held"] and not held_alone["around"] and not flank["held"] and not plain["held"],
			"held (392 amended (8)): with around in either order, or alone; none without it (%s)" % [held])
	_check(Main.test_foe_plan(PackedStringArray(["robber", "sword", "2", "held", "held"])).is_empty()
			and Main.test_foe_plan(PackedStringArray(["robber", "sword", "2", "around", "around"])).is_empty(), "a flag twice: no plan")
	# 392 amended (13): a still body 4 east, the foe after it 5 east (controls_test _test_free_chase_bent's geometry).
	var bent := Main.test_foe_plan(PackedStringArray(["brute:still+great_bear", "sword", "1", "held"]))
	var bent_after := Main.test_foe_plan(PackedStringArray(["great_bear+brute:still", "sword"]))
	_check(not bent.is_empty() and bent["kinds"] == ["brute", "great_bear"] and bent["tempers"] == ["still", ""] and bent["offsets"] == [Vector2i(4, 0), Vector2i(5, 0)]
			and bent_after["offsets"] == [Vector2i(3, 0), Vector2i(11, 0)] and Main.test_foe_plan(PackedStringArray(["brute:stone", "sword"])).is_empty(),
			"a still one: 4 east, the foe after it 5 east; last, it keeps its place; no other word (%s, %s)" % [bent, bent_after])
	_check(not Main.hp_verb_allowed(true, ["--server"]) and Main.hp_verb_allowed(true, ["--server", "--run-marker=tour-x"])
			and not Main.hp_verb_allowed(false, ["--run-marker=tour-x"]), "the foes verb answers only with --test-foe and a run marker, as hp")
	# 392 amended (10): the pair on free opposite cells, whatever cell her companion holds.
	var at := Vector2i(8, 111)
	var taken := {}
	var is_open := func(cell: Vector2i) -> bool: return not taken.has(cell)
	var all_open := Main.around_pair(at, is_open)
	taken[Vector2i(9, 111)] = true  # Her companion east of her (playtest's flank_around2c, 3c).
	var east_held := Main.around_pair(at, is_open)
	taken[Vector2i(8, 110)] = true  # And something north.
	var two_held := Main.around_pair(at, is_open)
	var two_free: bool = two_held.size() == 2 and is_open.call(two_held[0]) and is_open.call(two_held[1])
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			taken[at + Vector2i(dx, dy)] = true
	var none := Main.around_pair(at, is_open)
	_check(all_open == [Vector2i(7, 111), Vector2i(9, 111)] and east_held == [Vector2i(8, 110), Vector2i(8, 112)]
			and two_held.size() == 2 and two_held[0] - at == at - two_held[1] and (two_held[0] - at).length_squared() == 2
			and two_free and none.is_empty(),
			"around lays a pair on free opposite cells: west and east, else north and south, else a diagonal; none when all are taken (392 amended (10)) (%s, %s, %s, %s)" % [all_open, east_held, two_held, none])
