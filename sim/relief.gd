class_name Relief
## The ground's height as a field (decision 525): one elevation per cell,
## in metres, row by row over the level's cells. Outdoors a level may give
## it in relief.png (beside layout.png, one pixel a cell: centimetres as
## R * 256 + G, since Godot's PNG loader keeps 8 bits a channel); with
## none it is derived from the whole levels (height.png), a level
## LEVEL_M, so a level with no relief.png walks, falls and sees as before.
##
## The rules here are static, over a field and its size, so the sim
## (World, WorldRoutes), the views and the tools share one of each:
## cliff_between (a step too steep to walk), step (World.height_step's
## answer), corner_heights (the ground's corners, per side of a cliff),
## flat (a building's pad).

## What one whole level (height.png's) is, in metres.
const LEVEL_M := 0.5
## The most an orthogonal step may rise or fall and still be walked; more
## is a cliff. Under LEVEL_M, so a whole level's step stays a cliff.
const WALK_RISE := 0.45
## The most a stair or slope climbs in its own direction.
const STAIR_RISE := 0.5
## A building's cells lie within this of each other (its pad).
const PAD_FLAT := 0.05
## A pond's shore stands at least this over its surface.
const SHORE_LIP := 0.1
## Sight in metres: from an eye this high over the viewer's ground to this
## high over the seen one's.
const EYE_M := 1.5
const AIM_M := 1.0
## A climb at WALK_RISE takes 1 + UPHILL_PACE as long as on the flat.
const UPHILL_PACE := 0.5
## The highest a relief.png holds (65535 cm).
const MAX_M := 655.35
## What two heights read from centimetres may differ by and still be one.
const EPSILON := 0.001


## [param field]'s elevation at [param cell] ([param size] its cells), 0
## off the map.
static func at(field: PackedFloat32Array, size: Vector2i, cell: Vector2i) -> float:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y or field.is_empty():
		return 0.0
	return field[cell.y * size.x + cell.x]


## Whether a step between ground at [param a] and at [param b] metres is
## too steep to walk (a cliff): more than WALK_RISE between orthogonal
## neighbours, WALK_RISE * sqrt 2 on a [param diagonal].
static func cliff_between(a: float, b: float, diagonal := false) -> bool:
	return absf(b - a) > (WALK_RISE * sqrt(2.0) if diagonal else WALK_RISE) + EPSILON


## A step from [param from] in [param direction] over [param field], as
## World.height_step says it: 0 walkable (gentle, or a stair in
## [param stairs] climbing that way up to STAIR_RISE), n > 0 a drop of
## about n levels off a ledge, n < 0 a ledge about n levels up. A diagonal
## is walked only when it and both of its orthogonal routes are.
static func step(field: PackedFloat32Array, size: Vector2i, stairs: Dictionary, from: Vector2i, direction: Vector2i) -> int:
	var here := at(field, size, from)
	var there := at(field, size, from + direction)
	var rise := there - here
	if direction.x != 0 and direction.y != 0:
		var by_x := at(field, size, from + Vector2i(direction.x, 0))
		var by_y := at(field, size, from + Vector2i(0, direction.y))
		if not cliff_between(here, there, true) and not cliff_between(here, by_x) and not cliff_between(by_x, there) \
				and not cliff_between(here, by_y) and not cliff_between(by_y, there):
			return 0
		return -levels(rise) if absf(rise) >= LEVEL_M * 0.5 else -1
	if not cliff_between(here, there):
		return 0
	if rise > 0.0 and rise <= STAIR_RISE + EPSILON and stairs.get(from, Vector2i.ZERO) == direction:
		return 0
	if rise < 0.0 and -rise <= STAIR_RISE + EPSILON and stairs.get(from + direction, Vector2i.ZERO) == -direction:
		return 0
	return -levels(rise)


## [param rise] metres in whole levels, at least one either way (a fall's
## hurt counts these, FALL_IMPACT_PER_LEVEL each).
static func levels(rise: float) -> int:
	var count := maxi(1, roundi(absf(rise) / LEVEL_M))
	return count if rise > 0.0 else -count


## How many times as long a step rising [param rise] metres takes (1 down
## or on the flat; a [param diagonal]'s rise spread over its length).
static func pace(rise: float, diagonal := false) -> float:
	var slope := rise / sqrt(2.0) if diagonal else rise
	if slope <= EPSILON or slope > WALK_RISE + EPSILON:
		return 1.0
	return 1.0 + UPHILL_PACE * slope / WALK_RISE


## Toward each corner of a cell, in GROUND_CORNERS order (corner_heights).
const CORNERS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
## The most a straight step may rise and be no cliff (cliff_between's).
const STEP_MOST := WALK_RISE + EPSILON


## The four corners of [param cell]'s ground, in GROUND_CORNERS order
## ((0, 0), (1, 0), (0, 1), (1, 1) from its top-left): each the mean of
## the cells meeting at that corner that are joined to this one round the
## ring of four (this, its x neighbour, the one across, its y neighbour)
## by steps that are no cliff (cliff_between), either way round. Each side
## of a cliff keeps corners of its own, a ledge's face tapers to nothing
## where the ring is cut once, and two cells joined walkably always agree
## on the corner they share (they are in the same part of its ring).
static func corner_heights(field: PackedFloat32Array, size: Vector2i, cell: Vector2i) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(4)
	# Called for every cell of a map's ground (a second of the wilds'
	# rebuild): the 3 x 3 round the cell read once (at, on_map; row by row
	# from the top-left), the steps tested inline (cliff_between's, straight),
	# the same sums in the same order.
	var heights := PackedFloat32Array()
	heights.resize(9)
	var on := PackedByteArray()
	on.resize(9)
	for dy in 3:
		for dx in 3:
			var x := cell.x + dx - 1
			var y := cell.y + dy - 1
			if x >= 0 and y >= 0 and x < size.x and y < size.y:
				on[dy * 3 + dx] = 1
				if not field.is_empty():
					heights[dy * 3 + dx] = field[y * size.x + x]
	var h0 := heights[4]
	var on0 := on[4] == 1
	var i := 0
	for corner: Vector2i in CORNERS:
		# The ring: the cell, across, the diagonal, along; link k joins ring
		# k and k + 1 (round to the start).
		var across := 4 + corner.x
		var diagonal := 4 + corner.y * 3 + corner.x
		var along := 4 + corner.y * 3
		var h1 := heights[across]
		var h2 := heights[diagonal]
		var h3 := heights[along]
		var on1 := on[across] == 1
		var on2 := on[diagonal] == 1
		var on3 := on[along] == 1
		var open0 := on0 and on1 and not absf(h1 - h0) > STEP_MOST
		var open1 := on1 and on2 and not absf(h2 - h1) > STEP_MOST
		var open2 := on2 and on3 and not absf(h3 - h2) > STEP_MOST
		var open3 := on3 and on0 and not absf(h0 - h3) > STEP_MOST
		# Joined to the cell going round either way while the links hold.
		var joined1 := open0 or (open3 and open2 and open1)
		var joined2 := (open0 and open1) or (open3 and open2)
		var joined3 := (open0 and open1 and open2) or open3
		var sum := h0
		var count := 1
		if joined1:
			sum += h1
			count += 1
		if joined2:
			sum += h2
			count += 1
		if joined3:
			sum += h3
			count += 1
		out[i] = sum / count
		i += 1
	return out


static func on_map(size: Vector2i, cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## Whether [param cells] of [param field] lie within [param tolerance]
## metres of each other (a building's pad).
static func flat(field: PackedFloat32Array, size: Vector2i, cells: Array, tolerance := PAD_FLAT) -> bool:
	if cells.is_empty():
		return true
	var low := INF
	var high := -INF
	for cell: Vector2i in cells:
		var height := at(field, size, cell)
		low = minf(low, height)
		high = maxf(high, height)
	return high - low <= tolerance + EPSILON


## The field of whole levels [param heights] (cell -> level, 0 left out)
## over [param size] cells: LEVEL_M a level.
static func derived(heights: Dictionary, size: Vector2i) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(size.x * size.y)
	for cell: Vector2i in heights:
		if on_map(size, cell):
			field[cell.y * size.x + cell.x] = int(heights[cell]) * LEVEL_M
	return field


## The whole levels of [param field] (cell -> its elevation in levels,
## rounded; 0 left out), for what still reads whole levels (World.height_at).
static func whole_levels(field: PackedFloat32Array, size: Vector2i) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for y in size.y:
		for x in size.x:
			var level := roundi(field[y * size.x + x] / LEVEL_M)
			if level != 0:
				out[Vector2i(x, y)] = level
	return out


## relief.png read: its field, or an empty one if [param image] is not
## [param size] (said in [param warnings]).
static func read(image: Image, size: Vector2i, warnings: Array[String]) -> PackedFloat32Array:
	if image.get_size() != size:
		warnings.append("relief.png is %s, the level %s cells: relief ignored" % [image.get_size(), size])
		return PackedFloat32Array()
	var rgb := image
	if image.get_format() != Image.FORMAT_RGB8:
		rgb = image.duplicate()
		rgb.convert(Image.FORMAT_RGB8)
	var bytes := rgb.get_data()
	var field := PackedFloat32Array()
	field.resize(size.x * size.y)
	for i in field.size():
		field[i] = (bytes[i * 3] * 256 + bytes[i * 3 + 1]) * 0.01
	return field


## [param field] as relief.png's image (RGB8, centimetres in R and G).
static func image(field: PackedFloat32Array, size: Vector2i) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 3)
	for i in size.x * size.y:
		var cm := clampi(roundi(field[i] * 100.0), 0, 65535)
		bytes[i * 3] = cm >> 8
		bytes[i * 3 + 1] = cm & 255
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, bytes)


