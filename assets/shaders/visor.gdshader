shader_type spatial;
// The shut helmet: clear where one looks straight through it, so the face
// stays readable; its rim and the lamps on it show that there is glass.
render_mode blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.74, 0.79, 1.0);
uniform float clear : hint_range(0.0, 1.0) = 0.045;
uniform float rim : hint_range(0.0, 1.0) = 0.42;
uniform vec2 near = vec2(0.24, 0.62);        // metres from the camera: gone, whole

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float a = mix(clear, rim, f);
	ALBEDO = tint.rgb * a;                   // premultiplied: only the highlights keep their full strength
	ALPHA = a;
	ROUGHNESS = 0.07;
	METALLIC = 0.0;
	SPECULAR = 0.85;
	PREMUL_ALPHA_FACTOR = smoothstep(near.x, near.y, -VERTEX.z);
	ALPHA *= PREMUL_ALPHA_FACTOR;
}
