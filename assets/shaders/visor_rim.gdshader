shader_type canvas_item;
// The visor as seen by whoever wears the helmet: its rubber edge comes down
// before the eyes, and behind it a trace of glass stays at the far corners.

uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rubber : source_color = vec4(0.055, 0.075, 0.115, 1.0);
uniform vec4 glint : source_color = vec4(0.62, 0.78, 0.82, 1.0);

const float WIDE = 0.075;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float edge = mix(-0.03, 1.0 + WIDE + 0.12, shut);
	// it turns about the ears: arched above the eyes, sagging below them
	float d = UV.y - edge - (0.5 - edge) * 0.20 * p.x * p.x;
	float in_rim = smoothstep(-WIDE - 0.006, -WIDE + 0.002, d) * (1.0 - smoothstep(-0.004, 0.004, d));
	float behind = 1.0 - smoothstep(-WIDE - 0.004, -WIDE + 0.004, d);
	float round_ = exp(-pow(abs((d + WIDE * 0.34) / (WIDE * 0.13)), 2.0)) * (0.35 + 0.30 * (1.0 - abs(p.x)));
	vec3 band = mix(rubber.rgb, glint.rgb, round_);
	float corner = smoothstep(0.92, 1.38, length(p * vec2(0.98, 0.90)));
	float streak = exp(-pow(abs((p.x * 0.86 + p.y * 0.5 + 0.98) / 0.06), 2.0)) * smoothstep(0.1, 0.9, -p.y) * 0.10;
	float glass = behind * (corner * 0.26 + streak);
	COLOR = vec4(mix(glint.rgb, band, in_rim), max(in_rim, glass));
}
