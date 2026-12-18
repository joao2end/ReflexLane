// D-151: rock textures (Rock Wall 17, Marble Rock 02, Aerial Rocks 01/02, Defense Wall 02, Poly
// Haven, CC0) in Texture2DArrays, triplanar in world space. Shared by the rock shader
// (rocha_textura.gdshader) and the cliffs of the ground shader (chao_misturado.gdshader). Same
// formula as RockTexture (CPU mirror); numbers in res://data/rochas_textura.tres. The including
// shader declares `uniform sampler2D edge_noise` (the BlendedGround noise) before this file.

uniform sampler2DArray rk_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rk_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rk_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rk_mean[5];
uniform vec3 rk_color[5];
uniform float rk_tile[5];
uniform float rk_contrast[5];
uniform float rk_side[5];
uniform float rk_top[5];
uniform float rk_ruin_side[5];
uniform float rk_ruin_top[5];
uniform vec3 rk_tint = vec3(1.0);
uniform vec3 rk_ruin_tint = vec3(1.0);
uniform float rk_detail = 1.0;
uniform float rk_ruin_detail = 1.0;
uniform float rk_saturation = 0.7;
uniform vec2 rk_top_range = vec2(0.55, 0.85);
uniform float rk_sharpness = 4.0;
uniform vec2 rk_variation = vec2(0.4, 0.6);
uniform float rk_noise_scale = 0.0125;
uniform vec2 rk_top_noise_offset = vec2(0.5, 0.5);
uniform vec2 rk_layer_offset = vec2(0.37, 0.61);
uniform float rk_normal_strength = 0.8;
uniform float rk_roughness_floor = 0.75;

float rk_luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// Layer weights (sum 1) at p with normal n; ruin in [0, 1] blends the ruin weights in.
void rk_weights(vec3 p, vec3 n, float ruin, out float w[5]) {
	float t = smoothstep(rk_top_range.x, rk_top_range.y, n.y);
	float m1 = smoothstep(rk_variation.x, rk_variation.y, textureLod(edge_noise, p.xz * rk_noise_scale, 0.0).r);
	float m2 = smoothstep(rk_variation.x, rk_variation.y, textureLod(edge_noise, p.xz * rk_noise_scale + rk_top_noise_offset, 0.0).r);
	float f[5] = float[5](2.0 * (1.0 - m1), 2.0 * m1, 2.0 * (1.0 - m2), 2.0 * m2, 1.0);
	float sum = 0.0;
	for (int i = 0; i < 5; i++) {
		float a = mix(rk_side[i], rk_ruin_side[i], ruin);
		float b = mix(rk_top[i], rk_ruin_top[i], ruin);
		w[i] = max(mix(a, b, t) * f[i], 0.0);
		sum += w[i];
	}
	for (int i = 0; i < 5; i++) {
		w[i] = sum > 1e-6 ? w[i] / sum : (i == 0 ? 1.0 : 0.0);
	}
}

vec3 rk_axes(vec3 n) {
	vec3 a = pow(abs(n), vec3(rk_sharpness));
	return a / max(a.x + a.y + a.z, 1e-6);
}

// Albedo (sRGB) of the rock at p, normal n, with the world normal perturbation (nrm_out) and the
// roughness (rough_out) of the photos.
vec3 rk_rock(vec3 p, vec3 n, float ruin, out vec3 nrm_out, out float rough_out) {
	float w[5];
	rk_weights(p, n, ruin, w);
	vec3 a = rk_axes(n);
	float a_norm = inversesqrt(max(dot(a, a), 1e-6));
	vec3 base = vec3(0.0);
	vec3 dev = vec3(0.0);
	vec3 bump = vec3(0.0);
	float rough = 0.0;
	float w2 = 0.0;
	for (int i = 0; i < 5; i++) {
		if (w[i] <= 0.0) {
			continue;
		}
		base += rk_color[i] * w[i];
		w2 += w[i] * w[i];
		float inv = 1.0 / rk_tile[i];
		vec2 off = rk_layer_offset * float(i);
		vec3 d = vec3(0.0);
		float li = float(i);
		if (a.x > 0.001) {
			vec3 uv = vec3(vec2(p.z, -p.y) * inv + off, li);
			d += (texture(rk_albedo, uv).rgb - rk_mean[i]) * a.x;
			vec2 tn = texture(rk_normal, uv).rg * 2.0 - 1.0;
			bump += (vec3(0.0, tn.y, tn.x)) * (a.x * w[i]);
			rough += texture(rk_roughness, uv).r * a.x * w[i];
		}
		if (a.y > 0.001) {
			vec3 uv = vec3(p.xz * inv + off, li);
			d += (texture(rk_albedo, uv).rgb - rk_mean[i]) * a.y;
			vec2 tn = texture(rk_normal, uv).rg * 2.0 - 1.0;
			bump += vec3(tn.x, 0.0, -tn.y) * (a.y * w[i]);
			rough += texture(rk_roughness, uv).r * a.y * w[i];
		}
		if (a.z > 0.001) {
			vec3 uv = vec3(vec2(p.x, -p.y) * inv + off, li);
			d += (texture(rk_albedo, uv).rgb - rk_mean[i]) * a.z;
			vec2 tn = texture(rk_normal, uv).rg * 2.0 - 1.0;
			bump += vec3(tn.x, tn.y, 0.0) * (a.z * w[i]);
			rough += texture(rk_roughness, uv).r * a.z * w[i];
		}
		dev += d * (a_norm * rk_contrast[i] * w[i]);
	}
	vec3 c = (base + dev * (mix(rk_detail, rk_ruin_detail, ruin) * inversesqrt(max(w2, 1e-6)))) * mix(rk_tint, rk_ruin_tint, ruin);
	c = mix(vec3(rk_luma(c)), c, rk_saturation);
	nrm_out = normalize(n + bump * rk_normal_strength);
	rough_out = max(rough, rk_roughness_floor);
	return max(c, vec3(0.0));
}
