extends Node
## Zones: many maps live at once. Two players, one takes a link and the
## other stays; each is sent only their own zone; a companion follows its
## player across; an empty zone sleeps (the world tick alone moves it on) and wakes; a restart puts both back in
## their own zones; the console's zones, zone reset and zone move.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const BO := 2
const BO_ID := "b0b0b0b0-0000-4000-8000-0000000000b0"
## The keys Snapshot.load's whitelist dropped on every restart till 758.
const DROPPED_ONCE := Snapshot.RESTORED

var _failures := 0
var _main: Node


func _ready() -> void:
	World.set_process(false)
	Net.port = preload("res://tests/test_ports.gd").of(17792)
	Net.companions = true
	Net.state_path = preload("res://tests/test_ports.gd").scratch_path("zone_test_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	for i in 3:
		World.step()

	await _test_one_takes_a_link()
	_test_each_sees_their_own()
	_test_companion_follows()
	_test_empty_zone_sleeps()
	await _test_restart()
	await _test_bounce_back()
	_test_console()
	_test_speech_by_zone()
	_test_overheard()
	_test_hall_voice()
	_test_stats_with_nobody_on()
	_test_slow_tick_line()
	_test_arrival_shelter()

	DirAccess.remove_absolute(Net.state_path)
	Net.state_path = ""
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_one_takes_a_link() -> void:
	print("\n== two players: one takes the link, the other stays ==")
	_main._admit(BO, BO_ID, "Bo")
	var host := _player(Net.local_id)
	var bo := _player(BO)
	_check(host != null and bo != null and host.zone == "test_room" and bo.zone == "test_room",
		"both start in the test room (%s, %s)" % [host.zone if host else "-", bo.zone if bo else "-"])
	_check(World.zones.keys() == ["test_room"], "only the test room is loaded (%s)" % [World.zones.keys()])
	var host_tile := host.tile
	World._relocate(bo, Vector2i(2, 1))
	for i in 6:
		World.step()
	_check(World.try_move(bo, Vector2i(-1, 0)), "Bo steps onto the link at (1, 1)")
	await get_tree().process_frame
	await get_tree().process_frame
	var moved := _player(BO)
	_check(World.zones.has("sample"), "the sample zone is loaded on its first visit")
	_check(moved != null and moved.zone == "sample" and _main._records[BO_ID].zone == "sample",
		"Bo is in the sample zone, and his record says so")
	var starts: Array = Level.load_level("sample")["starts"]
	# A brute near path_end: the nearest safe cell within SPAWN_NEAR_TILES of it (749), else a start.
	_check(moved != null and (World.distance(moved.tile, Vector2i(13, 5)) <= 1 or moved.tile in starts
			or World.distance(moved.tile, Vector2i(13, 5)) <= _main.SPAWN_NEAR_TILES and _main._nearest_hostile_distance(moved.tile) > _main.SPAWN_SAFE_DISTANCE),
		"at its spawn point, path_end, or (a brute is near it) the nearest safe cell or a safe start (%s)" % [moved.tile if moved else "-"])
	var still := _player(Net.local_id)
	_check(still == host and still.zone == "test_room" and still.tile == host_tile, "the host did not move: %s at %s" % [still.zone, still.tile])
	_check(World.zone.name == "test_room" and _main.map_name == "test_room", "and the host's view is still the test room")


func _test_each_sees_their_own() -> void:
	print("\n== each is sent only their own zone ==")
	var leaks: Array[String] = []
	for each: Zone in World.zones.values():
		var was := World.enter(each)
		for entity in World.get_entities():
			var for_bo: bool = entity._visible_to(BO)
			var for_host: bool = entity._visible_to(Net.local_id)
			if for_bo != (each.name == "sample") or for_host != (each.name == "test_room"):
				leaks.append("%s in %s" % [entity.name, each.name])
		for door: Door in World.get_doors():
			if World.peer_sees(BO, door.zone) != (each.name == "sample"):
				leaks.append("%s in %s" % [door.name, each.name])
		World.enter(was)
	_check(leaks.is_empty(), "every entity and door is visible to the players in its zone and no one else %s" % [leaks])
	_main._show_home_zone()
	var room: Node2D = _main.get_node("YSort/Entities/test_room")
	var sample: Node2D = _main.get_node("YSort/Entities/sample")
	_check(room.visible and not sample.visible, "the host draws the test room, not the sample")
	_check(str(World.peers_in("sample")) == str([BO]) and Net.local_id in World.peers_in("test_room"), "peers by zone")
	var names: Array[String] = []
	for entity in World.get_entities():
		names.append(String(entity.name))
	_check("Sneak" not in names and "Player2" not in names, "the test room's World has none of the sample's (%s)" % ", ".join(names))


func _test_companion_follows() -> void:
	print("\n== a companion follows her player across ==")
	var bo := _player(BO)
	var pet: Companion = _main._companions.get(BO_ID)
	_check(pet != null and pet.zone == "sample" and pet.keeper == bo, "Bo's companion is in the sample, his (%s)" % [pet.name if pet else "none"])
	_check(pet != null and World.distance(pet.tile, bo.tile) <= 2, "beside him (%s, he is at %s)" % [pet.tile if pet else "-", bo.tile])
	var left_behind := 0
	for entity in World.get_entities():
		if entity is Companion and (entity as Companion).keeper_id == BO_ID:
			left_behind += 1
	_check(left_behind == 0, "and not in the test room any more")
	var host_pet: Companion = _main._companions.get(Net.player_id)
	_check(host_pet != null and host_pet.zone == "test_room", "the host's companion stayed with the host")


func _test_slow_tick_line() -> void:
	print("
== a slow tick names where its time went (decision 469) ==")
	World._slow_said = -World.SLOW_SAY_MSEC
	World.tick_parts.clear()
	World.tick_parts["act: companions"] = 52000
	World.tick_parts["hits"] = 3000
	_check(World._note_slow(20000, 0) == "", "a quick tick: nothing told")
	var line := World._note_slow(60000, 0)
	_check(line.contains("1 tick over 50 ms") and line.contains("60.0 ms") and line.find("act: companions 52.0") < line.find("hits 3.0"),
			"a slow one: told, its parts biggest first (%s)" % line)
	_check(World._note_slow(70000, 0) == "", "another within 10 s: counted, not told")
	World._slow_said -= World.SLOW_SAY_MSEC
	line = World._note_slow(0, 150000)
	_check(line.contains("1 tick over") and line.contains("1 frame over 100 ms outside the sim, the worst 150.0 ms"),
			"then, 10 s on: the one held back and a slow frame outside the sim (%s)" % line)
	World.tick_parts.clear()
	# 785 amended (1): a slow residents part names its pieces, its path searches and its costliest body
	# (a trade and a cell; "with a player", never who), only at RESIDENTS_SAY_USEC or more.
	World._slow_said = -World.SLOW_SAY_MSEC
	World.tick_parts["residents"] = 600000
	World.resident_parts.clear()
	World.resident_parts["bodies"] = 580000
	World.resident_parts["cap"] = 5000
	World._paths = {"count": 3, "usec": 400000, "longest": 300000, "to": Vector2i(40, 50)}
	World._res_body = {"usec": 570000, "trade": "smith", "cell": Vector2i(12, 34), "step": "places", "paths": 3,
		"longest": 300000, "to": Vector2i(40, 50), "player": true}
	line = World._note_slow(620000, 0)
	_check(line.contains("residents 600.0") and line.contains("(residents: bodies 580.0, cap 5.0; 3 path searches, 400.0 ms, the longest 300.0 ms to (40, 50); "
			+ "the costliest body: a smith at (12, 34) with a player, places 570.0 ms, 3 path searches, the longest 300.0 ms to (40, 50))"),
			"residents at 600 ms: its pieces, its path searches and its costliest body by trade and cell (%s)" % line)
	World._slow_said = -World.SLOW_SAY_MSEC
	World.tick_parts["residents"] = 499000
	line = World._note_slow(520000, 0)
	_check(line.contains("residents 499.0") and not line.contains("(residents:"), "under 500 ms: the parts only, no breakdown (%s)" % line)
	World.tick_parts.clear()
	World.resident_parts.clear()
	World._res_body = {}
	# 785 amended (2): a slow towns part names its pieces, biggest first, at TOWNS_SAY_USEC or more; piece names only.
	World._slow_said = -World.SLOW_SAY_MSEC
	World.tick_parts[World.TOWNS_PART] = 30000
	World.tick_parts["herds"] = 25000
	World.town_parts.clear()
	World.town_parts["towns: visitors"] = 20000
	World.town_parts["economy"] = 6000
	World.town_parts[World.WANDERER_COMES] = 3000
	line = World._note_slow(60000, 0)
	_check(line.contains("towns, production, economy 30.0") and line.contains("(towns turn: towns: visitors 20.0, economy 6.0, a wanderer comes 3.0)"),
			"the towns part at 30 ms: its pieces, biggest first (%s)" % line)
	World._slow_said = -World.SLOW_SAY_MSEC
	World.tick_parts[World.TOWNS_PART] = 24900
	line = World._note_slow(55000, 0)
	_check(line.contains("towns, production, economy 24.9") and not line.contains("(towns turn:"), "under 25 ms: the parts only (%s)" % line)
	World.tick_parts.clear()
	World.town_parts.clear()
	# Path searches are counted only while watched (the residents part), the body's own beside the tick's.
	World._paths = {"count": 0, "usec": 0, "longest": 0, "to": Vector2i(-1, -1)}
	World.paths_watch(true)
	World.body_begin()
	World.find_path(Vector2i(1, 1), Vector2i(2, 1))
	World.paths_watch(false)
	World.find_path(Vector2i(1, 1), Vector2i(2, 1))
	_check(int(World._paths["count"]) == 1 and int(World._body_paths["count"]) == 1,
			"one search while watched counted, for the tick and the body; none after (%s, %s)" % [World._paths, World._body_paths])
	World.body_end("farmer", Vector2i(5, 5), "places", Time.get_ticks_usec() - 2000, false)
	World.body_begin()
	World.body_end("hunter", Vector2i(6, 6), "spawn", Time.get_ticks_usec() - 9000, false)
	World.body_begin()
	World.body_end("carpenter", Vector2i(7, 7), "places", Time.get_ticks_usec() - 1000, false)
	_check(World._res_body.get("trade") == "hunter" and World._res_body.get("step") == "spawn" and World._res_body.get("cell") == Vector2i(6, 6),
			"the costliest body of three kept (%s)" % World._res_body)
	World._res_body = {}
	World._paths = {"count": 0, "usec": 0, "longest": 0, "to": Vector2i(-1, -1)}


func _test_stats_with_nobody_on() -> void:
	print("
== hours with nobody on: the tick stats keep a minute, and read back at once ==")
	var stats := NetStats.new()
	var stale := Time.get_ticks_msec() - NetStats.WINDOW_MSEC - 5000
	# Two million samples gone stale, as hours of frames with nobody on made.
	var started := Time.get_ticks_msec()
	for i in 2000000:
		stats._frames.append([stale, 100])
	var filled := Time.get_ticks_msec() - started
	stats._ticks.append([stale, 100, 1])
	started = Time.get_ticks_msec()
	stats.record_frame(200)
	var trimmed := Time.get_ticks_msec() - started
	_check(stats._frames.size() == 1 and stats._ticks.is_empty(), "a sample coming in trims the stale ones (%d left)" % stats._frames.size())
	# Against the fill, timed in the same run, so a loaded machine slows both
	# (a fixed 1000 ms failed ui's landing beside the other suites at 1010 ms,
	# 275 ms alone): one by one is quadratic, minutes for two million.
	_check(trimmed < 2 * filled + 500, "all at once, not one by one (%d ms for two million, %d ms to make them)" % [trimmed, filled])
	for i in 1000:
		stats.record_frame(100)
	_check(stats._frames.size() == 1001, "and keeps what is in the window (%d)" % stats._frames.size())
	_check(stats.server_text().begins_with("no ticks"), "nothing to say of ticks it has not seen: %s" % stats.server_text())


func _test_empty_zone_sleeps() -> void:
	print("\n== an empty zone sleeps, and wakes when someone arrives ==")
	_check(_main.travel(BO, "test_room", "from_sample"), "Bo goes back to the test room")
	var sample: Zone = World.zones["sample"]
	World.step()
	var asleep_at := sample.tick
	var monster: GridEntity = null
	for entity in sample.entities:
		if entity is Monster:
			monster = entity
	var monster_at: Vector2i = monster.tile if monster != null else Vector2i.ZERO
	var room_tick := World.tick
	for i in 20:
		World.step()
	_check(not sample.awake and sample.tick == asleep_at, "the sample, empty, does not tick (tick %d, was %d)" % [sample.tick, asleep_at])
	_check(monster == null or monster.tile == monster_at, "its monsters stand frozen")
	_check(World.tick == room_tick + 20, "while the test room goes on (%d -> %d)" % [room_tick, World.tick])
	if monster != null:
		# Left off its home after a fight: the world tick, asleep as the
		# zone is, puts it back, and the zone's own tick stays where it was.
		var was := World.enter(sample)
		var off := Vector2i.ZERO
		for direction in World.DIRECTIONS:
			if World.is_free(monster.home + direction):
				World._relocate(monster, monster.home + direction)
				off = direction
				break
		World.enter(was)
		monster._returning = true
		World.world_tick()
		_check(off != Vector2i.ZERO and monster.tile == monster.home and not monster._returning and sample.tick == asleep_at,
				"the world tick moves it on while it sleeps: walked home (%s), its tick still %d" % [monster.tile, sample.tick])
	_check(_main.travel(BO, "sample"), "Bo goes to the sample again")
	World.step()
	World.step()
	_check(sample.awake and sample.tick == asleep_at + 2, "it wakes and ticks again (%d)" % sample.tick)


func _test_restart() -> void:
	print("\n== a restart puts both players back in their own zones, the world's clock where it stopped ==")
	var clock := World.steps
	# Something in the keys a whitelist once dropped (758): a laid plot, a told crypt, a placed captive.
	World.clearing.lay_plot("test_room", "store", "forge", Rect2i(2, 2, 7, 7), Vector2i(0, 1))
	_main._crypt_told = {"probe": true}
	_main._placed_captives = {"probe_camp": true}
	World.towns.raise_threat("test_room/probe_town", "wolves", "probe")  # A threat in town, held (762).
	World.towns._town("test_room/probe_town")["gatherers_seated"] = true  # Its gatherers seated once (767).
	var blood := {"test_room": [3, 4, clock + 1000]}  # A wounded beast's trail, fading at its step (764 amended).
	World.blood_from_dict(blood)
	# The balance (761): a fold regrowing and a quest open, by value through the save and the load.
	_check(World.balance != null, "(the world keeps a balance)")
	if World.balance != null:
		World.balance._regrow["probe_fold"] = {"to": 5, "few": true}
		World.balance._quests["probe_fold"] = {"area": "test_room", "town": "", "from": 3, "until": 7, "flock": 4, "wolves": 2.5, "deer": 20.0,
			"lost": 1, "left": 1, "home": 2, "left_by": {"probe_a": 1}, "home_by": {"probe_b": 2}}
	_main._save_state()
	var snapshot := Snapshot.load(Net.state_path)
	if World.balance != null:
		var back := Balance.new(snapshot.get("balance", {}))
		var quest := back.quest("probe_fold")
		_check(back.regrowing("probe_fold") == {"to": 5, "few": true} and int(quest.get("flock", 0)) == 4 and int(quest.get("home", 0)) == 2
			and int(quest.get("home_by", {}).get("probe_b", 0)) == 2 and int(quest.get("left_by", {}).get("probe_a", 0)) == 1,
			"the balance comes back by value: a regrowing fold, an open quest and its ledger (761; %s, %s)" % [back.regrowing("probe_fold"), quest])
		World.balance._regrow.erase("probe_fold")
		World.balance._quests.erase("probe_fold")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Net.state_path))
	var dropped: Array = saved.keys().filter(func(key: String) -> bool: return key != "version" and not snapshot.has(key))
	_check(dropped.is_empty(), "every key the save writes, the load gives back (758; dropped: %s)" % [dropped])
	_check(DROPPED_ONCE.all(func(key: String) -> bool: return saved.has(key) and snapshot.get(key) == saved[key]),
		"the thirteen keys a whitelist dropped come back as saved")
	# The boot line (758 amended): counts only, never a name or an id.
	var line := Snapshot.restored_line(snapshot)
	_check(line.begins_with("[state] restored: %d keys; named " % (snapshot.size() - 1)) and "plots 1," in line
		and "crypt_told 1," in line and "placed_captives 1," in line and "probe" not in line,
		"the boot line counts what came back, no names (%s)" % line)
	var zones: Dictionary = snapshot["zones"]
	_check(snapshot["ok"] and zones.has("test_room") and zones.has("sample"), "the snapshot holds both zones (%s)" % [zones.keys()])
	var where := {}
	for record: PlayerRecord in snapshot["players"]:
		where[record.name] = record.zone
	_check(where.get("Bo") == "sample" and where.get(Net.player_name) == "test_room", "and each player's zone (%s)" % [where])
	var sample_entities := (zones["sample"]["entities"] as Array).size()
	_check(snapshot["steps"] == clock and clock > 0, "and the world's clock (%d)" % snapshot["steps"])
	# The server stops and starts again.
	remove_child(_main)
	_main.free()
	World.clear_zones()
	World.steps = 0
	World.blood.clear()
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	_check(World.zones.has("test_room") and World.zones.has("sample"), "both zones come back (%s)" % [World.zones.keys()])
	_check(World.steps >= clock, "the clock goes on from %d, not from 0 (%d)" % [clock, World.steps])
	_check(World.zones["sample"].entities.size() >= sample_entities, "the sample as it was saved (%d entities)" % World.zones["sample"].entities.size())
	var host := _player(Net.local_id)
	_check(host != null and host.zone == "test_room", "the host is back in the test room")
	_main._admit(BO, BO_ID, "Bo")
	var bo := _player(BO)
	_check(bo != null and bo.zone == "sample", "Bo comes back in the sample (%s)" % [bo.zone if bo else "-"])
	# Saved, booted, saved again: each of those keys as it was (758).
	_check(World.clearing.plots_of("test_room").size() == 1 and _main._crypt_told == {"probe": true} and _main._placed_captives == {"probe_camp": true},
		"the plot, the told crypt and the placed captive are back after the restart")
	_check(World.towns.threatened("test_room/probe_town") == "wolves" and World.towns.threat_of_town("test_room/probe_town").get("held") == ["probe"],
		"a town's threat survives the restart, held as it was (762; %s)" % [World.towns.threat_of_town("test_room/probe_town")])
	_check(World.blood_to_dict() == blood, "blood on the ground comes back, fading at the same step (764 amended; %s)" % [World.blood_to_dict()])
	_check(World.towns._town("test_room/probe_town").get("gatherers_seated") == true and World.towns.seat_gatherers("test_room/probe_town").is_empty(),
		"a town's gatherers seated once survive the restart: no second woodcutter (767)")
	World.towns.lift_threat("test_room/probe_town")
	World.blood.clear()
	_main._save_state()
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Net.state_path))
	var changed: Array = DROPPED_ONCE.filter(func(key: String) -> bool: return again.get(key) != saved[key])
	_check(changed.is_empty(), "and saved again as they were (changed: %s)" % [changed.map(func(key: String) -> String: return "%s %s -> %s" % [key, saved[key], again.get(key)])])


