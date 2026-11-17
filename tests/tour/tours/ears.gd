extends RefCounted
## Umbrage by ear (sound): sh tools/tour.sh ears
## The town walked as a player walks it, with the 3D view on the headless
## client so its sound runs: every quarter second each sound player the view
## holds is logged (stream, slot, bus, volume, position), and every one-shot
## played, to ears.jsonl beside the report: the joined log a sound bullet is
## read on (the coordinator, 11-14). The Music bus is muted: the town's
## sounds, not its music. Master is recorded too (ears.wav) where the audio
## driver mixes. It writes nothing under user:// (tools/tour.sh runs it under
## its own APPDATA, build/tours/ears/appdata).
##
## The legs: noon's walk; the work leg (the town's store given wood by the
## console, so its carpenter takes up its first build, economy's word, 11-14:
## stood beside the first worker sawing, hammering, chopping or hoeing, two
## cells off, six, and twenty for far work); a dropped link and the
## reconnect, still by day in the town (the arrival not played again); away
## out of every town's reach for the arrival's 180 s and back once 600 s
## have passed since the last (a second arrival, 578 amended (4)); the
## night's walk.
##
## Each snapshot line: t, cell, zone, rtt (Net.rtt_ms), frame_ms (the
## longest frame since the last line), players [{id, path, slot, bus, db,
## on, pos, pitch, len, at}], folk [[name, x, y, activity, trade]] (within 16
## cells, or 45 for one at a work with a sound). A one-shot line: t, frame,
## cell, played [slot, file, bus]. A mark line: t, cell, mark. A telegraph
## line (955): t, frame, telegraph (its kind), id, source, red (the cells it
## will strike), on_me, from_tick, lands_tick, cell; logged after the sounds
## its own call played; and at its end t, frame, telegraph_over, landed.

const DAY := 12
const NIGHT := 23
## The square by its fire, the town's east, the temple's side, the west huts, the east, the south, the store,
## and the square again: its first stand falls in the arrival's first 22 s, when the chatter is held
## (Ambience TOWN_DAY "chatter_after_s"). The town's east is the street at (210, 203): (212, 205), its
## spot until 754 amended (9), lies inside a hut (rect (210, 204) 3x3), and the walk went in by its door.
const SPOTS := [Vector2i(194, 211), Vector2i(210, 203), Vector2i(219, 195), Vector2i(196, 190), Vector2i(228, 214),
	Vector2i(204, 216), Vector2i(212, 218), Vector2i(194, 211)]
