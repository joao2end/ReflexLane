// D-073: ribbon trail behind a projectile (ImmediateMesh strip in world space, rebuilt
// from a fixed ring buffer). UV.x = 1 at the head, 0 at the tail; UV.y across the strip.
// Additive, brighter and whiter along the center line; `flicker` adds a flame ripple.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 emission_color : source_color = vec4(1.0);
uniform float emission_energy = 2.5;
uniform float core_white = 0.6;
uniform float flicker = 0.0;

void fragment() {
	float along = clamp(UV.x, 0.0, 1.0);
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float ripple = 1.0 - flicker * 0.35 * (0.5 + 0.5 * sin(TIME * 38.0 - along * 22.0));
	float a = pow(across, 1.3) * pow(along, 1.4) * ripple;
	float hot = pow(across, 5.0) * along * core_white;
	ALBEDO = mix(emission_color.rgb, vec3(1.0), hot) * emission_energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
