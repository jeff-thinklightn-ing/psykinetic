class_name Level
extends RefCounted
## A level is a folder, levels/<name>/, of:
##
##   layout.png   the map, in double resolution (as Terrain's ASCII maps
##                are): the pixel at (2x, 2y) is cell (x, y); the pixel at
##                (2x + 1, 2y) the edge east of it, (2x, 2y + 1) the edge
##                south of it; (odd, odd) pixels are corners and ignored.
##                Each pixel is a colour from the legend (docs/levels.md).
##   height.png   optional, the same size: a cell pixel's grey is its height,
##                level n = grey n * 40 (0..240), 0..6 levels.
##   level.json   name; legend overrides; the entities' names and props by
##                tile (a monster's facing and idling too); the start order;
##                named spawn points; level links; neighbours (the level
##                across each map edge); places (held by factions);
##                buildings (footprints walked into, roofed).
##
## A cell pixel is ground (stone, grass, dirt), fire, water, a stair, void
## (also any pixel more than half transparent), or a marker: a player start,
## a monster spawn by type, a crate, a boulder, a cart, a chest, a torch, a
## level link; a marker's cell is ground of the kind most of its neighbours are.
## An edge pixel is a wall or a door, or open: a wall pixel between two
## walkable cells is a thin wall on that edge, and an edge between a
## walkable cell and void is a wall whatever its pixel says (the outer
## wall), so a map may draw its outline in wall pixels or leave it out; a
## wall or door pixel on a cell position is void. (These are Terrain's
## ASCII rules, pixel for character.) Water is not walkable, but it is
## no wall: nothing is built along it, and sight passes over it. Tall
## grass (decision 508) is grass ground that hides who stands in it
## (World.cover_at), slows a step and is trampled flat (terrain
## "tall_grass"); a building over it takes it away. Wet ground (decision 1004)
## is grass ground to the sim and drawn as a marsh (terrain "wet"). A slope (decision 513)
## is a stair outdoors, drawn as a ramp of ground (in terrain "stairs", and
## "slopes" for the look); a rock is no floor, walled round like void (it
## stops a step and sight) but drawn as rock, not a tree (terrain "rocks").
## A height step with neither a stair nor a slope is a cliff.
##
## load() reads a level into {name, terrain, entities, starts, spawn_points,
## links, neighbours, places, buildings, regenerate (decision 465), centre, size (in cells), warnings}; terrain is what World.load_terrain and the
## views take: floor, fire, edges (as Terrain.parse), and kinds (cell ->
## "stone" | "grass" | "dirt"), water, heights (cell -> 1..6; 0 is left
## out), stairs (cell -> the direction it climbs), torches, buildings (as
## level["buildings"], for the views).

const DIR := "res://levels/"
## Where every outdoor level lies on one world, and the landmarks seen far
## off (decision 650, world_plane).
const WORLD_PLANE := "res://levels/world_plane.json"
## Levels edited in the running game (builder mode) are saved here, and a
## level here wins over the same level in DIR: an exported server's res://
## is its read-only pck. Tests point it elsewhere.
const OVERLAY := "user://levels/"
static var overlay_dir := OVERLAY
const DEFAULT_MAP := "test_room"
## Levels taken out of the game (666, dungeon's side; release: the box's
## state is moved in code, never by hand): name -> [the zone, the cell] a
## player saved there lands at. An overlay copy of one is ignored, and the
## snapshot's state for it dropped (Main._boot, each with a count-only line).
const RETIRED: Dictionary[String, Array] = {"barrow_lair": ["barrow_deep", Vector2i(49, 2)]}
## Levels held back till their package lands (820; Jeff's rule, 2026-11-06:
## "these additions go in as packages", a place never before what it leads
## to): name -> [the zone, the cell] a player saved there lands at, as
## RETIRED's. A shelved level stays on disk and loads in tests, but names()
## leaves it out, so the world never opens it (no zone, no place, no found
## reward), and the lands' makers lay no mouth for it (make_forest's LAIRS,
## make_foothills' GREY_DEN: no link, footprint, pad, bones or lane). Its
## package's landing takes it out of here and lays its land again.
const SHELVED: Dictionary[String, Array] = {
	"boar_lair": ["forest", Vector2i(124, 175)],  # The boar king's (780 amended (12)).
	"umbrage_smithy": ["wilds", Vector2i(215, 200)],  # Umbrage's smithy inside (811 amended (2)), till its package's switch-on.
}
## Levels made again on a new grid (decision 756: layout A's step 3, the
## hills rebuilt bigger), each with the decision that remade it: a server's
## state saved on the old grid is moved once, in code (Main._move_off_remade):
## its players to the level's own arrival, its zone's saved section, its
## generation and its herds dropped (laid and seeded again from the level).
## A new remake of one bumps its number.
## A dirt track this many cells long or more is a safe path (safe_paths).
const TRACK_RUN := 40
const REMADE: Dictionary[String, int] = {"hills": 756, "forest": 760}
## Grey per height level in height.png.
const GREY_PER_LEVEL := 40
const MAX_HEIGHT := 6

const MONSTER := "res://sim/monster.gd"
## A wild kind's (Animal, decision 315).
const ANIMAL := "res://sim/animal.gd"
const PUSHABLE := "res://sim/pushable.gd"
const CHEST := "res://sim/chest.gd"
const CARGO := "res://sim/cargo.gd"
const SEAM_SCRIPT := "res://sim/seam.gd"

## The default legend: a meaning per colour (hex, RGB). level.json "legend"
## overrides or adds ({"wall": "#402a20", "monster_wraith": "#c0c0ff"}).
const LEGEND := {
	"void": "#000000",
	"stone": "#9a9a9a",
	"grass": "#4f9a3c",
	"dirt": "#8a6440",
	"water": "#2f6fd0",
	"ford": "#6fa8e0",
	"tall_grass": "#a8c850",
	"wet": "#4f7a64",
	"slope": "#c8b878",
	"rock": "#6e6a64",
	"fire": "#ff6a00",
	"wall": "#3c2a22",
	"door": "#c88a3c",
	"stair": "#e8d44a",
	"start": "#00ffff",
	"monster_imp": "#ff3030",
	"monster_brute": "#a00000",
	"monster_sneak": "#ff80a0",
	"crate": "#f0b070",
	"boulder": "#5a5a78",
	"cart": "#7a3cb4",
	"chest": "#8c4a1c",
	"seam": "#b87333",
	"torch": "#ffe000",
	"lantern": "#fff0b0",
	"lamp_cold": "#40e0d0",
	"link": "#ff00ff",
}
const GROUNDS: Array[String] = ["stone", "grass", "dirt"]
const MARKERS: Array[String] = ["start", "crate", "boulder", "cart", "chest", "seam", "torch", "lantern", "lamp_cold", "link"]
## level.json "north": which way in layout.png is north.
## Map edges a level can have a neighbour across (level.json "neighbours"),
## each the way off the map it is.
const SIDES := {"north": Vector2i(0, -1), "east": Vector2i(1, 0), "south": Vector2i(0, 1), "west": Vector2i(-1, 0)}
const OPPOSITE := {"north": "south", "east": "west", "south": "north", "west": "east"}
## What a place (level.json "places", Holdings) can be.
const PLACE_KINDS: Array[String] = ["camp", "keep", "farm", "gate", "mine", "stockpile", "temple", "healers_hut",
	"woodlot", "hunting_ground", "quarry", "fishing", "fort", "refuge", "stall", "rest", "workings", "post", "tavern", "fire",
	"trader", "captive", "lair", "perch", "smithy", "other"]
## A place's own cells and rect, kept on Level's place dict when given and
## well-formed (771/772/774, buildings' side; environment's 782 lights read
## "brazier" and "lamp"): key -> "cell" (a Vector2i), "rect" (a Rect2i) or
## "cells" (an Array of Vector2i).
## "square" (TASK 98, npc's): a stockpile's square laid apart from its store (Main._laid_square).
const PLACE_SHAPES := {"brazier": "cell", "lamp": "cell", "hearth": "cell", "rect": "rect", "seats": "cells", "bed": "cell", "facing": "cell", "den": "cell", "watch": "cells",
	"square": "rect"}
## What a camp is (793, maps' side; sound's fires read it): a camp place's "mix".
const CAMP_MIXES: Array[String] = ["bandit", "trader", "mixed"]
## Where a refuge (decision 613 amended: where a sought newcomer is found,
## one place a story, its key the story's tag) is: the where-word economy
## and npc say it by.
const REFUGE_WHERE: Array[String] = ["wilds", "hills", "forest", "woods", "castle_dungeon"]
## The buildings that make a place of their own where they stand
## (building_places, decision 372): where the fallen come back.
const BUILDING_PLACES := {"building.temple": "temple", "building.healers_hut": "healers_hut", "building.turf_house": "healers_hut"}
## A place's radius when level.json gives none, in cells.
const PLACE_RADIUS := 8
## A spot's uses and poses (spots_from): what its resident is doing, and how it is there.
const SPOT_USES: Array[String] = ["work", "square", "fire", "well", "inn", "temple", "talk"]
const SPOT_POSES: Array[String] = ["stand", "sit", "lean"]
## The place kinds out in the lands a player is rewarded for reaching when
## they have a name of their own (decision 804, maps' side: Wayfaring): a
## refuge, a rest, a working, a fort, a work site in the wild. A place's
## "explore": true or false says otherwise for it alone.
const EXPLORE_KINDS: Array[String] = ["refuge", "rest", "workings", "fort", "woodlot", "hunting_ground", "fishing", "quarry", "mine"]
## Of those, the landmarks: reaching one is a banner, not only a float.
## A place's "shown" is the name its gain shows ("the shieling" for "a
## shieling high on the hill"), else its name.
const EXPLORE_LANDMARKS: Array[String] = ["fort", "workings"]
const NORTHS := {"up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}
## The buildings level.json "buildings" may name (art-kit's building.*
## slots, drawn over the footprint: roof, floor, trim), each its footprint
## in cells, across by deep as it faces north or south (the other way round
## facing east or west). The footprint is the inside; its walls and door
## are the map's own edges on its outline (decision 265).
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const BUILDINGS := {
	"building.bar_counter": Vector2i(3, 1),  # The Mughouse's (811 amended, art-kit's): the taverner's counter.
	"building.broken_table": Vector2i(2, 1),
	"building.burial_table": Vector2i(3, 2),
	"building.cairn": Vector2i(2, 2),
	"building.chopping_block": Vector2i(1, 1),
	"building.crypt_pillar": Vector2i(2, 2),
	"building.dark_pillar": Vector2i(1, 1),
	"building.dwarven_forge": Vector2i(6, 3),
	"building.fallen_column": Vector2i(2, 1),
	"building.field": Vector2i(4, 4),
	"building.fold": Vector2i(6, 6),
	"building.grave": Vector2i(1, 2),
	"building.great_tree": Vector2i(3, 3),
	"building.grindstone": Vector2i(1, 1),  # Umbrage's smithy (811 amended (2), art-kit's): the grindstone.
	"building.hall_chair": Vector2i(1, 1),
	"building.hatch_sealed": Vector2i(1, 1),
	"building.healers_hut": Vector2i(3, 3),
	"building.house": Vector2i(4, 6),
	"building.hunters_blind": Vector2i(2, 2),
	"building.hut": Vector2i(3, 3),
	"building.lean_to": Vector2i(3, 2),
	"building.market_stall": Vector2i(2, 1),
	"building.milestone": Vector2i(1, 1),
	"building.mound": Vector2i(12, 12),
	"building.quench_trough": Vector2i(1, 1),  # Umbrage's smithy (811 amended (2)): the quench trough.
	"building.robbers_dig": Vector2i(2, 2),
	"building.round_table": Vector2i(3, 3),
	"building.rubble_heap": Vector2i(1, 1),
	"building.sarcophagus": Vector2i(1, 2),
	"building.set_cold_forge": Vector2i(2, 1),  # castle_halls' cold forge (806 (c), art-kit's c7539ec7): its back to the wall.
	"building.set_windlass": Vector2i(2, 1),  # Hollowfell's windlass over an old shaft (790 amended (3); art-kit 4bc722a8).
	"building.shed": Vector2i(2, 3),
	"building.smith_bench": Vector2i(2, 1),  # Umbrage's smithy (811 amended (2)): the smith's bench, its back to the wall.
	"building.smithy_forge": Vector2i(2, 1),  # Umbrage's smithy (811 amended (2)): the forge, its back to the wall.
	"building.standing_stone": Vector2i(1, 1),
	"building.tap_rack": Vector2i(2, 1),  # The Mughouse's (811 amended): its tap rack.
	"building.tavern_table": Vector2i(2, 2),  # The Mughouse's (811 amended): its tables.
	"building.temple": Vector2i(4, 6),
	"building.temple_altar": Vector2i(2, 1),  # Umbrage's chapel (734 amended (8)): its altar, its back to the east wall.
	"building.throne": Vector2i(1, 1),
	"building.tower_ruin": Vector2i(3, 3),
	"building.turf_house": Vector2i(7, 5),
	"building.wayside_shrine": Vector2i(1, 1),
	"building.waystone": Vector2i(1, 1),
	"building.weapon_rack": Vector2i(2, 1),
	"building.well": Vector2i(1, 1),
	"building.woodpile": Vector2i(1, 1),
	"prop.anvil": Vector2i(1, 1),  # Umbrage's smithy (811 amended (2)): the anvil on its block, the smith beside it.
	"tree.clawed": Vector2i(1, 1),
	"tree.great_oak": Vector2i(4, 4),
}
## The buildings whose footprint is a plot round a smaller inside (718: the
## healer's turf house, its earth bank heaped round it): slot -> the ring's
## width in cells. Its one block (its inside, walled on its outline as any
## building's) is the footprint less the ring; the ring is out of the floor
## and solid (as a SOLID building's cells, decision 550) but for the
## approach, the cell before its door (its "front", where its place is).
const BANKED := {"building.turf_house": 1}
## The buildings whose own mesh is their walls (718: the turf house's oval
## wall in quarters): the sim keeps square wall edges on their inside's
## outline, as any building's, and the client draws none of them.
const ART_WALLED: Array[String] = ["building.turf_house"]
## The cells a building's furnishings take, out of the floor and solid
## (718): slot -> cells in its own frame (art-kit's: x across, east when it
## faces south; y to its front; (0, 0) its inside's middle cell): the turf house's hearth (the pot on its
## tripod) and its bed, two cells along x; its shelf hangs on the wall and
## takes none.
const FURNISHED := {"building.turf_house": [Vector2i(2, 0), Vector2i(-2, -1), Vector2i(-1, -1)]}
## A furnishing that stands inside a building of a kind listed (734 amended
## (8): Umbrage's chapel's altar): slot -> the kinds; all its cells on that
## building's floor, listed after it, clear of any other building or
## furnishing. Elsewhere, and anywhere for any other slot, a building stands
## clear of the others.
const STANDS_INSIDE := {"building.temple_altar": ["temple"]}
## The turf house's bed among them (FURNISHED's second and third, its head
## the first of the two: art-kit's socket turned head -x).
const FURNISHED_BED := {"building.turf_house": [1, 2]}
## The dwellings' beds (751, buildings' side; Jeff: townsfolk don't sleep on the
## ground): slot or kind -> [the bed's prop slot, how many in a small one,
## how many in a large]. A slot building's only while it has no use (a
## house that is a forge sleeps nobody). As many as fit (beds_in): a 3 x 3
## hut keeps its two-wide ways with one.
const BEDS := {"building.hut": ["prop.bed_straw", 2, 2], "building.house": ["prop.bed", 3, 3],
	"hut": ["prop.bed_straw", 2, 2], "round_hut": ["prop.bed_straw", 2, 2], "cottage": ["prop.bed", 2, 3],
	"house": ["prop.bed", 3, 3], "house_leanto": ["prop.bed", 3, 4], "house_wing": ["prop.bed", 3, 4],
	"l_house": ["prop.bed", 4, 4], "two_storey": ["prop.bed", 4, 4], "longhouse": ["prop.bed_straw", 6, 8],
	"inn": ["prop.bed", 6, 8]}
## The slots drawn in their land's look (718): level.json's "land", else
## the level's name -> the variant; a land not named here is 1.
const LAND_VARIANTS := {"building.turf_house": {"wilds": 1, "forest": 2}}
## The buildings that stand on water, not floor: no inside, no walls (a
## well: its water is what stops walkers, and sight passes over it).
const ON_WATER: Array[String] = ["building.well"]
## The buildings on floor with no inside (decision 452): open to the sky,
## nothing roofed, walked into as ground. Their outline's walls are a fence
## (the slot's own mesh draws it): they stop walkers, not sight, and are
## not drawn as walls; a gap in it is an open edge. The feast hall's chairs
## and the draugr's throne (580 step 3) are walked onto too: a seat is a
## floor cell with a piece on it, no wall round it; so is the dark tower's
## sealed hatch (659 amended), laid over the mine's sealed link.
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const OPEN_AIR: Array[String] = [
	"building.field",
	"building.fold",
	"building.hall_chair",
	"building.hatch_sealed",
	"building.throne",
]
## Words cut in a stone's face (decision 800): a building entry's "carved"
## (voice's words, maps' row: a milestone's or a waystone's name) up to
## CARVED_MAX letters, and its "arrow", one of CARVED_ARROWS, on the side of
## someone reading the stone's front. The client draws them (ArtKit.carve)
## where the slot has a panel for them; the sim only carries them.
const CARVED_MAX := 24
const CARVED_ARROWS: Array[String] = ["left", "right", "up"]
## The placed pieces with no walls of their own that stand taller than a
## player's middle (about 1.5 m, by art-kit's drawn heights): on the line
## from the camera to the player they fade as trees do (623 amended (2):
## the low camera nearer and flatter, Rolf's stall hid the player whole).
## Buildings' list; the low ones (a woodpile, a table, a chair) stay. Indoors
## and below ground only (Jeff, 2026-11-06: "basic landmarks such as the
## barrows and signs shouldnt go transparent just because you walk near
## them"): outdoors no landmark fades (the mound, the waystone, the
## standing stone, the cairn, the well, a stall, the great trees, the
## ruined tower); the camera turns instead (801), and while it cannot the
## player's rim shows through (Client3D.SEEN_OUTLINE).
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const FADES_ON_LINE: Array[String] = [
	"building.crypt_pillar",
	"building.dark_pillar",
	"building.dwarven_forge",
	"building.throne",
	"building.weapon_rack",
]
## A herder's fold (640), and how far from its holding's place cell it may
## stand (fold_near).
const FOLD := "building.fold"
const FOLD_REACH := 6
## The buildings that are solid (decision 550): no inside and no floor but
## their door, the front row's middle cell (a barrow's mound: its link is
## there). Their other cells are taken out of the floor (nobody walks onto
## them, routes go round) and listed in terrain "solid", which stops sight
## as a wall does; their outline has no walls (the slot's mesh is the
## mound), none expected.
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const SOLID: Array[String] = [
	"building.bar_counter",
	"building.broken_table",
	"building.burial_table",
	"building.cairn",
	"building.chopping_block",
	"building.crypt_pillar",
	"building.dark_pillar",
	"building.dwarven_forge",
	"building.fallen_column",
	"building.grave",
	"building.great_tree",
	"building.grindstone",
	"building.hunters_blind",
	"building.lean_to",
	"building.market_stall",
	"building.milestone",
	"building.mound",
	"building.quench_trough",
	"building.robbers_dig",
	"building.round_table",
	"building.rubble_heap",
	"building.sarcophagus",
	"building.set_cold_forge",
	"building.set_windlass",
	"building.smith_bench",
	"building.smithy_forge",
	"building.standing_stone",
	"building.tap_rack",
	"building.tavern_table",
	"building.temple_altar",
	"building.tower_ruin",
	"building.wayside_shrine",
	"building.waystone",
	"building.weapon_rack",
	"building.woodpile",
	"prop.anvil",
	"tree.clawed",
	"tree.great_oak",
]

## 925: the SOLID buildings a sound passes over, with nothing solid between
## a standing person's waist and head: hearing (World.has_hearing_line,
## Sfx.hearing alone) takes their cells, laid as terrain "heard_over", as
## open; sight, walking and monsters' hearing do not. Sound's first cut, for
## buildings to correct: each SOLID slot art-kit draws 1.35 m high or lower
## (art/kit/slots.json "size"'s height; the bar counter 1.31 the tallest),
## and the market stall (2.4 m by its canopy, open on posts above its
## waist-high counter). A BANKED or FURNISHED building's cells stay as
## they are. sound_kit_test holds it to art-kit's heights.
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const HEARD_OVER: Array[String] = [
	"building.bar_counter",
	"building.broken_table",
	"building.burial_table",
	"building.chopping_block",
	"building.fallen_column",
	"building.grave",
	"building.grindstone",
	"building.market_stall",
	"building.milestone",
	"building.quench_trough",
	"building.robbers_dig",
	"building.round_table",
	"building.rubble_heap",
	"building.sarcophagus",
	"building.set_windlass",
	"building.smith_bench",
	"building.tavern_table",
	"building.temple_altar",
	"building.woodpile",
	"prop.anvil",
]
## The height (m) at or under which art-kit's drawn SOLID piece is heard over
## (925), and the taller ones heard over all the same.
const HEARD_OVER_HEIGHT := 1.35
const HEARD_OVER_TALL: Array[String] = ["building.market_stall"]
## The solid buildings with no door (decision 567: the wilds' landmarks; 566
## amended: the work props, a chopping block and a woodpile a body stands
## beside; 600: the Old Tower's broken tower and fallen stone; 580 step 3: the
## crypt's burial table and pillars, the rock blocks they were; 613 amended:
## the Dwarven Halls' great forge the smith stands before and the goblins'
## weapon rack, so no fight stands a body in the blades; 659 amended: the
## dark tower's pillar; 736: Umbrage's weapon stall, its seller behind it; 778: the
## hills' roadside sights and stories, a grave, a shrine, a milestone, a hunter's blind and
## a lean-to; 811 amended: the Mughouse's counter, tap rack and tables, the
## taverner behind the counter; 806 amended (3): the crypt's sarcophagi and the
## robbers' dig into a tomb's floor; 806 (c): castle_halls' cold forge; 811 amended (2): Umbrage's
## smithy's forge, anvil, quench trough, grindstone and bench): every cell of theirs out of the floor, none walked onto or into; 780 amended (12):
## the boar's lair's mouth, a tree scored by its tusks, tree.clawed; 778 amended: the hills'
## great oak, art-kit's tree.great_oak, its trunk and roots).
## One entry a line, sorted, each with its comma (816: a new kind is its own line).
const DOORLESS: Array[String] = [
	"building.bar_counter",
	"building.broken_table",
	"building.burial_table",
	"building.cairn",
	"building.chopping_block",
	"building.crypt_pillar",
	"building.dark_pillar",
	"building.dwarven_forge",
	"building.fallen_column",
	"building.grave",
	"building.great_tree",
	"building.grindstone",
	"building.hunters_blind",
	"building.lean_to",
	"building.market_stall",
	"building.milestone",
	"building.quench_trough",
	"building.robbers_dig",
	"building.round_table",
	"building.rubble_heap",
	"building.sarcophagus",
	"building.set_cold_forge",
	"building.set_windlass",
	"building.smith_bench",
	"building.smithy_forge",
	"building.standing_stone",
	"building.tap_rack",
	"building.tavern_table",
	"building.temple_altar",
	"building.tower_ruin",
	"building.wayside_shrine",
	"building.waystone",
	"building.weapon_rack",
	"building.woodpile",
	"prop.anvil",
	"tree.clawed",
	"tree.great_oak",
]
## solid_door_of's answer for a DOORLESS building.
const NO_DOOR := Vector2i(-1, -1)
## A bridge (decision 505): a building entry {slot: "bridge", at, facing,
## length, width (1 or 2)} across water, its long axis along its facing,
## from a bank to a bank of one height. Its cells are walked on at the
## banks' height, the water still under them (terrain "bridged"), and its
## long sides have railings: wall edges that stop walkers, not sight
## (terrain "railings", Fields.fences), drawn by its slot (art-kit's
## bridge.<set>.deck, .rail and .end), not as walls.
const BRIDGE := "bridge"
## The buildings that span water rather than stand in it (a well): the
## water is not dried under them, they have no inside and no walls.
const SPANS_WATER: Array[String] = [BRIDGE]
## Building kinds (decision 488), each a composition of blocks of cells in
## sizes: levels/buildings.json's "kinds" (its "_about" says the format).
## A level.json building entry names a "kind" (and "size") instead of a
## "slot"; BuildingComposer draws it.
const KINDS_FILE := "res://levels/buildings.json"
## A kind's size when an entry names none.
const KIND_SIZE := "small"
## The least a kind's main block measures each way, in floor cells (Jeff:
## "building sizes all need space inside, minimum 5x5 - no more 3x3
## shacks"): its walls are the edges round it, so all of it is floor. A
## wing, a bay or an outshot may be less. kinds() says so of any under it.
const MIN_ROOM := 5
## The fewest cells two blocks of a kind meet across (narrow_joins).
const MIN_JOIN := 2
## A kind's "roof" for none over its plot (649: a camp, its tents its own).
const ROOFLESS := "none"
## A town's stages (economy's Towns.stage, rising and falling back: the
## growth loop, decision 591; the settlement of tents first, 649): a kind
## names the first it may be built at
## ("stage"), so a town at a stage may build that stage's kinds and every
## earlier one's.
const STAGES: Array[String] = ["settlement", "hamlet", "village", "town", "city"]
## The "stage" of a kind no town builds: one a set piece stands by hand
## (the Old Tower's room). Never among kinds_at's.
const SET_STAGE := "set"
## The plots a town lays out (maps' plot_for, which adds a ring of a cell
## round for its path and footing): the largest footprint each holds,
## across by deep, its front +y. A kind names its class ("plot"), and each
## of its sizes fits it.
const PLOT_CLASSES := {"S": Vector2i(6, 6), "M": Vector2i(8, 12), "L": Vector2i(13, 16), "long": Vector2i(16, 6)}
## The sizes a town's plot grows a kind at (Clearing, Main.plot_size): its plot class bounds these alone. Any
## other size (998: the temple's vestry ones) is laid by a level.json entry, never on a plot.
const PLOT_SIZES := ["small", "large"]
## A kind's wall height when it names no "eaves": a storey's.
const STOREY := 3.0
## The sides a kind's door names, in its own frame (front +y).
const DOOR_SIDES := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}
static var _kinds := {}
## levels/buildings.json's "stall_wares" (995), read once.
static var _stall_wares := {}
## A building's facing (the side its front is on) when level.json gives none.
const BUILDING_FACING := Vector2i(0, 1)
## The region of a level that names none (region_of).
const DEFAULT_REGION := "town_lands"
## A canopy (level.json "canopy", decision 466): each trunk (a void cell)
## within CANOPY_REACH cells shades a cell by 1 - its distance over the
## reach, the shares added and capped at 1; a listed clearing's cells are
## open (0). The kinds a canopy is ("kind"): an evergreen one keeps its
## needles, a broadleaf one thins in winter (environment's to draw).
const CANOPY_REACH := 3.2
const CANOPY_KINDS: Array[String] = ["evergreen", "broadleaf"]
## What a marker spawns, before level.json's props for that tile: each
## kind's body, from its row in levels/monsters.json (Monster.kinds), where
## its tactics, idling, doors and temperaments are too: the brute plods and
## hits hard and seldom, the sneak is quick and frail.
static var MONSTER_TYPES: Dictionary = Monster.bodies()
## A crate and a cart carry things (Cargo: 4 and 8); props {"slots": [...]}
## say what is in them, as a chest's. "art": the art slot the 3D view draws
## each of these as once the slot has art of its own (ArtKit; decision 264);
## till then the shape, tinted.
const CRATE := {"script": CARGO, "shape": "cube", "tint": Color(0.8, 0.6, 0.35), "art": "prop.crate", "props": {"capacity": 4}}
const BOULDER := {"script": PUSHABLE, "shape": "sphere", "tint": Color(0.55, 0.55, 0.6), "art": "rock.boulder",
	"props": {"mass": 200.0, "body_material": GridEntity.BodyMaterial.STONE}}
const CART := {"script": CARGO, "shape": "slab", "tint": Color(0.55, 0.4, 0.25), "art": "prop.cart", "props": {"mass": 60.0, "capacity": 8}}
## Empty; level.json's props say what is in it ({"slots": ["bandaging_kit"]}).
const CHEST_SPEC := {"script": CHEST, "shape": "cube", "tint": Color(0.5, 0.28, 0.12), "art": "prop.chest"}
## A level.json entity's "art" for one drawn as nothing at all (734 amended
## (7), the package "no chests in town"; Jeff, 11-05: "remove chests from
## town"): a town's depot, shop counter and locker stay as data, reached
## through their keepers (802 amended (4), 807 amended (2)); the client gives
## it no body and no pick, and never opens it by a click or E.
const UNDRAWN_ART := "none"
## An ore seam (decision 769); level.json's props may give its
## full_sacks, max_hp (the blows a sack takes) and refill_days.
const SEAM_SPEC := {"script": SEAM_SCRIPT, "shape": "cube", "tint": Color(0.72, 0.45, 0.2), "art": "rock.seam", "label": Seam.LABEL}
## The idle modes level.json may give a monster (Monster.IDLE_MODES).
const IDLE_MODES: Array[String] = ["guard", "wander", "patrol", "gather", "none"]
## The works a guard may be laid at (Monster.WORKS: its idle's "work").
const WORKS: Array[String] = ["cook", "drill", "mend", "rummage", "sit", "sleep", "watch"]
## An entity entry of only these keys leaves the spawn order as it was.
const ORDERLESS_KEYS: Array[String] = ["at", "facing", "idle", "loot", "wields"]
## What a monster can carry from a loot table (_stock), dropped where it falls.
const MONSTER_CARRIES := 4

