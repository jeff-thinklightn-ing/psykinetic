// The ground's whole shader, included by ground.gdshader (drawn every frame:
// no discard, so the GPU keeps its early depth test) and by
// ground_sight.gdshader (SIGHT defined: the sight-line cut-out, decision 549
// amended), which Client3D swaps in only while the cut is in, and by
// ground_turf.gdshader (TURF defined, decision 1009): a kit piece's turf
// faces, all grass, with none of the cells' masks (kinds, roads, wear,
// floors, water, shore, the forest's floor) and no light baked in CUSTOM0.
// The ground, one mesh per chunk (Client3D._build_ground): a vertex at every
// cell corner, its light and heat in CUSTOM0 (r: brightness, g: warmth, the
// cells around the corner averaged), so both fade smoothly from cell to cell;
// b: at the foot of a drop, a: at its top, so a ledge's foot is shaded and
// its edge caught by the light.
// Which ground is where comes from kinds, a texel a cell (r grass, g dirt,
// b stone, a sand), read smoothly (Catmull-Rom, not the texels' bilinear
// diamonds) where a two-scale noise pushes it, so kinds meet along soft,
// ragged borders that follow no cell (decision 524), grass wearing through
// the dirt here and there. Each kind's look is noise (noise_tex,
// made at run time) until its ground.<kind> texture has art (decision 437),
// then that texture in world metres, a slow swell on it against the tile's
// repeat; everything over the kinds (the season, wet, the forest's edge,
// light and heat) is the same either way.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#ifdef SIGHT
#include "res://client3d/sight.gdshaderinc"
// A chunk built in sight after the arrival card lifted dithers in, 0..1
// (decision 660: Client3D gives it this variant while it appears).
instance uniform float appear = 1.0;
#endif

