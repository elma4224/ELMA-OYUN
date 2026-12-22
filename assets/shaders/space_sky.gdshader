shader_type spatial;
// The sky far outside the windows: a panorama on the inside of a great sphere.
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, ambient_light_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;

varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	gx.x -= round(gx.x);                 // no seam where the picture closes
	gy.x -= round(gy.x);
	ALBEDO = textureGrad(sky, uv, gx, gy).rgb * energy;
}
