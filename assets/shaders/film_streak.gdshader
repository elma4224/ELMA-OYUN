shader_type spatial;
// Sparks of the opening film: thin streaks along the way they fly, hot at the
// front. The instance's Y axis is the way they went, its X axis is their width.
// INSTANCE_CUSTOM: age 0..1, seed, brightness.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 warm : source_color = vec3(1.0, 0.50, 0.17);
uniform vec3 dying : source_color = vec3(0.62, 0.13, 0.06);

varying flat vec3 how;

void vertex() {
	how = INSTANCE_CUSTOM.xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 mid = MODEL_MATRIX[3].xyz + along * VERTEX.y;
	vec3 side = normalize(cross(normalize(along), CAMERA_POSITION_WORLD - mid) + vec3(0.00001));
	// never thinner than a pixel or so: far ones would only flicker
	float wide = max(length(MODEL_MATRIX[0].xyz), distance(CAMERA_POSITION_WORLD, mid) * 0.0011);
	VERTEX = (VIEW_MATRIX * vec4(mid + side * VERTEX.x * wide * 2.0, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - UV.y;                                      // 1 at the front
	float body = (1.0 - smoothstep(0.15, 1.0, across)) * smoothstep(0.0, 0.75, along) * (1.0 - smoothstep(0.93, 1.0, along));
	vec3 col = mix(mix(hot, warm, smoothstep(0.0, 0.45, how.x)), dying, smoothstep(0.45, 1.0, how.x));
	ALBEDO = col * body * (1.0 - how.x * how.x) * how.z * 2.2;
}
