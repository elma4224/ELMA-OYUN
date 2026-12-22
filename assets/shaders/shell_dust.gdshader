shader_type spatial;
// Belt dust lying on a geode shell: an overlay on the baked shell material.
// `cover` says how much is left around each of ShellCover.DIRS; the brush
// lowers it and the dust breaks up into patches before it is gone.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_disabled;

const int N = 42;
uniform vec3 dirs[N];
uniform float cover[N];
uniform vec3 dust : source_color = vec3(0.71, 0.66, 0.57);
uniform vec3 dust_dark : source_color = vec3(0.52, 0.47, 0.4);

varying vec3 obj;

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
	VERTEX += NORMAL * 0.0006;
}

void fragment() {
	vec3 d = normalize(obj);
	float s = 0.0;
	float w = 0.0001;
	for (int i = 0; i < N; i++) {
		float k = pow(max(dot(d, dirs[i]), 0.0), 26.0);
		s += k * cover[i];
		w += k;
	}
	float c = s / w;
	float big = vnoise(d * 9.0);
	float fine = vnoise(d * 70.0);
	float grain = big * 0.55 + fine * 0.45;
	ALPHA = smoothstep(0.42, 0.62, c + (grain - 0.5) * 0.55 * (1.25 - c)) * 0.95;
	ALBEDO = mix(dust_dark, dust, clamp(grain * 1.3 + d.y * 0.25, 0.0, 1.0));
	ROUGHNESS = 1.0;
}
