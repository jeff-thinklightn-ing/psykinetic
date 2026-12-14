extends RefCounted
## items' joined measure of 619 amended (5) (TASK 15, 2026-11-25; never
## committed): a stack of three bundles of one kind in the off hand, the first
## spent to the back by Brand the Ox's hammer (a blunt blow wears the bundle in
## hand, World._wear_bundle), then a relog, a death and its bringing back, and
## a trip to another zone and back, each with the off hand's count and leading
## bundle read on this joined client before and after. Then, the two rows: a
## bundle picked up with the bow out (F), and a double-click on the pack's
## arrows with the bow in hand. A local test server (tools/tour.sh) with
## --test-hp only: --test-foe sets the hands at every join and bringing back,
## so it cannot be used here. The pack's moves, I, F, G and Shift are input
## events (Input.parse_input_event); the walks are the bot's clicks; the relog
## is Net.shutdown and Main._reconnect (no key logs out); the death is the
## console's "hp Tourbot 0" and the trip the console's "move" (Main.travel, as
## a link). One kind a event (arrows, barbed, flame): a gift goes onto a stack
## of its kind first, so a second three of one kind would join the first.

var bot: Node
var rows: Array[String] = []


func _say(text: String) -> void:
	bot.log_line("ARROWREC " + text)


