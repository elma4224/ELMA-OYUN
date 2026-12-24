shader_type canvas_item;
// The ground of the pilot's map (FlightMap): the moon's real heights seen from
// above, lit from the upper left, with a line every few metres of height.
#include "moon_shape.gdshaderinc"

uniform vec4 view = vec4(-105.0, -102.0, 204.0, 189.0);       // left, top, width, height in metres
uniform vec2 size = vec2(540.0, 500.0);                       // pixels
uniform float corner = 20.0;
uniform vec3 deep : source_color = vec3(0.05, 0.13, 0.19);
uniform vec3 high : source_color = vec3(0.22, 0.42, 0.50);
uniform vec3 ink : source_color = vec3(0.66, 0.90, 0.92);
uniform vec3 signal = vec3(-3.6, -7.2, 92.0);                 // middle and radius of what the drone can reach
uniform float every = 2.0;                                    // metres of height between two lines

float line(float h, float slope, float gap) {
	float to = abs(fract(h / gap + 0.5) - 0.5) * gap;
	return 1.0 - smoothstep(0.35, 1.25, to / max(slope, 0.02));
}

void fragment() {
	vec2 p = view.xy + UV * view.zw;
	float px = view.z / size.x;
	float h = ground_height(p);
	float e = px * 1.3;
	vec2 g = vec2(ground_height(p + vec2(e, 0.0)) - ground_height(p - vec2(e, 0.0)), ground_height(p + vec2(0.0, e)) - ground_height(p - vec2(0.0, e))) / (2.0 * e);
	vec3 n = normalize(vec3(-g.x * 1.5, 1.0, -g.y * 1.5));
	float lit = clamp(dot(n, normalize(vec3(-0.55, 0.70, -0.50))) / 0.70, 0.0, 1.6);
	vec3 c = mix(deep, high, clamp(0.36 + (h + 6.0) * 0.022, 0.06, 0.80));
	c *= 0.45 + 0.58 * lit;
	float slope = length(g) * px;
	c = mix(c, ink, 0.13 * line(h, slope, every) + 0.12 * line(h, slope, every * 5.0));
	float out_of_reach = smoothstep(-0.5, 0.5, (length(p - signal.xy) - signal.z) / px);
	c = mix(c, deep * 0.55, 0.62 * out_of_reach);
	vec2 q = abs(UV * size - size * 0.5) - size * 0.5 + corner;
	float edge = length(max(q, vec2(0.0))) - corner;
	COLOR = vec4(c, 1.0 - smoothstep(-0.7, 0.7, edge));
}
