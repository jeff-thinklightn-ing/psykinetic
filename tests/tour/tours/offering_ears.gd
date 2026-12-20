extends RefCounted
## TASK 86's watch, joined: the slots Main asks (Main.sounds, the list _sound and the pack panel's
## sound feed) at the temple's offering table: its open by a player's own click
## (sfx.offering_open), a thing handed onto it (the pack panel's landed thing, if the table's row
## shows one), its shut by Escape (none); then a cache drawn as a pack searched by a click
## (sfx.pack_open).
##   sh tools/heavy_job.sh run sound scene -- sh tools/tour.sh offering_ears </dev/null

## The wilds' cache drawn as a pack (levels/wilds/level.json, "the old camp").
const PACK_CACHE := Vector2i(198, 83)


func run(bot: Node) -> void:
	await bot.settled()
	await bot.admin("hour 10")
	await bot.seconds(3.0)
	bot.log_line("OFFERING takes on this client: sfx.offering_open %s, sfx.pack_open %s" % [
		SoundKit.files("sfx.offering_open").map(func(p: String) -> String: return p.get_file()),
		SoundKit.files("sfx.pack_open").map(func(p: String) -> String: return p.get_file())])
	var tables: Array = bot.seen().filter(func(e: GridEntity) -> bool:
		return e is Chest and (e as Chest).temple and e.zone == bot.me().zone)
	bot.log_line("OFFERING zone %s, temple tables seen: %s" % [bot.zone(), tables.map(func(e: GridEntity) -> String:
		return "%s at %s (art %s)" % [e.name, e.tile, e.spawn_spec.get("art", "")])])
	if not tables.is_empty():
		await _table(bot, tables[0])
	await _pack_cache(bot)


func _table(bot: Node, table: GridEntity) -> void:
	await bot.walk_to(_near_cell(bot, table.tile), 0, 120.0)
	await bot.seconds(1.0)
	var before: int = bot.main.sounds.size()
	await bot.click(table.tile)
	var opened: bool = await bot.until(func() -> bool: return bot.main.pack_panel.other == table, 20.0)
	await bot.seconds(1.0)
	bot.log_line("OFFERING open %s at %s from %s: pack row %s, slots asked %s" % [table.name, table.tile, bot.cell(),
		"OPEN" if opened else "not open", bot.main.sounds.slice(before)])
	if not opened:
		return
	# A thing handed onto the table (a drag: Main._transfer, as verify.gd's circle hands Aldous the remains).
	bot.log_line("OFFERING console: %s; %s" % [await bot.admin("gold Tourbot 200"), await bot.admin("give Tourbot bow")])
	await bot.seconds(2.0)
	var at := -1
	for i in bot.me().slots.size():
		if str(bot.me().slots[i]) == "bow" or str(bot.me().slots[i]).begins_with("bow:") or str(bot.me().slots[i]).begins_with("bow#"):
			at = i
			break
	before = bot.main.sounds.size()
	var since: int = bot.now_msec()
	var row_before: Array = table.slots.duplicate()
	if at >= 0:
		bot.main._transfer(bot.me(), at, table, 0)  # The table's first box (World.try_transfer refuses a slot under 0).
	await bot.seconds(3.0)
	bot.log_line("OFFERING handed the bow (slot %d) onto %s: table row %s -> %s, told %s, slots asked %s" % [at, table.name, row_before,
		table.slots, bot.told_since(since).map(func(m: Dictionary) -> String: return str(m).left(160)), bot.main.sounds.slice(before)])
	before = bot.main.sounds.size()
	await bot.key(KEY_ESCAPE)
	await bot.until(func() -> bool: return bot.main.pack_panel.other != table, 6.0)
	await bot.seconds(1.0)
	bot.log_line("OFFERING shut %s: pack row %s, slots asked %s" % [table.name, bot.main.pack_panel.other, bot.main.sounds.slice(before)])


func _pack_cache(bot: Node) -> void:
	var walked: bool = await bot.walk_to(PACK_CACHE + Vector2i(0, 2), 2, 300.0)
	await bot.seconds(2.0)
	var caches: Array = bot.seen().filter(func(e: GridEntity) -> bool:
		return e is Chest and e.zone == bot.me().zone and str(e.spawn_spec.get("art", "")) == SoundKit.CACHE_PACK_ART)
	bot.log_line("OFFERING walked toward the pack cache %s: %s, at %s; pack caches seen: %s" % [PACK_CACHE, walked, bot.cell(),
		caches.map(func(e: GridEntity) -> String: return "%s at %s" % [e.name, e.tile])])
	if caches.is_empty():
		bot.log_line("OFFERING pack cache: none seen")
		return
	var cache: GridEntity = caches[0]
	bot.log_line("OFFERING near the pack cache: %s" % [bot.seen().filter(func(e: GridEntity) -> bool: return World.distance(e.tile, cache.tile) <= 3 and (e is Chest or e is Cargo)).map(
		func(e: GridEntity) -> String: return "%s at %s (art %s)" % [e.name, e.tile, e.spawn_spec.get("art", "")])])
	var searched := false
	for side: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1)]:
		var cell := cache.tile + side
		if not World.is_walkable(cell):
			continue
		await bot.walk_to(cell, 0, 60.0)
		await bot.seconds(1.0)
		var before: int = bot.main.sounds.size()
		await bot.click(cache.tile)
		await bot.until(func() -> bool: return bot.main.sounds.size() > before, 8.0)
		await bot.seconds(1.0)
		var asked: Array = bot.main.sounds.slice(before)
		bot.log_line("OFFERING pack cache searched %s at %s from %s (stood %s): slots asked %s" % [cache.name, cache.tile, cell, bot.cell(), asked])
		await bot.key(KEY_ESCAPE)
		await bot.seconds(1.0)
		if asked.any(func(line: String) -> bool: return line.ends_with(" " + cache.name)):
			searched = true
			break
	if not searched:
		# Each click picked something else (a body in front of the pack on the ground): E with the pointer on its cell.
		var before: int = bot.main.sounds.size()
		await bot.key(KEY_E, cache.tile)
		await bot.until(func() -> bool: return bot.main.sounds.size() > before, 8.0)
		await bot.seconds(1.0)
		bot.log_line("OFFERING pack cache E on %s at %s (stood %s): slots asked %s" % [cache.name, cache.tile, bot.cell(), bot.main.sounds.slice(before)])
		await bot.key(KEY_ESCAPE)


## A floor cell 2 or 3 off [param tile], the nearest to me (counter_ears.gd's): where to stand before a player's one click on it.
func _near_cell(bot: Node, tile: Vector2i) -> Vector2i:
	var best := tile
	var best_d := 1 << 30
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var c := tile + Vector2i(dx, dy)
			var off := maxi(absi(dx), absi(dy))
			if off < 2 or not World.is_walkable(c):
				continue
			var d: int = World.distance(c, bot.cell())
			if d < best_d:
				best_d = d
				best = c
	return best
