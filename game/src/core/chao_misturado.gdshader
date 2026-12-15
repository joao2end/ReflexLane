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
uniform vec4 type_colors[8];
uniform int type_count = 8;
// Roughness per type (water is the only glossy one).
uniform float type_roughness[8];
// Edge noise: a tiling noise image, its scale (1/m) and how far (m) it warps the edges.
uniform sampler2D edge_noise : filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.09;
uniform float noise_warp = 1.1;
// Fine noise (1/m) that breaks each type into subtle tones, and its strength.
uniform float detail_noise_scale = 0.45;
uniform float detail_strength = 0.07;
// Larger = crisper (still soft) borders between types.
uniform float edge_sharpness = 4.0;
// D-117 relief masks per vertex (COLOR): R = height (0 lowest, 1 highest), G = slope / 45 deg,
// B = wetness. Slope pulls toward the exposed rock (sRGB rock_color) between rock_slope.x and .y
// degrees; height tones (lows cool and dark, highs warm and light); wetness darkens and greens;
// two scales of noise break the flat areas. Same formula as BlendedGround.ground_color (CPU).
uniform bool relief_masks = false;
uniform vec4 rock_color = vec4(0.2118, 0.2588, 0.3216, 1.0);
uniform vec2 rock_slope = vec2(14.0, 34.0);
uniform float rock_calm = 0.7;
uniform float height_tone = 0.36;
uniform float height_pivot = 0.65;
uniform vec3 height_tint = vec3(0.05, 0.04, -0.03);
uniform vec3 wet_tint = vec3(0.62, 0.8, 0.7);
uniform vec2 relief_noise_scale = vec2(0.035, 0.31);
uniform float relief_noise = 0.1;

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
	if (relief_masks) {
		vec3 base = vec3(0.0);
		float rsum = 0.0;
		float rr = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i >= type_count) {
				break;
			}
			float k = pow(max(w[i], 0.0), edge_sharpness);
			base += type_colors[i].rgb * k;
			rr += type_roughness[i] * k;
			rsum += k;
		}
		base /= max(rsum, 0.0001);
		float rk = smoothstep(rock_slope.x, rock_slope.y, COLOR.g * 45.0);
		vec3 c = mix(base, rock_color.rgb, rk);
		float calm = 1.0 - rock_calm * rk;
		float hn = COLOR.r - height_pivot;
		c *= 1.0 + calm * hn * height_tone;
		c += calm * hn * height_tint;
		c = mix(c, c * wet_tint, COLOR.b);
		float n = (texture(edge_noise, p * relief_noise_scale.x).r - 0.5) * 1.2
			+ (texture(edge_noise, p * relief_noise_scale.y).r - 0.5) * 0.8;
		c *= 1.0 + calm * relief_noise * n;
		ALBEDO = to_linear(max(c, vec3(0.0)));
		ROUGHNESS = rr / max(rsum, 0.0001);
		METALLIC = 0.0;
	} else {
		vec3 col = vec3(0.0);
		float rough = 0.0;
		float sum = 0.0;
		for (int i = 0; i < 8; i++) {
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
}