const NIGHT_SPOTS := [Vector2i(194, 211), Vector2i(210, 203)]
const SQUARE := Vector2i(194, 211)
const STAND := 20.0
## Away: how far out to look for a cell out of every town's reach, the
## margin past it, and the stand there (the arrival's 180 s and a little).
const AWAY_LOOK := 70
const AWAY_MARGIN := 4
const AWAY_STAND := 190.0
const SNAP := 0.25
## The works with a stroke of their own (Client3D.STROKE_SLOTS, 804 amended (22)).
const WORK_WORDS: Array[String] = ["chop", "saw", "hammer", "hoe"]
## The work leg: how long to wait for a worker, and the stands' distances.
const WORK_WAIT := 240.0
const WORK_STANDS: Array[int] = [2, 6, 20]
## The town leg (EARS_ONLY=town, 939: the woods past the houses, the town
## through a roof): by the console's move, noon and 23:00, stood TOWN_STAND
## seconds each at the square, the east street, the temple's side, the west
## huts, a cell on the town's edge (its weight near a half), one well
## outside every town's reach, inside a hut (rect (210, 204)), inside a
## house (building.house, rect (214, 194)) and in the Mughouse's common
## room; first a wait out of the arrival. At noon, last, a walk from the
## square out past the last buildings to that cell outside, logged as it
## goes (the forest rising as the town falls behind). For about a second
## after each console move the Ambience bus's muffled twin can show (both
## before and after 939): the move's, not the place's; a walk meets none.
const TOWN_CELLS: Array[Vector2i] = [Vector2i(194, 211), Vector2i(210, 203), Vector2i(219, 195), Vector2i(196, 190)]
const IN_HUT := Vector2i(212, 205)
const IN_HOUSE := Vector2i(215, 196)
const IN_MUGHOUSE := Vector2i(6, 8)
const TOWN_STAND := 20.0
const ARRIVAL_WAIT := 40.0
## The people leg (EARS_ONLY=people, 940: a town's people at rest heard now
## and then): first a wait out of the arrival; at noon the square
## PEOPLE_STAND seconds, then two cells off the first worker at a stroked
## work as long, then CROWD_STAND seconds at the open cell near the square
## with the most people at rest within Client3D.PEOPLE_REACH (the square at
## noon held one, 11-15); at 23:00 the square, then two cells off the first
## sleeper.
## Each one-shot's line names the person nearest where it played (src:
## name, activity, cells from the listener).
const PEOPLE_STAND := 60.0
const CROWD_STAND := 120.0
## The sick leg (EARS_ONLY=sick, 940 amended: the sick cough): at noon, a
## cell beside the first resident whose ailing is set, once abed, SICK_STAND
## seconds, then the same beside them at 23:00. Needs a server where someone
## is sick: economy's local recipe, levels/townsfolk.json "sick" "chance" 1.0
## in a scratch checkout, never committed (the first at a town's first tick).
const SICK_STAND := 120.0
const SICK_STILL := 6.0
const CROWD_LOOK := 16
## The Mughouse's floor (920): beside the fire, a hearth sit's cell, the
## room's middle, a far table's seat, the counter's guest side.
const HEARTH_STANDS: Array[Vector2i] = [Vector2i(1, 6), Vector2i(2, 8), Vector2i(6, 8), Vector2i(10, 11), Vector2i(9, 4)]
## In the street before the Mughouse's door (its links at (173, 213), (174, 213)).
const OUTSIDE_MUGHOUSE := Vector2i(174, 215)
## The fire leg (EARS_ONLY=fire, 967: the square's fire against the town's
## chatter): moved to FIRE_STAND_CELL, two cells off the square's fire
## (194, 211), the arrival waited out there, then FIRE_STAND seconds at noon
## and at 23:00, each stand's mark naming the fire's takes then playing.
const FIRE_STAND_CELL := Vector2i(192, 213)
const FIRE_STAND := 90.0
## The night leg (EARS_ONLY=night, 970: the town's night bed against its
## day): the square by its fire and the east street (210, 203), each
## NIGHT_STAND seconds at noon, then at 23:00.
const NIGHT_STANDS: Array[Vector2i] = [Vector2i(192, 213), Vector2i(208, 204)]
const NIGHT_STAND := 60.0
## The forest leg (EARS_ONLY=forest, worst 1: the forest by day dealt, its
## birds and gusts): at noon FOREST_STAND seconds at FOREST_CELL on the road
## south, out of every town's reach, then as long in the forest's own level
## at the nearest open cell under canopy (World.fields.canopy_at at least
## CANOPY_STAND_COVER) within FOREST_LOOK cells of where it is put; each
## stand marked with its canopy and town.
const FOREST_CELL := Vector2i(205, 237)
const FOREST_STAND := 223.0
const CANOPY_STAND_COVER := 0.6
const FOREST_LOOK := 40
## The camps leg (EARS_ONLY=camps, 974: the camps heard from the road): in
## the forest by day, at east_bandit_camp's fire (CAMP), CAMP_STANDS cells off
## on its open side (it faces east), the far one out of the forest calls' hush;
## then CAMP_WAKE_AT off (the server's nearest walkable), inside the bandits'
## sight, until they wake and the murmur falls silent; away past their leash
## until every bandit drawn is IDLE CAMP_SETTLED s, then back at CAMP_REST_AT
## while it returns, and the far stand again (the calls back); at 23:00 CAMP_NIGHT_AT
## off. Each second the camp's murmur (Ambience.camp_wake's share) and its
## holders' alerts are logged ("camp" lines).
const CAMP := Vector2i(191, 90)
const CAMP_STANDS: Array[int] = [25, 12, 8]
const CAMP_FAR_STAND := 90.0
const CAMP_STAND := 60.0
const CAMP_WAKE_AT := 2
const CAMP_WOKEN_STAND := 40.0
const CAMP_AWAY_AT := 25
const CAMP_SETTLE := 120.0
const CAMP_SETTLED := 15.0
const CAMP_REST_AT := 12
const CAMP_REST_STAND := 60.0
const CAMP_NIGHT_AT := 8
const FOLK_NEAR := 16
const FOLK_WORKING := 45

var _bot: Node
var _file: FileAccess
var _t0 := 0
var _since := 0.0
var _played_at := 0
## 940: the idle-people sounds Client3D._idle_people has made (its
## _people_at), and the sounds the listener was too far to hear (sfx.unheard),
## so a shifted foot (a footstep slot) reads apart from a walking step.
var _people_seen := {}
var _unheard_at := 0
var _record: AudioEffectRecord
## The longest frame since the last snapshot, and the longest before the walk with when it ended (ms since boot).
var _frame_ms := 0.0
var _worst_ms := 0.0
var _worst_at := 0
var _view_ms := -1


## As the client boots (tour.gd): the 3D view a real client makes at boot,
## so the join's own rebuild builds the zone's room (Main._load_level emits
## room_built and so _on_room_built), as a player's client does.
func before_join(bot: Node) -> void:
	var main: Node = bot.main
	main.get_tree().process_frame.connect(_watch)
	if main._client3d == null:
		var began := Time.get_ticks_msec()
		main._show_3d()
		_view_ms = Time.get_ticks_msec() - began


func _watch() -> void:
	var ms: float = _bot_main_delta() * 1000.0
	_frame_ms = maxf(_frame_ms, ms)
	if _t0 == 0 and ms > _worst_ms:
		_worst_ms = ms
		_worst_at = Time.get_ticks_msec()


func _bot_main_delta() -> float:
	return Engine.get_main_loop().root.get_process_delta_time()


