extends Node
## Level respawn and the server console, against the real room in main.tscn.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.
##
## Everything happens inside one frame, so nodes that died are still waiting
## to be freed; entities are therefore found by spawn slot, never by name.

var _failures := 0
var _main: Node


const Walk := preload("res://tests/walk.gd")


func _ready() -> void:
	World.set_process(false)
	Net.port = preload("res://tests/test_ports.gd").of(17782)  # Not 7777: the editor may be hosting there.
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)

	_check(_main.minimap.texture != null, "a host's minimap is drawn at boot (ui's report: it was left blank)")
	_test_respawn_waits_for_time_and_distance()
	_test_crate_respawns_at_its_spawn_tile()
	_test_respawns_staggered()
	_test_wake_spaced()
	_test_console()
	_test_player_reset()
	_test_old_snapshot_gets_current_looks()
	_test_click_snaps_to_floor()
	_test_renderer_setting()
	_test_player_body()
	_test_look_seeded()
	_test_same_zone_travel_keeps_names()
	_test_kept_body_shelter_ends()
	_test_test_foe_hands_through_travel()
	_test_closed_link()

	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_respawn_waits_for_time_and_distance() -> void:
	print("\n== a dead monster respawns after the delay, once players are clear ==")
	var player := _player()
	var imp := _slot_entity(4)  # Imp2 in LEVEL_ENTITIES
	var spawn_tile: Vector2i = imp.start_tile
	_check(spawn_tile == Vector2i(2, 6), "slot 4 is the imp at (2, 6)")
	_kill_monsters()  # So nothing interferes with the walk; they all become dead slots.
	var died_at := World.tick
	_check(_slot_entity(4) == null and _monsters() == 0, "killed")

	_walk_to(player, spawn_tile)
	_check(player.tile == spawn_tile, "player stands on the spawn tile (at %s)" % player.tile)
	while World.tick < died_at + _main.RESPAWN_DELAY_TICKS + 5:
		World.step()
	_check(_slot_entity(4) == null, "no respawn with a player on the tile, even %d ticks after death" % (World.tick - died_at))
	_check(_monsters() == 0, "nor of any other monster within %d tiles (%d)" % [_main.RESPAWN_MIN_DISTANCE, _monsters()])

	_walk_to(player, Vector2i(8, 6))
	_check(World.distance(player.tile, spawn_tile) == _main.RESPAWN_MIN_DISTANCE and _slot_entity(4) == null,
			"still nothing with the player exactly %d tiles away" % _main.RESPAWN_MIN_DISTANCE)
	# Other slots are 7 or more tiles from here and come back; the imp next
	# door would walk through the tile under test, so kill them again.
	for i in 3:
		World.step()
	_kill_monsters(4)
	_check(_slot_entity(4) == null, "the slot under test is still dead")
	# One of them came back just now: the stagger (decision 382) would hold
	# the imp RESPAWN_STAGGER_TICKS more. This checks the distance alone.
	_main._respawned_at.clear()
	Walk.step(player, Vector2i(1, 0))  # Its free body onto (9, 6): the cell held as it crosses.
	_check(player.tile == Vector2i(9, 6), "player is 7 tiles from the spawn tile (at %s)" % player.tile)
	var back := _slot_entity(4)
	_check(back is Monster and back.start_tile == spawn_tile, "the imp respawned on its spawn tile that same tick")
	_check(back != null and back.hp == back.max_hp and back.stamina == back.max_stamina, "at full stats")
	_kill_monsters()  # They would chase the player through the next test.


func _test_crate_respawns_at_its_spawn_tile() -> void:
	print("\n== a broken crate respawns at its spawn tile; a pushed one stays put ==")
	var player := _player()
	var crate := _slot_entity(5)  # Crate1 at (8, 2)
	var spawn_tile: Vector2i = crate.start_tile
	_walk_to(player, spawn_tile + Vector2i(1, 0))
	_shove(player, crate)
	var pushed_to: Vector2i = crate.tile
	_check(pushed_to != spawn_tile and crate.spawned, "crate was pushed off its spawn tile (to %s)" % pushed_to)
	World.damage(crate, 999)
	_check(not crate.spawned, "and broken there")
	_walk_to(player, Vector2i(12, 12))
	_kill_monsters()
	var died_at := World.tick
	# The monsters fall due with it, one a RESPAWN_STAGGER_TICKS (382).
	while World.tick < died_at + _main.RESPAWN_DELAY_TICKS + 7 * _main.RESPAWN_STAGGER_TICKS and _slot_entity(5) == null:
		World.step()
	var back := _slot_entity(5)
	_check(back is Pushable and back.tile == spawn_tile, "a new crate is on the original spawn tile %s" % spawn_tile)
	_check(World.get_entity_at(pushed_to) == null, "not where the old one broke")
	_kill_monsters()

	var other := _slot_entity(6)  # Crate2 at (8, 3)
	var other_spawn: Vector2i = other.start_tile
	_walk_to(player, other_spawn + Vector2i(1, 0))
	_shove(player, other)
	_check(other.tile != other_spawn and other.spawned, "another crate is pushed but not broken (to %s)" % other.tile)
	for i in _main.RESPAWN_DELAY_TICKS + 1:
		World.step()
	_check(other.spawned and _slot_entity(6) == other and World.get_entity_at(other_spawn) == null,
			"it stays where it was pushed; nothing appears at its spawn tile")


