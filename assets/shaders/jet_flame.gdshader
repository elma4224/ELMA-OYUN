shader_type spatial;
// The drone's jets: a short warm plume on a card that turns round its own axis
// toward the eye. UV.y = 0 at the bell, 1 at the tip. Seen from behind, the
// hot throat of the bell is what glows (jet_glow.gdshader).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.93, 0.80);
uniform vec3 edge : source_color = vec3(0.98, 0.52, 0.22);
uniform float power = 0.0;               // 0 .. 1.5
uniform float choke = 0.0;               // a blocked jet coughs
uniform float seed = 0.0;
uniform float wide = 0.085;              // half width of the card (metres)

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 mid = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - mid) + vec3(0.00001));
	VERTEX = (VIEW_MATRIX * vec4(mid + side * VERTEX.x * wide * 2.0, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float along = clamp(1.0 - UV.y, 0.0, 1.0);
	float across = abs(UV.x * 2.0 - 1.0);
	float shape = mix(0.62, 0.16, pow(max(along, 0.0), 0.7));                  // it narrows
	float body = exp(-pow(abs(across / shape), 2.0) * 2.6);
	float hot = exp(-pow(abs(across / (shape * 0.42)), 2.0) * 2.2) * (1.0 - smoothstep(0.0, 0.55, along));
	float knots = 0.80 + 0.20 * sin(along * 26.0 - TIME * 40.0 + seed);
	float shiver = 0.93 + 0.07 * sin(TIME * 61.0 + seed * 3.0);
	float cough = mix(1.0, step(0.25, fract(sin(floor(TIME * 9.0) + seed) * 43758.5)), choke);
	float fall = pow(max(1.0 - along, 0.0), 2.2) * smoothstep(0.0, 0.04, along);
	ALBEDO = (edge * body * knots * 0.75 + core * hot * 1.4) * fall * shiver * cough * power;
}
