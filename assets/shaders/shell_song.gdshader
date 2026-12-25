shader_type spatial;
// The engraved lines of a memory stone answering the tuning fork: an additive
// overlay that lights only the pale lines of the baked shell texture.
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform sampler2D shell_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 light : source_color = vec3(0.76, 0.66, 1.0);
uniform float glow = 0.0;
uniform float beat = 0.0;           // how far off the tone is: the light trembles

uniform vec3 place;                 // world: a point in the middle of the strip the note sits in ...
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform float wide = 0.01;          // ... and half its width
uniform float shown = 0.0;          // how clearly it glimmers

varying vec3 obj;
varying vec3 world;

void vertex() {
	obj = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(shell_albedo, UV).rgb;
	float line = smoothstep(0.3, 0.55, dot(a, vec3(0.3, 0.5, 0.2)));
	float wave = 0.5 + 0.5 * sin(TIME * mix(2.0, 26.0, beat) + normalize(obj).y * 9.0);
	float off = dot(world - place, across) / wide;
	float strip = exp(-off * off) * shown * (0.75 + 0.25 * sin(TIME * 3.2));
	ALBEDO = light * (line * glow * mix(1.0, wave, 0.35 + 0.5 * beat) + strip * mix(0.16, 1.5, line));
	ALPHA = 1.0;
}
