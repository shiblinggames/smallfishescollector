shader_type canvas_item;
// FROST (game/dial_tricks.gd): as the landing window shrinks, ice creeps in
// on it from both sides, and draws back as it opens. mid and span: the
// window's middle and half width, radians; bite 0 (open) to 1 (tightest).
uniform float half_units = 108.0;
uniform float mid = 0.0;
uniform float span = 0.5;
uniform float bite = 0.0;
uniform float strength = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// Ferns of ice: ridges between scattered points.
vec2 cells(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = 8.0; float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float d = length(o + vec2(hash(i + o), hash(i + o + 47.0)) - f);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return vec2(a, b);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	float a = abs(mod(atan(p.y, p.x) - mid + PI, TAU) - PI);
	vec2 big = cells(p * 0.075);
	vec2 small = cells(p * 0.2 + 9.0);
	float ridge = 1.0 - smoothstep(0.02, 0.14, big.y - big.x);
	float fine = 1.0 - smoothstep(0.02, 0.2, small.y - small.x);
	float past = (a - span) * 78.0;
	// Nothing over the window itself; thickest just past its edges.
	float creep = smoothstep(0.0, 3.0, past) * (1.0 - smoothstep(12.0, 30.0 + 34.0 * bite + 16.0 * big.x, past));
	float ring = smoothstep(62.0, 67.0, r) * (1.0 - smoothstep(100.0, 107.0, r));
	float rime = smoothstep(94.0 - 5.0 * bite, 106.0, r + 5.0 * (small.x - 0.5)) * (1.0 - smoothstep(106.5, 108.0, r)) * 0.8;
	float ice = max(creep * ring, rime * step(0.0, past));
	vec3 col = mix(vec3(0.62, 0.8, 0.88), vec3(0.97, 1.0, 1.0), max(ridge, fine * 0.7));
	COLOR = vec4(col, ice * (0.34 + 0.5 * max(ridge, fine * 0.6)) * (0.35 + 0.65 * bite) * strength);
}
