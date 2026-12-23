shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;
// What sticks to a crystal fresh out of the rock (scripts/station/gem_dirt.gd):
// an overlay on its baked material. `layer` is a small 3D picture round the
// stone, r: dirt, g: scratches.

uniform sampler3D layer : filter_linear, repeat_disable;
uniform vec3 box_at = vec3(-0.05);
uniform vec3 box_size = vec3(0.1);
uniform vec3 clay : source_color = vec3(0.72, 0.62, 0.52);
uniform vec3 clay_dark : source_color = vec3(0.45, 0.37, 0.31);
uniform float wet = 0.0;                 // 0 dry .. 1 just sprayed
uniform float glint = -1.0;              // a gleam that runs over the clean stone, 0 .. 1

varying vec3 obj;
varying vec3 side;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = VERTEX;
	side = NORMAL;
	float d = textureLod(layer, (VERTEX - box_at) / box_size, 0.0).r;
	VERTEX += NORMAL * (0.00012 + 0.00040 * d);
}

void fragment() {
	vec2 f = texture(layer, (obj - box_at) / box_size).rg;
	float big = vnoise(obj * 380.0 + 7.0);
	float fine = vnoise(obj * 1700.0);
	float grain = big * 0.6 + fine * 0.4;
	// crusts first, then only a film of dust in the last of it
	float crust = smoothstep(0.50, 0.66, f.r + (grain - 0.5) * 0.62);
	float film = clamp(f.r * 1.5, 0.0, 1.0) * (0.34 + 0.30 * fine);
	float mud = max(crust * 0.96, film);
	vec3 col = mix(clay_dark, clay, clamp(grain * 1.25 - 0.1, 0.0, 1.0)) * (1.0 - 0.38 * wet);
	float a = mud;
	float rough = mix(0.95, 0.34, wet);
	// fine pale lines where a tool slipped over it. A line is never thinner than
	// a pixel: thinner ones broke up into a patch of dots.
	vec3 across = normalize(vec3(0.62, 0.35, 0.70));
	float at = dot(obj, across) * 620.0 + 0.9 * vnoise(obj * 110.0);
	float px = max(fwidth(at), 0.0001);
	if (f.g > 0.02) {
		float one = floor(at);
		float along = dot(obj, normalize(vec3(0.70, -0.62, -0.31)));
		float half_wide = max(0.045, 0.62 * px);
		float line = 1.0 - smoothstep(half_wide - 0.5 * px, half_wide + 0.5 * px, abs(fract(at) - 0.5));
		line = mix(line * min(1.0, 0.10 / px), 0.16, smoothstep(0.30, 0.55, px));      // far away: only a pale breath
		line *= smoothstep(0.42, 0.62, vnoise(vec3(one * 7.3, along * 190.0, 2.0)) * 0.75 + f.g * 0.45);
		float s = line * smoothstep(0.02, 0.5, f.g) * (1.0 - crust) * 0.85;
		col = mix(col, vec3(0.90, 0.88, 0.85), s / max(a + s, 0.001));
		a = max(a, s);
	}
	// water on it: hardly a colour, but it shines
	float film_wet = wet * 0.16 * (1.0 - mud);
	col = mix(col, vec3(0.30, 0.34, 0.38), film_wet / max(a + film_wet, 0.001));
	a = max(a, film_wet);
	rough = mix(rough, 0.08, film_wet / max(a, 0.001));
	if (glint >= 0.0) {
		float p = dot((obj - box_at) / box_size - 0.5, normalize(vec3(0.75, 0.55, 0.36)));
		float band = exp(-pow((p - (glint * 1.9 - 0.95)) * 7.5, 2.0)) * (0.35 + 0.65 * pow(clamp(dot(normalize(NORMAL), normalize(vec3(0.3, 0.6, 0.75))), 0.0, 1.0), 2.0));
		EMISSION = vec3(1.0, 0.97, 0.90) * band * 0.55;
		col = mix(col, vec3(0.96, 0.95, 0.92), band);
		a = max(a, band * 0.75);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.6, wet);
	ALPHA = clamp(a, 0.0, 1.0);
}
