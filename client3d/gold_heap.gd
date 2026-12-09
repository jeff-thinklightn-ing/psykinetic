extends RefCounted
## Gold on the ground, drawn (601 amended (k), TASK 35; Client3D._on_pile_shown):
## a heap of coins sized by the amount in three steps, and a glint over it.
## Gold was one 12 cm dark purse, 1 and 30 alike, under the grass's tufts at
## the low camera; a first fight's 1 to 3 gold was never seen.
##
## The coins: one MultiMesh a pile (one draw), a flat eight-sided coin from
## the art kit's palette tinted to a deep gold (COIN_GOLD; its gold swatch on
## the faces, its dark gold on the rims), with a little of their own light so
## the heap is gold, not black, at night (no light is cast). The steps
## (STEP_FROM): a low mound for 1 to 4, a wider one for 5 to 24, the widest
## and tallest for 25 and more. A pile's amount changing redraws that pile's heap alone.
##
## The glint: a star in the world on the heap, GLINT_SIZE wide (so it
## shrinks with distance), its middle GLINT_ABOVE over the heap's top coin
## (each step's own height), so the flash sits on the coins; flashing
## GLINT_FLASH seconds every GLINT_EVERY at a phase of its cell's, depth-tested
## (never through a wall, a roof or a body), drawn only within GLINT_REACH
## cells of the player (focus). GLINT false turns it off; the heap is unchanged.

## The least amount of each step: 1 to 4, 5 to 24, 25 and more.
const STEP_FROM: Array[int] = [1, 5, 25]
## Each step's coins, how far their middles spread from the heap's (m), and
## how high the heap stands at its middle (m): each a low mound, wider than it
## is tall, filling most of the pile's ring (0.64 m), its coins lying over one
## another on the mound's face (the coordinator's read of take 5, TASK 35).
const STEP_COINS: Array[int] = [26, 60, 92]
const STEP_SPREAD: Array[float] = [0.145, 0.22, 0.27]
const STEP_HIGH: Array[float] = [0.1, 0.16, 0.22]
## A coin, grown as everything lying in a pile is (619 amended (3)) so it
## reads: across and thick (m), and its sides.
const COIN_WIDE := 0.08
const COIN_THICK := 0.014
const COIN_SIDES := 8
## The art kit's palette (ArtKit.PALETTE): the middle of its gold swatch
## (ffd27a) for the faces and of its dark gold (a37d40) for the rims.
const GOLD_UV := Vector2(0.0625, 0.861)
const RIM_UV := Vector2(0.848, 0.753)
## The coins' gold, a local colour (art-kit may give the palette a row for it
## later; nothing waits on that): a deep yellow-orange, unlike the ring's pale
## tan and dry grass. The palette's gold faces are tinted to it, its rims
## to a deeper one by the same tint.
const COIN_GOLD := Color("e8a317")
## The coins' own light: their colour times this, so the heap shows gold at
## night beside the dark ground; no lamp.
const COIN_GLOW := 0.3
## The heap's core (the probe of 12-09, TASK 35): the coins lie in one layer on
## the mound's face, and between them the ground under the mound showed; at
## night that ground is near black, and at 1.0 a 1 to 4 mound is so few pixels
## that its gaps read as a dark heap. So a gold dome lies under the coins, in
## their look, its foot CORE_REACH of the coins' spread across and its top
## CORE_UNDER under the top coin's middle: a gap shows gold. Its colour the
## palette's swatch between the faces' gold and the rims' dark gold (c79a55,
## tinted as the coins are to b5770d), deeper than the faces, so the coins'
## edges stand against it at the nearest zoom (a core of the faces' own gold
## drew a smooth dome there: the coordinator's read of take 7).
const CORE_REACH := 0.9
const CORE_UNDER := 0.02
const CORE_UV := Vector2(0.6289, 0.6701)

