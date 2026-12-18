// D-151: stone surfaces of the open world rocks, cliffs and ruins (D-119 models): Poly Haven photos
// in triplanar world projection (no stretching on the models without photo UVs), layer weights by
// group (natural rock, cliff edge, ruin) with a large scale world noise, normal and roughness from
// the photos, matte, no emission (style A). The ruin mask (one texel per ruin blocker origin) read
// at the instance origin turns the natural stone models of the ruins into dressed stone, so one
// MultiMesh per model and chunk (D-129) serves both. CPU mirror: RockTexture. Data:
// res://data/rochas_textura.tres. Contract: tests/CONTRATO_terrenos_d151.md.
// D-154: the scanned Poly Haven rocks (scan_on = 1, one material per model) mix their own maps on
// top: color = mix(D-151 color, graded scan albedo, scan_mix) x occlusion, the baked normal map of
// the model (UV) over the triplanar detail, roughness from both. CPU mirror:
// RockTexture.scanned_albedo; data: res://data/rochas_realistas.tres (tests/CONTRATO_rochas_d154.md).
shader_type spatial;

uniform sampler2D edge_noise : filter_linear, repeat_enable;
uniform sampler2D ruin_mask : filter_nearest, repeat_disable;
// x0, z0, width, depth (m) covered by the ruin mask; ruin_force 1 = always dressed stone.
uniform vec4 ruin_rect;
uniform float ruin_force = 0.0;

// D-154 scanned maps (raw sRGB albedo, baked tangent normal, ARM or roughness) and their numbers.
uniform sampler2D scan_albedo : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scan_on = 0.0;
uniform float scan_mix = 0.0;
uniform float scan_gain = 1.0;
uniform float scan_saturation = 1.0;
// sRGB multiplier of the graded scan (the moss keeps its green).
uniform vec3 scan_tint = vec3(1.0);
uniform float scan_ao = 0.0;
uniform float scan_normal_depth = 1.0;
// 1 = ARM map (occlusion R, roughness G), 0 = roughness map (R).
uniform float scan_is_arm = 1.0;

#include "res://src/core/rocha_textura.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_nrm;
varying flat float ruin;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 o = (MODEL_MATRIX[3].xz - ruin_rect.xy) / ruin_rect.zw;
	ruin = max(ruin_force, textureLod(ruin_mask, o, 0.0).r);
}

void fragment() {
	vec3 nw;
	float rough;
	vec3 c = rk_rock(world_pos, normalize(world_nrm), ruin, nw, rough);
	if (scan_on > 0.5) {
		vec3 sa = texture(scan_albedo, UV).rgb;
		vec4 arm = texture(scan_arm, UV);
		vec3 g = mix(vec3(rk_luma(sa)), sa, scan_saturation) * scan_gain * scan_tint;
		float ao = mix(1.0, arm.r, scan_ao * scan_is_arm);
		c = mix(c, g, scan_mix) * ao;
		rough = max(0.5 * (rough + mix(arm.r, arm.g, scan_is_arm)), rk_roughness_floor);
		NORMAL_MAP = texture(scan_normal, UV).rgb;
		NORMAL_MAP_DEPTH = scan_normal_depth;
	}
	ALBEDO = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	METALLIC = 0.0;
}