# --- Laying relief (the editor's fill, the level tools) --------------------------

## The steepest step Relief.lay and the brush leave between walkable
## neighbours: under WALK_RISE, so rounding to centimetres keeps it walked.
const LAY_SLOPE := 0.4
## How far under its banks Relief.lay sinks a stream's surface.
const STREAM_DEPTH := 0.4
## A river's curve this wide where a fall lands: its pool (570).
const POOL_WIDTH := 3.4
const FOUR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## An escarpment's face lower than this after the cap is made a ramp.
const FACE_LEAST := 1.0
const SIDES := {"north": Vector2i(0, -1), "east": Vector2i(1, 0), "south": Vector2i(0, 1), "west": Vector2i(-1, 0)}
## How far (cells) an escarpment's face and a plateau's faced sides wander
## either way of their line (585), and the wander's length.
const WANDER := 0.0
const WANDER_WAVE := 18.0
## Over how many cells a plateau's faced side's wander eases in from a
## corner it shares with a side that falls away walkably.
const WANDER_EASE := 8.0


## A wander either way along a line (585): smooth noise, how far either
## way, a stream of its own for each of a plateau's sides.
class Wander:
	var _noise := FastNoiseLite.new()
	var _amount := 0.0

	func _init(amount: float, wave: float, wander_seed: int) -> void:
		_amount = amount
		_noise.seed = wander_seed
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0 / maxf(2.0, wave)

	## How far in (0 to twice the amount) at [param along] on [param side]'s
	## stream (a plateau's side, 0 to 3).
	func by(along: float, side: int) -> float:
		return _amount * (1.0 + _noise.get_noise_2d(along, side * 1000.0))

	## How far either way at [param along].
	func across(along: float) -> float:
		return _amount * _noise.get_noise_1d(along)


## [param line] (cells) as a smooth curve through it (Curves.sample),
## wandering [param amount] cells either way of it over [param wave],
## a point a cell (585: an escarpment's face). A line of one point is left.
static func _wandering(line: Array, amount: float, wave: float, wander_seed: int) -> Array:
	if line.size() < 2:
		return line
	var points := PackedVector2Array()
	for point: Variant in line:
		points.append(Vector2(point))
	var curve := Curves.sample(points, PackedFloat32Array())
	var sampled: PackedVector2Array = curve["points"]
	var tangents: PackedVector2Array = curve["tangents"]
	var wander := Wander.new(amount, wave, wander_seed)
	var out: Array = []
	var every := maxi(1, roundi(1.0 / Curves.SPACING))
	for k in sampled.size():
		if k % every != 0 and k != sampled.size() - 1:
			continue
		var normal := Vector2(-tangents[k].y, tangents[k].x)
		# Easing the wander in from the ends, so they stay where they were.
		var ends := smoothstep(0.0, 6.0, minf(k, sampled.size() - 1 - k) * Curves.SPACING)
		out.append(sampled[k] + normal * wander.across(k * Curves.SPACING) * ends)
	return out
## Relief.lay's "kinds": the ground it paints, and by what (metres a step,
## a crest's height over the cells round it).
const GROUND_KINDS: Array[String] = ["grass", "dirt", "stone"]
const ROCK_STEP := 0.34
const DIRT_STEP := 0.24
const CREST := 0.3
const CREST_REACH := 3
const KIND_WANDER := 0.04


## Relief.lay's "rolls" (1000): how far in from a roll's rect's edges it is
## at its full amplitude, if its ease is not given.
const ROLL_EASE := 8.0


## Relief.lay's "rolls" made ready: each {rect, amplitude, ease, noise}.
static func _rolls(options: Dictionary, lay_seed: int, octaves: int, scale: float) -> Array:
	var out: Array = []
	var given: Array = options.get("rolls", [])
	for k in given.size():
		var entry: Dictionary = given[k]
		var noise := FastNoiseLite.new()
		noise.seed = lay_seed + 1 + k
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = clampi(int(entry.get("octaves", octaves)), 1, 6)
		noise.frequency = 1.0 / maxf(4.0, float(entry.get("scale", scale)))
		out.append({"rect": _roll_rect(entry["rect"]), "amplitude": float(entry.get("amplitude", 0.0)),
			"ease": maxf(0.0, float(entry.get("ease", ROLL_EASE))), "noise": noise})
	return out


## A roll's rect as given: a Rect2i, or [x, y, w, h] as a plan's or a level's
## JSON row writes it.
static func _roll_rect(given: Variant) -> Rect2i:
	if given is Rect2i:
		return given
	if given is Array and (given as Array).size() == 4:
		var a: Array = given
		return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
	push_warning("Relief.lay rolls: a rect is a Rect2i or [x, y, w, h], not %s" % str(given))
	return Rect2i()


## The rolls' height at [param at]: each its noise times its amplitude, eased
## from nothing at its rect's edge to full ease cells in.
static func _rolled(rolls: Array, at: Vector2i) -> float:
	var height := 0.0
	for roll: Dictionary in rolls:
		var rect: Rect2i = roll["rect"]
		if not rect.has_point(at):
			continue
		var inside := float(mini(mini(at.x - rect.position.x, rect.end.x - 1 - at.x), mini(at.y - rect.position.y, rect.end.y - 1 - at.y)))
		var weight := 1.0 if float(roll["ease"]) <= 0.0 else smoothstep(0.0, float(roll["ease"]), inside)
		height += weight * float(roll["amplitude"]) * (roll["noise"] as FastNoiseLite).get_noise_2d(at.x, at.y)
	return height