func run(bot: Node) -> void:
	_bot = bot
	var main: Node = bot.main
	bot.log_line("view made at boot in %d ms; the longest frame before the walk %.0f ms, ending %.1f s after boot"
			% [_view_ms, _worst_ms, _worst_at / 1000.0])
	if main._client3d == null:
		var began := Time.get_ticks_msec()
		main._show_3d()
		main._client3d.rebuild(main._terrain, main.level_centre)
		bot.log_line("no view at boot: made after joining, in %d ms" % (Time.get_ticks_msec() - began))
	var music := AudioServer.get_bus_index("Music")
	if music >= 0:
		AudioServer.set_bus_mute(music, true)
	_record = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, _record)
	_record.set_recording_active(true)
	_file = FileAccess.open(bot.out_dir.path_join("ears.jsonl"), FileAccess.WRITE)
	_t0 = Time.get_ticks_msec()
	_frame_ms = 0.0
	main.get_tree().process_frame.connect(_snap)
	main.telegraph_started.connect(_tell_logged)
	main.telegraph_ended.connect(_tell_over_logged)
	if OS.get_environment("EARS_ONLY") == "hearth":
		await _hearth_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "people":
		await _people_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "sick":
		await _sick_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "town":
		await _town_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "fire":
		await _fire_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "night":
		await _night_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "forest":
		await _forest_leg()
		_end()
		return
	if OS.get_environment("EARS_ONLY") == "camps":
		await _camps_leg()
		_end()
		return
	await bot.admin("stock wilds/store wood 30")
	await bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	await _walk(SPOTS)
	await _work_leg()
	await _relink()
	await _away_and_back()
	await bot.admin("hour %d" % NIGHT)
	_mark("hour %d" % NIGHT)
	await _walk(NIGHT_SPOTS)
	_end()


## The recording and the log closed, the walk's check made.
func _end() -> void:
	var main: Node = _bot.main
	main.get_tree().process_frame.disconnect(_snap)
	main.telegraph_started.disconnect(_tell_logged)
	main.telegraph_ended.disconnect(_tell_over_logged)
	main.get_tree().process_frame.disconnect(_watch)
	_record.set_recording_active(false)
	var got := _record.get_recording()
	if got != null:
		got.save_to_wav(_bot.out_dir.path_join("ears.wav"))
		_bot.log_line("recorded %.1f s of Master" % got.get_length())
	else:
		_bot.log_line("no recording of Master (the driver mixed nothing)")
	_file.close()
	_bot.expect(true, "the walk logged", _bot.out_dir.path_join("ears.jsonl"))


## 920's hearth in the Mughouse's common room (umbrage_tavern, its hearth
## (0, 6) heard from (1, 6)), by day and by night: standing in town first for
## the day bed's level beside it, then at the fire, a hearth sit, the room's
## middle, a far table and the counter, then out of the door in the street.
func _hearth_leg() -> void:
	await _bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	await _walk([SQUARE])
	for hour: int in [DAY, NIGHT]:
		await _bot.admin("hour %d" % hour)
		_mark("hour %d" % hour)
		await _bot.admin("zone move Tourbot umbrage_tavern")
		var inside: bool = await _bot.until(func() -> bool: return _bot.zone() == "umbrage_tavern", 30.0)
		_mark("in umbrage_tavern: %s" % inside)
		await _bot.seconds(4.0)
		for spot: Vector2i in HEARTH_STANDS:
			await _bot.admin("move Tourbot %d %d umbrage_tavern" % [spot.x, spot.y])
			await _bot.seconds(1.0)
			_mark("stand %s (%d from the hearth's floor cell)" % [_bot.cell(), maxi(absi(_bot.cell().x - 1), absi(_bot.cell().y - 6))])
			await _bot.seconds(STAND)
		await _bot.admin("zone move Tourbot wilds")
		await _bot.until(func() -> bool: return _bot.zone() == "wilds", 30.0)
		await _bot.admin("move Tourbot %d %d wilds" % [OUTSIDE_MUGHOUSE.x, OUTSIDE_MUGHOUSE.y])
		await _bot.seconds(1.0)
		_mark("outside the Mughouse %s" % [_bot.cell()])
		await _bot.seconds(STAND)


## 939's read: each stand marked with its cell, its town weight and its sky.
func _town_leg() -> void:
	var ambience: Ambience = _bot.main._client3d.ambience
	await _bot.admin("hour %d" % DAY)
	_mark("waiting out the arrival %d s" % ARRIVAL_WAIT)
	await _bot.seconds(ARRIVAL_WAIT)
	var edge := Vector2i(-1, -1)
	var away := Vector2i(-1, -1)
	for r in range(1, AWAY_LOOK):
		for cell: Vector2i in _ring(SQUARE, r):
			if not World.is_walkable(cell) or not World.fields.under_sky(cell):
				continue
			if edge.x < 0 and absf(ambience._town_nearness(cell) - 0.5) <= 0.05:
				edge = cell
			if away.x < 0 and r > int(Ambience.TOWN_FAR) and _clear_of_towns(ambience, cell):
				away = cell
		if away.x >= 0:
			break
	var stands: Array[Vector2i] = TOWN_CELLS.duplicate()
	stands.append_array([edge, away, IN_HUT, IN_HOUSE])
	for hour: int in [DAY, NIGHT]:
		await _bot.admin("hour %d" % hour)
		_mark("hour %d" % hour)
		for spot: Vector2i in stands:
			if spot.x < 0:
				_mark("no cell found for a stand")
				continue
			await _bot.admin("move Tourbot %d %d wilds" % [spot.x, spot.y])
			await _bot.seconds(1.0)
			_mark("stand %s at %s, town %.2f, under the sky %s" % [spot, _bot.cell(), ambience._town_nearness(_bot.cell()),
					World.fields.under_sky(_bot.cell())])
			await _bot.seconds(TOWN_STAND)
		await _bot.admin("zone move Tourbot umbrage_tavern")
		await _bot.until(func() -> bool: return _bot.zone() == "umbrage_tavern", 30.0)
		await _bot.admin("move Tourbot %d %d umbrage_tavern" % [IN_MUGHOUSE.x, IN_MUGHOUSE.y])
		await _bot.seconds(4.0)
		_mark("stand in the Mughouse at %s" % [_bot.cell()])
		await _bot.seconds(TOWN_STAND)
		await _bot.admin("zone move Tourbot wilds")
		await _bot.until(func() -> bool: return _bot.zone() == "wilds", 30.0)
		if hour == DAY and away.x >= 0:
			await _bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y])
			await _bot.seconds(4.0)
			_mark("walk out from %s to %s" % [_bot.cell(), away])
			await _bot.walk_to(away, 1, 120.0)
			_mark("walked out to %s, town %.2f" % [_bot.cell(), ambience._town_nearness(_bot.cell())])
			await _bot.seconds(5.0)