## The glint (the coordinator's limits, TASK 35): on, its size in the world
## (m), its height, how often and how long it flashes (s), and how far from
## the player it is drawn (cells).
const GLINT := true
const GLINT_SIZE := 0.36
## How far over the heap's top the glint's middle is (m): on the coins, not
## hung over them (the coordinator's read of the stills, TASK 35).
const GLINT_ABOVE := 0.03
const GLINT_EVERY := 2.5
const GLINT_FLASH := 0.25
## When in its flash a glint is brightest (s): the shader's rise.
const GLINT_PEAK := 0.075
const GLINT_REACH := 16.0
const GLINT_SHADER := preload("res://client3d/gold_glint.gdshader")

static var _coin: ArrayMesh
static var _coin_look: StandardMaterial3D
static var _core: ArrayMesh
static var _glint_mesh: QuadMesh
static var _glint_look: ShaderMaterial


## The step [param gold] is drawn at: 0, 1 or 2 (STEP_FROM); -1 for none.
static func step_of(gold: int) -> int:
	if gold < STEP_FROM[0]:
		return -1
	var step := 0
	for i in STEP_FROM.size():
		if gold >= STEP_FROM[i]:
			step = i
	return step


## [param gold] lying on [param cell] drawn: a Node3D "Gold" holding the
## coins ("Coins", one MultiMeshInstance3D) and, while GLINT, the glint
## ("Glint"); null for none. The same amount on the same cell is drawn the
## same at every showing. [param glint] false draws the coins alone.
static func build(gold: int, cell: Vector2i, glint_on := GLINT) -> Node3D:
	var step := step_of(gold)
	if step < 0:
		return null
	var root := Node3D.new()
	root.name = "Gold"
	var coins := MultiMeshInstance3D.new()
	coins.name = "Coins"
	coins.multimesh = _coins(step, cell)
	coins.material_override = coin_look()
	coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coins)
	var core := MeshInstance3D.new()
	core.name = "Core"
	core.mesh = core_mesh()
	core.material_override = coin_look()
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.scale = core_scale(step)
	root.add_child(core)
	if glint_on:
		var glint := MeshInstance3D.new()
		glint.name = "Glint"
		glint.mesh = glint_mesh()
		glint.material_override = glint_look()
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glint.position = Vector3(0.0, extent(step, cell).end.y + GLINT_ABOVE, 0.0)
		glint.set_instance_shader_parameter(&"phase", glint_phase(cell))
		root.add_child(glint)
	return root


## The player's place (Client3D._follow): the glints beyond GLINT_REACH
## cells of it are not drawn. Kept as last set while _follow returns early
## (no local player or puppet yet, a zone change). One parameter on the shared look.
static func focus(at: Vector3) -> void:
	if _glint_look != null:
		_glint_look.set_shader_parameter(&"focus", at)


## The glints' clock moved on (Client3D._process's first lines, every drawn
## frame, before anything there can return early), so the flash a frame draws
## is the one flash_place says and no glint ever stands still mid-flash.
static func tick() -> void:
	if _glint_look != null:
		_glint_look.set_shader_parameter(&"clock", clock())


## The glints' clock (s): the engine's milliseconds since its start, wrapped
## at an hour so a float keeps its fine steps.
static func clock() -> float:
	return float(Time.get_ticks_msec() % 3600000) / 1000.0


## Where [param cell]'s glint is in its flash at [param at] (s; clock()'s
## by default): the seconds since its last flash began, 0 to GLINT_EVERY. A
## still's place, logged: within GLINT_FLASH a flash is drawn, brightest at
## GLINT_PEAK; after it, dark till the next.
static func flash_place(cell: Vector2i, at := -1.0) -> float:
	return fposmod((clock() if at < 0.0 else at) + glint_phase(cell), GLINT_EVERY)


## How bright [param cell]'s glint is drawn at [param place] (flash_place),
## 0 to 1: the shader's own pulse.
static func flash_bright(place: float) -> float:
	return smoothstep(0.0, GLINT_PEAK, place) * (1.0 - smoothstep(GLINT_PEAK, GLINT_FLASH, place))


