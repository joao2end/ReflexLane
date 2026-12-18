// D-151: stone surfaces of the open world rocks, cliffs and ruins (D-119 models): Poly Haven photos
// in triplanar world projection (no stretching on the models without photo UVs), layer weights by
// group (natural rock, cliff edge, ruin) with a large scale world noise, normal and roughness from
// the photos, matte, no emission (style A). The ruin mask (one texel per ruin blocker origin) read
// at the instance origin turns the natural stone models of the ruins into dressed stone, so one
// MultiMesh per model and chunk (D-129) serves both. CPU mirror: RockTexture. Data:
// res://data/rochas_textura.tres. Contract: tests/CONTRATO_terrenos_d151.md.
shader_type spatial;

uniform sampler2D edge_noise : filter_linear, repeat_enable;
uniform sampler2D ruin_mask : filter_nearest, repeat_disable;
// x0, z0, width, depth (m) covered by the ruin mask; ruin_force 1 = always dressed stone.
uniform vec4 ruin_rect;
uniform float ruin_force = 0.0;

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
	ALBEDO = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	METALLIC = 0.0;
}
