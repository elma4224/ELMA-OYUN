shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// The skin of light in the gate home: slow rings that drift inward, warm in
// the middle, violet at the rim.

uniform vec3 inner : source_color = vec3(1.0, 0.90, 0.74);
uniform vec3 outer : source_color = vec3(0.58, 0.44, 0.86);
uniform float power = 0.85;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float n = noise(vec2(a * 2.2 + TIME * 0.12, r * 4.0 + TIME * 0.35)) * 0.65 + noise(p * 7.0 + TIME * 0.2) * 0.35;
	float rings = 0.5 + 0.5 * sin(r * 26.0 + TIME * 1.3 + n * 5.0);
	float body = smoothstep(1.0, 0.94, r);
	float glow = mix(0.42, 1.0, smoothstep(0.15, 1.0, r)) * (0.62 + 0.38 * rings) * (0.7 + 0.5 * n);
	ALBEDO = mix(inner, outer, smoothstep(0.1, 0.95, r)) * glow * body * power;
}
