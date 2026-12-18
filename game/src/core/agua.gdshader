// D-156: water surface of the rivers, fords and still water (Agua3D). Two seamless noise normal
// maps roll in two directions (in a river A follows the flow of the vertex, B runs cross_angle off
// it; in still water both barely move); the offsets wrap every flow_period seconds and two phases
// half a period apart cross-fade, so the pattern never stretches. Color by depth (shallow
// translucent: the bed shows; deep dark), fresnel raising the opacity at grazing angles, the sky
// and the sun/moon of the day and night cycle through the scene light (specular, radiance), soft
// foam on the banks and around the ford stones. Per vertex: UV = flow, UV2 = (still, depth m),
// COLOR.r = foam, COLOR.g = edge fade; the depth goes negative where the bank is above the water.
// Numbers: res://data/agua.tres (WaterParams); CPU mirror: WaterSurface.
// Contract: tests/CONTRATO_agua_d156.md.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// m per repetition of the layers A (x) and B (y).
uniform vec2 tile_m = vec2(4.0, 2.6);
uniform float normal_strength = 0.6;
uniform float normal_max_tilt = 0.75;
// m/s of A (x) and B (y) in rivers and in still water; angles in radians.
uniform vec2 river_speed = vec2(0.45, 0.22);
uniform float cross_angle = 0.7;
uniform vec2 still_speed = vec2(0.025, 0.018);
uniform float still_dir = 0.44;
uniform float still_angle = 1.92;
uniform float flow_period = 6.0;
uniform vec2 phase_shift = vec2(0.37, 0.61);
// sRGB colors, opacity (shallow, deep) and the depth of the full deep color (m).
uniform vec3 shallow_color = vec3(0.2, 0.3, 0.26);
uniform vec3 deep_color = vec3(0.04, 0.1, 0.12);
uniform vec2 opacity = vec2(0.3, 0.92);
uniform float depth_full = 0.7;
uniform float water_roughness = 0.08;
uniform float water_specular = 0.3;
uniform float fresnel_power = 5.0;
uniform float fresnel_alpha = 0.5;
uniform float foam_strength = 0.35;
uniform vec3 foam_color = vec3(0.62, 0.66, 0.64);
uniform float foam_alpha = 0.5;
uniform float foam_breakup = 0.6;
uniform float foam_roughness = 0.7;
// Depth (m) over which the surface fades in from the shoreline.
uniform float shore_fade = 0.06;

varying vec3 world_pos;
varying vec2 v_flow;
varying float v_still;
varying float v_depth;
varying float v_foam;
varying float v_edge;

vec2 rot(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_flow = UV;
	v_still = UV2.x;
	v_depth = UV2.y;
	v_foam = COLOR.r;
	v_edge = COLOR.g;
	// Tangent frame of the planar projection: tangent +X, binormal -Z (the CPU mirror's frame).
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 f = length(v_flow) > 0.0001 ? normalize(v_flow) : vec2(1.0, 0.0);
	vec2 sd = vec2(cos(still_dir), sin(still_dir));
	float s = clamp(v_still, 0.0, 1.0);
	vec2 va = mix(f * river_speed.x, sd * still_speed.x, s);
	vec2 vb = mix(rot(f, cross_angle) * river_speed.y, rot(sd, still_angle) * still_speed.y, s);
	vec2 p = world_pos.xz;
	vec2 xy = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		float ph = fract(TIME / flow_period + 0.5 * float(k));
		float w = 1.0 - abs(2.0 * ph - 1.0);
		vec2 sh = phase_shift * float(k);
		vec2 ua = (p - va * ph * flow_period) / tile_m.x + sh;
		vec2 ub = (p - vb * ph * flow_period) / tile_m.y + sh;
		xy += (texture(normal_a, ua).rg * 2.0 - 1.0 + texture(normal_b, ub).rg * 2.0 - 1.0) * w;
	}
	vec2 t = xy * normal_strength;
	float tl = length(t);
	if (tl > normal_max_tilt) {
		t *= normal_max_tilt / tl;
	}
	NORMAL_MAP = vec3(t * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	// Color and opacity by depth (WaterSurface.depth_color).
	float td = smoothstep(0.0, 1.0, clamp(v_depth / max(depth_full, 0.001), 0.0, 1.0));
	vec3 col = mix(shallow_color, deep_color, td);
	float a = mix(opacity.x, opacity.y, td);
	// Fresnel: grazing views see more surface (and the sky radiance through the specular).
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), fresnel_power);
	a = mix(a, 1.0, fr * fresnel_alpha);
	// Soft foam, broken by the ripples.
	float fm = clamp(v_foam, 0.0, 1.0) * foam_strength * mix(1.0, clamp(tl / max(normal_max_tilt, 0.001), 0.0, 1.0) * 2.0, foam_breakup);
	fm = clamp(fm, 0.0, 1.0);
	col = mix(col, foam_color, fm);
	// Soft shoreline: the surface fades out where it reaches the bank (depth to 0); the foam stays.
	a = max(a * min(smoothstep(0.0, shore_fade, v_depth), smoothstep(0.0, 1.0, v_edge)), fm * foam_alpha);
	ALBEDO = to_linear(col);
	ALPHA = a;
	ROUGHNESS = mix(water_roughness, foam_roughness, fm);
	SPECULAR = water_specular;
	METALLIC = 0.0;
}
