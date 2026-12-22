shader_type spatial;
// The hot throat of a jet: a round soft light deep in the bell.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.90, 0.72);
uniform vec3 edge : source_color = vec3(0.98, 0.50, 0.20);
uniform float power = 0.0;
uniform float choke = 0.0;
uniform float seed = 0.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float cough = mix(1.0, step(0.25, fract(sin(floor(TIME * 9.0) + seed) * 43758.5)), choke);
	float shiver = 0.94 + 0.06 * sin(TIME * 53.0 + seed);
	float a = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = (core * smoothstep(0.35, 0.9, a) * 1.6 + edge * a * a * 0.9) * power * cough * shiver;
}
