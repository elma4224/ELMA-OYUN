shader_type spatial;
render_mode cull_back, diffuse_burley;
// A shaving of clay or frost that rolls up in front of the scraper
// (scripts/station/peel.gd). The mesh is a straight strip: x across (-0.5 ..
// 0.5), y along it (0 at the blade .. 1 at its free end), z which side of its
// thickness. Local axes: +Z the way the blade goes, +Y out of the rock.

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cut_tint : source_color = vec3(0.84);
instance uniform float grown = 0.02;      // length so far (m)
instance uniform float width = 0.009;
instance uniform float thick = 0.0008;
instance uniform float core = 0.0026;     // radius the roll starts with (m)
instance uniform float loose = 1.7;       // how far apart its turns lie, in thicknesses
instance uniform float drift = 0.0011;    // each radian moves it this far aside: a pigtail
instance uniform float shrink = 1.0;      // to 0 when it is swept away
instance uniform float seed = 0.0;

varying vec2 at;
varying float inside;

float hash1(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

float wave(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	float s = grown * (1.0 - VERTEX.y);              // measured from the free end
	float b = max(thick * loose, 0.0002) / TAU;
	float rho_end = sqrt(core * core + 2.0 * b * grown);
	float rho = sqrt(core * core + 2.0 * b * s);
	float phi = (rho_end - rho) / b;                 // 0 at the blade
	vec3 out_dir = vec3(0.0, sin(phi), -cos(phi));
	// ragged edges, thin at the free end
	float edge = 1.0 - 0.32 * wave(s * 900.0 + (VERTEX.x > 0.0 ? 17.0 : 0.0)) - 0.10 * wave(s * 3100.0 + 5.0);
	float end = smoothstep(0.0, 0.0045, s);
	float x = VERTEX.x * width * edge * mix(0.35, 1.0, end) + drift * phi;
	float t = thick * mix(0.35, 1.0, end) * (0.8 + 0.4 * wave(s * 700.0 + 50.0));
	vec3 mid = vec3(0.0, 0.0, rho_end);
	VERTEX = (mid + out_dir * (rho + (VERTEX.z - 0.5) * t) + vec3(x, 0.0, 0.0)) * shrink;
	inside = 1.0 - UV2.x;
	if (abs(NORMAL.x) > 0.5) {
		NORMAL = vec3(sign(NORMAL.x), 0.0, 0.0);
	} else {
		NORMAL = out_dir * (UV2.x > 0.5 ? 1.0 : -1.0);
	}
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = cross(NORMAL, TANGENT);
	at = vec2(x * 9.0 + seed, s * 9.0 + seed * 0.37);
}

void fragment() {
	vec3 col = texture(skin, at).rgb;
	// the side that slid over the blade is smooth and pale, the other torn
	vec3 smooth_side = col * cut_tint * 1.12;
	vec3 torn = col * (0.72 + 0.35 * texture(skin, at * 3.7).g);
	ALBEDO = mix(smooth_side, torn, inside);
	ROUGHNESS = mix(0.62, 0.95, inside);
	SPECULAR = mix(0.35, 0.15, inside);
}
