shader_type spatial;
// Lies over a stone the scanner has found: its rim lights up and a band of
// light climbs over it, so it stands out against any rock.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.72, 0.36);
uniform float power = 0.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float band = smoothstep(0.80, 1.0, sin(at.y * 34.0 - TIME * 5.0));
	ALBEDO = colour * power * (0.22 + 1.6 * rim + 0.55 * band);
}