## A player who leaves while World is in another zone, comes back and goes
## through a link and back, all before a frame passes (maps' find): the body
## is taken out of its own zone, so no zone keeps one that was freed and
## whatever goes through its entities (Fields' carried heat,
## Main._nearest_free) finds none.
func _test_bounce_back() -> void:
	print("\n== left from another zone, back, through a link and back in one frame: no freed body kept ==")
	var bo := _player(BO)
	var bo_tile := bo.tile
	_check(World.zone.name == "test_room" and bo.zone == "sample", "Bo in the sample, World in the test room")
	_main._leave(BO, bo, BO_ID)
	var sample: Zone = World.zones["sample"]
	_check(bo not in sample.entities and not sample.occupancy.has(bo_tile),
		"Bo's body out of the sample's entities and its cell %s" % [bo_tile])
	_main._admit(BO, BO_ID, "Bo")
	_check(_main.travel(BO, "test_room", "from_sample"), "Bo goes to the test room")
	_check(_main.travel(BO, "sample"), "and straight back, in the same frame")
	await get_tree().process_frame
	await get_tree().process_frame
	World.step()
	var stale: Array[String] = []
	for each: Zone in World.zones.values():
		for entity: Variant in each.entities:
			if not is_instance_valid(entity):
				stale.append(each.name)
		for cell: Vector2i in each.occupancy:
			if not is_instance_valid(each.occupancy[cell]):
				stale.append("%s %s" % [each.name, cell])
	bo = _player(BO)
	_check(stale.is_empty(), "no zone holds a freed body in its entities or cells (%s)" % [stale])
	_check(bo != null and bo.zone == "sample", "Bo is in the sample (%s)" % [bo.zone if bo else "-"])
	var was := World.enter_named("sample")
	var free_cell: Vector2i = _main._nearest_free(bo.tile if bo else Vector2i.ZERO)
	World.enter(was)
	_check(free_cell != World.NO_CELL, "the nearest free cell found there with no freed body read (%s)" % [free_cell])


