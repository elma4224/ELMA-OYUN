// The shadow of the ship and its rooms, worked out from their boxes: outside
// the windows no lamp and no shadow map is at work.
uniform vec3 box_mid[10];
uniform vec3 box_half[10];
uniform int boxes = 0;

// 1 in the sun, 0 behind the ship; softer the farther the shadow falls.
float ship_shade(vec3 p, vec3 l) {
	float open = 1.0;
	for (int i = 0; i < boxes; i++) {
		vec3 a = (box_mid[i] - p) / l;
		vec3 b = abs(box_half[i] / l);
		vec3 near3 = a - b;
		vec3 far3 = a + b;
		float t0 = max(max(near3.x, near3.y), near3.z);
		float t1 = min(min(far3.x, far3.y), far3.z);
		if (t1 > 0.0) {
			float soft = 0.10 + 0.035 * max(t0, 0.0);
			open = min(open, 1.0 - smoothstep(-soft, soft * 1.6, t1 - max(t0, 0.0)));
		}
	}
	return open;
}
