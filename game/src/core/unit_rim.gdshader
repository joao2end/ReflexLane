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
// D-141: how visible the unit is by the light where it stands (1 = lit, as before; the
// enemy concealment, OcultacaoLuz, lowers it in the penumbra and the dark). Per instance: no
// material per unit. Below 1 the silhouette is covered by shade_color and the rim shrinks to
// a minimal outline (gone at 0).
instance uniform float luz_visibilidade = 1.0;
uniform vec4 shade_color : source_color = vec4(0.012, 0.016, 0.024, 1.0);
// The rim keeps full strength down to 1 / rim_keep of visibility, then fades with it.
uniform float rim_keep = 3.0;

void fragment() {
	float v = clamp(luz_visibilidade, 0.0, 1.0);
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float rim = f * rim_strength * min(1.0, v * rim_keep);
	float ta = tint_color.a * v;
	vec3 col = mix(tint_color.rgb, rim_color.rgb, rim / max(rim + ta, 0.0001));
	float a = clamp(rim + ta, 0.0, 1.0);
	// D-141: the rim/tint layer over the shade layer (alpha 1 - v).
	float sa = 1.0 - v;
	float ao = a + sa * (1.0 - a);
	col = (col * a + shade_color.rgb * sa * (1.0 - a)) / max(ao, 0.0001);
	col = mix(col, flash_color.rgb, flash_amount);
	ALBEDO = col;
	ALPHA = max(ao, flash_amount);
}
