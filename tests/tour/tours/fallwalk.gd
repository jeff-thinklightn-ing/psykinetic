extends RefCounted
## A walk at once after a re-join (physics, TASK 23, 12-04; 689 amended (14)): the probe that found the free count fault
## on the game's own fall, kept as its look. No suite test loads it.
##   sh tools/heavy_job.sh run <tree> scene -- env TOUR_SERVER_ARGS="--test-hp --run-marker=9031" sh tools/tour.sh fallwalk
## It strikes with the console's "hp Tourbot 0" (786 amended: a lethal blow through World.damage, so the game's own fall
## runs: downed 100 ticks, bled, and the temple keeper's near-death return re-joining the body in the same tick), which the
## server answers only with --test-hp beside a --run-marker: without them "hp" is an unknown command and nothing falls.
## Four falls with the keys "w" held through them, three walked by a click and clicked again at once after the return, and
## three rooms rebuilt under a walking body, two with the keys held and one by a click, clicked again at once after (the
## console's "zone reset wilds": Main._start_level, as the R key's reset). After each, every 0.25 s: the tile the server holds, my drawn place, my replay's count against the
## server's acked (FreeNet.Own) and its correction. A try walks when the server's tile leaves its cell within 0.6 s of the
## return and the drawn body never steps back against its way over 0.1 of a cell; "FALLWALK <try>: WALKED" or "STOOD".
## Before 689 amended (14) 2 of 4 key falls stood 10.9 to 11.1 s (drawn running ahead and snapping back) and both rebuilds
## 1.0 to 1.3 s. Nothing of a player's id in a line.
## TASK 24 (12-08, the Lenovo's fallwalk244): a clicked try's setup click went to CLICK_TO, 10 cells off and off the laptop's screen, so
## it was never pressed: the body stood, the blow on a standing body new from the console's move felled nothing, and the tour waited its
## 240 s out. Now the setup click is the farthest cell toward CLICK_TO that is on the screen (verify's _lp_pick, as its walks), a try
## is struck only while I walk (the server's tile off FROM), and one not walking, or not felled within 20 s, is VOID: named, never
## counted as walked.
## Windowed (a laptop's remote_shot.sh --tour fallwalk, TASK 24, 12-08): a clip round each return, a frame of the window each
## 66 ms at half its size, from 1 s before the re-join (kept rolling while she is down) through the watch and 1 s after it, in
## clip_fallwalk/<try>/NNN.png with times.txt: each frame's time on the run's log clock (the report's seconds), the tick, the
## server's tile, the drawn place and my clip's name. Headless, no frames.

const TAG := "FALLWALK"
const FROM := Vector2i(228, 207)
const CLICK_TO := Vector2i(218, 217)
var _v: Object
var _tries := 0
var _walked := 0
var _void: Array = []
var _frames: Array = []  # [Image, its times.txt line]
var _grab_at := -100000
const GRAB_MS := 66
# No grab for this long after a re-join (the coordinator, 12-10: fallwalk244c's one miss had a 377.5 ms grab on the re-join's
# first frame; the walk is read with no grab in its first second).
const QUIET_MS := 1000
var _quiet_until := 0
const BEFORE_FRAMES := 15  # About 1 s before the re-join.


func run(bot: Node) -> void:
	_v = load("res://tests/tour/tours/verify.gd").new()
	await bot.admin("hour 12")
	await bot.settled()
	for k in 4:
		await _fall(bot, "keys", k + 1)
	for k in 3:
		await _fall(bot, "click", k + 1)
	for k in 2:
		await _reset(bot, "keys", k + 1)
	await _reset(bot, "click", 1)
	bot.log_line("%s verdict: %d of %d tries walked within 0.6 s with no step back; void %d %s; server script errors %d" % [TAG, _walked, _tries,
		_void.size(), _void, bot.server_lines("SCRIPT ERROR").size()])
	bot.expect(_walked == _tries, "every try walked at once after its re-join")
	bot.expect(_void.is_empty(), "every try walking when struck or rebuilt (void: %s)" % [_void])


func _count(bot: Node) -> String:
	var me: Variant = bot.me()
	var own: Variant = me.get("free_view") if me != null else null
	if not own is Main.FreeNet.Own:
		return "no replay (%s)" % own
	var pend: Array = own.pending
	return "next %d, %d unapplied, the server's acked %s" % [own.next_seq, pend.size(), (own.server as Dictionary).get("acked", "-")]