func _test_console() -> void:
	print("\n== the console: zones, zone reset, zone move ==")
	var listed: String = _main.admin_command("zones")
	_check(listed.begins_with("2 zones") and "test_room: awake" in listed and "sample: awake" in listed and "Bo" in listed,
		"zones lists the zones and who is in each:\n%s" % listed)
	_check(_main.admin_command("zone reset nowhere").begins_with("no map nowhere"), "an unknown map is refused")
	var reply: String = _main.admin_command("zone reset sample")
	_check(reply.begins_with("zone sample rebuilt") and _player(BO) != null and _player(BO).zone == "sample",
		"zone reset sample rebuilds it, Bo still there: %s" % reply)
	_check(World.zone.name == "test_room", "and the console is back in the host's zone")
	reply = _main.admin_command("zone move bo test_room")
	_check(reply == "Bo moved to test_room" and _player(BO).zone == "test_room", "zone move bo test_room: %s" % reply)
	_check(_main.admin_command("zone move nobody sample") == "no player nobody online", "an unknown player is refused")
	# The admin's gold (decision 709): by name or id prefix, a why, never negative.
	var had: int = World.economy.gold(BO_ID)
	reply = _main.admin_command("gold bo 25")
	_check(World.economy.gold(BO_ID) == had + 25 and reply.ends_with("%d now" % (had + 25)) and "admin grant" in reply, "gold bo 25: %s" % reply)
	reply = _main.admin_command("gold %s 5 for the draugr" % BO_ID.left(6))
	_check(World.economy.gold(BO_ID) == had + 30 and "for the draugr" in reply, "gold by an id prefix, with a why: %s" % reply)
	_check(_main.admin_command("gold bo -5").begins_with("gold: the amount must be above 0") and World.economy.gold(BO_ID) == had + 30,
		"a negative amount is refused")
	_check(_main.admin_command("gold nobody 5") == "no player nobody" and _main.admin_command("gold bo").begins_with("usage"), "no such player, no amount: refused")


