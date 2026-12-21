extends Node
## Builder mode's own tools run headless on one level (decision 851, for
## maps laying Umbrage's spots and place rects as data): the same tools,
## refusals and warnings as a player's builder session on the server, no
## Claude call and no key, written as the level's own files for a diff.
##   godot --headless --path <repo> --scene res://tools/builder_run.tscn -- --level=wilds --calls=<calls.json>
##       [--area=x,y,w,h] [--out=<dir>] [--go-on] [--into-repo]
##       [--blank=W,H [--keep=name,outdoor,legend] [--ground=grass] [--keep-from=<level>]]
##   ... -- --plan=<C:/dev/review/world/plan/wilds_lay.md> [--calls-out=<calls.json>] [--out ...]
## --plan reads a plan's tables (tools/plan_calls.gd) in place of --calls:
## its Level section names the level and whether it is laid from blank,
## each row is a call, and each TOOL line is said with its row ("ROW
## Buildings 3 (H1), line 40: TOOL building ok: ..."); a plan that does not
## read is said line by line and nothing is laid. A cell's trailing
## "(...)" is a note, said as a NOTE line; a "(Q...)" note marks a row
## waiting on a word, left out with --skip-q. --dry reads the plan (and
## writes --calls-out) and lays nothing.
## --blank lays the calls on a blank level of W x H cells instead of the
## level as it is (TASK 107, a plan laid whole): every cell the ground, no
## walls, heights or relief, level.json only the --keep keys of the old
## one. A file of levels/<level>/ the run's level has none of is said
## ("GONE levels/wilds/relief.png"), and --into-repo removes it. A --level
## not under levels/ is a new one, laid from blank only, its kept keys read
## from --keep-from's level.json (maps' wilds_next, the Wilds re-laid under
## a working name). The runner's piece lays any building slot by its name
## (BuilderSession.any_slot); a player's builder never does.
## calls.json is a list of {"tool": <a builder tool's name>, "input": {...}}
## (the tools' inputs as BuilderSession.tools() gives them). Each is run in
## turn and its answer printed ("TOOL <name> ok: ..." or "TOOL <name>
## refused: ..."); the first refusal stops the run with nothing written
## unless --go-on. Then the layout and arrival warnings the change adds, the
## change accepted (a refusal there stops it too), the level saved and the
## world map's new problems said. The area is the whole level unless --area.
##
## Written to --out (default user://builder_run_<checkout>/), which is the
## run's own private overlay (Level.overlay_dir), so every level is read
## from levels/ and the shared user://levels/ overlay is never read or
## written. Each file that differs from levels/<level>/ is named
## ("CHANGED levels/wilds/level.json"); --into-repo copies those into
## levels/<level>/, level.json in the file's own words where unchanged
## (MapDoc's JSON_KEEP), so the diff shows only the change. What lands is
## the caller's own data change; the runner never commits. Exit 0 done,
## 1 bad arguments, 2 refused (nothing written to the repo).

const TEST_PORTS := preload("res://tests/test_ports.gd")
## A plan's tables read into calls (--plan, TASK 107).
const PLAN := preload("res://tools/plan_calls.gd")
## The files of a level the runner writes and compares.
const FILES := ["level.json", "layout.png", "height.png", "relief.png"]
## The marker a folder the runner may empty carries.
const MARK := ".builder_run"
## --blank's level.json keys kept unless --keep names others.
const BLANK_KEEP := "name,outdoor,legend"
## The grounds a blank level may be laid in (--ground).
const BLANK_GROUNDS: Array[String] = ["grass", "dirt", "stone", "tall_grass"]
const BLANK_LEAST := 8
const BLANK_MOST := 512


func _ready() -> void:
	get_tree().quit(run(OS.get_cmdline_user_args()))


