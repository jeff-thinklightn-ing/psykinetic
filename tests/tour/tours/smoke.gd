extends RefCounted
## The smoke tour: joins, looks about, walks a few cells by click, and
## reads the admin console's help (the harness's own check).


func run(bot: Node) -> void:
	var start: Vector2i = bot.cell()
	bot.log_line("standing at %s in %s; %d bodies seen" % [start, bot.zone(), bot.seen().size()])
	for entity: GridEntity in bot.seen().slice(0, 12):
		bot.log_line("  %s (%s) at %s" % [entity.name, entity.get_class(), entity.tile])
	var help: String = await bot.admin("help")
	bot.expect(not help.is_empty(), "the admin console answers")
	# A walkable cell a few steps off, by the client's own path finder.
	var goal := start
	for offset: Vector2i in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4), Vector2i(3, 3)]:
		if World.is_walkable(start + offset) and World.get_entity_at(start + offset) == null \
				and not World.walk_path(start, start + offset).is_empty():
			goal = start + offset
			break
	bot.expect(goal != start, "found a walkable cell near the start", str(goal))
	var arrived: bool = await bot.walk_to(goal, 0, 20.0)
	bot.expect(arrived, "a click walks to %s" % goal, "stands at %s" % bot.cell())
	# 935 amended (16): a walk to where the bot stands makes no click.
	var clicked_before: int = bot._clicked_frame
	var stayed: bool = await bot.walk_to(bot.cell(), 0, 5.0)
	bot.expect(stayed and bot._clicked_frame == clicked_before, "a walk to its own cell makes no click", "at %s" % bot.cell())
	if DisplayServer.get_name() == "headless" or bot.main._client3d == null:
		bot.log_line("headless: the press reads (solid, body) are a window's only")
		return
	# In a window: its own cell reads the ground (the local player looked through), and a cell whose press a drawn solid would take, if one
	# is on the screen, reads that solid (its click would be refused, not made here).
	var here: Vector2i = bot.cell()
	bot.expect(bot.ground_reads(here) or bot.pick_at(here) != null, "a press on my own cell reads the ground or a body drawn there",
		"pick %s" % [bot.pick_at(here)])
	# A route cell under a drawn solid: in the wilds from (200, 200), a stand where the route to the store's counter front (193, 197) runs
	# under the chapel's roof (perf's TASK 66 walks, 12-15), the camera turned 15 degrees a step, one full turn at most, until one reads it.
	if bot.zone() == "wilds" and World.is_walkable(Vector2i(200, 200)):
		await bot.walk_to(Vector2i(200, 200), 0, 60.0)
		var front := Vector2i(193, 197)
		var under := Vector2i(-1, -1)
		var turns := 0
		while true:
			var route := World.walk_path(bot.cell(), front, bot.me())
			for i in mini(route.size(), bot.CLICK_LEG):
				var c: Vector2i = route[i]
				if not is_nan(bot.screen_point(c).x) and not (bot.solid_at(c) as Dictionary).is_empty():
					under = c
					break
			if under != Vector2i(-1, -1) or turns >= 24:
				break
			await bot.turn_by(15.0)
			turns += 1
		bot.expect(under != Vector2i(-1, -1), "from %s a route cell toward %s lies under a drawn solid (after %d turn(s))" % [bot.cell(), front, turns], str(under))
		if under != Vector2i(-1, -1):
			var leg: Vector2i = bot._leg_toward(front)
			bot.expect(not bot.ground_reads(under) and leg != under, "that cell %s reads the solid, not the ground, and is no leg" % under,
				"%s; the leg %s" % [bot.solid_at(under), leg])
	else:
		bot.log_line("not in the wilds at (200, 200): the solid's row not tried")
	# A body's press read first: the companion's pixel reads her once the turns (if any) clear it.
	var her: GridEntity = bot.companion()
	if her == null or is_nan(bot.screen_point(her.tile).x):
		bot.log_line("no companion on the screen: the body read not tried")
	else:
		var turns := 0
		while bot.pick_at(her.tile) != her and turns < 24:
			await bot.turn_by(15.0)
			turns += 1
		bot.expect(bot.pick_at(her.tile) == her, "the companion's pixel reads her (after %d turn(s))" % turns, "reads %s" % [bot.pick_at(her.tile)])
