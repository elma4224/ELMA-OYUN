shader_type spatial;
// The stones round Zuva that are more than specks: the belt's boulders with
// their baked skin (as in space_boulder), many at once, each turning and
// drifting by itself. INSTANCE_CUSTOM as in space_rock.
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 night : source_color = vec3(0.15, 0.17, 0.27);
uniform vec3 day : source_color = vec3(1.0, 0.93, 0.83);
uniform float span = 0.0;                // width of the lane a drifting stone wraps in (0: no drift)
uniform float span_end = 6.0;            // it shrinks away over the last metres

varying vec3 at;                         // in the boulder's axes, for size 1
varying vec3 out_n;
varying vec3 world;
varying flat mat3 turn;                  // from the boulder's axes to the world's
varying flat float bright;

void vertex() {
	float a = INSTANCE_CUSTOM.x * TAU;
	vec3 k = normalize(vec3(cos(a), 0.7 * sin(a * 2.0), sin(a)));
	float w = TIME * INSTANCE_CUSTOM.y + a * 7.0;
	float c = cos(w), s = sin(w), d = 1.0 - c;
	mat3 spin = mat3(
		vec3(c + k.x * k.x * d, k.x * k.y * d + k.z * s, k.x * k.z * d - k.y * s),
		vec3(k.x * k.y * d - k.z * s, c + k.y * k.y * d, k.y * k.z * d + k.x * s),
		vec3(k.x * k.z * d + k.y * s, k.y * k.z * d - k.x * s, c + k.z * k.z * d));
	float x0 = MODEL_MATRIX[3].x;
	float x1 = x0;
	float here = 1.0;
	if (span > 0.0) {
		x1 = mod(x0 + TIME * INSTANCE_CUSTOM.z + span * 0.5, span) - span * 0.5;
		here = clamp((span * 0.5 - abs(x1)) / span_end, 0.0, 1.0);
	}
	at = VERTEX;
	out_n = NORMAL;
	turn = mat3(MODEL_MATRIX) * spin;
	world = turn * VERTEX * here + MODEL_MATRIX[3].xyz + vec3(x1 - x0, 0.0, 0.0);
	bright = INSTANCE_CUSTOM.w;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * turn * NORMAL);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec4 c = texture(skin, UV);
	float stone = c.a;
	vec3 n = normalize(texture(bumps, UV).xyz * 2.0 - 1.0);
	vec3 w = pow(abs(normalize(out_n)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 gx = texture(grain, at.zy * 0.9);
	vec4 gy = texture(grain, at.xz * 0.9);
	vec4 gz = texture(grain, at.xy * 0.9);
	vec4 g = gx * w.x + gy * w.y + gz * w.z;
	vec3 bend = vec3(0.0);
	bend.zy += (gx.xy * 2.0 - 1.0) * w.x;
	bend.xz += (gy.xy * 2.0 - 1.0) * w.y;
	bend.xy += (gz.xy * 2.0 - 1.0) * w.z;
	n = normalize(turn * normalize(n + bend * 0.6 * stone));
	vec3 l = normalize(sun);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	float lit = smoothstep(-0.12, 0.85, dot(n, l));
	vec3 col = c.rgb * mix(1.0, (0.66 + 0.68 * g.z) * g.w, stone) * mix(night, day, lit);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	col += night * c.rgb * rim * 1.2 * (1.0 - lit);
	float gem = 1.0 - stone;
	float shine = pow(max(dot(reflect(-l, n), v), 0.0), 22.0);
	ALBEDO = (col + gem * (shine * day * 0.8 + c.rgb * 0.16)) * bright;
}