func _test_respawns_staggered() -> void:
	print("
== due respawns come back one at a time, the farthest first; not near a player just come (382) ==")
	Monster.noticing = false  # The ones back stand still: nothing hunts the player meanwhile.
	var player := _player()
	_walk_to(player, Vector2i(12, 12))
	_kill_monsters()
	var slots: Array = _main._dead_since.keys()
	var away := func(slot: int) -> int: return World.distance(player.tile, _main._slot_spec(slot)["tile"])
	var farthest: int = slots.map(away).max()
	for slot: int in slots:
		_main._dead_since[slot] = World.tick - _main.RESPAWN_DELAY_TICKS
	_main._respawned_at.clear()
	World.step()
	var first: Array = slots.filter(func(slot: int) -> bool: return _slot_entity(slot) != null)
	_check(_monsters() == 1 and first.size() == 1 and away.call(first[0]) == farthest,
			"%d due at once: one comes back, %d tiles off, the farthest (%d)" % [slots.size(), away.call(first[0]) if first.size() == 1 else -1, farthest])
	for i in _main.RESPAWN_STAGGER_TICKS - 1:
		World.step()
	_check(_monsters() == 1, "no second within %d ticks" % _main.RESPAWN_STAGGER_TICKS)
	World.step()
	_check(_monsters() == 2, "a second at %d" % _main.RESPAWN_STAGGER_TICKS)

	_kill_monsters()
	for slot: int in slots:
		_main._dead_since[slot] = World.tick - _main.RESPAWN_DELAY_TICKS
	_main._respawned_at.clear()
	_main._arrived_at[_main._players.find_key(player)] = World.tick
	_check(slots.all(func(slot: int) -> bool: return away.call(slot) <= _main.RESPAWN_JOIN_DISTANCE), "every spawn within %d tiles of the player" % _main.RESPAWN_JOIN_DISTANCE)
	for i in _main.RESPAWN_ARRIVAL_TICKS - 1:
		World.step()
	_check(_monsters() == 0, "a player just come: nothing back within %d tiles for %d ticks" % [_main.RESPAWN_JOIN_DISTANCE, _main.RESPAWN_ARRIVAL_TICKS])
	World.step()
	World.step()
	_check(_monsters() == 1, "then the first, as before")
	_kill_monsters()
	Monster.noticing = true


func _test_wake_spaced() -> void:
	print("\n== a zone woken: one of its due dead now, the rest each a full wait apart; none in a just-come player's sight (382 amended (2)) ==")
	Monster.noticing = false
	var player := _player()
	var peer: int = _main._players.find_key(player)
	_walk_to(player, Vector2i(12, 12))
	_kill_monsters()
	var slots: Array = _main._dead_since.keys()
	for slot: int in slots:
		_main._dead_since[slot] = World.tick - 10 * _main.RESPAWN_DELAY_TICKS  # Long overdue, as after a long sleep.
	_main._respawned_at.clear()
	_main._arrived_at[peer] = World.tick - _main.RESPAWN_ARRIVAL_TICKS
	var zone_name: String = World.zone.name if World.zone != null else ""
	_main._woken[zone_name] = true
	World.step()
	_check(_monsters() <= 1, "%d long due on waking: one at most comes back (%d)" % [slots.size(), _monsters()])
	var back := _monsters()
	var due: Array = []
	for slot: int in _main._dead_since:
		due.append(_main._dead_since[slot] + _main._respawn_delay(slot))
	due.sort()
	var spaced := true
	for i in range(1, due.size()):
		spaced = spaced and due[i] - due[i - 1] >= _main.RESPAWN_DELAY_TICKS
	_check(due.size() == slots.size() - back and spaced and (back == 0 or due[0] >= World.tick + _main.RESPAWN_DELAY_TICKS - 1),
			"the rest (%d) each a full %d ticks after the one before (next at +%d)" % [due.size(), _main.RESPAWN_DELAY_TICKS, due[0] - World.tick if not due.is_empty() else -1])
	for i in _main.RESPAWN_DELAY_TICKS - 2:
		World.step()
	_check(_monsters() <= back + 1, "no more than one more within %d ticks (it was one every %d before)" % [_main.RESPAWN_DELAY_TICKS, _main.RESPAWN_STAGGER_TICKS])
	_kill_monsters()

	# The farthest floor tile in the player's sight (the room is small: the
	# player stands in a corner for it; the far one, (1, 1), is a link).
	_walk_to(player, Vector2i(14, 12))
	var far := player.tile
	for cell: Vector2i in World.floor_cells():
		if World.distance(player.tile, cell) > World.distance(player.tile, far) and World.has_line_of_sight(player.tile, cell):
			far = cell
	_check(World.distance(player.tile, far) > _main.RESPAWN_JOIN_DISTANCE, "a floor tile %d off in the player's sight (at %s)" % [World.distance(player.tile, far), far])
	_main._arrived_at[peer] = World.tick
	_check(_main._nearest_player(far, World.tick) == -1, "a player just come holds it back")
	_check(_main._nearest_player(far, World.tick + _main.RESPAWN_ARRIVAL_TICKS) > 0, "not after %d ticks" % _main.RESPAWN_ARRIVAL_TICKS)
	# 979: a kind's "respawn_clear" (Monster.respawn_clear) widens the ring the player must be out of.
	var off := World.distance(player.tile, far)
	_check(_main._nearest_player(far, World.tick + _main.RESPAWN_ARRIVAL_TICKS, off) == -1
			and _main._nearest_player(far, World.tick + _main.RESPAWN_ARRIVAL_TICKS, off - 1) == off,
			"a ring of %d holds it back with the player %d off; a ring of %d lets it" % [off, off, off - 1])
	_main._arrived_at[peer] = World.tick - _main.RESPAWN_ARRIVAL_TICKS
	Monster.noticing = true


func _test_console() -> void:
	print("\n== server console ==")
	_kill_monsters()
	_check(_monsters() == 0, "all monsters dead")
	var reply: String = _main.admin_command("respawn")
	_check(reply == "respawned 5", "'respawn' brings them all back at once (%s)" % reply)
	_check(_monsters() == 5, "five monsters again")
	reply = _main.admin_command("players")
	_check(reply.begins_with("1 connected") and "Player1" in reply and "dev-host" in reply,
			"'players' lists the host (%s)" % reply.replace("\n", " / "))
	reply = _main.admin_command("save")
	_check(reply == "no --state file to save to", "'save' without --state says so (%s)" % reply)
	reply = _main.admin_command("nonsense")
	_check(reply.begins_with("unknown command"), "an unknown command is reported (%s)" % reply)
	# 786: the test-only hp verb is unknown without --test-hp, and the gate
	# needs a --run-marker beside the flag.
	var host := _player()
	var hp_was: int = host.hp
	reply = _main.admin_command("hp %s 3" % host.name)
	_check(reply.begins_with("unknown command") and host.hp == hp_was, "'hp' without --test-hp is an unknown command (%s)" % reply)
	# 451 amended (13): the tour's quick (a speed buff) stands behind the same gate.
	var speed_was: Variant = host.buffs.get("speed", null)
	reply = _main.admin_command("quick %s 0.6 5" % host.name)
	_check(reply.begins_with("unknown command") and host.buffs.get("speed", null) == speed_was,
			"'quick' without --test-hp is an unknown command, no speed given (%s)" % reply)
	# 451 amended (13): and the tour's root (a monster held on its cell).
	var foe: Monster = null
	for entity in _main.zone_entities(host.zone):
		if is_instance_valid(entity) and entity is Monster and entity.spawned and entity.hp > 0:
			foe = entity
			break
	if foe != null:
		foe = _main._monster_called(host, _main.monster_name(foe).to_lower())  # root holds the nearest of a name
	var foe_was := foe.next_move_tick if foe != null else 0.0
	reply = _main.admin_command("root %s %s 5" % [host.name, _main.monster_name(foe) if foe != null else "imp"])
	_check(reply.begins_with("unknown command") and (foe == null or foe.next_move_tick == foe_was),
			"'root' without --test-hp is an unknown command, nothing held (%s)" % reply)
	_check(not Main.hp_verb_allowed(true, ["--map=test_room"]), "--test-hp without a --run-marker is refused")
	_check(not Main.hp_verb_allowed(false, ["--run-marker=7"]), "a --run-marker without --test-hp is refused")
	_check(Main.hp_verb_allowed(true, ["--run-marker=7"]), "--test-hp beside a --run-marker is honoured")
	Net.test_hp = true
	reply = _main.admin_command("hp %s 3" % host.name)
	var marked := Main.hp_verb_allowed(true, Array(OS.get_cmdline_args() + OS.get_cmdline_user_args()))
	_check(not marked or host.hp == 3 and reply.begins_with("hp "), "'hp' with --test-hp and the marker sets it (%s)" % reply)
	reply = _main.admin_command("hp %s 999" % host.name)
	_check(not marked or host.hp == host.max_hp, "'hp' holds it to max_hp at most (%s)" % reply)
	var max_was: int = host.max_hp
	reply = _main.admin_command("hp %s 60 max" % host.name)
	_check(not marked or host.max_hp == 60 and host.hp == 60, "'hp <n> max' sets her most hp, then her hp (786 amended (3)) (%s)" % reply)
	reply = _main.admin_command("hp %s 5 most" % host.name)
	_check(not marked or reply.begins_with("hp <player>") and host.max_hp == 60, "'hp' with any other fourth word: its usage, nothing set (%s)" % reply)
	host.max_hp = max_was
	host.hp = mini(host.hp, max_was)
	reply = _main.admin_command("quick %s 0.6 5" % host.name)
	_check(not marked or reply.begins_with("quick: ") and World.buff(host, "speed") == 0.6, "'quick' with --test-hp and the marker gives the speed buff (%s)" % reply)
	reply = _main.admin_command("quick %s -0.9 5" % host.name)
	_check(not marked or World.buff(host, "speed") == Main.QUICK_LEAST, "'quick' under 0 slows, set in place and held to QUICK_LEAST (%s)" % reply)
	reply = _main.admin_command("quick %s 0 5" % host.name)
	_check(not marked or not host.buffs.has("speed"), "'quick' at 0 takes the speed buff off (%s)" % reply)
	reply = _main.admin_command("root %s nobody here 5" % host.name)
	_check(not marked or reply.begins_with("root: no monster"), "'root' names no monster when none is called so (%s)" % reply)
	if foe != null:
		reply = _main.admin_command("root %s %s 5" % [host.name, _main.monster_name(foe)])
		_check(not marked or reply.begins_with("root: ") and foe.next_move_tick >= World.tick + 5 * World.TICK_RATE - 1,
				"'root' with --test-hp and the marker holds the nearest of that name (%s)" % reply)
		reply = _main.admin_command("root %s %s 0" % [host.name, _main.monster_name(foe)])
		_check(not marked or foe.next_move_tick <= World.tick, "'root' at 0 lets it go (%s)" % reply)
		foe.next_move_tick = foe_was
	else:
		print("  respawn_test: no monster in %s for root's hold row; its gate and no-name rows ran" % host.zone)
	host.buffs.erase("speed")
	if speed_was != null:
		host.buffs["speed"] = speed_was
	Net.test_hp = false
	host.hp = hp_was
	World.damage(_slot_entity(5), 999)
	var player := _player()
	var was_at: Vector2i = player.tile
	reply = _main.admin_command("reset")
	_check(reply.begins_with("test_room rebuilt"), "'reset' rebuilds the room (%s)" % reply)
	var fresh := _slot_entity(5)
	_check(fresh != null and fresh.spawned and fresh.tile == Vector2i(8, 2), "the broken crate is back at its spawn tile")
	_check(_player() != null and _player().tile == was_at, "the host player is back where it was, from its record")


func _test_player_reset() -> void:
	print("\n== a player's reset command rebuilds the room, while players may ==")
	World.damage(_slot_entity(5), 999)
	_check(_slot_entity(5) == null, "a crate is broken")
	# Sent as a client's R would arrive: for a player some other peer owns.
	_player().owner_peer = 77
	World.command(_player(), "reset", {})
	var crate := _slot_entity(5)
	_check(crate != null and crate.tile == Vector2i(8, 2), "a player's 'reset' command brings the room back")
	_check(_player() != null and _monsters() == 5, "with its player and all five monsters")

	Net.player_reset = false
	World.damage(_slot_entity(5), 999)
	_player().owner_peer = 77
	World.command(_player(), "reset", {})
	_check(_slot_entity(5) == null, "with --no-player-reset another peer's command does nothing")
	_player().owner_peer = Net.local_id
	World.command(_player(), "reset", {})
	_check(_slot_entity(5) != null, "but the authority's own player still can")
	Net.player_reset = true


func _test_old_snapshot_gets_current_looks() -> void:
	print("\n== level entities from an old snapshot look as the map says now ==")
	# As builds before the generic entity scene wrote it: a type, no shape, no
	# tint, no slot. The crate was pushed to (5, 5); the boulder to (9, 9).
	Net.state_path = preload("res://tests/test_ports.gd").scratch_path("respawn_test_old_world.json")
	var no_props := {"type": "Dictionary", "args": []}
	var file := FileAccess.open(Net.state_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "tick": 0, "players": [], "respawns": [], "entities": [
		{"type": "pushable", "name": "Crate1", "tile": [5, 5], "hp": 7, "stamina": 0, "facing": [0, 1], "props": no_props},
		{"type": "pushable", "name": "Boulder", "tile": [9, 9], "hp": 0, "stamina": 0, "facing": [0, 1], "props": no_props},
		{"type": "monster", "name": "Stray", "tile": [10, 4], "hp": 12, "stamina": 60, "facing": [0, 1], "props": no_props},
	]}))
	file.close()
	_main._start_level(true)
	# The room's imps outnumber the host and its companion and close in
	# (decision 698): too tough to die of them over the wait below.
	_player().max_hp = 1000000
	_player().hp = _player().max_hp

	var crate := _slot_entity(5)
	_check(crate != null and crate.tile == Vector2i(5, 5) and crate.hp == 7, "the crate is where the snapshot left it, with its hp")
	_check(crate != null and crate.spawn_spec.get("shape") == "cube" and crate.spawn_spec.get("tint") == Color(0.8, 0.6, 0.35),
			"and is the map's tan cube, not a bare white one")
	var boulder := _slot_entity(8)
	_check(boulder != null and boulder.tile == Vector2i(9, 9), "the boulder is where the snapshot left it")
	_check(boulder != null and boulder.spawn_spec.get("shape") == "sphere"
			and boulder.mass == 200.0 and boulder.body_material == GridEntity.BodyMaterial.STONE,
			"and is the map's round stone boulder, not a crate")
	var stray: GridEntity = World.get_entity_at(Vector2i(10, 4))
	_check(stray is Monster and not stray.spawn_spec.has("spawn"), "an entity that is not in the map is kept as saved")
	for i in _main.RESPAWN_DELAY_TICKS + 5:
		World.step()
	var crates := 0
	for entity in World.get_entities():
		if entity is Pushable and entity.spawn_spec.get("spawn") == 5:
			crates += 1
	# Something else may stand there (Pip, in a fight that drew the imps).
	_check(crates == 1 and not World.get_entity_at(Vector2i(8, 2)) is Pushable,
			"the crate holds its slot, so no second one respawns at its spawn tile")
	DirAccess.remove_absolute(Net.state_path)
	Net.state_path = ""


