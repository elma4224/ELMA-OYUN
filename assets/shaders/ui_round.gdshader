shader_type canvas_item;
// A picture with round corners. `crop` leaves its own worn edge outside.
uniform vec2 size = vec2(100.0);
uniform float radius = 14.0;
uniform float crop = 0.0;

varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	COLOR = tone * texture(TEXTURE, mix(vec2(crop), vec2(1.0 - crop), UV));
	vec2 q = abs(UV - 0.5) * size - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
}
