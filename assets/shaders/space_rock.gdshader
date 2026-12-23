shader_type spatial;
// Rubble in space: every stone turns about its own axis and drifts past.
// COLOR.a = 0 marks a crystal face. INSTANCE_CUSTOM: spin axis seed, spin
// speed (rad/s), drift along x (m/s), brightness.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.15, 0.17, 0.27);
uniform vec3 day : source_color = vec3(1.0, 0.93, 0.83);
uniform float span = 0.0;                // width of the lane a drifting stone wraps in (0: no drift)
uniform float span_end = 6.0;            // it shrinks away over the last metres

varying vec3 wn;
varying vec3 at;
varying float bright;

void vertex() {
	float a = INSTANCE_CUSTOM.x * TAU;
	vec3 k = normalize(vec3(cos(a), 0.7 * sin(a * 2.0), sin(a)));
	float w = TIME * INSTANCE_CUSTOM.y + a * 7.0;
	float c = cos(w), s = sin(w);
	vec3 p = VERTEX * c + cross(k, VERTEX) * s + k * dot(k, VERTEX) * (1.0 - c);
	vec3 n = NORMAL * c + cross(k, NORMAL) * s + k * dot(k, NORMAL) * (1.0 - c);
	float x0 = MODEL_MATRIX[3].x;
	float x1 = x0;
	if (span > 0.0) {
		x1 = mod(x0 + TIME * INSTANCE_CUSTOM.z + span * 0.5, span) - span * 0.5;
		p *= clamp((span * 0.5 - abs(x1)) / span_end, 0.0, 1.0);
	}
	vec4 world = MODEL_MATRIX * vec4(p, 1.0);
	world.x += x1 - x0;
	at = world.xyz;
	wn = normalize(mat3(MODEL_MATRIX) * n);
	bright = INSTANCE_CUSTOM.w;
	VERTEX = (VIEW_MATRIX * world).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec3 l = normalize(sun);
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float gem = 1.0 - COLOR.a;
	float lit = smoothstep(-0.15, 0.8, dot(n, l));
	vec3 c = COLOR.rgb * mix(night, day, lit);
	float shine = pow(max(dot(reflect(-l, n), v), 0.0), 18.0);
	c += gem * (shine * day * 0.9 + COLOR.rgb * 0.18);
	ALBEDO = c * bright;
}
