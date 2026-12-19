extends RefCounted
## TASK 80's watch, joined: the slots Main asks (Main.sounds, the same list _sound and the pack
## panel's sound feed) at a shop counter's open (sfx.counter_open), at its shut (none) and at a
## plain chest's open (sfx.chest_open), each by a player's own click or key.
##   sh tools/heavy_job.sh run sound scene -- sh tools/tour.sh counter_ears </dev/null


func run(bot: Node) -> void:
	await bot.settled()
	await bot.admin("hour 10")
	await bot.seconds(3.0)
	var bp: BarterPanel = bot.main.barter_panel
	bot.log_line("COUNTER takes on this client: sfx.counter_open %s, sfx.chest_open %s" % [
		SoundKit.files("sfx.counter_open").map(func(p: String) -> String: return p.get_file()),
		SoundKit.files("sfx.chest_open").map(func(p: String) -> String: return p.get_file())])
	var counters: Array = bot.seen().filter(func(e: GridEntity) -> bool:
		return e is Chest and (e as Chest).shop and e.zone == bot.me().zone)
	counters.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
	bot.log_line("COUNTER zone %s, shop counters seen: %s" % [bot.zone(), counters.map(func(e: GridEntity) -> String: return "%s at %s" % [e.name, e.tile])])
	for counter: GridEntity in counters.slice(0, 3):
		await bot.walk_to(_near_cell(bot, counter.tile), 0, 120.0)
		await bot.seconds(1.0)
		var before: int = bot.main.sounds.size()
		await bot.click(counter.tile)
		var opened: bool = await bot.until(func() -> bool: return bp.is_open() and bp.with == counter, 20.0)
		await bot.seconds(1.0)
		bot.log_line("COUNTER open %s at %s: window %s, slots asked %s" % [counter.name, counter.tile, "OPEN" if opened else "not open",
			bot.main.sounds.slice(before)])
		if not opened:
			continue
		before = bot.main.sounds.size()
		await bot.key(KEY_ESCAPE)
		await bot.until(func() -> bool: return not bp.is_open(), 6.0)
		await bot.seconds(1.0)
		bot.log_line("COUNTER shut %s: window %s, pack row %s, slots asked %s" % [counter.name, "open" if bp.is_open() else "SHUT",
			bot.main.pack_panel.other, bot.main.sounds.slice(before)])
		break
	# The chest beside Snagfin's counter (Chest3) is drawn as nothing, the store's own (Level.undrawn: a click on it walks to
	# its cell; 734 amended (7)); Chest5 is the temple's, Chest6 the locker (12-18). The wilds' Chest1, (119, 139) by the
	# server's tiles line, is walked to and clicked from each open cell beside it.
	await bot.walk_to(Vector2i(121, 141), 2, 240.0)
	await bot.seconds(2.0)
	var chests: Array = bot.seen().filter(func(e: GridEntity) -> bool: return _plain_chest(e, bot.me().zone))
	chests.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
	bot.log_line("COUNTER at %s, plain drawn chests seen: %s" % [bot.cell(), chests.map(func(e: GridEntity) -> String: return "%s at %s%s" % [e.name, e.tile, " (a cache)" if not (e as Chest).cache.is_empty() else ""])])
	if chests.is_empty():
		bot.log_line("COUNTER chest: no plain chest seen")
		return
	var chest: GridEntity = chests[0]
	for side: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var cell := chest.tile + side
		if not World.is_walkable(cell):
			continue
		await bot.walk_to(cell, 0, 60.0)
		await bot.seconds(1.0)
		var at: int = bot.main.sounds.size()
		await bot.click(chest.tile)
		var heard_at := at
		var shown: bool = await bot.until(func() -> bool: return bot.main.pack_panel.other == chest or bot.main.sounds.size() > heard_at, 8.0)
		await bot.seconds(0.5)
		bot.log_line("COUNTER chest open %s at %s from %s (stood %s): row %s, slots asked %s" % [chest.name, chest.tile, cell, bot.cell(),
			"OPEN" if shown else "not open", bot.main.sounds.slice(at)])
		at = bot.main.sounds.size()
		await bot.key(KEY_ESCAPE)
		await bot.seconds(1.0)
		bot.log_line("COUNTER chest shut %s: slots asked %s" % [chest.name, bot.main.sounds.slice(at)])
		if shown:
			break

## Whether [param e] is a drawn chest in [param zone] that is no shop counter, temple counter or locker (a cache counts:
## its search opens with the same SoundKit.opening).
func _plain_chest(e: GridEntity, zone: String) -> bool:
	if not e is Chest or e.zone != zone or "locker" in String(e.name).to_lower():
		return false
	var c := e as Chest
	return not c.shop and not c.temple and not c.locker and not Level.undrawn(e)


## A floor cell 2 or 3 off [param tile], the nearest to me (verify.gd's): where to stand before a player's one click on it.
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
