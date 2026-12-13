extends "res://tests/tour/tours/inside_day.gd"
## The Mughouse's ground floor by day (TASK 43, 946 amended (4)): its day floor ("day_floor", the least its boards are
## drawn at by full daylight, floor_brightness's units) swept beside main's, a joined client on a local server with the
## local test player standing in each room: the common room (6,8), the kitchen (14,2), the keeper's room (14,8) and the
## stair room (14,12), at 12:00, 18:00 and 21:00. At each stand and hour, the lantern put out: the low view at its nearest
## zoom (_low) and the inside view (_inside, W pressed, 671); at 18:00 and 21:00 the lantern lit as well, the low view
## again (_low_lit). 32 stills a run. Every still's line as inside_day's (the ground's least, the ambient energy, the
## camera, the inside view; an _inside still off the inside view is VOID and fails the run), and after it a CELLS line:
## the stand's room, the viewport's size and each of the room's cells' ground point on the screen (bot.screen_point,
## "-" off the screen), so a still's floor is read in its room's own cells.
##
## The sections (TOUR_ONLY or remote_shot.sh's --tour-only), each writing Client3D.inside_floor_knob (the static dict
## --look-inside-floor fills) for umbrage_tavern before anything is drawn:
##   g_main: 0 (no lift: main's floor, the sim's cell light alone; the walls are the day floor's to leave, so main's too)
##   g50: 0.50, g55: 0.55, g60: 0.60 (level.json's own since the sweep, by the knob as well)
##   (none): no knob, level.json's day_floor.
## Walks are inside_day's (_walk: legs clicked on the screen); the first step inside is the console's move, logged.
## Headless (no Client3D) the stands are walked and logged, no still and no CELLS line.

const GTAG := "INSIDE_GROUND"
const GROUND := "umbrage_tavern"
const SECTIONS := {"g_main": 0.0, "g50": 0.50, "g55": 0.55, "g60": 0.60}
## [stand name, cell].
const STANDS := [["common", Vector2i(6, 8)], ["kitchen", Vector2i(14, 2)], ["keeper", Vector2i(14, 8)], ["stair", Vector2i(14, 12)]]
const HOURS := [12, 18, 21]


func run(bot: Node) -> void:
	var only := OS.get_environment("TOUR_ONLY")
	if only != "" and not bot.expect(SECTIONS.has(only), "a section this tour has (%s)" % ", ".join(SECTIONS.keys()), only):
		return
	Client3D.inside_floor_knob.erase(GROUND)
	if only != "":
		Client3D.inside_floor_knob[GROUND] = float(SECTIONS[only])
	bot.log_line("%s section \"%s\": the floor knob %s (%s)" % [GTAG, only, Client3D.inside_floor_knob.get(GROUND, "none"),
			"the same knob as --look-inside-floor=%s=%.2f" % [GROUND, float(SECTIONS[only])] if only != "" else "level.json's day_floor"])
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s a 3D view: %s%s" % [GTAG, view != null, "" if view != null else " (headless: stands walked and logged, no stills)"])
	bot.log_line("%s console: %s" % [GTAG, await bot.admin("day_minutes 100000")])
	bot.log_line("%s console: %s" % [GTAG, await bot.admin("hour 12")])
	bot.log_line("%s placed in the Mughouse by the console (a stand-in for the walk in from the street): %s" % [GTAG, await bot.admin("move Tourbot %d %d %s" % [MUG_DOOR.x, MUG_DOOR.y, GROUND])])
	await bot.until(func() -> bool: return bot.zone() == GROUND, 20.0)
	await bot.settled()
	if not bot.expect(bot.zone() == GROUND, "%s in the Mughouse" % GTAG, "me %s in %s" % [bot.cell(), bot.zone()]):
		return
	for hour: int in HOURS:
		if hour != 12:
			bot.log_line("%s console: %s" % [GTAG, await bot.admin("hour %d" % hour)])
		await bot.seconds(2.0)
		for stand: Array in STANDS:
			await _to_stand(bot, GROUND, stand[0], stand[1])
			bot.expect(bot.cell() == stand[1], "%s at the %s stand %s" % [GTAG, stand[0], stand[1]], "me %s" % [bot.cell()])
			await _ground_stills(bot, stand[0], hour)
	Client3D.inside_floor_knob.erase(GROUND)
	bot.log_line("%s done: server script errors %d" % [GTAG, bot.server_lines("SCRIPT ERROR").size()])


## A stand's stills at [param hour]: the lantern out, _low and _inside; at 18:00 and 21:00 the lantern lit, _low_lit.
func _ground_stills(bot: Node, stand: String, hour: int) -> void:
	var view: Node = bot.main.get("_client3d")
	await _lantern(bot, false)
	await _zoom(bot, _low_nearest(view))
	await _ground_still(bot, "mug_ground_%s_h%d_low" % [stand, hour])
	await _overhead(bot, true)
	await _ground_still(bot, "mug_ground_%s_h%d_inside" % [stand, hour])
	await _overhead(bot, false)
	if hour == 12:
		return
	await _lantern(bot, true)
	await _zoom(bot, _low_nearest(view))
	await _ground_still(bot, "mug_ground_%s_h%d_low_lit" % [stand, hour])


## inside_day's still and its line, then the CELLS line: the stand's room's cells on the screen as the still was shot.
func _ground_still(bot: Node, name: String) -> void:
	await _still(bot, name, NAN)
	var view: Node = bot.main.get("_client3d")
	if view == null or DisplayServer.get_name() == "headless":
		return
	var room := Level.room_at(bot.main.level, bot.cell())
	var points: Array[String] = []
	for x: int in range(0, 18):
		for y: int in range(0, 14):
			var cell := Vector2i(x, y)
			if not World.is_walkable(cell) or Level.room_at(bot.main.level, cell) != room:
				continue
			var at: Vector2 = bot.screen_point(cell)
			points.append("%d,%d=%s" % [x, y, "-" if is_nan(at.x) else "%d,%d" % [roundi(at.x), roundi(at.y)]])
	var size: Vector2 = bot.get_viewport().get_visible_rect().size
	var ground: ShaderMaterial = view.get("_ground_shader_material")
	bot.log_line("%s CELLS %s: room %s, the floor knob %s, the ground's least %s, hour %.2f, viewport %dx%d; %d cells: %s" % [
		GTAG, name, room if room != "" else "(no room)", Client3D.inside_floor_knob.get(GROUND, "none"),
		"%.4f" % float(ground.get_shader_parameter("sky_floor")) if ground != null else "-", DayNight.hour(DayNight.now()),
		int(size.x), int(size.y), points.size(), " ".join(points)])