## Levels made in code (tests): name -> {layout: Image, height: Image or
## null, config: Dictionary}; load() takes these before the folder.
static var _registered: Dictionary[String, Dictionary] = {}


## Makes a level from images and a config, without files (tests).
## Each registered level keeps the digest of what it was registered with
## (WorldMap._digest: what WorldMap.build reads of it), made once here, so a
## level registered again with the same bytes reads as unchanged (Client3D's
## world map key, 822 amended (7)).
static func register(level_name: String, layout: Image, height: Image = null, config := {}, relief: Image = null) -> void:
	var digest := WorldMap._digest(layout, height, config, relief) if layout != null and not layout.is_empty() else ""
	_registered[level_name] = {"layout": layout, "height": height, "config": config, "relief": relief, "digest": digest}
	Regen.forget()


static func unregister(level_name: String) -> void:
	_registered.erase(level_name)
	Regen.forget()


## The authored files of the levels that regenerate (decision 465): name ->
## {layout, height, config}, kept from before their first generation put a
## generated map in their place (register, the overlay). Regen keeps them.
static var _templates: Dictionary[String, Dictionary] = {}


## Keeps [param made] ({layout, height, config}) as level [param level_name]'s
## template: what each generation starts from.
static func keep_template(level_name: String, made: Dictionary) -> void:
	_templates[level_name] = {"layout": made["layout"], "height": made["height"], "config": made["config"], "relief": made.get("relief")}
	Regen.forget()


## Level [param level_name]'s template: the authored level a generation
## starts from (decision 465): the one kept (keep_template), else the one
## made in code (a test's), else the files in DIR. Never the overlay, which
## holds the last generation. {layout: null, ...} for a level there is not.
static func template(level_name: String) -> Dictionary:
	if _templates.has(level_name):
		return _templates[level_name]
	if _registered.has(level_name):
		return _registered[level_name]
	var folder := DIR + level_name + "/"
	return {"layout": _image(folder + "layout.png"), "height": _image(folder + "height.png"), "config": template_config(level_name),
		"relief": _image(folder + "relief.png")}


## The template's level.json alone (template, without its images read).
static func template_config(level_name: String) -> Dictionary:
	if _templates.has(level_name):
		return _templates[level_name]["config"]
	if _registered.has(level_name):
		return _registered[level_name]["config"]
	var path := DIR + level_name + "/level.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			return parsed
	return {}


## template_config's answer for [param level_name], from [param templates] when they were handed in
## (933: read on the main thread; a level not among them read from its res:// file alone, never from
## the registered levels); else template_config itself.
static func template_given(level_name: String, templates: Dictionary) -> Dictionary:
	if templates.is_empty():
		return template_config(level_name)
	if templates.has(level_name):
		return templates[level_name]
	var path := DIR + level_name + "/level.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			return parsed
	return {}


## template_config's answers for every level it would read from memory (the templates made and the levels
## registered), by name, for a parse on a worker (933: taken on the main thread first, as references: a
## regeneration's write replaces an entry whole, never changes one in place). A level not among them is read
## from its res:// file by template_given, as template_config reads it. The marker "" keeps the result never
## empty, so a parse given it never falls back to the registered levels.
static func templates_now() -> Dictionary:
	var out := {"": {}}
	for level_name: String in _registered:
		out[level_name] = template_config(level_name)
	for level_name: String in _templates:
		out[level_name] = template_config(level_name)
	return out


## Whether level [param level_name]'s template marks it regenerating
## (level.json "regenerate"; decision 465).
static func regenerates(level_name: String) -> bool:
	return template_config(level_name).get("regenerate") is Dictionary


## The levels made in code (register), sorted: Regen looks at them beside names().
static func registered_names() -> Array[String]:
	var out: Array[String] = []
	out.assign(_registered.keys())
	out.sort()
	return out


## Whether there is a level called [param level_name].
static func exists(level_name: String) -> bool:
	return _registered.has(level_name) or overlaid(level_name) or ResourceLoader.exists(DIR + level_name + "/layout.png")


## Whether level [param level_name] has been edited in the game: its files
## are in the overlay, which wins over DIR.
static func overlaid(level_name: String) -> bool:
	return not level_name.is_empty() and not RETIRED.has(level_name) and FileAccess.file_exists(overlay_dir + level_name + "/layout.png")


## A key for level [param level_name]'s files as they stand on disk now (303 amended (1)): the folder
## they are read from and the MD5 of each file source() reads (SOURCE_FILES), so any write to them (a
## builder's save, a hand-edit, the overlay put or dropped) gives another key. Only those: a level folder
## may hold others (the forest's trees.json, 5.4 MB) that no read of the level takes. "" for a level made
## in memory (register: read whole each time, as its images may be changed in place) and for one with no
## folder. A file's MD5, not its time: two saves in one second keep the same time.
static func files_key(level_name: String) -> String:
	if _registered.has(level_name):
		return ""
	var folder := folder_of(level_name)
	if not DirAccess.dir_exists_absolute(folder):
		return ""
	var parts: Array[String] = [folder]
	for file in SOURCE_FILES:
		parts.append("%s=%s" % [file, FileAccess.get_md5(folder + file) if FileAccess.file_exists(folder + file) else "none"])
	return "|".join(parts)


## The files source() reads a level from.
const SOURCE_FILES: Array[String] = ["layout.png", "height.png", "relief.png", "level.json"]


## The folder level [param level_name]'s files are read from: the overlay's
## if it is there, else DIR's.
static func folder_of(level_name: String) -> String:
	return (overlay_dir if overlaid(level_name) else DIR) + level_name + "/"


## The levels in the overlay, sorted.
static func overlay_names() -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(overlay_dir)):
		for level_name in DirAccess.get_directories_at(ProjectSettings.globalize_path(overlay_dir)):
			if overlaid(level_name):
				out.append(level_name)
	out.sort()
	return out


## How sure a world plane place or region is: agreed with Jeff, or a draft
## for him to move.
const PLANE_STATUSES: Array[String] = ["agreed", "draft"]


## The world plane (decision 650): levels/world_plane.json read, {zones:
## {level: {origin: Vector2i (the world cell of its (0, 0)), height
## (metres added to its ground)}}, landmarks: [{id, slot, at: Vector2i (a
## world cell), base (metres), facing: Vector2i}], places and regions:
## [{id, name, rect: Rect2i, status ("agreed" or "draft"), and the
## entry's other keys}], warnings: [String]};
## an entry it cannot read is left out and said. Terrain's far layer (650,
## terrain's side) draws the landmarks from where a level lies on it.
static func world_plane() -> Dictionary:
	var out := {"zones": {}, "landmarks": [], "warnings": []}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORLD_PLANE)) if FileAccess.file_exists(WORLD_PLANE) else null
	if not data is Dictionary:
		out["warnings"].append("%s is missing or not a JSON object" % WORLD_PLANE)
		return out
	var zones: Variant = data.get("zones", {})
	for level_name: Variant in zones if zones is Dictionary else {}:
		var entry: Variant = zones[level_name]
		var origin: Variant = _tile(entry.get("origin")) if entry is Dictionary else null
		if origin == null:
			out["warnings"].append("the world plane's %s has no origin [x, y]: left out" % level_name)
			continue
		out["zones"][str(level_name)] = {"origin": origin, "height": float(entry.get("height", 0.0))}
	var marks: Variant = data.get("landmarks", [])
	for entry: Variant in marks if marks is Array else []:
		var at: Variant = _tile(entry.get("at")) if entry is Dictionary else null
		var facing: Variant = facing_from(entry.get("facing")) if entry is Dictionary else null
		if at == null or str(entry.get("slot", "")).is_empty():
			out["warnings"].append("a world plane landmark (%s) has no slot or no at [x, y]: left out" % [entry.get("id", "?") if entry is Dictionary else entry])
			continue
		out["landmarks"].append({"id": str(entry.get("id", "")), "slot": str(entry["slot"]), "at": at,
			"base": float(entry.get("base", 0.0)), "facing": facing if facing != null else Vector2i(0, 1)})
	# The places lore names that no level holds yet, and the named lands
	# (650 amended): each a rect on the plane, "agreed" or "draft".
	for section: String in ["places", "regions"]:
		out[section] = []
		var listed: Variant = data.get(section, [])
		for entry: Variant in listed if listed is Array else []:
			var rect: Variant = _plane_rect(entry.get("rect")) if entry is Dictionary else null
			if rect == null or str(entry.get("id", "")).is_empty() or str(entry.get("name", "")).is_empty():
				out["warnings"].append("a world plane %s entry (%s) has no id, name or rect [x, y, w, h]: left out" % [section, entry.get("id", "?") if entry is Dictionary else entry])
				continue
			var status := str(entry.get("status", "draft"))
			if not status in PLANE_STATUSES:
				out["warnings"].append("the world plane's %s has status %s, not one of %s" % [entry["id"], status, PLANE_STATUSES])
			var read: Dictionary = (entry as Dictionary).duplicate(true)
			read.merge({"id": str(entry["id"]), "name": str(entry["name"]), "rect": rect, "status": status}, true)
			out[section].append(read)
	return out


## A [x, y, w, h] list as a Rect2i of positive size, or null.
static func _plane_rect(value: Variant) -> Variant:
	if not value is Array or (value as Array).size() != 4:
		return null
	var rect := Rect2i(int(value[0]), int(value[1]), int(value[2]), int(value[3]))
	return rect if rect.size.x > 0 and rect.size.y > 0 else null


## [param cell] of [param level_name] on the world plane [param plane]
## (world_plane's), or null when the level has no origin there.
static func world_cell(plane: Dictionary, level_name: String, cell: Vector2i) -> Variant:
	var zone: Variant = plane.get("zones", {}).get(level_name)
	return null if zone == null else (zone["origin"] as Vector2i) + cell


## Every level in the game: the folders under levels/ with a layout.png
## (prefabs left out; not the levels made in code), and those in the
## overlay (a level made in the game is only there), sorted.
## Levels for development, which no way in the world reaches and none must
## (decision 673: the practice hall, Net.PRACTICE_MAP, hosted on its own):
## WorldMap's reach checks leave them out. mine_look (769) is the mine's
## look test, reached by --map=mine_look; bear_yard (780) is playtest's
## great bear tour ground, the same way.
const DEV_LEVELS: Array[String] = ["practice", "mine_look", "bear_yard"]


static func names() -> Array[String]:
	var out: Array[String] = overlay_names()
	for folder in ResourceLoader.list_directory(DIR):
		var level_name := folder.trim_suffix("/")
		if folder.ends_with("/") and level_name != "prefabs" and level_name not in out \
				and ResourceLoader.exists(DIR + level_name + "/layout.png"):
			out.append(level_name)
	for held: String in SHELVED:
		out.erase(held)
	out.sort()
	return out


## Whether [param level_name] is a level the world opens: there, and not
## held back (SHELVED, 820).
static func playable(level_name: String) -> bool:
	return exists(level_name) and not SHELVED.has(level_name)


## What level [param level_name] is made of: {layout: Image or null,
## height: Image or null, config: Dictionary}, from the levels made in code
## or the folder (the overlay's first). Warns when level.json is not a JSON object.
static func source(level_name: String) -> Dictionary:
	if _registered.has(level_name):
		return _registered[level_name]
	return source_at(folder_of(level_name))


## Levels parsed and level folders read (source_at), every one counted (tests: 956's one parse an accept,
## nothing read back from disk on the main thread), under a lock, since a builder's worker parses beside
## the main thread.
static var parses := 0
static var folder_reads := 0
static var _counting := Mutex.new()


static func _count(parse: bool) -> void:
	_counting.lock()
	if parse:
		parses += 1
	else:
		folder_reads += 1
	_counting.unlock()


