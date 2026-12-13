class_name FrameParts
extends RefCounted
## TASK 48's probe (test only, off unless PSYKINETIC_FRAME_PARTS=1 is in the
## client's environment): one "[frame]" line for each frame longer than
## LONG_MSEC, naming what the frame spent its time on. A frame here is the
## view's own: from one Client3D._process to the next (Client3D.lifted's
## timing), so it holds the view's work, Main's _process (it runs last),
## the render, and the next frame's network poll (the messages handled).
## The line gives the view's parts (Client3D._process timed call by call,
## the five longest), Main's _process, the messages handled (kinds, counts,
## ms; the bytes of one whose handler took over SIZE_USEC), the engine's own
## process, physics and render times (its last measured frame), what none of
## those hold (the rest: the engine and the driver outside the scripts),
## the prints redrawn and the tracks' marks, whether World.tracks_changed
## was handled, and the pipeline compiles, nodes, objects and static memory
## the frame made. Kinds only: no player's or companion's name or id.
## Off, the cost is one bool read per timed call.

const LONG_MSEC := 100.0
## A message whose handler took longer than this has its size counted
## (var_to_bytes, only then: the count is itself work).
const SIZE_USEC := 5000
## The view's parts named on a line: the longest this many.
const TOP_PARTS := 5

static var on := OS.get_environment("PSYKINETIC_FRAME_PARTS") == "1"
## How many "[frame]" lines were printed (a test reads it).
static var lines := 0
static var _parts: Dictionary = {}
static var _messages: Dictionary = {}
static var _notes: Dictionary = {}
static var _mark := 0
static var _before: Array = []
static var _measuring := false


## The time since the last mark added to the view's part [param name]; the
## mark moved to now.
static func at(name: StringName) -> void:
	var now := Time.get_ticks_usec()
	_parts[name] = int(_parts.get(name, 0)) + now - _mark
	_mark = now


## [param usec] added to [param name] outside the view's parts (Main's own).
static func add(name: StringName, usec: int) -> void:
	_notes[name] = int(_notes.get(name, 0)) + usec


## A note on this frame: [param value] kept (the last wins).
static func note(name: StringName, value: Variant) -> void:
	_notes[name] = value


## A message of [param kind] handled in [param usec].
static func message(kind: String, usec: int, data: Dictionary) -> void:
	var row: Array = _messages.get(kind, [0, 0, 0])
	row[0] = int(row[0]) + 1
	row[1] = int(row[1]) + usec
	if usec > SIZE_USEC:
		row[2] = int(row[2]) + var_to_bytes(data).size()
	_messages[kind] = row


## The view's frame of [param frame_msec] ended (from Client3D._process, at
## its start): its line printed when it was long, then a new frame begun.
## [param compiles] the engine's pipeline compiles so far; [param viewport]
## the view's viewport, its render timed from the first call on.
static func close(frame_msec: float, compiles: int, viewport: RID) -> String:
	if not _measuring and viewport.is_valid():
		RenderingServer.viewport_set_measure_render_time(viewport, true)
		_measuring = true
	var counts: Array = [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			compiles, int(Performance.get_monitor(Performance.MEMORY_STATIC))]
	var line := ""
	if frame_msec > LONG_MSEC and not is_inf(frame_msec) and not _before.is_empty():
		var made: Array = []
		for i in counts.size():
			made.append(int(counts[i]) - int(_before[i]))
		var engine := {
			"process": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			"physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"render_cpu": RenderingServer.viewport_get_measured_render_time_cpu(viewport) if viewport.is_valid() else 0.0,
			"render_gpu": RenderingServer.viewport_get_measured_render_time_gpu(viewport) if viewport.is_valid() else 0.0,
			"setup": RenderingServer.get_frame_setup_time_cpu(),
		}
		line = describe(frame_msec, _parts, _messages, _notes, engine, made)
		print(line)
		lines += 1
	_parts = {}
	_messages = {}
	_notes = {}
	_before = counts
	_mark = Time.get_ticks_usec()
	return line


## A long frame's line (pure: view_test reads it). [param parts] the view's
## parts (name: usec), [param messages] (kind: [count, usec, bytes]),
## [param notes] (main: usec; prints_drawn, prints_usec, marks,
## tracks_changed), [param engine] (process, physics, render_cpu,
## render_gpu, setup: ms), [param made] [nodes, objects, compiles, static
## memory bytes].
static func describe(frame_msec: float, parts: Dictionary, messages: Dictionary, notes: Dictionary, engine: Dictionary, made: Array) -> String:
	var view := 0
	var names: Array = parts.keys()
	for name: StringName in names:
		view += int(parts[name])
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return int(parts[a]) > int(parts[b]) or int(parts[a]) == int(parts[b]) and str(a) < str(b))
	var top: Array[String] = []
	for name: StringName in names.slice(0, TOP_PARTS):
		top.append("%s %.1f" % [name, int(parts[name]) / 1000.0])
	var handled := 0
	var kinds: Array = messages.keys()
	kinds.sort()
	var heard: Array[String] = []
	for kind: String in kinds:
		var row: Array = messages[kind]
		handled += int(row[1])
		heard.append("%s %d x %.1f ms%s" % [kind, int(row[0]), int(row[1]) / 1000.0, " (%d bytes)" % int(row[2]) if int(row[2]) > 0 else ""])
	var main := int(notes.get(&"main", 0))
	var render := float(engine.get("render_cpu", 0.0))
	var rest := frame_msec - (view + main + handled) / 1000.0 - render
	return ("[frame] %.0f ms: view %.1f ms (%s), main %.1f ms, messages %.1f ms (%s); engine process %.1f, physics %.1f, render cpu %.1f gpu %.1f, setup %.1f ms; "
			+ "the rest %.1f ms; prints redrawn %d in %.1f ms, marks %d, tracks_changed %s; compiles %+d, nodes %+d, objects %+d, static memory %+.1f MB") % [
			frame_msec, view / 1000.0, ", ".join(top) if not top.is_empty() else "none", main / 1000.0, handled / 1000.0,
			", ".join(heard) if not heard.is_empty() else "none", float(engine.get("process", 0.0)), float(engine.get("physics", 0.0)), render,
			float(engine.get("render_gpu", 0.0)), float(engine.get("setup", 0.0)), rest, int(notes.get(&"prints_drawn", 0)),
			int(notes.get(&"prints_usec", 0)) / 1000.0, int(notes.get(&"marks", -1)), "handled" if notes.get(&"tracks_changed", false) else "no",
			int(made[2]), int(made[0]), int(made[1]), int(made[3]) / 1048576.0]