## 967's read: the fire and the chatter from FIRE_STAND_CELL, by day and night.
func _fire_leg() -> void:
	await _bot.admin("hour %d" % DAY)
	await _bot.admin("move Tourbot %d %d wilds" % [FIRE_STAND_CELL.x, FIRE_STAND_CELL.y])
	await _bot.seconds(1.0)
	_mark("waiting out the arrival %d s at %s" % [ARRIVAL_WAIT, _bot.cell()])
	await _bot.seconds(ARRIVAL_WAIT)
	for hour: int in [DAY, NIGHT]:
		await _bot.admin("hour %d" % hour)
		_mark("hour %d" % hour)
		await _bot.seconds(4.0)
		_mark("fire stand at %s, the fire's takes playing: %s" % [_bot.cell(), ", ".join(_playing("amb.campfire"))])
		await _bot.seconds(FIRE_STAND)
		_mark("fire stand ends, the fire's takes playing: %s" % ", ".join(_playing("amb.campfire")))


## 970's read: the town's beds at NIGHT_STANDS by day, then by night.
func _night_leg() -> void:
	await _bot.admin("hour %d" % DAY)
	await _bot.admin("move Tourbot %d %d wilds" % [NIGHT_STANDS[0].x, NIGHT_STANDS[0].y])
	await _bot.seconds(1.0)
	_mark("waiting out the arrival %d s at %s" % [ARRIVAL_WAIT, _bot.cell()])
	await _bot.seconds(ARRIVAL_WAIT)
	for hour: int in [DAY, NIGHT]:
		await _bot.admin("hour %d" % hour)
		_mark("hour %d" % hour)
		for spot: Vector2i in NIGHT_STANDS:
			await _bot.admin("move Tourbot %d %d wilds" % [spot.x, spot.y])
			await _bot.seconds(4.0)
			_mark("night leg stand %s at %s, hour %d" % [spot, _bot.cell(), hour])
			await _bot.seconds(NIGHT_STAND)


## worst 1's read: the forest's bed, birds and gusts at FOREST_CELL and under canopy.
func _forest_leg() -> void:
	var ambience: Ambience = _bot.main._client3d.ambience
	await _bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	await _bot.admin("move Tourbot %d %d wilds" % [FOREST_CELL.x, FOREST_CELL.y])
	await _bot.seconds(4.0)
	_mark("forest stand %s at %s, canopy %.2f, town %.2f" % [FOREST_CELL, _bot.cell(), World.fields.canopy_at(_bot.cell()),
			ambience._town_nearness(_bot.cell())])
	await _bot.seconds(FOREST_STAND)
	await _bot.admin("zone move Tourbot forest")
	var inside: bool = await _bot.until(func() -> bool: return _bot.zone() == "forest", 30.0)
	await _bot.seconds(2.0)
	var canopy := Vector2i(-1, -1)
	var from: Vector2i = _bot.cell()
	for r in range(0, FOREST_LOOK):
		for cell: Vector2i in ([from] as Array[Vector2i] if r == 0 else _ring(from, r)):
			if World.is_walkable(cell) and World.fields.canopy_at(cell) >= CANOPY_STAND_COVER:
				canopy = cell
				break
		if canopy.x >= 0:
			break
	if not inside or canopy.x < 0:
		_mark("no cell under canopy within %d of %s in the forest (in it: %s)" % [FOREST_LOOK, from, inside])
		return
	await _bot.admin("move Tourbot %d %d forest" % [canopy.x, canopy.y])
	await _bot.seconds(4.0)
	_mark("forest stand under canopy %s at %s, canopy %.2f, town %.2f" % [canopy, _bot.cell(), World.fields.canopy_at(_bot.cell()),
			ambience._town_nearness(_bot.cell())])
	await _bot.seconds(FOREST_STAND)