## Hills, valleys and ridges laid over [param rect] of [param map] (a
## LevelMap), for the editor's "relief" area fill and the level tools.
## [param options]:
## - base (metres; the area's mean if not given): the ground's middle;
## - amplitude (4): how far the roll goes either way of it;
## - scale (36): the roll's width in cells;
## - octaves (3): the roll's detail (fewer, smoother);
## - rolls: [{rect: Rect2i or [x, y, w, h], amplitude, scale (the lay's), octaves (the lay's), ease
##   (ROLL_EASE)}] (1000): a roll of its own over rect added to the lay's, its
##   own noise (the lay's seed + 1 + its index), full ease cells in from rect's
##   edges and eased to nothing at them, so the land rolls more in one part of a
##   level than the rest and meets the rest without a seam; the slope limit
##   keeps it walked like the rest;
## - ridges: [[Vector2i, ...], ...], polylines a ridge runs along, ridge_height
##   (amplitude * 1.5) over the roll at its crest, ridge_width (10 cells) out;
##   an entry may be {line, height, width} of its own (a knoll: one point);
## - valleys: [[Vector2i, ...], ...], polylines a valley runs along, its
##   floor valley_depth (amplitude) under base and valley_floor (0) cells
##   out either side, falling valley_fall (0) metres from the line's first
##   point to its last, the ground eased down to it valley_width (12) out
##   (a stream finds it, all along);
## - tilt (Vector2, metres a cell): the whole area leaning, so water runs
##   one way;
## - plateaus: [{rect: Rect2i, height, faces, spur}], raised that many
##   metres over the ground round them, their faces ("north", "east",
##   "south", "west"; all if not given) cliffs left steep, their other sides
##   falling away walkably, no steeper than spur (LAY_SLOPE) metres a cell;
## - escarpments: [{line: [Vector2i, ...], face, height (3), back (24),
##   taper (8), ways: [fractions along the line], way_width (4)}] (525
##   amended (2)): on the side away from face ("north", "east", "south",
##   "west" or a Vector2i: the way the face looks) the ground rises over
##   back cells to the line, height metres over the roll there, eased to
##   nothing over taper cells at the line's ends; on the face side it stays
##   as laid, so the line is a face of about height metres. The edges
##   across the line are kept out of the slope's cap (a cliff by the rule:
##   steeper than WALK_RISE) but within way_width / 2 cells of each way and
##   where the taper brings the drop under the walk, or the face comes out
##   under FACE_LEAST, which the cap makes ramps fanning out below the
##   face: the ways up;
## - keep_flat: [Rect2i], pads levelled with a one-cell apron (pad);
## - streams (1): how many streams run down the valleys to the area's edge,
##   each width (1 or 2) cells wide; min_flow (area / 60): the fewest cells
##   that drain into a stream's source;
## - rivers: [{line: [Vector2i, ...], wavelength (18), amplitude (6), width
##   (2, or [least, most]), seed (0: added to the lay's, for other loops),
##   loop_vary (0.4), swing_vary (0.12), swing_reach (1.0), ease (0) (756:
##   how far its loops' length and swing wander, the swing's wander's
##   length in wavelengths: more of both gives straight reaches and tight
##   loops; and its swing eased in over that many wavelengths at either
##   end, 0 half a loop)}] (decision 559): a stream laid as a curve, not
##   found: control points along a meander about line (a curve through its
##   points, source first), swinging amplitude cells either way of it once
##   every wavelength cells, both wandering by the seed so no two loops are
##   alike, each point's width wandering between least and most (1 to
##   3.5); its cells the curve's (Curves.cells, as Level lays them on
##   load), its surface STREAM_DEPTH under the ground there and never
##   rising. Laid on the ground as capped; keep it to a valley's floor
##   (valley_floor at least amplitude + most) so its banks are low; its
##   curve in "waters", its middle in "streams" after the found ones;
##   where its curve crosses a face (a plateau's, an escarpment's) it falls
##   the face's height into a 3 x 3 pool (570; in "falls": {cell, drop});
## - a plateau's or an escarpment's wander (585; WANDER, none if not given)
##   cells either way of its line over wave (WANDER_WAVE) cells, wander_seed
##   (0) added to the lay's for another; a plateau's faced sides only, eased
##   in over WANDER_EASE from a corner they share with a walkable side and
##   from a plateau's "still" cells (a fall's lip: its face where its line
##   says);
## - keep_clear (cell -> anything): cells left as they are;
## - kinds (false): the ground's kinds set by slope and height too (_kinds).
## Everything else is slope-limited to LAY_SLOPE a step, so walked. Only
## the map's walkable cells are changed (what stands on them goes up and
## down with them; void, water and keep_clear left). The same seed
## lays the same ground. Returns {relief: cell -> metres, cells: cell ->
## "water" (the streams; with kinds, the ground's meanings too), streams: [[Vector2i, ...]] (each from its source to
## its mouth; the found ones for level.json "streams", a river's derived
## on load from its curve), waters: [{points, widths}] (the rivers' curves,
## for level.json "waters": Curves.to_json), faces: the edge keys
## (Terrain.edge_key) kept out of the cap, the plateaus' and escarpments',
## for a later _limit of the same ground to keep them}.
static func lay(map: LevelMap, rect: Rect2i, lay_seed: int, options := {}) -> Dictionary:
	var area := rect.intersection(Rect2i(Vector2i.ZERO, map.size))
	var out := {"relief": {}, "cells": {}, "streams": [], "waters": [], "falls": [], "faces": {}}
	if area.size.x < 3 or area.size.y < 3:
		return out
	var field := map.relief_field()
	var size := map.size
	var keep_clear: Dictionary = options.get("keep_clear", {})
	var ground: Dictionary[Vector2i, bool] = {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var at := Vector2i(x, y)
			if map.walkable(at) and map.cell(at) != "water" and not keep_clear.has(at):
				ground[at] = true
	if ground.is_empty():
		return out
	var base := float(options.get("base", _mean(field, size, ground.keys())))
	var amplitude := float(options.get("amplitude", 4.0))
	var roll := FastNoiseLite.new()
	roll.seed = lay_seed
	roll.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	roll.fractal_type = FastNoiseLite.FRACTAL_FBM
	roll.fractal_octaves = clampi(int(options.get("octaves", 3)), 1, 6)
	roll.frequency = 1.0 / maxf(4.0, float(options.get("scale", 36.0)))
	var ridges: Array = options.get("ridges", [])
	var ridge_height := float(options.get("ridge_height", amplitude * 1.5))
	var ridge_width := maxf(2.0, float(options.get("ridge_width", 10.0)))
	var valleys: Array = options.get("valleys", [])
	var valley_depth := float(options.get("valley_depth", amplitude))
	var valley_width := maxf(2.0, float(options.get("valley_width", 12.0)))
	var valley_floor := clampf(float(options.get("valley_floor", 0.0)), 0.0, valley_width - 1.0)
	var valley_fall := float(options.get("valley_fall", 0.0))
	var tilt: Vector2 = options.get("tilt", Vector2.ZERO)
	var middle := Vector2(area.get_center())
	var rolls := _rolls(options, lay_seed, roll.fractal_octaves, 1.0 / roll.frequency)
	var heights := {}
	for at: Vector2i in ground:
		var height := base + amplitude * roll.get_noise_2d(at.x, at.y) + tilt.dot(Vector2(at) - middle) + _rolled(rolls, at)
		var crest := 0.0
		for ridge: Variant in ridges:
			var line: Array = ridge["line"] if ridge is Dictionary else ridge
			var high := float(ridge.get("height", ridge_height)) if ridge is Dictionary else ridge_height
			var wide := float(ridge.get("width", ridge_width)) if ridge is Dictionary else ridge_width
			var near := _distance_to_line(at, line)
			if near < wide:
				crest = maxf(crest, high * (1.0 - smoothstep(0.0, wide, near)))
		height += crest
		# A valley: its floor (valley_floor cells out from its line) falling
		# valley_fall metres from its first point to its last under the
		# ground's middle, the ground eased down to it across valley_width.
		for line: Array in valleys:
			var where := _along_line(at, line)
			if where.x < valley_width:
				var floor_at := base - valley_depth + valley_fall * (0.5 - where.y)
				height = lerpf(height, floor_at, 1.0 - smoothstep(valley_floor, valley_width, where.x))
		heights[at] = height
	# Plateaus: raised over what is round them, fixed, their sides left steep.
	var fixed: Dictionary[Vector2i, bool] = {}
	var cliff_side: Dictionary[Vector2i, bool] = {}
	var faces: Dictionary[Vector3i, bool] = {}
	var plateaus: Array = options.get("plateaus", [])
	for index in plateaus.size():
		var plateau: Dictionary = plateaus[index]
		var top: Rect2i = plateau["rect"]
		var sides: Array = plateau.get("faces", SIDES.keys())
		# Its faced sides wander in and out of the rect (585: no face on a
		# cell's line); a side falling away walkably stays where it is.
		var wander := Wander.new(float(plateau.get("wander", WANDER)), float(plateau.get("wave", WANDER_WAVE)), lay_seed + 40 + index + int(plateau.get("wander_seed", 0)))
		# Eased to nothing toward a corner where the faced side meets one that
		# falls away walkably, so the spur meets the face as it did.
		var eased := func(along: int, start: int, end: int, at_start: String, at_end: String) -> float:
			return (smoothstep(0.0, WANDER_EASE, float(along - start)) if at_start not in sides else 1.0) 				* (smoothstep(0.0, WANDER_EASE, float(end - 1 - along)) if at_end not in sides else 1.0)
		# And to nothing near each of its "still" cells (where a stream falls
		# off it, so the fall lands where its line says).
		var still: Array = plateau.get("still", [])
		var calm := func(at: Vector2i) -> float:
			var nearest := INF
			for cell: Variant in still:
				nearest = minf(nearest, Vector2(at).distance_to(Vector2(cell)))
			return smoothstep(0.0, WANDER_EASE, nearest - 2.0) if nearest < INF else 1.0
		var on_top := func(at: Vector2i) -> bool:
			var quiet: float = calm.call(at)
			var y_ease: float = eased.call(at.y, top.position.y, top.end.y, "north", "south") * quiet
			var x_ease: float = eased.call(at.x, top.position.x, top.end.x, "west", "east") * quiet
			# A cell's middle inside the side's line, the rect's edge moved in.
			return top.has_point(at) and ("west" not in sides or at.x > top.position.x - 0.5 + wander.by(at.y, 0) * y_ease) 				and ("east" not in sides or at.x < top.end.x - 0.5 - wander.by(at.y, 1) * y_ease) 				and ("north" not in sides or at.y > top.position.y - 0.5 + wander.by(at.x, 2) * x_ease) 				and ("south" not in sides or at.y < top.end.y - 0.5 - wander.by(at.x, 3) * x_ease)
		var cells: Array = ground.keys().filter(on_top)
		if cells.is_empty():
			continue
		var level := _mean_of(heights, cells) + float(plateau.get("height", 3.0))
		# Its other sides fall away no steeper than "spur" metres a cell.
		var spur := float(plateau.get("spur", LAY_SLOPE))
		for at: Vector2i in ground:
			if top.has_point(at):
				continue
			var nearest := Vector2i(clampi(at.x, top.position.x, top.end.x - 1), clampi(at.y, top.position.y, top.end.y - 1))
			var off := at - nearest
			var faced := (off.x < 0 and "west" in sides) or (off.x > 0 and "east" in sides) 					or (off.y < 0 and "north" in sides) or (off.y > 0 and "south" in sides)
			if not faced:
				heights[at] = maxf(float(heights[at]), level - spur * Vector2(off).length())
		for at: Vector2i in cells:
			heights[at] = level
			fixed[at] = true
		# The ground a faced side wanders in over is the face's foot, held as
		# laid: the spur's slope would climb it along the face otherwise.
		for at: Vector2i in ground:
			if top.has_point(at) and not on_top.call(at):
				fixed[at] = true
		# A face wherever the top ends at a faced side: off the rect there, or
		# within it where that side wanders in (its steps both ways).
		for at: Vector2i in cells:
			for side: String in SIDES:
				var out_of: Vector2i = at + SIDES[side]
				if not on_top.call(out_of) and (top.has_point(out_of) or side in sides):
					faces[Terrain.edge_key(at, SIDES[side])] = true
	# Escarpments: a long slope rising to the line on its back side, a face
	# down off it on the other; the face's edges kept out of the cap but at
	# its ways and tapered ends, which the cap makes ramps.
	var scarp_faces := {}  # edge key -> [the cell above, the cell below]
	var scarps: Array = options.get("escarpments", [])
	for index in scarps.size():
		var scarp: Dictionary = scarps[index]
		# Its face along a smooth curve through the line, wandering either
		# way (585: no face on a cell's line).
		var line: Array = _wandering(scarp["line"], float(scarp.get("wander", WANDER)), float(scarp.get("wave", WANDER_WAVE)), lay_seed + 20 + index + int(scarp.get("wander_seed", 0)))
		var reach := Rect2(Vector2(line[0]), Vector2.ZERO)
		for point: Vector2 in line:
			reach = reach.expand(point)
		reach = reach.grow(float(scarp.get("back", 24.0)) + 2.0)
		var face: Variant = scarp.get("face", "east")
		var facing := Vector2(SIDES[face]) if face is String else Vector2(face)
		var high := float(scarp.get("height", 3.0))
		var back := maxf(2.0, float(scarp.get("back", 24.0)))
		var taper := maxf(1.0, float(scarp.get("taper", 8.0)))
		var way_width := float(scarp.get("way_width", 4.0))
		var length := 0.0
		for i in range(1, line.size()):
			length += Vector2(line[i]).distance_to(Vector2(line[i - 1]))
		# Cell -> [distance, along (cells), on the face side].
		var placed := {}
		for at: Vector2i in ground:
			if not reach.has_point(Vector2(at)):
				continue
			var where := _along_line(at, line)
			if where.x > back + 1.0:
				continue
			var nearest := _nearest_on_line(at, line)
			# A cell on the line is the back's (past a hair: the sampled curve's float).
			placed[at] = [where.x, where.y * length, (Vector2(at) - nearest).dot(facing) > 0.01]
		for at: Vector2i in placed:
			var entry: Array = placed[at]
			if entry[2]:
				continue
			var ends := smoothstep(0.0, taper, minf(entry[1], length - entry[1]))
			heights[at] = float(heights[at]) + high * ends * maxf(0.0, 1.0 - entry[0] / back)
			if entry[0] > 1.5 or high * ends <= WALK_RISE:
				continue
			var in_way := false
			for way: Variant in scarp.get("ways", []):
				in_way = in_way or absf(entry[1] - float(way) * length) < way_width / 2.0
			if in_way:
				continue
			for direction in FOUR:
				var next: Vector2i = at + direction
				if placed.has(next) and placed[next][2]:
					faces[Terrain.edge_key(at, direction)] = true
					scarp_faces[Terrain.edge_key(at, direction)] = [at, next]
	for pad_rect: Rect2i in options.get("keep_flat", []):
		var cells: Array = ground.keys().filter(func(at: Vector2i) -> bool: return pad_rect.grow(1).has_point(at))
		if cells.is_empty():
			continue
		var level := _mean_of(heights, cells)
		for at: Vector2i in cells:
			heights[at] = level
			fixed[at] = true
	# A valley's floor is held as laid (the flanks give way to it, so it
	# keeps its fall), and a stream keeps to it where it can.
	var floors: Dictionary[Vector2i, bool] = {}
	if valley_floor > 0.0:
		for at: Vector2i in heights:
			for line: Array in valleys:
				if _along_line(at, line).x <= valley_floor + 1.0:
					floors[at] = true
					fixed[at] = true
	# The slope's cap: "slope" a step, but LAY_SLOPE in bands ("steep_bands",
	# the share of the ground in them) where rock shows.
	var cap := clampf(float(options.get("slope", LAY_SLOPE)), 0.05, LAY_SLOPE)
	var steeper := {}
	var bands := clampf(float(options.get("steep_bands", 0.0)), 0.0, 1.0)
	if bands > 0.0 and cap < LAY_SLOPE:
		var band := FastNoiseLite.new()
		band.seed = lay_seed + 2
		band.frequency = 0.08
		band.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		for at: Vector2i in heights:
			# The noise's top share: about -1..1, so above 1 - 2 * share.
			if band.get_noise_2d(at.x, at.y) > 1.0 - 2.0 * bands:
				steeper[at] = LAY_SLOPE
	_limit(heights, fixed, cliff_side, cap, faces, steeper)
	_cap_low_faces(heights, fixed, cliff_side, cap, faces, steeper, scarp_faces)
	# Streams down the valleys: water follows the lowest way out of the area.
	var flow := _flow(heights, area)
	var taken: Dictionary[Vector2i, bool] = {}
	var min_flow := int(options.get("min_flow", maxi(8, ground.size() / 60)))
	for i in int(options.get("streams", 1)):
		var path := _stream_path(flow, heights, area, min_flow, taken, floors)
		if path.size() < 4:
			break
		var wide := clampi(int(options.get("width", 1)), 1, 2)
		_carve(heights, path, wide, out["cells"], taken)
		out["streams"].append(path)
	var rivers: Array = options.get("rivers", [])
	for i in rivers.size():
		var river := _river(heights, rivers[i], lay_seed + 10 + i + int(rivers[i].get("seed", 0)), out["cells"], taken)
		if not river.is_empty():
			out["waters"].append({"points": river["points"], "widths": river["widths"]})
			if river["path"].size() >= 2:
				out["streams"].append(river["path"])
			out["falls"].append_array(river["falls"])
	if not out["streams"].is_empty():
		# The ground round the water walked again; the water and its banks kept.
		for at: Vector2i in out["cells"]:
			fixed[at] = true
			cliff_side[at] = true
			for direction in FOUR:
				if heights.has(at + direction):
					fixed[at + direction] = true
		_limit(heights, fixed, cliff_side, cap, faces, steeper)
	_join_strays(heights, out["cells"])
	soften_low_steps(heights, out["cells"])
	out["faces"] = faces
	# relief.png holds nothing under 0 m: the whole of it lifted if it dips.
	var lowest := 0.0
	for at: Vector2i in heights:
		lowest = minf(lowest, heights[at])
	for at: Vector2i in heights:
		out["relief"][at] = snappedf(heights[at] - lowest, 0.01)
	if options.get("kinds", false):
		_kinds(map, heights, out["cells"], lay_seed, float(options.get("rock_step", ROCK_STEP)), float(options.get("dirt_step", DIRT_STEP)))
	return out


## The rule (585; the coordinator: "what reads as a slope must be
## climbable"): a step between two cells of land the walk can't take but
## lower than FACE_LEAST, a face's edge or not, is brought within the walk,
## since the views' shared corners draw it as a slope. Its high side is
## lowered to the walk over its low side; where either side is a bank
## (beside [param water]: a bank may stand higher than its water, never
## lower) the low side is raised instead; again till none is left (a few
## passes). Relief.lay ends with it, and a level tool that moves the ground
## after laying runs it again.
static func soften_low_steps(heights: Dictionary, water: Dictionary) -> void:
	var bank := func(at: Vector2i) -> bool:
		for direction in FOUR:
			if water.has(at + direction):
				return true
		return false
	var reach := WALK_RISE - 0.02
	for i in 12:
		var changed := false
		for at: Vector2i in heights:
			if water.has(at):
				continue
			for direction: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var next: Vector2i = at + direction
				if not heights.has(next) or water.has(next):
					continue
				var a := float(heights[at])
				var b := float(heights[next])
				if not cliff_between(a, b) or absf(a - b) >= FACE_LEAST:
					continue
				var high := at if a > b else next
				var low := next if a > b else at
				if bank.call(high) or bank.call(low):
					heights[low] = float(heights[high]) - reach
				else:
					heights[high] = float(heights[low]) + reach
				changed = true
		if not changed:
			return


## A cell of land with no land beside it it can walk to (a face's step
## jutting out alone: 585's faces wander) takes the height of the land
## beside it nearest its own, so it is walked to from there; one beside
## water is left (a bank, its height the water's). [param water]: the
## water's cells (cell -> anything).
static func _join_strays(heights: Dictionary, water: Dictionary) -> void:
	for at: Vector2i in heights:
		if water.has(at):
			continue
		var nearest := INF
		var joined := false
		for direction in FOUR:
			var next: Vector2i = at + direction
			if water.has(next):
				# Beside water it is a bank: its height is the water's to keep.
				joined = true
				break
			if not heights.has(next):
				continue
			var gap := absf(float(heights[next]) - float(heights[at]))
			joined = joined or not cliff_between(float(heights[at]), float(heights[next]))
			if gap < absf(nearest - float(heights[at])):
				nearest = float(heights[next])
		if not joined and nearest < INF:
			heights[at] = nearest


## An escarpment's faces ([param scarp_faces]: edge key -> [the cell
## above, the cell below]) that came out lower than FACE_LEAST (the roll
## against it, near a tapered end) taken out of
## [param faces] and the ground capped again, once (again and again, the
## ramps each makes lower the faces beside it, and the face is eaten):
## walked instead of a ledge a few centimetres over the walk.
static func _cap_low_faces(heights: Dictionary, fixed: Dictionary, cliff_side: Dictionary, cap: float, faces: Dictionary, steeper: Dictionary, scarp_faces: Dictionary) -> void:
	var low_faces := scarp_faces.keys().filter(func(key: Vector3i) -> bool:
		return faces.has(key) and float(heights[scarp_faces[key][0]]) - float(heights[scarp_faces[key][1]]) < FACE_LEAST)
	for key: Vector3i in low_faces:
		faces.erase(key)
	if not low_faces.is_empty():
		_limit(heights, fixed, cliff_side, cap, faces, steeper)


## The ground's kinds by its slope and height (Relief.lay's "kinds",
## decision 525 amended), into [param cells] for the cells of
## [param heights] that are ground (stone, grass or dirt) and not water: by
## the biggest step to an orthogonal neighbour, stone from ROCK_STEP up,
## bare dirt from DIRT_STEP up or on a crest (CREST over the mean of the
## cells within CREST_REACH), grass in the hollows and on gentle ground; a
## cell beside the water its dirt bank. The thresholds wander a little
## (KIND_WANDER, by the seed) so the bands are no contour lines.
static func _kinds(map: LevelMap, heights: Dictionary, cells: Dictionary, lay_seed: int, rock_step := ROCK_STEP, dirt_step := DIRT_STEP) -> void:
	var wander := FastNoiseLite.new()
	wander.seed = lay_seed + 1
	wander.frequency = 0.15
	wander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	for at: Vector2i in heights:
		if cells.has(at) or map.cell(at) not in GROUND_KINDS:
			continue
		var here: float = heights[at]
		var step := 0.0
		var bank := false
		for direction in FOUR:
			var next := at + direction
			if cells.get(next, "") == "water":
				bank = true
			elif heights.has(next):
				step = maxf(step, absf(float(heights[next]) - here))
		var sum := 0.0
		var count := 0
		for y in range(-CREST_REACH, CREST_REACH + 1):
			for x in range(-CREST_REACH, CREST_REACH + 1):
				var near := at + Vector2i(x, y)
				if heights.has(near) and not cells.get(near, "") == "water":
					sum += float(heights[near])
					count += 1
		var shift := KIND_WANDER * wander.get_noise_2d(at.x, at.y)
		if step >= rock_step + shift:
			cells[at] = "stone"
		elif bank or step >= dirt_step + shift or here - sum / maxi(1, count) >= CREST + shift:
			cells[at] = "dirt"
		else:
			cells[at] = "grass"


## Cells [param rect] of [param map] levelled at their mean, and the ring
## [param apron] cells round it too, for a building's pad (decision 525):
## {relief: cell -> metres}. Only walkable ground is changed.
static func pad(map: LevelMap, rect: Rect2i, apron := 1) -> Dictionary:
	var field := map.relief_field()
	var cells: Array = []
	var grown := rect.grow(apron).intersection(Rect2i(Vector2i.ZERO, map.size))
	for y in range(grown.position.y, grown.end.y):
		for x in range(grown.position.x, grown.end.x):
			if map.walkable(Vector2i(x, y)) and map.cell(Vector2i(x, y)) != "water":
				cells.append(Vector2i(x, y))
	var inside := cells.filter(func(at: Vector2i) -> bool: return rect.has_point(at))
	var level := snappedf(_mean(field, map.size, inside if not inside.is_empty() else cells), 0.01)
	var changes := {}
	for at: Vector2i in cells:
		changes[at] = level
	return {"relief": changes}


static func _mean(field: PackedFloat32Array, size: Vector2i, cells: Array) -> float:
	if cells.is_empty():
		return 0.0
	var sum := 0.0
	for at: Vector2i in cells:
		sum += at(field, size, at)
	return sum / cells.size()


static func _mean_of(heights: Dictionary, cells: Array) -> float:
	var sum := 0.0
	for at: Vector2i in cells:
		sum += float(heights[at])
	return sum / maxi(1, cells.size())


## How far [param at] is from the polyline [param line] (cells), and how
## far along it the nearest point lies (0 at its first point, 1 at its
## last), as (distance, along).
static func _along_line(at: Vector2i, line: Array) -> Vector2:
	var point := Vector2(at)
	if line.size() == 1:
		return Vector2(point.distance_to(Vector2(line[0])), 0.0)
	var total := 0.0
	for i in range(1, line.size()):
		total += Vector2(line[i]).distance_to(Vector2(line[i - 1]))
	var best := INF
	var along := 0.0
	var walked := 0.0
	for i in range(1, line.size()):
		var a := Vector2(line[i - 1])
		var b := Vector2(line[i])
		var nearest := Geometry2D.get_closest_point_to_segment(point, a, b)
		var near := point.distance_to(nearest)
		if near < best:
			best = near
			along = (walked + a.distance_to(nearest)) / maxf(total, 0.001)
		walked += a.distance_to(b)
	return Vector2(best, along)


## The point of the polyline [param line] nearest [param at].
static func _nearest_on_line(at: Vector2i, line: Array) -> Vector2:
	var point := Vector2(at)
	var best := Vector2(line[0])
	for i in range(1, line.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(point, Vector2(line[i - 1]), Vector2(line[i]))
		if point.distance_to(nearest) < point.distance_to(best):
			best = nearest
	return best


## How far [param at] is from the polyline [param line] (cells).
static func _distance_to_line(at: Vector2i, line: Array) -> float:
	var best := INF
	var point := Vector2(at)
	for i in line.size():
		var a := Vector2(line[i])
		if line.size() == 1:
			return point.distance_to(a)
		if i == 0:
			continue
		var b := Vector2(line[i - 1])
		best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return best


## [param heights] made walkable: no two orthogonal neighbours differ by
## more than [param slope], but across one of [param faces] (edge keys) or
## between a cliff_side cell and one that is not. The fixed cells keep
## their heights: the ground is first brought down to within slope a step
## of them, then raised wherever it falls away faster than slope from a
## neighbour (raster passes each way, again until nothing moves: a
## distance transform, so a peak broadens rather than a hollow digging in).
static func _limit(heights: Dictionary, fixed: Dictionary, cliff_side: Dictionary, slope: float, faces: Dictionary = {}, steeper: Dictionary = {}) -> void:
	if heights.is_empty():
		return
	var low := Vector2i(1 << 30, 1 << 30)
	var high := -low
	for at: Vector2i in heights:
		low = low.min(at)
		high = high.max(at)
	var size := high - low + Vector2i.ONE
	var h := PackedFloat32Array()
	h.resize(size.x * size.y)
	# 0 not a cell, 1 free, 2 fixed; bit 4 cliff_side.
	var kind := PackedByteArray()
	kind.resize(size.x * size.y)
	# Whether a step east (bit 1) or south (bit 2) from the cell is open.
	var open := PackedByteArray()
	open.resize(size.x * size.y)
	for at: Vector2i in heights:
		var i := (at.y - low.y) * size.x + at.x - low.x
		h[i] = heights[at]
		kind[i] = (2 if fixed.has(at) else 1) | (4 if cliff_side.has(at) else 0)
	for at: Vector2i in heights:
		var i := (at.y - low.y) * size.x + at.x - low.x
		for bit in [1, 2]:
			var next: Vector2i = at + (Vector2i(1, 0) if bit == 1 else Vector2i(0, 1))
			if heights.has(next) and cliff_side.has(at) == cliff_side.has(next) 					and not faces.has(Terrain.edge_key(at, Vector2i(1, 0) if bit == 1 else Vector2i(0, 1))):
				open[i] |= bit
	# Down to within slope a step of the fixed cells (their own upper bound).
	var bound := PackedFloat32Array()
	bound.resize(h.size())
	for i in h.size():
		bound[i] = h[i] if kind[i] & 3 == 2 else INF
	var caps := PackedFloat32Array()
	caps.resize(h.size())
	caps.fill(slope)
	for at: Vector2i in steeper:
		if heights.has(at):
			caps[(at.y - low.y) * size.x + at.x - low.x] = float(steeper[at])
	_sweep(bound, kind, open, size, caps, false)
	for i in h.size():
		if kind[i] & 3 == 1:
			h[i] = minf(h[i], bound[i])
	# Then up wherever the ground falls away too fast.
	_sweep(h, kind, open, size, caps, true)
	for at: Vector2i in heights:
		heights[at] = h[(at.y - low.y) * size.x + at.x - low.x]


## Raster passes over [param h] ([param size]) until nothing moves: each
## free cell (kind 1) raised to its open neighbours' less [param slope]
## ([param up]), or brought down to theirs plus it (not [param up]).
static func _sweep(h: PackedFloat32Array, kind: PackedByteArray, open: PackedByteArray, size: Vector2i, caps: PackedFloat32Array, up: bool) -> void:
	for round_count in 64:
		var moved := false
		for backward in [false, true]:
			for row in size.y:
				var y := size.y - 1 - row if backward else row
				for column in size.x:
					var x := size.x - 1 - column if backward else column
					var i := y * size.x + x
					if kind[i] & 3 != 1:
						continue
					var best := h[i]
					var slope := caps[i]
					# West and north neighbours forward; east and south back.
					if backward:
						if x + 1 < size.x and open[i] & 1:
							best = maxf(best, h[i + 1] - slope) if up else minf(best, h[i + 1] + slope)
						if y + 1 < size.y and open[i] & 2:
							best = maxf(best, h[i + size.x] - slope) if up else minf(best, h[i + size.x] + slope)
					else:
						if x > 0 and open[i - 1] & 1:
							best = maxf(best, h[i - 1] - slope) if up else minf(best, h[i - 1] + slope)
						if y > 0 and open[i - size.x] & 2:
							best = maxf(best, h[i - size.x] - slope) if up else minf(best, h[i - size.x] + slope)
					if absf(best - h[i]) > 0.0001:
						h[i] = best
						moved = true
		if not moved:
			return


## Where water runs over [param heights] in [param area]: cell -> the
## neighbour it drains to (none at the area's edge, where it leaves),
## found over the hollows filled (a priority flood from the edge), and each
## cell's count of cells draining through it ("count").
static func _flow(heights: Dictionary, area: Rect2i) -> Dictionary:
	var filled := {}
	var down := {}
	var open: Array = []  # [height, order, cell], kept sorted lowest last
	var order := 0
	for at: Vector2i in heights:
		var edge := at.x == area.position.x or at.y == area.position.y or at.x == area.end.x - 1 or at.y == area.end.y - 1
		if not edge:
			for direction in FOUR:
				if not heights.has(at + direction):
					edge = true
		if edge:
			filled[at] = float(heights[at])
			open.append([float(heights[at]), order, at])
			order += 1
	open.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0] or p[0] == q[0] and p[1] > q[1])
	var visit: Array[Vector2i] = []
	while not open.is_empty():
		var top: Array = open.pop_back()
		var at: Vector2i = top[2]
		visit.append(at)
		for direction in FOUR:
			var next := at + direction
			if not heights.has(next) or filled.has(next):
				continue
			filled[next] = maxf(float(heights[next]), float(filled[at]) + 0.0001)
			down[next] = at
			var entry := [float(filled[next]), order, next]
			order += 1
			var index := open.bsearch_custom(entry, func(p: Array, q: Array) -> bool: return p[0] > q[0] or p[0] == q[0] and p[1] > q[1])
			open.insert(index, entry)
	var count := {}
	for at: Vector2i in heights:
		count[at] = 1
	for i in range(visit.size() - 1, -1, -1):
		var at := visit[i]
		if down.has(at):
			count[down[at]] = int(count[down[at]]) + int(count[at])
	return {"down": down, "count": count}


