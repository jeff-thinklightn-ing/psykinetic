class_name WorldMapPanel
extends Control
## The world map (J; TASK 104, ui-design's mock C:/dev/review/ui-design/worldmap104/ on ui's flow of 10-31,
## C:/dev/review/worldmap/design.md; maps' world graph, decisions 194 to 206, and the world plane, 650 and 755).
## One glass window (UiGlass) at the HUD's margin: the head (the title, the keys that work it, UiClose), the
## map well beside the list of lands.
## The well draws each land the player knows where the plane puts it (WorldMap.plane_layout), from its own
## layout (Minimap.made_for, as the corner map draws a zone), the ways out as brass dots at their cells (an
## indoor level at its door, a named square), the towns' names, the holders' colours, the player as an arrow
## and the party as dots. A land heard of is drawn under fog; one not heard of is not drawn. The wheel zooms, a
## drag pans, a click on a land opens its block in the list. M or Esc closes it (Main).
## The list beside it: each land in the serif, its places found under its name (804 amended (13)) with a bar,
## the guide's mark where she knows the way (551); the land the player is in, or the one clicked, opens its
## rows: the towns (their sheet, 624) and the places a player can find, found or told, one line each. A click
## on a row centres the well on it, and where she knows the way the ask stands under it: Enter yes, Esc no.
## A hidden link (608) is drawn nowhere here (ways_drawn; 589 amended); a sealed one draws dim, and a link
## down or up ends in a dark mouth or a light ring instead of the brass dot (end_mark; 589, ui's side). A
## faction's holding is its colour on the town's name and its name after a place's (phase B, maps' "world"
## message). Every colour, font and size is the shared theme's (UiTheme, docs/ui_style.md).

const LINE_WIDTH := 4.0
## The wheel's step in zoom, the widest it can be taken in beyond the land that fills the well.
const ZOOM_STEP := 1.25
const ZOOM_CLOSEST := 3.0
## How much of the well an opened land fills, and the space left round all the lands when they are drawn at once.
const FILL := 0.9
## Where the fog lies on a land only heard of (the theme's backing, this much of it).
const FOG := 0.72
const FACTIONS_PATH := "res://levels/factions.json"
## Levels made for testing, which the known world draws no square for unless the player stands in one (the plane has the
## test room as the castle's door, 755: the page leaves it out by name).
const TEST_LEVELS: Array[String] = [Level.DEFAULT_MAP, "sample"]

## The world's graph; null until the first open (built then).
var world: WorldMap
## Area name -> where the plane puts it: its top left in world cells, and its size.
var positions: Dictionary[String, Vector2] = {}
var sizes: Dictionary[String, Vector2] = {}
## The plane's reading (WorldMap.plane_layout): {zones, doors, landmarks, places, regions, warnings}.
var plane: Dictionary = {}
## The player's area and cell (Main), "" for none; the way they face (a grid direction).
var own_area := ""
var own_cell := Vector2i(-1, -1)
var own_facing := Vector2i(0, 1)
## This zone's party members: [{name, area, kind, cell?}] (Main; phase B adds the rest).
var party: Array[Dictionary] = []
## Place id ("<area>/<key>") -> [faction, strength] (maps' world_state "holdings", phase B).
var holdings: Dictionary = {}
## Area names and place ids the player has seen (maps' "known_areas" and "known_places").
var known_areas: Dictionary = {}
var known_places: Dictionary = {}
## The places reached of each known area (maps' "explored", 804; Main's world_state, kept live by Wayfaring
## gains): area -> [have, need]; none where need is 0.
var explored: Dictionary = {}
## The trade routes through known areas (decision 504; Main's world_state "trade"):
## [{id, from_area, to_area, areas, caravans: [{area, fraction}]}].
var trade: Array = []
## What the player's companion knows the way to (companions' 551; Main's world_state "guide"):
## {companion, places: [place ids], areas: [names]}; {} for none.
var guide: Dictionary = {}
## The local player led (Player.led_by, led_to): {"by": her name, "to": the place id or area name}.
var led: Dictionary = {"by": "", "to": ""}
## A town's read-out by area name (Main.town_notes: the dole line, 353), dim under its land's rows.
var notes: Dictionary = {}
## The towns the client has been told (Main.town_states' keys): their rows open the town sheet on a click.
var towns: Dictionary = {}
## The caravan dot under the cursor (decision 515): {route, caravan}, or {}.
var _hover_caravan: Dictionary = {}
## How near the cursor must come to a caravan's dot, in canvas units.
const CARAVAN_GRIP := 28.0
## The land whose rows the list holds open ("" for the player's own).
var open_land := ""
## The view: the world cell in the well's middle and how many canvas units a cell is.
var view_centre := Vector2.ZERO
var view_zoom := 0.0
## A click on the ask or Enter: ask her to lead the player to [param to] (Main sends the "guide" command, 551).
signal guide_asked(to: String)
## A click on a town's row (624, ui's side): Main opens its sheet.
signal town_clicked(id: String)

var _factions: Dictionary = {}
var _dragging := false
## Where the left button went down; a release within CLICK_SLOP of it is a click, further is the drag it always was.
var _press_at := Vector2(-1.0e9, -1.0e9)
const CLICK_SLOP := 8.0
var _ask := ""
var _fit_wanted := false
## Each land's picture, by area name (made when it is first drawn; cleared when the graph is built again).
var _textures: Dictionary = {}
var _footprints: Dictionary = {}
var _rooms_read: Dictionary = {}  # area -> its named rooms (_rooms_of): level.json is read once a graph, not once a redraw.
var _list_key: int = 0  # What the list was built from: a tick that changes none of it redraws the well and leaves the list.
var _how_key: int = 0
var _glass: UiGlass
var _title: Label
var _how: HBoxContainer
var _close: UiClose
var _well: _Well
var _scroll: ScrollContainer
var _list: VBoxContainer
## The ask's box in the list, and the row ("<area>" or "<area>/<key>") it stands under.
var _ask_box: Control
## Each land's block in the list, by area name (for scrolling to one).
var _blocks: Dictionary = {}
## What the map was built from (Client3D's key: the levels registered and the overlay's files): open() builds
## again on a different one. Only open() compares, so the HUD's place words, asked each frame while she
## leads, never read every level's files.
var _built_key := ""


