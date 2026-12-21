extends RefCounted
## A plan's tables (maps' <level>_lay.md, TASK 107) as builder tool calls
## for tools/builder_run (decision 851): read(text) gives the level, how it
## is laid (from blank, its size, the level.json keys kept, its ground) and
## the calls in the order they are laid, each with the plan row it came from.
##
## The plan is markdown: a "## <Section>" heading, then a pipe table (a
## header row of column names, a --- row, a row a thing). "## Level" holds
## "key: value" lines instead (level, from: blank|level, size: W,H, keep:
## a,b,c, ground). Cells are "x,y", rects "x,y,w,h", lists ";"-separated,
## yes/no for a flag; an empty cell is not given. Text outside the tables is
## the plan's notes and is left alone. An unknown section or column, a
## missing column, a value that does not read and a row with nothing in a
## needed column are each an error, naming the line; with any error there
## are no calls.

## Section -> {tool, columns: column -> type, needed: columns a row must fill}.
## A column's type: cell, cells, rect, rects, int, num, nums, text, texts,
## side (or "dx,dy"), compass (the eight, or "dx,dy"), flag, outlines
## (outlines of cells, each "x,y;x,y;...", parted by "/"), hours ("from-to",
## each 0 to 24), label (the plan's own name for the row, in the report only).
## A Woods row gives a rect or points (an outline, its cells filled: those whose
## middles lie inside), holes (outlines left out: a clearing, a track's gap) and
## ragged (2 to 4: how deep its edge is eaten, by a noise its seed makes; with no
## seed, the seed is the row's first corner or point, so a plan laid again lays
## the same cells).
const SECTIONS := {
	"Woods": {"tool": "paint", "columns": {"rect": "rect", "points": "cells", "holes": "outlines", "ragged": "int", "seed": "int", "name": "label"},
		"needed": []},
	"Ground": {"tool": "paint", "columns": {"ground": "text", "rects": "rects", "cells": "cells", "name": "label"}, "needed": ["ground"]},
	"Waters": {"tool": "water", "columns": {"name": "label", "points": "cells", "width": "nums", "closed": "flag"}, "needed": ["points"]},
	"Roads": {"tool": "road", "columns": {"name": "label", "ground": "text", "width": "num", "points": "cells", "winding": "flag"}, "needed": ["points"]},
	"Stamps": {"tool": "stamp", "columns": {"prefab": "text", "at": "cell", "turns": "int", "pad": "flag", "name": "label"}, "needed": ["prefab", "at"]},
	"Places": {"tool": "mark_place", "columns": {"key": "text", "kind": "text", "at": "cell", "radius": "int", "holder": "text", "town": "text",
		"name": "text", "shown": "text", "where": "text", "rect": "rect"}, "needed": ["key", "kind", "at"]},
	"Plots": {"tool": "plot", "columns": {"key": "text", "rect": "rect", "street": "side"}, "needed": ["key", "rect"]},
	"Buildings": {"tool": "building", "columns": {"label": "label", "kind": "text", "size": "text", "at": "cell", "front": "side", "use": "text",
		"town": "text", "name": "text", "pad": "flag"}, "needed": ["kind", "at"]},
	"Walls": {"tool": "", "columns": {"kind": "text", "rect": "rect", "gates": "texts", "town": "text", "name": "label"}, "needed": ["kind", "rect"]},
	"Things": {"tool": "place", "columns": {"thing": "text", "at": "cell", "name": "text", "use": "text", "items": "texts", "loot": "text",
		"facing": "compass", "label": "label"}, "needed": ["thing", "at"]},
	"Pieces": {"tool": "piece", "columns": {"kind": "text", "at": "cell", "facing": "side", "variant": "int", "yaw": "num", "label": "label"},
		"needed": ["kind", "at"]},
	"Decor": {"tool": "decor", "columns": {"kind": "text", "at": "cell", "side": "side", "variant": "int", "label": "label"}, "needed": ["kind", "at"]},
	"Spots": {"tool": "spot", "columns": {"at": "cell", "use": "text", "pose": "text", "face": "cell", "trade": "text", "town": "text",
		"pair": "text", "order": "int", "label": "label"}, "needed": ["at", "use", "face"]},
	"Links": {"tool": "link", "columns": {"at": "cell", "to_map": "text", "to_spawn": "text", "arrive": "cell", "cue": "text", "closed": "flag",
		"label": "label"}, "needed": ["at", "to_map", "to_spawn"]},
	"Monsters": {"tool": "place", "columns": {"kind": "text", "at": "cell", "idle": "text", "point": "cell", "radius": "int", "facing": "compass",
		"name": "text", "loot": "text", "hours": "hours", "label": "label"}, "needed": ["kind", "at"]},
	"Spawns": {"tool": "spawn", "columns": {"key": "text", "at": "cell", "label": "label"}, "needed": ["key", "at"]},
}
## The order the sections are laid in, whatever order the plan has them in:
## fords (Ground) before the rivers that keep them, the stockpile places
## before the buildings and sites that name their town, the ways off and the
## starts after the ground, buildings and walls and before what stands on the
## floor (a tool's cut-off check floods from the starts and arrivals, 844: a
## river laid after them would be refused for the ground across it, and a spot
## laid before them is refused as reached from nowhere).
const ORDER: Array[String] = ["Woods", "Ground", "Waters", "Roads", "Stamps", "Places", "Plots", "Buildings", "Walls", "Links", "Spawns",
	"Things", "Pieces", "Decor", "Spots", "Monsters"]
