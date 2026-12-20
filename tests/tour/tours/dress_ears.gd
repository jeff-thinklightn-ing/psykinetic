extends RefCounted
## 804 amended (24)'s watch, joined: the hunter's knife heard as the client plays it. A body
## showing the "dress" work (its puppet's "work" meta) is found in the zone and the player is set
## down by the console a few cells from it; then for WATCH_S each sfx.dress_cut the client's Sfx
## plays (Sfx.played, a placeholder blip where the takes are not synced) is logged with the clip
## the body plays at that moment, and so is each change of its clip (Kneel_Down, Kneel_Work,
## Kneel_Up). The cut is asked only in Kneel_Work. Read on maps' spots take (the hunter's two
## spots by the cook shed's woodpile, (183, 195) and (181, 195)), or wherever the hunter kneels.
##   bash tools/remote_shot.sh --runner saturn --tour dress_ears --tour-minutes 15 <sha> <name> --

const SLOT := "sfx.dress_cut"
const WATCH_S := 90.0
const FIND_S := 240.0


func run(bot: Node) -> void:
	await bot.settled()
	await bot.admin("hour 10")
	await bot.seconds(3.0)
	bot.log_line("DRESS takes on this client: %s (played from %s)" % [SoundKit.files(SLOT).map(func(p: String) -> String: return p.get_file()),
		SoundKit.played_from(SLOT)])
	var view: Client3D = bot.main._client3d
	var found: Array = []
	var waited := 0.0
	var moved_near := false
	while waited < FIND_S:
		found = _dressers(view)
		if not found.is_empty():
			break
		if not moved_near:
			# The hunter's spots on maps' take; the store square otherwise.
			bot.log_line("DRESS console: %s" % str(await bot.admin("move Tourbot 182 198 wilds")).left(120))
			moved_near = true
		await bot.seconds(5.0)
		waited += 5.0
	bot.log_line("DRESS bodies at the dress after %.0f s: %s" % [waited, found.map(func(e: GridEntity) -> String:
		return "%s at %s" % [e.name, e.tile])])
	if not bot.expect(not found.is_empty(), "a body shows \"dress\" within %.0f s" % FIND_S):
		return
	var spot: Vector2i = (found[0] as GridEntity).tile
	var stand: Vector2i = spot + Vector2i(0, 3)
	bot.log_line("DRESS console: %s" % str(await bot.admin("move Tourbot %d %d wilds" % [stand.x, stand.y])).left(120))
	await bot.seconds(4.0)
	# The console's move enters the zone again and makes its bodies anew: the one found before is
	# freed, so the dresser is found again, the nearest to the spot.
	var body: GridEntity = null
	for e: GridEntity in _dressers(view):
		if body == null or World.distance(e.tile, spot) < World.distance(body.tile, spot):
			body = e
	if not bot.expect(body != null, "a body shows \"dress\" after the move"):
		return
	var puppet: Node3D = view._puppets.get(body.get_instance_id())
	if not bot.expect(puppet != null and puppet.has_meta("rig"), "%s is drawn" % body.name):
		return
	var rig := puppet.get_meta("rig") as AnimRig
	bot.log_line("DRESS watching %s at %s from %s (%d cells), %.0f s" % [body.name, body.tile, bot.cell(),
		World.distance(bot.cell(), body.tile), WATCH_S])
	var seen := view.sfx.played.size()
	var clip := ""
	var by_clip := {}
	var t := 0.0
	while t < WATCH_S:
		await bot.main.get_tree().process_frame
		t += bot.main.get_process_delta_time()
		if not is_instance_valid(puppet):
			bot.log_line("DRESS %6.2f s the puppet was freed" % t)
			break
		var now := rig.base_clip()
		if now != clip:
			bot.log_line("DRESS %6.2f s %s clip %s (work %s)" % [t, body.name, now, puppet.get_meta("work", "")])
			clip = now
		for entry: Array in view.sfx.played.slice(seen):
			if str(entry[0]) == SLOT:
				var at := fposmod(rig.base_position(), maxf(rig.length(now), 0.001)) / maxf(rig.length(now), 0.001)
				bot.log_line("DRESS %6.2f s %s played (%s) in %s at %.3f of it" % [t, SLOT, str(entry[1]).get_file(), now, at])
				by_clip[now] = int(by_clip.get(now, 0)) + 1
		seen = view.sfx.played.size()
	bot.log_line("DRESS %s played by clip over %.0f s: %s; unheard %d" % [SLOT, WATCH_S, by_clip, view.sfx.unheard.count(SLOT)])
	bot.expect(int(by_clip.get("Kneel_Work", 0)) > 0, "the cut is heard in Kneel_Work", str(by_clip))
	bot.expect(by_clip.keys().all(func(c: String) -> bool: return c == "Kneel_Work"), "the cut is heard in no other clip", str(by_clip))


## The bodies whose puppets show the "dress" work.
func _dressers(view: Client3D) -> Array:
	var out: Array = []
	for id: int in view._puppets:
		var puppet: Node3D = view._puppets[id]
		var body := instance_from_id(id) as GridEntity
		if body != null and is_instance_valid(puppet) and str(puppet.get_meta("work", "")) == "dress":
			out.append(body)
	return out
