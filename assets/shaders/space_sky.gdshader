shader_type spatial;
// The sky far outside the windows: a panorama of the belt's haze on the inside
// of a great sphere, and the stars, drawn as points so they stay sharp on any
// screen and through the telescope.
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;
uniform float stars = 1.0;

varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// One star at most in every cell of a grid laid over the six sides of a cube.
// `dot_px`: the size of a pixel, in radians.
vec3 star_layer(vec3 d, float n, float share, vec2 size, float halo, float seed, float dot_px) {
	vec3 a = abs(d);
	vec2 q;
	float side;
	if (a.x >= a.y && a.x >= a.z) {
		q = d.yz / a.x;
		side = d.x > 0.0 ? 0.0 : 1.0;
	} else if (a.y >= a.z) {
		q = d.xz / a.y;
		side = d.y > 0.0 ? 2.0 : 3.0;
	} else {
		q = d.xy / a.z;
		side = d.z > 0.0 ? 4.0 : 5.0;
	}
	vec2 g = (atan(q) * (4.0 / PI) * 0.5 + 0.5) * n;
	vec2 cell = floor(g);
	vec3 h = hash3(vec3(cell, side * 17.0 + seed));
	vec3 k = hash3(vec3(cell.yx + 91.0, side * 31.0 + seed));
	if (k.x > share) {
		return vec3(0.0);
	}
	float px = dot_px * n / (PI * 0.5);                    // of a cell
	float bright = pow(h.z, 3.0);
	float r = mix(size.x, size.y, bright);
	float off = length(g - cell - (0.25 + 0.5 * h.xy)) / px;
	float body = 1.0 - smoothstep(r - 0.7, r + 0.7, off);
	float room = 0.25 / px;                                // pixels to the nearest border of its cell: the halo ends before it
	body += halo * bright * exp(-off * off / (r * r * 14.0)) * 0.30 * (1.0 - smoothstep(room * 0.3, room, off));
	vec3 tint = mix(vec3(1.0, 0.86, 0.70), vec3(0.76, 0.86, 1.0), k.y);
	return mix(tint, vec3(1.0), 0.45) * body * mix(0.22, 1.15, bright);
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	gx.x -= round(gx.x);                 // no seam where the picture closes
	gy.x -= round(gy.x);
	vec3 haze = textureGrad(sky, uv, gx, gy).rgb;
	float thick = smoothstep(0.02, 0.10, dot(haze, vec3(0.33)));
	float dot_px = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 s = star_layer(d, 190.0, mix(0.07, 0.22, thick), vec2(0.35, 0.95), 0.0, 3.0, dot_px);
	s += star_layer(d, 70.0, mix(0.10, 0.20, thick), vec2(0.55, 1.35), 0.3, 11.0, dot_px);
	s += star_layer(d, 16.0, 0.16, vec2(1.0, 2.0), 1.0, 29.0, dot_px);
	s *= 1.0 - smoothstep(0.30, 0.75, max(haze.r, haze.b));   // none in front of the sun's glare
	ALBEDO = (haze + s * stars) * energy;
}