## Runs the arguments [param words]; the exit code.
static func run(words: PackedStringArray) -> int:
	var args := {}
	for arg in words:
		if arg.begins_with("--") and arg.contains("="):
			args[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
		elif arg.begins_with("--"):
			args[arg.substr(2)] = true
	var calls: Variant = null
	if args.has("plan"):
		if not FileAccess.file_exists(str(args["plan"])):
			return _bad("--plan=<a plan's <level>_lay.md> (no file %s)" % args["plan"])
		var plan := PLAN.read(FileAccess.get_file_as_string(str(args["plan"])), args.has("skip-q"))
		for error: String in plan["errors"]:
			printerr("PLAN " + error)
		if not (plan["errors"] as Array).is_empty():
			return _bad("the plan has %d errors; nothing laid" % (plan["errors"] as Array).size())
		if args.has("level") and str(args["level"]) != str(plan["level"]):
			return _bad("--level=%s but the plan lays %s" % [args["level"], plan["level"]])
		args["level"] = plan["level"]
		if plan["from"] == "blank":
			args["blank"] = plan["size"]
			for key in ["keep", "ground", "keep_from"]:
				if not str(plan[key]).is_empty():
					args[key.replace("_", "-")] = plan[key]
		calls = plan["calls"]
		print("builder_run: the plan %s, %d calls from its rows" % [args["plan"], (calls as Array).size()])
		for note: String in plan["notes"]:
			print("NOTE " + note)
		if args.has("calls-out"):
			var file := FileAccess.open(str(args["calls-out"]), FileAccess.WRITE)
			file.store_string(JSON.stringify(calls, "\t"))
			file.close()
	if args.has("dry"):
		print("builder_run: --dry: the plan read, nothing laid")
		return 0
	var level_name := str(args.get("level", ""))
	var new_level := args.has("blank") and not level_name.is_empty() and not ResourceLoader.exists(Level.DIR + level_name + "/layout.png")
	if new_level and not level_name.is_valid_filename():
		return _bad("--level=%s is no level name" % level_name)
	if new_level and not ResourceLoader.exists(Level.DIR + str(args.get("keep-from", "")) + "/layout.png"):
		return _bad("--level=%s is a new level: --keep-from=<a level under levels/> gives its kept keys" % level_name)
	if not new_level and (level_name.is_empty() or not ResourceLoader.exists(Level.DIR + level_name + "/layout.png")):
		return _bad("--level=<a level under levels/> is needed, or --blank with --keep-from for a new one (got \"%s\")" % level_name)
	if calls == null:
		calls = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("calls", ""))))
	if not calls is Array:
		return _bad("--calls=<a json file holding a list of {\"tool\", \"input\"}> or --plan=<a plan's md> is needed")
	var out := str(args.get("out", "user://builder_run_%s/" % TEST_PORTS.checkout())).replace("\\", "/")
	if not out.ends_with("/"):
		out += "/"
	var refused := _out_refused(out)
	if not refused.is_empty():
		return _bad(refused)
	_clear(out)
	var kept_overlay := Level.overlay_dir
	Level.overlay_dir = out
	var code := _run_in(level_name, calls, args, out)
	Level.overlay_dir = kept_overlay
	return code


