// D-073: soft additive glow that always faces the camera. Used by the projectile core,
// the trail sparks (GPUParticles3D draw pass: COLOR comes from the particle color ramp)
// and the impact flash. The center goes white-hot; emission_color * emission_energy is
// HDR, so the scene glow (D-063) blooms it. `fade` (per instance) dims the impact flash.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 emission_color : source_color = vec4(1.0);
uniform float emission_energy = 3.0;
// How much the center whitens (0 = flat color).
uniform float core_white = 0.7;
// Flame wobble of the rim (0 = steady energy ball).
uniform float flicker = 0.0;
instance uniform float fade = 1.0;

void vertex() {
	mat4 mat_world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float wob = 1.0 + flicker * 0.07 * sin(TIME * 29.0 + atan(p.y, p.x) * 3.0)
		+ flicker * 0.05 * sin(TIME * 47.0 - atan(p.y, p.x) * 2.0);
	float a = clamp(1.0 - d * wob, 0.0, 1.0);
	float hot = smoothstep(0.55, 0.95, a) * core_white;
	ALBEDO = mix(emission_color.rgb, vec3(1.0), hot) * emission_energy * COLOR.rgb;
	ALPHA = clamp(a * a * COLOR.a * fade, 0.0, 1.0);
}