## [param cell]'s glint's phase (s).
static func glint_phase(cell: Vector2i) -> float:
	return _roll(cell, 1) * GLINT_EVERY


## A step's coins on [param cell]: a mound, highest in the middle, each coin
## lying near flat, turned and tipped a little; the middle ones stacked.
static func _coins(step: int, cell: Vector2i) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = coin_mesh()
	var places := coin_places(step, cell)
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	return multimesh


## The heap's drawn box on [param cell] at [param step], in its own space
## (read from coin_places: a headless MultiMesh may keep no transforms).
static func extent(step: int, cell: Vector2i) -> AABB:
	var box := AABB()
	var first := true
	for place in coin_places(step, cell):
		var each := place * coin_mesh().get_aabb()
		box = each if first else box.merge(each)
		first = false
	return box


## Where each of a step's coins lies on [param cell].
static func coin_places(step: int, cell: Vector2i) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var count := STEP_COINS[step]
	var spread := STEP_SPREAD[step]
	var high := STEP_HIGH[step]
	for i in count:
		# Spread evenly over the mound's round (a sunflower's spacing, turned by
		# the cell), each coin on the mound's face, high - (high - a coin's half
		# thickness) * (out / spread)^2, a little sunk by chance, and laid
		# along the face's slope, tipped and spun by chance: no column.
		var out := spread * sqrt((float(i) + 0.5) / float(count))
		var angle := float(i) * 2.39996 + _roll(cell, 2) * TAU
		var side := out / spread
		var y := maxf(COIN_THICK * 0.5, high - COIN_THICK * 0.5 - (high - COIN_THICK) * side * side - _roll(cell, 210 + i) * COIN_THICK)
		var slope := atan(2.0 * (high - COIN_THICK) * out / (spread * spread))
		var lean := Basis(Vector3(sin(angle), 0.0, -cos(angle)), slope * 0.85 + (_roll(cell, 10 + i) - 0.5) * 0.4)
		var basis := lean * Basis(Vector3.UP, _roll(cell, 50 + i) * TAU)
		var nudge := Vector2(_roll(cell, 130 + i) - 0.5, _roll(cell, 170 + i) - 0.5) * COIN_WIDE * 0.3
		places.append(Transform3D(basis, Vector3(cos(angle) * out + nudge.x, y, sin(angle) * out + nudge.y)))
	return places


## The core's size for [param step]: its foot's half width, its height.
static func core_scale(step: int) -> Vector3:
	var reach := STEP_SPREAD[step] * CORE_REACH
	return Vector3(reach, STEP_HIGH[step] - COIN_THICK * 0.5 - CORE_UNDER, reach)


## The core's dome, 1 across its foot's half width and 1 high (y = 1 - r^2),
## its face upward, on CORE_UV; scaled by core_scale.
static func core_mesh() -> ArrayMesh:
	if _core != null:
		return _core
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_uv(CORE_UV)
	const RINGS := 4
	const SIDES := 12
	var at := func(k: int, i: int) -> Vector3:
		var r := float(k) / RINGS
		var a := TAU * float(i % SIDES) / SIDES
		return Vector3(cos(a) * r, 1.0 - r * r, sin(a) * r)
	for k in RINGS:
		for i in SIDES:
			var quad: Array[Vector3] = [at.call(k, i), at.call(k + 1, i), at.call(k + 1, i + 1), at.call(k, i + 1)]
			for v: Vector3 in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
				tool.set_normal(Vector3(2.0 * v.x, 1.0, 2.0 * v.z).normalized())
				tool.set_uv(CORE_UV)
				tool.add_vertex(v)
	_core = tool.commit()
	return _core