func _init() -> void:
	name = "WorldMap"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_glass = UiGlass.new()
	_glass.name = "Glass"
	var margin := UiTheme.constant("margin")
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass.offset_left = margin
	_glass.offset_top = margin
	_glass.offset_right = -margin
	_glass.offset_bottom = -margin
	add_child(_glass)
	var column := VBoxContainer.new()
	column.theme_type_variation = &"Stack"
	_glass.add_child(column)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"Strip"
	column.add_child(head)
	_title = Label.new()
	_title.theme_type_variation = &"Title"
	_title.text = "The known world"
	head.add_child(_title)
	_how = HBoxContainer.new()
	_how.theme_type_variation = &"Strip"
	_how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_how.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(_how)
	_close = UiClose.new()
	_close.pressed.connect(close)
	head.add_child(_close)
	var body := HBoxContainer.new()
	body.theme_type_variation = &"Halves"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	var inset := PanelContainer.new()
	inset.theme_type_variation = &"Deep"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_stretch_ratio = 3.4
	inset.clip_contents = true
	body.add_child(inset)
	_well = _Well.new()
	_well.panel = self
	_well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(_well)
	_scroll = ScrollContainer.new()
	_scroll.theme_type_variation = &"QuietScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 1.0
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"Stack"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)


## Opened: the graph built the first time, and again when a level changed since it was built (197 amended (2):
## a builder's accept the server sent as a "terrain" message, a regenerated level), the view fitted to the
## player's land.
func open() -> void:
	if world != null and Client3D._world_map_key() != _built_key:
		world = null
	_ensure_world()
	open_land = ""
	visible = true
	_rebuild_how()
	_rebuild_list()
	_look_at(own_area)
	_fit_wanted = true  # Again at the first draw, when the well has its size.
	_well.queue_redraw()


## The graph built if there is none (the HUD's place words may ask before the first open).
func _ensure_world() -> void:
	if world == null:
		_built_key = Client3D._world_map_key()
		world = WorldMap.build()
		_textures.clear()
		_rooms_read.clear()
		_read_plane()
		_read_factions()


## Where the plane puts every land the graph holds (WorldMap.plane_layout), drawn from each one's own layout.
func _read_plane() -> void:
	positions.clear()
	sizes.clear()
	plane = world.plane_layout()
	var zones: Dictionary = plane.get("zones", {})
	for area_name: String in zones:
		var rect: Rect2i = zones[area_name]["rect"]
		positions[area_name] = Vector2(rect.position)
		sizes[area_name] = Vector2(rect.size)


## What the head's words come from, and what the list does: a tick brings the world's state ten times a second, and the
## head and the list are rebuilt only when what they show has changed (a rebuild frees the hover the player is on).
func _how_made_from() -> int:
	return hash([guide, Keys.name_of("world_map")])


func _list_made_from() -> int:
	return hash([known_areas.keys(), known_places.keys(), explored, guide, holdings, towns, notes, led, own_area, own_cell, open_land, _ask])


## Closed; the ask goes with it (551).
func close() -> void:
	visible = false
	_ask = ""
	_dragging = false
	_hover_caravan = {}


## Maps' world_state (phase B): {holdings: {place_id: [faction, strength]}, known_areas: [...], known_places:
## [...], party: [{name, area, kind}]}; the party given here is merged with this zone's (Main).
func set_world_state(state: Dictionary, here: Array[Dictionary]) -> void:
	holdings = state.get("holdings", {}) if state.get("holdings") is Dictionary else {}
	known_areas.clear()
	for area_name: Variant in state.get("known_areas", []):
		known_areas[str(area_name)] = true
	known_places.clear()
	for id: Variant in state.get("known_places", []):
		known_places[str(id)] = true
	explored = (state.get("explored") as Dictionary).duplicate(true) if state.get("explored") is Dictionary else {}
	trade = (state.get("trade", []) as Array).duplicate(true) if state.get("trade") is Array else []
	guide = (state.get("guide") as Dictionary).duplicate(true) if state.get("guide") is Dictionary else {}
	if not knows_way(_ask):
		_ask = ""
	party.clear()
	party.append_array(here)
	for member: Variant in state.get("party", []):
		if member is Dictionary:
			party.append(member)
	if visible:
		if _how_made_from() != _how_key:
			_rebuild_how()
		if _list_made_from() != _list_key:
			_rebuild_list()
	_well.queue_redraw()


# ---------------------------------------------------------------------------------------------------------------
# What is drawn: the lands, their state, the ways.
# ---------------------------------------------------------------------------------------------------------------

## The lands the plane places, as the world holds them (tests).
func boxes() -> Dictionary:
	var out := {}
	for area_name in positions:
		out[area_name] = Rect2(positions[area_name], sizes[area_name])
	return out


## What the player knows of [param area_name]: "known" (been there, or standing in it), "heard" (a place of it
## told or seen, or a way she knows to it: drawn under fog) or "" (not drawn). A level the plane does not place
## is a land of no drawing: an indoor level is a door (door_of).
func land_state(area_name: String) -> String:
	if not positions.has(area_name):
		return ""
	if area_name == own_area or known_areas.has(area_name):
		return "known"
	if (guide.get("areas", []) as Array).has(area_name):
		return "heard"
	for id: String in known_places:
		if id.begins_with(area_name + "/"):
			return "heard"
	return ""


## Whether [param area_name] is on the map: a land drawn, or an indoor level at its door the player has been to.
func area_shown(area_name: String) -> bool:
	if land_state(area_name) != "":
		return true
	return not door_of(area_name).is_empty() and (area_name == own_area or known_areas.has(area_name)) and (area_name == own_area or area_name not in TEST_LEVELS)


## The plane's first door to the indoor level [param area_name]: {zone, cell, at, via, hidden, closed}; {} for
## none (a land, or a level no way reaches from the plane).
func door_of(area_name: String) -> Dictionary:
	var doors: Dictionary = plane.get("doors", {})
	var at: Variant = doors.get(area_name)
	if at is Array and not (at as Array).is_empty():
		return (at as Array)[0]
	return {}


## Where [param cell] of [param area_name] lies on the plane, or Vector2.INF where the map has no place for it.
func world_cell(area_name: String, cell: Vector2i) -> Vector2:
	if positions.has(area_name):
		return positions[area_name] + Vector2(cell) + Vector2(0.5, 0.5)
	var door := door_of(area_name)
	if not door.is_empty():
		return Vector2(door["at"] as Vector2i) + Vector2(0.5, 0.5)
	return Vector2.INF


