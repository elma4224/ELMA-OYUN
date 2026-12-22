shader_type canvas_item;
// Rubber stamp: the ink misses in places, always the same places on the sheet.
uniform sampler2D rub : repeat_enable, filter_linear;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR.a *= mix(0.55, 1.0, texture(rub, at / 256.0).r) * 0.92;
}
