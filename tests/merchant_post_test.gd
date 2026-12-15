extends Node
## The store's merchant behind his shop counter (853 amended (22), TASK 73): Umbrage booted fresh and then again from
## its own save, each set to 09:00 with a player at the counter's front. Within WITHIN game minutes he stands on the
## cell behind the counter (its cell less its facing) and keeps to it, facing it, in at least SHARE of the samples to
## 11:00 (before: he strolled the 3x3 Main._open_work gave him, 2 off the counter, 0 of 121 samples on it, fresh or
## restored). The cell taken, he keeps to his 3x3 as before. A click on him from the counter's front opens the shop's
## window with nothing refused, as Rolf's across his stall; off hours he goes home.

const TOWN := "wilds/store"
const HOUR := 2250
const MINUTE := 37
const AT := 9.0
const UNTIL := 11.0
const WITHIN := 10
const SHARE := 0.9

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
	var behind: Vector2i = counter.tile - counter.facing
	World._relocate(player, _main._nearest_free(counter.tile + counter.facing))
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
			row["facing"] += 1 if body.facing == counter.facing else 0
			if int(row["first"]) < 0:
				row["first"] = minute)
	var cells: Array = (row["cells"] as Dictionary).keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(row["cells"][a]) > int(row["cells"][b]))
	var samples := int(row["samples"])
	print("  %s: counter %s facing %s, behind it %s; %d samples, on it %d (first at minute %d), facing the counter there %d; cells %s" % [
		tag, counter.tile, counter.facing, behind, samples, row["on"], row["first"], row["facing"], cells.slice(0, 4)])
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
	var behind: Vector2i = counter.tile - counter.facing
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
	var behind: Vector2i = counter.tile - counter.facing
	var front: Vector2i = counter.tile + counter.facing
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
	World._relocate(player, _main._nearest_free(front + 4 * counter.facing))  # Out of his reach: the click's address (560) ends.


## Off hours (19:00 on: his home and the night's inn spells, Townsfolk.night_at) he leaves the counter: no work, never on
## its cell, and an hour in, well off it.
func _home() -> void:
	var counter := _counter()
	if counter == null:
		_check(false, "home: the counter")
		return
	var behind: Vector2i = counter.tile - counter.facing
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
