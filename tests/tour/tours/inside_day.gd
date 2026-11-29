extends RefCounted
## The Mughouse's noons (TASK 22, 946 amended (3)): each floor at 12:00 and 21:00, a joined client on a local server with
## the local test player standing in the place, read at its stands in the low view (the low camera at its nearest zoom,
## 0.4, as the look pass's Mughouse stills) and the inside view (671: the overhead, W pressed as a player presses it).
## Stands: the ground floor's common room once (the unchanged reference); upstairs the hall, room_1 (its west window),
## room_3 (no window) and the stair room (the east window); the attic at its arrival and at its far gable end. At one stand
## a floor, at noon: the lantern held lit at the playing zoom (1.0), and my face at zoom 0.4 at the game's yaw and from
## the other side. Every still's line: the level, the hour, the knob's value, the ambient energy the client set, the
## camera (low or overhead, zoom, yaw), the inside view, the lantern's dark at my cell and my face light's energy.
## Floors are climbed by their stairs (the link walked onto); the console's move only as a logged fallback, and the first
## step inside (from the wilds to the common room) is the console's move, logged.
##
## The sweep (the coordinator's 12, a section a run, TOUR_ONLY or remote_shot.sh's --tour-only): the tour sets the same
## knob --look-inside-day sets (Client3D.inside_day_knob, through Client3D.set_inside_day), since a laptop's tour takes no
## godot args of the caller's:
##   sweep_a: umbrage_tavern_up 0.40, umbrage_tavern_attic 0.22
##   sweep_b: umbrage_tavern_up 0.44, umbrage_tavern_attic 0.29 (the spec file's own values, set by the knob as well)
##   sweep_c: umbrage_tavern_up 0.52, umbrage_tavern_attic 0.35
##   (none): no knob, the level.json's day_ambient.
## Headless (tour.sh without --offscreen) there is no Client3D: the stands are walked and logged, no still is taken.

const TAG := "INSIDE_DAY"
const SWEEPS := {
	"sweep_a": {"umbrage_tavern_up": 0.40, "umbrage_tavern_attic": 0.22},
	"sweep_b": {"umbrage_tavern_up": 0.44, "umbrage_tavern_attic": 0.29},
	"sweep_c": {"umbrage_tavern_up": 0.52, "umbrage_tavern_attic": 0.35},
}
## [floor tag, level, [[stand name, cell], ...], the lantern and face stand's name].
const FLOORS := [
	["ground", "umbrage_tavern", [["common", Vector2i(6, 8)]], "common"],
	["up", "umbrage_tavern_up", [["hall", Vector2i(8, 7)], ["room1_window", Vector2i(2, 2)], ["room3_none", Vector2i(14, 2)], ["stair_room", Vector2i(15, 11)]], "hall"],
	["attic", "umbrage_tavern_attic", [["arrival", Vector2i(16, 2)], ["gable_far", Vector2i(1, 4)]], "arrival"],
]
const MUG_DOOR := Vector2i(5, 13)  # The common room's floor inside the street door (the look pass's fallback cell).
const PLAY_ZOOM := 1.0  # The low camera's playing zoom.

var _knob := {}


func run(bot: Node) -> void:
	var only := OS.get_environment("TOUR_ONLY")
	if only != "" and not bot.expect(SWEEPS.has(only), "a section this tour has (%s)" % ", ".join(SWEEPS.keys()), only):
		return
	_knob = SWEEPS.get(only, {})
	bot.log_line("%s section \"%s\": knob %s (%s)" % [TAG, only, _knob, "the same knob as --look-inside-day=%s" % _flag() if not _knob.is_empty() else "none: each level.json's day_ambient"])
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s a 3D view: %s%s" % [TAG, view != null, "" if view != null else " (headless: stands walked and logged, no stills)"])
	for level: String in _knob:
		Client3D.inside_day_knob[level] = float(_knob[level])
	bot.log_line("%s console: %s" % [TAG, await bot.admin("day_minutes 100000")])
	bot.log_line("%s console: %s" % [TAG, await bot.admin("hour 12")])
	bot.log_line("%s placed in the Mughouse by the console (a stand-in for the walk in from the street): %s" % [TAG, await bot.admin("move Tourbot %d %d umbrage_tavern" % [MUG_DOOR.x, MUG_DOOR.y])])
	await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 20.0)
	await bot.settled()
	if not bot.expect(bot.zone() == "umbrage_tavern", "%s in the Mughouse" % TAG, "me %s in %s" % [bot.cell(), bot.zone()]):
		return
	for hour: int in [12, 21]:
		if hour != 12:
			bot.log_line("%s console: %s" % [TAG, await bot.admin("hour %d" % hour)])
		var order: Array = FLOORS.duplicate()
		if hour != 12:
			order.reverse()
		for f: Array in order:
			if not await _to_floor(bot, f[0], f[1], (f[2] as Array)[0][1]):
				continue
			await bot.seconds(2.0)
			for stand: Array in f[2]:
				await _to_stand(bot, f[1], stand[0], stand[1])
				await _stand_stills(bot, f[0], stand[0], hour)
				if hour == 12 and stand[0] == f[3]:
					await _lamp_and_face(bot, f[0], stand[0])
	Client3D.inside_day_knob.clear()
	bot.log_line("%s done: server script errors %d" % [TAG, bot.server_lines("SCRIPT ERROR").size()])


