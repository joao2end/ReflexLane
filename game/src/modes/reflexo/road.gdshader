shader_type spatial;
// D-085: the moving road of the Reflexo mode. The mesh never moves: the pattern rides the
// road through road_offset (m, already mod tile_length, set every physics frame by
// ReflexoTerrain). Local +Z of the mesh = the road direction; local X = across.
// Every scrolling feature has a period that divides tile_length, so the wrap is seamless.
render_mode cull_back;

uniform float road_offset = 0.0;
uniform float tile_length = 4.0;
// Half width of the road (across) and of the play area (along): static start/finish lines.
uniform float half_width = 18.0;
uniform float arena_half = 18.0;
uniform float lane_spacing = 6.0;
uniform float dash_fraction = 0.45;
uniform vec4 base_color : source_color = vec4(0.028, 0.034, 0.075, 1.0);
uniform vec4 panel_color : source_color = vec4(0.05, 0.062, 0.12, 1.0);
uniform vec4 lane_color : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.32, 1.0, 1.0);
uniform float lane_energy = 2.4;
uniform float edge_energy = 3.2;
uniform float chevron_energy = 0.35;
uniform float seam_energy = 0.35;
// Outside the play area (along) the road is a bit darker: the horizon reads as "coming".
uniform float outside_dim = 0.7;
// Shoulders past the road edges (the mesh is wider than the road): darker, with scrolling
// marker lights so the speed also reads at the sides.
uniform vec4 shoulder_color : source_color = vec4(0.012, 0.014, 0.03, 1.0);
uniform float shoulder_light_offset = 2.2;
uniform float shoulder_energy = 2.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// 1 inside a band of half width `w` around d = 0, antialiased.
float band(float d, float w) {
	float aa = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(w - aa, w + aa, d);
}

void fragment() {
	float s = local_pos.z - road_offset;
	float c = local_pos.x;
	float t = fract(s / tile_length);
	float along = t * tile_length;
	// Transverse panel seams (one per tile).
	float seam = band(min(along, tile_length - along), 0.035);
	// Dashed lane lines between the lanes (|c| < half_width - lane_spacing / 2).
	float lane_c = round(c / lane_spacing) * lane_spacing;
	float lane = band(abs(c - lane_c), 0.07) * step(abs(lane_c), half_width - lane_spacing * 0.5)
		* step(t, dash_fraction);
	// Solid neon edges (double line).
	float edge_d = abs(abs(c) - (half_width - 0.35));
	float edge = max(band(edge_d, 0.12), 0.45 * band(abs(abs(c) - (half_width - 0.9)), 0.035));
	// Chevrons in the middle of every lane, pointing down the road (+s).
	float lane_mid = (floor(c / lane_spacing) + 0.5) * lane_spacing;
	float u = c - lane_mid;
	float q = along - tile_length * 0.5;
	float chev = band(abs(q + abs(u) * 0.65), 0.09) * step(abs(u), 1.1);
	// Static lines where the play area starts and ends along the road.
	float gate = band(abs(abs(local_pos.z) - arena_half), 0.05) * step(abs(c), half_width - 0.35);
	float inside = step(abs(local_pos.z), arena_half);
	float dim = mix(outside_dim, 1.0, inside);
	vec3 col = mix(base_color.rgb, panel_color.rgb, 0.5 + 0.5 * sin(c * 0.35) * 0.4);
	vec3 glow = lane_color.rgb * (lane * lane_energy + chev * chevron_energy + seam * seam_energy)
		+ edge_color.rgb * (edge * edge_energy + gate * 0.8);
	if (abs(c) > half_width) {
		// Shoulder: marker lights every tile, a dim seam per tile.
		vec2 light_d = vec2(abs(abs(c) - half_width - shoulder_light_offset), min(along, tile_length - along));
		float light = band(length(light_d), 0.16);
		col = shoulder_color.rgb;
		glow = edge_color.rgb * light * shoulder_energy + lane_color.rgb * seam * seam_energy * 0.4;
	}
	ALBEDO = col * dim;
	METALLIC = 0.1;
	ROUGHNESS = 0.75;
	EMISSION = glow * dim;
}