func _test_speech_by_zone() -> void:
	print("\n== speech stays in its zone and earshot; party chat crosses, unheard by companions ==")
	_main.travel(BO, "sample")
	var heard: Array[Dictionary] = []
	var listen := func(kind: String, data: Dictionary) -> void: heard.append({"kind": kind, "data": data})
	Net.message_received.connect(listen)
	var host := _player(Net.local_id)
	var bo := _player(BO)
	var host_pet: Companion = _main._companions.get(Net.player_id)
	var bo_pet: Companion = _main._companions.get(BO_ID)
	_main._chat_tick.clear()
	var was := World.enter_named("sample")
	_main._player_said(bo, "Anyone there?")
	var in_sample: Array[int] = _main.hearers(bo.tile)
	var sample_log: PartyLog = _main.party_log
	World.enter(was)
	_check(_kinds(heard, "chat").is_empty() and BO in in_sample and Net.local_id not in in_sample,
		"Bo speaks in the sample: he is heard there, not by the host in the test room (%s)" % [in_sample])
	_check(sample_log != _main.party_log and _logged(sample_log, "Anyone there?") and not _logged(_main.party_log, "Anyone there?"),
		"it is in the sample's party log, not the test room's")
	_check(bo_pet != null and _heard(bo_pet, "Anyone there?") and not _heard(host_pet, "Anyone there?"),
		"his companion, beside him, hears it; the host's does not")
	heard.clear()
	_main._chat_tick.clear()
	_main._player_said(host, "Hello?")
	_check(_kinds(heard, "chat").size() == 1 and BO not in _main.hearers(host.tile), "the host speaks: heard in the test room, not in the sample")
	# Earshot, in one zone.
	_main.travel(BO, "test_room")
	bo = _player(BO)
	var far := host.tile
	for cell: Vector2i in _main._terrain["floor"]:
		if World.is_free(cell) and World.distance(host.tile, cell) > _main.HEARING_RANGE:
			far = cell
			break
	World._relocate(bo, far)
	_check(BO not in _main.hearers(host.tile), "the same zone, %d cells off: out of earshot" % World.distance(host.tile, bo.tile))
	World._relocate(bo, _main._nearest_free(host.tile + Vector2i(0, 2)))
	_check(BO in _main.hearers(host.tile), "%d cells off: heard" % World.distance(host.tile, bo.tile))
	# Party chat crosses zones; no companion hears it.
	_main.travel(BO, "sample")
	bo = _player(BO)
	heard.clear()
	_main._chat_tick.clear()
	was = World.enter_named("sample")
	_main._party_said(bo, "Regroup at the door")
	var sample_log_after: PartyLog = _main.party_log
	World.enter(was)
	var party := _kinds(heard, "party")
	_check(party.size() == 1 and party[0]["text"] == "Regroup at the door" and party[0]["from"] == "Bo",
		"Bo's party chat, from the sample, reaches the host in the test room (%s)" % [party])
	_check(not _heard(host_pet, "Regroup") and not _heard(bo_pet, "Regroup")
		and not _logged(_main.party_log, "Regroup") and not _logged(sample_log_after, "Regroup"),
		"no companion hears it, and no party log has it")
	heard.clear()
	_main._chat_tick.clear()
	_main._chat_sent_at = -100000
	_main._send_chat("/p on my way")
	_check(_kinds(heard, "party").size() == 1 and _kinds(heard, "chat").is_empty(), "/p in the chat box is party chat")
	var shown: Array = _main.talk.lines.back()
	_check(shown[1] == Net.player_name and shown[2] == "on my way", "and the talk panel shows it (%s)" % [shown])
	Net.message_received.disconnect(listen)