func _camps_leg() -> void:
	var ambience: Ambience = _bot.main._client3d.ambience
	await _bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	await _bot.admin("zone move Tourbot forest")
	if not await _bot.until(func() -> bool: return _bot.zone() == "forest", 30.0):
		_mark("not in the forest")
		return
	await _bot.seconds(2.0)
	for off: int in CAMP_STANDS:
		await _camp_stand(ambience, off, CAMP_FAR_STAND if off == CAMP_STANDS[0] else CAMP_STAND, "by day")
	# Inside their sight until one wakes, then 5 s more (the fade's 1.5 s and the silence), and away: no
	# --test-hp on a tour, so the bot does not stay for the fight.
	var near := _camp_cell(CAMP_WAKE_AT)
	await _bot.admin("move Tourbot %d %d forest" % [near.x, near.y])
	_mark("camp stand %d off %s at %s, canopy %.2f, by day, inside their sight" % [CAMP_WAKE_AT, near, _bot.cell(),
			World.fields.canopy_at(_bot.cell())])
	var woke_at := -1.0
	var t := 0.0
	while t < CAMP_WOKEN_STAND and (woke_at < 0.0 or t < woke_at + 5.0):
		await _bot.seconds(0.5)
		t += 0.5
		var alerts := _camp_log(ambience)
		if woke_at < 0.0 and alerts.any(func(a: int) -> bool: return a != Monster.Alert.IDLE):
			woke_at = t
			_mark("camp woken %.1f s into the stand" % t)
	var away := _camp_cell(CAMP_AWAY_AT)
	await _bot.admin("move Tourbot %d %d forest" % [away.x, away.y])
	_mark("camp away %d off at %s, until its holders are at rest" % [CAMP_AWAY_AT, _bot.cell()])
	var waited := 0.0
	var calm := 0.0
	while waited < CAMP_SETTLE:
		await _bot.seconds(1.0)
		waited += 1.0
		var alerts := _camp_log(ambience)
		if not alerts.is_empty() and alerts.all(func(a: int) -> bool: return a == Monster.Alert.IDLE):
			calm += 1.0
			if calm >= CAMP_SETTLED:
				break
		else:
			calm = 0.0
	_mark("camp settled after %.0f s" % waited)
	await _camp_stand(ambience, CAMP_REST_AT, CAMP_REST_STAND, "by day, back at rest")
	await _camp_stand(ambience, CAMP_STANDS[0], CAMP_FAR_STAND, "by day, out of the calls' hush again")
	await _bot.admin("hour %d" % NIGHT)
	_mark("hour %d" % NIGHT)
	await _camp_stand(ambience, CAMP_NIGHT_AT, CAMP_STAND, "at 23:00")


## A walkable cell [param off] cells (Chebyshev) east of CAMP, on its open
## side, nearest its row.
func _camp_cell(off: int) -> Vector2i:
	for dy in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var cell := CAMP + Vector2i(off, dy)
		if World.is_walkable(cell) and World.get_entity_at(cell) == null:
			return cell
	return CAMP + Vector2i(off, 0)


## A stand [param off] cells off CAMP for [param seconds], the camp logged each second.
func _camp_stand(ambience: Ambience, off: int, seconds: float, what: String) -> void:
	var cell := _camp_cell(off)
	await _bot.admin("move Tourbot %d %d forest" % [cell.x, cell.y])
	await _bot.seconds(2.0)
	_mark("camp stand %d off %s at %s, canopy %.2f, %s" % [off, cell, _bot.cell(), World.fields.canopy_at(_bot.cell()), what])
	var t := 0.0
	while t < seconds:
		await _bot.seconds(1.0)
		t += 1.0
		_camp_log(ambience)


## One "camp" line: CAMP's murmur share (Ambience.camp_wake), whether a holder
## is woken, the holders' alerts and cells; returns the alerts.
func _camp_log(ambience: Ambience) -> Array[int]:
	var alerts: Array[int] = []
	var cells: Array = []
	for id: int in _bot.main._client3d._puppets:
		var body := instance_from_id(id) as Monster
		if body == null or body.hp <= 0 or not str(body.spawn_spec.get("kind", "")) in Ambience.CAMP_HOLDERS:
			continue
		if maxi(absi(body.tile.x - CAMP.x), absi(body.tile.y - CAMP.y)) <= Ambience.CAMP_HELD_CELLS + 10:
			alerts.append(int(body.alert))
			cells.append([body.tile.x, body.tile.y])
	# Read by name, so the leg runs on a build before 974 too (its "before"): -1 where it has none.
	var wake: Variant = ambience.get("camp_wake")
	var woken: Variant = ambience.get("_camp_woken")
	var state: Vector2 = (wake as Dictionary).get(CAMP, Vector2(-1.0, -1.0)) if wake is Dictionary else Vector2(-1.0, -1.0)
	_file.store_line(JSON.stringify({"t": _now(), "camp": {"share": snappedf(state.x, 0.01), "rest": snappedf(state.y, 0.1),
		"woken": woken is Dictionary and (woken as Dictionary).has(CAMP), "alerts": alerts, "bodies": cells}, "cell": _cell()}))
	return alerts


## The files of [param slot]'s takes the view's sound players play now.
func _playing(slot: String) -> Array[String]:
	var out: Array[String] = []
	var files := SoundKit.files(slot)
	for node: Node in _bot.main.find_children("*", "AudioStreamPlayer3D", true, false):
		var player := node as AudioStreamPlayer3D
		if player.playing and player.stream != null and files.has(player.stream.resource_path):
			out.append(player.stream.resource_path.get_file())
	return out


func _walk(spots: Array) -> void:
	for spot: Vector2i in spots:
		_mark("walk %s" % spot)
		await _bot.walk_to(spot, 2, 60.0)
		_mark("stand %s at %s, under the sky %s" % [spot, _bot.cell(), World.fields != null and World.fields.under_sky(_bot.cell())])
		await _bot.seconds(STAND)