## A facing's step -> its compass word.
const COMPASS := {Vector2i(0, -1): "north", Vector2i(1, -1): "north-east", Vector2i(1, 0): "east", Vector2i(1, 1): "south-east",
	Vector2i(0, 1): "south", Vector2i(-1, 1): "south-west", Vector2i(-1, 0): "west", Vector2i(-1, -1): "north-west"}
## The "## Level" lines read.
const LEVEL_KEYS: Array[String] = ["level", "from", "size", "keep", "ground", "keep_from"]


## [param text] read: {level, from ("blank" or "level"), size (W,H text,
## "" for none), keep, ground, keep_from (a new level's: the level its kept
## keys come from), calls: [{tool, input, row}], errors: lines, notes: the
## cells' notes, a line each}. A cell's trailing "(...)" is a note, taken off
## its value (a label keeps it); a "(Q...)" note anywhere in a row marks it
## waiting on a word, left out when [param skip_q].
static func read(text: String, skip_q := false) -> Dictionary:
	var out := {"level": "", "from": "level", "size": "", "keep": "", "ground": "", "keep_from": "", "calls": [], "errors": [], "notes": []}
	var notes: Array[String] = []
	var errors: Array[String] = []
	var rows_of := {}  # section -> [{line, values}]
	var section := ""
	var header: Array[String] = []
	var lines := text.replace("\r", "").split("\n")
	for n in lines.size():
		var line := lines[n].strip_edges()
		var where := "line %d" % (n + 1)
		if line.begins_with("## "):
			section = line.substr(3).strip_edges()
			header = []
			if section != "Level" and not SECTIONS.has(section):
				errors.append("%s: no section \"%s\" (there are: Level, %s)" % [where, section, ", ".join(ORDER)])
				section = ""
			elif section != "Level":
				rows_of[section] = rows_of.get(section, [])
			continue
		if line.begins_with("#"):
			section = ""
			continue
		if section.is_empty() or line.is_empty():
			continue
		if section == "Level":
			var colon := line.find(":")
			if colon < 0 or line.begins_with("|"):
				continue
			var key := line.substr(0, colon).strip_edges().to_lower().trim_prefix("- ")
			if key in LEVEL_KEYS:
				out[key] = line.substr(colon + 1).strip_edges()
			continue
		if not line.begins_with("|"):
			continue
		var cells := _cells_of(line)
		if header.is_empty():
			for column in cells:
				var name := column.to_lower()
				if not (SECTIONS[section]["columns"] as Dictionary).has(name):
					errors.append("%s: %s has no column \"%s\" (it has: %s)" % [where, section, column, ", ".join((SECTIONS[section]["columns"] as Dictionary).keys())])
				header.append(name)
			for needed: String in SECTIONS[section]["needed"]:
				if needed not in header:
					errors.append("%s: %s needs a column \"%s\"" % [where, section, needed])
			continue
		if cells.all(func(cell: String) -> bool: return cell.replace("-", "").replace(":", "").strip_edges().is_empty()):
			continue  # The --- row.
		var values := {}
		var row_notes: Array[String] = []
		var waits := false
		for i in mini(cells.size(), header.size()):
			var value := cells[i]
			waits = waits or "(Q" in value
			var note := value.rfind(" (") if value.ends_with(")") else -1
			if value.begins_with("(") and value.ends_with(")"):
				note = 0
			if note >= 0 and SECTIONS[section]["columns"].get(header[i]) != "label":
				row_notes.append("%s: %s" % [header[i], value.substr(note).strip_edges().trim_prefix("(").trim_suffix(")")])
				value = value.substr(0, note).strip_edges()
			if not value.is_empty():
				values[header[i]] = value
		(rows_of[section] as Array).append({"line": n + 1, "values": values, "notes": row_notes, "waits": waits})
	if out["from"] not in ["blank", "level"]:
		errors.append("Level: from is blank or level (got %s)" % out["from"])
	if out["from"] == "blank" and _numbers(out["size"]).size() != 2:
		errors.append("Level: from blank needs a size W,H (got \"%s\")" % out["size"])
	var calls: Array = []
	for name in ORDER:
		var count := 0
		for row: Dictionary in rows_of.get(name, []):
			count += 1
			var where := "line %d (%s row %d)" % [row["line"], name, count]
			for note: String in row["notes"]:
				notes.append("%s: %s" % [where, note])
			if row["waits"]:
				notes.append("%s: waits on a word (Q)%s" % [where, ", left out" if skip_q else ""])
				if skip_q:
					continue
			var made := _call(name, row["values"], errors, where)
			if made.is_empty():
				continue
			var label := ""
			for column: String in row["values"]:
				if SECTIONS[name]["columns"].get(column) == "label":
					label = str(row["values"][column])
			made["row"] = "%s %d%s, line %d" % [name, count, " (%s)" % label if not label.is_empty() else "", row["line"]]
			calls.append(made)
	out["errors"] = errors
	out["notes"] = notes
	out["calls"] = calls if errors.is_empty() else []
	return out