## Walking [param way] from the re-join: up to 4 s, when the server's tile first leaves where it was, the drawn body's
## largest step back against [param way] between samples, the largest correction; one verdict line.
func _watch(bot: Node, label: String, way: Vector2) -> void:
	var me: Player = bot.me()
	var own: Variant = me.get("free_view")
	var tile0 := me.tile
	var t0: int = bot.now_msec()
	var left_at := -1.0
	var back := 0.0
	var err := 0.0
	var last: Vector2 = own.shown(me)
	var samples: Array = []
	while bot.now_msec() - t0 < 4000 and is_instance_valid(me):
		var p: Vector2 = own.shown(me)
		back = maxf(back, -(p - last).dot(way))
		last = p
		err = maxf(err, (own.error as Vector2).length())
		if left_at < 0.0 and me.tile != tile0:
			left_at = (bot.now_msec() - t0) / 1000.0
		if samples.size() < 12:
			samples.append("%.2f drawn %s tile %s next %d acked %s" % [(bot.now_msec() - t0) / 1000.0, p, me.tile, own.next_seq,
				(own.server as Dictionary).get("acked", "-")])
		if left_at >= 0.0 and bot.now_msec() - t0 > 1500:
			break
		await _grab_for(bot, 250)
	await _grab_for(bot, 1000)
	var walked := left_at >= 0.0 and left_at <= 0.6 and back <= 0.1
	_tries += 1
	_walked += 1 if walked else 0
	bot.log_line("%s: %s (the server's tile left %s after %s; the largest step back %.2f, correction %.2f); %s" % [label,
		"WALKED" if walked else "STOOD", tile0, "%.2f s" % left_at if left_at >= 0.0 else "NEVER in 4 s", back, err, samples])


func _fall(bot: Node, how: String, k: int) -> void:
	var controls0: String = Net.controls  # Put back as it was after the try.
	var label := "%s %s %d" % [TAG, how, k]
	await _v._pl_go(bot, FROM)
	await bot.settled()
	await bot.seconds(1.0)
	if how == "keys":
		Net.controls = "wasd"
		bot.main.set("test_keys_held", "w")
	else:
		await _setup_click(bot, label)
	await bot.seconds(0.8)
	var me0: Variant = bot.me()
	if not await _walking(bot, label, how):
		Net.controls = controls0
		return
	bot.log_line("%s: walking at %s, %s: struck to 0 now" % [label, bot.cell(), _count(bot)])
	var t0: int = bot.now_msec()
	await bot.admin("hp Tourbot 0")
	_frames.clear()
	if not await bot.until(func() -> bool: return bot.me() == null or not is_same(bot.me(), me0) or int(bot.me().get("hp")) <= 0, 20.0):
		_void.append("%s: not felled in 20 s (hp %s)" % [label, bot.me().get("hp")])
		bot.log_line("%s: VOID: not felled within 20 s of the blow (hp %s, at %s)" % [label, bot.me().get("hp"), bot.cell()])
		bot.main.set("test_keys_held", "")
		Net.controls = controls0
		return
	while bot.now_msec() - t0 < 240000 and not (bot.me() != null and not is_same(bot.me(), me0) and bot.me().get("free_view") is Main.FreeNet.Own):
		await _grab_for(bot, 0)
		if _frames.size() > BEFORE_FRAMES:
			_frames = _frames.slice(_frames.size() - BEFORE_FRAMES)
	_grab_mark(bot, "the re-join")
	bot.log_line("%s: back at %s in %s after %.1f s; at once %s; the server: %s" % [label, bot.cell(), bot.zone(), (bot.now_msec() - t0) / 1000.0,
		_count(bot), bot.server_lines("brought back").slice(-1)])
	var way := Main.wasd_vector(Main.key_vector("w"), 0.0).normalized()
	if how == "click":
		var to: Vector2i = bot.cell() + Vector2i(-3, -3)
		await bot.click(to)
		way = (Vector2(to) - Vector2(bot.cell())).normalized()
	await _watch(bot, label, way)
	_save_clip(bot, label)
	if how == "keys":
		bot.main.set("test_keys_held", "")
		Net.controls = controls0
	await bot.seconds(1.0)


func _reset(bot: Node, how: String, k: int) -> void:
	var controls0: String = Net.controls  # Put back as it was after the try.
	var label := "%s reset %s %d" % [TAG, how, k]
	await _v._pl_go(bot, FROM)
	await bot.settled()
	await bot.seconds(1.0)
	if how == "keys":
		Net.controls = "wasd"
		bot.main.set("test_keys_held", "w")
	else:
		await _setup_click(bot, label)
	await bot.seconds(0.8)
	var me0: Variant = bot.me()
	if not await _walking(bot, label, how):
		Net.controls = controls0
		return
	bot.log_line("%s: walking at %s, %s: the room rebuilt now (%s)" % [label, bot.cell(), _count(bot), str(await bot.admin("zone reset wilds")).left(60)])
	_frames.clear()
	var t1: int = bot.now_msec()
	while bot.now_msec() - t1 < 30000 and not (bot.me() != null and not is_same(bot.me(), me0) and bot.me().get("free_view") is Main.FreeNet.Own):
		await _grab_for(bot, 0)
		if _frames.size() > BEFORE_FRAMES:
			_frames = _frames.slice(_frames.size() - BEFORE_FRAMES)
	_grab_mark(bot, "the re-made body")
	bot.log_line("%s: re-made at %s, at once %s" % [label, bot.cell(), _count(bot)])
	var way := Main.wasd_vector(Main.key_vector("w"), 0.0).normalized()
	if how == "click":
		var to: Vector2i = bot.cell() + Vector2i(-3, -3)
		await bot.click(to)
		way = (Vector2(to) - Vector2(bot.cell())).normalized()
	await _watch(bot, label, way)
	_save_clip(bot, label)
	bot.main.set("test_keys_held", "")
	Net.controls = controls0
	await bot.seconds(1.0)