## 940's read: the square at noon, a worker at a stroked work, the square at
## 23:00, a sleeper; PEOPLE_STAND seconds each.
func _people_leg() -> void:
	await _bot.admin("stock wilds/store wood 30")
	await _bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	await _walk_stand(SQUARE, ARRIVAL_WAIT, "waiting out the arrival")
	await _walk_stand(SQUARE, PEOPLE_STAND, "people stand square")
	var worker: Resident = await _first(func(entity: Resident) -> bool: return str(entity.get("activity")) in WORK_WORDS, WORK_WAIT)
	if worker != null:
		await _walk_stand(_off_by(worker.tile, 2), PEOPLE_STAND, "people stand by %s %s at %s" % [worker.name, worker.get("activity"), worker.tile])
	else:
		_mark("people: no worker at %s in %d s" % [", ".join(WORK_WORDS), int(WORK_WAIT)])
	var crowd := _crowd()
	await _walk_stand(crowd[0], CROWD_STAND, "people stand crowd (%d at rest within %d, found from %s)" % [crowd[1], Client3D.PEOPLE_REACH, _bot.cell()])
	await _bot.admin("hour %d" % NIGHT)
	_mark("hour %d" % NIGHT)
	await _walk_stand(SQUARE, PEOPLE_STAND, "people stand square")
	var sleeper: Resident = await _first(func(entity: Resident) -> bool: return str(entity.get("activity")) == "sleep", WORK_WAIT)
	if sleeper != null:
		await _walk_stand(_off_by(sleeper.tile, 2), PEOPLE_STAND, "people stand by %s sleep at %s" % [sleeper.name, sleeper.tile])
	else:
		_mark("people: nobody asleep outdoors in %d s" % int(WORK_WAIT))


func _sick_leg() -> void:
	await _bot.admin("hour %d" % DAY)
	_mark("hour %d" % DAY)
	var sick: Resident = await _first(func(entity: Resident) -> bool: return str(entity.get("ailing")) != "", WORK_WAIT)
	if sick == null:
		_mark("sick: nobody ailing in %d s" % int(WORK_WAIT))
		return
	# Abed: one fallen sick walks home to its bed first (11-15: Maud, a fever,
	# picked on the way, was 16 cells off by the stand's first second), and
	# the client sees only so far: follow until it lies down.
	# Abed is read as still for SICK_STILL seconds: the sick's tick (Doing.BED)
	# leaves its activity as it was, so "sleep" may never show (11-15).
	var end := Time.get_ticks_msec() + int(WORK_WAIT * 1000.0)
	var last := Vector2i(-1, -1)
	var still := 0.0
	while is_instance_valid(sick) and still < SICK_STILL and Time.get_ticks_msec() < end:
		if sick.tile == last:
			still += 1.0
		else:
			last = sick.tile
			still = 0.0
			if World.distance(_bot.cell(), sick.tile) > 2:
				await _bot.walk_to(_off_by(sick.tile, 1), 1, 10.0)
		await _bot.seconds(1.0)
	if not is_instance_valid(sick) or still < SICK_STILL:
		_mark("sick: not still in %d s" % int(WORK_WAIT))
		return
	var bed: Vector2i = sick.tile
	await _bot.walk_to(_off_by(bed, 1), 1, 90.0)
	_mark("sick stand by %s (%s, activity %s, still %d s) at %s at %s" % [sick.name, sick.get("ailing"), sick.get("activity"), int(still), bed, _bot.cell()])
	await _sick_watch(sick, SICK_STAND)
	await _bot.admin("hour %d" % NIGHT)
	_mark("hour %d" % NIGHT)
	await _bot.walk_to(_off_by(bed, 1), 1, 90.0)
	_mark("sick stand by %s (%s, activity %s) at %s at %s" % [sick.name, sick.get("ailing"), sick.get("activity"), sick.tile, _bot.cell()])
	await _sick_watch(sick, SICK_STAND)


## [param seconds] by [param sick], a line a second of what the client shows of
## them (economy's ask, 11-15: the pose of the sick abed): activity, ailing,
## tile, facing and the clip its puppet's rig plays.
func _sick_watch(sick: Resident, seconds: float) -> void:
	var view: Node = _bot.main._client3d
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if is_instance_valid(sick):
			var puppet: Node3D = view._puppets.get(sick.get_instance_id())
			var rig: Variant = puppet.get_meta("rig") if puppet != null and puppet.has_meta("rig") else null
			_file.store_line(JSON.stringify({"t": _now(), "sick_pose": str(sick.name), "activity": str(sick.get("activity")),
				"ailing": str(sick.get("ailing")), "tile": [sick.tile.x, sick.tile.y], "facing": [sick.facing.x, sick.facing.y],
				"clip": (rig as AnimRig).playing() if rig is AnimRig else "", "cell": _cell()}))
		await _bot.seconds(1.0)


## The walkable cell under the sky within CROWD_LOOK of the square with the
## most people at rest (SoundKit.IDLE_PEOPLE_WORDS) within PEOPLE_REACH, and
## how many.
func _crowd() -> Array:
	var resting: Array[Vector2i] = []
	for entity: GridEntity in _bot.seen(""):
		if entity is Resident and str(entity.get("activity")) in SoundKit.IDLE_PEOPLE_WORDS:
			resting.append(entity.tile)
	var best := SQUARE
	var most := -1
	for dy in range(-CROWD_LOOK, CROWD_LOOK + 1):
		for dx in range(-CROWD_LOOK, CROWD_LOOK + 1):
			var cell := SQUARE + Vector2i(dx, dy)
			if not World.is_walkable(cell) or not World.fields.under_sky(cell) or World.get_entity_at(cell) != null:
				continue
			var count := 0
			for tile: Vector2i in resting:
				if World.distance(tile, cell) <= Client3D.PEOPLE_REACH:
					count += 1
			if count > most:
				most = count
				best = cell
	return [best, most]