## The lands drawn, the known ones last (over the heard).
func drawn_lands() -> Array[String]:
	var heard: Array[String] = []
	var known: Array[String] = []
	for area_name: String in positions:
		match land_state(area_name):
			"heard":
				heard.append(area_name)
			"known":
				known.append(area_name)
	heard.sort()
	known.sort()
	return heard + known


## The ways the map draws: every way but a hidden link's (608: behind a door nobody has found; the map must not
## say where it leads; 589 amended).
func ways_drawn() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if world == null:
		return out
	for way: Dictionary in world.ways:
		if not bool(way.get("hidden", false)):
			out.append(way)
	return out


## A link's mark at its own end, by its built cue (589): "mouth" for a way down, "ring" for a way up, "sealed"
## for a sealed or closed way (dim), "dot" otherwise; "" for an edge way (no mark).
static func end_mark(way: Dictionary) -> String:
	if str(way.get("kind", "")) == "edge":
		return ""
	var cue := str(way.get("cue", "none"))
	if cue == "sealed" or (bool(way.get("closed", false)) and not bool(way.get("hidden", false))):
		return "sealed"
	match cue:
		"down", "mine":
			return "mouth"
		"up":
			return "ring"
	return "dot"


## Whether a place's holding ([faction, strength]) names a holder to draw: none for an unclaimed place
## ("nobody"), which has no faction row to name or colour it.
static func holder_named(held: Variant) -> bool:
	return held is Array and (held as Array).size() >= 1 and str(held[0]) != Factions.NOBODY


func _read_factions() -> void:
	if not FileAccess.file_exists(FACTIONS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FACTIONS_PATH))
	if parsed is Dictionary:
		_factions = parsed


## A faction's shown name and colour (levels/factions.json; lore's names).
func faction_look(id: String) -> Dictionary:
	var row: Dictionary = _factions.get(id, {}) if _factions.get(id) is Dictionary else {}
	return {"name": str(row.get("name", id)), "colour": Color.html(str(row.get("colour", "#b8322a")))}


## [param image] in the well's quiet palette (the mock's): each ground colour part-way to a grey of its own
## brightness in the theme's dim ink, so the grass reads parchment-green and the water stays the lightest blue.
func _quiet(image: Image) -> Image:
	var ink := UiTheme.color("text_dim")
	var width := image.get_width()
	var height := image.get_height()
	for y in height:
		for x in width:
			var c := image.get_pixel(x, y)
			if c.a > 0.0 and c.b > c.r + 0.12 and c.b > c.g:
				image.set_pixel(x, y, Color(c.r * 0.85, c.g * 0.9, c.b * 0.82, c.a))  # Water stays blue (the mock's: a muted blue, never grey).
			elif c.a > 0.0:
				var grey := (c.r + c.g + c.b) / 3.0
				image.set_pixel(x, y, Color(c.r, c.g, c.b, c.a).lerp(Color(ink.r * grey * 1.35, ink.g * grey * 1.35, ink.b * grey * 1.35, c.a), 0.5))
	return image


## The land's picture: its ground, water, woods and walls as the corner map draws a zone, one pixel a cell
## (Minimap.made_for), made when it is first drawn.
func _texture_of(area_name: String) -> Texture2D:
	if _textures.has(area_name):
		return _textures[area_name]
	var level := Level.load_level(area_name)
	var texture: Texture2D = null
	if not level.is_empty():
		var rects: Array[Rect2] = []
		for building: Dictionary in level.get("buildings", []):
			var footprint: Variant = building.get("rect")
			if footprint is Rect2i:
				rects.append(Rect2(footprint))
		_footprints[area_name] = rects
		texture = ImageTexture.create_from_image(_quiet(Minimap.made_for(level)["image"]))
	_textures[area_name] = texture
	return texture


# ---------------------------------------------------------------------------------------------------------------
# The view.
# ---------------------------------------------------------------------------------------------------------------

## Every land and door drawn, as one rectangle in world cells.
func extent() -> Rect2:
	var out := Rect2()
	var first := true
	for area_name: String in drawn_lands():
		var rect := Rect2(positions[area_name], sizes[area_name])
		out = rect if first else out.merge(rect)
		first = false
	if first:
		var here := world_cell(own_area, own_cell if own_cell != Vector2i(-1, -1) else Vector2i.ZERO)
		out = Rect2(here - Vector2(8, 8) if here != Vector2.INF else Vector2.ZERO, Vector2(16, 16))
	return out


## Canvas units a cell takes when [param rect] fills the well to [param fraction].
func fit_zoom(rect: Rect2, fraction := FILL) -> float:
	var room := _well.size
	if room.x <= 0.0 or room.y <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return maxf(view_zoom, 1.0)
	return minf(room.x * fraction / rect.size.x, room.y * fraction / rect.size.y)


## The view put on [param area_name]: its middle in the well's middle, the land filling it. A door's level
## centres on its door.
func centre_on(area_name: String) -> void:
	_look_at(area_name)
	_well.queue_redraw()


func _look_at(area_name: String) -> void:
	if positions.has(area_name):
		var rect := Rect2(positions[area_name], sizes[area_name])
		view_centre = rect.get_center()
		view_zoom = clampf(fit_zoom(rect), _zoom_least(), _zoom_most())
		return
	var at := world_cell(area_name, own_cell if area_name == own_area else Vector2i.ZERO)
	if at != Vector2.INF:
		view_centre = at
	if view_zoom <= 0.0:
		view_zoom = fit_zoom(extent())
		if at == Vector2.INF:
			view_centre = extent().get_center()


## The least a cell may take (all the lands in the well at once) and the most (a land filling the well,
## ZOOM_CLOSEST times over).
func _zoom_least() -> float:
	return fit_zoom(extent(), FILL)


func _zoom_most() -> float:
	return maxf(fit_zoom(Rect2(Vector2.ZERO, Vector2(256, 256))) * ZOOM_CLOSEST, _zoom_least())


## One wheel step (positive in): the zoom about the middle, kept inside what it may be.
func zoom(step: int) -> void:
	view_zoom = clampf(view_zoom * pow(ZOOM_STEP, step), _zoom_least(), _zoom_most())
	if is_equal_approx(view_zoom, _zoom_least()):
		view_centre = extent().get_center()  # All the lands at once: they sit in the middle of the well.
	_keep_inside()
	_well.queue_redraw()


