// Gold's glint on the ground (client3d/gold_heap.gd; TASK 35): a star facing
// the camera, sized in the world, depth-tested, added to what is behind it.
// It flashes `flash` seconds every `every` at its own `phase` on `clock` (the
// script's, GoldHeap.tick each drawn frame, so a still's place in the flash is read from the
// log: GoldHeap.flash_place), is dark between flashes, and is not drawn beyond
// `reach` metres (cells) of `focus`, the player's place. Its colour is the art
// kit's palette's gold.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D palette : source_color, filter_nearest;
uniform vec2 gold_uv;
uniform float every = 2.5;
uniform float flash = 0.25;
uniform float peak = 0.075;
uniform float reach = 16.0;
uniform vec3 focus;
uniform float clock = 0.0;
instance uniform float phase = 0.0;

varying float shown;

void vertex() {
	// Faces the camera, keeping its place and its world size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec2 off = MODEL_MATRIX[3].xz - focus.xz;
	shown = dot(off, off) <= reach * reach ? 1.0 : 0.0;
}

void fragment() {
	float t = mod(clock + phase, every);
	float pulse = smoothstep(0.0, peak, t) * (1.0 - smoothstep(peak, flash, t));
	vec2 p = UV * 2.0 - 1.0;
	float streaks = max(exp(-abs(p.x) * 16.0) * exp(-abs(p.y) * 2.6), exp(-abs(p.y) * 16.0) * exp(-abs(p.x) * 2.6));
	float core = exp(-dot(p, p) * 12.0);
	vec3 gold = texture(palette, gold_uv).rgb;
	ALBEDO = mix(gold, vec3(1.0), core * 0.6) * (streaks + core) * pulse * shown;
}
