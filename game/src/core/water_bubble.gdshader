// D-105: the water bubble of the Kiting E shield (HeroFx). Clear in the middle (she stays
// readable inside), bright at the edge (fresnel), with a slow ripple running over it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.18, 0.84, 0.78, 1.0);
uniform vec4 edge : source_color = vec4(0.91, 0.98, 1.0, 1.0);
uniform float base_alpha = 0.05;
uniform float rim_alpha = 0.8;
uniform float rim_power = 2.6;
uniform float energy = 1.4;
uniform float ripple = 0.25;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = pow(1.0 - facing, rim_power);
	float wave = 0.5 + 0.5 * sin(TIME * 3.0 + VERTEX.y * 9.0 + VERTEX.x * 5.0);
	f *= 1.0 - ripple + ripple * wave;
	ALBEDO = mix(tint.rgb, edge.rgb, f) * energy;
	ALPHA = clamp(base_alpha + f * rim_alpha, 0.0, 1.0);
}
