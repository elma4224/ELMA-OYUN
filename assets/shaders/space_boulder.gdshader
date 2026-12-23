shader_type spatial;
// A stone that drifts close past the windows: a boulder of the belt with its
// baked skin (belt_rock draws the same ones for the drone), lit by the sun out
// there and by nothing of the station.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "moon_shape.gdshaderinc"
#include "ship_shade.gdshaderinc"

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.15, 0.17, 0.27);
uniform vec3 day : source_color = vec3(1.0, 0.93, 0.83);

varying vec3 at;                         // in the boulder's axes, for size 1
varying vec3 out_n;
varying vec3 world;
varying flat float size;

void vertex() {
	size = length(MODEL_MATRIX[0].xyz);
	at = VERTEX;
	out_n = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(skin, UV);
	float stone = c.a;
	vec3 n = normalize(texture(bumps, UV).xyz * 2.0 - 1.0);
	vec3 w = pow(abs(normalize(out_n)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 gx = texture(grain, at.zy * 0.9);
	vec4 gy = texture(grain, at.xz * 0.9);
	vec4 gz = texture(grain, at.xy * 0.9);
	vec4 g = gx * w.x + gy * w.y + gz * w.z;
	vec3 bend = vec3(0.0);
	bend.zy += (gx.xy * 2.0 - 1.0) * w.x;
	bend.xz += (gy.xy * 2.0 - 1.0) * w.y;
	bend.xy += (gz.xy * 2.0 - 1.0) * w.z;
	n = normalize(mat3(MODEL_MATRIX) * normalize(n + bend * 0.6 * stone));
	vec3 l = normalize(sun);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	float lit = smoothstep(-0.12, 0.85, dot(n, l));
	if (boxes > 0) {
		lit *= ship_shade(world, l);
	}
	vec3 own = mix(c.rgb * mix(1.0, (0.66 + 0.68 * g.z) * g.w, stone), foot_dust * (0.75 + 0.5 * g.z), at_foot(world, size, g.z) * stone);
	vec3 col = own * mix(night, day, lit);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	col += night * c.rgb * rim * 1.2 * (1.0 - lit);
	float gem = 1.0 - stone;
	float shine = pow(max(dot(reflect(-l, n), v), 0.0), 22.0);
	ALBEDO = col + gem * (shine * day * 0.8 + c.rgb * 0.16);
}
