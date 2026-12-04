extends RefCounted
## The Mughouse's noons (TASK 22, 946 amended (3)): each floor at 12:00 and 21:00, a joined client on a local server with
## the local test player standing in the place, read at its stands in the low view (the low camera at its nearest zoom,
## 0.4, as the look pass's Mughouse stills) and the inside view (671: the overhead, W pressed as a player presses it).
## Stands: the ground floor's common room once (the unchanged reference); upstairs the hall, room_1 (its west window),
## room_3 (no window) and the stair room (the east window); the attic at its arrival and at its far gable end. At one stand
## a floor, at noon: the lantern held lit at the playing zoom (1.0), and my face at zoom 0.4 at the game's yaw and from
## the other side. Every still's line: the level, the hour, the knob's value, the ambient energy the client set, the
## camera (low or overhead, zoom, yaw), the inside view, the lantern's dark at my cell and my face light's energy.
##
## The lantern (a fresh player's is lit, sim/player.gd): at noon every stand's low still twice, the lantern put out
## (_low: the ambient alone) and lit (_low_lit: what a new player sees), the inside view put out (_inside), my face put
## out (_face, _face_back: the FaceLight shows only while the lantern does, so these read the ambient on the face), the
## same pair lit (_face_lit, _face_back_lit, zoom 0.4, the same yaws) and the _lamp still lit: 50 stills a run, noon 36
## and 21:00 14. An _inside still whose own line reads the low camera or the inside view off is VOID and fails the run
## (read only where there is a view, so not headless). At 21:00 every still lit, as a player arrives. The lantern is put out and lit by its own key as
## an input event (Input.parse_input_event), never Main's handler called; emit_light is on every still's line.
## Before every still any window open (a walk's click may land on a body and open its talk bar) is shut with Esc as an
## input event, pressed only while one is open (with none, Esc opens the game menu); the line names what was open.
## W and S are pressed as input events; if the view does not follow, they are held through Main.test_keys_held, which
## is not a key press, and every still shot through that fallback says so on its line.
## Floors are climbed by their stairs (the link walked onto); the console's move only as a logged fallback, and the first
## step inside (from the wilds to the common room) is the console's move, logged.
##
## The sweep (the coordinator's 12, a section a run, TOUR_ONLY or remote_shot.sh's --tour-only): the tour sets the same
## knob --look-inside-day sets, by writing Client3D.inside_day_knob itself (the static dict the flag fills; the tour does
## not call set_inside_day), since a laptop's tour takes no godot args of the caller's:
##   sweep_a: umbrage_tavern_up 0.42, umbrage_tavern_attic 0.40
##   sweep_b: umbrage_tavern_up 0.46, umbrage_tavern_attic 0.44 (the spec file's own values, set by the knob as well)
##   sweep_c: umbrage_tavern_up 0.52, umbrage_tavern_attic 0.50
##   sweep_main: umbrage_tavern_up 0.30, umbrage_tavern_attic 0.10 (main's walls and lantern at noon: energy 0.4125 and
##     0.1375, the lantern's dark 0.625 and 0.875; view_test's row checks those numbers). Not main's floor since the day
##     floor lift: the knob gives the floor a noon of its own, so its ground is lifted to floor_brightness(0.30) by day;
##     main's own look is the stills shot at cc8d25707.
## The knob sets each floor's walls (its ambient energy) and its ground (the day floor lift, inside_floor_lift) together;
## each still's line gives the ground's least (sky_floor) beside the ambient energy.
##   (none): no knob, the level.json's day_ambient.
## Headless (tour.sh without --offscreen) there is no Client3D: the stands are walked and logged, no still is taken.

const TAG := "INSIDE_DAY"
const SWEEPS := {
	"sweep_a": {"umbrage_tavern_up": 0.42, "umbrage_tavern_attic": 0.40},
	"sweep_b": {"umbrage_tavern_up": 0.46, "umbrage_tavern_attic": 0.44},
	"sweep_c": {"umbrage_tavern_up": 0.52, "umbrage_tavern_attic": 0.50},
	"sweep_main": {"umbrage_tavern_up": 0.30, "umbrage_tavern_attic": 0.10},
}
## Main's windows Main.escape shuts, by the names it shuts them in (a CanvasItem shown).
const PANELS := ["admin_panel", "tuning_panel", "_bar", "find_panel", "deal_panel", "note_sheet", "card_page", "town_panel",
		"world_map_panel", "game_menu", "options_panel", "hint_panel"]