# --- helpers ------------------------------------------------------------------

func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player:
			return entity
	return null


## The live entity holding LEVEL_ENTITIES slot [param slot], or null.
func _slot_entity(slot: int) -> GridEntity:
	for entity in World.get_entities():
		if entity.spawned and entity.spawn_spec.get("spawn", -1) == slot:
			return entity
	return null


func _monsters() -> int:
	var count := 0
	for entity in World.get_entities():
		if entity is Monster and entity.spawned:
			count += 1
	return count


func _test_look_seeded() -> void:
	print("
== a player's look seeded once by the server, never from the id (decision 911) ==")
	const KIM := 6
	const KIM_ID := "6b6b6b6b-0000-4000-8000-0000000000c3"
	Net._bodies[KIM_ID] = &"male"
	_main._admit(KIM, KIM_ID, "Kim")
	var kim: Player = _main._players.get(KIM)
	var record: PlayerRecord = _main._records.get(KIM_ID)
	_check(kim != null and Net.look_seeded(record.look) and str(kim.spawn_spec.get("look", "")) == record.look
			and not str(absi(hash(KIM_ID))) in record.look and Net.look_seed_word(record.look) == "seed=%d" % absi(hash("Player%d" % record.index)),
			"a new player who chose nothing: the seed of the name they walk as (Player<index>) on the record and in the spec, not the id's hash (%s)" % record.look)
	var seeded := record.look
	_main._leave(KIM, kim, KIM_ID)
	# Pin 1: a client that never picked asks with no seed: the record's seed stays.
	Net._looks[KIM_ID] = ""
	_main._admit(KIM, KIM_ID, "Kim")
	kim = _main._players.get(KIM)
	_check(record.look == seeded, "back asking with no seed: the record's seed kept (%s)" % record.look)
	_main._leave(KIM, kim, KIM_ID)
	Net._looks[KIM_ID] = Net.tidy_look("hair=bald")
	_main._admit(KIM, KIM_ID, "Kim")
	kim = _main._players.get(KIM)
	_check(record.look == Net.look_seed_word(seeded) + " hair=bald", "words with no seed: the words, on the record's seed (%s)" % record.look)
	_main._leave(KIM, kim, KIM_ID)
	Net._looks[KIM_ID] = Net.tidy_look("seed=4242 hair=long")
	_main._admit(KIM, KIM_ID, "Kim")
	kim = _main._players.get(KIM)
	_check(record.look == "seed=4242 hair=long", "a chosen look with its own seed still wins, as before (%s)" % record.look)
	_main._leave(KIM, kim, KIM_ID)
	# Pin 2: a known player with no seed (they never picked; a record from before 911) keeps the face
	# they have walked as: Client3D.look_for's from their name, Player<index>, unseeded.
	record.look = ""
	Net._looks.erase(KIM_ID)
	Net._bodies.erase(KIM_ID)
	var walked_entity := Player.new()
	walked_entity.name = "Player%d" % record.index
	walked_entity.spawn_spec = {"look": ""}
	walked_entity.body = record.body
	var walked := Client3D.look_for(walked_entity)
	walked_entity.free()
	_main._admit(KIM, KIM_ID, "Kim")
	kim = _main._players.get(KIM)
	var now := Client3D.look_for(kim)
	_check(record.look == "seed=%d" % absi(hash("Player%d" % record.index)),
			"a known player with no seed: the one their name gave them (%s)" % record.look)
	_check(now.keys == walked.keys and now.parts == walked.parts and now.colours == walked.colours and now.scale == walked.scale
			and now.hair == walked.hair and now.beard == walked.beard,
			"and the face they have walked as: keys, parts, colours, stature, hair and beard the same (%s %s)" % [now.hair, now.beard])
	# Recorded on main before 911 (Player6, male): the face a player who never picked has walked as.
	var main_player6 := PersonLook.make("seed=%d headwear=none apron=no garb=none" % absi(hash("Player6")), &"male")
	var as_was := Client3D.look_for(kim) if record.index == 6 else main_player6
	_check(as_was.hair == main_player6.hair and as_was.beard == main_player6.beard and as_was.colours == main_player6.colours,
			"Player6's face as main drew it (%s, %s)" % [main_player6.hair, main_player6.beard])
	_main._leave(KIM, kim, KIM_ID)
	_main._records.erase(KIM_ID)
	# Pin 3: the adopt step, once and only while the look kept here has no seed.
	var kept := Net.player_look
	Net.player_look = ""
	Net.adopt_look("seed=31 hair=long")
	var first := Net.player_look
	Net.adopt_look("seed=99")
	_check(first == "seed=31 hair=long" and Net.player_look == first,
			"a client that never picked takes its own player's look once, and only once (%s)" % Net.player_look)
	Net.player_look = "seed=5 build=heavy"
	Net.adopt_look("seed=31 hair=long")
	_check(Net.player_look == "seed=5 build=heavy", "a player who picked is never overwritten by what arrives")
	Net.player_look = "build=heavy"
	Net.adopt_look("seed=8")
	_check(Net.player_look == "seed=8", "a look with no seed takes the one that arrives")
	Net.player_look = kept


func _test_same_zone_travel_keeps_names() -> void:
	print("
== a travel within one zone keeps the player's and the companion's names (decision 911) ==")
	var player := _player()
	var peer := player.owner_peer
	var name_was := String(player.name)
	var face_was := Client3D.look_for(player)
	var pet: Companion = _pet_of(player)
	var pet_name := String(pet.name) if pet != null else ""
	var pet_face := Client3D.look_for(pet) if pet != null else null
	var to := player.tile
	_check(_main.travel(peer, World.zone.name, "", {}, to), "the host's player travels within its own zone")
	player = _player()
	var pet_now: Companion = _pet_of(player)
	_check(String(player.name) == name_was, "the player keeps its name (%s, was %s)" % [player.name, name_was])
	var face := Client3D.look_for(player)
	_check(face.keys == face_was.keys and face.colours == face_was.colours and face.hair == face_was.hair and face.beard == face_was.beard,
			"and its face")
	if pet != null:
		_check(pet_now != null and String(pet_now.name) == pet_name, "its companion keeps hers (%s, was %s)" % [pet_now.name if pet_now != null else "none", pet_name])
		var her := Client3D.look_for(pet_now)
		_check(her.keys == pet_face.keys and her.colours == pet_face.colours and her.hair == pet_face.hair, "and her face")
		# The channel pin: one begun before a travel within the zone ends cleanly, as across a link.
		World.lay_downed(pet_now, 400)
		var began := World.try_channel(player, pet_now, 200)
		_check(began and player.channel_of == String(pet_now.name), "a channel begun on her, by her name (%s)" % player.channel_of)
		_check(_main.travel(peer, World.zone.name, "", {}, player.tile), "travels within the zone again, channeling")
		player = _player()
		pet_now = _pet_of(player)
		_check(player.channel_of.is_empty() and (pet_now == null or World.channeler_of(pet_now) == null),
				"the channel ended: the new body channels nothing and nobody holds her")
		if pet_now != null:
			World.raise_downed(pet_now, pet_now.max_hp)
	else:
		_check(false, "the host has a companion to travel with")
	# A fall's return (compahead's case): the body gone and brought back in the same frame, as
	# _respawn_due_players does; on main it came back as Player2 and the client kept the old one.
	var id := player.player_id
	World.despawn(player)
	_main._join_player(peer, id, _main._records[id].name, true)
	player = _player()
	_check(player != null and String(player.name) == name_was, "brought back after a fall in the same frame: still %s (%s)" % [
			name_was, player.name if player != null else "none"])
	if pet != null:
		pet_now = _pet_of(player)
		_check(pet_now == null or String(pet_now.name) == pet_name, "and her name, if she came with him (%s)" % [pet_now.name if pet_now != null else "not re-sent"])


## A body kept through a travel within its zone (911) is sheltered on arriving (661) and harm lands
## again once the shelter ends, by time alone, with no view_ready from a client (playtest's 914 looks
## on 19c8dad11 struck 6.5 s after an in-area move and nothing landed: inside the shelter, not a hole).
func _test_kept_body_shelter_ends() -> void:
	print("
== a body kept through a travel within its zone is sheltered, then can be hurt again (911, 661) ==")
	_kill_monsters()
	var player := _player()
	var peer := player.owner_peer
	var id := player.player_id
	var name_was := String(player.name)
	_main._sheltered_at.erase(id)  # Not within an earlier arrival's cooldown: a full shelter.
	_check(_main.travel(peer, World.zone.name, "", {}, player.tile), "travels within its own zone")
	player = _player()
	var hp := player.hp
	_check(String(player.name) == name_was and World.is_sheltered(player), "kept as %s and sheltered on arriving (%s)" % [player.name, World.is_sheltered(player)])
	World.damage(player, 1, null, &"attack")
	_check(player.hp == hp, "a blow now lands nothing (%d, was %d)" % [player.hp, hp])
	for i in _main.ARRIVAL_SHELTER_TICKS + 1:
		World.step()
	player = _player()
	_check(String(player.name) == name_was and not World.is_sheltered(player) and not player.protected,
			"%d ticks on, with no view_ready: neither sheltered nor in grace (%s, %s)" % [_main.ARRIVAL_SHELTER_TICKS + 1, World.is_sheltered(player), player.protected])
	hp = player.hp
	World.damage(player, 1, null, &"attack")
	_check(player.hp == hp - 1, "and a blow lands (%d, was %d)" % [player.hp, hp])
	player.hp = player.max_hp


## 392 amended (12): --test-foe sets the hands at a join and a respawn, never on a travel's re-join, which
## keeps what the body held as the game does (ui-design's arms4 read nine moves' hands empty: the flag's).
func _test_test_foe_hands_through_travel() -> void:
	print("
== --test-foe's hands: set at a respawn, kept through a travel (392 amended (12)) ==")
	_kill_monsters()
	var was := Net.test_foe
	Net.test_foe = PackedStringArray(["imp", "sword", "1", "held"])  # Held: hands only, no foes laid.
	var player := _player()
	var peer := player.owner_peer
	var id := player.player_id
	for slot in [Player.RIGHT_HAND, Player.LEFT_HAND]:
		if not player.slots[slot].is_empty():
			World.items.end(World.take_item(player, player, slot), "gone")
	var dagger := World.items.mint("dagger", "built")
	World.put_item(player, player, Player.RIGHT_HAND, dagger)
	_check(_main.travel(peer, World.zone.name, "", {}, player.tile), "travels within its own zone, under --test-foe")
	player = _player()
	_check(player.slots[Player.RIGHT_HAND] == "dagger" and World.items.at_of(dagger).begins_with("player:"),
			"the dagger the tour gave is still in hand, not the flag's sword (%s, %s)" % [player.slots[Player.RIGHT_HAND], World.items.at_of(dagger)])
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	World.despawn(player)
	_main._join_player(peer, id, _main._records[id].name, true)  # A fall's return, as _respawn_due_players does.
	player = _player()
	_check(player != null and player.slots[Player.RIGHT_HAND] == "sword", "a respawn under the flag: the sword in hand (%s)" % [
			player.slots[Player.RIGHT_HAND] if player != null else "none"])
	Net.test_foe = was
	if player != null and not player.slots[Player.RIGHT_HAND].is_empty():
		World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")


func _pet_of(player: Player) -> Companion:
	var pet: Companion = _main._companions.get(player.player_id)
	return pet if is_instance_valid(pet) and not pet.is_queued_for_deletion() else null


func _test_closed_link() -> void:
	print("\n== a closed link (decision 463) ==")
	var player := _player()
	var at := Vector2i(9, 4)
	_main.level["links"].append({"tile": at, "to_map": "nowhere_yet", "to_spawn": "", "one_way": false, "closed": true})
	var zone: String = World.zone.name
	_kill_monsters()  # Nobody to crowd the steps on and off.
	# Counted from the end: the log keeps PartyLog.MAX_LINES, so a full one
	# never grows and a size taken before reads nothing new.
	_walk_to(player, at)
	World.step()
	_walk_to(player, at + Vector2i(1, 0))
	_walk_to(player, at)
	World.step()
	var lines: Array[String] = _main.party_log.last(8)
	_check(player.tile == at and World.zone.name == zone and is_instance_valid(player) and player.spawned,
		"stepping on it goes nowhere (at %s in %s)" % [player.tile, World.zone.name])
	_check(lines.count("The way on is closed.") == 2, "and says the way on is closed, once each time stepped on (%s)" % [lines])
	_main.level["links"].pop_back()


## Kills every monster, and starts every dead slot's delay again from now
## (but [param keep]'s), so the ones still due under the stagger (382) do
## not come back into the next check one by one.
func _kill_monsters(keep := -1) -> void:
	for entity in World.get_entities():
		if entity is Monster:
			World.damage(entity, 999)
	for slot: int in _main._dead_since:
		if slot != keep:
			_main._dead_since[slot] = World.tick


func _walk_to(entity: GridEntity, tile: Vector2i) -> void:
	Walk.to(entity, tile, 240)  # A free body (703): its commands, a tick at a time.


## Shoves, waiting out the cooldown and the mid-step rule first.
func _shove(attacker: GridEntity, target: GridEntity) -> void:
	while World.tick < maxf(attacker.next_attack_tick, attacker.next_move_tick):
		World.step()
	World.order_shove(attacker, target)
	World.step()


func _test_click_snaps_to_floor() -> void:
	print("\n== a move click off the floor goes to the nearest walkable cell ==")
	_check(_main._snap_to_floor(Vector2(3.0, 2.0)) == Vector2i(3, 2), "a click on floor is that cell")
	var across_the_wall := Vector2(0.3, 2.1)
	_check(not World.is_walkable(Iso.local_to_tile(_grid_point(across_the_wall))), "the point past the west wall is void")
	_check(_main._snap_to_floor(across_the_wall) == Vector2i(1, 2), "and snaps to the floor cell across the wall")
	_check(_main._snap_to_floor(Vector2(-0.4, -0.6)) == Vector2i(1, 1), "past the corner, the corner cell")
	_check(_main._snap_to_floor(Vector2(-2.6, 2.0)) == _main.NONE, "further than %.0f tiles from any floor: no target" % _main.SNAP_RANGE)
	_check(_main._snap_to_floor(Vector2(-1.9, 2.0)) == Vector2i(1, 2), "just inside that range: the nearest cell")
	_check(_main._snap_to_floor(Vector2(NAN, NAN)) == _main.NONE, "a point off the ground plane: no target")


## A point on the ground plane at continuous grid coordinates.
func _grid_point(grid: Vector2) -> Vector2:
	return Vector2((grid.x - grid.y) * Iso.HALF.x + Iso.HALF.x, (grid.x + grid.y) * Iso.HALF.y + Iso.HALF.y)


func _test_renderer_setting() -> void:
	print("\n== renderer: 3D unless 2d is asked for; the command line wins over the file ==")
	_check(Net.renderer_from("2d") == "2d" and Net.renderer_from(" 2D ") == "2d", "2d is the 2D view")
	_check(Net.renderer_from("3d") == "3d" and Net.renderer_from("") == "3d" and Net.renderer_from("iso") == "3d",
			"3d, nothing or anything else is the 3D view")
	var path: String = preload("res://tests/test_ports.gd").scratch_path("renderer_test.cfg")
	var saved := [Net._settings_override, Net.renderer, Net._renderer_given, Net._settings_renderer, Net.player_id]
	Net._settings_override = path
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("address=127.0.0.1
renderer=2d
")
	file.close()
	Net.renderer = "3d"
	Net._renderer_given = false
	Net._apply_renderer_setting()
	_check(Net.renderer == "2d", "renderer=2d in the file picks the 2D view")
	Net.renderer = "3d"
	Net._renderer_given = true
	Net._apply_renderer_setting()
	_check(Net.renderer == "3d", "--renderer on the command line wins over the file")
	Net.save_settings("127.0.0.1", 17782, "", "Tester")
	_check("renderer=2d" in FileAccess.get_file_as_string(path), "a rewrite keeps the file's renderer=, not the command line's")
	DirAccess.remove_absolute(path)
	Net._settings_override = saved[0]
	Net.renderer = saved[1]
	Net._renderer_given = saved[2]
	Net._settings_renderer = saved[3]
	Net.player_id = saved[4]


func _test_player_body() -> void:
	print("
== a player's body (decision 388): asked for at the join, kept on the record ==")
	_check(_player().body == Net.player_body, "the host's own player wears its setting (%s)" % _player().body)
	const SAM := 5
	const SAM_ID := "5a5a5a5a-0000-4000-8000-0000000000c2"
	Net._bodies[SAM_ID] = Net.tidy_body("female")
	_main._admit(SAM, SAM_ID, "Sam")
	var sam: Player = _main._players.get(SAM)
	var record: PlayerRecord = _main._records.get(SAM_ID)
	_check(sam != null and sam.body == &"female" and record.body == &"female",
			"a player who asks for the female body wears it, and the record keeps it")
	_main._leave(SAM, sam, SAM_ID)
	Net._bodies.erase(SAM_ID)  # As after a restart: not asked for this run.
	_main._admit(SAM, SAM_ID, "Sam")
	sam = _main._players.get(SAM)
	_check(sam != null and sam.body == &"female", "back without asking: the record's body")
	_main._leave(SAM, sam, SAM_ID)
	var back := PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(back.body == &"female", "saved and loaded, the record keeps it")
	var old := record.to_dict()
	old.erase("body")
	_check(PlayerRecord.from_dict(old).body == &"male", "an older snapshot's record (no body) wears male")
	_check(Net.tidy_body("") == &"male" and Net.tidy_body("Female ") == &"female" and Net.tidy_body("x") == &"male",
			"tidy_body: female, else male")
	print("
== a player's look (decision 439): asked for at the join, cleaned, kept, in the spawn spec ==")
	Net._bodies[SAM_ID] = &"male"
	Net._looks[SAM_ID] = Net.tidy_look("seed=77 build=heavy hair=long skin=6")
	_main._admit(SAM, SAM_ID, "Sam")
	sam = _main._players.get(SAM)
	record = _main._records.get(SAM_ID)
	_check(sam != null and record.look == "seed=77 build=heavy hair=long skin=6"
			and str(sam.spawn_spec.get("look", "")) == record.look,
			"a player's chosen look is kept on the record and spawned in their spec (%s)" % record.look)
	_check(sam != null and Client3D.look_for(sam).keys.has("heavy") and "Hair_Long" in Client3D.look_for(sam).parts,
			"and drawn as it says: heavy, long hair")
	_main._leave(SAM, sam, SAM_ID)
	Net._bodies.erase(SAM_ID)
	Net._looks.erase(SAM_ID)
	_main._admit(SAM, SAM_ID, "Sam")
	sam = _main._players.get(SAM)
	_check(sam != null and str(sam.spawn_spec.get("look", "")) == "seed=77 build=heavy hair=long skin=6",
			"back without asking: the record's look")
	_main._leave(SAM, sam, SAM_ID)
	back = PlayerRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_check(back.look == record.look, "saved and loaded, the record keeps it")
	old = record.to_dict()
	old.erase("look")
	_check(PlayerRecord.from_dict(old).look == "", "an older snapshot's record has none (seeded by name)")
	# A look comes from any client and goes to every other: cleaned before it is kept.
	var junk := "seed=12 build=enormous hair=long hair=bald headwear=hood apron=yes age=old skin=9 skin=3 beard=full x=1 <b>=y seed=99"
	_check(Net.tidy_look(junk) == "seed=12 hair=long skin=3 beard=full",
			"tidy_look: only what a player may choose, known values, each once (%s)" % Net.tidy_look(junk))
	_check(Net.tidy_look("seed=-4 build=lean") == "build=lean" and Net.tidy_look("seed=123456789012 build=lean") == "build=lean"
			and Net.tidy_look("seed=4x hair=long") == "hair=long", "a seed a whole number in range, else dropped")
	var long := ""
	for i in 5000:
		long += "hair=long "
	_check(Net.tidy_look(long) == "hair=long" and Net.tidy_look("build=lean ".repeat(100) + "stature=tall").length() <= Net.MAX_LOOK_LENGTH,
			"a huge look is cut, never kept whole")
	Net._bodies[SAM_ID] = &"male"  # A join this run sends both.
	Net._looks[SAM_ID] = Net.tidy_look("build=" + "x".repeat(10000))
	_main._admit(SAM, SAM_ID, "Sam")
	sam = _main._players.get(SAM)
	_check(sam != null and str(sam.spawn_spec.get("look", "")) == "seed=77",
			"a junk look asked for is none: nothing of it kept, the record's seed alone (911 amended (1)) (%s)" % str(sam.spawn_spec.get("look", "")) if sam != null else "")
	_main._leave(SAM, sam, SAM_ID)
	Net._bodies.erase(SAM_ID)
	Net._looks.erase(SAM_ID)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