uniform sampler2D kinds : filter_linear, repeat_disable;
// The world cell at kinds' texel (0, 0), and the texture's size in cells.
uniform vec2 kinds_origin;
uniform vec2 kinds_size;
uniform vec3 grass : source_color = vec3(0.21, 0.6, 0.25);
uniform vec3 dirt : source_color = vec3(0.45, 0.35, 0.22);
uniform vec3 stone : source_color = vec3(0.56, 0.56, 0.54);
uniform vec3 sand : source_color = vec3(0.78, 0.7, 0.5);
uniform vec3 warm : source_color = vec3(1.0, 0.5, 0.2);
// The kinds' own textures (ground.<kind>, decision 437), each read at the
// world xz over its tile (metres: r grass, g dirt, b stone, a sand) while
// its flag is on.
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool grass_own = false;
uniform bool dirt_own = false;
uniform bool stone_own = false;
uniform bool sand_own = false;
uniform vec4 kind_tiles = vec4(4.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// The far meadow under the low camera (623, terrain's side): past
// far_from metres from far_centre (the camera's aim) the grass mottled in
// patches and a fine speckle read from noise_tex (mipmapped, so it doesn't
// shimmer as the camera's distance changes), faded in over far_fade;
// far_meadow 0 is off.
uniform float far_meadow = 0.0;
uniform vec2 far_centre = vec2(0.0);
uniform float far_from = 22.0;
uniform float far_fade = 8.0;
// Where the water is, a texel a cell like kinds (Client3D._build_ground):
// the bed and the shore beside it darker, wet.
uniform sampler2D water : hint_default_black, filter_linear, repeat_disable;
// The shore field (decision 553, Client3D.shore_image): over the same cells,
// Client3D.SHORE_RES texels a cell, the water's edge where it is a half.
uniform sampler2D shore : hint_default_black, filter_linear, repeat_disable;
// A pond's bank (Client3D.POND_BANK, the depth image's g): 1 at its edge to 0
// POND_BANK m onto the land.
uniform sampler2D bank : hint_default_black, filter_linear, repeat_disable;
// The roads (563, terrain's side, Client3D._road_field): r a dirt road's,
// g a stone road's, a half at its edge, from its curve; SHORE_RES texels a
// cell over the kinds' cells.
uniform sampler2D roads : hint_default_black, filter_linear, repeat_disable;
// A town's worn ground (Client3D._wear_field), SHORE_RES texels a cell over
// the kinds' cells: r beaten earth at doors and on the ways from them (0.5
// plus the signed distance in, as the roads), g a wall's foot (1 at the
// wall, 0 WEAR_FOOT off), b the earth round a town's cobble (read where the
// kinds are read, so it follows the cobble's own wandering edge).
uniform sampler2D wear : hint_default_black, filter_linear, repeat_disable;
// The box (world cells: x, y low; z, w high) round the walled buildings and
// a margin: no wear read outside it, nor on a level with none (empty box).
uniform vec4 wear_box = vec4(0.0, 0.0, -1.0, -1.0);
// Outdoors, the forest's floor (the mask's g): the land runs into it along
// a ragged line.
uniform vec3 forest_floor : source_color = vec3(0.17, 0.26, 0.14);
// The forest's edge from its curve (decision 575, Client3D._edge_field): r
// a half at the edge, more into the forest; g 1 where written (near an
// edge), the cells' mask (the water mask's g) elsewhere. SHORE_RES texels
// a cell over the kinds' cells.
uniform sampler2D forest_edge : hint_default_black, filter_linear, repeat_disable;
// Past pine stands, the needles' own texture there (decision 423's
// ground.needles), so the land's edge meets the floor beyond it.
uniform sampler2D needles_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool needles_own = false;
uniform float needles_tile = 4.0;
uniform float needles_shade = 0.7;
// Outdoors, the sky's light on the floor (as a brightness, like CUSTOM0's
// r, which then holds the cell's own sources alone): the floor is lit to
// the brighter of the two, so a torch's pool shows at night and the hour
// changes one number, not every cell (decision 304). 0 indoors.
uniform float sky_floor = 0.0;
// Under a forest's canopy (decision 477): its cover, a texel a cell like
// kinds (Client3D.canopy_texture, black where there is none), and the sky's
// light on the floor under a full roof, so the floor is lit as the sim
// lights it (Fields.ambient_at): sky_floor in the open, sky_floor_roof
// under the crowns.
uniform sampler2D canopy : hint_default_black, filter_linear, repeat_disable;
// Wet ground (decision 1004): r the marsh, a texel a cell like kinds
// (Client3D.marsh_mask; black, nothing, on a level with none), g how deep a
// hollow the cell lies in. Always on, apart from 889's rain (ground_wet).
uniform sampler2D marsh : hint_default_black, filter_linear, repeat_disable;
uniform float sky_floor_roof = 0.0;
// Umbrage at night (858): the sky's light as the floor had it before the
// night look's lift (Client3D.floor_brightness; below 0, none: sky_floor is
// all of it). The floor's colour takes this one, so every light that falls
// on it (a lantern, a lamp, the moon, the ambient) lights it as before, and
// the lift, sky_floor's over this, is the sky's own light added on top:
// night_sky_light, the ambient and the moon on flat ground, as the ambient
// and a directional light light an albedo. A lamp's pool keeps its strength.
uniform float sky_floor_base = -1.0;
uniform float sky_floor_roof_base = -1.0;
uniform vec3 night_sky_light = vec3(0.0);
// The floor sets (Client3D._floor_sets, decision 285), a byte a cell like
// kinds but read cell by cell, so a floor ends at the walls' line: 0 the
// ground's own look, 1 wood (planks), 2 stone (flagstones), 3 cave (rock),
// 4 dark (the dark tower's polished flags; stone's texture darkened, no
// texture of its own). Each in its swatch, or its floor.<set> texture (4 m
// a tile) once it has one.
uniform sampler2D floors : filter_nearest, repeat_disable;
uniform vec3 floor_wood : source_color = vec3(0.54, 0.42, 0.28);
uniform vec3 floor_stone : source_color = vec3(0.59, 0.58, 0.55);
uniform vec3 floor_cave : source_color = vec3(0.42, 0.4, 0.38);
uniform vec3 floor_dark : source_color = vec3(0.13, 0.23, 0.27);
uniform sampler2D floor_wood_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_cave_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool floor_wood_own = false;
uniform bool floor_stone_own = false;
uniform bool floor_cave_own = false;
// A ruin's kept boards (649; Client3D.FLOOR_WORN, 8, added to their
// set's byte): greyed by floor_worn_grey toward their own grey, darkened to
// floor_worn_dark, and rotted through to the ground under them where a
// slow noise falls under floor_worn_holes, a darker rim round each hole.
uniform float floor_worn_grey = 0.6;
uniform float floor_worn_dark = 0.62;
uniform float floor_worn_holes = 0.38;

varying vec3 world;
// The season (decision 362): x green, y turn (autumn), z snow cover. Grass
// dries toward straw out of season and turns in autumn; snow lies where the
// ground faces up (slopes and steps stay bare), never on a building's floor.
global uniform vec4 season;
// Wet ground (889): how wet the open ground is (WeatherView.wet, 0 while
// Client3D.wet_ground is off or indoors), and the look's daylight
// (710 amended (1)).
global uniform float ground_wet;
global uniform float look_day;
// Where the live zone lies on the world plane (decision 822, Client3D sets it):
// added to a world position, the place on the plane, so a pattern read there
// runs on across two zones drawn side by side and is the same after a swap.
global uniform vec4 plane_origin;
varying float up;
varying vec2 shade;
varying vec2 relief;
varying vec3 slope_normal;
// Hills (decision 525 amended, terrain's side): a relief light, as a relief
// map's hillshade, from the screen's upper left (Client3D.hillshade_light,
// turned with the camera's yaw, whatever the hour), and how strongly a
// slope is lit by it (0 where a level has no relief: the castle as before);
// a slope's light held between these shares of the flat's.
uniform vec3 relief_light = vec3(-0.5, 0.7, -0.5);
uniform float slope_shade = 0.0;
const float SLOPE_DARKEST = 0.5;
const float SLOPE_LIGHTEST = 1.35;

// Smooth noise 0..1 with about one feature per unit of p, read from
// noise_tex (FastNoiseLite, made at run time, 64 features across before it
// repeats), turned at an odd angle so no repeat lines up with the cells.
float noise(vec2 p) {
	return texture(noise_tex, mat2(vec2(0.913, 0.408), vec2(-0.408, 0.913)) * p / 64.0).r;
}

// [param tex] at [param uv] by Catmull-Rom over its texels ([param size]):
// smooth, and through each texel's own value, so a lone cell of a kind
// still shows (a B-spline would lose it); nine bilinear reads.
vec4 smooth_read(sampler2D tex, vec2 uv, vec2 size) {
	vec2 at = uv * size;
	vec2 one = floor(at - 0.5) + 0.5;
	vec2 f = at - one;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 at0 = (one - 1.0) / size;
	vec2 at3 = (one + 2.0) / size;
	vec2 at12 = (one + w2 / w12) / size;
	vec4 sum = texture(tex, vec2(at0.x, at0.y)) * w0.x * w0.y;
	sum += texture(tex, vec2(at12.x, at0.y)) * w12.x * w0.y;
	sum += texture(tex, vec2(at3.x, at0.y)) * w3.x * w0.y;
	sum += texture(tex, vec2(at0.x, at12.y)) * w0.x * w12.y;
	sum += texture(tex, vec2(at12.x, at12.y)) * w12.x * w12.y;
	sum += texture(tex, vec2(at3.x, at12.y)) * w3.x * w12.y;
	sum += texture(tex, vec2(at0.x, at3.y)) * w0.x * w3.y;
	sum += texture(tex, vec2(at12.x, at3.y)) * w12.x * w3.y;
	sum += texture(tex, vec2(at3.x, at3.y)) * w3.x * w3.y;
	return max(sum, vec4(0.0));
}

float fbm(vec2 p) {
	float total = 0.0;
	float amount = 0.5;
	// Each octave turned, so no axis lines up with the grid.
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		total += amount * noise(p);
		p = turn * p * 2.03 + 11.7;
		amount *= 0.5;
	}
	return total;
}

