// D-107: blended ground of the semantic map (Chao3D). One material for the whole floor:
// the terrain-type masks (weights of the TerrainField, finer than the layout cells) are
// sampled with a noise-warped position, so the type edges are soft and irregular, never the
// straight seams of tiles. Colors are the TerrainType colors (sRGB, style B palette); no
// emission (no neon on the floor, D-104). Contract: tests/CONTRATO_mapa_semantico.md.
shader_type spatial;
render_mode cull_disabled;

// Weights of the types 0..3 (RGBA) and 4..7 (RGBA) over mask_rect.
uniform sampler2D type_mask : filter_linear, repeat_disable;
uniform sampler2D type_mask_b : filter_linear, repeat_disable;
// x0, z0, width, depth (m) covered by the masks.
uniform vec4 mask_rect;
// sRGB colors of the types, in the data order.
uniform vec4 type_colors[6];
uniform int type_count = 6;
// Roughness per type (water is the only glossy one).
uniform float type_roughness[6];
// Edge noise: a tiling noise image, its scale (1/m) and how far (m) it warps the edges.
uniform sampler2D edge_noise : filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.09;
uniform float noise_warp = 1.1;
// Fine noise (1/m) that breaks each type into subtle tones, and its strength.
uniform float detail_noise_scale = 0.45;
uniform float detail_strength = 0.07;
// Larger = crisper (still soft) borders between types.
uniform float edge_sharpness = 4.0;

varying vec3 world_pos;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 warp = vec2(texture(edge_noise, p * noise_scale).r, texture(edge_noise, p * noise_scale + vec2(0.37, 0.71)).r) - 0.5;
	vec2 uv = (p + warp * 2.0 * noise_warp - mask_rect.xy) / mask_rect.zw;
	vec4 a = texture(type_mask, uv);
	vec4 b = texture(type_mask_b, uv);
	float w[8] = float[8](a.r, a.g, a.b, a.a, b.r, b.g, b.b, b.a);
	vec3 col = vec3(0.0);
	float rough = 0.0;
	float sum = 0.0;
	for (int i = 0; i < 6; i++) {
		if (i >= type_count) {
			break;
		}
		float k = pow(max(w[i], 0.0), edge_sharpness);
		col += to_linear(type_colors[i].rgb) * k;
		rough += type_roughness[i] * k;
		sum += k;
	}
	col /= max(sum, 0.0001);
	rough /= max(sum, 0.0001);
	float d = texture(edge_noise, p * detail_noise_scale + vec2(0.13, 0.29)).r - 0.5;
	ALBEDO = col * (1.0 + d * 2.0 * detail_strength);
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
