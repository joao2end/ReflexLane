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
uniform float noise_scale = 0.03;
uniform float noise_warp = 0.6;
// Fine noise (1/m) that breaks each type into subtle tones, and its strength.
uniform float detail_noise_scale = 0.45;
uniform float detail_strength = 0.07;
// D-123: sharpening of the type weights (data, SemanticMapRules.edge_sharpness): larger = crisper
// (still soft) borders. The masks are already low-pass filtered (no 1 m stairs).
uniform float edge_sharpness = 1.5;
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
// D-117 baked relief shading (direction toward its light, strength, range) and the walkable
// luma kept in [luma_floor, luma_cap], readable at any hour of the day/night cycle.
uniform vec3 shade_dir = vec3(-0.45, 0.6, -0.66);
uniform float shade_strength = 0.85;
uniform vec2 shade_range = vec2(0.7, 1.2);
uniform vec2 cliff_calm = vec2(30.0, 40.0);
uniform float relief_min_roughness = 0.85;
uniform float relief_specular = 0.2;
uniform float luma_floor = 0.05;
uniform float luma_cap = 1.0;
// D-149: photographic texture of the walkable ground (Coast Sand Rocks 02), planar in the world,
// layer_tile[0] m per repetition, broken by "texture bombing" (cells of tex_cell_m m, each with its own
// rotation and offset from an integer hash; the 4 cells around a point blend with sharpened
// bilinear weights and a variance-preserving sum). Numbers: res://data/chao_textura.tres
// (GroundTextureParams); the CPU mirror is BlendedGround.ground_color.
uniform bool ground_texture = false;
// D-151: the terrain types of the walkable ground. Layer 0 is the base above (Coast Sand Rocks 02);
// layers 1..5 (Brown Mud 03, Forest Leaves 02, Rocky Terrain 02 and 03, Burned Ground 01) blend by
// their scores: gain x zone x (noise_floor + noise), zone from the biome mask (R near water or low,
// G near groves, B near rocks, A near ruins) or biome_mask_b (near trilha / laje cells). Every layer is bombed
// like the base (same cells, own tile) and graded (layer color + photo detail x contrast); the
// layers blend with a variance-preserving sum. Data: res://data/terrenos_chao.tres
// (GroundLayersParams); CPU mirror: BlendedGround.ground_layer_weights / ground_color.
uniform sampler2DArray tex_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_mask : filter_linear, repeat_disable;
// R near the trail cells, G near the paving cells.
uniform sampler2D biome_mask_b : filter_linear, repeat_disable;
uniform vec4 biome_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float layer_tile[6];
uniform vec3 layer_mean[6];
uniform vec3 layer_color[6];
uniform float layer_contrast[6];
uniform float layer_gain[6];
uniform vec2 layer_noise_offset[6];
uniform float layer_noise_scale = 0.0125;
uniform float layer_base_score = 1.0;
uniform float layer_noise_floor = 0.5;
uniform float layer_trail_rock = 0.3;
uniform vec2 layer_burned_noise = vec2(0.42, 0.62);
// D-156: the river/pool bed (biome_mask_b B): the type color gives way to bed_color (sRGB) and the
// layer scores change by bed_gains (x: base cut, y: Brown Mud 03, z: Rocky Terrain 02 and 03).
// Data: res://data/agua.tres (WaterParams).
uniform vec3 bed_color = vec3(0.28, 0.25, 0.19);
uniform vec3 bed_gains = vec3(0.0);
// D-156 waterline (biome_mask_b A: the water cells whose bank stands above the water, where the
// surface meets it): a soft light line of foam and wet sand, shore_color (sRGB) by shore_strength
// over the shore_ramp of the mask.
uniform vec3 shore_color = vec3(0.8, 0.8, 0.76);
uniform float shore_strength = 0.0;
uniform vec2 shore_ramp = vec2(0.4, 1.0);
// Below this weight a layer is not sampled (the CPU mirror skips it too).
uniform float layer_min_weight = 0.002;
// D-151: rock faces of the relief (cliffs) with the rock textures, group "relevo".
uniform bool rock_texture = false;
uniform float tex_cell_m = 9.0;
uniform float tex_blend_sharpness = 4.0;
uniform uint tex_hash_seed = 149u;
uniform float tex_detail_contrast = 1.0;
uniform float tex_photo_gain = 1.0;
uniform float tex_type_gain = 0.5;
uniform float tex_type_tint = 0.5;
uniform float tex_saturation = 0.75;
uniform float tex_rock_gain = 0.6;
uniform float tex_normal_strength = 1.0;
uniform float tex_roughness_mix = 0.8;
uniform float tex_roughness_floor = 0.7;

varying vec3 world_pos;
varying vec3 world_nrm;

#include "res://src/core/rocha_textura.gdshaderinc"

// D-123: cubic B-spline sample on a grid of mask_block x mask_block texel blocks (each block one
// value): 16 taps at the block centers, the same weights as BlendedGround.blend_weights.
uniform float mask_block = 1.0;