func _key_event(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(keycode: Key) -> void:
	_key_event(keycode, true)
	await bot.frames(3)
	_key_event(keycode, false)
	await bot.frames(3)


func _collect(node: Node, out: Array) -> void:
	if node is Control and "index" in node and "mine" in node:
		out.append(node)
	for c in node.get_children():
		_collect(c, out)


func _point(slot: int) -> Variant:
	var out: Array = []
	_collect(bot.main.pack_panel, out)
	for s: Control in out:
		if bool(s.get("mine")) and int(s.get("index")) == slot and s.is_visible_in_tree():
			var xf: Transform2D = s.get_viewport().get_screen_transform() * s.get_global_transform_with_canvas()
			return xf * (s.size / 2.0)
	return null


func _mouse(p: Vector2, pressed: Variant, mask: int, relative := Vector2.ZERO, double := false) -> void:
	var ev: InputEvent
	if pressed == null:
		var mv := InputEventMouseMotion.new()
		mv.button_mask = mask
		mv.relative = relative
		ev = mv
	else:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.button_mask = mask
		mb.double_click = double
		ev = mb
	(ev as InputEventMouse).position = p
	(ev as InputEventMouse).global_position = p
	Input.parse_input_event(ev)


func _pack_open() -> void:
	if not bot.main.pack_panel.shown:
		await _tap(KEY_I)
		await bot.seconds(0.4)


## A drag of square [param from] onto [param to]; [param one]: Shift held, one unit.
func _drag(from: int, to: int, one := false) -> bool:
	await _pack_open()
	var a: Variant = _point(from)
	var b: Variant = _point(to)
	if a == null or b == null:
		_say("drag %d -> %d: no square on the screen" % [from, to])
		return false
	if one:
		_key_event(KEY_SHIFT, true)
		await bot.frames(2)
	_mouse(a, null, 0)
	await bot.frames(2)
	_mouse(a, true, MOUSE_BUTTON_MASK_LEFT)
	await bot.frames(2)
	var was: Vector2 = a
	for k in range(1, 11):
		var at: Vector2 = (a as Vector2).lerp(b, k / 10.0)
		_mouse(at, null, MOUSE_BUTTON_MASK_LEFT, at - was)
		was = at
		await bot.frames(2)
	_mouse(b, false, 0)
	await bot.frames(3)
	if one:
		_key_event(KEY_SHIFT, false)
		await bot.frames(2)
	await bot.seconds(1.2)
	return true


func _double_click(slot: int) -> bool:
	await _pack_open()
	var p: Variant = _point(slot)
	if p == null:
		_say("double-click %d: no square on the screen" % slot)
		return false
	_mouse(p, null, 0)
	await bot.frames(2)
	for n in 2:
		_mouse(p, true, MOUSE_BUTTON_MASK_LEFT, Vector2.ZERO, n == 1)
		await bot.frames(2)
		_mouse(p, false, 0)
		await bot.frames(2)
	await bot.seconds(1.2)
	return true


## Square [param slot] as this client has it: its item, count and the first line of its note.
func _sq(slot: int) -> String:
	var me: GridEntity = bot.me()
	if me == null:
		return "(no body)"
	if slot < 0 or slot >= me.slots.size() or str(me.slots[slot]).is_empty():
		return "empty"
	var counts: PackedInt32Array = me.slot_counts
	var notes: Array = Array(me.slot_notes) if "slot_notes" in me else []
	var count: int = counts[slot] if slot < counts.size() else -1
	var note: String = str(notes[slot]).split("\n")[0] if slot < notes.size() else ""
	return "%s x%d (%s)" % [me.slots[slot], count, note]


func _count(slot: int) -> int:
	var me: GridEntity = bot.me()
	if me == null or slot >= me.slots.size() or str(me.slots[slot]).is_empty():
		return 0
	var counts: PackedInt32Array = me.slot_counts
	return counts[slot] if slot < counts.size() else -1


func _all() -> String:
	var me: GridEntity = bot.me()
	if me == null:
		return "(no body)"
	var parts: Array[String] = []
	for i in me.slots.size():
		if not str(me.slots[i]).is_empty():
			parts.append("%d:%s" % [i, _sq(i)])
	return ", ".join(parts)


func _find(item: String, pack_only := true) -> int:
	var me: GridEntity = bot.me()
	for i in me.slots.size():
		if pack_only and i >= Items.RIGHT_HAND:
			continue
		if str(me.slots[i]) == item:
			return i
	return -1


func _free_pack() -> int:
	var me: GridEntity = bot.me()
	for i in Items.RIGHT_HAND:
		if str(me.slots[i]).is_empty():
			return i
	return -1


## The bow in the right hand, the off hand empty, three of [param kind] given
## (onto the pack) and dragged whole onto the off hand.
func _arm(kind: String) -> bool:
	await _pack_open()
	var off: int = Items.LEFT_HAND
	if not str(bot.me().slots[off]).is_empty():
		await _drag(off, _free_pack())
	if str(bot.me().slots[Items.RIGHT_HAND]) != "bow":
		var b := _find("bow")
		if b >= 0:
			await _drag(b, Items.RIGHT_HAND)
	_say("console: %s" % await bot.admin("give Tourbot %s 3" % kind))
	await bot.seconds(1.5)
	var at := _find(kind)
	if at >= 0:
		await _drag(at, off)
	_say("armed %s: %s" % [kind, _all()])
	return str(bot.me().slots[Items.RIGHT_HAND]) == "bow" and str(bot.me().slots[off]) == kind and _count(off) == 3


## Brand the Ox's hammer on me till the off hand's first bundle is spent and
## goes to the back (the note jumps back up), hp kept up by the console.
func _spend(kind: String, at_once := false) -> bool:
	if bot.zone() != "barrow":
		_say("console: %s" % await bot.admin("move Tourbot 31 8 barrow"))
		await bot.until(func() -> bool: return bot.zone() == "barrow" and bot.me() != null, 40.0)
		await bot.settled()
		await _pack_open()
	for name: String in ["crake", "mott", "nabb", "wicket", "fenn", "rook", "sedge", "tull"]:
		await bot.admin("strike Tourbot %s" % name)  # His band, so the hammer is the one blow.
	var brutes: String = await bot.admin("bodies barrow robber_brute")
	var m := RegEx.create_from_string("body key \\S+ at (\\d+),(\\d+)").search(brutes)
	if m == null:
		_say("no brute: %s" % brutes.replace("\n", " | "))
		return false
	var brand := Vector2i(int(m.get_string(1)), int(m.get_string(2)))
	var off: int = Items.LEFT_HAND
	var notes: Array[String] = [_sq(off)]
	var wear0: int = bot.server_lines("wear: ").size()
	var t0: int = Time.get_ticks_msec()
	var spent := false
	_say("to Brand at %s from %s" % [brand, bot.cell()])
	while Time.get_ticks_msec() - t0 < 240000 and not spent:
		if bot.me() == null:
			await bot.seconds(0.5)
			continue
		if World.distance(bot.cell(), brand) > 1:
			await bot.walk_to(brand, 1, 6.0)
		await bot.seconds(0.4)
		if bot.me() != null and int(bot.me().hp) < 12:
			await bot.admin("hp Tourbot 20")
		var now := _sq(off)
		if now != notes[-1]:
			notes.append(now)
		spent = notes.size() >= 3 and "10 of 10" in now and not "10 of 10" in notes[-2]
		if spent and at_once:
			# The death straight after the reorder: nothing between (no travel, no leave) writes the record.
			_say("death at once BEFORE: the off hand %s; all %s; last wear %s" % [now, _all(), bot.server_lines("wear: ").slice(-1)])
			_say("console: %s" % await bot.admin("hp Tourbot 0"))
			return true
		var found: GridEntity = bot.find("Brand")
		if found != null and is_instance_valid(found):
			brand = found.tile
	_say("console: %s" % await bot.admin("move Tourbot 31 8 barrow"))  # Away from the hammer.
	await bot.seconds(2.0)
	await bot.admin("hp Tourbot 20")
	var wear: Array[String] = bot.server_lines("wear: ")
	_say("%s spent %s in %d s: the off hand in turn %s; wear lines %s" % [kind, spent, (Time.get_ticks_msec() - t0) / 1000,
			" -> ".join(notes), wear.slice(wear0).map(func(s: String) -> String: return s.strip_edges())])
	return spent


## A line typed in the chat box as a player types it: Enter opens it, a key a
## letter, Enter sends it (Main's text_submitted, _send_chat).
func _type_line(text: String) -> void:
	await _tap(KEY_ENTER)
	await bot.frames(3)
	for ch in text:
		var ev := InputEventKey.new()
		var code: int = ch.to_upper().unicode_at(0)
		if ch == " ":
			code = KEY_SPACE
		ev.keycode = code as Key
		ev.physical_keycode = ev.keycode
		ev.unicode = ch.unicode_at(0)
		ev.pressed = true
		Input.parse_input_event(ev)
		await bot.frames(1)
		var up := ev.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		await bot.frames(1)
	await _tap(KEY_ENTER)
	await bot.seconds(1.0)


func _event(tag: String) -> void:
	var off: int = Items.LEFT_HAND
	var before := _sq(off)
	_say("%s BEFORE: the off hand %s; all %s; zone %s %s" % [tag, before, _all(), bot.zone(), bot.cell()])
	var joins0: int = bot.server_lines("joined as").size()
	match tag:
		"relog":
			Net.shutdown()
			bot.main._reconnect()
			await bot.joined(60)
		"death":
			_say("console: %s" % await bot.admin("hp Tourbot 0"))
			await bot.until(func() -> bool: return bot.server_lines("joined as").size() > joins0 and bot.me() != null and int(bot.me().hp) > 0, 240.0)
		"trip":
			var home: String = bot.zone()
			var at: Vector2i = bot.cell()
			var there := "barrow" if home == "wilds" else "wilds"
			var cell_there := Vector2i(31, 8) if there == "barrow" else Vector2i(190, 219)
			_say("console: %s" % await bot.admin("move Tourbot %d %d %s" % [cell_there.x, cell_there.y, there]))
			await bot.until(func() -> bool: return bot.zone() == there and bot.me() != null, 40.0)
			await bot.settled()
			await bot.seconds(1.5)
			_say("trip: in %s at %s, the off hand %s" % [bot.zone(), bot.cell(), _sq(off)])
			_say("console: %s" % await bot.admin("move Tourbot %d %d %s" % [at.x, at.y, home]))
			await bot.until(func() -> bool: return bot.zone() == home and bot.me() != null, 40.0)
	await bot.settled()
	await bot.seconds(2.0)
	var after := _sq(off)
	var said: Array[String] = bot.server_lines("joined as")
	_say("%s AFTER: the off hand %s; all %s; zone %s %s; joins %s" % [tag, after, _all(), bot.zone(), bot.cell(),
			said.slice(joins0).map(func(s: String) -> String: return s.strip_edges())])
	rows.append("%s: before %s | after %s" % [tag, before, after])


func run(the_bot: Node) -> void:
	bot = the_bot
	await bot.settled()
	await _pack_open()
	_say("console: %s" % await bot.admin("give Tourbot bow"))
	await bot.seconds(1.5)
	# Rhea told to wait here (Main.travel leaves a companion who stays put behind), so Brand's hammer is on me alone.
	var pets0: int = bot.server_lines("a companion").size()
	await _type_line("wait here")
	_say("told her to wait: %s" % [bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())])
	# One stack of three, its first spent to the back, carried through the three events in turn.
	if not await _arm("arrows"):
		_say("not armed (%s)" % _all())
	if OS.get_environment("ARROWREC_ROWS") == "1":
		await _rows_only()
		return
	if OS.get_environment("ARROWREC_AT_ONCE") == "1":
		var died0: int = bot.server_lines("died; to be brought back").size()
		if not await _spend("arrows", true):
			_say("the first not spent")
			return
		var joins0: int = bot.server_lines("joined as").size()
		await bot.until(func() -> bool: return bot.server_lines("died; to be brought back").size() > died0, 120.0)
		await bot.until(func() -> bool: return bot.server_lines("joined as").size() > joins0 and bot.me() != null and int(bot.me().hp) > 0, 120.0)
		await bot.settled()
		await bot.seconds(2.0)
		_say("death at once AFTER: the off hand %s; all %s; zone %s %s; server %s" % [_sq(Items.LEFT_HAND), _all(), bot.zone(), bot.cell(),
				bot.server_lines("Player1").slice(-6).map(func(s: String) -> String: return s.strip_edges())])
		_say("SUMMARY death at once: see the BEFORE and AFTER lines; server script errors %d" % bot.server_lines("SCRIPT ERROR").size())
		return
	if not await _spend("arrows"):
		_say("the first not spent")
	_say("companion lines since the order %s" % [bot.server_lines("a companion").slice(pets0).map(func(s: String) -> String: return s.strip_edges())])
	await bot.seconds(1.0)
	await _event("relog")
	await _event("death")
	await _event("trip")
	# Row 1: a bundle picked up with the bow out joins the hand. One unit
	# (Shift) of the off hand's stack laid: the bow moved to the pack, the one
	# dragged to the right hand, G (puts down the hand), the bow back; then F.
	var off: int = Items.LEFT_HAND
	var kind := str(bot.me().slots[off])
	var bow_at := _free_pack()
	await _drag(Items.RIGHT_HAND, bow_at)
	await _drag(off, Items.RIGHT_HAND, true)
	_say("row 1 laying one: %s" % _all())
	await _tap(KEY_G)
	await bot.seconds(0.5)
	_say("row 1 after G: %s; server %s" % [_all(), bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())])
	await bot.seconds(1.2)
	await _drag(_find("bow"), Items.RIGHT_HAND)
	var pack_of := func() -> String:
		var parts: Array[String] = []
		for i in Items.RIGHT_HAND:
			if str(bot.me().slots[i]) == kind:
				parts.append("%d:%s" % [i, _sq(i)])
		return "[%s]" % ", ".join(parts)
	var r1 := "row 1 (F with the bow out, %s): before R %s, L %s, pack's %s" % [kind, _sq(Items.RIGHT_HAND), _sq(off), pack_of.call()]
	await _tap(KEY_F)
	await bot.seconds(1.5)
	r1 += " | after R %s, L %s, pack's %s; server %s" % [_sq(Items.RIGHT_HAND), _sq(off), pack_of.call(),
			bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())]
	_say(r1)
	rows.append(r1)
	# Row 2 (the 619b swap): the bow in the right hand, the relog's arrows in the pack, a double-click on them.
	if str(bot.me().slots[Items.RIGHT_HAND]) != "bow":
		await _drag(_find("bow"), Items.RIGHT_HAND)
	if _find("arrows") < 0 and str(bot.me().slots[Items.LEFT_HAND]) == "arrows":
		await _drag(Items.LEFT_HAND, _free_pack())  # The pack's arrows, as the row asks.
	var at := _find("arrows")
	var r2 := "row 2 (double-click on the pack's arrows, square %d): before R %s, L %s, square %d %s" % [
			at, _sq(Items.RIGHT_HAND), _sq(Items.LEFT_HAND), at, _sq(at)]
	await _double_click(at)
	r2 += " | after R %s, L %s, square %d %s; server %s" % [_sq(Items.RIGHT_HAND), _sq(Items.LEFT_HAND), at, _sq(at),
			bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())]
	_say(r2)
	rows.append(r2)
	await _join_row()
	for r in rows:
		_say("SUMMARY " + r)
	_say("server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## 619 amended (6)'s join, once: the bow in the right hand, three arrows in the
## left, three more on a pack square (a gift joins the hand's stack first, so
## the hand's extra are laid back onto the square a unit at a time, Shift),
## then a double-click on the square: the hand reads five, the square one.
func _join_row() -> void:
	var off: int = Items.LEFT_HAND
	_say("console: %s" % await bot.admin("give Tourbot arrows 3"))
	await bot.seconds(1.5)
	var at := _find("arrows")
	for n in 4:
		if at < 0 or _count(off) <= 3:
			break
		await _drag(off, at, true)
	var r3 := "join (double-click on three more, square %d): before R %s, L %s, square %d %s" % [
			at, _sq(Items.RIGHT_HAND), _sq(off), at, _sq(at)]
	await _double_click(at)
	r3 += " | after R %s, L %s, square %d %s; server %s" % [_sq(Items.RIGHT_HAND), _sq(off), at, _sq(at),
			bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())]
	_say(r3)
	rows.append(r3)


