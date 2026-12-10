#[compute]
#version 450
// D-063 motion blur, pass 1: the one screen copy of the frame (color -> temp).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D color_image;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D temp_image;

layout(push_constant, std430) uniform Params {
	vec2 size;
	float scale;
	float samples;
	float max_uv;
	float pad0;
	float pad1;
	float pad2;
} params;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(params.size.x) || p.y >= int(params.size.y)) {
		return;
	}
	imageStore(temp_image, p, imageLoad(color_image, p));
}