## The view's middle kept over the lands (the plane's whole extent, a little beyond).
func _keep_inside() -> void:
	var rect := extent().grow(maxf(extent().size.x, extent().size.y) * 0.1)
	view_centre = view_centre.clamp(rect.position, rect.end)


## A cell of the plane in the well's own units, and back.
func to_well(at: Vector2) -> Vector2:
	return _well.size * 0.5 + (at - view_centre) * view_zoom


func from_well(at: Vector2) -> Vector2:
	return view_centre + (at - _well.size * 0.5) / maxf(view_zoom, 0.001)


## The land under [param at] (the well's units), "" for none.
func land_at(at: Vector2) -> String:
	var cell := from_well(at)
	for area_name: String in drawn_lands():
		if Rect2(positions[area_name], sizes[area_name]).has_point(cell):
			return area_name
	return ""


# ---------------------------------------------------------------------------------------------------------------
# The well.
# ---------------------------------------------------------------------------------------------------------------

## The well: only draws and reports its input to the panel (a map has no shared part).
class _Well:
	extends Control
	var panel: WorldMapPanel

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _draw() -> void:
		if panel != null:
			panel._draw_well(self)

	func _gui_input(event: InputEvent) -> void:
		if panel != null:
			panel._well_input(event)

	func _get_tooltip(at: Vector2) -> String:
		return panel.well_tooltip(at) if panel != null else ""

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()


func _draw_well(well: Control) -> void:
	if world == null or positions.is_empty() or well.size.x <= 0.0 or well.size.y <= 0.0:
		return  # Before the layout has given the well its size there is nothing to fit.
	if _fit_wanted or view_zoom <= 0.0:
		_fit_wanted = false
		_look_at(own_area)
	var serif := UiTheme.font("serif_bold")
	var sans := UiTheme.font("sans")
	var heading := UiTheme.size("heading")
	var title := UiTheme.size("title")
	var caption := UiTheme.size("caption")
	for area_name: String in drawn_lands():
		var rect := Rect2(to_well(positions[area_name]), sizes[area_name] * view_zoom)
		var picture := _texture_of(area_name)
		if picture != null:
			well.draw_texture_rect(picture, rect, false)
		else:
			well.draw_rect(rect, UiTheme.color("backing"))
		if land_state(area_name) == "heard":
			well.draw_rect(rect, Color(UiTheme.color("backing_deep"), FOG))
		_draw_name(well, serif, str(world.areas[area_name].get("display_name", area_name)), rect.position + Vector2(heading * 0.4, title * 1.1),
			title, land_state(area_name) == "heard")
		if land_state(area_name) == "known":
			_draw_towns(well, area_name, serif, heading)
	_draw_ways(well)
	_draw_doors(well, serif, caption)
	_draw_trade(well)
	_draw_party(well, sans, caption)
	_draw_caravans(well)
	# North, top right.
	var north_at := Vector2(well.size.x - heading * 1.4, heading * 1.4)
	var tip := north_at + Vector2(0, -heading * 0.6)
	well.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(heading * 0.3, heading * 0.9), north_at + Vector2(0, heading * 0.5),
		tip + Vector2(-heading * 0.3, heading * 0.9)]), UiTheme.color("brass_bright"))
	well.draw_string(sans, north_at + Vector2(-caption * 0.3, heading * 1.2), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, caption, UiTheme.color("brass_bright"))


## A name on the ground: its shadow first, the serif over it; dim when only heard of.
func _draw_name(well: Control, font: Font, words: String, at: Vector2, size_units: int, dim: bool) -> void:
	var ink := UiTheme.color("text_dim") if dim else UiTheme.color("text")
	well.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_units, UiTheme.constant("outline"), UiTheme.color("outline"))
	well.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_units, ink)


## The named rooms of a known land (Umbrage's: levels' "rooms": a name and a rect) as its towns: the name at
## the middle, a banner square in its holder's colour where one holds the town's own place.
func _draw_towns(well: Control, area_name: String, font: Font, caption: int) -> void:
	for room: Variant in _rooms_of(area_name):
		var rect: Rect2 = room["rect"]
		for footprint: Rect2 in _footprints.get(area_name, []):
			if rect.encloses(footprint):  # A town's buildings as squares (the mock's), not the corner map's blot.
				var square := Rect2(to_well(positions[area_name] + footprint.position), footprint.size * view_zoom)
				well.draw_rect(square, Color(UiTheme.color("text_dim"), 0.7))
				well.draw_rect(square, UiTheme.color("outline"), false, 2.0)
		var at := to_well(positions[area_name] + rect.get_center())
		var words: String = room["name"]
		var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, caption).x
		var held: Variant = holdings.get("%s/%s" % [area_name, _town_key(area_name)])
		if holder_named(held):
			var side := float(UiTheme.constant("unit")) * 1.5
			well.draw_rect(Rect2(at - Vector2(width * 0.5 + side * 1.6, side * 0.6), Vector2(side, side * 1.4)), faction_look(str(held[0]))["colour"])
		_draw_name(well, font, words, at - Vector2(width * 0.5, 0), caption, false)


## The key of [param area_name]'s town in its places (the first of kind "stockpile"), "" for none.
func _town_key(area_name: String) -> String:
	var places: Dictionary = world.areas.get(area_name, {}).get("places", {})
	for key: String in places:
		if str((places[key] as Dictionary).get("kind", "")) == "stockpile":
			return key
	return ""


## [param area_name]'s named rooms: [{name, rect (in the land's cells)}].
func _rooms_of(area_name: String) -> Array:
	if _rooms_read.has(area_name):
		return _rooms_read[area_name]
	var out: Array = []
	_rooms_read[area_name] = out
	var rooms: Variant = Level.template_config(area_name).get("rooms", {})
	if rooms is Dictionary:
		for key: String in rooms:
			var room: Variant = rooms[key]
			if room is Dictionary and str(room.get("name", "")) != "" and room.get("rect") is Array and (room["rect"] as Array).size() == 4:
				var r: Array = room["rect"]
				out.append({"name": str(room["name"]), "rect": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))})
	return out