## What the level in [param folder] is made of, as source() reads a level's folder (956: a builder's
## accept reads back, on its worker, the level it has just written beside the overlay's). A user:// folder
## reads its files alone, touching no resource cache, so it may be read off the main thread.
static func source_at(folder: String) -> Dictionary:
	_count(false)
	var config := {}
	if FileAccess.file_exists(folder + "level.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + "level.json"))
		if parsed is Dictionary:
			config = parsed
		else:
			push_warning("[level] %slevel.json is not a JSON object" % folder)
	return {"layout": _image(folder + "layout.png"), "height": _image(folder + "height.png"), "config": config,
		"relief": _image(folder + "relief.png")}


## How many times load_level has read each level from disk this run, by name (853 amended (21): a test counts the
## reads a tick makes, never times them).
static var loads: Dictionary[String, int] = {}


## Reads level [param level_name] (see the class doc). {} with a warning
## printed when there is none.
static func load_level(level_name: String) -> Dictionary:
	loads[level_name] = loads.get(level_name, 0) + 1
	var made := source(level_name)
	var layout: Image = made["layout"]
	if layout == null:
		push_warning("[level] no level %s (%slayout.png)" % [level_name, folder_of(level_name)])
		return {}
	var level := level_from(level_name, made)
	for warning: String in level["warnings"]:
		push_warning("[level] %s: %s" % [level_name, warning])
	return level


## Level [param level_name] as load_level reads it, from [param made] ({layout, height, config, relief}, as
## source() gives them) rather than its files, warning of nothing (956: a builder's accept parses the level
## it writes once, on its worker, and the zone is reloaded from that parse). [param templates]: parse's.
## Touches no node or cache: it may run off the main thread, with the templates read on the main thread.
## [param parsed]: parse's of [param made], taken as it is (and changed: hand a copy no one else holds).
static func level_from(level_name: String, made: Dictionary, templates: Dictionary = {}, parsed: Dictionary = {}) -> Dictionary:
	var level := parsed if not parsed.is_empty() else parse(made["layout"], made["height"], made["config"], made.get("relief"), templates)
	level["name"] = level_name
	level["terrain"]["level"] = level_name
	# Its storey in its building (946, the floors above): 0 the ground floor (or no building), 1 the floor
	# above, and so on, by its "storeys" list; the client draws no ground round a storey above 0.
	level["terrain"]["storey"] = maxi((level.get("storeys", []) as Array).find(level_name), 0)
	# A slot in its land's look (718), unless the entry names a variant.
	var land := str(made["config"].get("land", level_name))
	for building: Dictionary in level["buildings"]:
		if LAND_VARIANTS.has(building["slot"]) and not building.has("variant"):
			building["variant"] = land_variant(building["slot"], land)
	# A linked building's town by its id, as Towns and Holdings name it.
	for building: Dictionary in level["buildings"]:
		building["town_id"] = "%s/%s" % [level_name, building["town"]] if not building["town"].is_empty() else ""
	for ring: Dictionary in level["town_walls"]:
		ring["town_id"] = "%s/%s" % [level_name, ring["town"]]
	for roof: Dictionary in level["roofs"]:
		roof["town_id"] = "%s/%s" % [level_name, roof["town"]] if not roof["town"].is_empty() else ""
	for link: Dictionary in level["links"]:
		if link.has("stands"):
			link["stands"]["town"] = "%s/%s" % [level_name, link["stands"]["town"]]
	return level


## An image as imported (the "image" importer, so it loads on a headless
## server too), or, in the project, the file itself; null if neither. Run
## from the project (the editor's build) the file itself wins, so a map
## the level editor has just saved plays without a reimport.
static func _image(path: String) -> Image:
	if path.begins_with("user://"):
		# The overlay: never imported, so the file itself (load would fail, loudly).
		return Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
	if OS.has_feature("editor") and FileAccess.file_exists(path):
		var fresh := Image.load_from_file(ProjectSettings.globalize_path(path))
		if fresh != null:
			return fresh
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is Image:
			return resource
		if resource is Texture2D:
			return (resource as Texture2D).get_image()
	if FileAccess.file_exists(path):
		return Image.load_from_file(ProjectSettings.globalize_path(path))
	return null


## The legend in use: colour (RGB8 as int) -> meaning.
static func legend(config: Dictionary) -> Dictionary[int, String]:
	var by_colour: Dictionary[int, String] = {}
	var meanings := LEGEND.duplicate()
	var overrides: Variant = config.get("legend", {})
	if overrides is Dictionary:
		for meaning: String in overrides:
			meanings[meaning] = str(overrides[meaning])
	for meaning: String in meanings:
		by_colour[_rgb(Color(str(meanings[meaning])))] = meaning
	return by_colour


static func _rgb(colour: Color) -> int:
	return (colour.r8 << 16) | (colour.g8 << 8) | colour.b8


## The level in [param layout] (and [param height]) with [param config]:
## see the class doc for what comes back. [param templates] (933): the linked levels' configs
## (template_config's answers, read on the main thread before a worker parses), so a parse off the
## main thread never reads Level's registered levels while a regeneration writes them; empty, read
## here as before.
static func parse(layout: Image, height: Image, config: Dictionary, relief: Image = null, templates: Dictionary = {}) -> Dictionary:
	_count(true)
	var by_colour := legend(config)
	var warnings: Array[String] = []
	var unknown: Dictionary[int, bool] = {}
	var size := layout.get_size()
	var cells := Vector2i((size.x + 1) / 2, (size.y + 1) / 2)
	# Read from the raw RGBA bytes, a meaning as a code (its index in
	# names; VOID for void or a colour not in the legend): a 256² level is
	# half a million pixels, too many for a call and a Color each (decision 303).
	var pixels := _rgba8(layout).get_data()
	var names: Array[String] = []
	var code_of: Dictionary[String, int] = {}
	var code_by_colour: Dictionary[int, int] = {}
	for key: int in by_colour:
		var meaning := by_colour[key]
		if meaning == "void":
			code_by_colour[key] = VOID
			continue
		if not code_of.has(meaning):
			code_of[meaning] = names.size()
			names.append(meaning)
		code_by_colour[key] = code_of[meaning]
	var wall: int = code_of.get("wall", -2)
	var door: int = code_of.get("door", -2)
	var water_code: int = code_of.get("water", -2)
	var ford_code: int = code_of.get("ford", -2)
	var tall_code: int = code_of.get("tall_grass", -2)
	var wet_code: int = code_of.get("wet", -2)
	var rock_code: int = code_of.get("rock", -2)
	# The meaning of the pixel at (px, py), by code; the last colour looked
	# up is kept, as neighbouring pixels are mostly the same colour.
	var last_colour := -1
	var last_code := VOID
	# Cells, by code, row by row (VOID for void, a wall or door on a cell
	# position, and off the map).
	var cell_codes := PackedInt32Array()
	cell_codes.resize(cells.x * cells.y)
	for y in cells.y:
		for x in cells.x:
			var at := (y * 2 * size.x + x * 2) * 4
			var code := VOID
			if pixels[at + 3] >= 128:
				var colour := (pixels[at] << 16) | (pixels[at + 1] << 8) | pixels[at + 2]
				if colour == last_colour:
					code = last_code
				else:
					code = code_by_colour.get(colour, UNKNOWN)
					if code == UNKNOWN:
						unknown[colour] = true
						code = VOID
					else:
						last_colour = colour
						last_code = code
			if code == wall or code == door:
				code = VOID
			cell_codes[y * cells.x + x] = code
	var floor_tiles: Array[Vector2i] = []
	var fire: Array[Vector2i] = []
	var water: Array[Vector2i] = []
	var fords: Array[Vector2i] = []
	var tall_grass: Array[Vector2i] = []
	var wet_cells: Array[Vector2i] = []
	var rocks: Array[Vector2i] = []
	var slope_cells: Array[Vector2i] = []
	var kinds: Dictionary[Vector2i, String] = {}
	var markers: Array[Dictionary] = []
	var stair_cells: Array[Vector2i] = []
	var torches: Array[Vector2i] = []
	var lanterns: Array[Vector2i] = []
	var lamps: Array[Vector2i] = []
	var ground: Array[bool] = []
	for meaning in names:
		ground.append(meaning in GROUNDS)
	for y in cells.y:
		for x in cells.x:
			var code := cell_codes[y * cells.x + x]
			if code == VOID:
				continue
			var cell := Vector2i(x, y)
			if code == water_code:
				water.append(cell)
				continue
			if code == rock_code:
				# A rock (decision 513): no floor, its footing the ground round it.
				rocks.append(cell)
				kinds[cell] = _ground_around(cell, cell_codes, cells, names)
				continue
			floor_tiles.append(cell)
			if code == ford_code:
				# Shallow water walked through, slowly (decision 505): floor,
				# its footing the ground round it.
				fords.append(cell)
				kinds[cell] = _ground_around(cell, cell_codes, cells, names)
				continue
			if code == tall_code:
				# Grass ground grown tall (decision 508).
				tall_grass.append(cell)
				kinds[cell] = "grass"
				continue
			if code == wet_code:
				# Wet ground, a marsh (1004): grass to the sim, drawn wet.
				wet_cells.append(cell)
				kinds[cell] = "grass"
				continue
			var meaning := names[code]
			if ground[code]:
				kinds[cell] = meaning
				continue
			kinds[cell] = _ground_around(cell, cell_codes, cells, names)
			match meaning:
				"fire":
					fire.append(cell)
				"stair":
					stair_cells.append(cell)
				"slope":
					stair_cells.append(cell)
					slope_cells.append(cell)
				"torch":
					torches.append(cell)
				"lantern":
					lanterns.append(cell)
				"lamp_cold":
					lamps.append(cell)
				_:
					markers.append({"tile": cell, "marker": meaning})
	# Whether each cell is walked on (ground, not water), and water, with a
	# border of void a cell wide all round, so the edges along the outline
	# need no bounds check: cell (x, y) is (x + 1, y + 1) here.
	var across := cells.x + 2
	var walks := PackedByteArray()
	walks.resize(across * (cells.y + 2))
	var wet := PackedByteArray()
	wet.resize(walks.size())
	for y in cells.y:
		for x in cells.x:
			var code := cell_codes[y * cells.x + x]
			if code == water_code:
				wet[(y + 1) * across + x + 1] = 1
			elif code != VOID and code != rock_code:
				walks[(y + 1) * across + x + 1] = 1
	# Edges: from -1, as in Terrain, so the outline along the top and left is there.
	var edges: Dictionary[Vector3i, int] = {}
	# The walls the outline rule alone made (no wall pixel: walkable ground
	# against ground that is not), which relay_outline makes again as cells
	# turn floor or not (591 amended: a felled trunk).
	var outline: Dictionary[Vector3i, bool] = {}
	for y in range(-1, cells.y):
		for x in range(-1, cells.x):
			var here := (y + 1) * across + x + 1
			for side in 2:
				var east := side == 0
				var there: int = here + 1 if east else here + across
				# The edge's pixel: east of the cell's, or south of it.
				var px: int = x * 2 + 1 if east else x * 2
				var py: int = y * 2 if east else y * 2 + 1
				var code := VOID
				if px >= 0 and py >= 0 and px < size.x and py < size.y:
					var at := (py * size.x + px) * 4
					if pixels[at + 3] >= 128:
						var colour := (pixels[at] << 16) | (pixels[at + 1] << 8) | pixels[at + 2]
						if colour == last_colour:
							code = last_code
						else:
							code = code_by_colour.get(colour, UNKNOWN)
							if code == UNKNOWN:
								unknown[colour] = true
								code = VOID
							else:
								last_colour = colour
								last_code = code
				var kind := Terrain.Edge.OPEN
				if code == door:
					kind = Terrain.Edge.DOOR
				elif code == wall:
					kind = Terrain.Edge.WALL
				elif walks[here] != walks[there] and wet[here] == 0 and wet[there] == 0:
					kind = Terrain.Edge.WALL
					outline[Vector3i(x, y, Terrain.EAST if east else Terrain.SOUTH)] = true
				if kind != Terrain.Edge.OPEN:
					edges[Vector3i(x, y, Terrain.EAST if east else Terrain.SOUTH)] = kind
	# Heights and stairs.
	var heights: Dictionary[Vector2i, int] = {}
	if height != null:
		if height.get_size() != size:
			warnings.append("height.png is %s, layout.png %s: heights ignored" % [height.get_size(), size])
		else:
			var greys := _rgba8(height).get_data()
			for y in cells.y:
				for x in cells.x:
					if cell_codes[y * cells.x + x] == VOID:
						continue
					var level := clampi(roundi(greys[(y * 2 * size.x + x * 2) * 4] / float(GREY_PER_LEVEL)), 0, MAX_HEIGHT)
					if level > 0:
						heights[Vector2i(x, y)] = level
	# The ground's elevation in metres (decision 525): relief.png's where
	# it is given, else the whole levels'.
	var field := PackedFloat32Array()
	if relief != null:
		field = Relief.read(relief, cells, warnings)
		if not field.is_empty():
			if not heights.is_empty():
				warnings.append("height.png and relief.png are both here: relief.png is the ground")
			heights = Relief.whole_levels(field, cells)
	var given := not field.is_empty()
	if not given:
		field = Relief.derived(heights, cells)
	var stairs: Dictionary[Vector2i, Vector2i] = {}
	var slopes: Dictionary[Vector2i, Vector2i] = {}
	for cell in stair_cells:
		var up: Array[Vector2i] = []
		for direction: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var next := cell + direction
			var next_walks := walks[(next.y + 1) * across + next.x + 1] == 1
			var rise := Relief.at(field, cells, next) - Relief.at(field, cells, cell)
			if next_walks and rise >= Relief.LEVEL_M * 0.5 and rise <= Relief.STAIR_RISE + Relief.EPSILON \
					and not edges.has(Terrain.edge_key(cell, direction)):
				up.append(direction)
		var what := "slope" if cell in slope_cells else "stair"
		if up.is_empty():
			warnings.append("the %s at %s has no cell one level up beside it: it is floor" % [what, cell])
			continue
		if up.size() > 1:
			warnings.append("the %s at %s could climb %s; it climbs %s" % [what, cell, up, up[0]])
		stairs[cell] = up[0]
		if what == "slope":
			slopes[cell] = up[0]
	for key: int in unknown:
		warnings.append("colour #%06x is not in the legend: void" % key)
	var zone := zone_of(config)
	if config.has("zone") and str(config["zone"]) != zone:
		warnings.append("\"zone\" in level.json is %s: one of %s; it is %s" % [config["zone"], ", ".join(DayNight.ZONES), zone])
	var level := {
		"terrain": {
			"floor": floor_tiles, "fire": fire, "edges": edges, "outline": outline, "kinds": kinds, "water": water, "fords": fords,
			"tall_grass": tall_grass, "wet": wet_cells, "slopes": slopes, "rocks": rocks,
			"heights": heights, "stairs": stairs, "torches": torches, "lanterns": lanterns, "lamps": lamps,
			"relief": field, "relief_size": cells, "relief_given": given,
			"ambient": clampf(float(config.get("ambient", DayNight.base_ambient(zone))), 0.0, 1.0),
			"north": NORTHS.get(str(config.get("north", "up")), Vector2i(0, -1)),
			"zone": zone,
			"region": region_of(config, warnings),
			"outdoor": zone == "outdoors",
			# Lit by the sky on the world clock, unless level.json sets its
			# light outright (decision 291).
			"daylight": zone == "outdoors" and not config.has("ambient"),
			# Too damp for a flame (damp_from).
			"damp": damp_from(config, warnings),
			# The wall and floor sets it is drawn in (decision 285).
			"walls": str(config.get("walls", "castle")),
			"floors": str(config.get("floors", "castle")),
			# Outdoors, what lies past the forest: "forest", or "none".
			"border": str(config.get("border", "forest")),
			# Indoors, what is drawn over the void: "" (black) or "rock" (769).
			"mass": str(config.get("mass", "")),
			# How it sounds, past its zone: "" or a lair's (795 amended).
			"ambience": ambience_from(config, warnings),
		},
		"size": cells,
		"warnings": warnings,
	}
	_quench(level["terrain"], warnings)
	var clearings := clearings_from(config, warnings)
	level["terrain"]["clearings"] = clearings
	level["terrain"]["skylights"] = skylights_from(config, warnings)
	level["terrain"]["mouths"] = mouths_from(config, floor_tiles, warnings)
	level["terrain"]["canopy_kind"] = canopy_kind(config, warnings)
	level["terrain"]["canopy"] = canopy_from(cell_codes, cells, clearings) if config.has("canopy") else {}
	_place(level, markers, config, warnings)
	level["regenerate"] = regenerate_from(config, warnings)
	_check_anchors(level, warnings)
	level["buildings"] = buildings_from(config, level["terrain"], warnings)
	_lay_bridges(level)
	_lay_solid(level)
	_building_links(level, config, warnings)
	_lay_shells(level)
	level["terrain"]["link_cues"] = link_cues(level, config, templates)
	var derived := _lay_curves(level["terrain"], config, warnings)
	# Trodden ways (880 amended (1)): drawn only, the views' worn earth; no
	# cell, kind, safe path or road is made from them.
	level["terrain"]["trodden"] = Curves.parse(config, "trodden", warnings)
	level["terrain"]["streams"] = streams_from(derived, level["terrain"], warnings)
	level["terrain"]["niches"] = niches_from(config, level["terrain"], warnings)
	level["terrain"]["decor"] = decor_from(config, level["terrain"], warnings)
	level["terrain"]["lit_candles"] = lit_candles_from(config, warnings)
	level["carvings"] = carvings_from(config, warnings)
	level["terrain"]["plates"] = plates_from(config, level["terrain"], warnings)
	level["secrets"] = secrets_from(config, level["terrain"], warnings)
	level["laid_rooms"] = laid_rooms_from(config)
	_check_fords(level["terrain"], warnings)
	_check_water(level["terrain"], warnings)
	level["terrain"]["ledges"] = _ledges(level["terrain"], config, warnings)
	level["building_cells"] = inside_cells(level["buildings"])
	_beds_round(level)
	_interior_from(level, config, warnings)
	_clear_tall_grass(level, warnings)
	building_places(level["buildings"], level["places"])
	# The views draw them (roofs, inside floors) from the terrain they are given.
	level["terrain"]["buildings"] = level["buildings"]
	level["town_walls"] = town_walls_from(config, level["terrain"], cells, warnings)
	level["terrain"]["town_walls"] = level["town_walls"]
	level["roofs"] = roofs_from(config, level["terrain"], level["buildings"], warnings)
	level["terrain"]["roofs"] = level["roofs"]
	return level


## level.json's interior keys (the tavern zone; tools/make_interior.py
## writes them): "town", the full id of the town it stands in
## ("wilds/store"), so its places are that town's (tavern_of); "storeys",
## the levels of its building, ground floor first, this one among them;
## "beds", [[x, y, dx, dy], ...]: a bed's head cell and the way its head
## points, its foot the cell behind. As level "town" ("" for none),
## "storeys" ([] for none) and "beds" ([{cells: [head, foot], head, prop}],
## as Level.beds_in's); a bed off the floor is said in [param warnings]
## and left out. Its terrain carries the town too (939: Ambience hears the
## town through a town's own walls).
static func _interior_from(level: Dictionary, config: Dictionary, warnings: Array[String]) -> void:
	level["town"] = str(config.get("town", ""))
	level["terrain"]["town"] = level["town"]
	var storeys: Array[String] = []
	var listed: Variant = config.get("storeys", [])
	for each: Variant in listed if listed is Array else []:
		storeys.append(str(each))
	level["storeys"] = storeys
	# A building's inside (its storeys said): its doors drawn as its
	# outline's are outside, two side by side one door.double (Client3D).
	level["terrain"]["interior"] = not storeys.is_empty()
	var floor := {}
	for cell: Vector2i in level["terrain"]["floor"]:
		floor[cell] = true
	# Its windows as maps marks them (946): "windows_marked" whenever the key
	# is there, even empty (Client3D draws no spacing rule's then).
	level["terrain"]["windows_marked"] = config.has("windows")
	level["terrain"]["windows"] = windows_from(config, floor, warnings)
	# Its noon's light, "ambient"'s units (946 amended (3)): drawn only, read by Client3D alone
	# (inside_noon); the sim's light stays "ambient". Unset (an overlay made before the key), Client3D
	# draws the pack's own (pack_noon), else its default.
	if config.has("day_ambient"):
		level["terrain"]["day_ambient"] = clampf(float(config["day_ambient"]), 0.0, 1.0)
	# Its floor's least by day, floor_brightness's units (946 amended (4)): drawn only, as its noon is, read by
	# Client3D alone; unset, the pack's own, else none.
	if config.has("day_floor"):
		level["terrain"]["day_floor"] = clampf(float(config["day_floor"]), 0.0, 1.0)
	var beds: Array[Dictionary] = []
	var given: Variant = config.get("beds", [])
	for entry: Variant in given if given is Array else []:
		if not entry is Array or (entry as Array).size() != 4:
			warnings.append("a bed %s is not [x, y, dx, dy]: left out" % [entry])
			continue
		var head := Vector2i(int(entry[0]), int(entry[1]))
		var way := Vector2i(int(entry[2]), int(entry[3]))
		if absi(way.x) + absi(way.y) != 1 or not floor.has(head) or not floor.has(head - way):
			warnings.append("the bed at %s (head %s) is not on floor: left out" % [head, way])
			continue
		beds.append({"cells": [head, head - way], "head": way, "prop": "prop.bed"})
	level["beds"] = beds
	# The view's copy (948): Client3D draws them and lays a sleeper on one.
	# It changes no floor, walk or solid.
	level["terrain"]["beds"] = beds


## level.json's "windows" (946, daylight indoors; maps marks them, the
## shape of a room's doors): [{"cells": [[x, y], ...], "side": "north" |
## "south" | "east" | "west"}], each cell a floor cell against the outer
## wall on that side, a window on each. As the wall edges (Terrain keys)
## between each cell and the next one that way; a cell off the floor or a
## side not one of the four is said in [param warnings] and left out.
static func windows_from(config: Dictionary, floor: Dictionary, warnings: Array[String]) -> Array[Vector3i]:
	var ways := {"north": Vector2i(0, -1), "south": Vector2i(0, 1), "east": Vector2i(1, 0), "west": Vector2i(-1, 0)}
	var found: Array[Vector3i] = []
	var listed: Variant = config.get("windows", [])
	if not listed is Array:
		warnings.append("\"windows\" in level.json is not a list")
		return found
	for entry: Variant in listed:
		if not entry is Dictionary or not ways.has(str((entry as Dictionary).get("side", ""))) or not (entry as Dictionary).get("cells") is Array:
			warnings.append("a window %s is not {cells, side}: left out" % [entry])
			continue
		var way: Vector2i = ways[str(entry["side"])]
		for given: Variant in entry["cells"]:
			if not given is Array or (given as Array).size() != 2:
				warnings.append("a window cell %s is not [x, y]: left out" % [given])
				continue
			var cell := Vector2i(int(given[0]), int(given[1]))
			if not floor.has(cell):
				warnings.append("the window at %s is not on floor: left out" % [cell])
				continue
			var key := Terrain.edge_key(cell, way)
			if not key in found:
				found.append(key)
	return found


## A building's floors, ground first ([param level_name]'s "storeys", else
## itself alone), and their beds together: {storeys, beds: [{level, cells,
## head, prop}]} (the tavern zone: the inn's beds counted over its every
## floor, found from its shell's "inside").
static func storeys_of(level_name: String) -> Dictionary:
	var ground := load_level(level_name)
	var names: Array[String] = []
	names.assign(ground.get("storeys", []))
	if names.is_empty():
		names.append(level_name)
	var beds: Array[Dictionary] = []
	for name in names:
		var floor := ground if name == level_name else load_level(name)
		for bed: Dictionary in floor.get("beds", []):
			var each := bed.duplicate()
			each["level"] = name
			beds.append(each)
	return {"storeys": names, "beds": beds}


## level.json's "damp" (the barrow's deepest: "too moist to light lamps"):
## true, or false when missing or not a bool (said). A damp level's carried
## lights reach Fields.DAMP_REACH as far, and no flame burns in it (_quench).
static func damp_from(config: Dictionary, warnings: Array[String]) -> bool:
	var damp: Variant = config.get("damp", false)
	if damp is bool:
		return damp
	warnings.append("\"damp\" in level.json is %s: true or false; it is false" % [damp])
	return false


## On a damp [param terrain], its torches, lanterns and fire are put out,
## each kind said once.
static func _quench(terrain: Dictionary, warnings: Array[String]) -> void:
	if not terrain["damp"]:
		return
	for kind: String in ["torches", "lanterns", "fire"]:
		var cells: Array = terrain[kind]
		if not cells.is_empty():
			warnings.append("too damp to light: %s put out (%d cells)" % [kind, cells.size()])
			cells.clear()


## A cell's code in parse: no meaning (void, or off the map).
const VOID := -1
## A colour not in the legend (void, with a warning).
const UNKNOWN := -3


## [param image] as RGBA8: itself if it is, else a copy (the level's own is
## left as it was).
static func _rgba8(image: Image) -> Image:
	if image.get_format() == Image.FORMAT_RGBA8:
		return image
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	return copy


## The ground kind most of [param cell]'s four neighbours are (stone if
## none), from parse's [param codes] ([param cells] across) and [param names].
static func _ground_around(cell: Vector2i, codes: PackedInt32Array, cells: Vector2i, names: Array[String]) -> String:
	var counts := {}
	for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next := cell + direction
		if next.x < 0 or next.y < 0 or next.x >= cells.x or next.y >= cells.y:
			continue
		var code := codes[next.y * cells.x + next.x]
		var meaning := names[code] if code != VOID else ""
		if meaning == "wet":
			meaning = "grass"  # Wet ground is grass ground (1004).
		if meaning in GROUNDS:
			counts[meaning] = int(counts.get(meaning, 0)) + 1
	var best := "stone"
	var most := 0
	for kind in GROUNDS:
		if int(counts.get(kind, 0)) > most:
			best = kind
			most = int(counts[kind])
	return best


## The markers as entities, starts, links; level.json says names, props,
## order, spawn points and the camera's first centre.
static func _place(level: Dictionary, markers: Array[Dictionary], config: Dictionary, warnings: Array[String]) -> void:
	var monster_types := MONSTER_TYPES.duplicate(true)
	var extra_types: Variant = config.get("monsters", {})
	if extra_types is Dictionary:
		for type: String in extra_types:
			# A known kind's entry is merged over its row's body, not put in its
			# place: bear_yard's "great_bear": {} gave the bear a Monster's 12 hp.
			var given: Variant = extra_types[type]
			if given is Dictionary and monster_types.get(type) is Dictionary:
				monster_types[type] = (monster_types[type] as Dictionary).merged(given, true)
			else:
				monster_types[type] = given
	var by_tile: Dictionary[Vector2i, Dictionary] = {}
	for marker in markers:
		by_tile[marker["tile"]] = marker
	# Entities: level.json's list first, in its order, then the rest by scan.
	var entities: Array[Dictionary] = []
	var taken: Dictionary[Vector2i, bool] = {}
	var counts := {}
	var listed: Variant = config.get("entities", [])
	var order: Array[Vector2i] = []
	var overrides: Dictionary[Vector2i, Dictionary] = {}
	if listed is Array:
		for entry: Variant in listed:
			var at: Variant = _tile(entry.get("at") if entry is Dictionary else null)
			if at == null:
				warnings.append("an entity in level.json has no \"at\": [x, y]")
				continue
			if not by_tile.has(at) or not _spawns(str(by_tile[at]["marker"])):
				warnings.append("level.json names an entity at %s, where there is no crate, boulder, cart, chest, seam or monster" % at)
				continue
			# An entry that only says how a monster faces and idles (as the
			# editor writes them) does not move it up the order: its name and
			# slot stay what they were.
			if entry.keys().any(func(key: Variant) -> bool: return str(key) not in ORDERLESS_KEYS):
				order.append(at)
			overrides[at] = entry
	for marker in markers:
		if _spawns(str(marker["marker"])) and marker["tile"] not in order:
			order.append(marker["tile"])
	for at in order:
		if taken.has(at):
			continue
		taken[at] = true
		var marker: String = by_tile[at]["marker"]
		var spec := _spec_for(marker, monster_types)
		if spec.is_empty():
			warnings.append("no monster type \"%s\" (at %s)" % [marker.trim_prefix("monster_"), at])
			continue
		var base := _base_name(marker)
		counts[base] = int(counts.get(base, 0)) + 1
		spec["name"] = "%s%d" % [base, counts[base]]
		spec["tile"] = at
		var entry: Dictionary = overrides.get(at, {})
		if entry.has("name"):
			spec["name"] = str(entry["name"])
		if entry.has("tint"):
			spec["tint"] = Color(str(entry["tint"]))
		var props: Dictionary = spec.get("props", {}).duplicate()
		var more: Variant = entry.get("props", {})
		if more is Dictionary:
			for key: String in more:
				props[key] = _prop(key, more[key])
		_stock(props, spec, entry, config, warnings, at)
		_arm(props, spec, entry, warnings, at)
		_style(props, spec, config, warnings, at)
		_grave(props, spec, config, warnings, at)
		if not props.is_empty():
			spec["props"] = props
		if spec.get("script") == MONSTER or _own_class(spec):
			# Where it lives, whatever tile a snapshot later puts it on.
			spec["home"] = at
			var facing: Variant = facing_from(entry.get("facing"))
			if facing != null:
				spec["facing"] = facing
			if entry.has("idle"):
				var idle := idle_from(entry["idle"], warnings, at)
				if not idle.is_empty():
					spec["idle"] = idle
			if entry.get("named") is String and not str(entry["named"]).is_empty():
				spec["named"] = str(entry["named"])  # Decision 716: this spawn is that named one.
		else:
			# A thing's own art (769: the mine's cart, prop.mine_cart) and the
			# way its front (+z) faces, for the view alone.
			if entry.get("art") is String and not str(entry["art"]).is_empty():
				spec["art"] = str(entry["art"])
			var art_facing: Variant = facing_from(entry.get("facing"))
			if art_facing != null:
				spec["art_facing"] = art_facing
		entities.append(spec)
	# Starts: level.json's order, then any other start marker by scan.
	var starts: Array[Vector2i] = []
	var listed_starts: Variant = config.get("starts", [])
	if listed_starts is Array:
		for value: Variant in listed_starts:
			var at: Variant = _tile(value)
			if at != null and at not in starts:
				starts.append(at)
	for marker in markers:
		if marker["marker"] == "start" and marker["tile"] not in starts:
			starts.append(marker["tile"])
	if starts.is_empty():
		warnings.append("no player start: the first floor cell is one")
		var floor_tiles: Array[Vector2i] = level["terrain"]["floor"]
		if not floor_tiles.is_empty():
			starts.append(floor_tiles[0])
	# Named spawn points, for links into this level.
	var spawn_points: Dictionary[String, Vector2i] = {}
	var named: Variant = config.get("spawn_points", {})
	if named is Dictionary:
		for spawn_name: String in named:
			var at: Variant = _tile(named[spawn_name])
			if at != null:
				spawn_points[spawn_name] = at
	# Links, on link markers.
	var links: Array[Dictionary] = []
	var listed_links: Variant = config.get("links", [])
	var link_tiles: Array[Vector2i] = []
	for marker in markers:
		if marker["marker"] == "link":
			link_tiles.append(marker["tile"])
	if listed_links is Array:
		for entry: Variant in listed_links:
			var at: Variant = _tile(entry.get("at") if entry is Dictionary else null)
			if at == null or at not in link_tiles:
				warnings.append("a level link in level.json is not on a link marker (%s)" % [entry])
				continue
			links.append({"tile": at, "to_map": str(entry.get("to_map", "")), "to_spawn": str(entry.get("to_spawn", "")),
					"one_way": bool(entry.get("one_way", false)), "closed": bool(entry.get("closed", false)),
					"sealed": str(entry.get("sealed", "")), "hidden": bool(entry.get("hidden", false))})
	for at in link_tiles:
		if links.all(func(link: Dictionary) -> bool: return link["tile"] != at):
			warnings.append("the link marker at %s goes nowhere (no entry in level.json \"links\")" % at)
	var centre: Variant = _tile(config.get("centre"))
	level["neighbours"] = neighbours_from(config, warnings)
	level["places"] = places_from(config, warnings)
	level["terrain"]["camps"] = camps_of(level["places"])
	level["terrain"]["town_places"] = town_places_of(level["places"])
	level["terrain"]["shelters"] = shelters_of(level["places"])
	level["terrain"]["fire_rings"] = fire_rings_of(level["places"])
	level["terrain"]["furrows"] = furrows_from(config, warnings)
	level["rooms"] = rooms_from(config, warnings)
	level["markets"] = markets_from(config, warnings)
	var floor_set := {}
	for cell: Vector2i in level["terrain"]["floor"]:
		floor_set[cell] = true
	level["spots"] = spots_from(config, warnings, floor_set)
	level["forage"] = forage_from(config, warnings)
	level["became"] = became_from(config, warnings)
	level["entities"] = entities
	level["starts"] = starts
	level["spawn_points"] = spawn_points
	level["links"] = links
	level["terrain"]["lair_mouths"] = lair_mouths_of(str(level["terrain"].get("ambience", "")), links)
	level["centre"] = centre if centre != null else starts[0] if not starts.is_empty() else Vector2i.ZERO
	level["display_name"] = str(config.get("name", ""))


## level.json's "regenerate" (decision 465: a level laid again by a
## generator every few days), as {generator (a script in sim/level_gen/,
## "maze" if not said), every_days (at least 1), anchors: [{rect: Rect2i,
## name}] (the cells copied verbatim each generation), monsters: {kind:
## count} (markers the generator lays)}; {} for a level that does not
## regenerate. An anchor with no rect, or a generator name that is no
## plain word, is said in [param warnings].
static func regenerate_from(config: Dictionary, warnings: Array[String]) -> Dictionary:
	var given: Variant = config.get("regenerate")
	if given == null:
		return {}
	if not given is Dictionary:
		warnings.append("\"regenerate\" in level.json is not an object")
		return {}
	var generator := str(given.get("generator", "maze"))
	if not generator.is_valid_identifier():
		warnings.append("\"regenerate\" names a generator %s: a plain word (a script in sim/level_gen/); it is maze" % generator)
		generator = "maze"
	var anchors: Array[Dictionary] = []
	var listed: Variant = given.get("anchors", [])
	if listed is Array:
		for entry: Variant in listed:
			var rect: Variant = town_wall_rect(entry)
			if rect == null:
				warnings.append("an anchor in \"regenerate\" has no \"rect\": [x, y, w, h] (%s)" % [entry])
				continue
			anchors.append({"rect": rect, "name": str(entry.get("name", "anchor %d" % (anchors.size() + 1)))})
	else:
		warnings.append("\"regenerate\" has no anchors list")
	if anchors.is_empty():
		warnings.append("\"regenerate\" has no anchors: nothing of the level is kept between generations")
	var monsters := {}
	var counts: Variant = given.get("monsters", {})
	if counts is Dictionary:
		for kind: Variant in counts:
			monsters[str(kind)] = maxi(int(counts[kind]), 0)
	var out := {"generator": generator, "every_days": maxi(int(given.get("every_days", 3)), 1), "anchors": anchors, "monsters": monsters}
	# The rest of the block is the generator's own (a style, rooms, loops,
	# chests...: docs/levels.md), passed as written.
	for key: Variant in given:
		if str(key) not in out:
			out[str(key)] = given[key]
	return out


## Whether [param cell] lies in one of [param anchors] (regenerate_from's).
static func in_anchors(anchors: Array, cell: Vector2i) -> bool:
	for anchor: Dictionary in anchors:
		if (anchor["rect"] as Rect2i).has_point(cell):
			return true
	return false


## A regenerating level's links, spawn points and starts must sit inside
## an anchor (decision 465: the rest of the map is laid again); one that
## does not is said in [param warnings].
static func _check_anchors(level: Dictionary, warnings: Array[String]) -> void:
	if level["regenerate"].is_empty():
		return
	var anchors: Array = level["regenerate"]["anchors"]
	for link: Dictionary in level["links"]:
		if not in_anchors(anchors, link["tile"]):
			warnings.append("the link at %s to %s is outside every anchor: a generation loses it" % [link["tile"], link["to_map"]])
	var spawn_points: Dictionary = level["spawn_points"]
	for spawn_name: String in spawn_points:
		if not in_anchors(anchors, spawn_points[spawn_name]):
			warnings.append("the spawn point %s at %s is outside every anchor: a generation loses it" % [spawn_name, spawn_points[spawn_name]])
	for start: Vector2i in level["starts"]:
		if not in_anchors(anchors, start):
			warnings.append("the start at %s is outside every anchor: a generation loses it" % [start])


## level.json's "neighbours", {side: map name} ("east": "wilds": walk off
## the east edge, arrive at the west edge of wilds at the same row), with
## sides that are not north, east, south or west said in [param warnings].
## level.json "became" (decision 471): a level entity's marker cell, "x,y"
## (its spawn key, decision 433), -> what it became ("snagfin"). A save's
## entity of that key is handed over (Main._hand_over), not spawned.
static func became_from(config: Dictionary, warnings: Array[String]) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var given: Variant = config.get("became", {})
	if not given is Dictionary:
		warnings.append("level.json \"became\" is not an object of \"x,y\": what it became")
		return out
	for key: Variant in given:
		out[str(key)] = str(given[key])
	return out


static func neighbours_from(config: Dictionary, warnings: Array[String]) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var listed: Variant = config.get("neighbours", {})
	if not listed is Dictionary:
		warnings.append("\"neighbours\" in level.json is not an object")
		return out
	for side: Variant in listed:
		if not SIDES.has(str(side)):
			warnings.append("\"neighbours\" has a side %s: north, east, south or west" % [side])
			continue
		var to := str(listed[side])
		if not to.is_empty():
			out[str(side)] = to
	return out


## level.json's "rooms" (decision 665, ui's side; Jeff: "when you enter the
## room, it says in the mid screen"), key -> {key, name, rects: Array[Rect2i]}:
## the named rooms whose name is said mid-screen as the player walks in,
## read on the client (the level files are its own; nothing on the wire).
## An entry gives "name" and "rect" [x, y, w, h], or "rects" [[x, y, w, h],
## ...], or "cells" [[x, y], ...] (each a cell of its own); one with no
## name or no extent is said in [param warnings] and left out. A room is
## named only where a regeneration cannot move it (an anchored room, or one
## the template fixes); a corridor or a stair has no entry.
static func rooms_from(config: Dictionary, warnings: Array[String]) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var listed: Variant = config.get("rooms", {})
	if not listed is Dictionary:
		warnings.append("\"rooms\" in level.json is not an object")
		return out
	for key: Variant in listed:
		var entry: Variant = listed[key]
		if not entry is Dictionary:
			warnings.append("the room %s is not an object" % [key])
			continue
		var room_name := str(entry.get("name", "")).strip_edges()
		if room_name.is_empty():
			warnings.append("the room %s has no \"name\"" % [key])
			continue
		var rects: Array[Rect2i] = []
		var given: Array = []
		if entry.get("rect") is Array:
			given.append(entry["rect"])
		if entry.get("rects") is Array:
			given.append_array(entry["rects"])
		for rect: Variant in given:
			if rect is Array and (rect as Array).size() == 4 and int(rect[2]) > 0 and int(rect[3]) > 0:
				rects.append(Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3])))
			else:
				warnings.append("the room %s has a rect that is not [x, y, w, h] with a size: %s" % [key, rect])
		if entry.get("cells") is Array:
			for cell: Variant in entry["cells"]:
				var at: Variant = _tile(cell)
				if at == null:
					warnings.append("the room %s has a cell that is not [x, y]: %s" % [key, cell])
				else:
					rects.append(Rect2i(at, Vector2i.ONE))
		if rects.is_empty():
			warnings.append("the room %s has no \"rect\", \"rects\" or \"cells\"" % [key])
			continue
		out[str(key)] = {"key": str(key), "name": room_name, "rects": rects}
	return out


## The key of [param level]'s named room that holds [param cell], "" for
## none (decision 665, ui's side).
static func room_at(level: Dictionary, cell: Vector2i) -> String:
	var rooms: Variant = level.get("rooms", {})
	if not rooms is Dictionary:
		return ""
	for key: String in rooms:
		for rect: Rect2i in rooms[key]["rects"]:
			if rect.has_point(cell):
				return key
	return ""


## The name of where [param cell] is, the one source every screen reads (the arrival card, the
## compass's place line, the big map's title, her greeting; decision 665 amended): the name of the
## named room that holds it, else the level's own name ("" for neither). maps': a room's name
## is rooms.<key>.name, never another.
static func where_name(level: Dictionary, cell: Vector2i) -> String:
	var key := room_at(level, cell)
	if not key.is_empty():
		return str(level["rooms"][key].get("name", ""))
	return str(level.get("display_name", ""))


## level.json's "places", key -> {key, cell, name, kind (PLACE_KINDS), radius
## (cells, at least 1), worth (at least 0), holder (who holds it at the
## start; "nobody" if not said), and town if it works for one (decision 517:
## the key of the stockpile place whose town works it, as a building's
## "town"; a woodlot its woodcutter's, a hunting ground its hunter's)}: the
## places factions hold (Holdings). An entry with no cell, a kind there is
## not, or a town that is no stockpile place here, is said in
## [param warnings].
## Whether a link to another level lies within [param radius] of
## [param at] in [param config] (level.json's): a place at a zone's mouth,
## whose reaching the zone itself counts (804, maps' side, amended).
static func at_a_mouth(at: Vector2i, radius: int, config: Dictionary) -> bool:
	var links: Variant = config.get("links", [])
	if not links is Array:
		return false
	for link: Variant in links:
		if not link is Dictionary or str(link.get("to_map", "")).is_empty():
			continue
		var cell: Variant = _tile(link.get("at"))
		if cell is Vector2i and maxi(absi(cell.x - at.x), absi(cell.y - at.y)) <= radius:
			return true
	return false


