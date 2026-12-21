// A far landmark (650, terrain's side): drawn at its true place, or pulled
// in along its line from the camera and scaled to look the same (FAR_DRAW),
// so the haze can't be the fog's (it would fog it by where it is drawn, not
// where it stands): the fog off on it, and its haze worked out here from its
// true distance (true_distance, set per landmark) on the scene's own curve
// (623 amended (3); Client3D.far_haze is the same): the low camera's depth
// fog, depth_begin to depth_end, out to hand_over, then lighter, rising from
// there toward most (or the fog there, if thicker) over span.
// Lit as the land is (991, the coordinator's ruling on TASK 99's look: one
// flat unlit grey read as a cut-out): the scene's sun and moon and its
// ambient light it, so its faces differ by the sun's direction and at night
// it takes the sky's ambient as the land does. The air mixed as the scene
// fog mixes the land: the lit body by (1 - share), the haze's colour by
// share, as light of its own. Lit as the walls' own material is (a
// StandardMaterial3D, roughness 0.9: _wall_material), so at the hand-over
// the far piece and the real walls take the same sun the same way.
// The piece's own vertex colour multiplies its body (991, art-kit's
// far.castle: darker in openings, slits, the gate passage and under its
// ledges); a mesh with none reads white, its body as it is.
// A foot (near_body.a 1) takes near_body inside hand_over, toward half of
// it: close in, what stands round a far piece is the wood's floor, not the
// far land's pale green.
shader_type spatial;
render_mode fog_disabled, cull_back;

uniform vec3 haze : source_color = vec3(0.7, 0.75, 0.8);
uniform float depth_begin = 150.0;
uniform float depth_end = 280.0;
uniform float hand_over = 120.0;
uniform float most = 0.85;
uniform float span = 450.0;
instance uniform vec3 body : source_color = vec3(0.4);
instance uniform vec4 near_body : source_color = vec4(0.0);
instance uniform float true_distance = 0.0;

float fog_at(float d) {
	return clamp((d - depth_begin) / max(depth_end - depth_begin, 0.001), 0.0, 1.0);
}

void fragment() {
	float share = fog_at(true_distance);
	if (true_distance > hand_over) {
		float at_hand = fog_at(hand_over);
		share = at_hand + (max(most, at_hand) - at_hand) * (1.0 - exp(-(true_distance - hand_over) / span));
	}
	vec3 own = body;
	if (near_body.a > 0.0) {
		own = mix(near_body.rgb, body, clamp((true_distance - 0.5 * hand_over) / (0.5 * hand_over), 0.0, 1.0));
	}
	own *= COLOR.rgb;
	ALBEDO = own * (1.0 - share);
	EMISSION = haze * share;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
