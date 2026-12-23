shader_type spatial;
render_mode diffuse_lambert_wrap;
// The sand inside an opened geode (scripts/station/sand_fill.gd). The mesh is a
// flat disc; how high the sand stands comes from the field the player brushes in.

uniform sampler2D field : filter_linear, repeat_disable;       // r: top of the sand (m), g: 0 as it lay .. 1 just moved
uniform sampler2D hidden : filter_linear, repeat_disable;      // r: top of the crystal (m), far below where there is none
uniform sampler2D grains : filter_linear_mipmap_anisotropic, repeat_enable;   // rg normal, b brightness, a the grain's own number
uniform float side = 0.11;                                     // the field's width (m)
uniform float tile = 0.034;                                    // how much sand one texture shows (m)
uniform float relief = 0.55;                                   // strength of the grains' normals
uniform vec3 dark_col : source_color = vec3(0.6, 0.5, 0.4);
uniform vec3 light_col : source_color = vec3(0.85, 0.78, 0.68);
uniform vec3 spark_col : source_color = vec3(0.96, 0.93, 0.85);
uniform vec3 near_col : source_color = vec3(0.8, 0.75, 0.7);   // a breath of the crystal's colour lies in the sand beside it
uniform float near_mix = 0.16;
uniform vec2 turn = vec2(0.0);                                 // where in the texture this stone lies

uniform float bottom = -1.0;                                   // under this nothing is drawn: the wall of the lid stands there

varying vec3 at;

float cloud(vec2 p) {
	return 0.5 + 0.25 * (sin(p.x * 1.7 + 1.3 * sin(p.y * 1.1)) + sin(p.y * 1.9 + 1.1 * sin(p.x * 0.8 + 2.0)));
}

void vertex() {
	VERTEX.xz *= side;
	VERTEX.y = textureLod(field, VERTEX.xz / side + 0.5, 0.0).r;
	at = VERTEX;
}

void fragment() {
	if (at.y < bottom) {
		discard;
	}
	vec2 uv = at.xz / side + 0.5;
	vec2 px = 1.0 / vec2(textureSize(field, 0));
	float cell = side * px.x;
	vec2 f = texture(field, uv).rg;
	float h = f.r;
	// the slope: a fine one for the furrows, a wide one that keeps it soft
	vec3 n = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float e = i == 0 ? 1.3 : 3.2;
		float dx = texture(field, uv + vec2(px.x * e, 0.0)).r - texture(field, uv - vec2(px.x * e, 0.0)).r;
		float dz = texture(field, uv + vec2(0.0, px.y * e)).r - texture(field, uv - vec2(0.0, px.y * e)).r;
		n += normalize(vec3(-dx, 2.0 * e * cell, -dz));
	}
	n = normalize(n);
	// shade from what stands around: sand and crystal
	float shade = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = 0.785398 * (float(i) + 0.5);
		for (int k = 1; k <= 2; k++) {
			float r = k == 1 ? 0.0026 : 0.0070;
			vec2 q = uv + vec2(cos(a), sin(a)) * r / side;
			float over = max(texture(field, q).r, texture(hidden, q).r) - h;
			shade += clamp(over / r, 0.0, 1.4) * 0.05;
		}
	}
	shade = clamp(shade, 0.0, 1.0);
	// the grains from three sides
	vec3 p = at / tile + vec3(turn.x, 0.0, turn.y);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 gy = texture(grains, p.xz), gx = texture(grains, vec2(p.z, -p.y)), gz = texture(grains, vec2(p.x, -p.y));
	vec4 g = gy * w.y + gx * w.x + gz * w.z;
	vec2 ny = gy.rg * 2.0 - 1.0, nx = gx.rg * 2.0 - 1.0, nz = gz.rg * 2.0 - 1.0;
	vec3 nn = n + relief * (vec3(ny.x, 0.0, -ny.y) * w.y + vec3(0.0, nx.y, nx.x) * w.x + vec3(nz.x, nz.y, 0.0) * w.z);
	// sand from dark to bright, in soft clouds; what was moved lies looser and paler
	float tone = clamp((g.b - 0.60) * 1.5 + 0.40 + 0.26 * cloud(at.xz * 62.0 + turn * 9.0) + 0.14 * f.g, 0.0, 1.0);
	vec3 col = mix(dark_col, light_col, tone);
	float own = gy.a;
	float odd = smoothstep(0.965, 0.985, own) * w.y;
	col = mix(col, spark_col, 0.75 * odd);
	col = mix(col, dark_col * 0.72, 0.55 * smoothstep(0.045, 0.025, own) * w.y);
	// the crystal is near
	float c = texture(hidden, uv).r;
	col = mix(col, near_col * (0.8 + 0.4 * tone), near_mix * (1.0 - smoothstep(0.0005, 0.0040, h - c)));
	ALBEDO = col * (1.0 - 0.34 * shade);
	AO = 1.0 - 0.6 * shade;
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = col * 0.16;
	ROUGHNESS = mix(0.96, 0.42, odd);
	SPECULAR = mix(0.12, 0.5, odd);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(nn), 0.0)).xyz);
}
