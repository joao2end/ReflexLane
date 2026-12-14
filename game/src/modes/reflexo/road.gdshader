shader_type spatial;
// D-085/D-088/D-090: the moving road of the Reflexo mode. The pattern
// rides the road through road_offset (m, already mod tile_length, set every physics frame by
// ReflexoTerrain; D-091: on drawn frames the mesh is moved back by the interpolation lag of
// the elements). Local +Z of the mesh = the road direction; local X = across.
// D-104 (estilo B, ruinas bioluminescentes): an ancient stone causeway. Dark blue-gray paving
// stones (base_color ~ pedra_chao) laid in courses along the road, each stone a hair lighter
// or darker than its neighbours, with darker joints between them. Readability first: calm,
// low contrast, so the road elements (holes, wet, sticky, barriers, ramps) and the hazard
// warnings are what stands out. The lane_count lanes of lane_width (D-090) are marked by
// thin, faint pale dashes (they carry the sense of motion), each road edge by a thin cyan
// rune line (the guard rails stand just outside); plain darker shoulders past the edges.
// The emission stays under the glow threshold so nothing on the floor blooms.
// Every pattern repeats with period tile_length along the road, so the wrap is seamless.
render_mode cull_back;

uniform float road_offset = 0.0;
uniform float tile_length = 4.0;
// D-088 lanes: count and width (m); the road is lane_count x lane_width wide.
uniform int lane_count = 3;
uniform float lane_width = 4.0;
// Half length of the play area (along): past it the road is a bit darker (the horizon).
uniform float arena_half = 18.0;
uniform float dash_fraction = 0.45;
// pedra_chao #1d2a33 (art/palette.json).
uniform vec4 base_color : source_color = vec4(0.1137, 0.1647, 0.2, 1.0);
// Joints between the paving stones (darker stone).
uniform vec4 joint_color : source_color = vec4(0.07, 0.1, 0.125, 1.0);
// Stones per lane across, stone courses per tile along.
uniform float stones_across = 2.0;
uniform float courses_per_tile = 2.0;
uniform float joint_width = 0.05;
// Tone variation between stones (+-, fraction of the base color).
uniform float stone_variation = 0.1;
uniform vec4 lane_color : source_color = vec4(0.5, 0.56, 0.62, 1.0);
// agua_base #2fd6c8: the rune line along each road edge.
uniform vec4 edge_color : source_color = vec4(0.1843, 0.8392, 0.7843, 1.0);
// How much of the line color shows over the base (0..1): low = subtle.
uniform float lane_alpha = 0.22;
uniform float edge_alpha = 0.5;
uniform float lane_half_width = 0.045;
uniform float edge_half_width = 0.06;
// Small emission (well under 1) so the lines read in the dark without blooming.
uniform float line_emission = 0.35;
uniform float outside_dim = 0.8;
// Shoulders past the road edges (the mesh is wider than the road): plain and darker.
uniform vec4 shoulder_color : source_color = vec4(0.045, 0.062, 0.078, 1.0);

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// 1 inside a band of half width `w` around d = 0, antialiased.
float band(float d, float w) {
	float aa = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(w - aa, w + aa, d);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float s = local_pos.z - road_offset;
	float c = local_pos.x;
	float t = fract(s / tile_length);
	float half_road = float(lane_count) * lane_width * 0.5;
	// Position across from the road edge, in lanes (0 .. lane_count).
	float u = (c + half_road) / lane_width;
	// Paving stones: courses along the road (period tile_length), every other course offset
	// by half a stone (running bond).
	float course_len = tile_length / courses_per_tile;
	float along = s / course_len;
	float course = floor(along);
	float course_i = mod(course, courses_per_tile);
	float stone_w = lane_width / stones_across;
	float across = (c + half_road) / stone_w + 0.5 * mod(course_i, 2.0);
	vec2 cell = vec2(floor(across), course_i);
	float jx = abs(fract(across) - 0.5) * stone_w;
	float jz = abs(fract(along) - 0.5) * course_len;
	float joint = max(band(stone_w * 0.5 - jx, joint_width), band(course_len * 0.5 - jz, joint_width));
	float tone = 1.0 + (hash(cell) - 0.5) * 2.0 * stone_variation;
	vec3 col = mix(base_color.rgb * tone, joint_color.rgb, joint);
	// Dashed lines on the inner lane borders (1 .. lane_count - 1).
	float border = round(u);
	float inner = step(0.5, border) * step(border, float(lane_count) - 0.5);
	float lane = band(abs(u - border) * lane_width, lane_half_width) * inner * step(t, dash_fraction);
	float edge = band(abs(abs(c) - half_road), edge_half_width);
	float inside = step(abs(local_pos.z), arena_half);
	float dim = mix(outside_dim, 1.0, inside);
	float lane_k = lane * lane_alpha;
	float edge_k = edge * edge_alpha;
	col = mix(col, lane_color.rgb, lane_k);
	col = mix(col, edge_color.rgb, edge_k);
	vec3 glow = (lane_color.rgb * lane_k * 0.3 + edge_color.rgb * edge_k) * line_emission;
	if (abs(c) > half_road + edge_half_width) {
		col = shoulder_color.rgb;
		glow = vec3(0.0);
	}
	ALBEDO = col * dim;
	METALLIC = 0.0;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
	EMISSION = glow * dim;
}
