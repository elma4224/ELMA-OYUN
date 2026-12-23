shader_type spatial;
// A boulder of the belt: its own baked skin and normals (in the boulder's
// space), a tiling grain over it, a finer one within a few metres (that is where
// the claws work), the dust of the stretch it drifts in, and the ring of light
// the drone's scanner sends over it.
render_mode diffuse_burley, specular_schlick_ggx;

#include "moon_shape.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 dust : source_color = vec3(0.72, 0.66, 0.60);
uniform float dusty = 0.0;               // how much of it lies on the boulders
uniform vec3 up = vec3(0.0, 1.0, 0.0);   // the side it lies on
uniform vec3 backlight : source_color = vec3(0.30, 0.34, 0.52);
uniform vec3 scan_from = vec3(0.0);
uniform float scan_reach = 0.0;          // how far the ring has come (metres)
uniform float scan_power = 0.0;
uniform vec3 scan_colour : source_color = vec3(1.0, 0.78, 0.46);

varying vec3 at;                         // in the boulder's axes, metres
varying vec3 world;
varying vec3 out_n;
varying flat float size;

void vertex() {
	size = length(MODEL_MATRIX[0].xyz);
	at = VERTEX * size;
	out_n = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(skin, UV);
	vec3 n = normalize(texture(bumps, UV).xyz * 2.0 - 1.0);
	float stone = c.a;
	// grain from three sides, at two sizes
	vec3 w = pow(abs(normalize(out_n)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 gx = mix(texture(grain, at.zy * 0.42), texture(grain, at.zy * 0.11), 0.4);
	vec4 gy = mix(texture(grain, at.xz * 0.42), texture(grain, at.xz * 0.11), 0.4);
	vec4 gz = mix(texture(grain, at.xy * 0.42), texture(grain, at.xy * 0.11), 0.4);
	vec4 g = gx * w.x + gy * w.y + gz * w.z;
	vec3 bend = vec3(0.0);
	bend.zy += (gx.xy * 2.0 - 1.0) * w.x;
	bend.xz += (gy.xy * 2.0 - 1.0) * w.y;
	bend.xy += (gz.xy * 2.0 - 1.0) * w.z;
	// close by the grain once more, small and sharp
	float close = (1.0 - smoothstep(1.6, 6.5, -VERTEX.z)) * stone;
	float fine = 1.0;
	vec3 ax = dFdx(at) * 1.7;
	vec3 ay = dFdy(at) * 1.7;
	if (close > 0.004) {
		vec4 fx = textureGrad(grain, at.zy * 1.7, ax.zy, ay.zy);
		vec4 fy = textureGrad(grain, at.xz * 1.7, ax.xz, ay.xz);
		vec4 fz = textureGrad(grain, at.xy * 1.7, ax.xy, ay.xy);
		vec4 f = fx * w.x + fy * w.y + fz * w.z;
		bend.zy += (fx.xy * 2.0 - 1.0) * w.x * close;
		bend.xz += (fy.xy * 2.0 - 1.0) * w.y * close;
		bend.xy += (fz.xy * 2.0 - 1.0) * w.z * close;
		fine = mix(1.0, (0.60 + 0.80 * f.z) * mix(1.0, f.w, 0.85), close);
	}
	n = normalize(n + bend * 0.85 * stone);
	vec3 wn = normalize(mat3(MODEL_MATRIX) * n);
	vec3 col = c.rgb * mix(vec3(1.0), tint, stone);
	col *= mix(1.0, (0.62 + 0.76 * g.z) * g.w, stone) * fine;
	float lies = smoothstep(0.25, 0.75, dot(wn, normalize(up)) * 0.6 + g.z * 0.55) * dusty * stone;
	col = mix(col, dust * (0.8 + 0.4 * g.z), lies);
	col = mix(col, foot_dust * (0.75 + 0.5 * g.z), at_foot(world, size, g.z) * stone);
	ALBEDO = clamp(col * mix(1.0, fine, 0.6 * lies), 0.02, 0.95);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = mix(0.16, 0.93 - 0.10 * g.z, stone);
	SPECULAR = mix(0.75, 0.32, stone);
	// a little light from the wide sky along the dark rim; crystals keep a glow
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = backlight * c.rgb * (0.10 + 0.55 * rim);
	EMISSION += c.rgb * (1.0 - stone) * 0.10;
	// the scanner: a bright ring, behind it lines like those of a map that fade
	if (scan_power > 0.0) {
		float d = distance(world, scan_from);
		float behind = scan_reach - d;
		float ring = exp(-behind * behind * 1.6);
		float after = step(0.0, behind) * exp(-behind * 0.10);
		float t = d * 1.25;
		float wide = fwidth(t);
		float line = 1.0 - smoothstep(0.03, 0.03 + wide * 1.5, abs(fract(t) - 0.5) * 0.9);
		EMISSION += scan_colour * scan_power * (ring * 1.1 + after * (0.55 * line + 0.05));
	}
}