## The stream draining most of [param flow] not yet [param taken]: from its
## source (the last cell up it with min_flow draining through) to its mouth
## at the area's edge, keeping to [param floors] (a valley's) where a
## branch up does.
static func _stream_path(flow: Dictionary, heights: Dictionary, area: Rect2i, min_flow: int, taken: Dictionary, floors: Dictionary = {}) -> Array[Vector2i]:
	var down: Dictionary = flow["down"]
	var count: Dictionary = flow["count"]
	var mouth := Vector2i(-1, -1)
	for at: Vector2i in heights:
		if not down.has(at) and not taken.has(at) and (mouth.x < 0 or int(count[at]) > int(count[mouth])):
			mouth = at
	var path: Array[Vector2i] = []
	if mouth.x < 0 or int(count[mouth]) < min_flow:
		return path
	var ups := {}
	for at: Vector2i in down:
		(ups.get_or_add(down[at], []) as Array).append(at)
	var at := mouth
	while true:
		path.append(at)
		var best := Vector2i(-1, -1)
		for up: Vector2i in ups.get(at, []):
			if taken.has(up) or int(count[up]) < min_flow:
				continue
			# A valley's floor first, then the most water.
			var better := best.x < 0 or floors.has(up) and not floors.has(best) 					or floors.has(up) == floors.has(best) and int(count[up]) > int(count[best])
			if better:
				best = up
		if best.x < 0:
			break
		at = best
	path.reverse()
	return path


