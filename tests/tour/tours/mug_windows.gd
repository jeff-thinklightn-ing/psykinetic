extends "res://tests/tour/tours/inside_ground.gd"
## The Mughouse kitchen's and keeper's room's windows (TASK 44, 946 amended (5); Jeff's report of 11-15, "the inside
## reminds me a of a dungeon, no natural light"): a joined client on a local server, the local test player standing in
## each room as inside_ground's g60 section does, the level's own day floor (0.60, no knob), so its stills pair with
## task43's ground_g60 run name for name. At the kitchen (14,2) and the keeper's room (14,8), at 12:00 and 18:00:
## inside_ground's stills (_low at the nearest zoom, _inside, and at 18:00 _low_lit), each with its CELLS line, so a
## still's floor is read in its room's own cells. Then at noon, beside each new window, the window's sky patch close:
## the kitchen from (15,3), the window at (17,2); the keeper's room from (15,9), the window at (17,9), his bed on (16,7)
## and (17,7); the inside view and the low view, both at the nearest zoom (_patch_inside, _patch_low). Last, the street
## at noon: the player on the grass north of the Mughouse at (175,201), four cells off its north wall (the inside's east
## wall turned out: its window at x 178), at the playing zoom, yaw 0 and yaw 180 (_street_y0, _street_y180), so one
## looks at the wall whichever way the low camera's yaw runs. 12 stills a run. No section (TOUR_ONLY unused).

const WTAG := "MUG_WINDOWS"
const ROOMS := [["kitchen", Vector2i(14, 2), Vector2i(15, 3)], ["keeper", Vector2i(14, 8), Vector2i(15, 9)]]
const WINDOW_HOURS := [12, 18]
const STREET := Vector2i(175, 201)


func run(bot: Node) -> void:
	Client3D.inside_floor_knob.erase(GROUND)
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s a 3D view: %s; the floor knob none (level.json's day_floor)" % [WTAG, view != null])
	bot.log_line("%s console: %s" % [WTAG, await bot.admin("day_minutes 100000")])
	bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour 12")])
	bot.log_line("%s placed in the Mughouse by the console: %s" % [WTAG, await bot.admin("move Tourbot %d %d %s" % [MUG_DOOR.x, MUG_DOOR.y, GROUND])])
	await bot.until(func() -> bool: return bot.zone() == GROUND, 20.0)
	await bot.settled()
	if not bot.expect(bot.zone() == GROUND, "%s in the Mughouse" % WTAG, "me %s in %s" % [bot.cell(), bot.zone()]):
		return
	bot.log_line("%s the ground floor's windows: %s" % [WTAG, (view.get("_terrain") as Dictionary).get("windows", []) if view != null else "-"])
	for hour: int in WINDOW_HOURS:
		if hour != 12:
			bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour %d" % hour)])
		await bot.seconds(2.0)
		for room: Array in ROOMS:
			await _to_stand(bot, GROUND, room[0], room[1])
			bot.expect(bot.cell() == room[1], "%s at the %s stand %s" % [WTAG, room[0], room[1]], "me %s" % [bot.cell()])
			await _ground_stills(bot, room[0], hour)
	bot.log_line("%s console: %s" % [WTAG, await bot.admin("hour 12")])
	await bot.seconds(2.0)
	await _lantern(bot, false)
	for room: Array in ROOMS:
		await _to_stand(bot, GROUND, room[0] + "_patch", room[2])
		bot.expect(bot.cell() == room[2], "%s beside the %s window %s" % [WTAG, room[0], room[2]], "me %s" % [bot.cell()])
		await _zoom(bot, _low_nearest(view))
		await _ground_still(bot, "mug_ground_%s_h12_patch_low" % room[0])
		await _overhead(bot, true)
		await _ground_still(bot, "mug_ground_%s_h12_patch_inside" % room[0])
		await _overhead(bot, false)
	bot.log_line("%s to the street: %s" % [WTAG, await bot.admin("move Tourbot %d %d wilds" % [STREET.x, STREET.y])])
	await bot.until(func() -> bool: return bot.zone() == "wilds", 20.0)
	await bot.settled()
	bot.expect(bot.zone() == "wilds" and bot.cell() == STREET, "%s on the street north of the Mughouse %s" % [WTAG, STREET], "me %s in %s" % [bot.cell(), bot.zone()])
	await _zoom(bot, PLAY_ZOOM)
	await _still(bot, "mug_street_north_h12_y0", 0.0)
	await _still(bot, "mug_street_north_h12_y180", 180.0)
	bot.log_line("%s done: server script errors %d" % [WTAG, bot.server_lines("SCRIPT ERROR").size()])
