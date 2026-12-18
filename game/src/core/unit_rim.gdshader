shader_type spatial;
// D-104: light rim in the team color on every unit (heroine blue, enemies red), drawn as a
// material_overlay over the unit's own materials (one shared ShaderMaterial per team/tint,
// UnitRim). Unshaded fresnel: only the silhouette edge lights up, so the unit reads against
// the dark stone floor at night. tint_color (alpha = amount) optionally washes the whole
// model (the Kiting shooter's void tint, D-030), in the same pass.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(0.29, 0.66, 1.0, 1.0);
// (0, 1]: how much of the rim color shows at the very edge.
uniform float rim_strength = 0.55;
// Higher = thinner rim.
uniform float rim_power = 2.6;
uniform vec4 tint_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
// D-143: hit flash, set per unit (instance uniform: no material per unit). x = amount (0..1,
// already scaled by the flash strength), the color is flash_color.
instance uniform float flash_amount = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float rim = f * rim_strength;
	vec3 col = mix(tint_color.rgb, rim_color.rgb, rim / max(rim + tint_color.a, 0.0001));
	float a = clamp(rim + tint_color.a, 0.0, 1.0);
	col = mix(col, flash_color.rgb, flash_amount);
	ALBEDO = col;
	ALPHA = max(a, flash_amount);
}