## [param path] made water in [param heights] (and [param cells]), each
## cell's surface STREAM_DEPTH under its ground and never over the one
## upstream, [param wide] 2 adding the lower side cell; its banks raised to
## SHORE_LIP over it where they were not.
static func _carve(heights: Dictionary, path: Array[Vector2i], wide: int, cells: Dictionary, taken: Dictionary) -> void:
	var surface := INF
	var wet: Array[Vector2i] = []
	for i in path.size():
		var at := path[i]
		surface = minf(surface, float(heights[at]) - STREAM_DEPTH)
		var these: Array[Vector2i] = [at]
		if wide == 2:
			var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).sign()
			var side := Vector2i(along.y, along.x)
			var left := at + side
			var right := at - side
			var pick := left if heights.has(left) and (not heights.has(right) or heights[left] <= heights[right]) else right
			if heights.has(pick) and not path.has(pick):
				these.append(pick)
		for cell in these:
			heights[cell] = surface
			cells[cell] = "water"
			taken[cell] = true
			wet.append(cell)
	for cell in wet:
		for direction in FOUR:
			var bank := cell + direction
			if heights.has(bank) and not cells.has(bank) and float(heights[bank]) < float(heights[cell]) + SHORE_LIP + 0.05:
				heights[bank] = float(heights[cell]) + SHORE_LIP + 0.05