func _draw_ways(well: Control) -> void:
	var radius := float(UiTheme.constant("unit")) * 0.9
	for way: Dictionary in ways_drawn():
		var from := str(way.get("from", ""))
		if str(way.get("kind", "")) != "link" or land_state(from) == "" or not positions.has(from):
			continue
		if not positions.has(str(way.get("to", ""))) and not area_shown(str(way.get("to", ""))):
			continue  # A door to a level not been to: no square, no mark of what lies behind it.
		var at := to_well(positions[from] + Vector2(way.get("at", Vector2i.ZERO) as Vector2i) + Vector2(0.5, 0.5))
		_draw_end_mark(well, at, end_mark(way), radius)


func _draw_end_mark(well: Control, at: Vector2, mark: String, radius: float) -> void:
	match mark:
		"mouth":
			well.draw_circle(at, radius * 1.3, UiTheme.color("backing_deep"))
			well.draw_arc(at, radius * 1.3, 0.0, TAU, 32, UiTheme.color("brass"), 2.0, true)
		"ring":
			well.draw_arc(at, radius * 1.3, 0.0, TAU, 32, UiTheme.color("brass"), 2.0, true)
			well.draw_circle(at, radius * 0.5, UiTheme.color("text"))
		"sealed":
			well.draw_circle(at, radius, Color(UiTheme.color("text_dim"), 0.5))
		_:
			well.draw_circle(at, radius, UiTheme.color("brass_bright"))


## An indoor level the player has been to: a square at its door, named.
func _draw_doors(well: Control, font: Font, caption: int) -> void:
	var doors: Dictionary = plane.get("doors", {})
	for area_name: String in doors:
		if positions.has(area_name) or not (area_name == own_area or known_areas.has(area_name)) or (area_name in TEST_LEVELS and area_name != own_area):
			continue
		var door := door_of(area_name)
		if door.is_empty() or (bool(door.get("hidden", false)) and area_name != own_area and not known_areas.has(area_name)):
			continue
		var at := to_well(Vector2(door["at"] as Vector2i) + Vector2(0.5, 0.5))
		var side := float(UiTheme.constant("unit")) * 2.0
		well.draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), UiTheme.color("backing_deep"))
		well.draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), UiTheme.color("brass"), false, 2.0)
		_draw_name(well, font, str(world.areas.get(area_name, {}).get("display_name", area_name)), at + Vector2(side, side * 0.5), caption, false)


## Each trade route a dashed brass way through the lands it crosses (decision 504).
func _draw_trade(well: Control) -> void:
	for route: Dictionary in trade:
		var line := trade_line(route)
		for i in range(1, line.size()):
			well.draw_dashed_line(line[i - 1], line[i], UiTheme.color("brass"), LINE_WIDTH * 0.75, 14.0, true)


func _draw_caravans(well: Control) -> void:
	for route: Dictionary in trade:
		var line := trade_line(route)
		for caravan: Variant in route.get("caravans", []):
			if caravan is Dictionary and line.size() >= 1:
				var hovered: bool = not _hover_caravan.is_empty() and _hover_caravan["route"] == route and _hover_caravan["caravan"] == caravan
				well.draw_circle(point_along(line, float((caravan as Dictionary).get("fraction", 0.0))), float(UiTheme.constant("unit")) * (1.3 if hovered else 1.0),
					UiTheme.color("brass_bright"))
	if not _hover_caravan.is_empty():
		var route: Dictionary = _hover_caravan["route"]
		var caravan: Dictionary = _hover_caravan["caravan"]
		var line := trade_line(route)
		if not line.is_empty():
			var dot := point_along(line, float(caravan.get("fraction", 0.0)))
			_words_box(well, dot, caravan_words(route, caravan))


## The player's arrow in a ring, her party's dots in the party colour with their names.
func _draw_party(well: Control, font: Font, caption: int) -> void:
	var unit := float(UiTheme.constant("unit"))
	for member: Dictionary in party:
		var area_name := str(member.get("area", ""))
		var cell: Variant = member.get("cell")
		var at := world_cell(area_name, cell as Vector2i if cell is Vector2i else Vector2i.ZERO)
		if at == Vector2.INF or not area_shown(area_name):
			continue
		if not cell is Vector2i and positions.has(area_name):
			at = positions[area_name] + sizes[area_name] * 0.5
		var spot := to_well(at)
		var colour := UiTheme.color("party") if str(member.get("kind", "")) == "companion" else UiTheme.color("friend")
		well.draw_circle(spot, unit * 1.5, colour)
		well.draw_arc(spot, unit * 1.5, 0.0, TAU, 24, UiTheme.color("outline"), 2.0, true)
		var words := party_words(member)
		var bold := UiTheme.font("sans_bold")
		var words_size := UiTheme.size("heading")
		var at_left := spot - Vector2(unit * 2.5 + bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size).x, -unit * 0.6)
		well.draw_string_outline(bold, at_left, words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, int(unit), UiTheme.color("outline"))
		well.draw_string(bold, at_left, words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, colour)
	if own_cell == Vector2i(-1, -1):
		return
	var here := world_cell(own_area, own_cell)
	if here == Vector2.INF:
		return
	var middle := to_well(here)
	var direction := Vector2(own_facing)
	if direction == Vector2.ZERO:
		direction = Vector2(0, 1)
	direction = direction.normalized()
	var side := Vector2(-direction.y, direction.x)
	var size_units := unit * 2.4
	well.draw_circle(middle, size_units * 1.25, Color(UiTheme.color("backing_deep"), 0.7))
	well.draw_arc(middle, size_units * 1.25, 0.0, TAU, 32, UiTheme.color("brass_bright"), 2.0, true)
	well.draw_colored_polygon(PackedVector2Array([middle + direction * size_units, middle - direction * size_units * 0.7 + side * size_units * 0.7,
		middle - direction * size_units * 0.3, middle - direction * size_units * 0.7 - side * size_units * 0.7]), UiTheme.color("brass_bright"))


## A box of words beside [param anchor] in the well, the caravan's.
func _words_box(well: Control, anchor: Vector2, words: String) -> void:
	var font := UiTheme.font("sans")
	var caption := UiTheme.size("caption")
	var text_size := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, caption)
	var pad := float(UiTheme.constant("pad")) * 0.5
	var box := Rect2(anchor + Vector2(pad, -text_size.y - pad * 3.0), text_size + Vector2(pad * 2.0, pad * 2.0))
	if box.end.x > well.size.x:
		box.position.x = anchor.x - box.size.x - pad
	if box.position.y < 0.0:
		box.position.y = anchor.y + pad
	well.draw_rect(box, UiTheme.color("backing_deep"))
	well.draw_rect(box, UiTheme.color("brass"), false, 1.0)
	well.draw_string(font, box.position + Vector2(pad, pad + text_size.y * 0.78), words, HORIZONTAL_ALIGNMENT_LEFT, -1, caption, UiTheme.color("text"))