## [floor tag, level, [[stand name, cell], ...], the lantern and face stand's name].
const FLOORS := [
	["ground", "umbrage_tavern", [["common", Vector2i(6, 8)]], "common"],
	["up", "umbrage_tavern_up", [["hall", Vector2i(8, 7)], ["room1_window", Vector2i(2, 2)], ["room3_none", Vector2i(14, 2)], ["stair_room", Vector2i(15, 11)]], "hall"],
	["attic", "umbrage_tavern_attic", [["arrival", Vector2i(16, 2)], ["gable_far", Vector2i(1, 4)]], "arrival"],
]
const MUG_DOOR := Vector2i(5, 13)  # The common room's floor inside the street door (the look pass's fallback cell).
const PLAY_ZOOM := 1.0  # The low camera's playing zoom.

var _knob := {}
var _keys_note := ""  # Set while the camera stands where Main.test_keys_held put it (not a key press).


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
				await _stand_stills(bot, f[0], stand[0], hour, stand[0] == f[3])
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
		await _walk(bot, stair, 40.0)
		by_stairs = await bot.until(func() -> bool: return bot.zone() == level, 8.0)
	if not by_stairs:
		bot.log_line("%s NOT on the %s floor by its stairs (me %s in %s); fallback console: %s" % [TAG, ftag, bot.cell(), bot.zone(), await bot.admin("move Tourbot %d %d %s" % [fallback.x, fallback.y, level])])
		await bot.until(func() -> bool: return bot.zone() == level, 15.0)
	await bot.settled()
	bot.log_line("%s on the %s floor %s (%s), me %s" % [TAG, ftag, bot.zone() == level, "by the stairs" if by_stairs else "by the console", bot.cell()])
	return bot.expect(bot.zone() == level, "%s on the Mughouse's %s floor" % [TAG, ftag], "me %s in %s" % [bot.cell(), bot.zone()])


## To [param at] on foot (clicks); the console's move within the floor if the walk fails, logged.
func _to_stand(bot: Node, level: String, stand: String, at: Vector2i) -> void:
	var walked: bool = await _walk(bot, at, 30.0)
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


## A stand's stills at [param hour]. At noon: the lantern out, the low view at the nearest zoom (_low), the inside view
## (_inside, W pressed) and back (S); at the [param face] stand my face from the game's yaw and the other side; then the
## lantern lit, the low view again (_low_lit) and at the face stand my face again (_face_lit, _face_back_lit) and the
## lamp at the playing zoom (_lamp). At 21:00 the
## lantern lit, _low and _inside.
func _stand_stills(bot: Node, ftag: String, stand: String, hour: int, face: bool) -> void:
	var view: Node = bot.main.get("_client3d")
	var noon := hour == 12
	await _lantern(bot, not noon)
	await _zoom(bot, _low_nearest(view))
	await _still(bot, "mug_%s_%s_h%d_low" % [ftag, stand, hour], NAN)
	await _overhead(bot, true)
	await _still(bot, "mug_%s_%s_h%d_inside" % [ftag, stand, hour], NAN)
	await _overhead(bot, false)
	if not noon:
		return
	if face:
		await _face_pair(bot, ftag, stand, "")
	await _lantern(bot, true)
	await _zoom(bot, _low_nearest(view))
	await _still(bot, "mug_%s_%s_h12_low_lit" % [ftag, stand], NAN)
	if face:
		await _face_pair(bot, ftag, stand, "_lit")
		await _zoom(bot, PLAY_ZOOM)
		await _still(bot, "mug_%s_%s_h12_lamp" % [ftag, stand], NAN)


## My face at the nearest zoom from the game's yaw (_face[param tail]) and the other side (_face_back[param tail]), the
## yaw put back after.
func _face_pair(bot: Node, ftag: String, stand: String, tail: String) -> void:
	var view: Node = bot.main.get("_client3d")
	await _zoom(bot, _low_nearest(view))
	var yaw := float(view.get("yaw")) if view != null else 0.0
	await _still(bot, "mug_%s_%s_h12_face%s" % [ftag, stand, tail], NAN)
	await _still(bot, "mug_%s_%s_h12_face_back%s" % [ftag, stand, tail], fposmod(yaw + 180.0, 360.0))
	if view != null:
		for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
			view.set(key, yaw)