## A river's curve (Relief.lay "rivers", decision 559) for [param river]
## and [param river_seed] (lay's seed plus 10, its index and its "seed"):
## control points every tenth of a wavelength along _meander's swing about
## its line, each its own width, to level.json's two places; {points,
## widths}, or {} with no line. What _river lays, for a tool to see first
## (568: the wilds' groves cleared under it).
static func river_curve(river: Dictionary, river_seed: int) -> Dictionary:
	var line: Array = river.get("line", [])
	if line.size() < 2:
		return {}
	var wavelength := maxf(4.0, float(river.get("wavelength", 18.0)))
	var swing := _meander(line, wavelength, maxf(0.0, float(river.get("amplitude", 6.0))), river_seed,
		float(river.get("loop_vary", 0.4)), float(river.get("swing_vary", 0.12)), float(river.get("swing_reach", 1.0)),
		float(river.get("ease", 0.0)))
	var wide: Variant = river.get("width", 2.0)
	var least := clampf(float(wide[0]) if wide is Array else float(wide), 1.0, 3.5)
	var most := clampf(float(wide[1]) if wide is Array else float(wide), least, 3.5)
	var vary := FastNoiseLite.new()
	vary.seed = river_seed + 1
	vary.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	vary.frequency = 1.0 / wavelength
	var every := maxi(1, roundi(wavelength / 10.0 / 0.25))
	var points := PackedVector2Array()
	var widths := PackedFloat32Array()
	for k in range(0, swing.size(), every):
		points.append(swing[k].snappedf(0.01))
		widths.append(snappedf(lerpf(least, most, clampf(vary.get_noise_1d(k * 0.25) * 0.9 + 0.5, 0.0, 1.0)), 0.01))
	if (swing.size() - 1) % every != 0:
		points.append(swing[-1].snappedf(0.01))
		widths.append(widths[-1])
	return {"points": points, "widths": widths}


