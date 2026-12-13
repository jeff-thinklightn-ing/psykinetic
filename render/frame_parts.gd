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
## Step 2 (the coordinator's go, 12-13): the frame cut whole by its own
## timestamps (the "cut"): the view's _process; the view's children till
## Main starts (the puppets' own process); Main; Main's end till the draw
## (timers, tweens, the deleted); the draw; the draw's end till the next
## SceneTree.process_frame (the input's events, the physics steps and the
## multiplayer poll: the sim's RPCs and the synchronizers); process_frame
## till the next view (process_frame's resumed awaits, call_deferred's
## queue, the autoloads' _process). Named inside them ("within"): World's
## and Net's _process, the server's tick RPC (World._net_tick, with every
## World.ticked handler), Main's input, the settings file's write, the
## server-status question, and the tour bot's own work (its per-frame
## sampler and its clicks), so a stall in the bot reads as the bot's.

## 50 since step 4 (the coordinator, 12-13): a frame of 50 to 100 ms is seen too.
const LONG_MSEC := 50.0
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
## This window's timestamps (usec): view_end, main_start, main_end,
## pre_draw, post_draw, frame (process_frame); view_start the window's
## start.
static var _stamps: Dictionary = {}
static var _view_start := 0
static var _hooked := false
## Step 3: what the view built this window (builder: count; count()), and
## the two windows before it ([older, newer]), so an upload paid in a later
## draw is seen beside the stall.
static var _built: Dictionary = {}
static var _built_before: Array = [{}, {}]
static var _render_was: Array = []


## One more of [param name] built (a mesh, a MultiMesh or a body) this window.
static func count(name: StringName) -> void:
	_built[name] = int(_built.get(name, 0)) + 1


## The render's figures now: [video, texture, buffer memory bytes, draw
## calls, objects drawn] (the last drawn frame's draw calls and objects).
static func render_info() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)]


## Step 3's words for a long frame: [param render_was] and [param render_now]
## (render_info), [param resources] the resources made (Performance's count),
## [param built] this window's builds and [param before] the two windows'.
static func described_render(render_was: Array, render_now: Array, resources: int, built: Dictionary, before: Array) -> String:
	var mb := func(i: int) -> float: return (int(render_now[i]) - int(render_was[i])) / 1048576.0
	return "; video memory %+.1f MB (texture %+.1f, buffer %+.1f), resources %+d, draw calls %d, objects drawn %d; built: %s, the two frames before: %s" % [
			mb.call(0), mb.call(1), mb.call(2), resources, int(render_now[3]), int(render_now[4]), _built_words(built),
			_built_words(before[0]) + " | " + _built_words(before[1])]


## Step 4: the frame's number (Engine.get_frames_drawn), so the gap between
## two long frames is counted in frames, not in log lines.
static func frame_words(frames: int) -> String:
	return "; frame %d" % frames


static func _built_words(built: Dictionary) -> String:
	if built.is_empty():
		return "none"
	var names: Array = built.keys()
	names.sort()
	var words: Array[String] = []
	for name: StringName in names:
		words.append("%s %d" % [name, int(built[name])])
	return ", ".join(words)


## The stamp [param name] taken now (the last wins).
static func stamp(name: StringName) -> void:
	_stamps[name] = Time.get_ticks_usec()


## The frame's signals hooked once (from Client3D's first close): connected
## first, so the cut's process_frame is taken before any await resumed on it.
static func _hook() -> void:
	if _hooked:
		return
	_hooked = true
	var tree := Engine.get_main_loop() as SceneTree
	# Static funcs' Callables, never lambdas (a lambda held past its script has crashed Godot at exit: Client3D.warm_ups).
	if tree != null:
		tree.process_frame.connect(Callable(FrameParts, "_on_process_frame"))
	RenderingServer.frame_pre_draw.connect(Callable(FrameParts, "_on_pre_draw"))
	RenderingServer.frame_post_draw.connect(Callable(FrameParts, "_on_post_draw"))


static func _on_process_frame() -> void:
	stamp(&"frame")


static func _on_pre_draw() -> void:
	stamp(&"pre_draw")


static func _on_post_draw() -> void:
	stamp(&"post_draw")


