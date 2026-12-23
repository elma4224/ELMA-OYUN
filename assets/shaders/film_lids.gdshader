shader_type canvas_item;
// The player's own eyelids at the end of the opening film: two soft curves that
// part. `open` 0 .. 1; the light swims a little while they are half shut.
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform vec4 dark : source_color = vec4(0.045, 0.055, 0.085, 1.0);
uniform float swim = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float bend = 0.34 * (1.0 - p.x * p.x);
	float gap = mix(-0.30, 1.45, open);
	float upper = gap + bend * (0.4 + open) - 0.05;
	float lower = gap * 0.80 + bend * 0.35 - 0.02;
	float blur = mix(0.10, 0.34, open) + swim * 0.25;
	float a = max(smoothstep(upper - blur, upper + blur * 0.4, -p.y), smoothstep(lower - blur, lower + blur * 0.4, p.y));
	COLOR = vec4(dark.rgb, clamp(a, 0.0, 1.0) * step(open, 0.9995));
}