## The --look-inside-day flag that sets the same knob.
func _flag() -> String:
	var parts: Array[String] = []
	for level: String in _knob:
		parts.append("%s=%.2f" % [level, float(_knob[level])])
	return ",".join(parts)


## Onto [param level] by its stairs (the link to it nearest me, walked onto); the console's move to [param fallback] if not.
func _to_floor(bot: Node, ftag: String, level: String, fallback: Vector2i) -> bool:
	if bot.zone() == level:
		return true
	var stair := _link(bot, level)
	bot.log_line("%s to the %s floor (%s) by its stairs %s, from %s in %s" % [TAG, ftag, level, stair, bot.cell(), bot.zone()])
	var by_stairs := false
	if stair.x >= 0:
		await bot.walk_to(stair, 0, 40.0)
		by_stairs = await bot.until(func() -> bool: return bot.zone() == level, 8.0)
	if not by_stairs:
		bot.log_line("%s NOT on the %s floor by its stairs (me %s in %s); fallback console: %s" % [TAG, ftag, bot.cell(), bot.zone(), await bot.admin("move Tourbot %d %d %s" % [fallback.x, fallback.y, level])])
		await bot.until(func() -> bool: return bot.zone() == level, 15.0)
	await bot.settled()
	bot.log_line("%s on the %s floor %s (%s), me %s" % [TAG, ftag, bot.zone() == level, "by the stairs" if by_stairs else "by the console", bot.cell()])
	return bot.expect(bot.zone() == level, "%s on the Mughouse's %s floor" % [TAG, ftag], "me %s in %s" % [bot.cell(), bot.zone()])


## To [param at] on foot (clicks); the console's move within the floor if the walk fails, logged.
func _to_stand(bot: Node, level: String, stand: String, at: Vector2i) -> void:
	var walked: bool = await bot.walk_to(at, 0, 30.0)
	if bot.zone() != level:
		bot.log_line("%s a link took me to %s on the way to %s: back by the console: %s" % [TAG, bot.zone(), stand, await bot.admin("move Tourbot %d %d %s" % [at.x, at.y, level])])
		await bot.until(func() -> bool: return bot.zone() == level, 15.0)
		await bot.settled()
		walked = false
	elif not walked:
		bot.log_line("%s NOT at %s %s on foot (me %s): fallback console: %s" % [TAG, stand, at, bot.cell(), await bot.admin("move Tourbot %d %d %s" % [at.x, at.y, level])])
		await bot.until(func() -> bool: return bot.cell() == at, 10.0)
	bot.log_line("%s at %s %s (%s), me %s, the room %s" % [TAG, stand, at, "on foot" if walked else "by the console", bot.cell(), Level.room_at(bot.main.level, bot.cell())])
	await bot.seconds(1.0)


## A stand's two stills at [param hour]: the low view at the nearest zoom, then the inside view (W pressed) and back (S).
func _stand_stills(bot: Node, ftag: String, stand: String, hour: int) -> void:
	var view: Node = bot.main.get("_client3d")
	await _zoom(bot, _low_nearest(view))
	await _still(bot, "mug_%s_%s_h%d_low" % [ftag, stand, hour], NAN)
	await _press(bot, KEY_W)
	await bot.seconds(1.0)
	if view != null and not bool(view.get("overhead")):
		bot.main.set("test_keys_held", "w")
		await bot.frames(4)
		bot.main.set("test_keys_held", "")
		await bot.seconds(1.0)
		bot.log_line("%s the W press not read; fallback W held through Main.test_keys_held: overhead %s" % [TAG, view.get("overhead")])
	await _still(bot, "mug_%s_%s_h%d_inside" % [ftag, stand, hour], NAN)
	await _press(bot, KEY_S)
	await bot.seconds(1.0)
	if view != null and bool(view.get("overhead")):
		bot.main.set("test_keys_held", "s")
		await bot.frames(4)
		bot.main.set("test_keys_held", "")
		await bot.seconds(1.0)
		bot.log_line("%s the S press not read; fallback S held through Main.test_keys_held: overhead %s" % [TAG, view.get("overhead")])