## [param route]'s way in the well: the middles of the lands it crosses that are drawn.
func trade_line(route: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for area: Variant in route.get("areas", []):
		var area_name := str(area)
		if positions.has(area_name) and land_state(area_name) != "":
			out.append(to_well(positions[area_name] + sizes[area_name] * 0.5 + Vector2(0.0, 6.0)))
	return out


## The point [param fraction] of the way along [param line].
static func point_along(line: PackedVector2Array, fraction: float) -> Vector2:
	if line.size() == 1:
		return line[0]
	var total := 0.0
	for i in range(1, line.size()):
		total += line[i - 1].distance_to(line[i])
	var left := clampf(fraction, 0.0, 1.0) * total
	for i in range(1, line.size()):
		var part := line[i - 1].distance_to(line[i])
		if left <= part or i == line.size() - 1:
			return line[i - 1].lerp(line[i], clampf(left / maxf(part, 0.001), 0.0, 1.0))
		left -= part
	return line[-1]


## The caravan whose dot is within CARAVAN_GRIP of [param at] (the well's units), as {route, caravan}; {} for none (515).
func caravan_at(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_away := CARAVAN_GRIP
	for route: Dictionary in trade:
		var line := trade_line(route)
		if line.is_empty():
			continue
		for caravan: Variant in route.get("caravans", []):
			if caravan is Dictionary:
				var away := point_along(line, float((caravan as Dictionary).get("fraction", 0.0))).distance_to(at)
				if away <= best_away:
					best_away = away
					best = {"route": route, "caravan": caravan}
	return best


## What hovering a caravan's dot says (decision 515), from what the wire has: "the wagon from The Wilds, bound
## for The Castle, in The Forest", and ", N days out" when maps sends "days" with the caravan.
func caravan_words(route: Dictionary, caravan: Dictionary) -> String:
	var words := "the wagon from %s, bound for %s" % [_area_words(str(route.get("from_area", ""))), _area_words(str(route.get("to_area", "")))]
	var where := _area_words(str(caravan.get("area", "")))
	if not where.is_empty():
		words += ", in %s" % where
	if caravan.has("days"):
		# Maps' days_left (504 amended): game days still to go, a float.
		var days := float(caravan["days"])
		if days < 0.75:
			words += ", less than a day out"
		else:
			var whole := roundi(days)
			words += ", a day out" if whole == 1 else ", %d days out" % whole
	return words


## An area's display name, or its id when the map has none ("" for "").
func _area_words(area_name: String) -> String:
	if area_name.is_empty() or world == null:
		return area_name
	var area: Variant = world.areas.get(area_name)
	return str(area.get("display_name", area_name)) if area is Dictionary else area_name


## A party member's words on the map (555, ui's side): "Wren, sullen" with her bond's step when it is not the
## plain one (Main.bond_shown), a player's name alone.
static func party_words(member: Dictionary) -> String:
	var mood := str(member.get("mood", ""))
	return "%s, %s" % [member.get("name", ""), mood] if not mood.is_empty() else str(member.get("name", ""))


## The reason her bond's step has, on hover over her dot (555, ui's side).
func well_tooltip(at: Vector2) -> String:
	var unit := float(UiTheme.constant("unit"))
	for member: Dictionary in party:
		var why := str(member.get("why", ""))
		var spot_at := world_cell(str(member.get("area", "")), member["cell"] as Vector2i if member.get("cell") is Vector2i else Vector2i.ZERO)
		if not why.is_empty() and spot_at != Vector2.INF and to_well(spot_at).distance_to(at) <= unit * 2.0:
			return why
	return ""


func _well_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and click.pressed:
		var under := from_well(click.position)
		zoom(1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		if not is_equal_approx(view_zoom, _zoom_least()):
			view_centre += under - from_well(click.position)  # The cell under the cursor stays under it (not at the widest: the lands sit in the middle).
		_keep_inside()
		_well.queue_redraw()
		_well.accept_event()
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_press_at = click.position
			_dragging = true
		else:
			_dragging = false
			if _press_at.distance_to(click.position) <= CLICK_SLOP:
				_well_clicked(click.position)  # Still: a click; moved: the drag.
		_well.accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _dragging:
			view_centre -= motion.relative / maxf(view_zoom, 0.001)
			_keep_inside()
			_well.queue_redraw()
		var dot := caravan_at(motion.position)
		if dot != _hover_caravan:
			_hover_caravan = dot
			_well.queue_redraw()


## A click, not a drag, on the well: the land under it opens its rows in the list.
func _well_clicked(at: Vector2) -> void:
	var land := land_at(at)
	if land.is_empty() or land_state(land) != "known":
		return
	open_land = land
	_ask = ""
	_rebuild_list()
	_scroll_to(land)


# ---------------------------------------------------------------------------------------------------------------
# The keys, and the list.
# ---------------------------------------------------------------------------------------------------------------

## The head's keys: Wheel zoom, Drag pan, Esc or M close, and the guide's mark where there is one (the released words).
func _rebuild_how() -> void:
	_how_key = _how_made_from()
	for child in _how.get_children():
		_how.remove_child(child)
		child.queue_free()
	_how_part(["Wheel"], "zoom")
	_how_part(["Drag"], "pan")
	_how_part(["Esc", "or", Keys.name_of("world_map")], "close")  # The key that opens it (J), not M: M closes it for the zone's map.
	if not guide.is_empty():
		var label := Label.new()
		label.theme_type_variation = &"Caption"
		label.text = "a marked place: ask %s to lead you there" % str(guide.get("companion", ""))
		_how.add_child(label)


func _how_part(keys: Array, words: String) -> void:
	var group := HBoxContainer.new()
	group.theme_type_variation = &"Strip"
	for key: Variant in keys:
		if str(key) == "or":
			var join := Label.new()
			join.theme_type_variation = &"KeyJoin"
			join.text = "or"
			group.add_child(join)
		else:
			var cap := UiKeyCap.new()
			cap.set_key(str(key))
			group.add_child(cap)
	var label := Label.new()
	label.theme_type_variation = &"Caption"
	label.text = words
	group.add_child(label)
	_how.add_child(group)


## [param area_name]'s places reached, in voice's words: "7 of 23 places found"; "" when the area has none
## to find (or none told).
func found_words(area_name: String) -> String:
	var count: Variant = explored.get(area_name)
	if not count is Array or (count as Array).size() < 2 or int(count[1]) <= 0:
		return ""
	return "%d of %d places found" % [int(count[0]), int(count[1])]


## The share of [param area_name]'s places reached (0 to 1), -1 where it has none to find.
func found_share(area_name: String) -> float:
	var count: Variant = explored.get(area_name)
	if not count is Array or (count as Array).size() < 2 or int(count[1]) <= 0:
		return -1.0
	return clampf(float(count[0]) / float(count[1]), 0.0, 1.0)


## The lands the list names: the player's own first, then the known, then those only heard of.
func list_lands() -> Array[String]:
	var out: Array[String] = []
	if land_state(own_area) == "known" or not door_of(own_area).is_empty():
		out.append(own_area)
	var known: Array[String] = []
	var heard: Array[String] = []
	for area_name: String in positions:
		if area_name == own_area:
			continue
		match land_state(area_name):
			"known":
				known.append(area_name)
			"heard":
				if knows_way(area_name):
					heard.append(area_name)  # On the map under fog only, unless she can lead there: then it has its row to ask from.
	known.sort_custom(func(a: String, b: String) -> bool: return _area_words(a) < _area_words(b))
	heard.sort_custom(func(a: String, b: String) -> bool: return _area_words(a) < _area_words(b))
	return out + known + heard


## The places of [param area_name] a row is for: those a player finds (Level.EXPLORE_KINDS: a refuge, a working,
## a fishing hole...) that they have found or been told of, or she knows the way to; each {id, name, found}.
func place_rows(area_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var places: Dictionary = world.areas.get(area_name, {}).get("places", {}) if world != null else {}
	for key: String in places:
		var place: Dictionary = places[key]
		var id := "%s/%s" % [area_name, key]
		var found := known_places.has(id)
		if bool(place.get("explore", false)):
			if not found and not knows_way(id):
				continue
		elif not knows_way(id):
			continue  # A stall or a store has a row only where she knows the way to it; it is no place to find, so no count.
		
		out.append({"id": id, "name": str(place.get("name", key)), "found": found})
	return out


## The towns of [param area_name] the client has been told: [{id, name}].
func town_rows(area_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in towns:
		if id.begins_with(area_name + "/"):
			var rooms := _rooms_of(area_name)
			out.append({"id": id, "name": str(rooms[0]["name"]) if not rooms.is_empty() else place_words(id)})
	return out


func _rebuild_list() -> void:
	if world == null:
		return
	_list_key = _list_made_from()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_blocks.clear()
	_ask_box = null
	var opened := open_land if not open_land.is_empty() else own_area
	for area_name: String in list_lands():
		var block := VBoxContainer.new()
		block.theme_type_variation = &"Stack"
		_list.add_child(block)
		_blocks[area_name] = block
		_fill_block(block, area_name, area_name == opened)
	if not _ask.is_empty() and _ask_box == null:
		_ask = ""  # An ask is never held with no box to answer: Enter would send it and Esc be swallowed unseen.
		_list_key = _list_made_from()


func _fill_block(block: VBoxContainer, area_name: String, is_open: bool) -> void:
	var heard := land_state(area_name) == "heard"
	var head := HBoxContainer.new()
	head.theme_type_variation = &"Strip"
	block.add_child(head)
	var name_label := _clickable(&"Title", _area_words(area_name), func() -> void: _land_clicked(area_name))
	head.add_child(name_label)
	if knows_way(area_name):
		head.add_child(_GuideMark.new(knows_words(str(guide.get("companion", "")))))
	if _ask == area_name:
		_ask_under(block)
	if heard:
		return
	var share := found_share(area_name)
	if share >= 0.0:
		var found := Label.new()
		found.theme_type_variation = &"Caption"
		found.text = found_words(area_name)
		block.add_child(found)
		block.add_child(_FoundBar.new(share))
	if not is_open:
		return
	for town: Dictionary in town_rows(area_name):
		block.add_child(_clickable(&"Note", str(town["name"]), func() -> void: town_clicked.emit(str(town["id"]))))
	for row: Dictionary in place_rows(area_name):
		var id := str(row["id"])
		var line := HBoxContainer.new()
		line.theme_type_variation = &"Strip"
		line.add_child(_FoundDot.new(bool(row["found"])))
		line.add_child(_clickable(&"Note", _row_words(id, str(row["name"])), func() -> void: _place_clicked(id)))
		if knows_way(id):
			line.add_child(_GuideMark.new(knows_words(str(guide.get("companion", "")))))
		block.add_child(line)
		if _ask == id:
			_ask_under(block)
	var note := str(notes.get(area_name, ""))
	if not note.is_empty():
		var dim := Label.new()
		dim.theme_type_variation = &"Caption"
		dim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dim.text = note
		block.add_child(dim)


## A place's words in its row: its name, the holder after it where one holds it, "> " where the player stands,
## and where she leads the player the words that say so.
func _row_words(id: String, words: String) -> String:
	var held: Variant = holdings.get(id)
	if holder_named(held):
		words += ", %s" % str(faction_look(str(held[0]))["name"])
	var area_name := id.get_slice("/", 0)
	var place: Dictionary = world.areas.get(area_name, {}).get("places", {}).get(id.get_slice("/", 1), {}) if world != null else {}
	if area_name == own_area and own_cell != Vector2i(-1, -1) and not place.is_empty():
		var cell: Vector2i = place.get("cell", Vector2i(-1000, -1000))
		var radius := maxi(int(place.get("radius", 1)), 1)
		if Vector2(own_cell - cell).length_squared() <= radius * radius:
			words = "> " + words
	if id == str(led.get("to", "")) and not str(led.get("by", "")).is_empty():
		words = leads_words(str(led["by"]))
	return words


## A line of words that takes a click: a label with the type [param variation].
func _clickable(variation: StringName, words: String, pressed: Callable) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			label.accept_event()
			pressed.call())
	return label


## The player's click on a land's name: its rows open (or shut, if open) and the well centres on it; where she
## knows the way to the land, the ask stands under it.
func _land_clicked(area_name: String) -> void:
	var opened := open_land if not open_land.is_empty() else own_area
	open_land = "" if opened == area_name and area_name != own_area else area_name
	if land_state(area_name) == "known":
		centre_on(area_name)
	_ask = area_name if knows_way(area_name) else ""
	_rebuild_list()


## A click on a place's row: the well centres on it, and where she knows the way the ask stands under it.
func _place_clicked(id: String) -> void:
	var area_name := id.get_slice("/", 0)
	var place: Dictionary = world.areas.get(area_name, {}).get("places", {}).get(id.get_slice("/", 1), {}) if world != null else {}
	if not place.is_empty() and positions.has(area_name):
		view_centre = positions[area_name] + Vector2(place.get("cell", Vector2i.ZERO) as Vector2i)
		_keep_inside()
		_well.queue_redraw()
	_ask = id if knows_way(id) else ""
	_rebuild_list()


## The ask's box under its row, in the tooltip's ink: "ask Rhea to lead you there" with Enter (yes) and Esc (no)
## as caps, a click on it the same as Enter.
func _ask_under(block: VBoxContainer) -> void:
	var box := PanelContainer.new()
	box.theme_type_variation = &"TooltipPanel"
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.theme_type_variation = &"Stack"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(column)
	var words := Label.new()
	words.theme_type_variation = &"TooltipLabel"
	words.text = ask_question(str(guide.get("companion", "")))
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(words)
	var keys := HBoxContainer.new()
	keys.theme_type_variation = &"Strip"
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair: Array in [["Enter", "yes"], ["Esc", "no"]]:
		var cap := UiKeyCap.new()
		cap.set_key(str(pair[0]))
		keys.add_child(cap)
		var label := Label.new()
		label.theme_type_variation = &"TooltipLabel"
		label.text = str(pair[1])
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keys.add_child(label)
	column.add_child(keys)
	box.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			box.accept_event()
			confirm_ask())
	block.add_child(box)
	_ask_box = box


## Brings [param area_name]'s block into view in the list.
func _scroll_to(area_name: String) -> void:
	if not _blocks.has(area_name):
		return
	await get_tree().process_frame
	if is_inside_tree() and _blocks.has(area_name) and is_instance_valid(_blocks[area_name]):
		_scroll.ensure_control_visible(_blocks[area_name])


## The guide's mark after a row she knows the way to (551): a small dot in the friend's colour, hover: "Wren knows
## the way".
class _GuideMark:
	extends Control

	func _init(hover: String) -> void:
		tooltip_text = hover
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2.ONE * float(UiTheme.constant("mark"))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_circle(size * 0.5, size.x * 0.18, UiTheme.color("friend"))


## A place's row's lead: a lit brass dot where it is found, a ring where she has only said so.
class _FoundDot:
	extends Control
	var found := false

	func _init(is_found: bool) -> void:
		found = is_found
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ONE * float(UiTheme.constant("mark"))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		if found:
			draw_circle(size * 0.5, size.x * 0.2, UiTheme.color("brass_bright"))
		else:
			draw_arc(size * 0.5, size.x * 0.2, 0.0, TAU, 24, UiTheme.color("text_dim"), 2.0, true)


## The places found under a land's name, as a bar (her card's bars are drawn the same: the track, a fill, a rim).
class _FoundBar:
	extends Control
	var share := 0.0

	func _init(of: float) -> void:
		share = of
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, float(UiTheme.constant("unit")))
		size_flags_horizontal = Control.SIZE_FILL

	func _draw() -> void:
		var whole := Rect2(Vector2.ZERO, size)
		draw_rect(whole, UiTheme.color("backing_deep"))
		if share > 0.0:
			draw_rect(Rect2(whole.position + Vector2.ONE, Vector2(maxf(size.x - 2.0, 0.0) * share, maxf(size.y - 2.0, 0.0))), UiTheme.color("brass"))
		draw_rect(whole, UiTheme.color("edge"), false, 1.0)


# ---------------------------------------------------------------------------------------------------------------
# The guide's ask (551).
# ---------------------------------------------------------------------------------------------------------------

## Enter or Esc while the ask stands: the ask goes, or goes away (551).
func _input(event: InputEvent) -> void:
	if not visible or _ask.is_empty():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		confirm_ask()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ESCAPE:
		_ask = ""
		_rebuild_list()
		get_viewport().set_input_as_handled()


## Whether the companion knows the way to [param id], a place id or an area name (world_state "guide", companions' 551).
func knows_way(id: String) -> bool:
	if id.is_empty() or guide.is_empty():
		return false
	return (guide.get("places", []) as Array).has(id) or (guide.get("areas", []) as Array).has(id)


## The ask's yes: guide_asked with the place, the box gone (Main sends the command and closes the map).
func confirm_ask() -> void:
	if _ask.is_empty():
		return
	var to := _ask
	_ask = ""
	_rebuild_list()
	guide_asked.emit(to)


## The ask opened under [param id] when she knows the way there (tests, --test-show=guide_map).
func show_ask(id: String) -> void:
	_ask = id if knows_way(id) else ""
	var area_name := id.get_slice("/", 0)
	if _ask != "" and id.contains("/") and positions.has(area_name):
		open_land = area_name  # Its row is under its land's name: that land open.
	if visible:
		_rebuild_list()  # An ask with no row to stand under is dropped there.


## The place or area the ask stands under, "" for none.
func ask_pending() -> String:
	return _ask


static func knows_words(name: String) -> String:
	return "%s knows the way" % name


## The ask's words as the box shows them, and as released with its keys after them.
static func ask_question(name: String) -> String:
	return "ask %s to lead you there" % name


static func ask_words(name: String) -> String:
	return "%s   (Enter: yes, Esc: no)" % ask_question(name)


## A row's words while she leads the player there.
static func leads_words(name: String) -> String:
	return "> %s leads you here" % name


## The shown name of [param id]: a place's name for "<area>/<key>", an area's display name for an area, the id
## itself for anything else, "" for "". Builds the graph if need be.
func place_words(id: String) -> String:
	if id.is_empty():
		return ""
	_ensure_world()
	var area_name := id.get_slice("/", 0)
	var area: Variant = world.areas.get(area_name)
	if not area is Dictionary:
		return id
	if not id.contains("/"):
		return str(area.get("display_name", id))
	var key := id.get_slice("/", 1)
	var places: Variant = (area as Dictionary).get("places", {})
	var place: Variant = places.get(key) if places is Dictionary else null
	return str(place.get("name", key)) if place is Dictionary else key
