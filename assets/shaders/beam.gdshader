shader_type spatial;
// A beam of the laser platform: a soft cone of light with bands running along
// it. UV.y runs along the cone, 0 at the far end.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 colour : source_color = vec3(0.62, 0.89, 0.86);
uniform vec3 strained : source_color = vec3(0.93, 0.48, 0.24);
uniform float power = 1.0;
uniform float strain = 0.0;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float run = fract(UV.y * 9.0 - TIME * (1.4 + strain * 1.8));
	float band = smoothstep(0.0, 0.12, run) * (1.0 - smoothstep(0.12, 0.75, run));
	float along = mix(0.35, 1.0, UV.y);
	float shiver = 1.0 + strain * 0.35 * sin(TIME * 47.0 + UV.y * 30.0);
	vec3 c = mix(colour, strained, smoothstep(0.55, 1.0, strain));
	ALBEDO = c * power * edge * along * shiver * (0.10 + 0.34 * band);
}
