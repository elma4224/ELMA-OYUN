shader_type spatial;
// What stands round the ship (outpost.glb) as one sees it through a window: lit
// by the sun out there and by nothing of the station, like the ground it stands on.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "moon_shape.gdshaderinc"
#include "ship_shade.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.15, 0.17, 0.27);
uniform vec3 day : source_color = vec3(1.0, 0.93, 0.83);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 how = texture(orm, UV).rgb;                  // open sky, rough, metal
	vec3 bend = texture(normals, UV).xyz * 2.0 - 1.0;
	bend.z = sqrt(max(0.0, 1.0 - dot(bend.xy, bend.xy)));
	vec3 n = normalize(TANGENT * bend.x + BINORMAL * bend.y + NORMAL * bend.z);
	n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 l = normalize(sun);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	float rough = fract(sin(dot(floor(world.xz * 23.0), vec2(12.99, 78.23))) * 43758.5);
	float dusty = at_foot(world, 0.12, rough) * 0.85;
	vec3 own = mix(texture(paint, UV).rgb, foot_dust * 0.9, dusty);
	float lit = smoothstep(-0.05, 0.95, dot(n, l)) * ship_shade(world, l);
	vec3 col = own * (night * (0.4 + 0.6 * how.r) + day * 1.3 * lit);
	float tight = mix(90.0, 7.0, how.g);
	float shine = pow(max(dot(reflect(-l, n), v), 0.0), tight) * lit * (1.0 - how.g) * (1.0 - dusty);
	col += day * shine * mix(vec3(0.5), own * 2.0, how.b);
	vec3 own_light = texture(light, UV).rgb;
	float gem = smoothstep(0.02, 0.10, own_light.b - own_light.g * 1.25);        // the violet crystals: light gathers at their edges
	float rim = pow(1.0 - abs(dot(n, v)), 2.2);
	ALBEDO = col + own_light * 1.25 + gem * vec3(0.42, 0.24, 0.85) * rim * 0.9;
}