func _walk_stand(spot: Vector2i, seconds: float, what: String) -> void:
	await _bot.walk_to(spot, 1, 90.0)
	_mark("%s at %s" % [what, _bot.cell()])
	await _bot.seconds(seconds)


## The first resident seen that [param test] passes, waiting up to [param most] s.
func _first(test: Callable, most: float) -> Resident:
	var end := Time.get_ticks_msec() + int(most * 1000.0)
	while Time.get_ticks_msec() < end:
		for entity: GridEntity in _bot.seen(""):
			if entity is Resident and test.call(entity):
				return entity
		await _bot.seconds(1.0)
	return null


## The resident nearest where [param path]'s newest playing 3D player sits
## (within 1.5 m): [name, activity, cells from the listener], else [].
func _source(path: String) -> Array:
	var view: Node = _bot.main._client3d
	var where: Variant = null
	for node: Node in view.sfx.get_children():
		if node is AudioStreamPlayer3D and node.playing and node.stream != null and node.stream.resource_path == path:
			where = (node as Node3D).global_position
	if where == null:
		return []
	var best: Array = []
	var near := 1.5
	var me: Vector2i = _bot.cell()
	for entity: GridEntity in _bot.seen(""):
		var puppet: Node3D = view._puppets.get(entity.get_instance_id())
		if puppet == null:
			continue
		var d := Vector2(puppet.global_position.x - where.x, puppet.global_position.z - where.z).length()
		if d < near:
			near = d
			best = [str(entity.name), str(entity.get("activity")), World.distance(entity.tile, me)]
	return best


## The first resident seen at a work with a stroke, else null.
func _worker() -> Resident:
	for entity: GridEntity in _bot.seen(""):
		if entity is Resident and str(entity.get("activity")) in WORK_WORDS:
			return entity
	return null


## Stood beside a worker at each of WORK_STANDS cells off, STAND seconds each.
func _work_leg() -> void:
	_mark("work: waiting for a worker")
	var found: Resident = null
	var end := Time.get_ticks_msec() + int(WORK_WAIT * 1000.0)
	var next_note := 0
	while Time.get_ticks_msec() < end:
		found = _worker()
		if found != null:
			break
		if Time.get_ticks_msec() >= next_note:
			next_note = Time.get_ticks_msec() + 30000
			_bot.log_line("work: nobody at %s yet" % ", ".join(WORK_WORDS))
		await _bot.seconds(1.0)
	if found == null:
		_mark("work: no worker in %d s" % int(WORK_WAIT))
		return
	for off: int in WORK_STANDS:
		if not is_instance_valid(found) or not str(found.get("activity")) in WORK_WORDS:
			found = _worker()
			if found == null:
				_mark("work: the worker stopped")
				return
		var spot := _off_by(found.tile, off)
		_mark("work walk %d off %s %s at %s" % [off, found.name, found.get("activity"), found.tile])
		await _bot.walk_to(spot, 1, 60.0)
		_mark("work stand %d off %s %s at %s" % [off, found.name, found.get("activity"), found.tile])
		await _bot.seconds(STAND)


## A walkable cell [param off] cells (Chebyshev) from [param at], trying
## the eight ways in turn; [param at] itself if none.
func _off_by(at: Vector2i, off: int) -> Vector2i:
	for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var cell := at + way * off
		if World.is_walkable(cell):
			return cell
	return at


## The link dropped and taken up again as a lost server's is
## (Main._reconnect), still by day in the town: the arrival must not play
## again (the coordinator, 11-14).
func _relink() -> void:
	var main: Node = _bot.main
	_mark("relink: dropping the link")
	Net.shutdown()
	main._reconnect()
	var back: bool = await _bot.joined(60.0)
	await _bot.settled()
	_mark("relink: %s" % ("back in" if back else "not back in 60 s"))
	await _bot.seconds(30.0)
	_mark("relink: stood 30 s")


## Out of every town's reach (Ambience._town_nearness 0, AWAY_MARGIN cells
## past it) for AWAY_STAND seconds, then back to the square once the last
## arrival is "arrive_again_s" old: a second arrival, its take not the first's.
func _away_and_back() -> void:
	var ambience: Ambience = _bot.main._client3d.ambience
	var away := Vector2i(-1, -1)
	for r in range(int(Ambience.TOWN_FAR) + AWAY_MARGIN, AWAY_LOOK):
		for cell: Vector2i in _ring(SQUARE, r):
			if World.is_walkable(cell) and _clear_of_towns(ambience, cell):
				away = cell
				break
		if away.x >= 0:
			break
	if away.x < 0:
		_mark("away: no cell out of every town's reach within %d" % AWAY_LOOK)
		return
	_mark("away walk %s" % away)
	await _bot.walk_to(away, 1, 120.0)
	_mark("away stand %s" % away)
	await _bot.seconds(AWAY_STAND)
	var again := float(Ambience.TOWN_DAY["arrive_again_s"])
	await _bot.until(func() -> bool: return float(ambience.arrival["since_cue"]) >= again + 5.0, again)
	_mark("back walk %s" % SQUARE)
	await _bot.walk_to(SQUARE, 2, 120.0)
	_mark("back stand %s" % SQUARE)
	await _bot.seconds(40.0)


