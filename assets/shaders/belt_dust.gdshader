shader_type spatial;
// Fine dust round the drone: specks that stay where they are in space, wrapped
// in a box that goes along with the eye. They are drawn out along the flight,
// which is what makes speed visible.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float box = 26.0;
uniform vec3 going = vec3(0.0);          // metres per second
uniform vec3 colour : source_color = vec3(0.93, 0.87, 0.78);
uniform float power = 0.5;

varying float fade;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = MODEL_MATRIX[3].xyz;
	p = mod(p - eye + box * 0.5, box) - box * 0.5;
	float d = length(p);
	vec3 way = going * 0.022;
	float fast = length(way);
	vec3 along = fast > 0.001 ? way / fast : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(along, normalize(p) + vec3(0.0001)));
	float s = (0.006 + 0.010 * INSTANCE_CUSTOM.x) * (0.6 + d * 0.05);
	vec3 v = side * VERTEX.x * s * 2.0 + along * VERTEX.y * (s * 2.0 + fast);
	fade = smoothstep(box * 0.5, box * 0.30, d) * smoothstep(0.9, 2.4, d) * (0.35 + 0.65 * INSTANCE_CUSTOM.y);
	fade /= 1.0 + fast * 5.0;
	VERTEX = (VIEW_MATRIX * vec4(eye + p + v, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = clamp(1.0 - abs(q.x), 0.0, 1.0) * clamp(1.0 - q.y * q.y, 0.0, 1.0);
	ALBEDO = colour * power * a * a * fade;
}