## One row's call ({tool, input}), or {} with the error said in [param errors].
static func _call(section: String, values: Dictionary, errors: Array[String], where: String) -> Dictionary:
	var spec: Dictionary = SECTIONS[section]
	var got := {}
	for needed: String in spec["needed"]:
		if not values.has(needed):
			errors.append("%s: no %s" % [where, needed])
			return {}
	for column: String in values:
		if not (spec["columns"] as Dictionary).has(column):
			continue
		var value: Variant = _value(str(values[column]), spec["columns"][column])
		if value == null:
			errors.append("%s: %s \"%s\" is not a %s" % [where, column, values[column], spec["columns"][column]])
			return {}
		got[column] = value
	var tool: String = spec["tool"]
	var input := {}
	match section:
		"Woods":
			if got.has("rect") == got.has("points"):
				errors.append("%s: a wood gives a rect or points (an outline), one of them" % where)
				return {}
			var ragged: int = got.get("ragged", 0)
			if ragged != 0 and (ragged < 2 or ragged > 4):
				errors.append("%s: ragged is 2 to 4 (got %d)" % [where, ragged])
				return {}
			if not got.has("points") and not got.has("holes") and ragged == 0:
				input = {"ground": "void", "rects": [got["rect"]]}
			else:
				var cells := wood_cells(got)
				if cells.is_empty():
					errors.append("%s: the wood holds no cells" % where)
					return {}
				input = {"ground": "void", "cells": cells}
		"Ground":
			input = {"ground": got["ground"]}
			for key in ["rects", "cells"]:
				if got.has(key):
					input[key] = got[key]
		"Waters":
			input = {"points": got["points"]}
			var widths: Array = got.get("width", [])
			if widths.size() == 1:
				input["width"] = widths[0]
			elif widths.size() > 1:
				input["widths"] = widths
			if got.get("closed", false):
				input["closed"] = true
		"Roads":
			input = {"points": got["points"], "straight": not got.get("winding", false)}
			if got.has("ground"):
				input["kind"] = got["ground"]
			if got.has("width"):
				input["width"] = got["width"]
		"Buildings":
			input = _copy(got, ["kind", "size", "at", "use", "town", "name", "pad"])
			if got.has("front"):
				input["facing"] = got["front"]
		"Walls":
			match got["kind"]:
				"fence":
					tool = "fence"
					var gates: Array = got.get("gates", [])
					input = {"rect": got["rect"], "gate": gates[0] if gates.size() == 1 else "none" if gates.is_empty() else ""}
					if input["gate"] == "":
						errors.append("%s: a fence has one gate side or none" % where)
						return {}
				"town_wall":
					tool = "town_wall"
					input = {"rect": got["rect"], "town": got.get("town", "")}
					var cells: Array = []
					for gate: String in got.get("gates", []):
						var at: Variant = _value(gate, "cell")
						if at == null:
							errors.append("%s: a town wall's gate is a cell x,y (got %s)" % [where, gate])
							return {}
						cells.append(at)
					if not cells.is_empty():
						input["gates"] = cells
				_:
					errors.append("%s: a wall's kind is fence or town_wall (got %s)" % [where, got["kind"]])
					return {}
		"Monsters":
			input = _copy(got, ["at", "facing", "name", "loot", "hours"])
			input["thing"] = got["kind"]
			if got.has("idle"):
				input["idle"] = _copy(got, ["point", "radius"])
				input["idle"]["mode"] = got["idle"]
		_:
			input = _copy(got, (spec["columns"] as Dictionary).keys().filter(func(column: String) -> bool: return spec["columns"][column] != "label"))
	return {"tool": tool, "input": input}


