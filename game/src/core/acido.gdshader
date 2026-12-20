// D-167: the Gosmento's acid as realistic toxic water (puddle and goo in flight), in the language of
// the D-156 water (res://src/core/agua.gdshader): the same generated noise normal maps rolling slowly
// in two directions, color by depth (deep dark green in the middle, lighter shallow rim), fresnel and
// the scene light (sun/moon of the day and night cycle) for the reflection, faint scum carried by the
// ripples. No neon and no outline: only a faint emission (emission_energy <= 0.2) so it still reads at
// night. Puddle (planar = 1): world XZ projection, COLOR.r = depth (1 middle, 0 rim). Goo (planar = 0):
// mesh UV and tangents. Numbers: res://data/acido.tres (AcidParams). Contract: tests/CONTRATO_acido_d167.md.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep_color : source_color = vec4(0.05, 0.12, 0.06, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.19, 0.29, 0.13, 1.0);
uniform vec4 scum_color : source_color = vec4(0.33, 0.37, 0.17, 1.0);
uniform float scum_amount = 0.25;
// Opacity in the middle (x) and at the rim (y).
uniform vec2 opacity = vec2(0.95, 0.6);
uniform float roughness = 0.1;
uniform float specular = 0.45;
uniform float fresnel_power = 4.0;
uniform vec2 tile_m = vec2(1.4, 0.9);
uniform float normal_strength = 0.55;
// m/s of the ripple (layer A; layer B at ripple_cross of it, another direction).
uniform float ripple_speed = 0.12;
uniform float ripple_cross = 0.7;
uniform float emission_energy = 0.12;
// How much the ripple crests and troughs lighten/darken the color (light caught by the wavelets).
uniform float ripple_shade = 0.35;
// Reflected sky film (sRGB color, amount): stronger on the ripple crests and at grazing views.
uniform vec4 sheen_color : source_color = vec4(0.45, 0.5, 0.42, 1.0);
uniform float sheen_amount = 0.25;
uniform float planar = 1.0;

varying vec3 world_pos;
varying float v_depth;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth = mix(1.0, COLOR.r, planar);
	if (planar > 0.5) {
		// Tangent frame of the planar projection (as the D-156 water).
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, -1.0);
	}
}

void fragment() {
	vec2 p = mix(UV * vec2(2.0, 1.0), world_pos.xz, planar);
	vec2 da = vec2(0.8, 0.6);
	vec2 db = vec2(-0.45, 0.89);
	vec2 ua = (p + da * ripple_speed * TIME) / tile_m.x;
	vec2 ub = (p + db * ripple_speed * ripple_cross * TIME) / tile_m.y + vec2(0.37, 0.61);
	vec2 xy = texture(normal_texture, ua).rg * 2.0 - 1.0 + texture(normal_texture_b, ub).rg * 2.0 - 1.0;
	vec2 t = xy * normal_strength;
	NORMAL_MAP = vec3(t * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float d = smoothstep(0.0, 1.0, clamp(v_depth, 0.0, 1.0));
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, d);
	// Scum: slow blotches of the second layer at a larger scale.
	float sc = smoothstep(0.56, 0.72, texture(normal_texture_b, ub * 0.37 + vec2(0.13, 0.29)).r);
	col = mix(col, scum_color.rgb, sc * scum_amount);
	float crest = t.x - t.y;
	col *= clamp(1.0 + ripple_shade * crest, 0.4, 1.6);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), fresnel_power);
	float sh = clamp(sheen_amount * (smoothstep(-0.1, 0.5, crest) + fr) * d, 0.0, 1.0);
	col = mix(col, sheen_color.rgb, sh);
	ALBEDO = col;
	ALPHA = mix(mix(opacity.y, opacity.x, d), 1.0, fr);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	EMISSION = col * emission_energy;
}
