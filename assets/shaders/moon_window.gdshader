shader_type spatial;
// The moon's ground as one sees it from inside: lit by the sun out there, with
// the shadows that are part of its pictures, the ship's own, and the light that
// falls out of the windows.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "moon.gdshaderinc"
#include "ship_shade.gdshaderinc"

uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.20, 0.21, 0.34);
uniform vec3 day : source_color = vec3(1.0, 0.92, 0.80);
uniform vec3 planet : source_color = vec3(0.55, 0.34, 0.30);       // what Zuva sends back
uniform vec3 toward_planet = vec3(-0.10, 0.15, -0.98);
uniform vec3 haze : source_color = vec3(0.21, 0.20, 0.33);
uniform vec3 lamp : source_color = vec3(1.0, 0.74, 0.42);
uniform vec4 pools[6];                    // light from the windows: x, z, how wide, how strong
uniform int pool_count = 0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float off = distance(world, CAMERA_POSITION_WORLD);
	vec3 colour;
	vec3 normal;
	vec3 how;
	ground_at(world, off, colour, normal, how);
	vec3 l = normalize(sun);
	float open = how.x * (off < 260.0 ? ship_shade(world + normal * 0.05, l) : 1.0);
	float lit = smoothstep(-0.04, 0.95, dot(normal, l)) * open;
	vec3 light = night * (0.35 + 0.65 * how.y) + day * 1.55 * lit;
	light += planet * 0.30 * max(dot(normal, normalize(toward_planet + vec3(0.0, 0.5, 0.0))), 0.0) * how.y;
	for (int i = 0; i < pool_count; i++) {
		vec2 d = (world.xz - pools[i].xy) / pools[i].z;
		light += lamp * pools[i].w * exp(-dot(d, d)) * (0.55 + 0.45 * normal.z);
	}
	vec3 c = colour * light;
	ALBEDO = mix(c, haze, 1.0 - exp(-off / 1500.0));
}
