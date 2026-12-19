extends RefCounted
## Umbrage's chapel, toured as a player: sh tools/tour.sh chapel
## (1) Aldous at his work in it, talked to; (2) townsfolk visit it; (3) the
## chapel stair both ways (832: open, the temple's level_link to the barrow's
## from_chapel, and the First Hall's way up to the wilds' from_crypt, inside
## the temple beside the stair); (4) a fallen player brought back at the
## temple, by its place cell outside the door (the respawn section alone, with a test foe; the default run says it is not run).
## Every cell is read from the levels at the start (_read), never typed here:
## the temple moved to (190, 199) facing west in 832 (11-10) and this tour's
## rect (215, 191) and its sealed way to barrow_deep stood on for five weeks
## (TASK 83 part 2). The sealed way (the draugr's mark) is the First Hall's
## slab to barrow_deep, laid with the barrow's generation: not this tour's.

var TEMPLE := Rect2i()
## The temple's place cell (level "places", kind temple): beside its door, where the fallen are brought back.
var OUTSIDE_DOOR := Vector2i(-1, -1)
## The cell in through the door (the place cell, one step against the temple's facing): a press on an inside cell from out of doors
## lands on the roof drawn over it and walks to the wall's foot on the camera's side (935 amended (13), Main._wall_foot), as a player's.
var DOOR_IN := Vector2i(-1, -1)
## A walkable cell inside the temple, nearest its middle.
var INSIDE := Vector2i(-1, -1)
## The chapel stair (the wilds link to barrow/from_chapel) and where it sets me down.
var STAIR_DOWN := Vector2i(-1, -1)
var BARROW_ARRIVAL := Vector2i(-1, -1)
## The First Hall's way up (the barrow link to wilds/from_crypt) and where it sets me down.
var UP_LINK := Vector2i(-1, -1)
var UP_ARRIVAL := Vector2i(-1, -1)
## When the fall's watch began (bot.now_msec), for the server's words since.
var _since := 0


## The cells above from the levels as the game parses them (Level.load_level); false, said, when any is missing.
func _read(bot: Node) -> bool:
	var wilds: Dictionary = Level.load_level("wilds")
	var barrow: Dictionary = Level.load_level("barrow")
	var facing := Vector2i.ZERO
	for b: Variant in wilds.get("buildings", []):
		if b is Dictionary and str((b as Dictionary).get("kind", "")) == "temple" and (b as Dictionary).get("rect") is Rect2i:
			TEMPLE = b["rect"]
			facing = (b as Dictionary).get("facing", Vector2i.ZERO)
	for place: Variant in (wilds.get("places", {}) as Dictionary).values():
		if place is Dictionary and str((place as Dictionary).get("kind", "")) == "temple" and (place as Dictionary).get("cell") is Vector2i:
			OUTSIDE_DOOR = place["cell"]
	DOOR_IN = OUTSIDE_DOOR - facing if OUTSIDE_DOOR.x >= 0 and facing != Vector2i.ZERO and TEMPLE.has_point(OUTSIDE_DOOR - facing) else Vector2i(-1, -1)
	var mid := Vector2(TEMPLE.get_center())
	for x in range(TEMPLE.position.x + 1, TEMPLE.end.x - 1):
		for y in range(TEMPLE.position.y + 1, TEMPLE.end.y - 1):
			var c := Vector2i(x, y)
			if World.is_walkable(c) and (INSIDE.x < 0 or Vector2(c).distance_to(mid) < Vector2(INSIDE).distance_to(mid)):
				INSIDE = c
	for l: Dictionary in wilds.get("links", []):
		if str(l["to_map"]) == "barrow" and str(l["to_spawn"]) == "from_chapel":
			STAIR_DOWN = l["tile"]
	for l: Dictionary in barrow.get("links", []):
		if str(l["to_map"]) == "wilds" and str(l["to_spawn"]) == "from_crypt":
			UP_LINK = l["tile"]
	BARROW_ARRIVAL = (barrow.get("spawn_points", {}) as Dictionary).get("from_chapel", Vector2i(-1, -1))
	UP_ARRIVAL = (wilds.get("spawn_points", {}) as Dictionary).get("from_crypt", Vector2i(-1, -1))
	var cells := [OUTSIDE_DOOR, DOOR_IN, INSIDE, STAIR_DOWN, BARROW_ARRIVAL, UP_LINK, UP_ARRIVAL]
	bot.log_line("chapel cells (from the levels): temple %s, outside its door %s, in through it %s, inside %s, the stair %s to the barrow's %s, its way up %s to the wilds' %s" % ([TEMPLE] + cells))
	return bot.expect(TEMPLE.has_area() and cells.all(func(c: Vector2i) -> bool: return c.x >= 0), "the temple and its ways are in the levels", "%s %s" % [TEMPLE, cells])


