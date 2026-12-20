extends RefCounted
## 988 amended (1)'s watch, joined: the slots Main asks (Main.sounds, the list _sound and the
## pack panel's sound feed) at one cache of each art not drawn as a chest: its search by a
## player's own click (the opening slot), then Escape (the find window shut: none asked). The wilds' old
## farmstead (a floorboard), the wilds' old camp (a pack: a crate standing between the camera
## and the pack takes the press, ui's TASK 87 read of 12-20, and crates are pushed by walking,
## so which side works varies; the tour tries each side until a click asks a slot for the cache
## itself), the hills' cairn (stones), each reached by the console's move.
##   bash tools/remote_shot.sh --runner saturn --tour cache_ears --tour-minutes 15 <sha> <name> --

## [zone, the cache's cell, its art].
const CACHES := [
	["wilds", Vector2i(119, 139), "prop.cache_floorboard"],
	["wilds", Vector2i(198, 83), "prop.cache_pack"],
	["hills", Vector2i(114, 80), "prop.cache_stones"],
]
const SIDES := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const DROPS := [Vector2i(0, 3), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, -3), Vector2i(2, 2)]


func run(bot: Node) -> void:
	await bot.settled()
	await bot.admin("hour 10")
	await bot.seconds(3.0)
	var takes: Array = ["sfx.cache_pack_open", "sfx.floorboard_open", "sfx.stones_open"].map(
		func(slot: String) -> String: return "%s %s (played from %s)" % [slot, SoundKit.files(slot).map(
			func(p: String) -> String: return p.get_file()), SoundKit.played_from(slot)])
	bot.log_line("CACHE takes on this client: %s" % [takes])
	for each: Array in CACHES:
		await _cache(bot, str(each[0]), each[1], str(each[2]))


func _cache(bot: Node, zone: String, tile: Vector2i, art: String) -> void:
	var moved: Variant = ""
	for drop: Vector2i in DROPS:
		var to: Vector2i = tile + drop
		moved = await bot.admin("move Tourbot %d %d %s" % [to.x, to.y, zone])
		await bot.until(func() -> bool: return bot.zone() == zone and bot.me() != null and bot.me().zone == zone, 30.0)
		await bot.seconds(3.0)
		if bot.zone() == zone and World.distance(bot.cell(), tile) <= 4:
			break
	var caches: Array = bot.seen().filter(func(e: GridEntity) -> bool:
		return e is Chest and e.zone == zone and e.tile == tile and str(e.spawn_spec.get("art", "")) == art)
	bot.log_line("CACHE %s %s at %s: console %s; in %s at %s; seen there: %s" % [art, zone, tile, str(moved).left(120), bot.zone(), bot.cell(),
		caches.map(func(e: GridEntity) -> String: return "%s (cache %s)" % [e.name, (e as Chest).cache])])
	if caches.is_empty():
		bot.log_line("CACHE %s: none seen at %s" % [art, tile])
		return
	var cache: GridEntity = caches[0]
	# A cache is searched, not opened in the pack row (Main.open_other, 599): its find comes in the
	# find window. Searched: the click asked a slot for the cache itself.
	var searched := false
	for side: Vector2i in SIDES:
		var cell: Vector2i = tile + side
		if not World.is_walkable(cell):
			continue
		await bot.walk_to(cell, 0, 60.0)
		await bot.seconds(1.0)
		var before: int = bot.main.sounds.size()
		await bot.click(tile)
		await bot.until(func() -> bool: return bot.main.sounds.size() > before, 8.0)
		await bot.seconds(2.0)
		var asked: Array = bot.main.sounds.slice(before)
		searched = asked.any(func(line: String) -> bool: return line.ends_with(" " + cache.name))
		bot.log_line("CACHE open %s (%s) from %s (stood %s): slots asked %s; pack row %s, find window %s" % [cache.name, art, cell, bot.cell(),
			asked, bot.main.pack_panel.other, "open" if bot.main.find_panel.visible else "shut"])
		if searched:
			break
		await bot.key(KEY_ESCAPE)
		await bot.seconds(1.0)
	if not searched:
		bot.log_line("CACHE %s: no click asked a slot for %s" % [art, cache.name])
		return
	var before_shut: int = bot.main.sounds.size()
	await bot.key(KEY_ESCAPE)
	await bot.seconds(2.0)
	bot.log_line("CACHE shut %s (%s) by Escape: slots asked %s; pack row %s, find window %s" % [cache.name, art, bot.main.sounds.slice(before_shut),
		bot.main.pack_panel.other, "open" if bot.main.find_panel.visible else "shut"])