## A Woods row's cells ([x, y] each, in rows): its rect or its outline filled, its holes left out, its
## edge eaten [code]ragged[/code] deep by a noise seeded by its seed (else its first corner or point).
static func wood_cells(got: Dictionary) -> Array:
	var inside := {}
	if got.has("rect"):
		var rect: Dictionary = got["rect"]
		for y in range(rect["y"], rect["y"] + rect["h"]):
			for x in range(rect["x"], rect["x"] + rect["w"]):
				inside[Vector2i(x, y)] = true
	else:
		inside = _filled(got["points"])
	for hole: Array in got.get("holes", []):
		for cell: Vector2i in _filled(hole):
			inside.erase(cell)
	var ragged: int = got.get("ragged", 0)
	if ragged > 0:
		var first: Array = [got["rect"]["x"], got["rect"]["y"]] if got.has("rect") else got["points"][0]
		var noise := FastNoiseLite.new()
		noise.seed = int(got["seed"]) if got.has("seed") else int(first[0]) * 7919 + int(first[1]) * 104729
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.frequency = 0.15
		var depth := _edge_depth(inside, ragged)
		for cell: Vector2i in depth:
			var eaten := roundi((noise.get_noise_2d(cell.x, cell.y) + 1.0) * 0.5 * ragged)
			if depth[cell] <= eaten:
				inside.erase(cell)
	var cells: Array = inside.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return cells.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])


## The cells whose middles lie inside the outline [param points] ([x, y] each).
static func _filled(points: Array) -> Dictionary:
	var outline := PackedVector2Array()
	for point: Array in points:
		outline.append(Vector2(point[0], point[1]) + Vector2(0.5, 0.5))
	var out := {}
	if outline.size() < 3:
		return out
	var box := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		box = box.expand(point)
	for y in range(floori(box.position.y), ceili(box.end.y) + 1):
		for x in range(floori(box.position.x), ceili(box.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y) + Vector2(0.5, 0.5), outline):
				out[Vector2i(x, y)] = true
	return out


