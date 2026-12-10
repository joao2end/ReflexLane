#[compute]
#version 450
// D-063 motion blur, pass 2: average the copy along the motion vector of each pixel.
// Godot's velocity buffer holds (previous - current) position in UV units per frame.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D temp_tex;
layout(set = 0, binding = 1) uniform sampler2D velocity_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D color_image;

layout(push_constant, std430) uniform Params {
	vec2 size;
	float scale;
	float samples;
	float max_uv;
	float pad0;
	float pad1;
	float pad2;
} params;

// Below this blur length (in pixels) the pixel is left as it is (no write).
const float MIN_PIXELS = 0.5;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(params.size.x) || p.y >= int(params.size.y)) {
		return;
	}
	vec2 uv = (vec2(p) + 0.5) / params.size;
	vec2 v = texture(velocity_tex, uv).xy * params.scale;
	float len_uv = length(v);
	if (len_uv * max(params.size.x, params.size.y) < MIN_PIXELS) {
		return;
	}
	if (len_uv > params.max_uv) {
		v *= params.max_uv / len_uv;
	}
	int n = max(int(params.samples), 2);
	vec4 sum = vec4(0.0);
	for (int i = 0; i < n; i++) {
		float t = float(i) / float(n - 1) - 0.5;
		sum += texture(temp_tex, uv + v * t);
	}
	imageStore(color_image, p, sum / float(n));
}
