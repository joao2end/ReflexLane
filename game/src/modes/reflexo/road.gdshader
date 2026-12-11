shader_type spatial;
// D-085: the moving road of the Reflexo mode. The mesh never moves: the pattern rides the
// road through road_offset (m, already mod tile_length, set every physics frame by
// ReflexoTerrain). Local +Z of the mesh = the road direction; local X = across.
// Readability first: a calm, dark, low-contrast surface so the road elements (holes, wet,
// sticky, barriers, ramps) and the hazard warnings are what stands out. Only thin, faint
// dashed lane lines (they carry the sense of motion) and the two road edges; the emission
// stays under the glow threshold so nothing on the floor blooms.
// The dashes have period tile_length, so the wrap is seamless.
render_mode cull_back;

uniform float road_offset = 0.0;
// Drawn lag (m, per instance) behind road_offset: with physics interpolation the road
// elements are drawn up to one physics frame behind; ReflexoTerrain sets it every frame.
instance uniform float road_lag = 0.0;
uniform float tile_length = 4.0;
// Half width of the road (across) and of the play area (along).
uniform float half_width = 18.0;
uniform float arena_half = 18.0;
uniform float lane_spacing = 9.0;
uniform float dash_fraction = 0.4;
uniform vec4 base_color : source_color = vec4(0.05, 0.055, 0.072, 1.0);
uniform vec4 lane_color : source_color = vec4(0.55, 0.62, 0.72, 1.0);
uniform vec4 edge_color : source_color = vec4(0.6, 0.5, 0.78, 1.0);
// How much of the line color shows over the base (0..1): low = subtle.
uniform float lane_alpha = 0.2;
uniform float edge_alpha = 0.35;
uniform float lane_half_width = 0.03;
uniform float edge_half_width = 0.06;
// Small emission (well under 1) so the lines read in the dark without blooming.
uniform float line_emission = 0.12;
// Outside the play area (along) the road is a bit darker: the horizon reads as "coming".
uniform float outside_dim = 0.8;
// Shoulders past the road edges (the mesh is wider than the road): plain and darker.
uniform vec4 shoulder_color : source_color = vec4(0.022, 0.024, 0.034, 1.0);

varying vec3 local_pos;
varying float lag;

void vertex() {
	local_pos = VERTEX;
	lag = road_lag;
}

// 1 inside a band of half width `w` around d = 0, antialiased.
float band(float d, float w) {
	float aa = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(w - aa, w + aa, d);
}

void fragment() {
	float s = local_pos.z - road_offset + lag;
	float c = local_pos.x;
	float t = fract(s / tile_length);
	// Thin dashed lane lines between the lanes (|c| < half_width - lane_spacing / 2).
	float lane_c = round(c / lane_spacing) * lane_spacing;
	float lane = band(abs(c - lane_c), lane_half_width) * step(abs(lane_c), half_width - lane_spacing * 0.5)
		* step(t, dash_fraction);
	// One solid edge line on each side.
	float edge = band(abs(abs(c) - (half_width - 0.3)), edge_half_width);
	float inside = step(abs(local_pos.z), arena_half);
	float dim = mix(outside_dim, 1.0, inside);
	float lane_k = lane * lane_alpha;
	float edge_k = edge * edge_alpha;
	vec3 col = mix(base_color.rgb, lane_color.rgb, lane_k);
	col = mix(col, edge_color.rgb, edge_k);
	vec3 glow = (lane_color.rgb * lane_k + edge_color.rgb * edge_k) * line_emission;
	if (abs(c) > half_width) {
		col = shoulder_color.rgb;
		glow = vec3(0.0);
	}
	ALBEDO = col * dim;
	METALLIC = 0.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	EMISSION = glow * dim;
}
