shader_type spatial;
// The thin air still clinging to Zuva: a soft rim on the sunny side.
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;

uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 air : source_color = vec3(0.45, 0.66, 0.80);
uniform float strength = 0.55;

varying vec3 ball;
varying vec3 at;

void vertex() {
	ball = normalize(mat3(MODEL_MATRIX) * VERTEX);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float k = clamp(-dot(ball, v), 0.0, 1.0);        // seen from inside: 0 on the outer edge
	float day = smoothstep(-0.35, 0.6, dot(ball, normalize(sun)));
	ALBEDO = air * pow(k, 1.6) * day * strength * 2.2;
}