## The run's log clock (bot.log_line's seconds), for a frame's time.
func _log_s(bot: Node) -> float:
	return (bot.now_msec() - int(bot.get("_started_msec"))) / 1000.0


## Frames for [param ms] (0: one frame's wait), one each GRAB_MS, windowed only.
func _grab_for(bot: Node, ms: int) -> void:
	var t0: int = bot.now_msec()
	while true:
		await bot.frames(1)
		if DisplayServer.get_name() != "headless" and bot.now_msec() - _grab_at >= GRAB_MS and _frames.size() < 400 and bot.now_msec() >= _quiet_until:
			_grab_at = bot.now_msec()
			await RenderingServer.frame_post_draw
			# The grab's own cost, in its line (fallwalk244b, 12-09: every try had 0.4 to 0.55 s client stalls, ticks +0 or +1, that
			# fallwalk244 without grabs never had): the readback timed, the halving left to the save (_save_clip), after the watch.
			var g0 := Time.get_ticks_usec()
			var img: Image = bot.get_viewport().get_texture().get_image()
			var grab_ms := (Time.get_ticks_usec() - g0) / 1000.0
			if img != null and not img.is_empty():
				var me: Variant = bot.me()
				var own: Variant = me.get("free_view") if me != null else null
				var drawn: Variant = own.shown(me) if own is Main.FreeNet.Own else "-"
				_frames.append([img, "%.3f tick %d tile %s drawn %s clip %s grab %.1f ms frame %.1f ms" % [_log_s(bot), World.tick,
					me.tile if me != null else "-", drawn, _clip(bot), grab_ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]])
		if bot.now_msec() - t0 >= ms:
			return


## A line in the clip's times.txt where [param what] happened (no frame).
func _grab_mark(bot: Node, what: String) -> void:
	_frames.append([null, "--- %.3f tick %d %s; no grab for %d ms after it" % [_log_s(bot), World.tick, what, QUIET_MS]])
	_quiet_until = bot.now_msec() + QUIET_MS


## My body's clip by its name (the puppet's rig), or "-".
func _clip(bot: Node) -> String:
	var view: Node = bot.main.get("_client3d")
	if view == null or bot.me() == null:
		return "-"
	var pup: Variant = _v._fl_puppet(view, bot.me())
	var rig: Variant = (pup as Node3D).get_meta("rig") if pup is Node3D and (pup as Node3D).has_meta("rig") else null
	return str((rig as AnimRig).base_clip()) if rig is AnimRig else "-"


## The try's frames saved (after the watch: saved mid-run they stall it) in clip_fallwalk/<try>/, one line naming them.
func _save_clip(bot: Node, label: String) -> void:
	if DisplayServer.get_name() == "headless":
		_frames.clear()
		return
	var folder: String = (bot.own_dir() as String).path_join("clip_fallwalk").path_join(label.trim_prefix(TAG + " ").replace(" ", "_"))
	DirAccess.make_dir_recursive_absolute(folder)
	var saved := 0
	var n := 0
	var lines: PackedStringArray = []
	for f: Array in _frames:
		if f[0] == null:
			lines.append(f[1])
			continue
		var img: Image = f[0]
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		if img.save_png(folder.path_join("%03d.png" % n)) == OK:
			saved += 1
		lines.append("%03d %s" % [n, f[1]])
		n += 1
	var times := FileAccess.open(folder.path_join("times.txt"), FileAccess.WRITE)
	if times != null:
		times.store_string("# frame, seconds on the run's log clock, the tick, the server's tile, my drawn place, my clip, the grab's own readback ms and the frame's process ms; --- lines mark the re-join
%s
" % "
".join(lines))
		times.close()
	bot.log_line("%s: clip %d of %d frames saved in %s" % [label, saved, n, folder])
	_frames.clear()



## The setup's click toward CLICK_TO: the farthest cell of my route there on the screen (verify's _lp_pick: zoom out, then the yaw
## turned, each logged), pressed as a player presses it (bot.click); logged.
func _setup_click(bot: Node, label: String) -> void:
	# Headless there is no screen: the click goes to CLICK_TO itself, as before.
	var c: Vector2i = CLICK_TO if DisplayServer.get_name() == "headless" else await _v._lp_pick(bot, CLICK_TO)
	bot.log_line("%s: the setup click toward %s on %s (on the screen: %s)" % [label, CLICK_TO, c, c.x >= 0])
	if c.x >= 0:
		await bot.click(c)


## Whether I am walking (the server's tile off FROM) before the blow or rebuild; else the try is VOID, named, keys let go.
func _walking(bot: Node, label: String, how: String) -> bool:
	if await bot.until(func() -> bool: return bot.cell() != FROM, 1.0):
		return true
	_void.append("%s: not walking" % label)
	bot.log_line("%s: VOID: not walking (still on %s after the %s, %s): no blow, no rebuild" % [label, FROM, "keys" if how == "keys" else "click", _count(bot)])
	bot.main.set("test_keys_held", "")
	return false