func _test_overheard() -> void:
	print("\n== companions hear everyone near; who else is here; a line not for her, a line for her ==")
	_main.travel(BO, "test_room")
	var host := _player(Net.local_id)
	var bo := _player(BO)
	World._relocate(bo, _main._nearest_free(host.tile + Vector2i(0, 2)))
	var pip: Companion = _main._companions.get(Net.player_id)
	var nix: Companion = _main._companions.get(BO_ID)
	for pet in [pip, nix]:
		World._relocate(pet, _main._nearest_free(host.tile + Vector2i(1, 1)))
	var pip_mind := StubMind.new()
	var nix_mind := StubMind.new()
	pip.mind = pip_mind
	nix.mind = nix_mind
	for pet in [pip, nix]:
		pet._exchange.clear()
		pet._said.clear()
		pet._last_speech_tick = -1000
	var others := pip.others_here()
	_check("Bo is " in others and "near enough to hear" in others and ("%s, who travels with Bo," % nix.label) in others,
		"Pip's prompt says who else is here, where, and who can hear: %s" % others)
	_check(pip.others_here() in pip.voice_prompt("test"), "it is in her voice's now")
	_check(others.begins_with("Friends near you:") and bo in pip.friends_seen() and not pip._hostile(bo),
		"another player is a friend she sees, not a threat (decision 381)")
	# A line to Bo: Pip hears it as her player's, Nix as Jeff's; neither is
	# asked (803 amended (9): her player's words naming another, not her, are
	# not asked of her voice; before, she was asked and told it was not hers).
	pip_mind.voice_answer = {"say": "Holding the left.", "stance": "PRESS"}
	nix_mind.voice_answer = {"say": "...", "stance": "PRESS"}
	_main._chat_tick.clear()
	var pip_asks_before := pip_mind.voice_asks.size()
	_main._player_said(host, "Bo, take the left side.")
	var nix_ask: Dictionary = nix_mind.voice_asks.back() if not nix_mind.voice_asks.is_empty() else {}
	var nix_text := Companion.render(nix_ask.get("messages", []))
	_check(("%s: Bo, take the left side." % Net.player_name) in Companion.render(pip.voice_messages())
			and ("%s: Bo, take the left side." % Net.player_name) in Companion.render(nix.voice_messages()),
		"both companions hear the line, labelled with who said it")
	_check(pip_mind.voice_asks.size() == pip_asks_before and MindLog.last[String(pip.name)].get("outcome") == "not asked",
		"meant for Bo: Pip's voice is not asked (%s)" % MindLog.last[String(pip.name)].get("note", ""))
	_check(pip._said.is_empty() and pip.stance != Companion.Stance.PRESS,
		"she says nothing, and takes no stance from it")
	_check(nix_mind.voice_asks.is_empty() and nix_text.is_empty() and nix.stance != Companion.Stance.PRESS,
		"Nix: someone else's player's words, naming Bo: hers to hear, not to answer, never a stance")
	# A line to her: she answers.
	pip_mind.voice_answer = {"say": "Right here, Jeff.", "stance": ""}
	nix_mind.voice_answer = {"say": "...", "stance": ""}
	_main._chat_tick.clear()
	_main._player_said(host, "%s, stay with me." % pip.name)
	_check(pip._said.back() == "Right here, Jeff." if not pip._said.is_empty() else false, "a line to Pip by name: she answers (%s)" % [pip._said])
	_check(nix_mind.voice_asks.is_empty(), "and Nix, the line naming Pip, is not asked")
	_check("%s: Right here, Jeff." % pip.name in Companion.render(nix.voice_messages()), "Nix heard Pip's answer too, labelled")
	_check(nix_mind.voice_asks.is_empty(), "nor is a companion's line an ask for another")
	# A line naming no one: a player's words are their own companion's first;
	# another companion answers only if named.
	pip_mind.voice_asks.clear()
	_main._chat_tick.clear()
	_main._player_said(host, "Anyone see a way out?")
	var open_text := Companion.render(pip_mind.voice_asks.back()["messages"]) if not pip_mind.voice_asks.is_empty() else ""
	_check("naming no one" in open_text and "it is open to anyone" in open_text,
		"a line naming no one: Pip, whose player said it, is asked, told it is open to anyone")
	_check(nix_mind.voice_asks.is_empty() and "%s: Anyone see a way out?" % Net.player_name in Companion.render(nix.voice_messages()),
		"Nix hears it, but is not asked: it was not his player's, and did not name him")
	_main._chat_tick.clear()
	_main._player_said(host, "%s, can you see a way out?" % nix.label)
	_check(not nix_mind.voice_asks.is_empty(), "named, Nix is asked")
	# The fallen hear, but cannot speak.
	World.damage(bo, 999)
	World.damage(bo, bo.hp, null, &"bled")  # Downed first (decision 587): Bleed Out is the death.
	_check(_player(BO) == null and BO in _main.hearers(host.tile), "Bo, fallen, still hears what is said near where he fell")
	for pet in [pip, nix]:
		pet.mind = ScriptedMind.new()