## The window's cut (ms) from its stamps, [param now] its end: a part is
## -1 when a stamp is missing or out of order.
static func cut(start: int, stamps: Dictionary, now: int) -> Dictionary:
	var order: Array[StringName] = [&"view_end", &"main_start", &"main_end", &"pre_draw", &"post_draw", &"frame"]
	var names: Array[String] = ["view", "children", "main", "after_main", "draw", "poll", "before_view"]
	var out := {}
	var at := start
	for i in names.size():
		var next: int = now if i == order.size() else int(stamps.get(order[i], -1))
		out[names[i]] = (next - at) / 1000.0 if at >= 0 and next >= at else -1.0
		at = next if next >= at else -1
	return out


## The time since the last mark added to the view's part [param name]; the
## mark moved to now.
static func at(name: StringName) -> void:
	var now := Time.get_ticks_usec()
	_parts[name] = int(_parts.get(name, 0)) + now - _mark
	_mark = now


## [param usec] added to [param name] outside the view's parts (Main's own).
static func add(name: StringName, usec: int) -> void:
	_notes[name] = int(_notes.get(name, 0)) + usec


## TASK 49 (4a): [param since]'s usec to now added to [param name]; returns now.
static func lap(name: StringName, since: int) -> int:
	var now := Time.get_ticks_usec()
	add(name, now - since)
	return now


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
	_hook()
	var now_usec := Time.get_ticks_usec()
	if not _measuring and viewport.is_valid():
		RenderingServer.viewport_set_measure_render_time(viewport, true)
		_measuring = true
	var counts: Array = [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			compiles, int(Performance.get_monitor(Performance.MEMORY_STATIC)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))]
	var render_now := render_info()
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
		line = describe(frame_msec, _parts, _messages, _notes, engine, made, cut(_view_start, _stamps, now_usec))
		line += described_render(_render_was if not _render_was.is_empty() else render_now, render_now, int(made[4]), _built, _built_before)
		line += frame_words(Engine.get_frames_drawn())
		print(line)
		lines += 1
	_parts = {}
	_messages = {}
	_notes = {}
	_stamps = {}
	_built_before = [_built_before[1], _built]
	_built = {}
	_render_was = render_now
	_before = counts
	_view_start = now_usec
	_mark = Time.get_ticks_usec()
	return line


## A long frame's line (pure: view_test reads it). [param parts] the view's
## parts (name: usec), [param messages] (kind: [count, usec, bytes]),
## [param notes] (main: usec; prints_drawn, prints_usec, marks,
## tracks_changed), [param engine] (process, physics, render_cpu,
## render_gpu, setup: ms), [param made] [nodes, objects, compiles, static
## memory bytes], [param cuts] the window cut (cut(); {} none), the named
## parts within it from [param notes] (WITHIN).
static func describe(frame_msec: float, parts: Dictionary, messages: Dictionary, notes: Dictionary, engine: Dictionary, made: Array, cuts := {}) -> String:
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
			int(made[2]), int(made[0]), int(made[1]), int(made[3]) / 1048576.0] + _described_cut(cuts, notes)


## The parts named inside the cut (notes' usec), in this order.
const WITHIN: Array[StringName] = [&"bot", &"world_process", &"net_process", &"net_tick", &"input", &"settings_save", &"status_query",
		&"mk_bodies", &"mk_vary", &"mk_instance", &"mk_materials", &"mk_look", &"mk_rig", &"mk_sockets", &"mk_puppet_rest", &"mk_add", &"mk_gear"]


static func _described_cut(cuts: Dictionary, notes: Dictionary) -> String:
	if cuts.is_empty():
		return ""
	var pieces: Array[String] = []
	for name: String in cuts:
		pieces.append("%s %s" % [name, "%.1f" % float(cuts[name]) if float(cuts[name]) >= 0.0 else "-"])
	var within: Array[String] = []
	for name: StringName in WITHIN:
		if notes.has(name):
			within.append("%s %.1f" % [name, int(notes[name]) / 1000.0])
	return "; cut: %s ms; within: %s" % [", ".join(pieces), ", ".join(within) if not within.is_empty() else "none"]
