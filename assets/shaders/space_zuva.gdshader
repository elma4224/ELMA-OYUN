shader_type spatial;
// Zuva, the broken planet: lit by the sun out there, its open heart glows by itself.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic;       // normals in the planet's own space
uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.16, 0.19, 0.31);
uniform vec3 day : source_color = vec3(1.0, 0.94, 0.86);
uniform vec3 air : source_color = vec3(0.56, 0.74, 0.86);
uniform vec3 heart : source_color = vec3(0.62, 0.50, 0.95);
uniform float glow = 0.8;

varying vec3 ball;                       // direction from the planet's middle, world space
varying vec3 at;
varying vec3 own;                        // the same place in the planet's own space

void vertex() {
	own = VERTEX;
	ball = normalize(mat3(MODEL_MATRIX) * VERTEX);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// both pictures are maps of the directions from the middle; their seam is on the far side
	vec3 d = normalize(own);
	vec2 map = vec2(atan(d.x, d.z) / TAU + 0.5, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / PI);
	vec4 s = texture(skin, map);
	vec3 n = normalize(mat3(MODEL_MATRIX) * (texture(bumps, map).xyz * 2.0 - 1.0));
	vec3 l = normalize(sun);
	float lit = smoothstep(-0.12, 0.72, dot(n, l) * 0.75 + dot(ball, l) * 0.25);
	vec3 c = s.rgb * mix(night, day * 1.06, lit);
	float open = 1.0 - s.a;
	c += heart * open * glow * (0.55 + 0.45 * sin(TIME * 0.35 + map.y * 40.0) * 0.4);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float rim = pow(1.0 - clamp(dot(ball, v), 0.0, 1.0), 3.2);
	c += air * rim * smoothstep(-0.25, 0.6, dot(ball, l)) * 0.55;
	ALBEDO = c;
}