## The coin: COIN_SIDES sides, COIN_WIDE across, COIN_THICK thick, its middle
## at its origin; the faces on GOLD_UV, the rim on RIM_UV.
static func coin_mesh() -> ArrayMesh:
	if _coin != null:
		return _coin
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := COIN_WIDE * 0.5
	var h := COIN_THICK * 0.5
	var ring: Array[Vector2] = []
	for i in COIN_SIDES:
		var a := TAU * float(i) / float(COIN_SIDES)
		ring.append(Vector2(cos(a), sin(a)) * r)
	for i in COIN_SIDES:
		var a := ring[i]
		var b := ring[(i + 1) % COIN_SIDES]
		for face: float in [h, -h]:
			tool.set_normal(Vector3(0.0, signf(face), 0.0))
			tool.set_uv(GOLD_UV)
			var tri := [Vector3(0.0, face, 0.0), Vector3(a.x, face, a.y), Vector3(b.x, face, b.y)]
			if face < 0.0:
				tri = [tri[0], tri[2], tri[1]]
			for v: Vector3 in tri:
				tool.add_vertex(v)
		var side := Vector3(a.x + b.x, 0.0, a.y + b.y).normalized()
		tool.set_normal(side)
		tool.set_uv(RIM_UV)
		for v: Vector3 in [Vector3(a.x, h, a.y), Vector3(b.x, -h, b.y), Vector3(a.x, -h, a.y),
				Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(b.x, -h, b.y)]:
			tool.add_vertex(v)
	_coin = tool.commit()
	return _coin


## The coins' look: the art kit's palette material, with its own colours as
## a little light (COIN_GLOW).
static func coin_look() -> StandardMaterial3D:
	if _coin_look != null:
		return _coin_look
	var palette: StandardMaterial3D = load(ArtKit.PALETTE)
	_coin_look = palette.duplicate() as StandardMaterial3D
	# The tint that takes the palette's gold face to COIN_GOLD (the two multiply
	# in linear light); its rim goes as deep by the same tint.
	var face := Color("ffd27a").srgb_to_linear()  # The palette's gold swatch at GOLD_UV.
	var aim := COIN_GOLD.srgb_to_linear()
	var tint := Color(minf(aim.r / face.r, 1.0), minf(aim.g / face.g, 1.0), minf(aim.b / face.b, 1.0)).linear_to_srgb()
	_coin_look.albedo_color = tint
	_coin_look.metallic = 0.3
	_coin_look.roughness = 0.45
	_coin_look.emission_enabled = true
	_coin_look.emission = tint
	_coin_look.emission_texture = palette.albedo_texture
	_coin_look.emission_energy_multiplier = COIN_GLOW
	return _coin_look


static func glint_mesh() -> QuadMesh:
	if _glint_mesh == null:
		_glint_mesh = QuadMesh.new()
		_glint_mesh.size = Vector2.ONE * GLINT_SIZE
	return _glint_mesh


## The glint's look (gold_glint.gdshader): the palette's gold, its timing and
## reach; the player's place set by focus.
static func glint_look() -> ShaderMaterial:
	if _glint_look != null:
		return _glint_look
	var palette: StandardMaterial3D = load(ArtKit.PALETTE)
	_glint_look = ShaderMaterial.new()
	_glint_look.shader = GLINT_SHADER
	_glint_look.set_shader_parameter(&"palette", palette.albedo_texture)
	_glint_look.set_shader_parameter(&"gold_uv", GOLD_UV)
	_glint_look.set_shader_parameter(&"every", GLINT_EVERY)
	_glint_look.set_shader_parameter(&"flash", GLINT_FLASH)
	_glint_look.set_shader_parameter(&"peak", GLINT_PEAK)
	_glint_look.set_shader_parameter(&"clock", clock())
	_glint_look.set_shader_parameter(&"reach", GLINT_REACH)
	_glint_look.set_shader_parameter(&"focus", Vector3(0.0, -10000.0, 0.0))
	return _glint_look


## A number in [0, 1) fixed by [param cell] and [param salt].
static func _roll(cell: Vector2i, salt: int) -> float:
	return float(posmod(hash(Vector3i(cell.x, cell.y, salt)), 100003)) / 100003.0
