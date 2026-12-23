shader_type spatial;
// What stands round the ship (outpost.glb) while the drone flies there: its own
// paint in the lamps' light, the moon's dust round its foot, the scanner's ring.
render_mode diffuse_burley, specular_schlick_ggx;

#include "moon_shape.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 scan_from = vec3(0.0);
uniform float scan_reach = 0.0;          // how far the ring has come (metres)
uniform float scan_power = 0.0;
uniform vec3 scan_colour : source_color = vec3(1.0, 0.78, 0.46);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 how = texture(orm, UV).rgb;
	float rough = fract(sin(dot(floor(world.xz * 23.0), vec2(12.99, 78.23))) * 43758.5);
	float dusty = at_foot(world, 0.12, rough) * 0.85;
	ALBEDO = mix(texture(paint, UV).rgb, foot_dust * 0.9, dusty);
	NORMAL_MAP = texture(normals, UV).xyz;
	AO = how.r;
	ROUGHNESS = mix(how.g, 0.96, dusty);
	METALLIC = how.b * (1.0 - dusty);
	SPECULAR = 0.3;
	vec3 own_light = texture(light, UV).rgb;
	float gem = smoothstep(0.02, 0.10, own_light.b - own_light.g * 1.25);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	EMISSION = own_light * 1.25 + gem * vec3(0.42, 0.24, 0.85) * rim * 0.9;
	if (scan_power > 0.0) {
		float behind = scan_reach - distance(world, scan_from);
		EMISSION += scan_colour * scan_power * (exp(-behind * behind * 1.6) * 1.1 + step(0.0, behind) * exp(-behind * 0.10) * 0.05);
	}
}