## A river (Relief.lay "rivers", decision 559) as a curve, its cells made
## water in [param heights] (and [param cells], [param taken]): control
## points every tenth of a wavelength along _meander's swing about its
## line, each its own width (wandering by the seed between the river's
## "width" [least, most], or one number), the cells Curves.cells of their
## curve on this ground (as Level lays them on load), each at the surface of
## the middle cell it was laid from (Curves.laid: its longest run over the
## ground): STREAM_DEPTH under the ground there, never over the one
## upstream; its banks raised to SHORE_LIP over it where
## they were not. Returns {points, widths} (for level.json "waters") and
## path (its middle over the water, source to mouth), or {} if it has none.
static func _river(heights: Dictionary, river: Dictionary, river_seed: int, cells: Dictionary, taken: Dictionary) -> Dictionary:
	var made := river_curve(river, river_seed)
	if made.is_empty():
		return {}
	var points: PackedVector2Array = made["points"]
	var widths: PackedFloat32Array = made["widths"]
	var ground := {}
	for at: Vector2i in heights:
		if not taken.has(at):
			ground[at] = true
	var run := _river_run(points, widths, heights, ground)
	if run.is_empty():
		return {}
	# A fall (570): where its curve crosses a face the water drops the
	# face's height between two cells of its middle; below, a pool: the
	# curve widened to POOL_WIDTH at the first control point past where it
	# lands, so the pool is the curve's own (laid, loaded and drawn alike).
	var falls: Array[Dictionary] = []
	var path: Array[Vector2i] = run["path"]
	var surfaces: PackedFloat32Array = run["surfaces"]
	for i in range(1, path.size()):
		var drop := surfaces[i - 1] - surfaces[i]
		if drop <= WALK_RISE:
			continue
		falls.append({"cell": path[i], "drop": snappedf(drop, 0.01)})
		# The widening starts below the foot: the first control point a cell
		# past where it lands, so the stream is as narrow as it was to its lip.
		var lip := Vector2(path[i - 1])
		var foot := Vector2(path[i])
		var below := points.size() - 1
		for k in points.size():
			if points[k].distance_to(foot) < points[k].distance_to(lip) and points[k].distance_to(lip) >= lip.distance_to(foot) + 1.0:
				below = k
				break
		widths[below] = maxf(widths[below], POOL_WIDTH)
	if not falls.is_empty():
		run = _river_run(points, widths, heights, ground)
		if run.is_empty():
			return {}
		path = run["path"]
		surfaces = run["surfaces"]
		falls.clear()
		for i in range(1, path.size()):
			if surfaces[i - 1] - surfaces[i] > WALK_RISE:
				falls.append({"cell": path[i], "drop": snappedf(surfaces[i - 1] - surfaces[i], 0.01)})
	var wet: Dictionary = run["wet"]
	for cell: Vector2i in wet:
		heights[cell] = wet[cell]
		cells[cell] = "water"
		taken[cell] = true
	for cell: Vector2i in wet:
		for direction in FOUR:
			var bank := cell + direction
			# Not another water's cell (the river a stream runs into, 570).
			if heights.has(bank) and not wet.has(bank) and not cells.has(bank) and float(heights[bank]) < float(heights[cell]) + SHORE_LIP + 0.05:
				heights[bank] = float(heights[cell]) + SHORE_LIP + 0.05
	return {"points": points, "widths": widths, "path": path, "falls": falls}


## A river's curve through [param points] ([param widths]) laid on
## [param ground] (Curves.laid): its middle's longest run over it ("path"),
## each middle cell's surface STREAM_DEPTH under [param heights]' ground
## there, never rising ("surfaces"), and each cell -> the surface of the
## middle cell it was laid from ("wet"); {} if the run is under two cells.
static func _river_run(points: PackedVector2Array, widths: PackedFloat32Array, heights: Dictionary, ground: Dictionary) -> Dictionary:
	var laid := Curves.laid(Curves.sample(points, widths), false, ground)
	var path: Array[Vector2i] = laid["path"]
	if path.size() < 2:
		return {}
	var first: int = laid["first"]
	var surfaces := PackedFloat32Array()
	var surface := INF
	for at in path:
		surface = minf(surface, float(heights[at]) - STREAM_DEPTH)
		surfaces.append(surface)
	var wet := {}
	for cell: Vector2i in laid["cells"]:
		wet[cell] = surfaces[laid["cells"][cell] - first]
	return {"path": path, "surfaces": surfaces, "wet": wet}


## The points of a meander about [param line] (cells), every quarter cell
## along it, source first: a sine-generated curve (the way it heads swings
## either side of the line's own way as a sine of the distance along it,
## so its loops are round all through, no straight runs), about a smooth
## curve through the line's points (Curves.sample), its loops
## [param wavelength] cells of the line long and reaching [param amplitude]
## cells either side, both wandering by [param meander_seed] (the loops 0.6
## to 1.4 as long, the swing 0.83 to 1.07 of its own); the swing eased in
## over half a wavelength at either end and any drift off the line steered
## back slowly, so it leaves and reaches the line's ends. [param loop_vary]
## and [param swing_vary] widen those wanders (756: the loops 1 -/+ loop_vary
## as long, the swing 0.95 -/+ swing_vary of its own, never under none: a
## straight reach), the swing's over [param swing_reach] times as long a
## stretch, and [param ease] above 0 eases the swing in over that many
## wavelengths (a short loop by a source turned it hard at once); the
## defaults lay every river as before.
static func _meander(line: Array, wavelength: float, amplitude: float, meander_seed: int,
		loop_vary := 0.4, swing_vary := 0.12, swing_reach := 1.0, ease_over := 0.0) -> PackedVector2Array:
	var given := PackedVector2Array()
	for point: Variant in line:
		given.append(Vector2(point))
	var course := Curves.sample(given, PackedFloat32Array())
	var along: PackedVector2Array = course["points"]
	var ways: PackedVector2Array = course["tangents"]
	var length: float = course["length"]
	var out := PackedVector2Array()
	if along.size() < 2:
		return out
	# The swing whose loops reach amplitude over wavelength of the line:
	# over a loop the river runs wavelength / J0(swing) and reaches
	# wavelength * S(swing) / (4 pi J0(swing)) either side.
	var low := 0.0
	var high := 2.3
	for i in 40:
		var mid := (low + high) / 2.0
		var shape := _meander_shape(mid)
		if wavelength * shape.y / (4.0 * PI * shape.x) < amplitude:
			low = mid
		else:
			high = mid
	var swing := low
	var wander := FastNoiseLite.new()
	wander.seed = meander_seed
	wander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wander.frequency = 0.8 / wavelength
	var step := 0.25
	var at := along[0]
	var u := 0.0
	var phase := PI / 2.0
	var drift := 0.0
	out.append(at)
	for guard in ceili(length / step) * 8:
		if u >= length:
			break
		var index := clampi(roundi(u / Curves.SPACING), 0, along.size() - 1)
		var way := ways[index]
		var lateral := (at - along[index]).dot(Vector2(-way.y, way.x))
		var long := wavelength * (1.0 + loop_vary * wander.get_noise_1d(u))
		var own := clampf(swing * (0.95 + swing_vary * wander.get_noise_1d(u / swing_reach + 1000.0)), 0.0, 2.3)
		var ease := smoothstep(0.0, long / 2.0 if ease_over <= 0.0 else wavelength * ease_over, minf(u, length - u))
		drift = lerpf(drift, lateral, step / long)
		var heading := way.angle() + own * ease * sin(phase) - clampf(0.1 * drift, -0.4, 0.4)
		var moved := Vector2.from_angle(heading) * step
		at += moved
		u += maxf(moved.dot(way), 0.02)
		phase += TAU * step * _meander_shape(own).x / long
		out.append(at)
	# On to the line's end (the swing eased out, little is left).
	var end := along[-1]
	while at.distance_to(end) > step:
		at = at.move_toward(end, step)
		out.append(at)
	if at != end:
		out.append(end)
	return out


## For a sine-generated curve swinging [param swing] radians either side:
## (J0, S), the share of its length that goes along its line and the
## integral of sin(swing sin t) over half a turn (how far a loop reaches).
static func _meander_shape(swing: float) -> Vector2:
	var along := 0.0
	var across := 0.0
	var steps := 64
	for i in steps:
		var t := (i + 0.5) / steps * PI
		along += cos(swing * sin(t)) * PI / steps
		across += sin(swing * sin(t)) * PI / steps
	return Vector2(along / PI, across)


# --- Roads (decision 563) ---------------------------------------------------------

## A road's walk prefers the flat: each metre of rise costs this many cells.
const ROAD_CLIMB := 6.0
## And keeps its width clear: a step beside water, void or a cliff costs this
## many cells more.
const ROAD_EDGE := 2.0
## Its control points this many cells apart along it.
const ROAD_SPACING := 4.0
## It wanders up to this many cells either side of its walk, over turns this
## long (cells), where the ground lets it.
const ROAD_SWING := 2.5
const ROAD_WAVE := 24.0