func run(bot: Node) -> void:
	if not _read(bot):
		return
	if OS.get_environment("TOUR_ONLY") == "shortcut":  # The sealed way alone, both ways.
		await _shortcut(bot)
		return
	if OS.get_environment("TOUR_ONLY") == "respawn":  # Run with TOUR_SERVER_ARGS="--test-foe=draugr,stick --no-companions" (Rhea beats the test foe).
		await _fall_to_foe(bot)
		await _brought_back(bot)
		return
	await _aldous(bot)
	await _visits(bot)
	await _shortcut(bot)
	await _respawn(bot)


func _aldous(bot: Node) -> void:
	await bot.admin("hour 12")
	await bot.walk_to(OUTSIDE_DOOR, 1, 120.0)
	# In by the console, said (TASK 83 part 2): a press on the temple from out of doors, its roof or a wall drawn over the door's cell,
	# walks to the foot of the nearest wall (Main.solid_goal_of: a walk-in building has no link to go in by; 935 amended (13)), so the
	# bot's walk to the door's inner cell stalled at the north wall in v0.1.264's check runs. A press on the door's own leaf is the way.
	bot.log_line("setup: admin %s" % await bot.admin("move Tourbot %d %d wilds" % [DOOR_IN.x, DOOR_IN.y]))
	await bot.until(func() -> bool: return bot.cell() == DOOR_IN, 15.0)
	await bot.walk_to(INSIDE, 1, 30.0)
	bot.expect(TEMPLE.has_point(bot.cell()), "inside the temple (set at its door's inner cell by the console)", "at %s" % bot.cell())
	await bot.until(func() -> bool: return bot.find("Aldous") != null, 30.0)
	var aldous: GridEntity = bot.find("Aldous")
	if not bot.expect(aldous != null, "Aldous is seen from inside the temple"):
		return
	await bot.until(func() -> bool: return TEMPLE.has_point(aldous.tile), 60.0)
	bot.expect(TEMPLE.has_point(aldous.tile), "Aldous is at his work in the temple at noon",
		"at %s, %s" % [aldous.tile, aldous.get("activity")])
	var since: int = bot.now_msec()
	await bot.walk_to(aldous.tile, 2, 20.0)
	await bot.click(aldous.tile)
	await bot.seconds(3.0)
	var buttons: Array = bot.buttons().filter(func(b: Dictionary) -> bool: return str(b["text"]) != "World map") \
		.map(func(b: Dictionary) -> String: return str(b["text"]))
	var heard: Array = bot.heard_from(str(aldous.get_path()), since)
	bot.expect(not buttons.is_empty() or not heard.is_empty(), "Aldous answers a click in the temple", "buttons %s; heard %d" % [buttons, heard.size()])
	bot.press("close")


## Townsfolk come to the temple: a short day (a game hour in 30 s) from 9,
## the temple watched from inside; any resident in it but Aldous.
func _visits(bot: Node) -> void:
	await bot.admin("hour 9")
	await bot.admin("day_minutes 12")
	var seen := {}
	var end: int = bot.now_msec() + 240000
	while bot.now_msec() < end:
		for body: GridEntity in bot.seen(""):
			if body is Resident and TEMPLE.has_point(body.tile):
				var who := str(body.get("person"))
				if who != "Aldous" and not seen.has(who):
					seen[who] = true
					bot.log_line("a visitor in the temple: %s at %s (%s)" % [who, body.tile, body.get("activity")])
		await bot.seconds(1.0)
	await bot.admin("day_minutes 90")
	await bot.admin("hour 12")
	bot.expect(not seen.is_empty(), "townsfolk visit the temple (watched 4 minutes, about 8 game hours from 9)", "none came in")