vec4 bspline(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0)) / mask_block;
	vec2 st = uv * size - 0.5;
	vec2 i = floor(st);
	vec2 f = st - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w[4] = vec2[4]((1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0,
		(1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0, f3 / 6.0);
	vec4 sum = vec4(0.0);
	for (int b = 0; b < 4; b++) {
		for (int a = 0; a < 4; a++) {
			vec2 c = clamp(i + vec2(float(a - 1), float(b - 1)), vec2(0.0), size - 1.0);
			sum += textureLod(tex, (c + 0.5) / size, 0.0) * (w[a].x * w[b].y);
		}
	}
	return sum;
}

// D-149: integer hash of a bombing cell (same bits as BlendedGround._cell_hash).
uint cell_hash(ivec2 c) {
	uint h = (uint(c.x) * 2376512323u) ^ (uint(c.y) * 3625334849u) ^ tex_hash_seed;
	h ^= h >> 16u;
	h *= 2146121005u;
	h ^= h >> 15u;
	h *= 2221713035u;
	h ^= h >> 16u;
	return h;
}

float luma709(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// D-149: tangent frame of the planar projection: tangent +X, binormal -Z (OpenGL green up =
	// image top = -Z), both on the surface.
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(vec3(0.0, 0.0, -1.0) + NORMAL * NORMAL.z);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 warp = vec2(textureLod(edge_noise, p * noise_scale, 0.0).r, textureLod(edge_noise, p * noise_scale + vec2(0.37, 0.71), 0.0).r) - 0.5;
	vec2 uv = (p + warp * 2.0 * noise_warp - mask_rect.xy) / mask_rect.zw;
	vec4 a = bspline(type_mask, uv);
	vec4 b = bspline(type_mask_b, uv);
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
		rr /= max(rsum, 0.0001);
		vec3 rock = rock_color.rgb;
		float shore = 0.0;
		if (ground_texture) {
			vec2 buv = (p - biome_rect.xy) / biome_rect.zw;
			vec4 bm = texture(biome_mask, buv);
			vec4 bb = texture(biome_mask_b, buv);
			shore = smoothstep(shore_ramp.x, shore_ramp.y, bb.a) * shore_strength;
			float nz[6];
			for (int j = 0; j < 6; j++) {
				nz[j] = textureLod(edge_noise, p * layer_noise_scale + layer_noise_offset[j], 0.0).r;
			}
			vec3 bed = bed_gains * bb.b;
			base = mix(base, bed_color, bb.b * step(0.0001, bed_gains.x + bed_gains.y + bed_gains.z));
			float lw[6];
			lw[0] = layer_base_score * (1.0 - bed.x);
			lw[1] = (layer_gain[1] * bm.r + bed.y) * (layer_noise_floor + nz[1]);
			lw[2] = layer_gain[2] * bm.g * (layer_noise_floor + nz[2]);
			lw[3] = (layer_gain[3] * clamp(bb.r + layer_trail_rock * bm.b, 0.0, 1.0) + bed.z) * (layer_noise_floor + nz[3]);
			lw[4] = (layer_gain[4] * bm.b + bed.z) * (layer_noise_floor + nz[4]);
			lw[5] = layer_gain[5] * max(bm.a, bb.g) * smoothstep(layer_burned_noise.x, layer_burned_noise.y, nz[5]);
			float lsum = 0.0;
			for (int j = 0; j < 6; j++) {
				lsum += lw[j];
			}
			for (int j = 0; j < 6; j++) {
				lw[j] /= max(lsum, 1e-6);
			}
			// Bombing: the 4 cells around p, each with its rotation and offset (shared by the layers).
			vec2 g = p / tex_cell_m - 0.5;
			vec2 i0 = floor(g);
			vec2 f = g - i0;
			float ws[4];
			float wsum = 0.0;
			for (int k = 0; k < 4; k++) {
				float fx = (k % 2 == 1) ? f.x : 1.0 - f.x;
				float fy = (k / 2 == 1) ? f.y : 1.0 - f.y;
				ws[k] = pow(fx * fy, tex_blend_sharpness);
				wsum += ws[k];
			}
			vec2 cs_sn[4];
			vec2 offs[4];
			float w2 = 0.0;
			for (int k = 0; k < 4; k++) {
				ws[k] /= max(wsum, 1e-6);
				uint h = cell_hash(ivec2(i0) + ivec2(k % 2, k / 2));
				float ang = float(h & 65535u) / 65536.0 * 6.28318530718;
				offs[k] = vec2(float((h >> 16u) & 255u), float(h >> 24u)) / 256.0;
				cs_sn[k] = vec2(cos(ang), sin(ang));
				w2 += ws[k] * ws[k];
			}
			float inv_w2 = inversesqrt(max(w2, 1e-6));
			vec3 smooth_c = vec3(0.0);
			vec3 dev = vec3(0.0);
			vec2 nacc = vec2(0.0);
			float racc = 0.0;
			float lw2 = 0.0;
			float lr = 1.0;
			float fade = 1.0 - smoothstep(cliff_calm.x, cliff_calm.y, COLOR.g * 45.0);
			for (int j = 0; j < 6; j++) {
				if (j > 0 && lw[j] < layer_min_weight) {
					continue;
				}
				vec2 q = p / layer_tile[j];
				vec3 acc = vec3(0.0);
				vec2 nj = vec2(0.0);
				float rj = 0.0;
				for (int k = 0; k < 4; k++) {
					float cs = cs_sn[k].x;
					float sn = cs_sn[k].y;
					vec3 uv = vec3(vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y) + offs[k], float(j));
					acc += ws[k] * (texture(tex_albedo, uv).rgb - layer_mean[j]);
					vec2 nt = texture(tex_normal, uv).rg * 2.0 - 1.0;
					// Back to the fixed frame (tangent +X, binormal -Z): R^T (x, -y), then (d.x, -d.y).
					vec2 d = vec2(cs * nt.x - sn * nt.y, -sn * nt.x - cs * nt.y);
					nj += ws[k] * vec2(d.x, -d.y);
					rj += ws[k] * texture(tex_roughness, uv).r;
				}
				vec3 lc;
				vec3 lm;
				if (j == 0) {
					// D-149 grading of the base (photo and type tint).
					vec3 tx = max(layer_mean[0] + acc * (tex_detail_contrast * inv_w2), vec3(0.0));
					vec3 gc = mix(tx * tex_photo_gain, base * tex_type_gain * tx / max(layer_mean[0], vec3(0.001)), tex_type_tint);
					lc = mix(vec3(luma709(gc)), gc, tex_saturation);
					vec3 gm = mix(layer_mean[0] * tex_photo_gain, base * tex_type_gain, tex_type_tint);
					lm = mix(vec3(luma709(gm)), gm, tex_saturation);
					lr = luma709(tx) / max(luma709(layer_mean[0]), 0.001);
				} else {
					lm = layer_color[j];
					lc = lm + acc * (layer_contrast[j] * inv_w2);
				}
				smooth_c += lw[j] * lm;
				dev += lw[j] * (lc - lm);
				lw2 += lw[j] * lw[j];
				nacc += lw[j] * nj;
				racc += lw[j] * rj;
			}
			vec3 gcol = smooth_c + dev * inversesqrt(max(lw2, 1e-6));
			base = mix(base, gcol, fade);
			rock = mix(rock, rock * tex_rock_gain * lr, fade);
			NORMAL_MAP = vec3(nacc * 0.5 + 0.5, 1.0);
			NORMAL_MAP_DEPTH = tex_normal_strength * fade;
			rr = mix(rr, racc, tex_roughness_mix * fade);
		}
		if (rock_texture) {
			float cliff = smoothstep(cliff_calm.x, cliff_calm.y, COLOR.g * 45.0);
			if (cliff > 0.001) {
				vec3 rn;
				float rrough;
				vec3 rc = rk_rock(world_pos, normalize(world_nrm), 0.0, rn, rrough);
				rock = mix(rock, rc, cliff);
				rr = mix(rr, rrough, cliff);
			}
		}
		float rk = smoothstep(rock_slope.x, rock_slope.y, COLOR.g * 45.0);
		vec3 c = mix(base, rock, rk);
		// D-151: the textured cliffs keep the rock photo (no height tone, wetness or noise on them).
		float cliff_rt = rock_texture ? smoothstep(cliff_calm.x, cliff_calm.y, COLOR.g * 45.0) : 0.0;
		float calm = (1.0 - rock_calm * rk) * (1.0 - cliff_rt);
		float hn = COLOR.r - height_pivot;
		c *= 1.0 + calm * hn * height_tone;
		c += calm * hn * height_tint;
		c = mix(c, c * wet_tint, COLOR.b * (1.0 - cliff_rt));
		float n = (texture(edge_noise, p * relief_noise_scale.x).r - 0.5) * 1.2
			+ (texture(edge_noise, p * relief_noise_scale.y).r - 0.5) * 0.8;
		c *= 1.0 + calm * relief_noise * n;
		c = mix(c, shore_color, shore);
		float shade = clamp(1.0 + shade_strength * (dot(normalize(world_nrm), shade_dir) - shade_dir.y), shade_range.x, shade_range.y);
		c *= mix(shade, 1.0, smoothstep(cliff_calm.x, cliff_calm.y, COLOR.g * 45.0));
		c = max(c, vec3(0.0));
		float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
		if (l > 0.0001) {
			c *= clamp(l, luma_floor, luma_cap) / l;
		}
		ALBEDO = to_linear(c);
		// The relief ground is matte (the river bed under the banks must not flash the sun).
		ROUGHNESS = max(rr, ground_texture ? tex_roughness_floor : relief_min_roughness);
		SPECULAR = relief_specular;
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