## The inside view on ([param on], W) or off (S), the key pressed as an input event; if the view does not follow, the
## key held through Main.test_keys_held (not a key press), logged and marked on every still's line until the next W.
func _overhead(bot: Node, on: bool) -> void:
	var view: Node = bot.main.get("_client3d")
	var key := KEY_W if on else KEY_S
	if on:
		_keys_note = ""
	await _press(bot, key)
	await bot.seconds(1.0)
	if view != null and bool(view.get("overhead")) != on:
		bot.main.set("test_keys_held", "w" if on else "s")
		await bot.frames(4)
		bot.main.set("test_keys_held", "")
		await bot.seconds(1.0)
		_keys_note = "%s held through Main.test_keys_held, not a key press" % ("the inside view by W" if on else "the low view back by S")
		bot.log_line("%s the %s press not read; fallback: %s; overhead %s" % [TAG, "W" if on else "S", _keys_note, view.get("overhead")])
	elif not on:
		_keys_note = ""


## My lantern lit ([param lit]) or put out by its own key, pressed as an input event; logged.
func _lantern(bot: Node, lit: bool) -> void:
	if bot.me() == null:
		return
	var was := float(bot.me().get("emit_light")) > 0.0
	if was != lit:
		await _press(bot, Keys.code("lantern") as Key)
		await bot.until(func() -> bool: return (float(bot.me().get("emit_light")) > 0.0) == lit, 3.0)
	var now := float(bot.me().get("emit_light")) > 0.0
	bot.log_line("%s my lantern %s (it was %s, %s): emit_light %.2f" % [TAG, "lit" if now else "out", "lit" if was else "out",
			"its key pressed" if was != lit else "no key needed", float(bot.me().get("emit_light"))])
	bot.expect(now == lit, "%s my lantern %s by its key" % [TAG, "lit" if lit else "out"], "emit_light %.2f" % float(bot.me().get("emit_light")))


## The windows open now (PANELS, the barter window, a chest's or companion's pack, the pack, the big map).
func _open_panels(bot: Node) -> Array[String]:
	var out: Array[String] = []
	for name: String in PANELS:
		var p: Variant = bot.main.get(name)
		if p is CanvasItem and (p as CanvasItem).visible:
			out.append(name)
	var barter: Variant = bot.main.get("barter_panel")
	if barter is Object and (barter as Object).has_method("is_open") and bool((barter as Object).call("is_open")):
		out.append("barter_panel")
	var pack: Variant = bot.main.get("pack_panel")
	if pack is Object:
		if (pack as Object).get("other") != null:
			out.append("pack_panel (another's)")
		if bool((pack as Object).get("shown")):
			out.append("pack_panel")
	var minimap: Variant = bot.main.get("minimap")
	if minimap is Object and bool((minimap as Object).get("big")):
		out.append("minimap (big)")
	return out


## Every open window shut by Esc as an input event, pressed only while one is open; what was open, for the still's line.
func _shut_panels(bot: Node) -> String:
	var was := _open_panels(bot)
	for i: int in 8:
		if _open_panels(bot).is_empty():
			break
		await _press(bot, KEY_ESCAPE)
		await bot.frames(2)
	var left := _open_panels(bot)
	if not was.is_empty():
		bot.log_line("%s windows open before a still: %s; shut by Esc, still open %s" % [TAG, was, left])
	return "windows open none" if was.is_empty() else "windows open %s (shut by Esc; left %s)" % [was, left]