## ARROWREC_ROWS=1 (619 amended (6)'s check on the landed tip): row 2 and the
## join alone, no events: the bow in the right hand, the left empty, three
## arrows given onto a pack square, a double-click on them; then the join.
func _rows_only() -> void:
	if str(bot.me().slots[Items.LEFT_HAND]) == "arrows":
		await _drag(Items.LEFT_HAND, _free_pack())
	if str(bot.me().slots[Items.RIGHT_HAND]) != "bow":
		await _drag(_find("bow"), Items.RIGHT_HAND)
	if _find("arrows") < 0:
		_say("console: %s" % await bot.admin("give Tourbot arrows 3"))
		await bot.seconds(1.5)
	var at := _find("arrows")
	var r2 := "row 2 (double-click on the pack's arrows, square %d): before R %s, L %s, square %d %s" % [
			at, _sq(Items.RIGHT_HAND), _sq(Items.LEFT_HAND), at, _sq(at)]
	await _double_click(at)
	r2 += " | after R %s, L %s, square %d %s; server %s" % [_sq(Items.RIGHT_HAND), _sq(Items.LEFT_HAND), at, _sq(at),
			bot.server_lines("Player1").slice(-2).map(func(s: String) -> String: return s.strip_edges())]
	_say(r2)
	rows.append(r2)
	await _join_row()
	for r in rows:
		_say("SUMMARY " + r)
	_say("all %s; server script errors %d" % [_all(), bot.server_lines("SCRIPT ERROR").size()])