# --- Helpers ---------------------------------------------------------------------

## Decision 661: a player arriving by travel, and the companion with them, is
## sheltered (no harm of any kind, no push, stun or knock-down) till their
## client's view_ready for that zone, an act of theirs, or 60 ticks; talk keeps
## it; a crossing inside the cooldown gets spawn grace alone.
func _test_arrival_shelter() -> void:
	print("
== an arrival is sheltered till its view is built (decision 661) ==")
	_main._sheltered_at.clear()
	_check(_main.travel(BO, "test_room", "from_sample"), "Bo goes to the test room")
	var bo := _player(BO)
	var pet: Companion = _main._companions.get(BO_ID)
	var was := World.enter_named("test_room")
	_check(World.is_sheltered(bo) and bo.protected, "Bo arrives sheltered, and protected (drawn faded)")
	_check(pet != null and World.is_sheltered(pet), "his companion with him")
	var hp := bo.hp
	World.damage(bo, 5, _player(Net.local_id), &"attack")
	World.damage(bo, 5, null, &"fire")
	World.damage(pet, 5, null, &"shot")
	_check(bo.hp == hp and pet.hp == pet.max_hp, "a blow (a player's too), fire and a shot land on neither (%d/%d, %d)" % [bo.hp, hp, pet.hp])
	World._stun_for(bo, 10)
	World.knock_down(bo, null, 10)
	_check(not World.is_stunned(bo) and bo.down_until <= World.tick, "not stunned, not knocked down")
	var at := bo.tile
	World._push(pet, bo, Vector2(1, 0), 20.0)
	World._push(pet, bo, Vector2(0, 1), 20.0)
	_check(bo.tile == at, "a push moves him nowhere (%s, %s)" % [bo.tile, at])
	var host := _player(Net.local_id)
	var host_at := host.tile
	var met: Array[Dictionary] = []
	for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if met.is_empty() and World.is_walkable(at - way * 2) and World.get_entity_at(at - way * 2) == null 				and World.get_entity_at(at - way) == null and World.is_walkable(at - way):
			World._relocate(host, at - way * 2)
			met = World._push(pet, host, Vector2(way), 4.0)
	_check(met.size() == 1 and str(met[0]["stopped_by"]).ends_with("(sheltered)") and int(met[0]["impact"]) > 0 and bo.tile == at,
		"a body knocked into him stops as at a wall, its hurt a wall's, and nothing goes on (%s)" % [met])
	World._relocate(host, host_at)
	World.afflict(bo, "bleed", 50, 5, 2)
	_check(not bo.ailments.has("bleed"), "no ailment takes hold")
	var stepped := false
	for i in 4:
		World.step()
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not stepped and World.try_move(pet, way):
				stepped = true
	_check(stepped and World.is_sheltered(pet), "her own step keeps hers (stepped %s)" % stepped)
	_main._on_command(bo, "say", {"text": ""})
	_check(World.is_sheltered(bo), "talk keeps his")
	_main._on_command(bo, "view_ready", {"zone": "sample"})
	_check(World.is_sheltered(bo), "a view_ready for the zone he left does nothing")
	_main._on_command(bo, "view_ready", {"zone": "test_room"})
	_check(not World.is_sheltered(bo) and bo.protected and bo.protected_until_tick == World.tick + _main.SPAWN_GRACE_TICKS,
		"his view built: the shelter over, spawn grace from now")
	_check(not World.is_sheltered(pet) and pet.protected, "hers too, into spawn grace")
	World.damage(bo, 5, null, &"attack")
	_check(bo.hp == hp - 5, "a blow lands now (%d)" % bo.hp)
	World.enter(was)

	_check(_main.travel(BO, "sample") and _main.travel(BO, "test_room", "from_sample"), "Bo crosses there and back")
	bo = _player(BO)
	_check(not World.is_sheltered(bo) and bo.protected, "inside the cooldown: spawn grace alone")
	# 661 amended (2): the grace of a crossing inside the cooldown waits on the lift, to the shelter's bound.
	var cool_was := World.enter_named(bo.zone)
	_check(bo.protected_until_tick == World.tick + _main.ARRIVAL_SHELTER_TICKS + _main.SPAWN_GRACE_TICKS, "held till his card lifts, at most the shelter's bound and the grace (%d)" % (_main.ARRIVAL_SHELTER_TICKS + _main.SPAWN_GRACE_TICKS))
	for i in 45:
		World.step()
	_check(bo.protected, "45 ticks on with no lift, still in grace")
	_main._on_command(bo, "view_ready", {"zone": bo.zone})
	_check(not World.is_sheltered(bo) and bo.protected and bo.protected_until_tick == World.tick + _main.SPAWN_GRACE_TICKS, "the lift: %d ticks from now" % _main.SPAWN_GRACE_TICKS)
	World.enter(cool_was)

	_main._sheltered_at.clear()
	_main.travel(BO, "sample")
	bo = _player(BO)
	was = World.enter_named("sample")
	_check(World.is_sheltered(bo), "past the cooldown, sheltered again")
	World.enter(was)
	for i in _main.ARRIVAL_SHELTER_TICKS + 1:
		World.step()
	_check(not World.is_sheltered(bo) and not bo.sheltered and not bo.protected, "%d ticks end it with no view_ready" % _main.ARRIVAL_SHELTER_TICKS)

	for act: String in ["use", "search", "step"]:
		_main._sheltered_at.clear()
		_main.travel(BO, "test_room" if bo.zone == "sample" else "sample", "from_sample" if bo.zone == "sample" else "")
		bo = _player(BO)
		pet = _main._companions.get(BO_ID)
		was = World.enter_named(bo.zone)
		var sheltered := World.is_sheltered(bo) and World.is_sheltered(pet)
		if act == "step":
			for i in 4:
				World.step()
				for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if World.is_sheltered(bo) and World.try_move(bo, way):
						break
		else:
			_main._on_command(bo, act, {"slot": 0, "target": ""})
		_check(sheltered and not World.is_sheltered(bo) and not bo.protected and not World.is_sheltered(pet),
			"%s ends his shelter at once, and hers" % act)
		World.step()
		_check(not pet.sheltered and not pet.protected, "hers cleared on the next tick (%s)" % act)
		World.enter(was)


## 548 amended (3) (playtest's look_drhall_c: the draugr asked a player at
## his Hall's rim, 19 off, and nobody heard it, HEARING_RANGE being 10): his
## unasked lines reach every player standing in his Hall, as well as anyone in
## ordinary earshot; a player outside it and out of earshot hears nothing. A
## companion in the Hall overhears it, so she knows what her player was asked.
func _test_hall_voice() -> void:
	print("
== 548 amended (3): the draugr's lines carry the length of his Hall ==")
	_main.travel(BO, "test_room")
	var host := _player(Net.local_id)
	var bo := _player(BO)
	var host_pet: Companion = _main._companions.get(Net.player_id)
	var bo_pet: Companion = _main._companions.get(BO_ID)
	_check(host != null and bo != null and World.zone.name == "test_room", "(both players in the test room)")
	if host == null or bo == null:
		return
	# His seat, a rim 15 or more off, his Hall the rect round both; outside it, a cell out of his earshot.
	var floor: Array = _main._terrain["floor"]
	var seat := Vector2i(-1, -1)
	var rim := Vector2i(-1, -1)
	for a: Vector2i in floor:
		if not World.is_free(a):
			continue
		for b: Vector2i in floor:
			if World.is_free(b) and a.y == b.y and b.x - a.x >= 15 and b.x - a.x <= 20:
				seat = a
				rim = b
				break
		if seat.x >= 0:
			break
	var hall := Rect2i(seat - Vector2i(0, 1), Vector2i(rim.x - seat.x + 1, 3))
	var outside := Vector2i(-1, -1)
	for c: Vector2i in floor:
		if World.is_free(c) and not hall.has_point(c) and World.distance(c, seat) > _main.HEARING_RANGE + 2:
			outside = c
			break
	_check(seat.x >= 0 and outside.x >= 0, "(a seat %s, a rim %s %d off, and a cell outside his Hall %s)" % [seat, rim, World.distance(seat, rim), outside])
	if seat.x < 0 or outside.x < 0:
		return
	var spec := Level._spec_for("monster_draugr", Level.MONSTER_TYPES)
	spec["name"] = "HallDraugr"
	spec["tile"] = seat
	var draugr := _main._spawn(spec) as Draugr
	_check(draugr != null, "(a draugr seated at %s)" % [seat])
	if draugr == null:
		return
	draugr.acts = false
	draugr._room = hall
	World._relocate(host, rim)
	World._relocate(bo, outside)
	if host_pet != null:
		World._relocate(host_pet, _main._nearest_free(rim - Vector2i(1, 0)))
	if bo_pet != null:
		World._relocate(bo_pet, _main._nearest_free(outside))
	var heard: Array[Dictionary] = []
	var listen := func(kind: String, data: Dictionary) -> void: heard.append({"kind": kind, "data": data})
	Net.message_received.connect(listen)
	var asked := Draugr.ASKED % World.shown_name(host)
	draugr.said.emit(asked)
	var speech := _kinds(heard, "speech")
	_check(World.distance(host.tile, seat) > _main.HEARING_RANGE and speech.size() == 1 and speech[0]["text"] == asked
			and speech[0]["entity"] == String(draugr.get_path()),
			"at his Hall's rim, %d off (earshot %d): she hears him ask (%s)" % [World.distance(host.tile, seat), _main.HEARING_RANGE, speech])
	# Her plate's name, her label (548 amended (2)), never her node's "Player<n>".
	_check(not host.label.is_empty() and host.label != String(host.name) and host.label in asked and not String(host.name) in asked,
			"named as her plate shows (%s), not her node (%s): %s" % [host.label, host.name, asked])
	var hall_peers: Array[int] = _main.hall_peers(draugr)
	_check(Net.local_id in hall_peers and BO not in hall_peers and BO not in _main.hearers(seat),
			"Bo, outside his Hall and %d off: not given it (%s)" % [World.distance(bo.tile, seat), hall_peers])
	_check(host_pet == null or _heard(host_pet, asked), "her companion beside her in the Hall overhears it")
	_check(bo_pet == null or not _heard(bo_pet, asked), "Bo's, outside it and out of earshot, does not")
	heard.clear()
	draugr.said.emit(Draugr.REFUSED)
	speech = _kinds(heard, "speech")
	_check(speech.size() == 1 and speech[0]["text"] == Draugr.REFUSED, "her refusal answered: \"%s\" reaches her at the rim (%s)" % [Draugr.REFUSED, speech])
	heard.clear()
	World._relocate(host, _main._nearest_free(outside))
	draugr.said.emit(Draugr.RESPECT)
	_check(_kinds(heard, "speech").is_empty() and Net.local_id not in _main.hall_peers(draugr),
			"she steps out of his Hall, out of earshot: she hears nothing (%s)" % [_kinds(heard, "speech")])
	Net.message_received.disconnect(listen)
	World.despawn(draugr)


func _kinds(heard: Array[Dictionary], kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for message in heard:
		if message["kind"] == kind:
			out.append(message["data"])
	return out


func _logged(log: PartyLog, text: String) -> bool:
	return log != null and text in "\n".join(log.last(40))


func _heard(pet: Companion, text: String) -> bool:
	if pet == null:
		return false
	for heard: Dictionary in pet._heard:
		if text in str(heard["text"]):
			return true
	return false

## [param peer]'s player wherever it is.
func _player(peer: int) -> Player:
	var player: Player = _main._players.get(peer)
	return player if is_instance_valid(player) and player.spawned else null


## A mind that answers at once with what it is set to, keeping its asks.
class StubMind:
	extends CompanionMind

	var voice_asks: Array[Dictionary] = []
	var voice_answer := {"say": "", "stance": ""}

	func _init() -> void:
		kind = "stub"

	func stance(_ask: Dictionary) -> Dictionary:
		return {"stance": "GUARD"}

	func voice(ask: Dictionary) -> Dictionary:
		voice_asks.append(ask)
		return OllamaMind.parse_voice(str(voice_answer["say"]) + ("\n[STANCE: %s]" % voice_answer["stance"] if voice_answer["stance"] != "" else ""))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