static func _run_in(level_name: String, calls: Array, args: Dictionary, out: String) -> int:
	# A new level laid from blank (maps' wilds_next) is read from --keep-from's, for its kept keys, and written under its own name.
	var new_level := args.has("blank") and not ResourceLoader.exists(Level.DIR + level_name + "/layout.png")
	var doc := MapDoc.from_level(str(args["keep-from"]) if new_level else level_name)
	if new_level:
		doc.folder = Level.overlay_dir + level_name + "/"
		doc.source_text = ""
	if args.has("blank"):
		var why := blank(doc, str(args["blank"]), str(args.get("keep", BLANK_KEEP)), str(args.get("ground", "grass")))
		if not why.is_empty():
			return _bad(why)
		print("builder_run: from blank, %d x %d cells of %s, level.json keeping %s" % [doc.map.size.x, doc.map.size.y,
			args.get("ground", "grass"), ", ".join(doc.config.keys()) if not doc.config.is_empty() else "nothing"])
	var area := Rect2i(Vector2i.ZERO, doc.map.size)
	if args.has("area"):
		var parts := str(args["area"]).split(",")
		if parts.size() != 4:
			return _bad("--area=x,y,w,h (got %s)" % args["area"])
		area = Rect2i(int(parts[0]), int(parts[1]), int(parts[2]), int(parts[3]))
	var session := BuilderSession.new(doc, area, level_name, null)
	session.any_slot = true
	print("builder_run: %s, area %s, %d calls" % [level_name, session.area, calls.size()])
	var layout_before := BuilderSession.layout_faults(doc)
	var arrivals_before := session.arrival_faults(doc)
	var problems_before := WorldMap.build().problems()
	var stopped := false
	for call: Variant in calls:
		if not call is Dictionary or not (call as Dictionary).has("tool"):
			return _bad("a call is {\"tool\": <name>, \"input\": {...}} (got %s)" % [call])
		var answer := session.run_tool(str(call["tool"]), call.get("input", {}))
		var ok := bool(answer.get("ok", false))
		print("%sTOOL %s %s: %s" % ["ROW %s: " % call["row"] if call.has("row") else "", call["tool"], "ok" if ok else "refused", answer.get("text", answer)])
		if not ok and not args.has("go-on"):
			stopped = true
			break
	if stopped:
		print("builder_run: stopped at the refusal; nothing written (--go-on runs on past one)")
		return 2
	for news in session.layout_news(layout_before):
		print("LAYOUT %s" % news)
	for news in session.arrival_news(arrivals_before):
		print("ARRIVAL %s (%s)" % [news, BuilderSession.ARRIVAL_SAYS])
	# Who comes to the spots the change lays (859).
	if str(session.working.config.get("spots")) != str(doc.config.get("spots")):
		for users in session.spot_preview():
			print("SPOTS %s" % users)
	if not session.accept():
		print("builder_run: not accepted: %s; nothing written" % (session.refused if not session.refused.is_empty() else "no change"))
		return 2
	if session.created_doc != null:
		print("builder_run: a new area beyond the edge (%s) is not written by the runner" % session.created)
	if not doc.save():
		print("builder_run: not saved: %s" % doc.report)
		return 2
	print("builder_run: %s" % doc.report)
	for problem in WorldMap.build().problems():
		if problem not in problems_before:
			print("WORLD %s" % problem)
	var changed := changed_files(out + level_name + "/", Level.DIR + level_name + "/")
	for file in changed:
		print("CHANGED levels/%s/%s" % [level_name, file])
	var gone := gone_files(out + level_name + "/", Level.DIR + level_name + "/")
	for file in gone:
		print("GONE levels/%s/%s (the run's level has none)" % [level_name, file])
	if changed.is_empty() and gone.is_empty():
		print("builder_run: no file differs from levels/%s/" % level_name)
	if args.has("into-repo"):
		for file in changed:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Level.DIR + level_name))
			var into := ProjectSettings.globalize_path(Level.DIR + level_name + "/" + file)
			var copied := DirAccess.copy_absolute(ProjectSettings.globalize_path(out + level_name + "/" + file), into)
			print("WROTE %s%s" % [into, "" if copied == OK else " FAILED (%s)" % error_string(copied)])
		for file in gone:
			for each: String in [file, file + ".import"]:
				var there := ProjectSettings.globalize_path(Level.DIR + level_name + "/" + each)
				if FileAccess.file_exists(there):
					var removed := DirAccess.remove_absolute(there)
					print("REMOVED %s%s" % [there, "" if removed == OK else " FAILED (%s)" % error_string(removed)])
	else:
		print("builder_run: written to %s (--into-repo copies the changed files into levels/%s/)" % [ProjectSettings.globalize_path(out + level_name + "/"), level_name])
	return 0


## The files of [constant FILES] in [param made] that differ from
## [param from]'s: level.json by its text, the images as the game reads
## them (each through LevelMap and back: MapDoc writes the pixels between
## cells, which nothing reads, black where a hand-laid file may hold a
## colour, so pixel for pixel every save would differ).
static func changed_files(made: String, from: String) -> Array[String]:
	var out: Array[String] = []
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(from + "level.json")) if FileAccess.file_exists(from + "level.json") else {}
	var mine := _read(made, config if config is Dictionary else {})
	var theirs := _read(from, config if config is Dictionary else {})
	for file: String in FILES:
		if not FileAccess.file_exists(made + file):
			continue
		if file.ends_with(".json"):
			if not FileAccess.file_exists(from + file) or FileAccess.get_file_as_string(made + file) != FileAccess.get_file_as_string(from + file):
				out.append(file)
		elif theirs.get(file) == null or mine.get(file) == null or not _same_pixels(mine[file], theirs[file]):
			out.append(file)
	return out


