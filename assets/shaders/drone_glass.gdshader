shader_type canvas_item;
// The picture the drone sends home, over the whole window: lines that slip
// where the signal is weak, smears of a dirty lens, the rim of its own eye.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float weak : hint_range(0.0, 1.0) = 0.0;
uniform float grime : hint_range(0.0, 1.0) = 0.0;
uniform float eye : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7777;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float beat = floor(TIME * 16.0);
	float band = floor(uv.y * 26.0);
	float slip = step(1.0 - 0.75 * weak, hash(vec2(band, beat)));
	uv.x += (hash(vec2(floor(uv.y * 210.0), beat)) - 0.5) * 0.045 * weak * slip;
	// smears: three soft patches of fingers and dust
	vec2 q = vec2(uv.x * aspect, uv.y);
	float smear = smoothstep(0.40, 0.74, value(q * 2.3 + 7.1) * 0.65 + value(q * vec2(5.0, 9.0) + 2.7) * 0.35);
	float specks = smoothstep(0.80, 0.90, value(q * 34.0)) * smoothstep(0.35, 0.65, value(q * 3.1 + 19.0));
	float soft = grime * (1.2 + 4.0 * smear);
	vec3 c = textureLod(screen, uv, soft).rgb;
	c = mix(c, vec3(0.42, 0.36, 0.30) * (0.35 + dot(c, vec3(0.5))), grime * (0.34 * smear + 0.40 * specks));
	// weak signal: grain and dark lines
	float grain = hash(vec2(floor(uv.x * 420.0), floor(uv.y * 236.0)) + beat);
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))) * vec3(0.80, 1.0, 1.02), 0.75 * weak);
	c += (grain - 0.5) * 0.30 * weak;
	// its own eye: a round lens in a square picture
	vec2 r = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float edge = smoothstep(0.62, 1.12, length(r));
	c *= 1.0 - 0.72 * edge * eye;
	c *= 1.0 - 0.05 * eye * step(0.5, fract(SCREEN_UV.y * 180.0));
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
