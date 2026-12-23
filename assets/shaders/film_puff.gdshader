shader_type spatial;
// Smoke and dust of the opening film: heaps of lumps (tools/space/build_puffs.py)
// that turn toward the eye, take the sun out there and are eaten away from their
// thin places as they grow old. FilmBits lays them in a MultiMesh.
// INSTANCE_CUSTOM: age 0..1, seed, glow, thickness.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D puffs : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun = vec3(-0.80, 0.45, 0.40);
uniform vec3 lit : source_color = vec3(0.86, 0.78, 0.70);
uniform vec3 shade : source_color = vec3(0.23, 0.21, 0.29);
uniform vec3 flare : source_color = vec3(1.0, 0.86, 0.52);
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.12);
uniform vec3 char_red : source_color = vec3(0.36, 0.11, 0.08);
uniform float soft = 1.2;                // metres over which a puff fades into what stands behind it

varying flat vec4 how;
varying vec2 lean;                       // how the picture is turned
varying flat vec2 corner;
varying vec3 seen;                       // in the camera's axes (VERTEX is not: POSITION is set here)

void vertex() {
	how = INSTANCE_CUSTOM;
	float size = length(MODEL_MATRIX[0].xyz);
	float turn = how.y * 40.0 + (how.y - 0.5) * 1.6 * how.x;
	lean = vec2(cos(turn), sin(turn));
	corner = floor(vec2(fract(how.y * 7.13), fract(how.y * 13.7)) * 2.0) * 0.5;
	vec4 mid = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vec2 p = VERTEX.xy;
	mid.xy += vec2(p.x * lean.x - p.y * lean.y, p.x * lean.y + p.y * lean.x) * size;
	seen = mid.xyz;
	VERTEX = mid.xyz;
	POSITION = PROJECTION_MATRIX * mid;
}

void fragment() {
	vec4 t = texture(puffs, corner + clamp(UV, 0.004, 0.996) * 0.5);
	vec2 q = t.rg * 2.0 - 1.0;
	vec3 n = vec3(q.x * lean.x - q.y * lean.y, q.x * lean.y + q.y * lean.x, 0.0);
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 l = normalize((VIEW_MATRIX * vec4(normalize(sun), 0.0)).xyz);
	float day = smoothstep(-0.55, 0.85, dot(n, l));
	vec3 col = mix(shade, lit, day) * mix(0.62, 1.05, t.b);
	// fire: hottest where it is thick and turned to the eye, soot at the rim and in the folds
	float hot = clamp(how.z * 1.75 - (1.0 - t.b) * 0.95 - (1.0 - n.z) * 0.75, 0.0, 1.0);
	col = mix(col, char_red * (0.6 + 0.6 * day), smoothstep(0.0, 0.18, hot));
	col = mix(col, ember * 1.35, smoothstep(0.12, 0.48, hot));
	col = mix(col, flare * 1.9, smoothstep(0.50, 0.95, hot));
	float gone = mix(-0.15, 1.05, how.x * how.x);                 // the thin places go first
	float a = t.a * smoothstep(gone - 0.12, gone + 0.22, t.b + 0.10) * how.w;
	float behind = texture(depth, SCREEN_UV).r;
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	a *= clamp((seen.z - far.z / far.w) / soft, 0.0, 1.0);
	a *= smoothstep(0.25, 1.4, -seen.z);
	ALBEDO = col;
	ALPHA = a;
}
