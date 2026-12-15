extends Node
## The store's merchant behind his shop counter (853 amended (22), TASK 73): Umbrage booted fresh and then again from
## its own save, each set to 09:00 with a player at the counter's front. Within WITHIN game minutes he stands on the
## cell behind the counter (its cell less its facing) and keeps to it, facing it, in at least SHARE of the samples to
## 11:00 (before: he strolled the 3x3 Main._open_work gave him, 2 off the counter, 0 of 121 samples on it, fresh or
## restored). The cell taken, he keeps to his 3x3 as before. A click on him from the counter's front opens the shop's
## window with nothing refused, as Rolf's across his stall; off hours he goes home. 853 amended (23): the counter laid
## each other way, he stands behind it as laid (its level "facing", spawn_spec's "art_facing"), facing it; the cell
## taken after he picked it by one that is no resident, he strolls his 3x3 after a wait and comes back once it is free;
## held at his pick and freed, he is on it within minutes, not at his next stroll.

const TOWN := "wilds/store"
const HOUR := 2250
const MINUTE := 37
const AT := 9.0
const UNTIL := 11.0
const WITHIN := 10
const SHARE := 0.9
const LAID_WITHIN := 10
const HELD_FROM := 15
const FREED_WITHIN := 5

var _main: Node
var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	World.set_process(false)
	var ports := preload("res://tests/test_ports.gd")
	Net.port = ports.of(18014)
	Net.companions = false
	Net.map_name = "wilds"
	Net.lawspeaker = "off"
	Net.state_path = ports.scratch_path("merchant_post_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	await _boot()
	print("== 853 amended (22): the store's merchant behind his counter, a fresh world ==")
	await _at_counter("fresh")
	_main._save_state()
	remove_child(_main)
	_main.free()
	World.clear_zones()
	await get_tree().process_frame
	await _boot()
	print("== the same world restored by a second boot ==")
	await _at_counter("restored")
	DayNight.set_hour(14.0)  # The afternoon's work spell (13:00 to 18:00): the rows below in it, clear of the noon inn.
	await _minutes(20, func(_minute: int) -> void: pass)
	await _taken()
	await _click()
	await _laid_ways()
	await _held()
	await _held_at_pick()
	await _home()
	remove_child(_main)
	_main.free()
	World.clear_zones()
	DirAccess.remove_absolute(Net.state_path)
	Net.state_path = ""
	print("RESULT: %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _boot() -> void:
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame


func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			return entity
	return null


func _counter() -> GridEntity:
	for entity in World.get_entities():
		if entity is Chest and (entity as Chest).shop and entity.spawned and World.shop_place(entity) == TOWN:
			return entity
	return null


func _merchant() -> Resident:
	for entity in World.townsfolk():
		if entity is Resident and entity.spawned and (entity as Resident).trade == "merchant" and (entity as Resident).town == TOWN:
			return entity
	return null


## Steps [param minutes] game minutes, [param each] called at every one.
func _minutes(minutes: int, each: Callable) -> void:
	for s in minutes * MINUTE:
		World.step()
		if s % MINUTE == 0:
			each.call(s / MINUTE)
		if s % HOUR == 0:
			await get_tree().process_frame


func _at_counter(tag: String) -> void:
	var counter := _counter()
	var player := _player()
	if counter == null or player == null:
		_check(false, "%s: Umbrage's shop counter and a player (%s, %s)" % [tag, counter, player])
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	World._relocate(player, _main._nearest_free(counter.tile + _main.laid_facing(counter)))
	DayNight.set_hour(AT)
	var row := {"first": -1, "samples": 0, "on": 0, "facing": 0, "cells": {}}
	await _minutes(int((UNTIL - AT) * 60.0), func(minute: int) -> void:
		var body := _merchant()
		if body == null:
			return
		row["samples"] += 1
		row["cells"][body.tile] = int(row["cells"].get(body.tile, 0)) + 1
		if body.tile == behind:
			row["on"] += 1
			row["facing"] += 1 if body.facing == _main.laid_facing(counter) else 0
			if int(row["first"]) < 0:
				row["first"] = minute)
	var cells: Array = (row["cells"] as Dictionary).keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(row["cells"][a]) > int(row["cells"][b]))
	var samples := int(row["samples"])
	print("  %s: counter %s facing %s, behind it %s; %d samples, on it %d (first at minute %d), facing the counter there %d; cells %s" % [
		tag, counter.tile, _main.laid_facing(counter), behind, samples, row["on"], row["first"], row["facing"], cells.slice(0, 4)])
	_check(samples >= int((UNTIL - AT) * 60.0) - 2, "%s: the merchant is in the town to be read (%d samples)" % [tag, samples])
	_check(int(row["first"]) >= 0 and int(row["first"]) <= WITHIN,
		"%s: within %d game minutes of %02d:00 he stands behind the counter at %s (first at minute %d)" % [tag, WITHIN, int(AT), behind, row["first"]])
	_check(samples > 0 and float(row["on"]) >= SHARE * samples,
		"%s: there in at least %d%% of the samples to %02d:00 (%d of %d)" % [tag, int(SHARE * 100), int(UNTIL), row["on"], samples])
	_check(int(row["on"]) > 0 and float(row["facing"]) >= SHARE * float(row["on"]),
		"%s: facing the counter there (%d of %d)" % [tag, row["facing"], row["on"]])


## The cell behind the counter taken (the player on it): he keeps to his work's 3x3, never on it, as before.
func _taken() -> void:
	var counter := _counter()
	var player := _player()
	var body := _merchant()
	if counter == null or player == null or body == null:
		_check(false, "the taken cell: a counter, a player and the merchant")
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	var work: Rect2i = body.places.get("work", Rect2i())
	World._relocate(body, _main._nearest_free(work.get_center()))
	World._relocate(player, behind)
	body._pick_goal()
	var seen := {"on": 0, "in_work": 0, "samples": 0}
	await _minutes(20, func(_minute: int) -> void:
		seen["samples"] += 1
		seen["on"] += 1 if body.tile == behind else 0
		seen["in_work"] += 1 if work.has_point(body.tile) else 0)
	_check(player.tile == behind and int(seen["on"]) == 0 and int(seen["in_work"]) >= int(seen["samples"]) - 2,
		"the cell behind the counter taken (the player on %s): he keeps to his work %s (in it %d of %d samples, on the cell %d)" % [
			player.tile, work, seen["in_work"], seen["samples"], seen["on"]])


## A click on him from the counter's front: the shop's window, nothing refused, no walk round behind the counter.
func _click() -> void:
	var counter := _counter()
	var player := _player()
	var body := _merchant()
	if counter == null or player == null or body == null:
		_check(false, "the click: a counter, a player and the merchant")
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	var front: Vector2i = counter.tile + _main.laid_facing(counter)
	World._relocate(player, front)
	await _minutes(40, func(_minute: int) -> void: pass)  # At his next stroll (Resident.STROLL_TICKS and its spread).
	_check(body.tile == behind, "the cell given back: he is behind the counter again within 40 game minutes (%s)" % [body.tile])
	var window: BarterPanel = _main.barter_panel
	if window == null or _main._local_player() != player:
		_check(false, "a window and this scene's player as the local one (%s)" % [window])
		return
	window.close()
	_main.barter_data = {}
	_main._talk_to(player, body)
	for i in 3:
		await get_tree().process_frame
	_check(window.is_open() and window.with == counter and str(_main.barter_data.get("why", "?")) == "" and player.tile == front
		and (_main._free["path"] as Array).is_empty(),
		"a click on him from the counter's front %s: the shop's window open on its counter (%s), nothing refused (why \"%s\"), no walk (at %s)" % [
			front, window.with, _main.barter_data.get("why", "?"), player.tile])
	window.close()
	World._relocate(player, _main._nearest_free(front + 4 * _main.laid_facing(counter)))  # Out of his reach: the click's address (560) ends.


## The counter laid each other way (853 amended (23)): its level "facing" is the thing's spawn_spec "art_facing", never
## its own facing, which stays (0, 1). For each, Main._behind_shop_counter gives the cell behind it as laid, facing the
## counter, and within LAID_WITHIN game minutes of his places' next sync he stands there facing it (before: the cell
## north of it whichever way it was laid). Umbrage's own, laid (0, 1), is set back after.
func _laid_ways() -> void:
	var counter := _counter()
	var body := _merchant()
	if counter == null or body == null:
		_check(false, "the laid ways: a counter and the merchant")
		return
	var key := str(World.holdings.place(TOWN).get("key", ""))
	var was: Variant = counter.spawn_spec.get("art_facing")
	for laid: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		counter.spawn_spec["art_facing"] = laid
		var behind: Vector2i = counter.tile - laid
		var given: Dictionary = _main._behind_shop_counter(TOWN, key)
		_check(given.get("cell") == behind and given.get("face") == counter.tile,
			"the counter laid facing %s: the spot behind it %s, facing it (given %s facing %s)" % [laid, behind, given.get("cell"), given.get("face")])
		var seen := {"first": -1}
		await _minutes(LAID_WITHIN, func(minute: int) -> void:
			if int(seen["first"]) < 0 and body.tile == behind and body.facing == laid:
				seen["first"] = minute)
		_check(int(seen["first"]) >= 0, "laid facing %s: he stands on %s facing it within %d game minutes (at %s facing %s)" % [
			laid, behind, LAID_WITHIN, body.tile, body.facing])
	if was == null:
		counter.spawn_spec.erase("art_facing")
	else:
		counter.spawn_spec["art_facing"] = was
	await _minutes(2, func(_minute: int) -> void: pass)  # His places synced to Umbrage's own counter again.

## The cell behind the counter taken AFTER he picked it, by one that is no resident (853 amended (23); the seeded
## world's joined run had him beside it, at (193, 194), an hour): he waits BESIDE_WAIT_TICKS, then gives it up and
## strolls his work's 3x3 (from minute HELD_FROM no sample waiting beside it, two cells or more stood on); the
## cell freed, he is back on it within 40 game minutes, at a later stroll (before: he stood beside it the hour).
func _held() -> void:
	var counter := _counter()
	var player := _player()
	var body := _merchant()
	if counter == null or player == null or body == null:
		_check(false, "the held cell: a counter, a player and the merchant")
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	var work: Rect2i = body.places.get("work", Rect2i())
	World._relocate(body, _main._nearest_free(work.position))
	body._pick_goal()
	var picked: Vector2i = body._goal
	World._relocate(player, behind)
	var seen := {"waiting": 0, "in_work": 0, "samples": 0, "cells": {}}
	await _minutes(60, func(minute: int) -> void:
		if minute < HELD_FROM:
			return
		seen["samples"] += 1
		seen["waiting"] += 1 if body._goal == behind and World.distance(body.tile, behind) == 1 else 0
		seen["in_work"] += 1 if work.has_point(body.tile) else 0
		seen["cells"][body.tile] = true)
	_check(picked == behind and player.tile == behind and int(seen["waiting"]) == 0 and (seen["cells"] as Dictionary).size() >= 2
		and int(seen["in_work"]) >= int(seen["samples"]) - 2,
		"the cell %s taken after he picked it (picked %s; the player on %s): from minute %d he strolls his work %s, not beside it (waiting %d of %d samples; in his work %d; cells %s)" % [
			behind, picked, player.tile, HELD_FROM, work, seen["waiting"], seen["samples"], seen["in_work"], (seen["cells"] as Dictionary).keys()])
	World._relocate(player, _main._nearest_free(counter.tile + 6 * _main.laid_facing(counter)))
	var back := {"first": -1}
	await _minutes(40, func(minute: int) -> void:
		if int(back["first"]) < 0 and body.tile == behind:
			back["first"] = minute)
	_check(int(back["first"]) >= 0, "the cell freed: he is back on it within 40 game minutes (minute %d, at %s)" % [back["first"], body.tile])

## The cell held AT his pick and freed a game minute later (853 amended (23); the seeded world's probe: a visitor spawned
## on it in his sync, and he kept to his 3x3 till his next stroll, 16 game minutes): he looks again each
## SPOT_RETRY_TICKS and is on it within FREED_WITHIN game minutes of its freeing (before: at his next stroll, 12 or more).
func _held_at_pick() -> void:
	var counter := _counter()
	var player := _player()
	var body := _merchant()
	if counter == null or player == null or body == null:
		_check(false, "held at his pick: a counter, a player and the merchant")
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	var work: Rect2i = body.places.get("work", Rect2i())
	World._relocate(body, _main._nearest_free(work.position))
	World._relocate(player, behind)
	body._pick_goal()
	var picked: Vector2i = body._goal
	await _minutes(1, func(_minute: int) -> void: pass)
	World._relocate(player, _main._nearest_free(counter.tile + 6 * _main.laid_facing(counter)))
	var back := {"first": -1}
	await _minutes(FREED_WITHIN, func(minute: int) -> void:
		if int(back["first"]) < 0 and body.tile == behind:
			back["first"] = minute)
	_check(picked != behind and int(back["first"]) >= 0,
		"the cell %s held at his pick (picked %s instead), freed a game minute on: he is on it within %d game minutes (minute %d, at %s)" % [
			behind, picked, FREED_WITHIN, back["first"], body.tile])


## Off hours (19:00 on: his home and the night's inn spells, Townsfolk.night_at) he leaves the counter: no work, never on
## its cell, and an hour in, well off it.
func _home() -> void:
	var counter := _counter()
	if counter == null:
		_check(false, "home: the counter")
		return
	var behind: Vector2i = counter.tile - _main.laid_facing(counter)
	DayNight.set_hour(19.5)
	var seen := {"work": 0, "on": 0, "samples": 0, "doings": {}}
	await _minutes(60, func(minute: int) -> void:
		var body := _merchant()
		if body == null or minute == 0:
			return  # The clock just moved: a step later he has not yet left.
		seen["samples"] += 1
		seen["work"] += 1 if body.doing == Resident.Doing.WORK else 0
		seen["on"] += 1 if body.tile == behind else 0
		var doing := str(Resident.Doing.keys()[body.doing])
		seen["doings"][doing] = int(seen["doings"].get(doing, 0)) + 1)
	var body := _merchant()  # None in the town's bodies while he is inside the shell inn (Main._inn_town_side): off the counter too.
	var at: Vector2i = body.tile if body != null else Vector2i(-1, -1)
	_check(int(seen["work"]) == 0 and int(seen["on"]) == 0 and (body == null or World.distance(at, counter.tile) > 3),
		"19:30 to 20:30 off the counter: no work (%d), never on its cell (%d), at 20:30 %s (doings %s in %d samples he had a body)" % [
			seen["work"], seen["on"], ("at %s, %d off it" % [at, World.distance(at, counter.tile)]) if body != null else "indoors", seen["doings"], seen["samples"]])


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1
