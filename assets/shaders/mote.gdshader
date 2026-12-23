shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Small soft dots in the air: dust, sparks, drops (scripts/station/crumbs.gd).
// COLOR is the dot's colour and how much of it is left, INSTANCE_CUSTOM.x how
// much it shines by itself, y how soft it is: 0 a drop or a grain, 1 a breath
// of dust.

varying float shine;
varying float airy;

void vertex() {
	shine = INSTANCE_CUSTOM.x;
	airy = INSTANCE_CUSTOM.y;
	// always turned to the camera, as large as the instance says
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	NORMAL = (vec4(0.0, 1.0, 0.0, 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float soft = mix(smoothstep(1.0, 0.35, r), pow(max(0.0, 1.0 - r * r), 2.5), airy);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * shine;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = COLOR.a * soft;
}