## The files of [constant FILES] in [param from] (levels/<level>/) that the
## run's level [param made] has none of: a level laid from blank has no
## heights or relief till terrain lays them, and the old ones would not
## fit its size.
static func gone_files(made: String, from: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in FILES:
		if FileAccess.file_exists(made + "layout.png") and not FileAccess.file_exists(made + file) and FileAccess.file_exists(from + file):
			out.append(file)
	return out


## Makes [param doc] a blank level for --blank=W,H (TASK 107, a plan laid
## whole, maps' "from: blank"): [param size_text] cells, every one
## [param ground], no walls or doors, no heights or relief, and level.json
## only the keys named in [param keep_text] (comma-separated) of the level
## as it was. Why not, or "".
static func blank(doc: MapDoc, size_text: String, keep_text: String, ground: String) -> String:
	var parts := size_text.split(",")
	if parts.size() != 2 or not parts[0].strip_edges().is_valid_int() or not parts[1].strip_edges().is_valid_int():
		return "--blank=W,H in cells (got %s)" % size_text
	var size := Vector2i(int(parts[0]), int(parts[1]))
	if size.x < BLANK_LEAST or size.y < BLANK_LEAST or size.x > BLANK_MOST or size.y > BLANK_MOST:
		return "--blank is %d to %d cells a side (got %s)" % [BLANK_LEAST, BLANK_MOST, size_text]
	if ground not in BLANK_GROUNDS:
		return "--ground is one of %s (got %s)" % [", ".join(BLANK_GROUNDS), ground]
	var kept := {}
	for key: String in keep_text.split(",", false):
		if doc.config.has(key.strip_edges()):
			kept[key.strip_edges()] = (doc.config[key.strip_edges()] as Variant)
	doc.config = kept.duplicate(true)
	doc.map = LevelMap.new(size, doc.config)
	for y in size.y:
		for x in size.x:
			doc.map.cells[Vector2i(x, y)] = ground
	doc.had_heights = false
	doc.heights_dirty = false
	doc.relief_dirty = false
	doc.relief_changed = false
	doc.config_dirty = true
	doc.dirty = true
	doc._read_images = {}
	return ""


## Level [param folder]'s images as the game reads them, written again by
## LevelMap: file name -> Image (null where the folder has none).
static func _read(folder: String, config: Dictionary) -> Dictionary:
	var layout: Image = Image.load_from_file(ProjectSettings.globalize_path(folder + "layout.png")) if FileAccess.file_exists(folder + "layout.png") else Level._image(folder + "layout.png")
	if layout == null:
		return {}
	var map := LevelMap.from_image(layout, config)
	var out := {"layout.png": map.to_image(), "height.png": null, "relief.png": null}
	var height: Image = Image.load_from_file(ProjectSettings.globalize_path(folder + "height.png")) if FileAccess.file_exists(folder + "height.png") else Level._image(folder + "height.png")
	if height != null and map.read_heights(height):
		out["height.png"] = map.to_height_image()
	var relief: Image = Image.load_from_file(ProjectSettings.globalize_path(folder + "relief.png")) if FileAccess.file_exists(folder + "relief.png") else Level._image(folder + "relief.png")
	if relief != null and map.read_relief(relief):
		out["relief.png"] = map.to_relief_image()
	return out


static func _same_pixels(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	var first := a.duplicate() as Image
	var second := b.duplicate() as Image
	first.convert(Image.FORMAT_RGBA8)
	second.convert(Image.FORMAT_RGBA8)
	return first.get_data() == second.get_data()


## Why [param out] may not hold the run, or "": never the shared overlay,
## never inside the project, and a folder already there only when it is
## an earlier run's (it carries [constant MARK]) or empty.
static func _out_refused(out: String) -> String:
	var where := ProjectSettings.globalize_path(out).simplify_path().to_lower()
	var overlay := ProjectSettings.globalize_path(Level.OVERLAY).simplify_path().to_lower()
	var project := ProjectSettings.globalize_path("res://").simplify_path().to_lower()
	if where == overlay or where.begins_with(overlay + "/") or overlay.begins_with(where + "/"):
		return "--out may not be the shared overlay (%s) or hold it" % overlay
	if where == project or where.begins_with(project + "/") or project.begins_with(where + "/"):
		return "--out may not be inside the project or hold it (%s)" % project
	if DirAccess.dir_exists_absolute(where) and not FileAccess.file_exists(where + "/" + MARK):
		var found := DirAccess.get_files_at(where).size() + DirAccess.get_directories_at(where).size()
		if found > 0:
			return "--out %s holds files that are not a builder_run's: name an empty folder" % where
	return ""


## Empties [param out] (an earlier run's, checked by _out_refused), so no
## level of an earlier run is read as edited, and marks it.
static func _clear(out: String) -> void:
	var where := ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(where)
	for level_name in DirAccess.get_directories_at(where):
		for file in DirAccess.get_files_at(where + level_name):
			DirAccess.remove_absolute(where + level_name + "/" + file)
		DirAccess.remove_absolute(where + level_name)
	var mark := FileAccess.open(where + MARK, FileAccess.WRITE)
	mark.store_string("builder_run's folder (decision 851): emptied at each run\n")
	mark.close()


static func _bad(why: String) -> int:
	printerr("builder_run: " + why)
	return 1