// Two numbers 0..1 for a lattice point, by integer mixing: exact however
// far from the origin.
vec2 hash2(vec2 p) {
	uvec2 v = uvec2(ivec2(p)) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	return vec2(v) / 4294967295.0;
}

// Cobbles: the distance to the nearest stone's edge (small at the joints)
// and that stone's own random tint.
vec2 cobbles(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	float tint = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = vec2(float(x), float(y));
			vec2 seed = hash2(i + at);
			float d = length(at + 0.15 + 0.7 * seed - f);
			if (d < nearest) {
				second = nearest;
				nearest = d;
				tint = seed.x;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec2(second - nearest, tint);
}

// Boards (or slabs) laid in rows row deep, each about run
// long, every row shifted: how far p is from the nearest joint (in
// metres) and the board's own random tint.
vec2 boards(vec2 p, float row, float run) {
	float r = floor(p.y / row);
	vec2 seed = hash2(vec2(r, 7.0));
	float size = run * (0.7 + 0.6 * seed.x);
	float along = p.x / size + seed.y;
	float across = fract(p.y / row);
	float joint = min(min(across, 1.0 - across) * row, min(fract(along), 1.0 - fract(along)) * size);
	return vec2(joint, hash2(vec2(r, floor(along) + 101.0)).x);
}

// [param tex] at [param at] over [param tile] metres, with the pixel's own
// rate of change (worked out before any branch, so its mipmap is right
// where kinds meet), under a slow swell so the tile's repeat doesn't show
// as a grid.
vec3 tiled(sampler2D tex, vec2 at, float tile, vec2 dx, vec2 dy, float salt) {
	return textureGrad(tex, at / tile, dx / tile, dy / tile).rgb * (0.86 + 0.28 * fbm(at * 0.18 + salt));
}

#ifdef TURF
// A turf face's grass (decision 1009): grass_tex in world metres as the
// ground lays it, from above on a gentle face; from the side past about 55
// degrees (TURF_STEEP, the up of the face's normal), where the top's lay
// would streak down it; blended across TURF_BLEND, and between the two
// sides by the way the face looks, so no seam shows. All three read on every
// pixel, their rates of change worked out before any choice.
const float TURF_STEEP = 0.57;
const float TURF_BLEND = 0.1;
// The open ground's floor light with no lamp by it (Client3D.FLOOR_DARKEST,
// floor_brightness(0): what its CUSTOM0 holds there), so the turf keeps the
// ground's floor at dusk and by night rather than the sky's alone.
const float TURF_FLOOR = 0.3;
// The relief light on a turf face (525 amended's hillshade): a share of the
// ground's strength and held nearer the flat's light. The ground's
// slope_shade reaches SLOPE_DARKEST at about 6 degrees from the light, right
// for walked slopes; a mound's faces are steeper and the sun already shades
// them, so at the ground's own strength the whole near side of a barrow (the
// side the camera sees, the light being the screen's upper left) was one
// block at half the ground's light (the coordinator's look, 12-21, dusk).
const float TURF_HILL = 0.3;
const float TURF_DARKEST = 0.78;
vec3 turf_grass(vec3 p, vec3 n, float tile) {
	vec3 on = p + plane_origin.xyz;
	vec2 top_at = on.xz;
	vec2 x_at = vec2(on.z, on.y);
	vec2 z_at = vec2(on.x, on.y);
	vec3 top = tiled(grass_tex, top_at, tile, dFdx(top_at), dFdy(top_at), 0.0);
	vec3 side_x = tiled(grass_tex, x_at, tile, dFdx(x_at), dFdy(x_at), 0.0);
	vec3 side_z = tiled(grass_tex, z_at, tile, dFdx(z_at), dFdy(z_at), 0.0);
	float toward_x = smoothstep(0.3, 0.7, abs(n.x) / max(abs(n.x) + abs(n.z), 0.0001));
	float side = 1.0 - smoothstep(TURF_STEEP - TURF_BLEND, TURF_STEEP + TURF_BLEND, abs(n.y));
	return mix(top, mix(side_z, side_x, toward_x), side);
}
#endif

vec3 floor_look(int floor_set, vec2 at, float fine, vec2 pixel) {
	if (floor_set == 1) {
		if (floor_wood_own) {
			return texture(floor_wood_tex, at / 4.0).rgb;
		}
		vec2 board = boards(at, 0.2, 1.6);
		vec3 here = floor_wood * (0.8 + 0.32 * board.y) * (0.93 + 0.14 * noise(vec2(at.x * 0.9, at.y * 28.0)));
		return here * mix(0.5, 1.0, smoothstep(0.004, 0.016, board.x));
	}
	if (floor_set == 2) {
		if (floor_stone_own) {
			return texture(floor_stone_tex, at / 4.0).rgb;
		}
		vec2 slab = boards(mat2(vec2(0.0, 1.0), vec2(-1.0, 0.0)) * at, 0.7, 0.9);
		vec3 here = floor_stone * (0.84 + 0.22 * slab.y) * (0.92 + 0.16 * fbm(at * 1.3 + slab.y * 9.0)) * (0.95 + 0.1 * fine);
		return here * mix(0.58, 1.0, smoothstep(0.012, 0.04, slab.x));
	}
	if (floor_set == 4) {
		// The dark tower's polished floor (659, art-kit's side): stone's own
		// texture (or its look) for the grain, brought down to floor_dark;
		// flags 2 x 2 cells on the cells' lines with tight dark joints; on
		// about one flag edge in four a thin pale inlay.
		float grain = floor_stone_own ? dot(texture(floor_stone_tex, at / 4.0).rgb, vec3(0.333))
				: 0.55 + 0.12 * fbm(at * 1.3 + 40.0);
		vec2 flags = (at + 0.5) / 2.0;
		vec2 flag = floor(flags);
		vec2 from_edge = fract(flags) * 2.0;
		vec2 seed = hash2(flag + vec2(31.0, 17.0));
		vec3 here = floor_dark * (0.7 + 0.6 * grain) * (0.92 + 0.16 * seed.x);
		float joint = min(min(from_edge.x, 2.0 - from_edge.x), min(from_edge.y, 2.0 - from_edge.y));
		// The joints and the inlay are under a pixel far off: widened by the
		// pixel's own size ([param pixel], the ground's metres a pixel, x and
		// y: from_edge runs as at does), so they fade there rather than crawl.
		here *= mix(0.55, 1.0, smoothstep(0.006, 0.016 + max(pixel.x, pixel.y), joint));
		// The inlay sits a hand in from a flag's low x or low y edge.
		float wide_x = 0.01 + pixel.x;
		float wide_y = 0.01 + pixel.y;
		float inlay_x = step(0.75, seed.y) * (1.0 - smoothstep(wide_x * 0.6, wide_x, abs(from_edge.x - 0.12)));
		float inlay_y = step(0.75, hash2(flag + vec2(5.0, 61.0)).x) * (1.0 - smoothstep(wide_y * 0.6, wide_y, abs(from_edge.y - 0.12)));
		// Its colour halfway from the pale (0.56, 0.7, 0.69) to floor_dark (the
		// coordinator, on the in-game still: the pale read nearly white).
		return mix(here, vec3(0.345, 0.465, 0.48), max(inlay_x, inlay_y) * 0.85);
	}
	if (floor_cave_own) {
		return texture(floor_cave_tex, at / 4.0).rgb;
	}
	return floor_cave * (0.72 + 0.42 * fbm(at * 0.7 + 60.0)) * (0.9 + 0.2 * noise(at * 5.0 + 3.0));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
#ifdef TURF
	// A kit piece has no CUSTOM0: the turf takes the light of the ground
	// with no lamp by it (TURF_FLOOR, no warmth) and no ledge's foot or top.
	shade = vec2(TURF_FLOOR, 0.0);
	relief = vec2(0.0);
#else
	shade = CUSTOM0.rg;
	relief = CUSTOM0.ba;
#endif
	slope_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// How far the kinds are pushed (cells), at the slow scale and the quick;
// how wide the band where two kinds meet; how much grass wears through dirt.
const float KIND_DRIFT = 1.5;
const float KIND_WOBBLE = 0.35;
const float KIND_EDGE = 0.25;
const float GRASS_WEAR = 0.7;

// Wet ground (889): stone, dirt and sand darkened by WET_DARK at full wet,
// grass by WET_GRASS, by night WET_NIGHT of that (858's lifted night floor
// stays: wet cobbles no darker than 0.9 of dry); the hard ground's
// roughness toward WET_ROUGH, a soft sheen of the sky. Dry under floors,
// fading to dry over WET_EDGE of a cell beside one (a porch, a doorway),
// and less under a forest's roof.
const float WET_DARK = 0.3;
const float WET_GRASS = 0.1;
const float WET_NIGHT = 0.3;
const float WET_ROUGH = 0.55;
const float WET_EDGE = 0.35;
// The marsh (1004): the grass darkened toward wet earth, its gloss, and still
// pools where the noise (and a hollow, more) passes MARSH_POOL_FROM, in a
// peaty water's colour and near-mirror smooth.
const vec3 MARSH_TINT = vec3(0.4, 0.45, 0.3);
const float MARSH_GLOSS = 0.7;
const float MARSH_POOL_FROM = 0.5;
// A band of black mud round each pool, MARSH_MUD_BAND under its line.
const float MARSH_MUD_BAND = 0.1;
const vec3 MARSH_MUD = vec3(0.05, 0.045, 0.03);
const float MARSH_POOL_SCALE = 0.45;
const float MARSH_HOLLOW = 0.35;
const vec3 MARSH_POOL = vec3(0.035, 0.05, 0.045);
const float MARSH_POOL_ROUGH = 0.12;

bool floor_at(ivec2 cell) {
	return texelFetch(floors, clamp(cell, ivec2(0), ivec2(kinds_size) - 1), 0).r > 0.5 / 255.0;
}

// 1 in the open, falling to 0 at the edge of a floor's cell beside it.
float dry_edge(vec2 in_kinds, ivec2 cell) {
	vec2 f = fract(in_kinds);
	ivec2 side = ivec2(f.x < 0.5 ? -1 : 1, f.y < 0.5 ? -1 : 1);
	vec2 off = min(f, 1.0 - f);
	float x = floor_at(cell + ivec2(side.x, 0)) ? smoothstep(0.0, WET_EDGE, off.x) : 1.0;
	float y = floor_at(cell + ivec2(0, side.y)) ? smoothstep(0.0, WET_EDGE, off.y) : 1.0;
	return min(x, y);
}

// The grass and the dirt lifted toward the capsule days' greens (decision
// 532, Jeff: "tone 8 approved, good improvement"): the grass turned
// GRASS_HUE degrees toward green and its saturation and value raised, the
// dirt's a little; worked out in linear light, about the grey axis.
const float GRASS_HUE = 20.0;
const float GRASS_SAT = 1.45;
const float GRASS_VAL = 1.22;
const float DIRT_SAT = 1.15;
const float DIRT_VAL = 1.1;
// A town's turf (880): TURF_SAT of the meadow's colour kept, TURF_EARTH of
// the way to the earth's hue, TURF_VAL as bright.
const float TURF_SAT = 0.72;
const float TURF_EARTH = 0.12;
const float TURF_VAL = 0.95;

vec3 hue_turn(vec3 c, float degrees) {
	float a = radians(degrees);
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

vec3 lift(vec3 c, float sat, float val) {
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	return clamp(mix(vec3(grey), c, sat) * val, 0.0, 1.0);
}

void fragment() {
	// Seen through where it hides the player (decision 549).
#ifdef SIGHT
	if (sight_cut_here(world, FRAGCOORD.xy)) {
		discard;
	}
	if (appear < 1.0 && sight_dither(FRAGCOORD.xy) >= appear) {
		discard;
	}
#endif
	// On the plane (822): the kinds' origin and far_centre are set on it too.
	vec2 at = world.xz + plane_origin.xz;
#ifdef TURF
	// A kit piece's turf (1009): grass alone, none of the cells' masks.
	vec4 weights = vec4(1.0, 0.0, 0.0, 0.0);
	vec4 wear_here = vec4(0.0);
	float beaten = 0.0;
#else
	// Where the kinds are read: pushed about at two scales, a slow drift of
	// up to a cell and a half (about 3 m across) and a quicker wobble (about
	// 0.7 m), so a border wanders and frays and never follows the cells.
	vec2 drift = vec2(fbm(at * 0.33), fbm(at * 0.33 + 31.0)) - 0.5;
	vec2 wobble = vec2(noise(at * 1.4 + 17.0), noise(at * 1.4 + 43.0)) - 0.5;
	vec2 uv = (at - kinds_origin + 0.5 + drift * KIND_DRIFT + wobble * KIND_WOBBLE) / kinds_size;
	vec4 weights = smooth_read(kinds, uv, kinds_size);
	// Grass wears through the dirt in patches.
	weights.r += weights.g * GRASS_WEAR * smoothstep(0.55, 0.8, fbm(at * 0.9 + 50.0));
	// Each kind's own ragged edge, then the strongest kept, with a soft band
	// where two meet.
	weights += (vec4(noise(at * 2.3), noise(at * 2.3 + 5.0), noise(at * 2.3 + 9.0), noise(at * 2.3 + 13.0)) - 0.5) * 0.3;
	float strongest = max(max(weights.r, weights.g), max(weights.b, weights.a));
	weights = smoothstep(vec4(0.0), vec4(KIND_EDGE), weights - (strongest - KIND_EDGE));
	weights /= max(weights.r + weights.g + weights.b + weights.a, 0.0001);
	// A road over the kinds (563, terrain's side): its own kind where its
	// curve's field is over a half, the edge worn by a noise at two scales,
	// never the cells. A dirt road is never laid over stone (563 amended
	// (1)): where a road runs into a cobbled square it stops at the
	// cobble's own ragged edge, not as dirt lying on the stones.
	vec2 road = texture(roads, (at - kinds_origin + 0.5) / kinds_size).rg;
	float worn = (noise(at * 2.1 + 70.0) - 0.5) * 0.3 + (noise(at * 6.0 + 71.0) - 0.5) * 0.12;
	float off_stone = 1.0 - smoothstep(0.3, 0.7, weights.b);
	weights = mix(weights, vec4(0.0, 1.0, 0.0, 0.0), smoothstep(0.42, 0.58, road.r + worn) * off_stone);
	weights = mix(weights, vec4(0.0, 0.0, 1.0, 0.0), smoothstep(0.42, 0.58, road.g + worn));
	// A town's worn ground: beaten earth where feet go, grass wearing back
	// in patches at its edge; the earth round the cobble, the stones thinning
	// into it.
	vec4 wear_here = vec4(0.0);
	float wear_band = 0.0;
	if (all(greaterThanEqual(at, wear_box.xy)) && all(lessThanEqual(at, wear_box.zw))) {
		wear_here = texture(wear, (at - kinds_origin + 0.5) / kinds_size);
		wear_band = texture(wear, uv).b;
	}
	// The band thinned here and there, its breaks warped and its width
	// wandering, so its teeth never keep the cobble's own pitch. A break fades
	// the earth rather than cutting it: cut, it left islands of earth standing
	// apart in the grass once the band kept off the stones.
	vec2 warp = vec2(noise(at * 0.37 + 11.0), noise(at * 0.37 + 29.0)) - 0.5;
	float band_break = smoothstep(0.45, 0.7, noise(at * 1.3 + 95.0 + warp * 2.6));
	wear_band -= 0.14 * (noise(at * 0.21 + 51.0) - 0.4);
	// The band is earth beside the cobble, never on it: it stops at the paved
	// edge as the footway does (the coordinator's sheet, 11-12: shards on the
	// stones read as a glitch).
	wear_band *= off_stone;
	// A footway, not a road: grass grows back into it in patches and never
	// quite leaves it, fading the earth there rather than cutting it, so a way
	// reads as one line walked and not as blots apart in the grass.
	float path = wear_here.r * off_stone - 0.12 * (noise(at * 3.1 + 5.0) - 0.5);
	float grown_back = smoothstep(0.5, 0.78, noise(at * 0.8 + 77.0));
	float beaten = smoothstep(0.42, 0.58, max(path, wear_band) + worn * 1.4)
			* (1.0 - 0.55 * mix(band_break, grown_back, step(wear_band, path)));
	weights = mix(weights, vec4(0.0, 1.0, 0.0, 0.0), beaten * mix(0.72, 1.0, smoothstep(0.0, 0.1, wear_band - path)));
	// A few cobbles sit loose in the band's earth (the cobble's own stones,
	// one in five or so).
	if (wear_band > 0.3) {
		vec2 stones = cobbles(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * at * 1.6);
		float loose = step(0.8, stones.y) * smoothstep(0.35, 0.6, wear_band);
		weights = mix(weights, vec4(0.0, 0.0, 1.0, 0.0), loose);
		beaten *= 1.0 - loose;
	}
#endif

	// Each kind's look, worked out only where it shows.
	float fine = noise(at * 7.0);
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	vec3 colour = vec3(0.0);
	if (weights.r > 0.0) {
#ifdef TURF
		vec3 here = grass_own ? turf_grass(world, slope_normal, kind_tiles.r)
				: grass * (0.82 + 0.36 * fbm(at * 0.18)) * (0.92 + 0.16 * fine);
#else
		vec3 here = grass_own ? tiled(grass_tex, at, kind_tiles.r, dx, dy, 0.0)
				: grass * (0.82 + 0.36 * fbm(at * 0.18)) * (0.92 + 0.16 * fine);
#endif
		if (far_meadow > 0.0) {
			float far_share = far_meadow * smoothstep(far_from - far_fade * 0.5, far_from + far_fade * 0.5, distance(at, far_centre));
			float meadow_patch = fbm(at * 0.07 + 120.0);
			float speck = textureGrad(noise_tex, at / 1.7, dx / 1.7, dy / 1.7).r;
			here *= mix(1.0, 0.8 + 0.4 * meadow_patch, far_share);
			here = mix(here, here * vec3(1.18, 1.14, 0.82), far_share * 0.6 * smoothstep(0.5, 0.72, speck));
		}
		here = mix(here, here * vec3(1.12, 1.05, 0.7), smoothstep(0.55, 0.75, noise(at * 0.31 + 3.0)));
		float grey = clamp(dot(here, vec3(0.3, 0.55, 0.15)) * 3.0, 0.6, 1.3);
		here = mix(here, vec3(0.3, 0.25, 0.1) * grey, (1.0 - season.x) * 0.5);
		here = mix(here, vec3(0.34, 0.17, 0.04) * grey, season.y * 0.3 * smoothstep(0.35, 0.7, noise(at * 0.5 + 60.0)));
		vec3 meadow = lift(max(hue_turn(here, GRASS_HUE), vec3(0.0)), GRASS_SAT, GRASS_VAL);
		if (wear_here.a > 0.0) {
			// A town's turf (a): duller, a little toward the earth, the same
			// grass under it; its edge ragged.
			float turf = smoothstep(0.0, 1.0, wear_here.a + (noise(at * 0.55 + 140.0) - 0.5) * 0.5);
			float grey = dot(meadow, vec3(0.3, 0.55, 0.15));
			vec3 dull = mix(vec3(grey), meadow, TURF_SAT);
			vec3 earth = lift(dirt, DIRT_SAT, DIRT_VAL);
			dull = mix(dull, earth * (grey / max(dot(earth, vec3(0.3, 0.55, 0.15)), 0.01)), TURF_EARTH) * TURF_VAL;
			meadow = mix(meadow, dull, turf);
		}
		colour += meadow * weights.r;
	}
	if (weights.g > 0.0) {
		colour += lift(dirt_own ? tiled(dirt_tex, at, kind_tiles.g, dx, dy, 7.0)
				: dirt * (0.85 + 0.3 * fbm(at * 0.6 + 7.0)) * (0.9 + 0.2 * noise(at * 9.0)), DIRT_SAT, DIRT_VAL) * weights.g;
	}
	if (weights.b > 0.0 && stone_own) {
		colour += tiled(stone_tex, at, kind_tiles.b, dx, dy, 13.0) * weights.b;
	} else if (weights.b > 0.0) {
		vec2 cobble = cobbles(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * at * 1.6);
		vec3 here = stone * (0.86 + 0.2 * cobble.y) * (0.94 + 0.12 * fine);
		colour += here * mix(0.62, 1.0, smoothstep(0.02, 0.12, cobble.x)) * weights.b;
	}
	if (weights.a > 0.0 && sand_own) {
		colour += tiled(sand_tex, at, kind_tiles.a, dx, dy, 21.0) * weights.a;
	} else if (weights.a > 0.0) {
		colour += sand * (0.92 + 0.12 * noise(at * 0.5 + 21.0))
				* (0.96 + 0.08 * noise(vec2(at.x * 1.5 + at.y * 0.4, at.y * 6.0))) * weights.a;
	}

#ifdef TURF
	int floor_set = 0;
	bool open_cell = true;
#else
	ivec2 cell = ivec2(floor(at - kinds_origin + 0.5));
	int floor_set = int(round(texelFetch(floors, clamp(cell, ivec2(0), ivec2(kinds_size) - 1), 0).r * 255.0));
	bool open_cell = floor_set == 0;
	if (floor_set >= 8) {
		floor_set -= 8;
		float rot = noise(at * 1.6 + 31.0) * 0.7 + noise(at * 5.0 + 7.0) * 0.3;
		if (rot < floor_worn_holes) {
			floor_set = 0;
		} else {
			vec3 boards = floor_look(floor_set, at, fine, abs(dx) + abs(dy));
			vec3 grey = vec3(dot(boards, vec3(0.3, 0.59, 0.11)));
			colour = mix(boards, grey, floor_worn_grey) * floor_worn_dark * mix(0.6, 1.0, smoothstep(floor_worn_holes, floor_worn_holes + 0.06, rot));
		}
	} else if (floor_set > 0) {
		colour = floor_look(floor_set, at, fine, abs(dx) + abs(dy));
	}
#endif

	if (floor_set == 0) {
		// Beaten earth darker and duller than a road's; a wall's foot damp.
		// Trodden earth duller and darker than a road's.
		vec3 trodden = mix(vec3(dot(colour, vec3(0.3, 0.55, 0.15))), colour, 0.8) * 0.88;
		colour = mix(colour, trodden, beaten) * (1.0 - 0.32 * wear_here.g);
	}
	colour *= mix(1.0, 0.5, relief.x) * (1.0 + 0.14 * relief.y);
	// A slope facing the relief light lighter, one facing away plainly
	// darker, the flat as it was: hills read at a glance at any hour (the
	// sun lights everything as before, over this).
	if (slope_shade > 0.0) {
		float facing = dot(slope_normal, relief_light) - relief_light.y;
#ifdef TURF
		colour *= clamp(1.0 + slope_shade * TURF_HILL * facing, TURF_DARKEST, SLOPE_LIGHTEST);
#else
		colour *= clamp(1.0 + slope_shade * facing, SLOPE_DARKEST, SLOPE_LIGHTEST);
#endif
	}
#ifdef TURF
	float wet = 0.0;
	float forest = 0.0;
	float roof = 0.0;
#else
	float shore_r = texture(shore, (at - kinds_origin + 0.5) / kinds_size).r;
	// A pond's bank (Client3D.POND_BANK): a bare, muddy rim, its width wandering,
	// broken by noise; the wet band over it.
	float bank_g = texture(bank, (at - kinds_origin + 0.5) / kinds_size).g;
	float rim = smoothstep(0.15 + 0.4 * noise(at * 0.6 + 23.0), 0.8, bank_g) * (1.0 - smoothstep(0.5, 0.6, shore_r));
	rim *= smoothstep(0.25, 0.55, noise(at * 1.3 + 17.0) + 0.25);
	// On grass only: a dock's dirt, a floor or a road by the water keeps its own.
	rim *= weights.r * float(floor_set == 0);
	colour = mix(colour, dirt * vec3(0.72, 0.68, 0.62), rim);
	float wet = smoothstep(0.3, 0.55, shore_r);
	colour = mix(colour, colour * vec3(0.5, 0.58, 0.62), wet);
	vec2 edge = texture(forest_edge, uv).rg;
	float forest = smoothstep(0.35, 0.65, mix(texture(water, uv).g, edge.r, edge.g) + (noise(at * 1.9 + 40.0) - 0.5) * 0.35);
	// Under a grown forest's roof (decisions 466, 467) the grass is needles
	// where the cover passes a half, raggedly; the path's dirt and the
	// floors stay.
	float roof = texture(canopy, (at - kinds_origin + 0.5) / kinds_size).r;
	if (floor_set == 0) {
		forest = max(forest, smoothstep(0.45, 0.75, roof + (noise(at * 1.3 + 70.0) - 0.5) * 0.3) * weights.r);
	}
#endif
	float wet_rough = 0.0;
	if (ground_wet > 0.0 && open_cell) {
#ifdef TURF
		float wet_here = ground_wet;
#else
		float wet_here = ground_wet * (1.0 - 0.7 * roof) * dry_edge(at - kinds_origin + 0.5, cell);
#endif
		float hard = clamp(weights.g + weights.b + weights.a, 0.0, 1.0);
		colour *= 1.0 - wet_here * mix(WET_GRASS, WET_DARK, hard) * mix(WET_NIGHT, 1.0, look_day);
		wet_rough = wet_here * hard * (1.0 - forest);
	}
	float pool = 0.0;
#ifndef TURF
	// A marsh (1004) lies on open ground only: a kit piece's turf has no marsh field (1009).
	if (open_cell) {
		vec2 marsh_at = texture(marsh, (at - kinds_origin + 0.5) / kinds_size).rg;
		float marsh_here = marsh_at.r * (1.0 - forest);
		if (marsh_here > 0.0) {
			colour = mix(colour, colour * MARSH_TINT, marsh_here);
			wet_rough = max(wet_rough, marsh_here * MARSH_GLOSS);
			float lie = fbm(at * MARSH_POOL_SCALE + 30.0) + marsh_at.g * MARSH_HOLLOW;
			colour = mix(colour, MARSH_MUD, 0.8 * marsh_here * smoothstep(MARSH_POOL_FROM - MARSH_MUD_BAND, MARSH_POOL_FROM, lie));
			pool = marsh_here * smoothstep(MARSH_POOL_FROM, MARSH_POOL_FROM + 0.06, lie);
			colour = mix(colour, MARSH_POOL, pool);
		}
	}
	vec3 under_trees = needles_own ? textureGrad(needles_tex, at / needles_tile, dx / needles_tile, dy / needles_tile).rgb * needles_shade
			: forest_floor * (0.8 + 0.4 * fbm(at * 0.4 + 50.0));
	colour = mix(colour, under_trees, forest);
#endif
	if (floor_set == 0) {
		// Less snow lies under the roof: a third under full cover.
		float drift = (0.85 + 0.3 * fbm(at * 0.7 + 80.0)) * (1.0 - 0.7 * roof);
		colour = mix(colour, vec3(0.9, 0.93, 0.97), clamp(season.z * drift, 0.0, 1.0) * smoothstep(0.75, 0.95, up) * (1.0 - wet));
	}

	// Light and heat as the old floor had them, worked out in sRGB.
	float sky_here = mix(sky_floor, sky_floor_roof, roof);
	float base_here = sky_floor_base < 0.0 ? sky_here : mix(sky_floor_base, sky_floor_roof_base, roof);
	vec3 lit = pow(colour, vec3(1.0 / 2.2)) * max(shade.r, base_here);
	vec3 warm_srgb = pow(warm, vec3(1.0 / 2.2));
	ALBEDO = pow(mix(lit, warm_srgb, shade.g), vec3(2.2));
	float lift = max(pow(sky_here, 2.2) - pow(base_here, 2.2), 0.0) * (1.0 - shade.g);
	EMISSION = pow(warm_srgb * shade.g, vec3(2.2)) + colour * lift * night_sky_light;
	ROUGHNESS = mix(1.0, WET_ROUGH, wet_rough);
	// A marsh's still pools (1004): glossy over whatever the rain left.
	ROUGHNESS = mix(ROUGHNESS, MARSH_POOL_ROUGH, pool);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
