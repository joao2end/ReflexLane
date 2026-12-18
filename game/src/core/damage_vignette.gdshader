shader_type canvas_item;
// D-148: red vignette at the screen edges when the heroine takes damage. Same math as
// DamageVignette.alpha_at (keep both in sync): clear square in the middle, strongest corners.

uniform vec4 tint : source_color = vec4(0.85, 0.05, 0.05, 1.0);
uniform float alpha = 0.0;
uniform float inner = 0.4;

void fragment() {
	vec2 q = abs(UV - vec2(0.5)) * 2.0;
	float r = length(max(q - vec2(inner), vec2(0.0))) / (1.0 - inner);
	float f = smoothstep(0.0, sqrt(2.0), r);
	COLOR = vec4(tint.rgb, alpha * f);
}
