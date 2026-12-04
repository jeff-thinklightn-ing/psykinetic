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

const TAG := "FALLWALK"
const FROM := Vector2i(228, 207)
const CLICK_TO := Vector2i(218, 217)
var _v: Object
var _tries := 0
var _walked := 0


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
	bot.log_line("%s verdict: %d of %d tries walked within 0.6 s with no step back; server script errors %d" % [TAG, _walked, _tries,
		bot.server_lines("SCRIPT ERROR").size()])
	bot.expect(_walked == _tries, "every try walked at once after its re-join")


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
		await bot.seconds(0.25)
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
		await bot.click(CLICK_TO)
	await bot.seconds(0.8)
	var me0: Variant = bot.me()
	bot.log_line("%s: walking at %s, %s: struck to 0 now" % [label, bot.cell(), _count(bot)])
	var t0: int = bot.now_msec()
	await bot.admin("hp Tourbot 0")
	await bot.until(func() -> bool: return bot.me() != null and not is_same(bot.me(), me0) and bot.me().get("free_view") is Main.FreeNet.Own, 240.0)
	bot.log_line("%s: back at %s in %s after %.1f s; at once %s; the server: %s" % [label, bot.cell(), bot.zone(), (bot.now_msec() - t0) / 1000.0,
		_count(bot), bot.server_lines("brought back").slice(-1)])
	var way := Main.wasd_vector(Main.key_vector("w"), 0.0).normalized()
	if how == "click":
		var to: Vector2i = bot.cell() + Vector2i(-3, -3)
		await bot.click(to)
		way = (Vector2(to) - Vector2(bot.cell())).normalized()
	await _watch(bot, label, way)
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
		await bot.click(CLICK_TO)
	await bot.seconds(0.8)
	var me0: Variant = bot.me()
	bot.log_line("%s: walking at %s, %s: the room rebuilt now (%s)" % [label, bot.cell(), _count(bot), str(await bot.admin("zone reset wilds")).left(60)])
	await bot.until(func() -> bool: return bot.me() != null and not is_same(bot.me(), me0) and bot.me().get("free_view") is Main.FreeNet.Own, 30.0)
	bot.log_line("%s: re-made at %s, at once %s" % [label, bot.cell(), _count(bot)])
	var way := Main.wasd_vector(Main.key_vector("w"), 0.0).normalized()
	if how == "click":
		var to: Vector2i = bot.cell() + Vector2i(-3, -3)
		await bot.click(to)
		way = (Vector2(to) - Vector2(bot.cell())).normalized()
	await _watch(bot, label, way)
	bot.main.set("test_keys_held", "")
	Net.controls = controls0
	await bot.seconds(1.0)
