shader_type spatial;
// D-075 / D-078: fog of war overlay (Kiting and Reflexo). One plane above the map; every
// pixel looks up the world point behind it (depth buffer) and reads the fog density there,
// so walls and units in the fog are covered too, not only the floor. The density comes
// from a small CPU texture (FogOfWar, <= 128 x 128, 0 = clear, 1 = full penumbra) that
// already ramps over several metres; a wide tent of linear taps (blur_texels) smooths it
// further, so there is no marked line.
// D-078 penumbra, not darkness: the scene behind (screen copy) is desaturated
// (desaturation) and pulled toward a dark tint (fog_tint, max_alpha), so the terrain and
// shapes stay readable. Output = mix(scene, penumbra, density). The FogParams numbers
// (res://data/nevoa.tres) are set by FogOfWar.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled,
	shadows_disabled, fog_disabled;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// World rect (x, z, width, depth) covered by fog_tex.
uniform vec4 fog_rect = vec4(-32.0, -32.0, 64.0, 64.0);
// Blur radius in texels (soft edge).
uniform float blur_texels = 4.0;
// How much the full penumbra pulls the scene toward fog_tint (never 1: not black).
uniform float max_alpha = 0.55;
// How much the full penumbra takes the color out of the scene.
uniform float desaturation = 0.6;
uniform vec4 fog_tint : source_color = vec4(0.1, 0.13, 0.22, 1.0);
// Slow drifting haze on the tint (a fog, not a flat shadow).
uniform float drift_speed = 0.04;
uniform float drift_strength = 0.25;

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

// Tent blur: center, 8 taps at half the radius and 8 at the full radius.
float blurred(vec2 uv, vec2 px) {
	float d = fog_at(uv) * 0.3;
	vec2 h = px * 0.5;
	d += (fog_at(uv + vec2(h.x, 0.0)) + fog_at(uv - vec2(h.x, 0.0))
		+ fog_at(uv + vec2(0.0, h.y)) + fog_at(uv - vec2(0.0, h.y))) * 0.075;
	d += (fog_at(uv + h * 0.7071) + fog_at(uv - h * 0.7071)
		+ fog_at(uv + vec2(h.x, -h.y) * 0.7071) + fog_at(uv + vec2(-h.x, h.y) * 0.7071)) * 0.05;
	d += (fog_at(uv + vec2(px.x, 0.0)) + fog_at(uv - vec2(px.x, 0.0))
		+ fog_at(uv + vec2(0.0, px.y)) + fog_at(uv - vec2(0.0, px.y))) * 0.0375;
	d += (fog_at(uv + px * 0.7071) + fog_at(uv - px * 0.7071)
		+ fog_at(uv + vec2(px.x, -px.y) * 0.7071) + fog_at(uv + vec2(-px.x, px.y) * 0.7071)) * 0.0125;
	return d;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec2 uv = (world.xz - fog_rect.xy) / fog_rect.zw;
	vec2 px = blur_texels / vec2(textureSize(fog_tex, 0));
	float d = clamp(blurred(uv, px), 0.0, 1.0);
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	// Bright neon is compressed (it does not shine through the penumbra; dark floor stays).
	vec3 grey = mix(scene, vec3(lum), desaturation) / (1.0 + lum);
	float n = noise(world.xz * 0.18 + vec2(TIME * drift_speed, TIME * drift_speed * 0.6));
	vec3 tint = fog_tint.rgb * (1.0 + drift_strength * (n - 0.5));
	ALBEDO = mix(grey, tint, max_alpha);
	ALPHA = d;
}
