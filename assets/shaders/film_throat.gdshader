shader_type spatial;
// An engine of the Eklips that runs: a bright ring of fire on the inside of the
// bell and a hot middle. On a flat round card in the mouth of the bell.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.92, 0.76);
uniform vec3 edge : source_color = vec3(1.0, 0.47, 0.16);
uniform float power = 0.0;
uniform float cough = 0.0;               // 0 runs evenly .. 1 stutters
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float lick = 0.5 + 0.5 * sin(a * 9.0 + TIME * 7.0 + seed) * sin(a * 5.0 - TIME * 11.0 + seed * 2.0);
	float shiver = 0.93 + 0.07 * sin(TIME * 47.0 + seed * 5.0);
	float stutter = mix(1.0, smoothstep(0.35, 0.65, fract(sin(floor(TIME * 13.0) + seed) * 43758.5)), cough);
	float middle = exp(-r * r * 7.0);
	float ring = exp(-pow(abs((r - 0.80 + 0.05 * lick) / 0.13), 2.0));
	float inside = 1.0 - smoothstep(0.92, 1.0, r);
	ALBEDO = (core * middle * 2.4 + edge * ring * (0.45 + 0.4 * lick) + edge * 0.35 * (1.0 - r)) * inside * power * shiver * stutter;
}
