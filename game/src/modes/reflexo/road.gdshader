shader_type spatial;
// D-085/D-088/D-090: the moving road of the Reflexo mode. The mesh never moves: the pattern
// rides the road through road_offset (m, already mod tile_length, set every physics frame by
// ReflexoTerrain). Local +Z of the mesh = the road direction; local X = across.
// Readability first: a calm, dark, low-contrast surface so the road elements (holes, wet,
// sticky, barriers, ramps) and the hazard warnings are what stands out. The road is
// lane_count lanes of lane_width (D-090), centered: thin, faint dashed lines between the
// lanes (they carry the sense of motion and show where a lane ends), one solid line at each
// road edge (the guard rails stand just outside) and plain dark shoulders past the edges.
// The emission stays under the glow threshold so nothing on the floor blooms.
// The dashes have period tile_length, so the wrap is seamless.
render_mode cull_back;

uniform float road_offset = 0.0;
// Drawn lag (m, per instance) behind road_offset: with physics interpolation the road
// elements are drawn up to one physics frame behind; ReflexoTerrain sets it every frame.
instance uniform float road_lag = 0.0;
uniform float tile_length = 4.0;
// D-088 lanes: count and width (m); the road is lane_count x lane_width wide.
uniform int lane_count = 3;
uniform float lane_width = 4.0;
// Half length of the play area (along): past it the road is a bit darker (the horizon).
uniform float arena_half = 18.0;
uniform float dash_fraction = 0.45;
uniform vec4 base_color : source_color = vec4(0.05, 0.055, 0.072, 1.0);
// Every other lane a hair lighter: the lanes read as strips even between the dashes.
uniform float lane_tint = 0.012;
uniform vec4 lane_color : source_color = vec4(0.55, 0.62, 0.72, 1.0);
uniform vec4 edge_color : source_color = vec4(0.6, 0.5, 0.78, 1.0);
// How much of the line color shows over the base (0..1): low = subtle.
uniform float lane_alpha = 0.28;
uniform float edge_alpha = 0.45;
uniform float lane_half_width = 0.045;
uniform float edge_half_width = 0.07;
// Small emission (well under 1) so the lines read in the dark without blooming.
uniform float line_emission = 0.12;
uniform float outside_dim = 0.8;
// Shoulders past the road edges (the mesh is wider than the road): plain and darker.
uniform vec4 shoulder_color : source_color = vec4(0.018, 0.02, 0.028, 1.0);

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
	float half_road = float(lane_count) * lane_width * 0.5;
	// Position across from the road edge, in lanes (0 .. lane_count).
	float u = (c + half_road) / lane_width;
	float lane_i = floor(u);
	// Dashed lines on the inner lane borders (1 .. lane_count - 1).
	float border = round(u);
	float inner = step(0.5, border) * step(border, float(lane_count) - 0.5);
	float lane = band(abs(u - border) * lane_width, lane_half_width) * inner * step(t, dash_fraction);
	float edge = band(abs(abs(c) - half_road), edge_half_width);
	float inside = step(abs(local_pos.z), arena_half);
	float dim = mix(outside_dim, 1.0, inside);
	float lane_k = lane * lane_alpha;
	float edge_k = edge * edge_alpha;
	vec3 col = base_color.rgb + vec3(lane_tint) * mod(lane_i, 2.0);
	col = mix(col, lane_color.rgb, lane_k);
	col = mix(col, edge_color.rgb, edge_k);
	vec3 glow = (lane_color.rgb * lane_k + edge_color.rgb * edge_k) * line_emission;
	if (abs(c) > half_road + edge_half_width) {
		col = shoulder_color.rgb;
		glow = vec3(0.0);
	}
	ALBEDO = col * dim;
	METALLIC = 0.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	EMISSION = glow * dim;
}
