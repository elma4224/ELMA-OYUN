shader_type spatial;
// Ice crust over a frozen geode (mesh "Ice" of buz_ortu.glb): the rock shows
// through it, bent and a little cold. Where the heat gun was, `cover` falls:
// the crust sinks toward the rock, turns wet and clear, then is gone.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

const int N = 42;
uniform vec3 dirs[N];
uniform float cover[N];
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D ice_rough : filter_linear_mipmap_anisotropic;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.75, 0.88, 0.93);

varying float left;

float around(vec3 d) {
	float s = 0.0;
	float w = 0.0001;
	for (int i = 0; i < N; i++) {
		float k = pow(max(dot(d, dirs[i]), 0.0), 18.0);
		s += k * cover[i];
		w += k;
	}
	return s / w;
}

void vertex() {
	left = around(normalize(VERTEX));
	VERTEX *= mix(0.86, 1.0, smoothstep(0.0, 0.9, left));
}

void fragment() {
	vec3 a = texture(ice_albedo, UV).rgb;
	NORMAL_MAP = texture(ice_normal, UV).rgb;
	float thick = smoothstep(0.05, 0.8, left);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float fog = smoothstep(0.62, 0.95, dot(a, vec3(0.333)));
	vec2 bend = NORMAL.xy * 0.035 * thick;
	vec3 behind = textureLod(screen, SCREEN_UV - bend, 1.5 * thick).rgb;
	float milk = clamp(fog * 0.5 + rim * 0.55 + 0.1, 0.0, 0.85) * thick;
	ALBEDO = a * milk;
	EMISSION = behind * mix(vec3(1.0), tint, thick) * (1.0 - milk);
	ROUGHNESS = mix(0.06, texture(ice_rough, UV).g, thick);
	SPECULAR = 0.55;
	ALPHA = smoothstep(0.02, 0.2, left);
}