## Each cell of [param inside] within [param most] steps of a cell not in it (1: on its edge), by its steps.
static func _edge_depth(inside: Dictionary, most: int) -> Dictionary:
	var depth := {}
	var ring: Array[Vector2i] = []
	for cell: Vector2i in inside:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not inside.has(cell + step):
				depth[cell] = 1
				ring.append(cell)
				break
	for d in range(2, most + 1):
		var next: Array[Vector2i] = []
		for cell in ring:
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if inside.has(cell + step) and not depth.has(cell + step):
					depth[cell + step] = d
					next.append(cell + step)
		ring = next
	return depth


static func _copy(got: Dictionary, keys: Array) -> Dictionary:
	var out := {}
	for key: String in keys:
		if got.has(key):
			out[key] = got[key]
	return out


## [param text] as [param type] says, or null if it does not read.
static func _value(text: String, type: String) -> Variant:
	match type:
		"label", "text":
			return text
		"texts":
			return Array(text.split(";", false)).map(func(part: String) -> String: return part.strip_edges())
		"side":
			var side: Variant = _compass(text)
			return side if side in ["north", "east", "south", "west"] else null
		"compass":
			return _compass(text)
		"flag":
			return {"yes": true, "true": true, "no": false, "false": false}.get(text.to_lower())
		"int":
			return int(text) if text.is_valid_int() else null
		"num":
			return float(text) if text.is_valid_float() else null
		"nums":
			var out := []
			for part in text.split(";", false):
				if not part.strip_edges().is_valid_float():
					return null
				out.append(float(part))
			return out
		"cell":
			var numbers := _numbers(text)
			return [numbers[0], numbers[1]] if numbers.size() == 2 else null
		"cells":
			var out := []
			for part in text.split(";", false):
				var cell: Variant = _value(part, "cell")
				if cell == null:
					return null
				out.append(cell)
			return out if not out.is_empty() else null
		"outlines":
			var out := []
			for part in text.split("/", false):
				var outline: Variant = _value(part, "cells")
				if outline == null or (outline as Array).size() < 3:
					return null
				out.append(outline)
			return out if not out.is_empty() else null
		"hours":
			var numbers := _numbers(text.replace("-", ","))
			return numbers if numbers.size() == 2 and numbers.all(func(hour: int) -> bool: return hour >= 0 and hour <= 24) else null
		"rect":
			var numbers := _numbers(text)
			return {"x": numbers[0], "y": numbers[1], "w": numbers[2], "h": numbers[3]} if numbers.size() == 4 and numbers[2] > 0 and numbers[3] > 0 else null
		"rects":
			var out := []
			for part in text.split(";", false):
				var rect: Variant = _value(part, "rect")
				if rect == null:
					return null
				out.append(rect)
			return out if not out.is_empty() else null
	return null


## A facing as a compass word: one of the eight, or "dx,dy" (y down: "0,-1"
## north, "1,1" south-east); null if neither.
static func _compass(text: String) -> Variant:
	if text.to_lower() in COMPASS.values():
		return text.to_lower()
	var numbers := _numbers(text)
	if numbers.size() != 2:
		return null
	return COMPASS.get(Vector2i(clampi(numbers[0], -1, 1), clampi(numbers[1], -1, 1)))


## The whole numbers in "x,y[,...]", or [] if any part is not one.
static func _numbers(text: String) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(","):
		if not part.strip_edges().is_valid_int():
			return [] as Array[int]
		out.append(int(part.strip_edges()))
	return out


## A table row's cells, trimmed ("| a | b |" -> ["a", "b"]).
static func _cells_of(line: String) -> Array[String]:
	var inner := line.strip_edges().trim_prefix("|").trim_suffix("|")
	var out: Array[String] = []
	for cell in inner.split("|"):
		out.append(cell.strip_edges())
	return out
