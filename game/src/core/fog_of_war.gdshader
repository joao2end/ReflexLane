shader_type spatial;
// D-075: Kiting fog of war overlay. One plane above the map; every pixel looks up the
// world point behind it (depth buffer) and darkens it by the fog density there, so walls
// and units in the fog are covered too, not only the floor. The density comes from a
// small CPU texture (FogOfWar, <= 128 x 128, 0 = clear, 1 = dark); a few linear taps
// soften its edge. Dark bluish tint with a faint cyan rim where the vision ends.
// The fogged color is built from the scene behind (screen copy): its brightness is
// compressed (neon and glow do not shine through) and kept as a faint bluish hint, so
// the map stays readable under the fog. Output = mix(scene, fogged, density).
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled,
	shadows_disabled, fog_disabled;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// World rect (x, z, width, depth) covered by fog_tex.
uniform vec4 fog_rect = vec4(-32.0, -32.0, 64.0, 64.0);
// Blur radius in texels (soft edge).
uniform float blur_texels = 1.25;
uniform vec4 fog_deep : source_color = vec4(0.012, 0.022, 0.055, 1.0);
uniform vec4 fog_haze : source_color = vec4(0.05, 0.09, 0.17, 1.0);
uniform vec4 rim_color : source_color = vec4(0.2, 0.65, 1.0, 1.0);
uniform float rim_strength = 0.35;
uniform float max_alpha = 1.0;
// How much of the (compressed) scene brightness shows through the full fog.
uniform float hint_strength = 0.2;
uniform vec4 hint_color : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform float drift_speed = 0.04;

float fog_at(vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 1.0;
	}
	return textureLod(fog_tex, uv, 0.0).r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec2 uv = (world.xz - fog_rect.xy) / fog_rect.zw;
	vec2 px = blur_texels / vec2(textureSize(fog_tex, 0));
	// 9 linear taps (tent-like): a soft edge from a coarse texture.
	float d = fog_at(uv) * 0.25;
	d += (fog_at(uv + vec2(px.x, 0.0)) + fog_at(uv - vec2(px.x, 0.0))
		+ fog_at(uv + vec2(0.0, px.y)) + fog_at(uv - vec2(0.0, px.y))) * 0.125;
	d += (fog_at(uv + px) + fog_at(uv - px)
		+ fog_at(uv + vec2(px.x, -px.y)) + fog_at(uv + vec2(-px.x, px.y))) * 0.0625;
	d = smoothstep(0.0, 1.0, d);
	// Slow drifting haze: the fog reads as a fog, not a flat shadow.
	float n = noise(world.xz * 0.18 + vec2(TIME * drift_speed, TIME * drift_speed * 0.6));
	n = 0.6 * n + 0.4 * noise(world.xz * 0.45 - vec2(TIME * drift_speed * 1.7, 0.0));
	vec3 col = mix(fog_deep.rgb, fog_haze.rgb, n);
	// Thin cool rim on the vision edge.
	float rim = 4.0 * d * (1.0 - d);
	rim = rim * rim * rim;
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	float hint = lum / (1.0 + lum);
	ALBEDO = col + hint_color.rgb * hint * hint_strength + rim_color.rgb * rim * rim_strength;
	ALPHA = clamp(d * max_alpha, 0.0, 1.0);
}