## The low camera's nearest zoom (Client3D.LOW_ZOOM_MIN, 0.4).
## On foot to [param at] (or through a link off this floor), most [param seconds]: true if there. Every walk is on the
## low camera at the playing zoom (1.0), and clicked a leg at a time: the farthest cell of the route (at most
## bot.CLICK_LEG along) whose ground point is on the screen (bot.screen_point not NaN), handed to bot.walk_to, whose
## own click then has a point to press (the sweep's first laptop run, 11-29: every walk from the stills' zoom 0.4
## clicked a cell off the screen and was refused, so the floors were reached by the console). No leg on the screen,
## or three legs that leave me where I stood: false, and the caller's console fallback runs (a FAIL). Headless has no
## view and no screen point: bot.walk_to has the whole walk, as before.
func _walk(bot: Node, at: Vector2i, seconds: float) -> bool:
	var view: Node = bot.main.get("_client3d")
	if view == null or DisplayServer.get_name() == "headless":
		return await bot.walk_to(at, 0, seconds)
	await _zoom(bot, PLAY_ZOOM)
	var from_zone: String = bot.zone()
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	var stuck := 0
	while Time.get_ticks_msec() < until:
		if bot.zone() != from_zone:
			return true
		if bot.cell() == at:
			return true
		var route: Array = World.walk_path(bot.cell(), at, bot.me())
		var leg := Vector2i(-1, -1)
		for i: int in range(mini(route.size(), _click_leg(bot)) - 1, -1, -1):
			if not is_nan((bot.screen_point(route[i]) as Vector2).x):
				leg = route[i]
				break
		bot.log_line("%s walk leg toward %s from %s: %s (route %d cells)" % [TAG, at, bot.cell(), leg if leg.x >= 0 else "no cell of the route on the screen", route.size()])
		if leg.x < 0:
			return false
		var was: Vector2i = bot.cell()
		await bot.walk_to(leg, 0, minf(20.0, float(until - Time.get_ticks_msec()) / 1000.0))
		if bot.cell() == was and bot.zone() == from_zone:
			stuck += 1
			if stuck >= 3:
				return false
		else:
			stuck = 0
	return bot.zone() != from_zone or bot.cell() == at


## bot.gd's CLICK_LEG, read from its script (24 if it has none).
func _click_leg(bot: Node) -> int:
	return int((bot.get_script() as Script).get_script_constant_map().get("CLICK_LEG", 24))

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
	var panels: String = await _shut_panels(bot)
	var path: String = await bot.still(name, yaw, true)
	var level: String = bot.zone()
	var energy := "-"
	var least := "-"
	var inside := "the inside view ?"
	var dark := "-"
	var face := "-"
	var camera := "-"
	if view != null:
		var terrain: Dictionary = view.get("_terrain")
		level = str(terrain.get("level", ""))
		var env: Environment = view.get("_environment")
		energy = "%.4f" % env.ambient_light_energy if env != null else "-"
		var ground: ShaderMaterial = view.get("_ground_shader_material")
		least = "%.4f (base %s)" % [float(ground.get_shader_parameter("sky_floor")), ground.get_shader_parameter("sky_floor_base")] if ground != null else "-"
		var r: Rect2i = view.call("inside_building")
		inside = "the inside view off" if not r.has_area() else "the inside view on %s" % r
		dark = "%.4f" % float(view.call("_lantern_dark_at", bot.cell()))
		var pup: Node3D = (view.get("_puppets") as Dictionary).get(bot.me().id) if bot.me() != null else null
		var light := pup.get_node_or_null("FaceLight") as OmniLight3D if pup != null else null
		face = ("%.4f%s" % [light.light_energy, "" if light.visible else " (hidden)"]) if light != null else "none"
		camera = "%s, zoom %.2f, yaw %.1f, pitch %s" % ["overhead" if bool(view.get("overhead")) else "low", float(view.get("zoom")), float(view.get("yaw")), view.get("pitch")]
	# An _inside still read as the low camera or with the inside view off shows what it is not named for: VOID, and the
	# run fails. Headless (no view) nothing is read and nothing is judged.
	var void_mark := ""
	if name.ends_with("_inside") and view != null:
		var held := bool(view.get("overhead")) and (view.call("inside_building") as Rect2i).has_area()
		if not held:
			void_mark = "VOID "
		bot.expect(held, "%s still %s in the inside view (overhead, the inside view on)" % [TAG, name], "camera %s; %s" % [camera, inside])
	var knob: Variant = Client3D.inside_day_knob.get(level, null)
	bot.log_line("%s %sstill %s: %s; level %s, hour %.2f (light %.3f), knob %s, ambient energy set %s, the ground's least %s; camera %s; %s; lantern dark at my cell %s, my face light %s, my emit_light %.2f; me %s; %s; keys %s" % [
		TAG, void_mark, name, path if path != "" else "(none)", level, DayNight.hour(DayNight.now()), DayNight.light,
		("%.2f" % float(knob)) if knob != null else "none (level.json's %s)" % ((view.get("_terrain") as Dictionary).get("day_ambient", "unset, INSIDE_DAY_AMBIENT") if view != null else "-"),
		energy, least, camera, inside, dark, face, float(bot.me().get("emit_light")) if bot.me() != null else 0.0, bot.cell(), panels,
		"pressed as input events" if _keys_note == "" else _keys_note])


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