## A beast's cave's mouths (795 amended (3)): each link's cell of a
## "cave_lair" level, its way out, where Ambience holds the wind
## (amb.cave_mouth_wind); none in any other level. Each build reads its own
## levels/, so the wire is unchanged.
static func lair_mouths_of(ambience: String, links: Array[Dictionary]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if ambience != "cave_lair":
		return out
	for link: Dictionary in links:
		if link.get("tile") is Vector2i and not out.has(link["tile"]):
			out.append(link["tile"])
	return out


## A camp's fire and who holds it (795 amended (2), sound's side, reading
## 793, maps' side's "mix"): each camp place given a mix, {"at": its cell,
## "mix": "bandit", "trader" or "mixed"}, for Ambience's murmur by the fire.
## A town's places for its worn ground (decision 880): [{key, at, radius, kind,
## town}] for each place a town holds or is in, its watch posts left out
## (their rounds keep to the roads).
static func town_places_of(places: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in places:
		var place: Dictionary = places[key]
		var kind := str(place.get("kind", ""))
		if kind == "post" or not place.get("cell") is Vector2i:
			continue
		var town := str(place.get("town", ""))
		if town.is_empty() and str(place.get("holder", "")) == "town":
			town = key
		if town.is_empty():
			continue
		out.append({"key": key, "at": place["cell"], "radius": int(place.get("radius", 1)), "kind": kind, "town": town})
	return out


static func camps_of(places: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in places:
		var place: Dictionary = places[key]
		if str(place.get("kind", "")) == "camp" and place.has("mix") and place.get("cell") is Vector2i:
			out.append({"at": place["cell"], "mix": str(place["mix"])})
	return out


## The rock shelters drawn at places (798 amended (4): the hills' hill cave):
## [{at, opens}] for each place whose "opens" (the way it faces out, a step
## along x or y) is given; Client3D draws an overhang of rock behind its cell.
static func shelters_of(places: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in places:
		var place: Dictionary = places[key]
		if place.get("opens") is Vector2i and place.get("cell") is Vector2i:
			out.append({"at": place["cell"], "opens": place["opens"]})
	return out


## The fire rings (825, "hill cave rest"): hearths a player may light, each a
## place's "fire_ring" cell, within FIRE_RING_REACH of the place's own (the
## refuge's cell by the ring). Lit, World counts one as fire (World.lit_hearths)
## and the warmed rest (777) warms by it as by a camp's fire.
const FIRE_RING_REACH := 3

static func fire_rings_of(places: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key: String in places:
		var ring: Variant = (places[key] as Dictionary).get("fire_ring")
		if ring is Vector2i and not out.has(ring):
			out.append(ring)
	return out


## A fallow field's furrows (827, terrain's side, maps' farm): level.json
## "furrows", each {"rect": [x, y, w, h], "along": "x" | "y"}, the way its
## rows run; as [{rect: Rect2i, along: Vector2i}]. Drawn only (Client3D's
## ridges of earth and weeds), never solid, never on the wire. A bad entry
## is warned and left out.
static func furrows_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("furrows", [])
	if not listed is Array:
		warnings.append("\"furrows\" in level.json is not a list")
		return out
	for entry: Variant in listed:
		var rect: Variant = entry.get("rect") if entry is Dictionary else null
		var along := str(entry.get("along", "")) if entry is Dictionary else ""
		if not rect is Array or (rect as Array).size() != 4 or along not in ["x", "y"] 				or not (rect as Array).all(func(n: Variant) -> bool: return n is float or n is int) or int(rect[2]) < 1 or int(rect[3]) < 1:
			warnings.append("a furrows entry needs \"rect\" [x, y, w, h] and \"along\" x or y (%s); left out" % [entry])
			continue
		out.append({"rect": Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3])),
				"along": Vector2i(1, 0) if along == "x" else Vector2i(0, 1)})
	return out


## The spots a level's people stand and sit at (the frozen-townsfolk mend, npc's, 2026-11-10;
## maps lays them, builder edits them): level.json's top-level "spots", an array of {"use", "cell",
## "face", "pose", "town", "trade", "pair"}. "use" is what the resident is doing when it takes one
## (SPOT_USES: "work" needs a "trade"; "fire" and "talk" are taken from the square's hours, and a
## shell inn's floor's "inn" and "talk" spots in the inn's, as many goers as it has: 875);
## "face" the cell it faces, one of the eight about "cell"; "pose" SPOT_POSES ("stand" when none);
## "town" the town's place key; "pair" a talk spot's partner's shared id. A spot that breaks a rule
## (its cell off [param floor] when given, another spot's cell, its face not beside it, a use or pose
## unknown, work with no trade, no town) is warned in [param warnings], naming its cell "(x, y)",
## and left out. Out: [{use, cell: Vector2i, face: Vector2i, pose, town, trade, pair}], with "order" (an int, a guard's post's place, 1008) where the entry gives one.
static func spots_from(config: Dictionary, warnings: Array[String], floor: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("spots", [])
	if not listed is Array:
		warnings.append("\"spots\" in level.json is not an array")
		return out
	var taken := {}
	for entry: Variant in listed:
		if not entry is Dictionary:
			warnings.append("a spot in level.json \"spots\" is not an object")
			continue
		var cell: Variant = _tile(entry.get("cell"))
		if not cell is Vector2i:
			warnings.append("a spot in level.json \"spots\" has no \"cell\" [x, y]")
			continue
		var face: Variant = _tile(entry.get("face"))
		var use := str(entry.get("use", ""))
		var pose := str(entry.get("pose", "stand"))
		var town := str(entry.get("town", ""))
		var trade := str(entry.get("trade", ""))
		var why := ""
		if use not in SPOT_USES:
			why = "its use \"%s\" is none of %s" % [use, SPOT_USES]
		elif pose not in SPOT_POSES:
			why = "its pose \"%s\" is none of %s" % [pose, SPOT_POSES]
		elif town.is_empty():
			why = "it names no town"
		elif use == "work" and trade.is_empty():
			why = "a work spot names no trade"
		elif not face is Vector2i or face == cell or absi(face.x - cell.x) > 1 or absi(face.y - cell.y) > 1:
			why = "its face is not one of the eight cells about it"
		elif not floor.is_empty() and not floor.has(cell):
			why = "its cell is not floor"
		elif taken.has(cell):
			why = "another spot is on its cell"
		if not why.is_empty():
			warnings.append("the spot at %s (%s): %s; left out" % [cell, use, why])
			continue
		taken[cell] = true
		var spot := {"use": use, "cell": cell, "face": face, "pose": pose, "town": town, "trade": trade,
			"pair": str(entry.get("pair", ""))}
		if entry.get("order") is int or entry.get("order") is float:
			spot["order"] = int(entry["order"])  # A guard's post's place in the town's order (1008).
		out.append(spot)
	return out


static func places_from(config: Dictionary, warnings: Array[String]) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var listed: Variant = config.get("places", {})
	if not listed is Dictionary:
		warnings.append("\"places\" in level.json is not an object")
		return out
	for key: Variant in listed:
		var entry: Variant = listed[key]
		var at: Variant = _tile(entry.get("at") if entry is Dictionary else null)
		if at == null:
			warnings.append("the place %s has no \"at\" cell" % [key])
			continue
		var kind := str(entry.get("kind", "other"))
		if kind not in PLACE_KINDS:
			warnings.append("the place %s is a %s: one of %s; it is other" % [key, kind, ", ".join(PLACE_KINDS)])
			kind = "other"
		var radius := int(entry.get("radius", PLACE_RADIUS))
		if radius < 1:
			warnings.append("the place %s has a radius under 1: it is 1" % [key])
		out[str(key)] = {"key": str(key), "cell": at, "name": str(entry.get("name", str(key).capitalize())), "kind": kind,
			"radius": maxi(radius, 1), "worth": maxi(int(entry.get("worth", 1)), 0), "holder": str(entry.get("holder", "nobody")),
			"explore": bool(entry["explore"]) if entry.get("explore") is bool else kind in EXPLORE_KINDS and not str(entry.get("name", "")).strip_edges().is_empty()
				and not at_a_mouth(at, maxi(radius, 1), config)}
		# The lore entry it is (811 amended: the Mughouse, lore's last_light), carried for its readers.
		if not str(entry.get("lore_id", "")).is_empty():
			out[str(key)]["lore_id"] = str(entry["lore_id"])
		# A workplace's trade and the cell its worker faces (811 amended (2),
		# npc's ask: the smithy's "smith" at the anvil), so a floor's workplace
		# is found by its trade, not its key.
		if not str(entry.get("trade", "")).strip_edges().is_empty():
			out[str(key)]["trade"] = str(entry["trade"]).strip_edges()
		if entry.has("face"):
			var face: Variant = _tile(entry["face"])
			if face == null:
				warnings.append("the place %s faces %s: not a cell, left out" % [key, entry["face"]])
			else:
				out[str(key)]["face"] = face
		# The name a reached place's gain shows (804, maps' side; voice's), where its name is a where-phrase (613's).
		out[str(key)]["shown"] = str(entry["shown"]).strip_edges() if entry.get("shown") is String and not str(entry["shown"]).strip_edges().is_empty() else out[str(key)]["name"]
		# A rock shelter's way out (798 amended (4)): a step along x or y, else warned and left out.
		if entry.has("opens"):
			var opens: Variant = _tile(entry["opens"])
			if opens is Vector2i and absi(opens.x) + absi(opens.y) == 1:
				out[str(key)]["opens"] = opens
			else:
				warnings.append("the place %s opens %s: not a step along x or y, left out" % [key, entry["opens"]])
		# A fire ring (825): a hearth a player may light, a cell within 3 of the
		# place's own; else warned and left out ("hearth" is a tavern's seat shape).
		if entry.has("fire_ring"):
			var ring: Variant = _tile(entry["fire_ring"])
			var cell: Variant = out[str(key)].get("cell")
			if ring is Vector2i and cell is Vector2i and maxi(absi(ring.x - cell.x), absi(ring.y - cell.y)) <= FIRE_RING_REACH:
				out[str(key)]["fire_ring"] = ring
			else:
				warnings.append("the place %s's fire ring %s: not a cell within %d of the place, left out" % [key, entry["fire_ring"], FIRE_RING_REACH])
		# A refuge's where (613 amended): one of REFUGE_WHERE, else warned and left out.
		if kind == "refuge":
			var where := str(entry.get("where", ""))
			if where in REFUGE_WHERE:
				out[str(key)]["where"] = where
			else:
				warnings.append("the refuge %s has no \"where\" of %s" % [key, ", ".join(REFUGE_WHERE)])
		# A camp's captives from the start (decision 518, npc's): holds [{town, resident, name, trade}], kept when well-formed.
		var holds: Variant = entry.get("holds")
		if holds is Array:
			var kept: Array[Dictionary] = []
			for each: Variant in holds:
				if each is Dictionary and not str(each.get("town", "")).is_empty() and not str(each.get("resident", "")).is_empty():
					kept.append({"town": str(each["town"]), "resident": str(each["resident"]), "name": str(each.get("name", "")), "trade": str(each.get("trade", ""))})
				else:
					warnings.append("the place %s holds an entry with no town or resident: left out" % [key])
			if not kept.is_empty():
				out[str(key)]["holds"] = kept
		elif holds != null:
			warnings.append("the place %s's holds is not a list: left out" % [key])
		if entry.has("mix"):
			if str(entry["mix"]) in CAMP_MIXES:
				out[str(key)]["mix"] = str(entry["mix"])
			else:
				warnings.append("the place %s's mix is not one of %s: left out" % [key, ", ".join(CAMP_MIXES)])
		# A camp's truce with players (799, enemy-ai's side; the Toll Camp): true, else left out.
		if entry.get("truce") == true and kind == "camp":
			out[str(key)]["truce"] = true
		elif entry.has("truce"):
			warnings.append("the place %s's truce is not true on a camp: left out" % [key])
		for shape_key: String in PLACE_SHAPES:
			if not entry.has(shape_key):
				continue
			var shape: Variant = _place_shape(entry[shape_key], PLACE_SHAPES[shape_key])
			if shape == null:
				warnings.append("the place %s's %s is not a %s: left out" % [key, shape_key, PLACE_SHAPES[shape_key]])
			else:
				out[str(key)][shape_key] = shape
	for key: String in out:
		var town := str(listed[key].get("town", ""))
		if town.is_empty():
			continue
		if out.get(town, {}).get("kind") != "stockpile":
			warnings.append("the place %s works for town \"%s\": no stockpile place of that key here; it works for none" % [key, town])
			continue
		out[key]["town"] = town
	return out


## A place's [param value] as PLACE_SHAPES' [param shape] says, else null.
static func _place_shape(value: Variant, shape: String) -> Variant:
	match shape:
		"cell":
			return _tile(value)
		"rect":
			if value is Array and value.size() == 4 and int(value[2]) > 0 and int(value[3]) > 0:
				return Rect2i(int(value[0]), int(value[1]), int(value[2]), int(value[3]))
		"cells":
			if value is Array:
				var cells: Array[Vector2i] = []
				for each: Variant in value:
					var cell: Variant = _tile(each)
					if cell == null:
						return null
					cells.append(cell)
				return cells
	return null


## [param level]'s (Level.load_level's) watch posts (771, buildings' side;
## npc's Main.watch_posts): town id ("<level>/<store key>") -> [{id (the
## place key), rect, brazier (the rect's middle if not said), name}], by
## key; {} for a level with none. A post with no rect or no town is none.
static func posts_of(level: Dictionary) -> Dictionary:
	var out := {}
	var places: Dictionary = level.get("places", {})
	var keys: Array = places.keys()
	keys.sort()
	for key: String in keys:
		var place: Dictionary = places[key]
		if place["kind"] != "post" or not place.has("rect") or not place.has("town"):
			continue
		var town := "%s/%s" % [level.get("name", ""), place["town"]]
		if not out.has(town):
			out[town] = []
		var rect: Rect2i = place["rect"]
		out[town].append({"id": key, "rect": rect, "brazier": place.get("brazier", rect.position + rect.size / 2), "name": place["name"]})
	return out


## [param level]'s taverns (772, buildings' side): town id -> {id, counter
## (the cell the taverner stands at, the place's "at"), rect, seats, hearth
## (null if not said)}; {} for a level with none.
## An interior floor (the tavern zone) keys it by the town its level.json
## names ("town": "wilds/store"), the tavern standing in that town's level.
static func tavern_of(level: Dictionary) -> Dictionary:
	var out := {}
	var places: Dictionary = level.get("places", {})
	var town_of := str(level.get("town", ""))
	for key: String in places:
		var place: Dictionary = places[key]
		if place["kind"] != "tavern" or not (place.has("town") or not town_of.is_empty()):
			continue
		var seats: Array[Vector2i] = []
		seats.assign(place.get("seats", []))
		out[town_of if not town_of.is_empty() else "%s/%s" % [level.get("name", ""), place["town"]]] = {"id": key, "counter": place["cell"],
			"rect": place.get("rect", Rect2i(place["cell"], Vector2i.ONE)), "seats": seats, "hearth": place.get("hearth")}
	return out


## [param level]'s fires to sit at (774; the square's): [{id, cell (the
## pit, a terrain fire cell), rect, seats, town (its id, "" for none)}], by
## key; [] for a level with none.
static func fires_of(level: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var places: Dictionary = level.get("places", {})
	var keys: Array = places.keys()
	keys.sort()
	for key: String in keys:
		var place: Dictionary = places[key]
		if place["kind"] != "fire":
			continue
		var seats: Array[Vector2i] = []
		seats.assign(place.get("seats", []))
		out.append({"id": key, "cell": place["cell"], "rect": place.get("rect", Rect2i(place["cell"], Vector2i.ONE)), "seats": seats,
			"town": "%s/%s" % [level.get("name", ""), place["town"]] if place.has("town") else ""})
	return out


## level.json's "forage" (decision 777; Jeff: "various ground items that
## could be picked up (similar to herbs)"): [{at: [x, y], radius, kinds:
## [item id, ...], per_day, most}], where wild things grow away from any
## town, Forage laying them as it lays a town's herbs; as [{cell, radius
## (cells, at least 1, FORAGE_RADIUS if not said), kinds, per_day
## (FORAGE_PER_DAY), most (FORAGE_MOST)}]. An entry with no cell or no kinds
## is said in [param warnings] and left out.
const FORAGE_RADIUS := 4
const FORAGE_PER_DAY := 1
const FORAGE_MOST := 2


static func forage_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("forage", [])
	if not listed is Array:
		warnings.append("\"forage\" in level.json is not a list")
		return out
	for index in (listed as Array).size():
		var entry: Variant = listed[index]
		var at: Variant = _tile(entry.get("at") if entry is Dictionary else null)
		var kinds: Variant = entry.get("kinds", []) if entry is Dictionary else null
		if at == null or not kinds is Array or (kinds as Array).is_empty():
			warnings.append("forage patch %d has no \"at\" cell or no kinds: left out" % index)
			continue
		var ids: Array[String] = []
		for kind: Variant in kinds:
			ids.append(str(kind))
		out.append({"cell": at, "radius": maxi(int(entry.get("radius", FORAGE_RADIUS)), 1), "kinds": ids,
			"per_day": maxi(int(entry.get("per_day", FORAGE_PER_DAY)), 0), "most": maxi(int(entry.get("most", FORAGE_MOST)), 0)})
	return out


## The cell under a camp's fire ring (decision 777): a building of kind
## "camp" (649) has its fire CAMP_FIRE_OUT in from its middle toward its
## front, as BuildingComposer._camp draws prop.campfire there; NO_CELL for
## any other building. The warmed rest (Main._warm_rests) and the client's
## drying (pc-character's 775) read it.
const CAMP_FIRE_OUT := 1.0


static func camp_fire(building: Dictionary) -> Vector2i:
	if str(building.get("kind", "")) != "camp" or not building.has("rect"):
		return Vector2i(-1, -1)
	var rect: Rect2i = building["rect"]
	var facing: Vector2i = building.get("facing", Vector2i(0, 1))
	var middle := Vector2(rect.size - Vector2i.ONE) * 0.5 + Vector2(facing) * CAMP_FIRE_OUT
	return rect.position + Vector2i(middle.round())


## level.json's "markets", key -> {key, cell, name}: where trade routes end
## that are no town's store (decision 504; "the castle market"), a cell a
## caravan walks to, priced by economy. Its id is "market:<key>". An entry
## with no cell is said in [param warnings].
static func markets_from(config: Dictionary, warnings: Array[String]) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var listed: Variant = config.get("markets", {})
	if not listed is Dictionary:
		warnings.append("\"markets\" in level.json is not an object")
		return out
	for key: Variant in listed:
		var entry: Variant = listed[key]
		var at: Variant = _tile(entry.get("at") if entry is Dictionary else null)
		if at == null:
			warnings.append("the market %s has no \"at\" cell" % [key])
			continue
		out[str(key)] = {"key": str(key), "cell": at, "name": str(entry.get("name", "the %s market" % key))}
	return out


## A level's safe paths (decision 763; Jeff: "zones need to have safe paths with
## activities not too far off the paths"; maps' audit, C:/dev/review/lands/
## safe_paths): its road curves' cells on its floor, and the layout's dirt
## tracks: dirt a 3 x 3 opening takes away (thin, not a cleared patch), not
## within 2 cells of anything not floor (a river's or pool's bank), in
## 8-connected runs of TRACK_RUN cells or more; a ford (776: a stream waded
## anywhere) is no dirt and counts as water for a bank. A level with no road
## curves (the forest) has its dirt for paths. For what keeps off them (economy's
## dens) and what should sit near them. From a parsed level's [param terrain].
static func safe_paths(terrain: Dictionary) -> Dictionary[Vector2i, bool]:
	var floor: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain["floor"]:
		floor[cell] = true
	var out: Dictionary[Vector2i, bool] = {}
	var roads: Array = terrain.get("roads", [])
	for road: Dictionary in roads:
		for cell: Vector2i in Curves.cells(road["curve"], false):
			if floor.has(cell):
				out[cell] = true
	var fords: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("fords", []):
		fords[cell] = true
	var dirt: Dictionary[Vector2i, bool] = {}
	var kinds: Dictionary = terrain["kinds"]
	for cell: Vector2i in kinds:
		if kinds[cell] == "dirt" and floor.has(cell) and not fords.has(cell):
			dirt[cell] = true
	if roads.is_empty():
		out.merge(dirt)
		return out
	var opened: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in dirt:
		var whole := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if not dirt.has(cell + Vector2i(dx, dy)):
					whole = false
		if whole:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					opened[cell + Vector2i(dx, dy)] = true
	var thin: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in dirt:
		if opened.has(cell):
			continue
		var bank := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if not floor.has(cell + Vector2i(dx, dy)) or fords.has(cell + Vector2i(dx, dy)):
					bank = true
		if not bank:
			thin[cell] = true
	var seen: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in thin:
		if seen.has(start):
			continue
		seen[start] = true
		var run: Array[Vector2i] = [start]
		var head := 0
		while head < run.size():
			var at := run[head]
			head += 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var next := at + Vector2i(dx, dy)
					if thin.has(next) and not seen.has(next):
						seen[next] = true
						run.append(next)
		if run.size() >= TRACK_RUN:
			for cell in run:
				out[cell] = true
	return out


## The places [param buildings] make (BUILDING_PLACES; decision 372), put
## in [param places]: a temple and a healer's hut, where the fallen come
## back (economy), each a place of its kind on the cell outside the middle
## of its front, held by nobody, worth nothing, keyed "<kind>@x,y". Made
## from the building, so moving or taking it away in the editor or builder
## moves or takes the place; a key level.json's places already has is left
## as it is.
static func building_places(buildings: Array, places: Dictionary) -> void:
	for building: Dictionary in buildings:
		var kind := str(BUILDING_PLACES.get(building["slot"], building.get("place", "")))
		if kind.is_empty():
			continue
		var cell: Vector2i = building.get("front", front_cell(building["rect"], building["facing"]))
		var key := "%s@%d,%d" % [kind, cell.x, cell.y]
		if not places.has(key):
			places[key] = {"key": key, "cell": cell, "name": kind.replace("_", " ").capitalize(), "kind": kind,
				"radius": 1, "worth": 0, "holder": "nobody"}


## The cell just outside the middle of [param rect]'s side facing
## [param facing] (a building's front: where its door opens onto).
static func front_cell(rect: Rect2i, facing: Vector2i) -> Vector2i:
	var middle := rect.position + (rect.size - Vector2i.ONE) / 2
	match facing:
		Vector2i(0, 1):
			return Vector2i(middle.x, rect.end.y)
		Vector2i(0, -1):
			return Vector2i(middle.x, rect.position.y - 1)
		Vector2i(1, 0):
			return Vector2i(rect.end.x, middle.y)
		Vector2i(-1, 0):
			return Vector2i(rect.position.x - 1, middle.y)
	return middle


## What kind of place level.json [param config] is, one of DayNight.ZONES
## (decision 291): its "zone"; else "outdoors" for the older
## "outdoor": true, else "indoors".
static func zone_of(config: Dictionary) -> String:
	var zone := str(config.get("zone", ""))
	if zone in DayNight.ZONES:
		return zone
	return "outdoors" if bool(config.get("outdoor", false)) else "indoors"


## level.json's "clearings", [{centre: [x, y], radius}] (decision 466):
## open ground under a canopy, as {centre: Vector2, radius: float}; a bad
## entry is left out and said in [param warnings].
static func clearings_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in config.get("clearings", []):
		if entry is Dictionary and entry.get("centre") is Array and (entry["centre"] as Array).size() == 2 				and float(entry.get("radius", 0.0)) > 0.0:
			out.append({"centre": Vector2(float(entry["centre"][0]), float(entry["centre"][1])), "radius": float(entry["radius"])})
		else:
			warnings.append("a clearing in level.json is not {centre: [x, y], radius}: left out (%s)" % [entry])
	return out


## level.json's "ambience" (795 amended): how the level sounds where its
## zone alone would not say, one of AMBIENCES ("" its zone's, "cave_lair" a
## beast's cave, "thicket" a lair under the sky); another is said in
## [param warnings] and taken as "". Read by the client's Ambience.
const AMBIENCES: Array[String] = ["", "cave_lair", "thicket"]


static func ambience_from(config: Dictionary, warnings: Array[String]) -> String:
	var ambience := str(config.get("ambience", ""))
	if ambience in AMBIENCES:
		return ambience
	warnings.append("level.json's \"ambience\" is not one of %s: left as the zone's (%s)" % [AMBIENCES, ambience])
	return ""


## level.json's "skylights", [{at: [x, y], radius}] (decision 797): a gap
## in a cave's roof over [at], its light falling on the cells within radius
## (SKYLIGHT_RADIUS cells), as {at: Vector2i, radius: float}; a bad entry is
## left out and said in [param warnings]. Indoors only (Fields, Client3D).
const SKYLIGHT_RADIUS := Vector2(1.0, 4.0)


static func skylights_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in config.get("skylights", []):
		if entry is Dictionary and entry.get("at") is Array and (entry["at"] as Array).size() == 2:
			var radius := clampf(float(entry.get("radius", 2.0)), SKYLIGHT_RADIUS.x, SKYLIGHT_RADIUS.y)
			out.append({"at": Vector2i(int(entry["at"][0]), int(entry["at"][1])), "radius": radius})
		else:
			warnings.append("a skylight in level.json is not {at: [x, y], radius}: left out (%s)" % [entry])
	return out


## The cells a skylight lights, each with its share of the gap's light:
## 1 out to half the radius, falling to SKYLIGHT_EDGE at the radius.
const SKYLIGHT_EDGE := 0.4


static func skylit_cells(skylights: Array) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	for skylight: Dictionary in skylights:
		var at: Vector2i = skylight["at"]
		var radius := float(skylight["radius"])
		var reach := ceili(radius)
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var gone := Vector2(dx, dy).length()
				if gone > radius:
					continue
				var share := 1.0 if gone <= radius * 0.5 else lerpf(1.0, SKYLIGHT_EDGE, (gone - radius * 0.5) / (radius * 0.5))
				var cell := at + Vector2i(dx, dy)
				out[cell] = maxf(out.get(cell, 0.0), share)
	return out


## level.json's "mouths", [{at: [x, y], reach, toward: [dx, dy]}] (797
## amended): a cave's mouth, open to the sky, at [at] (its
## way out, as Hollowfell's link, 790), the day's light coming in along
## [toward] (a step into the cave; when not given, the side whose floor
## goes on while the other doesn't) up to [reach] (MOUTH_REACH) cells, as
## {at: Vector2i, toward: Vector2i, reach: int}. A bad entry is left out and
## said in [param warnings]. Indoors only (Fields, Client3D).
const MOUTH_REACH := Vector2i(2, 8)
const MOUTH_STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func mouths_from(config: Dictionary, floor_tiles: Array, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var floor := {}
	for cell: Vector2i in floor_tiles:
		floor[cell] = true
	for entry: Variant in config.get("mouths", []):
		if not (entry is Dictionary and entry.get("at") is Array and (entry["at"] as Array).size() == 2):
			warnings.append("a mouth in level.json is not {at: [x, y], reach}: left out (%s)" % [entry])
			continue
		var at := Vector2i(int(entry["at"][0]), int(entry["at"][1]))
		var toward := Vector2i.ZERO
		var given: Variant = entry.get("toward")
		if given is Array and (given as Array).size() == 2:
			toward = Vector2i(signi(int(given[0])), signi(int(given[1])))
			if toward.x != 0 and toward.y != 0:
				toward = Vector2i.ZERO
		else:
			for step: Vector2i in MOUTH_STEPS:
				if floor.has(at + step) and not floor.has(at - step):
					toward = step
					break
		if toward == Vector2i.ZERO:
			warnings.append("a mouth in level.json at %s has no way in (give \"toward\" as one step): left out" % [at])
			continue
		var reach := clampi(int(entry.get("reach", 5)), MOUTH_REACH.x, MOUTH_REACH.y)
		out.append({"at": at, "toward": toward, "reach": reach})
	return out


## The cells a mouth's daylight reaches, each with its share: walked over
## [param floor_tiles] from the mouth (so no wall lets it through), never
## back past it, 1 for the first step in, falling to MOUTH_EDGE at its reach.
const MOUTH_EDGE := 0.2


static func mouth_cells(mouths: Array, floor_tiles: Array) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	if mouths.is_empty():
		return out
	var floor := {}
	for cell: Vector2i in floor_tiles:
		floor[cell] = true
	for mouth: Dictionary in mouths:
		var at: Vector2i = mouth["at"]
		var toward: Vector2i = mouth["toward"]
		var reach := int(mouth["reach"])
		var steps := {at: 0}
		var frontier: Array[Vector2i] = [at]
		while not frontier.is_empty():
			var cell: Vector2i = frontier.pop_front()
			var step := int(steps[cell])
			var share := 1.0 if step <= 1 else lerpf(1.0, MOUTH_EDGE, float(step - 1) / float(maxi(1, reach - 1)))
			out[cell] = maxf(out.get(cell, 0.0), share)
			if step >= reach:
				continue
			for next_step: Vector2i in MOUTH_STEPS:
				var next := cell + next_step
				if steps.has(next) or not floor.has(next) or (next.x - at.x) * toward.x + (next.y - at.y) * toward.y < 0:
					continue
				steps[next] = step + 1
				frontier.append(next)
	return out


## The kind of level.json [param config]'s canopy (CANOPY_KINDS), "" for a
## level without one; one not known is said and read as evergreen.
static func canopy_kind(config: Dictionary, warnings: Array[String]) -> String:
	if not config.has("canopy"):
		return ""
	var kind := str((config["canopy"] as Dictionary).get("kind", "evergreen")) if config["canopy"] is Dictionary else "evergreen"
	if kind not in CANOPY_KINDS:
		warnings.append("\"canopy\" kind in level.json is %s, one of %s: it is evergreen" % [kind, ", ".join(CANOPY_KINDS)])
		kind = "evergreen"
	return kind


## Each cell's canopy cover, 0..1, from the trunks (the VOID cells of
## [param codes], a map [param cells] across): {cell: cover}, the cells
## with none left out. The same on every peer, from the same layout.
static func canopy_from(codes: PackedInt32Array, cells: Vector2i, clearings: Array[Dictionary]) -> Dictionary[Vector2i, float]:
	var cover: Dictionary[Vector2i, float] = {}
	var reach := ceili(CANOPY_REACH)
	for y in cells.y:
		for x in cells.x:
			if codes[y * cells.x + x] != VOID:
				continue
			for dy in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					var cell := Vector2i(x + dx, y + dy)
					var d := Vector2(dx, dy).length()
					if d < CANOPY_REACH and cell.x >= 0 and cell.y >= 0 and cell.x < cells.x and cell.y < cells.y:
						cover[cell] = minf(cover.get(cell, 0.0) + 1.0 - d / CANOPY_REACH, 1.0)
	for clearing in clearings:
		var centre: Vector2 = clearing["centre"]
		var radius: float = clearing["radius"]
		for cell: Vector2i in cover.keys():
			if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(centre) < radius:
				cover.erase(cell)
	return cover


## The lore region level.json [param config] is in (its "region": an entry
## of type "region" in levels/lore/regions.json), "town_lands" if it names
## none; one that is no lore region is said in [param warnings] and read
## as town_lands. Weather is chosen by it (Weather).
static func region_of(config: Dictionary, warnings: Array[String] = []) -> String:
	var region := str(config.get("region", DEFAULT_REGION))
	var entry: Variant = Lore.entries().get(region)
	if entry is Dictionary and entry.get("type") == "region":
		return region
	warnings.append("\"region\" in level.json is %s, which is no lore region: it is %s" % [region, DEFAULT_REGION])
	return DEFAULT_REGION


## level.json's "buildings", [{slot, at: its footprint's top-left cell,
## facing: [dx, dy], the side its front is on}], as {slot, cell, facing
## (Vector2i), rect (the footprint, Rect2i), use and town (its link to
## the town's records, "" if none: _link)}. A building stands only on
## floor (water, for ON_WATER's) of one height, clear of the others (a
## STANDS_INSIDE one wholly inside one of its kinds instead): one that does
## not, or of a slot there is not, is left out and said in [param warnings]; one whose outline has open edges stands, said (a shed
## may be open; a well has no walls; an OPEN_AIR one's gate is a gap).
static func buildings_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("buildings", [])
	if not listed is Array:
		warnings.append("\"buildings\" in level.json is not a list")
		return out
	var codes := building_codes(listed, config.get("building_codes", {}))
	var index := -1
	var ground: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain["floor"]:
		ground[cell] = true
	var wet: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("water", []):
		wet[cell] = true
	var taken: Dictionary[Vector2i, bool] = {}
	# The cells a kind building stands on, by its kind, for STANDS_INSIDE.
	var kind_at: Dictionary[Vector2i, String] = {}
	var linked := {}
	for entry: Variant in listed:
		index += 1
		var rect: Variant = building_rect(entry)
		if rect == null:
			warnings.append("the building %s has no \"at\" cell, or no slot of %s or kind of %s" % [entry, ", ".join(BUILDINGS.keys()), ", ".join(kinds().keys())])
			continue
		var blocks: Array[Rect2i] = building_blocks(entry)
		var cells := _union(blocks)
		var what := str(entry.get("slot", entry.get("kind", "")))
		var on_water := str(entry.get("slot", "")) in ON_WATER
		if str(entry.get("slot", "")) in SPANS_WATER:
			var bridge := _bridge(entry, rect, cells, terrain, wet, ground, taken, warnings)
			if not bridge.is_empty():
				out.append(bridge)
			continue
		var under := wet if on_water else ground
		# A BANKED one stands on its whole plot, its bank's ring too (718).
		var stands_on := rect_cells(rect) if BANKED.has(what) else cells
		var within: Array = STANDS_INSIDE.get(what, [])
		var bad := stands_on.filter(func(cell: Vector2i) -> bool:
			return not under.has(cell) or (str(kind_at.get(cell, "")) not in within if not within.is_empty() else taken.has(cell)))
		if bad.is_empty():
			bad = _uneven(terrain, stands_on)
		if not bad.is_empty():
			warnings.append("the %s at %s is not all on %s of one height (%s): left out" % [what, rect.position,
				"water" if on_water else "the floor inside a %s" % " or ".join(within) if not within.is_empty() else "clear floor", bad[0]])
			continue
		for cell in stands_on:
			taken[cell] = true
			kind_at.erase(cell)
			if entry.has("kind"):
				kind_at[cell] = str(entry["kind"])
		if on_water:
			# Its water is the well's, not a pool (805 amended (11), animation's
			# clip: a perch from Umbrage's well): World.fish_waters_of skips it.
			var covered: Array = terrain.get("covered_water", [])
			covered.append_array(stands_on)
			terrain["covered_water"] = covered
		var open: Array[Vector3i] = []
		# A kind's own open edges (its "open": a forge's front) are meant so.
		var meant: Array[Vector3i] = []
		if entry.has("kind"):
			meant = kind_open(entry)
		for key in blocks_outline(cells) if not on_water and not str(entry.get("slot", "")) in OPEN_AIR and not str(entry.get("slot", "")) in SOLID else []:
			if not terrain["edges"].has(key) and not key in meant:
				open.append(key)
		if not open.is_empty():
			warnings.append("the %s at %s has %d open edges on its outline (%s)" % [what, rect.position, open.size(), open[0]])
		var building := {"slot": str(entry.get("slot", "")), "cell": rect.position, "facing": building_facing(entry), "rect": rect,
			"blocks": blocks, "use": "", "town": "", "code": codes[index]}
		# Which of its slot's variants, and a free turn (degrees) over its
		# facing's (decision 567: a ring of stones, each its own).
		if entry.get("variant") is float or entry.get("variant") is int:
			building["variant"] = maxi(1, int(entry["variant"]))
		if entry.get("yaw") is float or entry.get("yaw") is int:
			building["yaw"] = float(entry["yaw"])
		# Words cut in its face, and the way they point (800).
		if entry.get("carved") is String and str(entry["carved"]).strip_edges() != "":
			building["carved"] = str(entry["carved"]).strip_edges().left(CARVED_MAX)
			if str(entry.get("arrow", "")) in CARVED_ARROWS:
				building["arrow"] = str(entry["arrow"])
		# A BANKED one's door opens onto its approach, inside its plot (718).
		if BANKED.has(what):
			building["front"] = front_cell(blocks[0], building["facing"])
		if entry.has("kind"):
			_kind_of(building, entry)
			# Its inner walls and door (998) drawn in the level's own walls, as its outline is.
			var inner: Dictionary = building.get("inner", {})
			var unlike := inner.keys().filter(func(key: Vector3i) -> bool: return int(terrain["edges"].get(key, Terrain.Edge.OPEN)) != int(inner[key]))
			if not unlike.is_empty():
				warnings.append("the %s at %s has %d inner edges not as its kind's walls and door (%s)" % [what, rect.position, unlike.size(), unlike[0]])
		_link(building, entry, config, linked, warnings)
		if entry.has("level_link"):
			building["level_link"] = entry["level_link"]
		if entry.has("level_links"):
			building["level_links"] = entry["level_links"]
		# A shell (the tavern zone): its inside is the level named, its
		# beds that level's building's (Level.storeys_of), none of its own.
		if not str(entry.get("inside", "")).is_empty():
			building["inside"] = str(entry["inside"])
		# A player's house (737): labelled "Your house" to every viewer.
		if bool(entry.get("home", false)):
			building["home"] = true
		# The trade it houses first (npc's owners, TASK 98: Main._house gives its beds that trade's folk first), kept as given.
		if entry.has("home_for"):
			building["home_for"] = str(entry["home_for"])
		var beds := beds_in(building, terrain)
		if not beds.is_empty():
			building["beds"] = beds
		out.append(building)
	return out


## Bridge [param entry] over [param cells] ([param rect]) checked: water
## (or a ford) all of it, clear of other buildings, a floor cell of one
## height beyond each end along its facing (the banks); the parsed building
## with "height" (the banks') and "banks" (the cells before its first and
## after its last), or {} and said in [param warnings]. Level banks only
## for now: heights are whole levels, and a ramp between two is a stair's.
static func _bridge(entry: Dictionary, rect: Rect2i, cells: Array[Vector2i], terrain: Dictionary, wet: Dictionary, ground: Dictionary,
		taken: Dictionary, warnings: Array[String]) -> Dictionary:
	var fords: Array = terrain.get("fords", [])
	var bad := cells.filter(func(cell: Vector2i) -> bool: return not (wet.has(cell) or cell in fords) or taken.has(cell))
	if not bad.is_empty():
		warnings.append("the bridge at %s is not all over water (%s): left out" % [rect.position, bad[0]])
		return {}
	var facing := building_facing(entry)
	var along := Vector2i(absi(facing.x), absi(facing.y))
	var first := rect.position - along
	var last := rect.position + Vector2i((rect.size.x - 1) * along.x, (rect.size.y - 1) * along.y) + along
	var banks: Array[Vector2i] = []
	var width := rect.size.x if along.y != 0 else rect.size.y
	for across in width:
		var side := Vector2i(across, 0) if along.y != 0 else Vector2i(0, across)
		banks.append(first + side)
		banks.append(last + side)
	var height: int = terrain["heights"].get(banks[0], 0)
	for bank in banks:
		if not ground.has(bank) or wet.has(bank) or bank in fords:
			warnings.append("the bridge at %s does not end on a bank at %s: left out" % [rect.position, bank])
			return {}
	var uneven := _uneven(terrain, banks)
	if not uneven.is_empty():
		warnings.append("the bridge at %s has banks of two heights (%s): left out (level banks only)" % [rect.position, uneven[0]])
		return {}
	for cell in cells:
		taken[cell] = true
	var blocks: Array[Rect2i] = [rect]
	return {"slot": BRIDGE, "cell": rect.position, "facing": facing, "rect": rect, "blocks": blocks, "use": "", "town": "",
		"height": height, "elevation": _elevation(terrain, banks[0]), "banks": [first, last]}


## The cells of [param cells] off a pad (Relief.flat, decision 525): []
## if they lie within Relief.PAD_FLAT of each other, else the one furthest
## from the first. A terrain with no relief compares whole levels.
static func _uneven(terrain: Dictionary, cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not terrain.has("relief"):
		var height: int = terrain["heights"].get(cells[0], 0)
		for cell: Vector2i in cells:
			if terrain["heights"].get(cell, 0) != height:
				out.append(cell)
				break
		return out
	if Relief.flat(terrain["relief"], terrain["relief_size"], cells):
		return out
	var base := _elevation(terrain, cells[0])
	var furthest: Vector2i = cells[0]
	for cell: Vector2i in cells:
		if absf(_elevation(terrain, cell) - base) > absf(_elevation(terrain, furthest) - base):
			furthest = cell
	out.append(furthest)
	return out


## [param terrain]'s elevation at [param cell] in metres (its relief, else
## its whole levels).
static func _elevation(terrain: Dictionary, cell: Vector2i) -> float:
	if terrain.has("relief"):
		return Relief.at(terrain["relief"], terrain["relief_size"], cell)
	return int(terrain["heights"].get(cell, 0)) * Relief.LEVEL_M


## The dungeon rule on width (612, Jeff: "the game is a multiplayer game
## with companions"; a player, their companion and a second player pass
## each other): no passage one cell wide. Of [param cells] (floor), those
## in a single-width run two cells or longer: a cell is narrow along an
## axis when neither side across it is open ([param open]: (cell,
## direction) -> whether a step that way is floor through no wall; a door
## counts as open) and a step along it is; two narrow cells joined along
## their axis make a run. A dead end a cell deep (an alcove, a niche, the
## hidden door's stair cell) is a run of one, allowed; a doorway is a door
## edge, not a cell, so a door between two wide spaces is allowed too.
static func narrow_runs_by(cells: Array[Vector2i], open: Callable) -> Dictionary[Vector2i, int]:
	var narrow: Dictionary[Vector2i, int] = {}  # Cell -> 0 (along x) or 1 (along y).
	for cell in cells:
		var east: bool = open.call(cell, Vector2i(1, 0))
		var west: bool = open.call(cell, Vector2i(-1, 0))
		var south: bool = open.call(cell, Vector2i(0, 1))
		var north: bool = open.call(cell, Vector2i(0, -1))
		if not north and not south and (east or west):
			narrow[cell] = 0
		elif not east and not west and (north or south):
			narrow[cell] = 1
	var out: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in narrow:
		var along := Vector2i(1, 0) if narrow[cell] == 0 else Vector2i(0, 1)
		if narrow.get(cell + along, -1) == narrow[cell] and open.call(cell, along):
			out[cell] = narrow[cell]
			out[cell + along] = narrow[cell]
	return out


## narrow_runs_by over a parsed level's [param terrain] (floor and edges):
## the cells of its single-width runs, in order; empty when it keeps the
## width rule.
static func narrow_runs(terrain: Dictionary) -> Array[Vector2i]:
	var floor := {}
	var cells: Array[Vector2i] = []
	for cell: Vector2i in terrain.get("floor", []):
		floor[cell] = true
		cells.append(cell)
	var edges: Dictionary = terrain.get("edges", {})
	var heights: Dictionary = terrain.get("heights", {})
	var stairs: Dictionary = terrain.get("stairs", {})
	# A step is open across no wall edge and no ledge: the same height, or a
	# stair climbing that way (580 step 3: a raised dais's sides are ledges).
	var open := func(cell: Vector2i, direction: Vector2i) -> bool:
		var next := cell + direction
		if not floor.has(next) or int(edges.get(Terrain.edge_key(cell, direction), Terrain.Edge.OPEN)) == Terrain.Edge.WALL:
			return false
		if int(heights.get(cell, 0)) == int(heights.get(next, 0)):
			return true
		return stairs.get(cell) == direction or stairs.get(next) == -direction
	var out: Array[Vector2i] = []
	out.assign(narrow_runs_by(cells, open).keys())
	out.sort()
	return out


## The kinds a burial niche may be (608): art-kit's wall.crypt.niche_a
## (arches), _b (shelves), _c (hollows), _d (columbarium cells), and
## "hidden", the first hall's hidden door (wall.crypt.cracked till found,
## wall.crypt.niche_open after).
const NICHE_KINDS: Array[String] = ["a", "b", "c", "d", "hidden"]


## level.json's "niches" (608, dungeon's barrow; 542 amended's alcove cells
## before): [[x, y, dx, dy, kind, variant], ...], a burial niche cut into a
## wall edge: (x, y) the room's floor cell before it, (dx, dy) the step
## onto the wall (a wall edge with rock behind it; for kind "hidden" a door
## edge with its alcove, a floor cell, behind), kind one of NICHE_KINDS,
## variant 1 or 2; as [{cell, out: the step out of the wall into the room,
## edge: the Terrain edge key, kind, variant}] for terrain to draw the
## wall.crypt piece on, its +x toward the cell, and for World to know what
## a step into that edge presses on. One that is no floor, whose step is
## not one to a side, whose kind or variant is none, or whose edge is not
## such a wall (or door) is said in [param warnings] and left out.
static func niches_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("niches", [])
	if not listed is Array:
		warnings.append("\"niches\" in level.json is not a list")
		return out
	var floor := {}
	for cell: Vector2i in terrain.get("floor", []):
		floor[cell] = true
	var edges: Dictionary = terrain.get("edges", {})
	for index in (listed as Array).size():
		var entry: Variant = listed[index]
		if not entry is Array or (entry as Array).size() != 6:
			warnings.append("niche %d is not [x, y, dx, dy, kind, variant]: left out" % index)
			continue
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		var way := Vector2i(int(entry[2]), int(entry[3]))
		var kind := str(entry[4])
		var variant := int(entry[5])
		if not floor.has(cell) or absi(way.x) + absi(way.y) != 1 or kind not in NICHE_KINDS or variant < 1 or variant > 2:
			warnings.append("niche %d at %s (step %s, kind %s, variant %d) is no floor, no side, no kind or no variant: left out" % [index, cell, way, kind, variant])
			continue
		var hidden := kind == "hidden"
		var key := Terrain.edge_key(cell, way)
		if int(edges.get(key, Terrain.Edge.OPEN)) != (Terrain.Edge.DOOR if hidden else Terrain.Edge.WALL) or floor.has(cell + way) != hidden:
			warnings.append("niche %d at %s (step %s) is on no wall with rock behind it%s: left out" % [index, cell, way, " (the hidden one: a door with its alcove behind)" if hidden else ""])
			continue
		out.append({"cell": cell, "out": -way, "edge": key, "kind": kind, "variant": variant})
	return out


## The decor kinds (647; 658): kind -> {sits, variants, faced}: how a piece
## of art-kit's prop.<kind> sits on its floor cell, how many variants the
## slot has, and (a flat piece) whether its step may name the way its front
## faces. "flat" lies on the cell ((0, 0): a moss_patch's yaw rolled by the
## cell, a fallen guard's too; a side: the way the piece's +z faces, a
## fallen guard's only); "wall" along a wall edge's foot, rock behind it
## (a moss_strip); "edge" on any edge of the cell, wall, open or a fence's,
## indoors or out, seen from the cell (a grave_fence, 654: maps lays each
## run from one side, so the piece's one post is shared along it);
## "corner" in a cell's corner where two walls meet (a web_corner);
## "niche" across an open burial niche's mouth (a web_niche). Decor is
## drawn, never solid, never on the wire's meaning: a client without the
## slot skips the piece. The mine's (769) may also say how it is hung:
## "lift" (metres up), "inset" (metres back from its edge into the cell),
## "front": "z" (a wall piece whose +z faces out of the wall, the lamp's
## bracket behind it, not +x), "posts" (a span's slot stood at each end,
## the beam's). A wall piece may be "wide" (811 amended: the Mughouse's
## hearth): that many cells along its wall from its cell, east or south,
## each walled on the same side, drawn at their middle. A kind with
## "seat" is sat on (875, maps' side): a sit spot on its cell is seated,
## and builder's spot tool says nothing of the ground (BuilderSession.seat_at).
## A flat faced kind with "diagonal" (774 amended (5): the square fire's log
## seats) may take a diagonal step as well as a side, its +z turned that way.
const DECOR_KINDS: Dictionary[String, Dictionary] = {
	"moss_patch": {"sits": "flat", "variants": 3, "faced": false},
	"moss_strip": {"sits": "wall", "variants": 2},
	"web_corner": {"sits": "corner", "variants": 2},
	"web_niche": {"sits": "niche", "variants": 2},
	"fallen_guard": {"sits": "flat", "variants": 2, "faced": true},
	"grave_fence": {"sits": "edge", "variants": 3},
	"rune_strip": {"sits": "wall", "variants": 2},
	# The crypt's (806 amended): bones heaped in the ossuary; a carving on a
	# tomb's wall, the words of it in level.json "carvings" (the rune strip's
	# piece until art-kit's own). 806 amended (3), art-kit's set: skulls and
	# long bones stacked against the ossuary's walls; candles in the chapel;
	# roots come down a collapsed gallery's end; the first hall's light shaft
	# under the temple yard's grate (its "skylights" entry, 797). The wall
	# pieces stand in the cell, their backs (-z) to the wall.
	"bones": {"sits": "flat", "variants": 1, "faced": true, "slot": "prop.set_bone_heap"},
	"carving": {"sits": "wall", "variants": 1, "slot": "prop.rune_strip"},
	"ossuary_stack": {"sits": "wall", "variants": 1, "front": "z", "inset": 0.5, "slot": "prop.set_ossuary_stack"},
	"candles": {"sits": "flat", "variants": 1, "faced": false, "slot": "prop.candles"},
	# 608 amended (3) (the Umbrage crypt follow-up): the hidden niche's tell,
	# candles at the cracked wall's foot, their flames bent out by the draft
	# (art-kit's piece in web_niche's frame); "on": "hidden", the one niche
	# kind it sits on, and only there.
	"candle_draft": {"sits": "niche", "variants": 1, "slot": "prop.candle_draft", "on": "hidden"},
	"collapse_roots": {"sits": "wall", "variants": 1, "front": "z", "inset": 0.5, "slot": "prop.collapse_roots"},
	"light_shaft": {"sits": "flat", "variants": 1, "faced": false, "slot": "prop.set_light_shaft"},
	# castle_halls' relief hall (806 (c), art-kit's c7539ec7): a dwarven band at
	# the forge in worn relief, its back to the wall; its words, if any, in "carvings".
	"relief": {"sits": "wall", "variants": 1, "front": "z", "inset": 0.5, "slot": "prop.carved_relief"},
	# Hollowfell's miners' shrine (790 amended (3); art-kit 4bc722a8): its back to the drift's wall.
	"miners_shrine": {"sits": "wall", "variants": 1, "front": "z", "inset": 0.5, "slot": "prop.set_miners_shrine"},
	# The mine's (decision 769): an arch or a beam spans a way from wall to
	# wall ("span"), art-kit's piece by the width it spans; track a cell a
	# piece, faced the way it runs; a lamp hung on a wall.
	"mine_arch": {"sits": "span", "variants": 1, "slot": "mine.arch_%d", "widths": [3, 5]},
	"mine_beam": {"sits": "span", "variants": 1, "slot": "mine.beam_8", "widths": [3, 10], "lift": 2.7, "posts": "mine.post"},
	"mine_track": {"sits": "flat", "variants": 3, "faced": true, "slots": ["mine.track", "mine.track_bend", "mine.track_end"]},
	"mine_lamp": {"sits": "wall", "variants": 1, "front": "z", "inset": 0.185, "lift": 1.6},
	# The hills' stories and roadside sights (778): lying on the ground, faced.
	"campfire_cold": {"sits": "flat", "variants": 1, "faced": true},
	"broken_cart": {"sits": "flat", "variants": 1, "faced": true},
	"scarecrow_fallen": {"sits": "flat", "variants": 1, "faced": true},  # 827: a farm gone to ruin (art-kit's prop.scarecrow_fallen).
	"hay_rotten": {"sits": "flat", "variants": 2, "faced": true},  # 827: art-kit's prop.hay_rotten, in the yard and the barn.
	"scarecrow_leaning": {"sits": "flat", "variants": 1, "faced": true},  # 827: the fallow field's landmark, still on its pole (art-kit's prop.scarecrow_leaning).
	"well_dry": {"sits": "flat", "variants": 1, "faced": true},  # 827: the farm's dry well, drawn only like the cart (art-kit's prop.well_dry).
	"rusted_gear": {"sits": "flat", "variants": 1, "faced": true},
	# The forest's camps (793, maps' side): a trader's bedroll and cart, sacks of goods or plunder (the sack below, shared).
	"bedroll": {"sits": "flat", "variants": 1, "faced": true},
	"cart": {"sits": "flat", "variants": 1, "faced": true},
	# An interior's stores (the tavern zone, tools/make_interior.py): drawn
	# only, never opened (Jeff: nothing openable that gives nothing), stood
	# against a wall out of the way since decor is never solid; the sack below too.
	"crate": {"sits": "flat", "variants": 1, "faced": true},
	"barrel": {"sits": "flat", "variants": 1, "faced": true},
	"sack": {"sits": "flat", "variants": 1, "faced": true},
	# The Last Light Mughouse (811 amended, art-kit's pieces): its fireplace
	# against the common room's wall, over the hearth's two fire cells; its
	# sign out of the street front's wall, +x out.
	"wall_hearth": {"sits": "wall", "variants": 1, "front": "z", "wide": 2},
	"inn_sign": {"sits": "edge", "variants": 1},
	# Its stools (875, maps' side; art-gen's prop.stool, art-kit's pass): one
	# under each sit spot, its seat 0.45 up for animation's sit, its front
	# turned to the table or the hearth it serves; never solid, as all decor.
	"stool": {"sits": "flat", "variants": 1, "faced": true, "seat": true},
	# The square fire's seats (774 amended (5), the coordinator's): art-kit's
	# prop.log_seat (777's roadside camps), long along x, its flat face up at
	# 0.45 for animation's sit, one on each diagonal of the pit, its front +z
	# turned to the fire ("diagonal": a flat faced piece whose step may also
	# be a diagonal, drawn turned 45 degrees); never solid, as all decor.
	"log_seat": {"sits": "flat", "variants": 2, "faced": true, "diagonal": true, "seat": true},
	# Umbrage's smithy (811 amended (2), art-kit's pieces): the smith's tool
	# wall hung on the forge hall's wall, its front +z out of it (variant 1
	# while he is home, 2 the gaps while the town has none); the stores'
	# heaps of ore and charcoal and stacked iron bars, lying on the floor.
	"tool_wall": {"sits": "wall", "variants": 2, "front": "z"},
	"heap_ore": {"sits": "flat", "variants": 1, "faced": true},
	"heap_charcoal": {"sits": "flat", "variants": 1, "faced": true},
	"stack_iron_bars": {"sits": "flat", "variants": 1, "faced": true},
	# A kobold digger's fresh spoil at its burrow's mouth (979, package "a first
	# fight"; art-kit's prop.spoil_heap): dug earth and broken stone, +z the mouth.
	"spoil_heap": {"sits": "flat", "variants": 1, "faced": true},
	# The boar's lair (780 amended (12); art-kit's lair commit): a wallow, wet
	# or drying; boars' rooted-up ground; the trodden run through the thorns;
	# a few bones scattered (a heap is the crypt's "bones"; set dressing, never a find).
	"wallow": {"sits": "flat", "variants": 2, "faced": true},
	"rooted_ground": {"sits": "flat", "variants": 1, "faced": true},
	"trodden_run": {"sits": "flat", "variants": 1, "faced": true},
	"scattered_bones": {"sits": "flat", "variants": 1, "faced": true, "slot": "prop.bones"},
	# The forest camp C3's captive's post (793; art-kit's, with the lair's pieces).
	"captive_post": {"sits": "flat", "variants": 1, "faced": true},
	# The wilds chapel yard's grate (806 amended (6); art-kit's): flat in
	# the paving over the barrow's first hall, the daylight down it the
	# hall's light shaft (806 amended (3)); 2 a sunk, cracked flag.
	"yard_grate": {"sits": "flat", "variants": 2, "faced": false},
	# A farm's fence (maps' "wilds basics: farm and barrow"): prop.fence on
	# an edge, prop.fence_post at each end (one a corner, shared by the
	# runs meeting there); laid run by run, a broken fence its gaps.
	# Drawn only, never solid, as all decor.
	"fence": {"sits": "edge", "variants": 1, "posts": "prop.fence_post"},
	# Umbrage's temple pews (734 amended (7), art-kit's prop.bench, seat
	# 0.45 m): one to a nave cell, its front the way its sitter faces (the
	# altar); never solid, so a townsperson sits on its own cell (npc's
	# "temple" sit spots, maps' side).
	"bench": {"sits": "flat", "variants": 1, "faced": true, "seat": true},
}


## level.json's "carvings" (806 amended, the crypt; lore's lines in voice's
## words): the words cut on a wall, [{at: [x, y], side: [dx, dy] (the wall
## it is on, a "carving" decor piece there), cut: the words, look: what is
## seen where there are no words or before them, fact: what a companion
## knows from reading it}], as [{cell, side, cut, look, fact}] ("" for
## what is missing). Server-side words for the companions' minds and the
## inspect line; one with neither cut nor look is said and left out.
static func carvings_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("carvings", [])
	if not listed is Array:
		warnings.append("\"carvings\" in level.json is not a list")
		return out
	for entry: Variant in listed:
		var at: Variant = _tile(entry.get("at")) if entry is Dictionary else null
		var side: Variant = _tile(entry.get("side")) if entry is Dictionary else null
		if at == null or side == null or (str(entry.get("cut", "")).is_empty() and str(entry.get("look", "")).is_empty()):
			warnings.append("a carving %s has no at, side, or words: left out" % [entry])
			continue
		out.append({"cell": at, "side": side, "cut": str(entry.get("cut", "")), "look": str(entry.get("look", "")),
			"fact": str(entry.get("fact", ""))})
	return out


## level.json's "plates" (the co-op family tomb, crypt landing 2): [{id,
## cells: [[x, y], ...], door: [x, y, dx, dy], room}], twin plates in a
## floor that open the door on the edge from cell (x, y) toward (dx, dy)
## while every one of them is held at once (anything standing on its cell:
## World.plate_held), for good this generation (Main's solve); as [{id,
## cells: Array[Vector2i], edge: Vector3i, room}]. A plate off the floor or
## a door edge that is none is said and left out. "need" (kg, one for
## every plate or a list, one per cell; the co-op forge's treadle) is
## carried as need: Array[float]: a plate with one is held only by a
## player, a companion or a body that heavy (World.plate_weighs).
static func plates_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("plates", [])
	if not listed is Array:
		warnings.append("\"plates\" in level.json is not a list")
		return out
	var floor: Dictionary = {}
	for cell: Vector2i in terrain.get("floor", []):
		floor[cell] = true
	for entry: Variant in listed:
		if not entry is Dictionary or not entry.get("cells") is Array or not entry.get("door") is Array or (entry["door"] as Array).size() != 4:
			warnings.append("a plate set %s is not {id, cells, door: [x, y, dx, dy]}: left out" % [entry])
			continue
		var cells: Array[Vector2i] = []
		for value: Variant in entry["cells"]:
			var at: Variant = _tile(value)
			if at != null and floor.has(at):
				cells.append(at)
		var door: Array = entry["door"]
		var key := Terrain.edge_key(Vector2i(int(door[0]), int(door[1])), Vector2i(int(door[2]), int(door[3])))
		if cells.size() != (entry["cells"] as Array).size() or cells.size() < 2 or int(terrain["edges"].get(key, Terrain.Edge.OPEN)) != Terrain.Edge.DOOR:
			warnings.append("the plate set %s has a plate off the floor, fewer than two, or no door on its edge: left out" % [entry.get("id", "")])
			continue
		var made := {"id": str(entry.get("id", "plates_%d" % out.size())), "cells": cells, "edge": key, "room": str(entry.get("room", "")),
			"kind": str(entry.get("kind", "tomb"))}
		# 813 amended (4), the cold forge woken: what stands on each plate
		# (the bellows, the lever; the client's pieces) and the forge it wakes.
		if entry.get("pieces") is Array:
			made["pieces"] = (entry["pieces"] as Array).map(func(piece: Variant) -> String: return str(piece))
		var forge: Variant = _tile(entry.get("forge"))
		if forge != null:
			made["forge"] = forge
		if entry.has("need"):
			var need: Variant = _plate_need(entry["need"], cells.size())
			if need == null:
				warnings.append("the plate set %s has a need that is not a weight in kg (a number, or one per cell): left out" % [entry.get("id", "")])
				continue
			made["need"] = need
		out.append(made)
	return out


## A plate set's "need" ([param value]: kg, one for every plate or a list,
## one per cell) as Array[float] of [param count]; null if it is not.
static func _plate_need(value: Variant, count: int) -> Variant:
	var listed: Array = value if value is Array else []
	if not value is Array:
		listed.resize(count)
		listed.fill(value)
	if listed.size() != count:
		return null
	var out: Array[float] = []
	for each: Variant in listed:
		if not (each is float or each is int) or float(each) < 0.0:
			return null
		out.append(float(each))
	return out


## level.json's "secrets" (the co-op family tomb's whispering wall): [{id,
## at: [x, y], side: [dx, dy], room, cache, clues: [fact, ...]}], a loose
## niche (at a niche of terrain "niches", that edge) searched for a find of
## its own (Main), with graded clues, vague to plain, the facts a
## companion's mind words when asked. Server-side only: never sent
## (BuilderHost.terrain_message takes them out). As [{id, cell, side, edge,
## room, cache, clues: Array[String]}]; one on no niche is said and left out.
static func secrets_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("secrets", [])
	if not listed is Array:
		warnings.append("\"secrets\" in level.json is not a list")
		return out
	var niches: Dictionary = {}
	for niche: Dictionary in terrain.get("niches", []):
		niches[niche["edge"]] = true
	for entry: Variant in listed:
		# 813 amended (4): a mechanism's clues (the cold forge's), on no
		# niche, nothing to search: found once its plate set is solved.
		if entry is Dictionary and str(entry.get("kind", "")) == "mechanism":
			var hints: Array[String] = []
			for clue: Variant in entry.get("clues", []):
				hints.append(str(clue))
			out.append({"id": str(entry.get("id", "secret_%d" % out.size())), "kind": "mechanism", "plates": str(entry.get("plates", "")),
				"cell": Vector2i(-1, -1), "room": str(entry.get("room", "")), "cache": "", "clues": hints})
			continue
		var at: Variant = _tile(entry.get("at")) if entry is Dictionary else null
		var side: Variant = _tile(entry.get("side")) if entry is Dictionary else null
		if at == null or side == null or not niches.has(Terrain.edge_key(at, side)):
			warnings.append("a secret %s is on no niche: left out" % [entry])
			continue
		var clues: Array[String] = []
		for clue: Variant in entry.get("clues", []):
			clues.append(str(clue))
		out.append({"id": str(entry.get("id", "secret_%d" % out.size())), "cell": at, "side": side, "edge": Terrain.edge_key(at, side),
			"room": str(entry.get("room", "")), "cache": str(entry.get("cache", "")), "clues": clues})
	return out


## level.json's "laid_rooms" (806: a generation's rooms, each {id, use,
## cells | rect}) as id -> {use, cells: Dictionary[Vector2i, bool]}.
static func laid_rooms_from(config: Dictionary) -> Dictionary:
	var out := {}
	for entry: Variant in config.get("laid_rooms", []):
		if not entry is Dictionary:
			continue
		var cells: Dictionary[Vector2i, bool] = {}
		for value: Variant in entry.get("cells", []):
			var at: Variant = _tile(value)
			if at != null:
				cells[at] = true
		var rect: Variant = entry.get("rect")
		if rect is Array and (rect as Array).size() == 4:
			for cell in rect_cells(Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3]))):
				cells[cell] = true
		out[str(entry.get("id", ""))] = {"use": str(entry.get("use", "")), "cells": cells}
	return out


## The laid room (laid_rooms_from) [param cell] of [param level] is in, by
## its id; "" in none.
static func laid_room_at(level: Dictionary, cell: Vector2i) -> String:
	var rooms: Dictionary = level.get("laid_rooms", {})
	for id: String in rooms:
		if rooms[id]["cells"].has(cell):
			return id
	return ""


## Level [param level_name]'s secrets (secrets_from), server-side.
static func secrets_of(level_name: String) -> Array:
	return load_level(level_name).get("secrets", [])


## Level [param level_name]'s secret whose niche is on [param cell], or {}.
static func secret_at(level_name: String, cell: Vector2i) -> Dictionary:
	for secret: Dictionary in secrets_of(level_name):
		if secret["cell"] == cell:
			return secret
	return {}


## level.json's "lit_candles" (811 amended (4): the Mughouse's common room,
## too dark), as [{at: Vector2 in cells (a cell's middle its whole numbers),
## top: the metres up of the surface they stand on, up: the metres over it
## of their light, and its energy, reach and falloff where given (else the
## client's own); slot: what is drawn there, where given (868's paragraph:
## the temple's prop.candle_stand, standing on the floor, its light "up"
## over its flame socket)}]: art-kit's prop.candles burning on a table or a bar,
## each with a warm light of its own, drawn on the client only (no heat, no
## light in Fields). One without an "at" [x, y] is said in
## [param warnings] and left out.
static func lit_candles_from(config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("lit_candles", [])
	if not listed is Array:
		warnings.append("\"lit_candles\" in level.json is not a list")
		return out
	for entry: Variant in listed:
		var at: Variant = entry.get("at") if entry is Dictionary else null
		if not at is Array or (at as Array).size() != 2:
			warnings.append("lit candles in level.json with no \"at\" [x, y]: %s" % [entry])
			continue
		var lit := {"at": Vector2(float(at[0]), float(at[1])), "top": float(entry.get("top", 0.0)),
				"up": float(entry.get("up", 0.0))}
		for key: String in ["energy", "reach", "falloff"]:
			if entry.has(key):
				lit[key] = float(entry[key])
		if entry.get("slot") is String:
			lit["slot"] = entry["slot"]
		out.append(lit)
	return out


## level.json's "decor" (647; 658): [[x, y, dx, dy, kind, variant], ...],
## the niches' shape: (x, y) a floor cell, (dx, dy) where the piece sits on
## it by its kind's way of sitting (DECOR_KINDS): (0, 0) for a flat piece,
## or a side for a faced one, the way its front turns; a side for a wall or
## edge piece, the edge it lies along, and for a web_niche, the niche's own
## step onto its wall; a diagonal for a web_corner, the corner whose two
## walls meet there; for a span (769, the mine's arches and beams), the
## step across the way from the wall (x, y) stands against, to the wall
## facing it, the cells between all floor and their count in the kind's
## "widths"; kind one of DECOR_KINDS, variant 1 up to the kind's
## count; as [{cell, out: the step as given, edge: the Terrain edge key (a
## wall, edge and niche piece only), width (a span's cells), kind, variant}]
## for terrain to draw art-kit's prop.<kind> on (or the kind's "slot", by
## its width, or its "slots", by its variant). One that is no floor, whose step fits not its
## kind, whose strip lies on no wall, whose corner lacks a wall, or whose
## web hangs on no open niche of kind "a" or "c" (never the hidden door's,
## nor a sealed one: variant 2), or whose "on": "hidden" piece is on no
## hidden niche, is said in [param warnings] and left out,
## as is a second of a kind on the same cell and step.
static func decor_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("decor", [])
	if not listed is Array:
		warnings.append("\"decor\" in level.json is not a list")
		return out
	var floor := {}
	for cell: Vector2i in terrain.get("floor", []):
		floor[cell] = true
	var edges: Dictionary = terrain.get("edges", {})
	var open_niches := {}
	var hidden_niches := {}
	for niche: Dictionary in terrain.get("niches", []):
		if niche["kind"] in ["a", "c"] and int(niche["variant"]) == 1:
			open_niches[niche["edge"]] = true
		elif niche["kind"] == "hidden":
			hidden_niches[niche["edge"]] = true
	var walled := func(cell: Vector2i, way: Vector2i) -> bool:
		return int(edges.get(Terrain.edge_key(cell, way), Terrain.Edge.OPEN)) == Terrain.Edge.WALL
	var taken := {}
	for index in (listed as Array).size():
		var entry: Variant = listed[index]
		if not entry is Array or (entry as Array).size() != 6:
			warnings.append("decor %d is not [x, y, dx, dy, kind, variant]: left out" % index)
			continue
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		var way := Vector2i(int(entry[2]), int(entry[3]))
		var kind := str(entry[4])
		var variant := int(entry[5])
		if not floor.has(cell) or not DECOR_KINDS.has(kind) or variant < 1 or variant > int(DECOR_KINDS[kind]["variants"]):
			warnings.append("decor %d at %s (%s %d) is on no floor, no kind or no variant: left out" % [index, cell, kind, variant])
			continue
		var side := absi(way.x) + absi(way.y) == 1
		var fits := false
		var piece := {"cell": cell, "out": way, "kind": kind, "variant": variant}
		match str(DECOR_KINDS[kind]["sits"]):
			"flat":
				fits = way == Vector2i.ZERO or side and bool(DECOR_KINDS[kind].get("faced", false))
				# A kind marked "diagonal" (774 amended (5), the log seats) faces a diagonal too.
				fits = fits or absi(way.x) == 1 and absi(way.y) == 1 and bool(DECOR_KINDS[kind].get("diagonal", false))
			"wall":
				fits = side and walled.call(cell, way)
				piece["edge"] = Terrain.edge_key(cell, way)
				# A wide piece (811 amended): every cell along on floor, walled alike.
				var along := Vector2i(absi(way.y), absi(way.x))
				for step in range(1, int(DECOR_KINDS[kind].get("wide", 1))):
					fits = fits and floor.has(cell + along * step) and walled.call(cell + along * step, way)
			"edge":
				fits = side
				if side:
					piece["edge"] = Terrain.edge_key(cell, way)
			"corner":
				fits = absi(way.x) == 1 and absi(way.y) == 1 and walled.call(cell, Vector2i(way.x, 0)) and walled.call(cell, Vector2i(0, way.y))
			"niche":
				piece["edge"] = Terrain.edge_key(cell, way) if side else Vector3i.ZERO
				fits = side and (hidden_niches if DECOR_KINDS[kind].get("on") == "hidden" else open_niches).has(piece["edge"])
			"span":
				var widths: Array = DECOR_KINDS[kind]["widths"]
				var width := 1
				var far := cell
				while side and not walled.call(far, way) and floor.has(far + way) and width <= int(widths[1]):
					far += way
					width += 1
				fits = side and walled.call(cell, -way) and walled.call(far, way) and width >= int(widths[0]) and width <= int(widths[1])
				piece["width"] = width
		if not fits:
			warnings.append("decor %d at %s (step %s) fits no %s there: left out" % [index, cell, way, kind])
			continue
		var slot := "%s %s %s" % [cell, way, kind]
		if taken.has(slot):
			warnings.append("decor %d at %s (step %s) doubles a %s: left out" % [index, cell, way, kind])
			continue
		taken[slot] = true
		out.append(piece)
	return out


## level.json's "waters" and "roads" (decision 559: curves, the cells
## rasterised from them) laid into [param terrain]:
## terrain "waters" and "roads" as Curves.parse has them; each water's
## floor cells (Curves.laid; under the void it runs on unseen) water, but
## a ford's or a bridge's (not floor), a cell the layout has dry made so
## and said in [param warnings] (a curve moved without its cells); each
## road's floor cells not water its kind (decision 563), unsaid.
## Returns [param config] with "streams" from each open water's middle (its
## longest run over the ground, Curves.laid) after level.json's own, for
## streams_from.
static func _lay_curves(terrain: Dictionary, config: Dictionary, warnings: Array[String]) -> Dictionary:
	var waters := Curves.parse(config, "waters", warnings)
	var roads := Curves.parse(config, "roads", warnings)
	terrain["waters"] = waters
	terrain["roads"] = roads
	if waters.is_empty() and roads.is_empty():
		return config
	var wet := {}
	for key in ["water", "fords", "bridged"]:
		for cell: Vector2i in terrain.get(key, []):
			wet[cell] = true
	var floor := {}
	for cell: Vector2i in terrain["floor"]:
		floor[cell] = true
	var streams: Array = (config.get("streams") as Array).duplicate(true) if config.get("streams") is Array else []
	# The cells each water lays are no ground to a later one: a stream into
	# the river ends where it joins it (570), as Relief.lay laid it.
	var claimed := {}
	for index in waters.size():
		var water: Dictionary = waters[index]
		var ground := floor.duplicate()
		ground.merge(wet)
		for cell: Vector2i in claimed:
			ground.erase(cell)
		var laid := Curves.laid(water["curve"], water["closed"], ground)
		claimed.merge(laid["cells"])
		var made := 0
		for cell: Vector2i in laid["cells"]:
			if wet.has(cell):
				continue
			made += 1
			floor.erase(cell)
			terrain["floor"].erase(cell)
			terrain["kinds"].erase(cell)
			terrain["water"].append(cell)
			wet[cell] = true
		if made > 0:
			warnings.append("water %d's curve covers %d cells the layout has dry: water" % [index, made])
		if not water["closed"] and laid["path"].size() >= 2:
			streams.append({"path": laid["path"].map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])})
	# A road's ground is its curve's (a marker on it, whose ground the layout
	# takes from its neighbours, too), so nothing is said.
	for road: Dictionary in roads:
		for cell: Vector2i in Curves.cells(road["curve"], false):
			if floor.has(cell) and not wet.has(cell):
				terrain["kinds"][cell] = road["kind"]
	var out := config.duplicate()
	out["streams"] = streams
	return out


## level.json's "streams" (decision 505): [{"path": [[x, y], ...]}], each a
## stream's cells in order from its source to its mouth along its middle,
## the way it flows (terrain draws the current from the order); as
## [{path: [Vector2i]}]. A path cell that is no water (a ford, or under a
## bridge, is), or that is not beside the one before, is said in
## [param warnings] and the stream left out.
static func streams_from(config: Dictionary, terrain: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("streams", [])
	if not listed is Array:
		warnings.append("\"streams\" in level.json is not a list")
		return out
	var wet := {}
	for key in ["water", "fords", "bridged"]:
		for cell: Vector2i in terrain.get(key, []):
			wet[cell] = true
	for index in (listed as Array).size():
		var entry: Variant = listed[index]
		var raw: Variant = entry.get("path", []) if entry is Dictionary else null
		if not raw is Array or (raw as Array).size() < 2:
			warnings.append("stream %d has no path of two cells or more: left out" % index)
			continue
		var path: Array[Vector2i] = []
		var bad := ""
		for each: Variant in raw:
			var cell: Variant = _tile(each)
			if cell == null or not wet.has(cell):
				bad = "%s is no water" % [each]
				break
			if not path.is_empty():
				var step: Vector2i = cell - path[-1]
				if maxi(absi(step.x), absi(step.y)) != 1:
					bad = "%s is not beside %s" % [cell, path[-1]]
					break
			path.append(cell)
		if not bad.is_empty():
			warnings.append("stream %d: %s: left out" % [index, bad])
			continue
		out.append({"path": path})
	return out


## Tall grass under a building (any footprint) is left out (decision 508).
static func _clear_tall_grass(level: Dictionary, warnings: Array[String]) -> void:
	var grass: Array = level["terrain"]["tall_grass"]
	if grass.is_empty():
		return
	for building: Dictionary in level["buildings"]:
		for cell in building_cells(building):
			if cell in grass:
				grass.erase(cell)
				warnings.append("the tall grass at %s is under a building: left out" % [cell])


## A ford beside no water (nor another ford, nor under a bridge) is in no
## stream: said in [param warnings] (decision 505).
## Water over relief (decision 525): its cells hold its surface, so a
## stream steps only down along its path, a pond (water no stream runs
## through) lies level within Relief.PAD_FLAT, and the ground beside any
## water stands at least Relief.SHORE_LIP over it (the views' bank). What
## is not so is said in [param warnings], once a body; nothing is changed.
## A level with no relief.png's water is level by its whole levels.
## The ledges [param terrain] (a parsed level's) has, as level.json's
## "ledges" (decision 585): Curves.trace_ledges over its relief's cliff
## edges between its walkable cells and its water; [] with no relief. The
## level tools write them, and MapDoc.save writes them again when the relief
## changed, so the editor's height brush and stairs keep them in step.
static func ledges_of(terrain: Dictionary) -> Array:
	if not terrain.has("relief") or (terrain["relief"] as PackedFloat32Array).is_empty():
		return []
	var ground := {}
	var water := {}
	for cell: Vector2i in terrain["floor"]:
		ground[cell] = true
	for key in ["water", "fords", "bridged"]:
		for cell: Vector2i in terrain.get(key, []):
			ground[cell] = true
			water[cell] = true
	return Curves.trace_ledges(terrain["relief"], terrain["relief_size"], ground, water)


## level.json's "ledges" (decision 585: Curves.parse_ledges), the views'
## faces and rims drawn along them; cliff_between still rules the walk. A
## ledge whose cliff the relief does not have (more than a quarter of its
## sampled points that drop more than the walk with no cliff between the
## cells either side of them) is said in [param warnings]: trace again
## (Curves.trace_ledges; MapDoc.save does).
static func _ledges(terrain: Dictionary, config: Dictionary, warnings: Array[String]) -> Array[Dictionary]:
	var ledges := Curves.parse_ledges(config, warnings)
	if ledges.is_empty() or not terrain.has("relief"):
		return ledges
	var field: PackedFloat32Array = terrain["relief"]
	var size: Vector2i = terrain["relief_size"]
	for index in ledges.size():
		var curve: Dictionary = ledges[index]["curve"]
		var points: PackedVector2Array = curve["points"]
		var steep := 0
		var missing := 0
		for i in points.size():
			if float(curve["tops"][i]) - float(curve["feet"][i]) <= Relief.WALK_RISE:
				continue
			steep += 1
			var across := Vector2(-curve["tangents"][i].y, curve["tangents"][i].x) * 0.5
			var one := Vector2i((points[i] + across).round())
			var other := Vector2i((points[i] - across).round())
			if one != other and not Relief.cliff_between(Relief.at(field, size, one), Relief.at(field, size, other)):
				missing += 1
		if missing * 4 > steep:
			warnings.append("ledge %d: %d of its %d steep points have no cliff across them in the relief" % [index, missing, steep])
	return ledges


static func _check_water(terrain: Dictionary, warnings: Array[String]) -> void:
	if not terrain.get("relief_given", false):
		return
	# A bridge's deck is a shore to the water beside it, as walked.
	var field := walk_relief(terrain)
	var size: Vector2i = terrain["relief_size"]
	var bridged: Array = terrain.get("bridged", [])
	var flowing: Dictionary[Vector2i, bool] = {}
	for stream: Dictionary in terrain.get("streams", []):
		var path: Array = stream["path"]
		var last := INF
		for cell: Vector2i in path:
			flowing[cell] = true
			if cell in bridged:
				continue
			var here := Relief.at(field, size, cell)
			if here > last + Relief.EPSILON:
				warnings.append("the stream from %s rises at %s (%.2f m after %.2f m): water runs down" % [path[0], cell, here, last])
				break
			last = here
	var wet: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("water", []):
		wet[cell] = true
	for cell: Vector2i in terrain.get("fords", []):
		wet[cell] = true
	var ground: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain["floor"]:
		ground[cell] = true
	var seen: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in wet:
		if seen.has(start):
			continue
		var body: Array[Vector2i] = [start]
		seen[start] = true
		var i := 0
		while i < body.size():
			for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next := body[i] + direction
				if wet.has(next) and not seen.has(next):
					seen[next] = true
					body.append(next)
			i += 1
		if not body.any(func(cell: Vector2i) -> bool: return flowing.has(cell)) and not Relief.flat(field, size, body):
			warnings.append("the pond at %s is not level (within %.2f m): water lies level" % [start, Relief.PAD_FLAT])
		var low_shore := _low_shore(field, size, body, wet, ground, bridged)
		if not low_shore.is_empty():
			warnings.append("the water at %s has its shore at %s less than %.1f m over it" % [low_shore[0], low_shore[1], Relief.SHORE_LIP])


## The first water cell of [param body] with a dry floor neighbour (not a
## bridge's) under Relief.SHORE_LIP over it, and that neighbour; [] if none.
static func _low_shore(field: PackedFloat32Array, size: Vector2i, body: Array[Vector2i], wet: Dictionary, ground: Dictionary,
		bridged: Array) -> Array[Vector2i]:
	for cell in body:
		for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var shore := cell + direction
			if ground.has(shore) and not wet.has(shore) and not shore in bridged 					and Relief.at(field, size, shore) < Relief.at(field, size, cell) + Relief.SHORE_LIP - Relief.EPSILON:
				return [cell, shore]
	return []


static func _check_fords(terrain: Dictionary, warnings: Array[String]) -> void:
	var wet := {}
	for key in ["water", "fords", "bridged"]:
		for cell: Vector2i in terrain.get(key, []):
			wet[cell] = true
	for cell: Vector2i in terrain.get("fords", []):
		var beside := false
		for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			beside = beside or wet.has(cell + direction)
		if not beside:
			warnings.append("the ford at %s is beside no water: in no stream" % [cell])


## The cues a link's piece may be (decision 589): "arch" (a gate arch over
## it), "waystones" (a pair either side), "down" (a stair down, a dark
## mouth), "up" (a stair up, or a climb), "sealed" (shut), "none", "cave"
## (a cave mouth in a hill of rock, the forest plan's lairs: drawn by
## Client3D, no slot; given by the link's "cue"), "thicket" (798 amended: a
## lair's way into a bramble mound, maps' boar lair; drawn by Client3D from
## art-kit's wall.thicket bushes; given by the link's "cue" or "mouth"), "den"
## (798 amended (2): a low hole dug under a tilted rock shelf, an animal's
## den, maps' old grey's den; drawn by Client3D with art-kit's root lip),
## "mine" (a timbered adit cut into a hill of rock, a cave mouth's hill:
## Hollowfell's door in the hills; drawn by Client3D with art-kit's mine
## pieces, the stair inside its dark).
const CUES: Array[String] = ["arch", "waystones", "down", "up", "sealed", "none", "cave", "thicket", "den", "mine"]
## Each cue's art-kit slot (waystones: two, either side of the link).
const CUE_SLOTS := {"arch": "building.link_arch", "waystones": "building.waystone", "down": "building.stair_down", "up": "building.stair_up"}


## The pieces that show where each of [param level]'s links leads (decision
## 589; Jeff: "strong visual cues of where the zone transition is,
## descending/ascending steps, arches"), drawn only (the cell stays clear,
## 571): [{tile, cue, facing, variant}]. A link's own "cue" wins; else a
## hidden one shows nothing and a sealed one "sealed"; one on a solid
## building's door none (the building is the cue: the barrow's mound); to
## a deeper level (level.json "depth", 0 if not said) "down", a shallower
## "up"; between two outdoor levels an "arch", "waystones" where it stands
## at the map's edge (an arch would hang off it); else none. Facing the
## way out: toward the edge it is on, or away from the open ground it is
## walked into from (an arch's or waystones': toward the map's nearest
## edge); a link's own "facing" [dx, dy] (one step) over all of these.
## "variant" as the link says (1: a timber arch, a stone
## stair; 2: a stone arch, a timber stair or a ladder; 3: the dark
## tower's, art-kit's dark-stone arch and stairs, 659 amended).
static func link_cues(level: Dictionary, config: Dictionary, templates: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var size: Vector2i = level["size"]
	var depth := int(config.get("depth", 0))
	var outdoor := zone_of(config) == "outdoors"
	var doors := {}
	for building: Dictionary in level.get("buildings", []):
		var door := solid_door_of(building)
		if door != NO_DOOR:
			doors[door] = true
	var floor := {}
	for cell: Vector2i in level["terrain"]["floor"]:
		floor[cell] = true
	var entries := {}
	for entry: Variant in config.get("links", []):
		if entry is Dictionary and _tile(entry.get("at")) != null:
			entries[_tile(entry.get("at"))] = entry
	for link: Dictionary in level["links"]:
		var at: Vector2i = link["tile"]
		# A building's link (715) carries its own cue and variant.
		var entry: Dictionary = entries.get(at, link if link.has("building") else {})
		var far := template_given(str(link["to_map"]), templates)
		var cue := "none"
		# A lair's "mouth" (maps' make_forest) is its cue.
		var given := str(entry.get("cue", entry.get("mouth", "")))
		if given in CUES:
			cue = given
		elif link["hidden"]:
			cue = "none"
		elif link["sealed"] != "" or link["closed"]:
			cue = "sealed"
		elif doors.has(at):
			cue = "none"
		elif int(far.get("depth", 0)) > depth:
			cue = "down"
		elif int(far.get("depth", 0)) < depth:
			cue = "up"
		elif outdoor and zone_of(far) == "outdoors":
			cue = "waystones" if _edge_way(at, size) != Vector2i.ZERO else "arch"
		var facing := _edge_way(at, size)
		if cue in ["arch", "waystones"]:
			# An overland way: out toward the map's nearest edge.
			var gaps := {Vector2i(-1, 0): at.x, Vector2i(1, 0): size.x - 1 - at.x, Vector2i(0, -1): at.y, Vector2i(0, 1): size.y - 1 - at.y}
			facing = Vector2i(-1, 0)
			for way: Vector2i in gaps:
				if gaps[way] < gaps[facing]:
					facing = way
		elif facing == Vector2i.ZERO:
			# Away from the open ground it is walked into from.
			var from := Vector2i.ZERO
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if floor.has(at + step):
					from += step
			facing = -from.clamp(-Vector2i.ONE, Vector2i.ONE) if from != Vector2i.ZERO else Vector2i(0, 1)
			if facing.x != 0 and facing.y != 0:
				facing.y = 0
		# Its own "facing" [dx, dy] wins (811 amended (5): an interior's
		# stair, which the map's edge would turn into its outer wall).
		var own: Variant = _tile(entry.get("facing"))
		if own != null and (own as Vector2i).abs() in [Vector2i(1, 0), Vector2i(0, 1)]:
			facing = own
		link["cue"] = cue  # The big map marks it (ui).
		out.append({"tile": at, "cue": cue, "facing": facing, "variant": maxi(1, int(entry.get("variant", 1))),
				"closed": bool(link["closed"]) or link["sealed"] != ""})
	return out


## The way to the map's edge from [param at] if it stands within two cells
## of one ([param size] cells), else (0, 0).
static func _edge_way(at: Vector2i, size: Vector2i) -> Vector2i:
	if at.x <= 1:
		return Vector2i(-1, 0)
	if at.x >= size.x - 2:
		return Vector2i(1, 0)
	if at.y <= 1:
		return Vector2i(0, -1)
	if at.y >= size.y - 2:
		return Vector2i(0, 1)
	return Vector2i.ZERO


## A solid building's door, given its entry or its parsed record: the front
## row's middle (550), or NO_DOOR for a DOORLESS one (567).
static func solid_door_of(building: Dictionary) -> Vector2i:
	if str(building.get("slot", "")) in DOORLESS:
		return NO_DOOR
	var rect: Rect2i = building["rect"] if building.has("rect") else building_rect(building)
	var facing: Vector2i = building["facing"] if building.get("facing") is Vector2i else building_facing(building)
	return solid_door(rect, facing)


## A solid building's door (decision 550): the front row's middle.
static func solid_door(rect: Rect2i, facing: Vector2i) -> Vector2i:
	return front_cell(rect, facing) - facing


## The level links [param level]'s buildings carry (decision 715: the
## temple's way down goes where the temple goes) added to its "links", with
## no marker, then where all its links are for the terrain's readers. A
## building entry's "level_link" {cell (in its frame, front +y, turned with
## its facing as a kind's doors are), to_map, to_spawn, sealed, cue,
## variant}; the link's "building" is the building's code, else its slot,
## for the far side to find it by. One not on floor inside the building, or
## on its door or front, is said in [param warnings] and left out. Its
## "level_links" (the tavern zone, the tavern's two-cell way in: the
## two-cell passages rule) is a list of such, each laid as one is. A
## building whose "inside" names a level (the inn's shell) gives its links
## "stands": {town, use}, so the way is closed while the building isn't
## standing (Main._take_link).
static func _building_links(level: Dictionary, config: Dictionary, warnings: Array[String]) -> void:
	var links: Array[Dictionary] = level["links"]
	var floor := {}
	for cell: Vector2i in level["terrain"]["floor"]:
		floor[cell] = true
	var givens: Array[Array] = []  # [building, its link entry]
	for building: Dictionary in level["buildings"]:
		if building.get("level_link") != null:
			givens.append([building, building["level_link"]])
		var listed: Variant = building.get("level_links", [])
		for each: Variant in listed if listed is Array else []:
			givens.append([building, each])
	for pair: Array in givens:
		var building: Dictionary = pair[0]
		var given: Variant = pair[1]
		var rect: Rect2i = building["rect"]
		var facing: Vector2i = building["facing"]
		var local: Variant = _tile(given.get("cell") if given is Dictionary else null)
		if local == null or str(given.get("to_map", "")).is_empty():
			warnings.append("the %s at %s has a level_link with no \"cell\": [x, y] or no \"to_map\": left out" % [building["slot"], rect.position])
			continue
		var frame := rect.size if facing.y != 0 else Vector2i(rect.size.y, rect.size.x)
		var at: Vector2i = rect.position + _turned(local, frame, facing)
		var by_door: Array[Vector2i] = [front_cell(rect, facing), solid_door(rect, facing)]
		for key: Vector3i in entrances(building):
			by_door.append_array(Terrain.edge_cells(key))
		var inside := (building["blocks"] as Array).any(func(block: Rect2i) -> bool: return block.has_point(at))
		if not inside or not floor.has(at) or at in by_door:
			warnings.append("the %s at %s has its level_link at %s, %s: left out" % [building["slot"], rect.position, at,
					"on its door or front" if at in by_door else "not floor inside it"])
			continue
		if links.any(func(link: Dictionary) -> bool: return link["tile"] == at):
			warnings.append("the %s at %s has its level_link at %s, where a link already is: left out" % [building["slot"], rect.position, at])
			continue
		var code := str(building.get("code", ""))
		links.append({"tile": at, "to_map": str(given["to_map"]), "to_spawn": str(given.get("to_spawn", "")),
				"one_way": bool(given.get("one_way", false)), "closed": bool(given.get("closed", false)),
				"sealed": str(given.get("sealed", "")), "hidden": bool(given.get("hidden", false)),
				"building": code if not code.is_empty() else str(building["slot"]),
				"cue": str(given.get("cue", "")), "variant": maxi(1, int(given.get("variant", 1)))})
		if not str(building.get("inside", "")).is_empty() and not str(building.get("town", "")).is_empty():
			links.back()["stands"] = {"town": str(building["town"]), "use": str(building.get("use", ""))}  # The town's id by load_level.
	# Where they are, for the terrain's readers (World keeps them clear, 571).
	level["terrain"]["links_at"] = links.map(func(link: Dictionary) -> Vector2i: return link["tile"])
	# A dungeon's (level.json "depth") ways out, for a routed band to run for
	# (decision 702): none hidden, closed or sealed. Elsewhere, none.
	level["terrain"]["ways_out"] = links.filter(func(link: Dictionary) -> bool:
		return int(config.get("depth", 0)) > 0 and not link["hidden"] and not link["closed"] \
				and str(link["sealed"]).is_empty()).map(func(link: Dictionary) -> Vector2i: return link["tile"])


## The solid buildings in [param level] (SOLID, decision 550) laid into its
## terrain: each footprint cell but its door (the front row's middle, the
## building's "door") out of the floor and into terrain "solid".
static func _lay_solid(level: Dictionary) -> void:
	var terrain: Dictionary = level["terrain"]
	var solid: Array[Vector2i] = []
	var heard_over: Array[Vector2i] = []
	for building: Dictionary in level["buildings"]:
		for cell in banked_cells(building):
			terrain["floor"].erase(cell)
			solid.append(cell)
		if not str(building["slot"]) in SOLID:
			continue
		var door := solid_door_of(building)
		if door != NO_DOOR:
			building["door"] = door
		for cell in rect_cells(building["rect"]):
			if cell != door:
				terrain["floor"].erase(cell)
				solid.append(cell)
				if str(building["slot"]) in HEARD_OVER:
					heard_over.append(cell)
	terrain["solid"] = solid
	terrain["heard_over"] = heard_over  # 925: hearing passes over these.


## 811 amended (8) (Jeff, 11-15: "often you end up in the shell of the mughouse instead of the zone"): a building whose
## "inside" names a level (the inn's shell) and has a link laid for it keeps as floor only its links' cells and its
## entrances' cells inside its footprint (the door's inside cells): its every other footprint cell is out of the floor and
## into terrain "solid", as a SOLID building's are (550: drawn as land, nobody steps onto it, routes go round, sight stops),
## so the only cells of it a body can stand on from outside are ones whose next step is the crossing. One with no link laid
## (left out, or none given) keeps its floor: nobody is shut out of a way in that isn't there.
static func _lay_shells(level: Dictionary) -> void:
	var terrain: Dictionary = level["terrain"]
	var solid: Array[Vector2i] = terrain["solid"]
	for building: Dictionary in level["buildings"]:
		if str(building.get("inside", "")).is_empty():
			continue
		var keep := shell_pocket(level, building)
		if keep.is_empty():
			continue
		for cell: Vector2i in building_cells(building):
			if not keep.has(cell) and terrain["floor"].has(cell):
				terrain["floor"].erase(cell)
				solid.append(cell)


## The cells of shell [param building]'s footprint left floor by _lay_shells: its links' cells in [param level] (those
## naming it) and its entrances' cells inside it; {} when no link is laid for it.
static func shell_pocket(level: Dictionary, building: Dictionary) -> Dictionary:
	var foot := {}
	for cell: Vector2i in building_cells(building):
		foot[cell] = true
	var keep := {}
	var code := str(building.get("code", ""))
	var named := code if not code.is_empty() else str(building.get("slot", ""))
	for link: Dictionary in level["links"]:
		if str(link.get("building", "")) == named and foot.has(link["tile"]):
			keep[link["tile"]] = true
	if keep.is_empty():
		return keep
	for edge: Vector3i in entrances(building):
		for cell: Vector2i in Terrain.edge_cells(edge):
			if foot.has(cell):
				keep[cell] = true
	return keep


## A parsed building's cells laid solid though it is no SOLID one (718): a
## BANKED one's ring but its approach (its "front"), and its FURNISHED
## cells, turned to its facing about its inside's middle; [] for others.
static func banked_cells(building: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var slot := str(building.get("slot", ""))
	if not BANKED.has(slot) and not FURNISHED.has(slot):
		return out
	var inside: Rect2i = building.get("blocks", [building["rect"]])[0]
	if BANKED.has(slot):
		for cell in rect_cells(building["rect"]):
			if not inside.has_point(cell) and cell != building.get("front", Vector2i(-1, -1)):
				out.append(cell)
	var facing: Vector2i = building["facing"]
	var middle := inside.position + (inside.size - Vector2i.ONE) / 2
	for at: Vector2i in FURNISHED.get(slot, []):
		# Its own x east when it faces south (art-kit's +x), its y to its front.
		out.append(middle + Vector2i(facing.y, -facing.x) * at.x + facing * at.y)
	return out


## [param building]'s beds (751, buildings' side), [{cells: [head, foot], head:
## the way its head points (a sleeper's facing), prop: its slot}], or []:
## a dwelling's (BEDS: by kind, else by slot when it has no use; none in a
## ruin), as many of its count as fit (_bed_fits), each its head against a
## wall, the farthest from its ways in first; the turf house's its
## FURNISHED bed ("solid": its cells are out of the floor). The others'
## cells stay floor: a sleeper lies on its head cell. [param blocked]: the
## cells something already stands on (the level's entities: a locker), no
## bed there and none walked through.
static func beds_in(building: Dictionary, terrain: Dictionary, blocked: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var slot := str(building.get("slot", ""))
	if FURNISHED_BED.has(slot):
		var laid := banked_cells(building)
		var furnished: Array = FURNISHED.get(slot, [])
		var at: Array[Vector2i] = []
		for i: int in FURNISHED_BED[slot]:
			at.append(laid[laid.size() - furnished.size() + i])
		out.append({"cells": at, "head": at[0] - at[1], "prop": "prop.bed_straw", "solid": true})
		return out
	var key := str(building["kind"]) if building.has("kind") else slot
	if not BEDS.has(key) or bool(building.get("ruined", false)) or not str(building.get("inside", "")).is_empty():
		return out  # A shell's beds are its inside's (storeys_of).
	if not building.has("kind") and not str(building.get("use", "")).is_empty():
		return out
	var count := int(BEDS[key][2] if str(building.get("size", KIND_SIZE)) == "large" else BEDS[key][1])
	var cells := building_cells(building)
	var inside: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		inside[cell] = true
	var edges: Dictionary = terrain.get("edges", {})
	var walled := func(cell: Vector2i, way: Vector2i) -> bool:
		return not inside.has(cell + way) or edges.get(Terrain.edge_key(cell, way), Terrain.Edge.OPEN) == Terrain.Edge.WALL
	# Its ways in: a kind's doors and open edges, a slot's doors on the map.
	var ways: Array = entrances(building) if building.has("kind") else blocks_outline(cells).filter(func(edge: Vector3i) -> bool:
		return edges.get(edge, Terrain.Edge.OPEN) == Terrain.Edge.DOOR)
	if ways.is_empty():
		return out
	# Off the door line: no bed on a line in from a door, nor beside its cell.
	var kept: Dictionary[Vector2i, bool] = {}
	var doors: Array[Vector2i] = []
	for edge: Vector3i in ways:
		var sides := Terrain.edge_cells(edge)
		var cell: Vector2i = sides[0] if inside.has(sides[0]) else sides[1]
		var inward: Vector2i = cell - (sides[1] if cell == sides[0] else sides[0])
		doors.append(cell)
		var across := Vector2i(inward.y, inward.x)
		kept[cell + across] = true
		kept[cell - across] = true
		while inside.has(cell):
			kept[cell] = true
			cell += inward
	var choices: Array[Array] = []  # [score, head, way]
	for head in cells:
		for way: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var foot := head - way
			if not inside.has(foot) or kept.has(head) or kept.has(foot) or not walled.call(head, way) or walled.call(foot, way):
				continue
			var far := 1 << 20
			for door in doors:
				far = mini(far, mini(absi(head.x - door.x) + absi(head.y - door.y), absi(foot.x - door.x) + absi(foot.y - door.y)))
			var side := Vector2i(way.y, way.x)
			var along: bool = walled.call(head, side) or walled.call(head, -side) or walled.call(foot, side) or walled.call(foot, -side)
			choices.append([far * 2 + (1 if along else 0), head, way])
	choices.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] > b[0]
		var p: Vector2i = a[1]
		var q: Vector2i = b[1]
		return p.y < q.y if p.y != q.y else (p.x < q.x if p.x != q.x else (a[2] as Vector2i) < (b[2] as Vector2i)))
	var taken: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		if blocked.has(cell):
			taken[cell] = true
	var before := _bed_runs(cells, taken, walled)
	for choice in choices:
		if out.size() >= count:
			break
		var head: Vector2i = choice[1]
		var foot: Vector2i = head - (choice[2] as Vector2i)
		if taken.has(head) or taken.has(foot):
			continue
		taken[head] = true
		taken[foot] = true
		if _bed_fits(cells, taken, walled, doors[0], before):
			out.append({"cells": [head, foot] as Array[Vector2i], "head": choice[2], "prop": str(BEDS[key][0])})
		else:
			taken.erase(head)
			taken.erase(foot)
	return out


## [param level]'s dwellings' beds laid again round its entities (beds_in's
## blocked: buildings_from knew none), where any stands inside one.
static func _beds_round(level: Dictionary) -> void:
	var blocked: Dictionary[Vector2i, bool] = {}
	for spec: Dictionary in level.get("entities", []):
		if spec.get("tile") is Vector2i:
			blocked[spec["tile"]] = true
	for link: Dictionary in level.get("links", []):
		blocked[link["tile"]] = true
	for start: Variant in level.get("starts", []):
		if start is Vector2i:
			blocked[start] = true
	for building: Dictionary in level["buildings"]:
		if not building.has("beds") or not building_cells(building).any(func(cell: Vector2i) -> bool: return blocked.has(cell)):
			continue
		var beds := beds_in(building, level["terrain"], blocked)
		if beds.is_empty():
			building.erase("beds")
		else:
			building["beds"] = beds


## The single-width runs (narrow_runs_by) of [param cells] less
## [param taken] (beds), [param walled] its walls.
static func _bed_runs(cells: Array[Vector2i], taken: Dictionary, walled: Callable) -> Dictionary[Vector2i, int]:
	var free := cells.filter(func(cell: Vector2i) -> bool: return not taken.has(cell))
	var open := func(cell: Vector2i, way: Vector2i) -> bool:
		return not walled.call(cell, way) and not taken.has(cell + way)
	var typed: Array[Vector2i] = []
	typed.assign(free)
	return narrow_runs_by(typed, open)


## Whether the beds [param taken] leave [param cells] walkable as a
## room should be (612's two-cell ways, decision 612): the floor left all
## one from [param door]'s cell, every bed beside some of it, and no
## single-width run that was not in [param before].
static func _bed_fits(cells: Array[Vector2i], taken: Dictionary, walled: Callable, door: Vector2i, before: Dictionary) -> bool:
	if taken.has(door):
		return false
	var ways: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var reached: Dictionary[Vector2i, bool] = {door: true}
	var queue: Array[Vector2i] = [door]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for way in ways:
			var next := cell + way
			if not walled.call(cell, way) and not taken.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	for cell in cells:
		if taken.has(cell):
			if not ways.any(func(way: Vector2i) -> bool: return reached.has(cell + way) and not walled.call(cell, way)):
				return false
		elif not reached.has(cell):
			return false
	for cell: Vector2i in _bed_runs(cells, taken, walled):
		if not before.has(cell):
			return false
	return true


## [param slot]'s variant in [param land] (LAND_VARIANTS, 718): 1 where
## none is named.
static func land_variant(slot: String, land: String) -> int:
	return int(LAND_VARIANTS.get(slot, {}).get(land, 1))


## The bridges in [param level]'s buildings laid into its terrain: their
## cells floor at the banks' height (footing the banks' ground), no longer
## water but "bridged" (drawn with the water under), railings on their long
## sides ("railings", wall edges).
static func _lay_bridges(level: Dictionary) -> void:
	var terrain: Dictionary = level["terrain"]
	var bridged: Array[Vector2i] = []
	var decks: Dictionary[Vector2i, float] = {}
	var railings: Array[Vector3i] = []
	for building: Dictionary in level["buildings"]:
		if building["slot"] != BRIDGE:
			continue
		var rect: Rect2i = building["rect"]
		var along := Vector2i(absi(building["facing"].x), absi(building["facing"].y))
		var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0)]
		if along.x != 0:
			sides = [Vector2i(0, 1), Vector2i(0, -1)]
		var bank_kind := str(terrain["kinds"].get(building["banks"][0], "stone"))
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				terrain["water"].erase(cell)
				terrain["fords"].erase(cell)
				if not cell in terrain["floor"]:
					terrain["floor"].append(cell)
				terrain["kinds"][cell] = bank_kind
				if int(building["height"]) > 0:
					terrain["heights"][cell] = int(building["height"])
				# Its deck's height apart from the relief, which keeps the water
				# under it (505 amended): walk_relief lays it back for walking.
				decks[cell] = float(building["elevation"])
				bridged.append(cell)
				for side in sides:
					if not rect.has_point(cell + side):
						var key := Terrain.edge_key(cell, side)
						terrain["edges"][key] = Terrain.Edge.WALL
						railings.append(key)
	terrain["bridged"] = bridged
	terrain["railings"] = railings
	terrain["decks"] = decks


## [param terrain]'s relief as it is walked (505 amended): each bridge's
## deck (terrain "decks") laid over the water the relief keeps under it. A
## copy; the terrain's own relief is the ground and the water, the deck
## never in it. World, WorldMap's routes and the view walk and stand bodies
## on this.
static func walk_relief(terrain: Dictionary) -> PackedFloat32Array:
	var field: PackedFloat32Array = (terrain.get("relief", PackedFloat32Array()) as PackedFloat32Array).duplicate()
	var size: Vector2i = terrain.get("relief_size", Vector2i.ZERO)
	var decks: Dictionary = terrain.get("decks", {})
	for cell: Vector2i in decks:
		if Relief.on_map(size, cell) and cell.y * size.x + cell.x < field.size():
			field[cell.y * size.x + cell.x] = float(decks[cell])
	return field


## A building entry's link to its town's records ("use": what it is to the
## town, one of the economy's buildings; "town": the stockpile place on this
## map whose town it is), set on [param building] if it holds: the town's
## records (Towns, decision 297) give its state. One that does not is said
## in [param warnings] and the building stands unlinked, as scenery.
static func _link(building: Dictionary, entry: Dictionary, config: Dictionary, linked: Dictionary, warnings: Array[String]) -> void:
	var use := str(entry.get("use", ""))
	var town := str(entry.get("town", ""))
	if use.is_empty() and town.is_empty():
		return
	var at: Vector2i = building["cell"]
	var kinds: Dictionary = Production.read_rules().get("buildings", {})
	if not kinds.has(use):
		warnings.append("the %s at %s is used as \"%s\": one of %s; not linked" % [building["slot"], at, use, ", ".join(kinds.keys())])
		return
	var ignored: Array[String] = []
	var place: Dictionary = places_from(config, ignored).get(town, {})
	if place.get("kind") != "stockpile":
		warnings.append("the %s at %s is in town \"%s\": no stockpile place of that key here; not linked" % [building["slot"], at, town])
		return
	if linked.has(town + "/" + use):
		warnings.append("the %s at %s: %s already has its %s at %s; not linked" % [building["slot"], at, town, use, linked[town + "/" + use]])
		return
	linked[town + "/" + use] = at
	building["use"] = use
	building["town"] = town


## level.json's "town_walls", [{town: a stockpile place's key, rect: [x,
## y, w, h], the cells it encloses}], as {town, rect (Rect2i), walls and
## gates (its outline's wall and door edges, Level.outline)}: which ring of
## the map's walls is a town's wall, its look and strength the town's walls
## level (decision 298). The walls are the layout's own. One whose town is
## no stockpile place here, or has a wall already, or whose rect is not on
## the map, is left out, said in [param warnings]; one whose ring has open
## edges, or that does not hold its place's cell, stands, said.
static func town_walls_from(config: Dictionary, terrain: Dictionary, size: Vector2i, warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("town_walls", [])
	if not listed is Array:
		warnings.append("\"town_walls\" in level.json is not a list")
		return out
	var ignored: Array[String] = []
	var places := places_from(config, ignored)
	var walled := {}
	for entry: Variant in listed:
		var town := str(entry.get("town", "")) if entry is Dictionary else ""
		var rect: Variant = town_wall_rect(entry)
		if rect == null or not Rect2i(Vector2i.ZERO, size).encloses(rect):
			warnings.append("the town wall %s has no \"rect\" [x, y, w, h] on the map" % [entry])
			continue
		var place: Dictionary = places.get(town, {})
		if place.get("kind") != "stockpile":
			warnings.append("the town wall at %s is round town \"%s\": no stockpile place of that key here; left out" % [rect.position, town])
			continue
		if walled.has(town):
			warnings.append("the town wall at %s: %s has its wall already; left out" % [rect.position, town])
			continue
		walled[town] = true
		var walls: Array[Vector3i] = []
		var gates: Array[Vector3i] = []
		var open: Array[Vector3i] = []
		for key in outline(rect):
			match terrain["edges"].get(key, Terrain.Edge.OPEN):
				Terrain.Edge.WALL:
					walls.append(key)
				Terrain.Edge.DOOR:
					gates.append(key)
				_:
					open.append(key)
		if not open.is_empty():
			warnings.append("the town wall round %s has %d open edges on its ring (%s)" % [town, open.size(), open[0]])
		if not rect.has_point(place["cell"]):
			warnings.append("the town wall round %s does not hold its place's cell %s" % [town, place["cell"]])
		out.append({"town": town, "rect": rect, "walls": walls, "gates": gates})
	return out


## The roof sets a level.json roof may name (art-kit's roof.<set>.*,
## decision 364).
const ROOF_SETS: Array[String] = ["shingle"]


## level.json's "roofs", [{rect: [x, y, w, h], the cells it covers, set:
## one of ROOF_SETS, ridge: "x" or "z" (along the map's x or y; along the
## long side if not given), use and town (as a building's, _link)}], as
## {rect (Rect2i), set, ridge, height (its cells'), use, town}: a roof
## drawn by a tiling set over a room that is no building slot (decision
## 364). A roof covers only floor of one height, clear of the buildings and
## the other roofs: one that does not, or names no set there is, is left
## out, said in [param warnings]. Its outline need not be walled (a
## shelter on posts). A town has one of each use, [param buildings]'
## links counted.
static func roofs_from(config: Dictionary, terrain: Dictionary, buildings: Array[Dictionary], warnings: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Variant = config.get("roofs", [])
	if not listed is Array:
		warnings.append("\"roofs\" in level.json is not a list")
		return out
	var ground: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain["floor"]:
		ground[cell] = true
	var taken: Dictionary[Vector2i, bool] = {}
	var linked := {}
	for building in buildings:
		for cell in building_cells(building):
			taken[cell] = true
		if not str(building["use"]).is_empty():
			linked[str(building["town"]) + "/" + str(building["use"])] = building["cell"]
	for entry: Variant in listed:
		var rect: Variant = town_wall_rect(entry)
		if rect == null:
			warnings.append("the roof %s has no \"rect\" [x, y, w, h]" % [entry])
			continue
		var roof_set := str(entry.get("set", ROOF_SETS[0]))
		if not roof_set in ROOF_SETS:
			warnings.append("the roof at %s is of set \"%s\": one of %s; left out" % [rect.position, roof_set, ", ".join(ROOF_SETS)])
			continue
		var cells := rect_cells(rect)
		var height: int = terrain["heights"].get(cells[0], 0)
		var bad := cells.filter(func(cell: Vector2i) -> bool: return not ground.has(cell) or taken.has(cell))
		if bad.is_empty():
			bad = _uneven(terrain, cells)
		if not bad.is_empty():
			warnings.append("the roof at %s is not all over clear floor of one height, clear of buildings and roofs (%s): left out" % [rect.position, bad[0]])
			continue
		for cell in cells:
			taken[cell] = true
		var ridge := str(entry.get("ridge", ""))
		if not ridge in ["x", "z"]:
			ridge = "x" if rect.size.x > rect.size.y else "z"
		var roof := {"slot": "roof", "cell": rect.position, "rect": rect, "set": roof_set, "ridge": ridge, "height": height, "use": "", "town": ""}
		_link(roof, entry, config, linked, warnings)
		out.append(roof)
	return out


## The cells of a damaged roof over [param rect] that are broken open to
## the sky: a third of them by a hash of where each is, the same on every
## peer and in the sim (Fields) and the view (holes), and never none.
static func broken_cells(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var least := -1
	var least_cell := rect.position
	for cell in rect_cells(rect):
		var hash := (cell.x * 374761393 + cell.y * 668265263) & 0x7fffffff
		hash = ((hash ^ (hash >> 13)) * 1274126177) & 0x7fffffff
		hash = (hash ^ (hash >> 16)) & 0xffff
		if hash % 3 == 0:
			out.append(cell)
		if least < 0 or hash < least:
			least = hash
			least_cell = cell
	if out.is_empty():
		out.append(least_cell)
	return out


## A level.json town wall's or roof's rect (null if it has none).
static func town_wall_rect(entry: Variant) -> Variant:
	var given: Variant = entry.get("rect") if entry is Dictionary else null
	if not given is Array or given.size() != 4:
		return null
	var rect := Rect2i(int(given[0]), int(given[1]), int(given[2]), int(given[3]))
	return rect if rect.size.x > 0 and rect.size.y > 0 else null


## A level.json building entry's facing: its "facing" if it is one of the
## four sides, else BUILDING_FACING.
static func building_facing(entry: Dictionary) -> Vector2i:
	var facing: Variant = facing_from(entry.get("facing"))
	return facing if facing != null and (facing.x == 0 or facing.y == 0) else BUILDING_FACING


## A level.json building entry's footprint (null if it has no "at", or no
## slot in BUILDINGS nor a kind and size in kinds()): a kind's the box
## round its blocks (building_blocks).
## A building's code letter (decision 537): its kind's first letter, or
## its slot's (building.house: H), upper case; X for neither.
static func code_letter(entry: Variant) -> String:
	if not entry is Dictionary:
		return "X"
	var name := str(entry.get("kind", "")) if entry.has("kind") else str(entry.get("slot", "")).trim_prefix("building.")
	return name.left(1).to_upper() if not name.is_empty() else "X"


## Each of [param entries]' codes, in order (decision 537): its own
## "code" (written in by fill_codes), else its letter and the next number
## past the highest that letter has had: [param given] (level.json's
## "building_codes", letter -> the last number given) or any code present.
## So a building keeps its code when another is added or taken away, and
## a taken one's code is never given again once written. A code a second
## entry repeats (a pasted copy) is given afresh.
static func building_codes(entries: Variant, given: Variant) -> Array[String]:
	var out: Array[String] = []
	if not entries is Array:
		return out
	var last := {}
	if given is Dictionary:
		for letter: Variant in given:
			last[str(letter)] = int(given[letter])
	for entry: Variant in entries:
		if entry is Dictionary and entry.has("code"):
			var code := str(entry["code"])
			last[code.left(1)] = maxi(int(last.get(code.left(1), 0)), code.substr(1).to_int())
	var seen := {}
	for entry: Variant in entries:
		var code := str(entry.get("code", "")) if entry is Dictionary else ""
		if code.is_empty() or seen.has(code):
			var letter := code_letter(entry)
			last[letter] = int(last.get(letter, 0)) + 1
			code = "%s%d" % [letter, last[letter]]
		seen[code] = true
		out.append(code)
	return out


## Writes building_codes into [param config]'s buildings that lack one
## (or repeat one) and keeps "building_codes" at each letter's highest, so
## a deleted building's code is not given again (decision 537; MapDoc.save
## and builder mode). Whether it changed anything.
static func fill_codes(config: Dictionary) -> bool:
	if not config.get("buildings") is Array or (config["buildings"] as Array).is_empty():
		return false
	var entries: Array = config["buildings"]
	var codes := building_codes(entries, config.get("building_codes", {}))
	var changed := false
	var given: Dictionary = (config.get("building_codes", {}) as Dictionary).duplicate() if config.get("building_codes") is Dictionary else {}
	for i in entries.size():
		if not entries[i] is Dictionary:
			continue
		if str(entries[i].get("code", "")) != codes[i]:
			entries[i]["code"] = codes[i]
			changed = true
		var letter := codes[i].left(1)
		if int(given.get(letter, 0)) < codes[i].substr(1).to_int():
			given[letter] = codes[i].substr(1).to_int()
			changed = true
	if changed:
		config["building_codes"] = given
	return changed


static func building_rect(entry: Variant) -> Variant:
	if not entry is Dictionary:
		return null
	# A loaded level's building (Level's own: {slot, cell, rect, ...}, no
	# "at") is its rect as laid (434 amended: the temple counter's town).
	if entry.get("rect") is Rect2i:
		return entry["rect"]
	var size: Variant = BUILDINGS.get(str(entry.get("slot", "")))
	if str(entry.get("slot", "")) == BRIDGE:
		size = Vector2i(clampi(int(entry.get("width", 1)), 1, 2), maxi(int(entry.get("length", 1)), 1))
	if size == null:
		var spec := kind_size(entry)
		size = _frame(spec) if not spec.is_empty() else null
	var at: Variant = _tile(entry.get("at"))
	if at == null or size == null:
		return null
	return Rect2i(at, size if building_facing(entry).x == 0 else Vector2i(size.y, size.x))


## levels/buildings.json's "stall_wares" (995): set name -> [{item, at: Vector3 (the stall's own frame), lay ("flat" or
## "upright"), turn, tilt (degrees)}], what a market stall's keeper lays on its counter (its "_" says the form); a piece
## with no item or no three-number at is said and left out, a lay of neither as "upright".
static func stall_wares() -> Dictionary:
	if _stall_wares.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(KINDS_FILE))
		var given: Variant = parsed.get("stall_wares", {}) if parsed is Dictionary else {}
		for set_name: String in (given as Dictionary if given is Dictionary else {}):
			if set_name == "_" or not given[set_name] is Array:
				continue
			var pieces: Array[Dictionary] = []
			for piece: Variant in given[set_name]:
				var at: Variant = piece.get("at") if piece is Dictionary else null
				if not piece is Dictionary or str(piece.get("item", "")).is_empty() or not at is Array or (at as Array).size() != 3 \
						or not (at as Array).all(func(n: Variant) -> bool: return n is float or n is int):
					push_error("Level: stall_wares %s's piece %s has no item or no [x, y, z] at: left out" % [set_name, piece])
					continue
				pieces.append({"item": str(piece["item"]), "at": Vector3(float(at[0]), float(at[1]), float(at[2])),
					"lay": "flat" if str(piece.get("lay", "")) == "flat" else "upright", "turn": float(piece.get("turn", 0.0)),
					"tilt": float(piece.get("tilt", 0.0))})
			_stall_wares[set_name] = pieces
	return _stall_wares


## levels/buildings.json's kinds (decision 488), read once.
static func kinds() -> Dictionary:
	if _kinds.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(KINDS_FILE))
		if not parsed is Dictionary:
			push_error("Level: %s does not read as JSON: no building kinds" % KINDS_FILE)
		_kinds = parsed.get("kinds", {}) if parsed is Dictionary else {}
		for plot_class: String in PLOT_CLASSES:
			if mini(PLOT_CLASSES[plot_class].x, PLOT_CLASSES[plot_class].y) < MIN_ROOM:
				push_error("Level: plot class %s is %s, under MIN_ROOM %d each way" % [plot_class, PLOT_CLASSES[plot_class], MIN_ROOM])
		for kind: String in _kinds:
			for size: String in _kinds[kind].get("sizes", {}):
				var main := main_block(_kinds[kind]["sizes"][size])
				if mini(main.size.x, main.size.y) < MIN_ROOM:
					push_error("Level: kind %s %s's main block is %s, under MIN_ROOM %d each way" % [kind, size, main.size, MIN_ROOM])
				var plot: Vector2i = PLOT_CLASSES.get(str(_kinds[kind].get("plot", "")), Vector2i.ZERO)
				var frame := _frame(_kinds[kind]["sizes"][size])
				if size in PLOT_SIZES and (frame.x > plot.x or frame.y > plot.y):
					push_error("Level: kind %s %s (%s) does not fit its plot class \"%s\" (%s)" % [kind, size, frame, _kinds[kind].get("plot", ""), plot])
			for size: String in _kinds[kind].get("sizes", {}):
				var narrow := narrow_joins(_kinds[kind]["sizes"][size])
				if not narrow.is_empty():
					push_error("Level: kind %s %s's blocks meet across less than %d cells (%s): no way one cell wide" % [kind, size, MIN_JOIN, narrow])
				var unshared := inner_faults(_kinds[kind]["sizes"][size])
				if not unshared.is_empty():
					push_error("Level: kind %s %s's inner doors %s are not each on an edge two of its blocks share" % [kind, size, unshared])
			var stage := str(_kinds[kind].get("stage", ""))
			if not stage in STAGES and stage != SET_STAGE:
				push_error("Level: kind %s names no stage of %s, nor \"%s\"" % [kind, STAGES, SET_STAGE])
	return _kinds


## The kinds a town at [param stage] may build: its stage's and every
## earlier one's, in the kinds file's order.
static func kinds_at(stage: String) -> Array[String]:
	var reached := STAGES.find(stage)
	var out: Array[String] = []
	for kind: String in kinds():
		var first := STAGES.find(str(kinds()[kind].get("stage", "")))
		if first >= 0 and first <= reached:
			out.append(kind)
	return out


## The plot a kind is laid on (PLOT_CLASSES): its class's footprint, across
## by deep, front +y; ZERO for a kind of none.
static func plot_of(kind: String) -> Vector2i:
	return PLOT_CLASSES.get(str(kinds().get(kind, {}).get("plot", "")), Vector2i.ZERO)


## Where a kind size's ({blocks}) blocks meet across fewer than MIN_JOIN
## cells (Jeff, 2026-10-22: no way one cell wide where a player walks with
## a companion): each such pair's blocks, in its own frame. A block one cell
## deep along its whole side (a round hut's bay) widens its room, no way.
static func narrow_joins(spec: Dictionary) -> Array:
	var rects: Array[Rect2i] = []
	for block: Array in spec.get("blocks", []):
		rects.append(Rect2i(int(block[0]), int(block[1]), int(block[2]), int(block[3])))
	var out := []
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var a := rects[i]
			var b := rects[j]
			var shared := 0
			if a.end.x == b.position.x or b.end.x == a.position.x:
				shared = mini(a.end.y, b.end.y) - maxi(a.position.y, b.position.y)
			elif a.end.y == b.position.y or b.end.y == a.position.y:
				shared = mini(a.end.x, b.end.x) - maxi(a.position.x, b.position.x)
			if shared > 0 and shared < MIN_JOIN:
				out.append([a, b])
	return out


## A kind size's main block ({blocks}: the one whose role is "main", else
## its first), in its own frame.
static func main_block(spec: Dictionary) -> Rect2i:
	var blocks: Array = spec.get("blocks", [])
	for block: Array in blocks:
		if block.size() > 4 and str(block[4]) == "main":
			return Rect2i(int(block[0]), int(block[1]), int(block[2]), int(block[3]))
	if blocks.is_empty():
		return Rect2i()
	var first: Array = blocks[0]
	return Rect2i(int(first[0]), int(first[1]), int(first[2]), int(first[3]))


## The size a kind building [param entry] names ({blocks, doors}), {} if
## its kind or size is none there.
static func kind_size(entry: Dictionary) -> Dictionary:
	var kind: Dictionary = kinds().get(str(entry.get("kind", "")), {})
	return kind.get("sizes", {}).get(str(entry.get("size", KIND_SIZE)), {})


## A kind size's frame: across by deep, round its blocks.
static func _frame(spec: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	for block: Array in spec.get("blocks", []):
		out = out.max(Vector2i(int(block[0]) + int(block[2]), int(block[1]) + int(block[3])))
	return out


## Cell [param local] of a frame [param size] (its front +y) turned to
## [param facing]: the offset from the turned frame's top-left. The same
## turn as Prefab.rotated's, so a stamped kind turned is its facing's.
static func _turned(local: Vector2i, size: Vector2i, facing: Vector2i) -> Vector2i:
	match facing:
		Vector2i(0, -1):
			return Vector2i(size.x - 1 - local.x, size.y - 1 - local.y)
		Vector2i(1, 0):
			return Vector2i(local.y, size.x - 1 - local.x)
		Vector2i(-1, 0):
			return Vector2i(size.y - 1 - local.y, local.x)
	return local


static func _turned_side(side: Vector2i, facing: Vector2i) -> Vector2i:
	match facing:
		Vector2i(0, -1):
			return -side
		Vector2i(1, 0):
			return Vector2i(side.y, -side.x)
		Vector2i(-1, 0):
			return Vector2i(-side.y, side.x)
	return side


## A level.json building entry's blocks on the map ([] for none): a slot's
## its footprint, a kind's each of its size's, turned to its facing.
static func building_blocks(entry: Variant) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var rect: Variant = building_rect(entry)
	if rect == null:
		return out
	if not entry.has("kind") or BUILDINGS.has(str(entry.get("slot", ""))):
		out.append((rect as Rect2i).grow(-int(BANKED.get(str(entry.get("slot", "")), 0))))
		return out
	var spec := kind_size(entry)
	var size := _frame(spec)
	var facing := building_facing(entry)
	for block: Array in spec["blocks"]:
		var a := _turned(Vector2i(int(block[0]), int(block[1])), size, facing)
		var b := _turned(Vector2i(int(block[0]) + int(block[2]) - 1, int(block[1]) + int(block[3]) - 1), size, facing)
		out.append(Rect2i(rect.position + a.min(b), (a - b).abs() + Vector2i.ONE))
	return out


## A kind building entry's doors on the map, as Terrain edge keys.
static func kind_doors(entry: Dictionary) -> Array[Vector3i]:
	return _kind_edges(entry, "doors")


## The outline edges a kind size leaves open, no wall and no door (its
## "open", [x, y, side] as its doors: a forge's front under its lean-to),
## where [param entry] stands them.
static func kind_open(entry: Dictionary) -> Array[Vector3i]:
	return _kind_edges(entry, "open")


## A kind size's ({blocks, inner}) "inner" entries (998) not on an edge two of its blocks share: [x, y, side] in its
## own frame, the cell in one block and the cell across that side in another. [] for a size with none.
static func inner_faults(spec: Dictionary) -> Array:
	var block_of := _block_of(spec)
	return (spec.get("inner", []) as Array).filter(func(door: Variant) -> bool:
		if not door is Array or (door as Array).size() < 3 or not DOOR_SIDES.has(str(door[2])):
			return true
		var cell := Vector2i(int(door[0]), int(door[1]))
		var across: Vector2i = cell + DOOR_SIDES[str(door[2])]
		return not block_of.has(cell) or not block_of.has(across) or block_of[cell] == block_of[across])


## Each cell of a kind size's blocks, in its own frame -> its block's index (the first block holding it).
static func _block_of(spec: Dictionary) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var blocks: Array = spec.get("blocks", [])
	for index in blocks.size():
		var block: Array = blocks[index]
		for x in int(block[2]):
			for y in int(block[3]):
				var cell := Vector2i(int(block[0]) + x, int(block[1]) + y)
				if not out.has(cell):
					out[cell] = index
	return out


## A kind building entry's inner walls (998: its size's "inner", [x, y, side] in its frame, each a door between two
## of its blocks): every edge those two blocks share walled, the named edge its door; Terrain edge keys -> Edge,
## where [param entry] stands them. {} for a size with none (inner_faults' entries left out).
static func kind_inner(entry: Dictionary) -> Dictionary[Vector3i, int]:
	var out: Dictionary[Vector3i, int] = {}
	var rect: Variant = building_rect(entry)
	var spec := kind_size(entry)
	if rect == null or spec.is_empty() or (spec.get("inner", []) as Array).is_empty():
		return out
	var size := _frame(spec)
	var facing := building_facing(entry)
	var block_of := _block_of(spec)
	var faults := inner_faults(spec)
	var placed := func(cell: Vector2i, side: Vector2i) -> Vector3i:
		return Terrain.edge_key((rect as Rect2i).position + _turned(cell, size, facing), _turned_side(side, facing))
	for door: Variant in spec["inner"]:
		if door in faults:
			continue
		var at := Vector2i(int(door[0]), int(door[1]))
		var pair := [block_of[at], block_of[at + DOOR_SIDES[str(door[2])]]]
		for cell: Vector2i in block_of:
			if block_of[cell] != pair[0]:
				continue
			for side: Vector2i in DOOR_SIDES.values():
				if block_of.get(cell + side, -1) == pair[1]:
					var key: Vector3i = placed.call(cell, side)
					if out.get(key, -1) != Terrain.Edge.DOOR:
						out[key] = Terrain.Edge.WALL
		out[placed.call(at, DOOR_SIDES[str(door[2])])] = Terrain.Edge.DOOR
	return out


## An entry's own "doors" or "open" ([x, y, side] in its kind's frame, as a
## size's) stand instead of its size's when it gives them (827: a ruin's
## gaps where its door and a corner fell, no doorway frame).
static func _kind_edges(entry: Dictionary, list: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var rect: Variant = building_rect(entry)
	var spec := kind_size(entry)
	if rect == null or spec.is_empty():
		return out
	var size := _frame(spec)
	var facing := building_facing(entry)
	var given: Variant = entry.get(list)
	for door: Array in (given if given is Array else spec.get(list, [])):
		var cell: Vector2i = rect.position + _turned(Vector2i(int(door[0]), int(door[1])), size, facing)
		out.append(Terrain.edge_key(cell, _turned_side(DOOR_SIDES[str(door[2])], facing)))
	return out


## The ways into a kind [param building]: its doors, then its open edges.
static func entrances(building: Dictionary) -> Array:
	return (building.get("doors", []) as Array) + (building.get("open", []) as Array)


## Sets kind building [param building]'s own from [param entry]: its kind,
## size, its blocks' roles, seed (its entry's, else from its cell, so every peer draws it
## alike), ruined (no roof, no inside), its kind's words, sets, storeys,
## eaves and place, its open edges, and its front (the cell outside its
## first door, else its first open edge).
static func _kind_of(building: Dictionary, entry: Dictionary) -> void:
	var kind: Dictionary = kinds()[str(entry["kind"])]
	var at: Vector2i = building["cell"]
	building["kind"] = str(entry["kind"])
	building["size"] = str(entry.get("size", KIND_SIZE))
	building["seed"] = int(entry["seed"]) if entry.get("seed") is float or entry.get("seed") is int else hash(Vector2i(at))
	building["ruined"] = bool(entry.get("ruined", false))
	building["words"] = str(kind.get("words", "a building"))
	building["wall_set"] = str(kind.get("wall_set", ""))
	building["floor_set"] = str(kind.get("floor_set", ""))
	building["roof"] = str(kind.get("roof", "gable"))
	building["roof_set"] = str(kind.get("roof_set", ""))
	building["storeys"] = int(kind.get("storeys", 1))
	building["eaves"] = float(kind.get("eaves", STOREY * building["storeys"]))
	building["place"] = str(kind.get("place", ""))
	# A camp's tents (905 amended): art-kit's prop.tent variant for each, in
	# BuildingComposer._camp's order (missing: the slot's first, the hide
	# shelter; 2 the traders' canvas).
	building["tents"] = (entry.get("tents", []) as Array).map(func(variant: Variant) -> int: return int(variant))
	# Each block's role, as its blocks are ordered (main, wing, leanto, ...).
	building["roles"] = (kind_size(entry)["blocks"] as Array).map(func(block: Array) -> String:
		return str(block[4]) if block.size() > 4 else "main")
	building["doors"] = kind_doors(entry)
	building["open"] = kind_open(entry)
	# Its inner walls and doors (998), between its blocks: no way in, not on its outline.
	var inner := kind_inner(entry)
	if not inner.is_empty():
		building["inner"] = inner
	var ways := entrances(building)
	if not ways.is_empty():
		var sides := Terrain.edge_cells(ways[0])
		var cells := _union(building["blocks"])
		building["front"] = sides[1] if cells.has(sides[0]) else sides[0]


## Where the work of [param building]'s build goes on (decision 566,
## buildings' side; npc's goal cells for its carpenter): "work" the cell
## inside its first door, "woodpile" one beside the cell outside it (the
## side its seed picks, else the other: never one of its own cells),
## "sawbuck" the one on its other side (else one further out from the
## door), and "saw" the one beyond the sawbuck from the door, where the
## carpenter stands to saw, facing it (566 amended, the coordinator's: the
## saw lands on the sawbuck). Its first open edge where it has no door;
## a building with neither has its first cell for all.
static func site_cells(building: Dictionary) -> Dictionary:
	var cells := building_cells(building)
	var doors := entrances(building)
	if doors.is_empty():
		return {"work": cells[0], "woodpile": cells[0], "sawbuck": cells[0], "saw": cells[0]}
	var sides := Terrain.edge_cells(doors[0])
	var inside: Vector2i = sides[0] if cells.has(sides[0]) else sides[1]
	var outside: Vector2i = sides[1] if inside == sides[0] else sides[0]
	var across := Vector2i(absi(outside.y - inside.y), absi(outside.x - inside.x))
	var first := 1 if int(building["seed"]) % 2 == 0 else -1
	var woodpile := outside + across * first
	var sawbuck := outside - across * first
	if cells.has(woodpile):
		woodpile = sawbuck
		sawbuck = outside + across * first
	if cells.has(sawbuck) or sawbuck == woodpile:
		sawbuck = outside + (outside - inside)
	return {"work": inside, "woodpile": woodpile, "sawbuck": sawbuck, "saw": sawbuck + (outside - inside)}


## The cells of [param blocks], each once.
static func _union(blocks: Array) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for rect: Rect2i in blocks:
		for cell in rect_cells(rect):
			seen[cell] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out


## A parsed building's cells: its blocks' (decision 488), its rect's for one
## from before blocks.
static func building_cells(building: Dictionary) -> Array[Vector2i]:
	return _union(building.get("blocks", [building["rect"]]))


## Door edges drawn and swung as one double door (403; 725 for the
## generated halls): of [param keys], those [param is_door] says are doors
## and side by side along one line, two at a time from each run's start (a
## third left on its own). First edge -> the next along.
static func door_pairs(keys: Array, is_door: Callable) -> Dictionary[Vector3i, Vector3i]:
	var given := {}
	for key: Vector3i in keys:
		if is_door.call(key):
			given[key] = true
	var out: Dictionary[Vector3i, Vector3i] = {}
	for key: Vector3i in given:
		var step := Vector3i(0, 1, 0) if key.z == Terrain.EAST else Vector3i(1, 0, 0)
		if given.has(key - step):
			continue
		var at := key
		while given.has(at) and given.has(at + step):
			out[at] = at + step
			at += step * 2
	return out


## A parsed building's outline: the edges round its blocks' union.
static func building_outline(building: Dictionary) -> Array[Vector3i]:
	return blocks_outline(building_cells(building))


## The outline's walls round [param cells] of [param terrain] made again
## after they turned floor or not (591 amended: a felled trunk floor, a
## regrown one void; economy's ruins the same way): each of their four
## edges the outline rule made (terrain "outline") or that has none is a
## wall where floor meets ground that is not (water aside), else open; a
## wall a pixel or a building laid is left as it is. terrain's "edges" and
## "outline" changed in place; returns the edges changed, key -> kind
## (Terrain.Edge.OPEN for one taken away), for World.set_edges and the
## views' walls.
static func relay_outline(terrain: Dictionary, cells: Array) -> Dictionary[Vector3i, int]:
	var changes: Dictionary[Vector3i, int] = {}
	var edges: Dictionary = terrain["edges"]
	if not terrain.has("outline"):
		terrain["outline"] = {}
	var outline: Dictionary = terrain["outline"]
	var floor := {}
	for cell: Vector2i in terrain["floor"]:
		floor[cell] = true
	var wet := {}
	for cell: Vector2i in terrain.get("water", []):
		wet[cell] = true
	for cell: Vector2i in cells:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var key := Terrain.edge_key(cell, way)
			if edges.has(key) and not outline.has(key):
				continue
			var next: Vector2i = cell + way
			if floor.has(cell) != floor.has(next) and not wet.has(cell) and not wet.has(next):
				if int(edges.get(key, Terrain.Edge.OPEN)) != Terrain.Edge.WALL:
					changes[key] = Terrain.Edge.WALL
				edges[key] = Terrain.Edge.WALL
				outline[key] = true
			elif edges.has(key):
				edges.erase(key)
				outline.erase(key)
				changes[key] = Terrain.Edge.OPEN
	return changes


## The fold of a herder's holding (640, maps' side) whose place stands at
## [param cell]: the building.fold of [param buildings] (parsed) nearest it,
## within FOLD_REACH cells of its rect; {} if there is none.
static func fold_near(buildings: Array, cell: Vector2i) -> Dictionary:
	var best := {}
	var nearest := FOLD_REACH + 1
	for building: Dictionary in buildings:
		if str(building.get("slot", "")) != FOLD:
			continue
		var rect: Rect2i = building["rect"]
		var gap := maxi(maxi(rect.position.x - cell.x, cell.x - (rect.end.x - 1)), maxi(rect.position.y - cell.y, cell.y - (rect.end.y - 1)))
		if maxi(gap, 0) < nearest:
			nearest = maxi(gap, 0)
			best = building
	return best


## The edges round [param cells] (Terrain edge keys): each side of a cell
## whose neighbour there is not one of them.
static func blocks_outline(cells: Array[Vector2i]) -> Array[Vector3i]:
	var inside: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		inside[cell] = true
	var out: Array[Vector3i] = []
	for cell in cells:
		for side: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if not inside.has(cell + side):
				out.append(Terrain.edge_key(cell, side))
	return out


## A town's laid plot (Clearing.plot_for, 591 step 2: {town, kind, use,
## rect (the ring's), facing}) as the parsed building of its kind at
## [param size], on [param terrain]: its box in the footprint (the ring's
## rect less a cell round), at the front (+y turned to facing) and across
## the middle; "use" and "town_id" the plot's, so Fields keeps its walls
## open until they are up (566). {} when the kind has no such size or it
## doesn't stand on one height of floor.
static func plot_building(plot: Dictionary, size: String, terrain: Dictionary) -> Dictionary:
	var footprint: Rect2i = (plot["rect"] as Rect2i).grow(-1)
	var facing: Vector2i = plot["facing"]
	var entry := {"kind": str(plot["kind"]), "size": size, "facing": [facing.x, facing.y], "at": [footprint.position.x, footprint.position.y]}
	if not kinds().has(entry["kind"]) or kind_size(entry).is_empty():
		return {}
	var box: Rect2i = building_rect(entry)
	var room := footprint.size - box.size
	if room.x < 0 or room.y < 0:
		return {}
	var shift := Vector2i(room.x / 2, room.y / 2)
	if facing.x != 0:
		shift.x = room.x if facing.x > 0 else 0
	else:
		shift.y = room.y if facing.y > 0 else 0
	entry["at"] = [footprint.position.x + shift.x, footprint.position.y + shift.y]
	var warnings: Array[String] = []
	var parsed := buildings_from({"buildings": [entry]}, terrain, warnings)
	if parsed.is_empty() or not parsed[0].has("kind"):
		return {}
	var building: Dictionary = parsed[0]
	var town := str(plot["town"])
	building["use"] = str(plot.get("use", plot["kind"]))
	building["town_id"] = town
	building["town"] = town.get_slice("/", 1) if "/" in town else town
	building["plot"] = true
	return building


## [param building]'s (plot_building's) edges to lay: its outline walls,
## its doors doors, its open edges left out; its inner walls and doors (998).
static func plot_edges(building: Dictionary) -> Dictionary[Vector3i, int]:
	var out: Dictionary[Vector3i, int] = {}
	var open: Array = building.get("open", [])
	var doors: Array = building.get("doors", [])
	for key: Vector3i in building_outline(building):
		if key in open:
			continue
		out[key] = Terrain.Edge.DOOR if key in doors else Terrain.Edge.WALL
	out.merge(building.get("inner", {}) as Dictionary, true)
	return out


## Whether a parsed building has an inside: walked into under a roof (not a
## well, a field, a ruin or a camp).
static func has_inside(building: Dictionary) -> bool:
	return not str(building.get("slot", "")) in ON_WATER and not str(building.get("slot", "")) in OPEN_AIR \
			and not str(building.get("slot", "")) in SOLID \
			and not str(building.get("slot", "")) in SPANS_WATER and not roofless(building)


## Whether a parsed building has no roof over it: a ruin (488), or a kind
## of roof ROOFLESS (649: a camp).
static func roofless(building: Dictionary) -> bool:
	return building.get("ruined", false) or str(building.get("roof", "")) == ROOFLESS


## Each cell inside [param buildings] (has_inside) -> that building's index:
## level["building_cells"], what asks which building a cell is in reads.
static func inside_cells(buildings: Array) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for index in buildings.size():
		if has_inside(buildings[index]):
			for cell in building_cells(buildings[index]):
				out[cell] = index
	return out


static func rect_cells(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out


## The edges round [param rect]'s outline, as Terrain edge keys.
static func outline(rect: Rect2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(rect.position.x, rect.end.x):
		out.append(Vector3i(x, rect.position.y - 1, Terrain.SOUTH))
		out.append(Vector3i(x, rect.end.y - 1, Terrain.SOUTH))
	for y in range(rect.position.y, rect.end.y):
		out.append(Vector3i(rect.position.x - 1, y, Terrain.EAST))
		out.append(Vector3i(rect.end.x - 1, y, Terrain.EAST))
	return out


## Whether [param entity] is drawn as nothing (its spawn spec's "art"
## UNDRAWN_ART, 734 amended (7)).
static func undrawn(entity: Node) -> bool:
	return entity is GridEntity and str((entity as GridEntity).spawn_spec.get("art", "")) == UNDRAWN_ART


static func _spawns(marker: String) -> bool:
	return marker in ["crate", "boulder", "cart", "chest", "seam"] or marker.begins_with("monster_")


static func _base_name(marker: String) -> String:
	if marker.begins_with("monster_"):
		return marker.trim_prefix("monster_").capitalize().replace(" ", "")
	return marker.capitalize()


static func _spec_for(marker: String, monster_types: Dictionary) -> Dictionary:
	match marker:
		"crate":
			return CRATE.duplicate(true)
		"boulder":
			return BOULDER.duplicate(true)
		"cart":
			return CART.duplicate(true)
		"chest":
			return CHEST_SPEC.duplicate(true)
		"seam":
			return SEAM_SPEC.duplicate(true)
	var type := marker.trim_prefix("monster_")
	if not monster_types.has(type):
		return {}
	var props := {}
	var type_props: Variant = monster_types[type]
	if type_props is Dictionary:
		for key: String in type_props:
			props[key] = _prop(key, type_props[key])
	var spec := {"script": ANIMAL if Animal.is_wild(type) else MONSTER, "shape": "capsule", "props": props, "kind": type}
	var own_script := str(Monster.kinds().get(type, {}).get("script", ""))
	if not own_script.is_empty():
		spec["script"] = own_script  # A kind of its own class (the draugr, decision 548).
	# Its kind's name over it ("Wild doe"; 397 amended), not its spawn name.
	var label := str(Monster.kinds().get(type, {}).get("label", ""))
	if not label.is_empty():
		spec["label"] = label
	return spec


## A loot table rolled into [param props]' slots (decision 330): the
## entry's "loot", else level.json's "loot" for the kind ("chest"; a
## monster's own kind, else "monster", which leaves wild animals out). A
## chest's empty slots are filled (a depot or a shop counter keeps none); a
## monster carries up to MONSTER_CARRIES. Seeded by the level's name and
## [param at], and a generated level's "generation" (666: the Hall's one
## chest stands on the same cell every generation, its goods rolled anew):
## the same each time the level is built.
static func _stock(props: Dictionary, spec: Dictionary, entry: Dictionary, config: Dictionary, warnings: Array[String], at: Vector2i) -> void:
	var script := str(spec.get("script", ""))
	if script == CHEST and props.has("cache"):
		# A cache keeps no slots of its own: each player's find is rolled as they search (decision 599).
		if not Items.has_loot(str(props["cache"])):
			warnings.append("cache at %s: no loot table \"%s\" (levels/loot.json has %s)" % [at, props["cache"], ", ".join(Items.loot_tables().keys())])
		if entry.has("loot"):
			warnings.append("loot at %s: a cache rolls its own find (its \"cache\" table); no loot" % at)
		return
	var chest: bool = script == CHEST and not props.get("depot", false) and not props.get("shop", false) and not props.get("locker", false)
	var monster := script == MONSTER or script == ANIMAL or _own_class(spec)
	var kind := str(spec.get("kind", ""))
	var defaults: Variant = config.get("loot", {})
	var table := ""
	if entry.has("loot"):
		table = str(entry["loot"])
		if not (chest or monster):
			warnings.append("loot at %s: only a chest or a monster takes a loot table" % at)
			return
	elif defaults is Dictionary and chest and not props.has("role"):
		# A quest's container (props "role": Offers' altar, a commission's drop) is
		# no loot chest: the level's default never stocks it (330 amended).
		table = str(defaults.get("chest", ""))
	elif defaults is Dictionary and monster:
		table = str(defaults.get(kind, "" if Animal.is_wild(kind) else defaults.get("monster", "")))
	if table.is_empty():
		return
	if not Items.has_loot(table):
		warnings.append("loot at %s: no loot table \"%s\" (levels/loot.json has %s)" % [at, table, ", ".join(Items.loot_tables().keys())])
		return
	if chest and not props.get("temple", false) and not props.has("role") and not props.has("stock") and Items.tidy(props.get("slots", []), Chest.SLOTS).count("") == Chest.SLOTS:
		# One loot window (599 amended (2); Jeff: "chests in dwarven hall are
		# inconsistent, some are 4 squares, other text windows"): a chest
		# stocked from a table is laid as a cache of it, its slots empty, the
		# find opened in its window; keyed by its own cell (Chest.cache_cell),
		# so two chests of one table in a level are two finds.
		props["cache"] = table
		props["cache_cell"] = "%d,%d" % [at.x, at.y]
		return
	var slots := Items.tidy(props.get("slots", []), Chest.SLOTS if chest else MONSTER_CARRIES)
	var empty: Array[int] = []
	for slot in slots.size():
		if slots[slot].is_empty():
			empty.append(slot)
	var key := "%s:%d,%d" % [str(config.get("name", "")), at.x, at.y]
	if config.has("generation"):
		key += "#%d" % int(config["generation"])
	var rolled := Items.roll_loot(table, key, empty.size(), chest)
	for i in rolled.size():
		slots[empty[i]] = rolled[i]
	props["slots"] = slots


## Whether [param spec] is a monster of a kind with a class of its own
## (levels/monsters.json "script", the draugr's, decision 548): a monster
## as Monster's own are, its hands, loot and home given the same.
static func _own_class(spec: Dictionary) -> bool:
	var own := str(Monster.kinds().get(str(spec.get("kind", "")), {}).get("script", ""))
	return not own.is_empty() and spec.get("script") == own


## A monster's hands (decision 338): its entry's "wields", else its
## kind's (levels/monsters.json), {"right": id, "left": id}. Its slots
## become a carrier's (Items.CARRIED: the pack, what loot gave it, then the
## two hands), and it fights with them (World.holds_in_hands). A two-handed
## thing goes in the right hand only, the left then empty; an unknown id,
## one that cannot be held, or a left hand that has no room is warned
## about and left out.
static func _arm(props: Dictionary, spec: Dictionary, entry: Dictionary, warnings: Array[String], at: Vector2i) -> void:
	var script := str(spec.get("script", ""))
	if script != MONSTER and script != ANIMAL and not _own_class(spec):
		if entry.has("wields"):
			warnings.append("wields at %s: only a monster wields things" % at)
		return
	var row: Dictionary = Monster.kinds().get(str(spec.get("kind", "")), {})
	var given: Variant = entry.get("wields", row.get("wields", {}))
	if not given is Dictionary or given.is_empty():
		return
	var slots := Items.tidy(props.get("slots", []), Items.CARRIED)
	for hand: Array in [["right", Items.RIGHT_HAND], ["left", Items.LEFT_HAND]]:
		var id := str(given.get(hand[0], ""))
		if id.is_empty():
			continue
		if not Items.exists(id) or int(Items.def(id)["hands"]) == 0:
			warnings.append("wields at %s: %s cannot be held" % [at, id])
			continue
		var right := slots[Items.RIGHT_HAND]
		if hand[1] == Items.LEFT_HAND and (int(Items.def(id)["hands"]) == 2 or not right.is_empty() and int(Items.def(right)["hands"]) == 2):
			warnings.append("wields at %s: no left hand free for %s" % [at, id])
			continue
		slots[hand[1]] = id
	props["slots"] = slots


## A monster spawned outside a level (a raid's, Raids) armed by its kind's
## "wields" as a level's are (_arm; decision 481: raiders came bare-handed).
static func arm(spec: Dictionary) -> void:
	var props: Dictionary = spec.get("props", {})
	var warnings: Array[String] = []
	var at: Variant = spec.get("tile")
	_arm(props, spec, {}, warnings, at if at is Vector2i else Vector2i.ZERO)
	for warning in warnings:
		push_warning("[level] " + warning)
	if not props.is_empty():
		spec["props"] = props


## Whether [param spec] is a chest, a crate, a cart or a monster: what keeps
## or carries things a make or a grave mark is set on (474, 555). A monster
## kind with a class of its own (levels/monsters.json "script", the draugr's,
## 548) is a monster too.
static func _keeps_things(spec: Dictionary) -> bool:
	var script := str(spec.get("script", ""))
	if script in [CHEST, CARGO, MONSTER]:
		return true
	var kind := str(spec.get("kind", ""))
	return not kind.is_empty() and script == str(Monster.kinds().get(kind, {}).get("script", ""))


## The make of what a chest, a crate or a cart keeps or a monster carries
## and drops (decision 474): its entry's props "style" if it is one of Items.STYLES, else the
## level's "item_style" (dungeon sets it per source: below the castle
## dwarven, the tower dark elven), else none. An unknown one is warned
## about and the next tried. Animals and the rest have none.
static func _style(props: Dictionary, spec: Dictionary, config: Dictionary, warnings: Array[String], at: Vector2i) -> void:
	var own: Variant = props.get("style")
	props.erase("style")
	if not _keeps_things(spec):
		if own != null:
			warnings.append("style at %s: only a chest, a crate, a cart or a monster has a make" % at)
		return
	for given: Variant in [own, config.get("item_style")]:
		if given == null:
			continue
		if str(given) in Items.STYLES:
			props["style"] = str(given)
			return
		warnings.append("style at %s: no make %s (Items.STYLES has %s)" % [at, given, ", ".join(Items.STYLES)])


## Whether what a chest keeps or a monster carries and drops is grave goods
## (decision 555): its entry's props "grave" (true or false) if given, else
## the level's "grave_goods" (dungeon's barrow), else not. Kept as props
## "grave": true for World.grave_from.
static func _grave(props: Dictionary, spec: Dictionary, config: Dictionary, warnings: Array[String], at: Vector2i) -> void:
	var own: Variant = props.get("grave")
	props.erase("grave")
	if not _keeps_things(spec):
		if own != null:
			warnings.append("grave at %s: only a chest, a crate, a cart or a monster holds grave goods" % at)
		return
	var grave: Variant = own if own is bool else config.get("grave_goods", false)
	if own != null and own is not bool:
		warnings.append("grave at %s: %s is not true or false" % [at, own])
	if grave == true:
		props["grave"] = true


## A prop read from JSON: body_material by name, numbers as floats except
## sight_range, slots as known item ids, at most a cart's (Items.tidy; the
## chest or container fits them to its size).
static func _prop(key: String, value: Variant) -> Variant:
	if key == "slots":
		return Items.tidy(value, mini(value.size(), Cargo.MAX) if value is Array else 0)
	if key == "body_material" and value is String:
		return GridEntity.BodyMaterial.get(str(value).to_upper(), GridEntity.BodyMaterial.FLESH)
	if key == "sight_range":
		return int(value)
	return value


## A facing from level.json, [dx, dy] each -1, 0 or 1 (not both 0); null
## for anything else.
static func facing_from(value: Variant) -> Variant:
	var at: Variant = _tile(value)
	if at == null:
		return null
	var direction := Vector2i(clampi(at.x, -1, 1), clampi(at.y, -1, 1))
	return direction if direction != Vector2i.ZERO else null


## A monster's idling from level.json: a mode name ("guard", "wander",
## "patrol", "gather", "none") or {"mode", "route": [[x, y], ...], "loop",
## "point": [x, y], "radius", "work"}, as {mode, route (Array of Vector2i), loop,
## point (Vector2i), radius, work}; {} with a warning for an unknown mode. A
## "work" (one of WORKS) is kept on a guard only, else dropped with a warning.
static func idle_from(value: Variant, warnings: Array[String], at: Vector2i) -> Dictionary:
	var given: Dictionary = value if value is Dictionary else {"mode": value}
	var mode := str(given.get("mode", ""))
	if mode not in IDLE_MODES:
		warnings.append("the monster at %s has an unknown idle mode \"%s\" (%s)" % [at, mode, ", ".join(IDLE_MODES)])
		return {}
	var idle := {"mode": mode}
	var route: Array[Vector2i] = []
	var listed: Variant = given.get("route", [])
	if listed is Array:
		for point: Variant in listed:
			var tile: Variant = _tile(point)
			if tile != null:
				route.append(tile)
	if not route.is_empty():
		idle["route"] = route
		idle["loop"] = bool(given.get("loop", true))
	var point: Variant = _tile(given.get("point"))
	if point != null:
		idle["point"] = point
	if given.has("radius"):
		idle["radius"] = int(given["radius"])
	if given.has("work"):
		var work := str(given["work"])
		if work not in WORKS:
			warnings.append("the monster at %s has an unknown work \"%s\" (%s)" % [at, work, ", ".join(WORKS)])
		elif mode != "guard":
			warnings.append("the monster at %s is laid at work \"%s\" but idles \"%s\": a work is a guard's" % [at, work, mode])
		else:
			idle["work"] = work
	return idle


static func _tile(value: Variant) -> Variant:
	if value is Array and value.size() == 2:
		return Vector2i(int(value[0]), int(value[1]))
	return null


# --- Writing ------------------------------------------------------------------

## A layout image from an ASCII map in Terrain's double resolution ("." floor,
## "~" fire, "#" wall, "+" door, anything else void), with [param markers]
## (tile -> legend meaning) on their cells: how the old test room became
## levels/test_room.
static func image_from_rows(rows: Array[String], markers: Dictionary = {}, config := {}) -> Image:
	var width := 1
	for row in rows:
		width = maxi(width, row.length())
	var image := Image.create_empty(width, maxi(rows.size(), 1), false, Image.FORMAT_RGBA8)
	var colour_of := func(meaning: String) -> Color:
		var hex: Variant = config.get("legend", {}).get(meaning, LEGEND.get(meaning, "#000000"))
		return Color(str(hex))
	image.fill(colour_of.call("void"))
	for y in rows.size():
		for x in rows[y].length():
			var meaning := ""
			match rows[y][x]:
				".": meaning = "stone"
				"~": meaning = "fire"
				"#": meaning = "wall"
				"+": meaning = "door"
			if not meaning.is_empty():
				image.set_pixel(x, y, colour_of.call(meaning))
	for tile: Vector2i in markers:
		image.set_pixelv(tile * 2, colour_of.call(str(markers[tile])))
	return image


## A greyscale height image the size of [param layout] from [param heights]
## (cell -> level).
static func height_image(layout: Image, heights: Dictionary) -> Image:
	var image := Image.create_empty(layout.get_width(), layout.get_height(), false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	for cell: Vector2i in heights:
		var grey := clampi(int(heights[cell]), 0, MAX_HEIGHT) * GREY_PER_LEVEL / 255.0
		image.set_pixelv(cell * 2, Color(grey, grey, grey))
	return image