## At noon: my lantern lit (its key, as a player presses it), a still at the playing zoom; my face at zoom 0.4 at the
## game's yaw and from the other side; the lantern back as it was.
func _lamp_and_face(bot: Node, ftag: String, stand: String) -> void:
	var view: Node = bot.main.get("_client3d")
	var was_lit := float(bot.me().get("emit_light")) > 0.0
	if not was_lit:
		await bot.key(Keys.code("lantern") as Key)
		await bot.until(func() -> bool: return float(bot.me().get("emit_light")) > 0.0, 3.0)
	bot.log_line("%s my lantern lit %s (it was %s): emit_light %.2f" % [TAG, float(bot.me().get("emit_light")) > 0.0, "lit" if was_lit else "covered", float(bot.me().get("emit_light"))])
	await _zoom(bot, PLAY_ZOOM)
	await _still(bot, "mug_%s_%s_h12_lamp" % [ftag, stand], NAN)
	await _zoom(bot, _low_nearest(view))
	var yaw := float(view.get("yaw")) if view != null else 0.0
	await _still(bot, "mug_%s_%s_h12_face" % [ftag, stand], NAN)
	await _still(bot, "mug_%s_%s_h12_face_back" % [ftag, stand], fposmod(yaw + 180.0, 360.0))
	if view != null:
		for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
			view.set(key, yaw)
	if not was_lit:
		await bot.key(Keys.code("lantern") as Key)
		await bot.until(func() -> bool: return float(bot.me().get("emit_light")) <= 0.0, 3.0)


## The low camera's nearest zoom (Client3D.LOW_ZOOM_MIN, 0.4).
func _low_nearest(view: Node) -> float:
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map() if view != null and view.get_script() != null else {}
	return float(consts.get("LOW_ZOOM_MIN", 0.4))


func _zoom(bot: Node, zoom: float) -> void:
	Net.set_camera_low(true, false)
	var view: Node = bot.main.get("_client3d")
	if view != null:
		view.set("_zoom_to", zoom)
		view.set("zoom", zoom)
	await bot.seconds(1.0)


## A still (bot.still, the low camera, [param yaw] or the game's) with its line: level, hour, knob, energy, camera, lights.
func _still(bot: Node, name: String, yaw: float) -> void:
	var view: Node = bot.main.get("_client3d")
	var path: String = await bot.still(name, yaw, true)
	var level: String = bot.zone()
	var energy := "-"
	var inside := "the inside view ?"
	var dark := "-"
	var face := "-"
	var camera := "-"
	if view != null:
		var terrain: Dictionary = view.get("_terrain")
		level = str(terrain.get("level", ""))
		var env: Environment = view.get("_environment")
		energy = "%.4f" % env.ambient_light_energy if env != null else "-"
		var r: Rect2i = view.call("inside_building")
		inside = "the inside view off" if not r.has_area() else "the inside view on %s" % r
		dark = "%.4f" % float(view.call("_lantern_dark_at", bot.cell()))
		var pup: Node3D = (view.get("_puppets") as Dictionary).get(bot.me().id) if bot.me() != null else null
		var light := pup.get_node_or_null("FaceLight") as OmniLight3D if pup != null else null
		face = ("%.4f%s" % [light.light_energy, "" if light.visible else " (hidden)"]) if light != null else "none"
		camera = "%s, zoom %.2f, yaw %.1f, pitch %s" % ["overhead" if bool(view.get("overhead")) else "low", float(view.get("zoom")), float(view.get("yaw")), view.get("pitch")]
	var knob: Variant = Client3D.inside_day_knob.get(level, null)
	bot.log_line("%s still %s: %s; level %s, hour %.2f (light %.3f), knob %s, ambient energy set %s; camera %s; %s; lantern dark at my cell %s, my face light %s, my emit_light %.2f; me %s" % [
		TAG, name, path if path != "" else "(none)", level, DayNight.hour(DayNight.now()), DayNight.light,
		("%.2f" % float(knob)) if knob != null else "none (level.json's %s)" % ((view.get("_terrain") as Dictionary).get("day_ambient", "unset, INSIDE_DAY_AMBIENT") if view != null else "-"),
		energy, camera, inside, dark, face, float(bot.me().get("emit_light")) if bot.me() != null else 0.0, bot.cell()])


## A key pressed as a player presses it, through Input (the click scheme's W and S are read held), then let go.
func _press(bot: Node, key: Key, frames := 4) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await bot.frames(frames)


## The link in my client's level to [param zone] nearest me, or (-1, -1).
func _link(bot: Node, zone: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	for l: Variant in bot.main.level.get("links", []):
		if l is Dictionary and str((l as Dictionary).get("to_map", "")) == zone:
			var c: Vector2i = (l as Dictionary).get("tile", Vector2i(-1, -1))
			if c.x >= 0 and (best.x < 0 or World.distance(c, bot.cell()) < World.distance(best, bot.cell())):
				best = c
	return best
