// D-126: core of the heroine's weapon projectiles (one shape per weapon), additive and HDR like
// vfx_glow (the scene glow blooms it). Long shapes (drop, arrow, bolt, shard) are an axial
// billboard: the quad's X runs along the flight (the node's local -Z, set by ProjectileVfx.aim)
// and it turns around that axis to face the camera. Round shapes (ball, disc, orb) face the
// camera. emission_color (water family) is the core; accent_color tints rims, fletching and
// facets (the Orbe's violet, the Lanca's frost). shape: 0 drop, 1 arrow, 2 bolt, 3 ball,
// 4 disc (spins at `spin` rad/s), 5 orb (accent halo), 6 ice shard.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 emission_color : source_color = vec4(1.0);
uniform float emission_energy = 3.0;
uniform float core_white = 0.7;
uniform vec4 accent_color : source_color = vec4(1.0);
uniform float accent_mix = 0.3;
uniform int shape = 0;
uniform float spin = 0.0;

bool is_round() {
	return shape == 3 || shape == 4 || shape == 5;
}

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 ax;
	vec3 side;
	vec3 nrm;
	if (is_round()) {
		ax = normalize(INV_VIEW_MATRIX[0].xyz);
		side = normalize(INV_VIEW_MATRIX[1].xyz);
		nrm = normalize(INV_VIEW_MATRIX[2].xyz);
	} else {
		ax = -MODEL_MATRIX[2].xyz / max(sx.z, 0.0001);
		vec3 to_cam = normalize(CAMERA_POSITION_WORLD - c);
		side = cross(to_cam, ax);
		if (length(side) < 0.001) {
			side = cross(vec3(0.0, 1.0, 0.0), ax);
		}
		side = normalize(side);
		nrm = cross(ax, side);
	}
	mat4 w = mat4(vec4(ax * sx.x, 0.0), vec4(side * sx.y, 0.0), vec4(nrm * sx.z, 0.0), vec4(c, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	// p.x along the flight (head at +1), p.y across.
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float a = 0.0;    // coverage
	float hot = 0.0;  // white-hot amount
	float acc = 0.0;  // accent amount
	float ay = abs(p.y);
	if (shape == 0) {
		// drop: round head ahead, tapering tail
		float r = 0.5;
		vec2 h = vec2(p.x - 0.45, p.y);
		float head = 1.0 - length(h) / r;
		float t = clamp((p.x + 1.0) / 1.45, 0.0, 1.0);
		float tail = (p.x < 0.45) ? 1.0 - ay / max(r * t * t, 0.001) : 0.0;
		a = clamp(max(head, tail * t), 0.0, 1.0);
		hot = smoothstep(0.4, 0.9, head) * core_white;
		acc = (1.0 - t) * a;
	} else if (shape == 1) {
		// arrow: shaft, triangular head, fletching (accent) at the tail
		float shaft = (p.x > -0.85 && p.x < 0.5) ? smoothstep(0.1, 0.03, ay) : 0.0;
		float hw = (1.0 - p.x) / 0.5 * 0.55;
		float head = (p.x >= 0.45 && p.x < 1.0) ? smoothstep(hw, hw - 0.12, ay) : 0.0;
		float fl = (p.x < -0.55 && p.x > -1.0) ? smoothstep(0.55, 0.4, ay - (-0.55 - p.x) * 0.6) * step(0.06, ay) : 0.0;
		a = max(max(shaft, head), fl * 0.8);
		hot = head * core_white + shaft * 0.3 * core_white;
		acc = fl;
	} else if (shape == 2) {
		// bolt: thick short shaft with a diamond head
		float shaft = (p.x > -0.95 && p.x < 0.3) ? smoothstep(0.24, 0.14, ay) : 0.0;
		float hw = (1.0 - p.x) / 0.7 * 0.7;
		float head = (p.x >= 0.25 && p.x < 1.0) ? smoothstep(hw, hw - 0.15, ay) * smoothstep(0.2, 0.35, p.x + 0.1) : 0.0;
		a = max(shaft, head);
		hot = head * core_white;
		acc = shaft * smoothstep(-0.2, -0.9, p.x);
	} else if (shape == 3) {
		// heavy ball: solid round core with a thick darker rim
		float d = length(p);
		a = smoothstep(0.95, 0.7, d);
		hot = smoothstep(0.5, 0.1, d) * core_white;
		acc = smoothstep(0.55, 0.85, d) * a;
	} else if (shape == 4) {
		// spinning disc: ring with three notches
		float d = length(p);
		float ang = atan(p.y, p.x) + TIME * spin;
		float ring = smoothstep(0.95, 0.82, d) * smoothstep(0.2, 0.32, d);
		float notch = smoothstep(0.55, 0.85, cos(ang * 3.0));
		a = ring * (1.0 - 0.75 * notch) + smoothstep(0.22, 0.1, d);
		hot = smoothstep(0.3, 0.1, d) * core_white + ring * 0.25;
		acc = smoothstep(0.75, 0.9, d) * ring;
	} else if (shape == 5) {
		// orb: small bright core inside an accent halo ring
		float d = length(p);
		float core_a = smoothstep(0.5, 0.25, d);
		float halo = smoothstep(0.95, 0.78, d) * smoothstep(0.5, 0.68, d);
		a = max(core_a, halo * 0.9);
		hot = smoothstep(0.35, 0.05, d) * core_white;
		acc = halo;
	} else {
		// ice shard: long faceted diamond with bright facet lines
		float hw = 0.55 * (1.0 - abs(p.x - 0.15) / 0.85);
		a = smoothstep(hw, hw - 0.1, ay) * step(abs(p.x - 0.15), 0.85);
		float facet = smoothstep(0.08, 0.0, abs(ay - hw * 0.45));
		hot = (smoothstep(0.4, 0.95, p.x) + facet * 0.6) * core_white;
		acc = facet * a + smoothstep(0.0, -0.7, p.x) * a * 0.6;
	}
	vec3 col = mix(mix(emission_color.rgb, accent_color.rgb, clamp(acc * accent_mix * 2.0, 0.0, 1.0)), vec3(1.0), clamp(hot, 0.0, 1.0));
	ALBEDO = col * emission_energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