## The chapel stair both ways (832, open): down it from inside the temple to the barrow's First Hall, up its way back into the temple.
func _shortcut(bot: Node) -> void:
	await bot.admin("move Tourbot %d %d wilds" % [INSIDE.x, INSIDE.y])
	await bot.until(func() -> bool: return bot.zone() == "wilds" and bot.cell() == INSIDE, 30.0)
	await bot.settled()
	await bot.walk_to(STAIR_DOWN, 0, 20.0)
	var down: bool = await bot.until(func() -> bool: return bot.zone() == "barrow", 15.0)
	if not bot.expect(down, "the chapel's stair %s takes me down to the barrow" % STAIR_DOWN, "in %s at %s" % [bot.zone(), bot.cell()]):
		return
	await bot.settled()
	bot.expect(World.distance(bot.cell(), BARROW_ARRIVAL) <= 1, "set down in the First Hall at %s" % BARROW_ARRIVAL, "at %s" % bot.cell())
	await bot.walk_to(UP_LINK, 0, 15.0)
	var up: bool = await bot.until(func() -> bool: return bot.zone() == "wilds", 15.0)
	if bot.expect(up, "the First Hall's way up %s takes me to the wilds" % UP_LINK, "in %s at %s" % [bot.zone(), bot.cell()]):
		await bot.settled()
		bot.expect(TEMPLE.has_point(bot.cell()), "come up inside the chapel (beside its stair, or %s)" % UP_ARRIVAL, "at %s" % bot.cell())


## A fall in the default run: not run (TASK 83 part 2). It went down among the Ossuary's dead at barrow_deep (49, 40), and since 832's
## switch-on the deep is laid from its template and a move there sets me at its arrival (49, 2), where nothing takes me down (v0.1.264's
## check run: hp 20 after 4 minutes). The fall and the return run in the respawn section: TOUR_ONLY=respawn with
## TOUR_SERVER_ARGS="--test-foe=draugr,stick --no-companions" (with Rhea by me she beats the foe and I never fall).
func _respawn(bot: Node) -> void:
	bot.log_line("brought back at the temple: NOT RUN in the default run (TOUR_ONLY=respawn with --test-foe=draugr,stick --no-companions runs it)")


## The armed test draugr beside me (--test-foe): his challenge refused, then
## stood still for him; down within 7 minutes.
func _fall_to_foe(bot: Node) -> void:
	_since = bot.now_msec()
	await bot.settled()
	await bot.seconds(2.0)
	for body: GridEntity in bot.seen(""):
		if body is Monster and (String(body.name).begins_with("Foe") or "raugr" in bot.label(body)):
			await bot.click(body.tile)
			await bot.seconds(2.0)
			for answer: String in ["refuse", "fight", "no"]:
				if bot.press(answer):
					break
	# The fall read from the server's word too (TASK 83 part 2): downed, a blessed hand and the return passed in 10 s between this
	# wait's looks at hp in v0.1.264's check run ("You are mortally wounded" at 23.8 s, "Aldous brought you back" at 33.8 s).
	var fell: bool = await bot.until(func() -> bool: return bot.me() == null or int(bot.me().hp) <= 0 or not bot.told_since(_since, "mortally wounded").is_empty(), 420.0)
	bot.expect(fell, "the test draugr takes me down (to be brought back)", "hp %s at %s" % [bot.me().get("hp") if bot.me() != null else "-", bot.cell()])


func _brought_back(bot: Node) -> void:
	var downed: bool = not bot.told_since(_since, "mortally wounded").is_empty()
	if not downed and bot.me() != null and int(bot.me().hp) > 0:
		return
	if bot.me() == null or int(bot.me().hp) <= 0:
		await bot.seconds(2.0)
		bot.log_line("buttons while down: %s" % [bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))])
		bot.press("bleed out")
	# Downed by the server's word, the return is its word too: my hp on the client still reads above 0 while I am down (the check run's
	# "brought back" passed at the fall's own second, hp 5, where I fell).
	var back: bool = await bot.until(func() -> bool: return bot.me() != null and int(bot.me().hp) > 0 and bot.zone() == "wilds" \
		and (not downed or not bot.told_since(_since, "brought you back").is_empty()), 150.0)
	if bot.expect(back, "brought back in the wilds", "in %s, hp %s" % [bot.zone(), bot.me().get("hp") if bot.me() != null else "-"]):
		await bot.settled()
		bot.expect(World.distance(bot.cell(), OUTSIDE_DOOR) <= 2, "brought back at the temple, outside its door %s" % OUTSIDE_DOOR, "at %s" % bot.cell())
