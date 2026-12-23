shader_type spatial;
// The rock inside an opened geode (scripts/station/rock_fill.gd). The mesh is a
// flat disc; how high the rock stands comes from the field the player digs in.

uniform sampler2D field : filter_linear, repeat_disable;       // r: top of the rock (m), g: 0 old face .. 1 fresh cut
uniform sampler2D hidden : filter_linear, repeat_disable;      // r: top of the crystal (m), far below where there is none
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;   // rg normal, b rough, a height
uniform float side = 0.11;                                     // the field's width (m)
uniform float tile = 0.06;                                     // how much rock one texture shows (m)
uniform float relief = 0.8;                                    // strength of the baked normals
uniform vec3 near_col : source_color = vec3(0.8, 0.75, 0.7);   // the rock takes this on next to the crystal
uniform float near_mix = 0.6;
uniform vec3 band_col : source_color = vec3(0.6, 0.4, 0.3);    // layers in the rock: seen on every cut
uniform float band_every = 0.006;
uniform float band_mix = 0.3;
uniform float leaf_every = 0.0;                                // thin sheets (slate), 0 = none
uniform vec3 cut_tint : source_color = vec3(0.86, 0.82, 0.80); // a fresh cut is a little darker and damper
uniform vec2 turn = vec2(0.0);                                 // where in the texture this stone lies

varying vec3 at;

void vertex() {
	VERTEX.xz *= side;
	VERTEX.y = textureLod(field, VERTEX.xz / side + 0.5, 0.0).r;
	at = VERTEX;
}

void fragment() {
	vec2 uv = at.xz / side + 0.5;
	vec2 px = 1.0 / vec2(textureSize(field, 0));
	float cell = side * px.x;
	vec2 f = texture(field, uv).rg;
	float h = f.r;
	// the slope, from neighbours a cell and a half away
	float e = 1.4;
	float dx = texture(field, uv + vec2(px.x * e, 0.0)).r - texture(field, uv - vec2(px.x * e, 0.0)).r;
	float dz = texture(field, uv + vec2(0.0, px.y * e)).r - texture(field, uv - vec2(0.0, px.y * e)).r;
	vec3 n = normalize(vec3(-dx, 2.0 * e * cell, -dz));
	// shade from what stands around: rock and crystal
	float shade = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = 0.785398 * (float(i) + 0.5);
		for (int k = 1; k <= 2; k++) {
			float r = k == 1 ? 0.0022 : 0.0058;
			vec2 q = uv + vec2(cos(a), sin(a)) * r / side;
			float over = max(texture(field, q).r, texture(hidden, q).r) - h;
			shade += clamp(over / r, 0.0, 1.6) * (k == 1 ? 0.045 : 0.055);
		}
	}
	// the texture from three sides
	vec3 p = at / tile + vec3(turn.x, 0.0, turn.y);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 ut = p.xz, ux = vec2(p.z, -p.y), uz = vec2(p.x, -p.y);
	vec3 col = texture(skin, ut).rgb * w.y + texture(skin, ux).rgb * w.x + texture(skin, uz).rgb * w.z;
	vec4 dt = texture(detail, ut), dxs = texture(detail, ux), dzs = texture(detail, uz);
	vec2 nt = dt.rg * 2.0 - 1.0, nx = dxs.rg * 2.0 - 1.0, nz = dzs.rg * 2.0 - 1.0;
	float rough = dt.b * w.y + dxs.b * w.x + dzs.b * w.z;
	float bump = dt.a * w.y + dxs.a * w.x + dzs.a * w.z;
	vec3 nn = n + relief * (vec3(nt.x, 0.0, -nt.y) * w.y + vec3(0.0, nx.y, nx.x) * w.x + vec3(nz.x, nz.y, 0.0) * w.z);
	// layers
	float y = at.y + 0.0011 * (bump - 0.5) + 0.0016 * sin(at.x * 71.0 + turn.x * 9.0) * cos(at.z * 63.0 + turn.y * 7.0);
	float band = smoothstep(0.25, 0.85, 0.5 + 0.5 * sin(y / band_every * 6.28318 + turn.x * 5.0));
	col = mix(col, band_col * (0.75 + 0.5 * bump), band * band_mix);
	if (leaf_every > 0.0) {
		float leaf = fract(y / leaf_every + 0.35 * bump);
		float steep = 1.0 - smoothstep(0.75, 0.97, n.y);
		float line = (1.0 - smoothstep(0.0, 0.22, min(leaf, 1.0 - leaf))) * steep;
		col *= 1.0 - 0.48 * line;
		col += 0.05 * smoothstep(0.35, 0.7, leaf) * steep;
	}
	// an old, dusty face or a fresh cut
	col = mix(col * 1.06 + 0.018, col * cut_tint, f.g);
	rough = mix(min(1.0, rough + 0.06), rough - 0.10, f.g);
	// the crystal is near: the rock pales in its colour
	float c = texture(hidden, uv).r;
	float near = 1.0 - smoothstep(0.0005, 0.0034, h - c);
	col = mix(col, near_col * (0.70 + 0.55 * bump), near * near_mix);
	ALBEDO = col * (1.0 - 0.45 * clamp(shade, 0.0, 1.0));
	AO = 1.0 - 0.75 * clamp(shade, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(nn), 0.0)).xyz);
}
