// The ground of the moon (tools/space/build_moon.py): two pictures of it, a
// fine one round the ship and a coarse one for the rest, and tiling dust and
// rock for what is close. Used by moon_window and moon_flight.
uniform sampler2D near_skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;     // alpha: how much sun gets there
uniform sampler2D near_bumps : filter_linear_mipmap_anisotropic, repeat_disable;                  // normal x, z; open sky; bare rock
uniform sampler2D far_skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D dust : filter_linear_mipmap_anisotropic, repeat_enable;                         // normal x, z; light and dark; pebbles
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 middle = vec2(-4.0, -8.0);
uniform float near_half = 112.0;
uniform float far_half = 900.0;
uniform bool has_near = true;

// The ground at p, seen from far_off metres; how: sun, open sky, bare rock (0 .. 1 each).
void ground_at(vec3 p, float far_off, out vec3 colour, out vec3 normal, out vec3 how) {
	vec2 q = (p.xz - middle) / (2.0 * far_half) + 0.5;
	vec4 skin = texture(far_skin, q);
	vec4 bumps = texture(far_bumps, q);
	if (has_near) {
		vec2 r = (p.xz - middle) / (2.0 * near_half) + 0.5;
		vec2 e = abs(r - 0.5) * 2.0;
		float k = 1.0 - smoothstep(0.84, 0.925, max(e.x, e.y));
		skin = mix(skin, texture(near_skin, r), k);
		bumps = mix(bumps, texture(near_bumps, r), k);
	}
	vec2 n = bumps.xy * 2.0 - 1.0;
	normal = vec3(n.x, sqrt(max(0.02, 1.0 - dot(n, n))), n.y);
	colour = skin.rgb;
	float rock = bumps.w;
	how = vec3(skin.a, bumps.z, rock);
	// close by: the dust itself, at two sizes, the second one turned
	float near_by = 1.0 - smoothstep(30.0, 150.0, far_off);
	if (near_by > 0.0) {
		vec2 a = p.xz / 3.1;
		vec2 b = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p.xz / 13.7;
		vec4 d1 = texture(dust, a);
		vec4 d2 = texture(dust, b);
		vec2 bend = (d1.xy * 2.0 - 1.0) * 0.85;
		vec2 wide = (d2.xy * 2.0 - 1.0);
		bend += (transpose(mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80))) * wide) * 0.75;
		float soft = 1.0 - 0.75 * rock;
		normal.xz += bend * soft * near_by;
		float tone = mix(1.0, (0.62 + 0.76 * d1.z) * (0.76 + 0.48 * d2.z), soft * near_by);
		colour *= tone;
		colour = mix(colour, colour * vec3(0.72, 0.70, 0.78), d1.w * soft * near_by * 0.7);
		if (rock > 0.03) {
			vec3 w = pow(abs(normalize(vec3(n.x, normal.y, n.y))), vec3(4.0));
			w /= w.x + w.y + w.z;
			vec4 gx = texture(grain, p.zy * 0.34);
			vec4 gy = texture(grain, p.xz * 0.34);
			vec4 gz = texture(grain, p.xy * 0.34);
			vec4 f = gx * w.x + gy * w.y + gz * w.z;
			vec3 bump3 = vec3(0.0);
			bump3.zy += (gx.xy * 2.0 - 1.0) * w.x;
			bump3.xz += (gy.xy * 2.0 - 1.0) * w.y;
			bump3.xy += (gz.xy * 2.0 - 1.0) * w.z;
			normal += bump3 * 0.8 * rock * near_by;
			colour *= mix(1.0, (0.62 + 0.76 * f.z) * f.w, rock * near_by);
		}
	}
	normal = normalize(normal);
}