## A road over [param map] (a LevelMap) from [param from] through each of
## [param via] to [param to], as a curve for level.json "roads" (decision
## 563): walked by the cheapest way over walkable ground, never into water
## but its [param crossings] (a bridge's cells; a ford is ground), never up
## or down a cliff (a step over WALK_RISE), the climb and the edges of water,
## void and cliffs costing more (ROAD_CLIMB, ROAD_EDGE); then made round
## (_road_shape: its corners cut, a gentle wander across it, a control point
## every ROAD_SPACING), as round and winding as lets the curve's cells lie
## on walkable ground or the crossings with no cliff between two of them (a
## crossing's cells and two either side of it kept, so it runs straight
## over a bridge), each point [param width] wide but where it must be
## narrower (to one cell: a bridge, a way between cliffs); its wander up to
## [param swing] cells either side over turns [param wave] long (ROAD_SWING,
## ROAD_WAVE; a long road across open ground wants more, 569). Returns {points,
## widths, cells (the curve's cells, Curves.cells)}, or {} if there is no
## way.
static func road(map: LevelMap, from: Vector2i, via: Array, to: Vector2i, width := 2.0, crossings: Dictionary = {}, swing := ROAD_SWING, wave := ROAD_WAVE) -> Dictionary:
	var stops: Array[Vector2i] = [from]
	for point: Variant in via:
		stops.append(point)
	stops.append(to)
	var walk: Array[Vector2i] = []
	for i in range(1, stops.size()):
		var leg := _road_walk(map, stops[i - 1], stops[i], crossings)
		if leg.is_empty():
			return {}
		if not walk.is_empty():
			leg.remove_at(0)
		walk.append_array(leg)
	# Its pieces: the walk between crossings (each crossing's cells and two
	# either side kept as they are, so it runs straight over a bridge).
	var pieces: Array[PackedVector2Array] = []
	var pinned: Array[bool] = []
	var near_crossing := func(i: int) -> bool:
		for k in range(maxi(0, i - 2), mini(walk.size(), i + 3)):
			if crossings.has(walk[k]):
				return true
		return false
	for i in walk.size():
		var here: bool = near_crossing.call(i)
		if pieces.is_empty() or here != pinned[-1]:
			var piece := PackedVector2Array()
			if not pieces.is_empty():
				piece.append(pieces[-1][-1])
			pieces.append(piece)
			pinned.append(here)
		pieces[-1].append(Vector2(walk[i]))
	var keep := func(cell: Vector2i) -> bool:
		return map.walkable(cell) or crossings.has(cell)
	var wander := FastNoiseLite.new()
	wander.seed = from.x * 7919 + from.y * 104729 + to.x * 31 + to.y
	wander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wander.frequency = 1.0 / wave
	# The roundest, most winding that fits: the wander, then the smoothing,
	# given up only as far as the ground makes it.
	for sway: float in [swing, swing * 0.75, swing * 0.5, swing * 0.3, 0.0]:
		for rounds: int in [4, 3, 2, 1, 0]:
			var points := PackedVector2Array()
			for p in pieces.size():
				var piece: PackedVector2Array = pieces[p] if pinned[p] else _road_shape(pieces[p], rounds, sway, wave, wander)
				if not points.is_empty():
					piece = piece.slice(1)
				points.append_array(piece)
			var widths := PackedFloat32Array()
			widths.resize(points.size())
			widths.fill(width)
			var fitted := _road_fit(map, points, widths, keep, crossings)
			if not fitted.is_empty():
				return fitted
	return {}


## [param piece] (a road's walk between crossings, cells) made round:
## corners cut [param rounds] times (Chaikin), swung across its way
## [param swing] cells by a sine whose turns are [param wave] cells long,
## 0.7 to 1.3 of that by [param wander]
## (eased to nothing over half of one at its ends), and its points
## ROAD_SPACING apart along it, its ends kept.
static func _road_shape(piece: PackedVector2Array, rounds: int, swing: float, wave: float, wander: FastNoiseLite) -> PackedVector2Array:
	var line := piece
	for round_count in rounds:
		if line.size() < 3:
			break
		var cut := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			cut.append(line[i].lerp(line[i + 1], 0.25))
			cut.append(line[i].lerp(line[i + 1], 0.75))
		cut.append(line[-1])
		line = cut
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i].distance_to(line[i - 1])
	var out := PackedVector2Array([line[0]])
	var count := maxi(1, roundi(length / ROAD_SPACING))
	var walked := 0.0
	var segment := 0
	# The swing a sine along it, each turn's length wandering by the noise,
	# so it bends one way and the other all along, no straight run.
	var phase := TAU * (wander.get_noise_1d(-500.0) * 0.5 + 0.5)
	var last_s := 0.0
	for k in range(1, count):
		var s := length * k / count
		phase += TAU * (s - last_s) / (wave * (1.0 + 0.3 * wander.get_noise_1d(s)))
		last_s = s
		while segment < line.size() - 2 and walked + line[segment].distance_to(line[segment + 1]) < s:
			walked += line[segment].distance_to(line[segment + 1])
			segment += 1
		var a := line[segment]
		var b := line[segment + 1]
		var point := a.lerp(b, clampf((s - walked) / maxf(a.distance_to(b), 0.0001), 0.0, 1.0))
		var way := (b - a).normalized()
		var ease := smoothstep(0.0, wave / 2.0, minf(s, length - s))
		out.append((point + Vector2(-way.y, way.x) * swing * ease * sin(phase)).snappedf(0.01))
	out.append(line[-1])
	return out


## The road through [param points] if its cells (Curves.cells) lie on
## [param keep]'s ground with no cliff between two of them but at
## [param crossings], each point [param widths] wide but narrowed where it
## must be (the point nearest each cell that fails a third narrower, to one
## cell): {points, widths, cells}, or {} if it cannot be made to fit.
static func _road_fit(map: LevelMap, points: PackedVector2Array, widths: PackedFloat32Array, keep: Callable, crossings: Dictionary) -> Dictionary:
	for narrowing in 8:
		var curve := Curves.sample(points, widths)
		var cells := Curves.cells(curve, false)
		var bad: Array[Vector2i] = []
		for cell: Vector2i in cells:
			if not keep.call(cell):
				bad.append(cell)
				continue
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if cells.has(cell + step) and not crossings.has(cell) and not crossings.has(cell + step) 						and cliff_between(map.relief_at(cell), map.relief_at(cell + step)):
					bad.append(cell)
		if bad.is_empty():
			return {"points": points, "widths": widths, "cells": cells}
		var narrowed := false
		for cell in bad:
			var nearest := 0
			for k in points.size():
				if points[k].distance_to(Vector2(cell)) < points[nearest].distance_to(Vector2(cell)):
					nearest = k
			if widths[nearest] > 1.0:
				widths[nearest] = maxf(1.0, widths[nearest] * 0.67)
				narrowed = true
		if not narrowed:
			return {}
	return {}


## The cheapest walk for a road from [param from] to [param to] over
## [param map] (road()'s rules), its cells in order, or [] if none.
static func _road_walk(map: LevelMap, from: Vector2i, to: Vector2i, crossings: Dictionary) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var open_cell := func(cell: Vector2i) -> bool:
		return map.in_bounds(cell) and ((map.walkable(cell) and map.cell(cell) != "water") or crossings.has(cell))
	if not open_cell.call(from) or not open_cell.call(to):
		return none
	var edge_cost := func(cell: Vector2i) -> float:
		for direction in FOUR:
			var next := cell + direction
			if not open_cell.call(next) or (not crossings.has(cell) and not crossings.has(next)
					and cliff_between(map.relief_at(cell), map.relief_at(next))):
				return ROAD_EDGE
		return 0.0
	var best := {from: 0.0}
	var came := {}
	var queue: Array = [[Vector2(from).distance_to(Vector2(to)), from]]
	var done := {}
	while not queue.is_empty():
		var top: Array = queue.pop_back()
		var cell: Vector2i = top[1]
		if done.has(cell):
			continue
		done[cell] = true
		if cell == to:
			var walk: Array[Vector2i] = [to]
			while walk[-1] != from:
				walk.append(came[walk[-1]])
			walk.reverse()
			return walk
		for y in range(-1, 2):
			for x in range(-1, 2):
				var step := Vector2i(x, y)
				var next := cell + step
				if step == Vector2i.ZERO or done.has(next) or not open_cell.call(next):
					continue
				if x != 0 and y != 0 and (not open_cell.call(cell + Vector2i(x, 0)) or not open_cell.call(cell + Vector2i(0, y))):
					continue
				var rise := absf(map.relief_at(next) - map.relief_at(cell))
				if not crossings.has(cell) and not crossings.has(next) and cliff_between(map.relief_at(cell), map.relief_at(next), x != 0 and y != 0):
					continue
				var cost: float = best[cell] + Vector2(step).length() + ROAD_CLIMB * rise + edge_cost.call(next)
				if cost < float(best.get(next, INF)):
					best[next] = cost
					came[next] = cell
					var entry := [cost + Vector2(next).distance_to(Vector2(to)), next]
					var index := queue.bsearch_custom(entry, func(p: Array, q: Array) -> bool: return p[0] > q[0])
					queue.insert(index, entry)
	return none
