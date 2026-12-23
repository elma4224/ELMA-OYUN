shader_type spatial;
// The moon's ground while the drone flies over it: the lamps out there, the
// real shadows of what stands on it, and the ring of the scanner.
render_mode diffuse_burley, specular_disabled;

#include "moon.gdshaderinc"

uniform vec3 haze : source_color = vec3(0.21, 0.20, 0.33);
uniform vec3 backlight : source_color = vec3(0.30, 0.34, 0.52);
uniform vec3 scan_from = vec3(0.0);
uniform float scan_reach = 0.0;          // how far the ring has come (metres)
uniform float scan_power = 0.0;
uniform vec3 scan_colour : source_color = vec3(1.0, 0.78, 0.46);

varying vec3 world;
varying float open;                      // the shadows that are part of the pictures

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float off = distance(world, CAMERA_POSITION_WORLD);
	vec3 colour;
	vec3 normal;
	vec3 how;
	ground_at(world, off, colour, normal, how);
	open = how.x;
	float far = 1.0 - exp(-off / 1500.0);
	ALBEDO = clamp(colour, 0.02, 0.95) * (1.0 - far);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ROUGHNESS = 0.96;
	AO = 0.35 + 0.65 * how.y;
	EMISSION = backlight * colour * 0.10 * how.y + haze * far;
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

void light() {
	float k = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? open : 1.0);
	DIFFUSE_LIGHT += k * LIGHT_COLOR / PI;
}