## Whether every cell within AWAY_MARGIN of [param cell] is out of every town's reach.
func _clear_of_towns(ambience: Ambience, cell: Vector2i) -> bool:
	for dy in range(-AWAY_MARGIN, AWAY_MARGIN + 1, AWAY_MARGIN):
		for dx in range(-AWAY_MARGIN, AWAY_MARGIN + 1, AWAY_MARGIN):
			if ambience._town_nearness(cell + Vector2i(dx, dy)) > 0.0:
				return false
	return true


## The cells [param r] (Chebyshev) from [param at], south first.
func _ring(at: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(-r, r + 1):
		out.append(at + Vector2i(x, r))
		out.append(at + Vector2i(x, -r))
	for y in range(-r + 1, r):
		out.append(at + Vector2i(r, y))
		out.append(at + Vector2i(-r, y))
	return out


## Each telegraph as Main hands it on (955; the coordinator: a tell's read checkable): after Main's own
## handler, so its red is drawn and any cry it lays is played by then (the sounds of that call logged
## first, on the same frame); its red's cells beside the listener's cell; then whether it landed or was
## called off.
func _tell_logged(id: int, data: Dictionary) -> void:
	_snap()
	var red: Array = []
	for each: Variant in (data.get("cells", []) as Array):
		red.append([int(each[0]), int(each[1])] if each is Array else [int(each.x), int(each.y)])
	_file.store_line(JSON.stringify({"t": _now(), "frame": Engine.get_process_frames(), "telegraph": str(data.get("kind", "")), "id": id,
		"source": str(data.get("source", "")).get_file(), "red": red, "on_me": red.has(_cell()),
		"from_tick": int(data.get("from_tick", -1)), "lands_tick": int(data.get("lands_tick", -1)), "cell": _cell()}))


func _tell_over_logged(id: int, landed: bool) -> void:
	_snap()
	_file.store_line(JSON.stringify({"t": _now(), "frame": Engine.get_process_frames(), "telegraph_over": id, "landed": landed, "cell": _cell()}))


func _mark(text: String) -> void:
	_bot.log_line(text)
	_file.store_line(JSON.stringify({"t": _now(), "mark": text, "cell": _cell()}))


func _now() -> float:
	return (Time.get_ticks_msec() - _t0) / 1000.0


func _cell() -> Array:
	var at: Vector2i = _bot.cell()
	return [at.x, at.y]


func _snap() -> void:
	var view: Node = _bot.main._client3d
	if view == null:
		return
	var sfx: Node = view.sfx
	if sfx != null and sfx.played.size() > _played_at:
		for entry: Array in sfx.played.slice(_played_at):
			_file.store_line(JSON.stringify({"t": _now(), "frame": Engine.get_process_frames(), "played": entry, "cell": _cell(), "src": _source(str(entry[1]))}))
		_played_at = sfx.played.size()
	if sfx != null and sfx.unheard.size() > _unheard_at:
		for slot: String in sfx.unheard.slice(_unheard_at):
			_file.store_line(JSON.stringify({"t": _now(), "unheard": slot, "cell": _cell()}))
		_unheard_at = sfx.unheard.size()
	var people_at: Dictionary = view.get("_people_at") if view.get("_people_at") != null else {}
	for id: int in people_at:
		if int(_people_seen.get(id, -1)) != int(people_at[id]):
			_people_seen[id] = int(people_at[id])
			var who := instance_from_id(id) as Resident
			_file.store_line(JSON.stringify({"t": _now(), "idle_person": str(who.name) if who != null else "?",
				"activity": str(who.activity) if who != null else "", "cells": Client3D._cells_apart(who.tile, _bot.cell()) if who != null else -1,
				"cell": _cell()}))
	_since += view.get_process_delta_time()
	if _since < SNAP:
		return
	_since = 0.0
	var players := []
	for node: Node in _bot.main.find_children("*", "AudioStreamPlayer3D", true, false) \
			+ _bot.main.find_children("*", "AudioStreamPlayer", true, false):
		var stream: AudioStream = node.stream
		if stream == null:
			continue
		players.append({"id": node.get_instance_id(), "path": stream.resource_path,
			"slot": str(node.get_meta("slot", "")), "bus": node.bus, "db": node.volume_db,
			"on": node.playing, "pos": node.get_playback_position() if node.playing else -1.0,
			"pitch": node.pitch_scale, "len": stream.get_length(),
			"at": [node.position.x, node.position.z] if node is Node3D else []})
	var folk := []
	var me: Vector2i = _bot.cell()
	for entity: GridEntity in _bot.seen(""):
		if not entity is Resident:
			continue
		var d := World.distance(entity.tile, me)
		var word := str(entity.get("activity"))
		if d <= FOLK_NEAR or word in WORK_WORDS and d <= FOLK_WORKING:
			folk.append([str(entity.name), entity.tile.x, entity.tile.y, word, str(entity.get("trade"))])
	_file.store_line(JSON.stringify({"t": _now(), "cell": _cell(), "zone": _bot.zone(), "rtt": roundi(Net.rtt_ms()),
		"frame_ms": roundi(_frame_ms), "players": players, "folk": folk}))
	_frame_ms = 0.0
