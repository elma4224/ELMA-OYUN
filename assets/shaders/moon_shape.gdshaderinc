// How high the moon's ground is (moon_shape.png: 16 bits in red and green).
uniform sampler2D shape : filter_nearest, repeat_disable;
uniform vec4 shape_place = vec4(-4.0, -8.0, 112.0, 0.0);      // middle x and z, half as wide; 0 or 1: does it matter here
uniform vec2 shape_height = vec2(-30.0, 64.0);                // at 0, and how much 1 adds
uniform vec3 foot_dust : source_color = vec3(0.60, 0.55, 0.54);

float ground_height(vec2 p) {
	ivec2 size = textureSize(shape, 0);
	vec2 q = clamp(((p - shape_place.xy) / (2.0 * shape_place.z) + 0.5) * vec2(size) - 0.5, vec2(0.0), vec2(size) - 1.001);
	ivec2 i = ivec2(q);
	vec2 f = q - vec2(i);
	const vec2 w = vec2(65280.0 / 65535.0, 255.0 / 65535.0);
	float a = dot(texelFetch(shape, i, 0).rg, w);
	float b = dot(texelFetch(shape, i + ivec2(1, 0), 0).rg, w);
	float c = dot(texelFetch(shape, i + ivec2(0, 1), 0).rg, w);
	float d = dot(texelFetch(shape, i + ivec2(1, 1), 0).rg, w);
	return shape_height.x + shape_height.y * mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 1 where the ground's dust has piled up against a stone of this size, 0 higher up.
float at_foot(vec3 p, float size, float rough) {
	if (shape_place.w < 0.5) {
		return 0.0;
	}
	float over_ground = p.y - ground_height(p.xz);
	return 1.0 - smoothstep(0.02, 0.16 + 0.20 * size, over_ground + (rough - 0.5) * (0.10 + 0.22 * size));
}

// How high the dust lies here (0 .. 1), in soft waves: cells would stand on thin
// legs and on the stair as white bars that flicker when the picture moves.
float dust_line(vec3 p) {
	return 0.5 + 0.27 * sin(p.x * 3.1 + 1.6 * sin(p.z * 2.3)) + 0.23 * sin(p.z * 4.3 + 1.3 * sin(p.x * 3.7) + p.y * 2.0);
}
