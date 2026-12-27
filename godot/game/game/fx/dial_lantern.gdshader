shader_type canvas_item;
// THE LANTERN (game/dial_tricks.gd): the deep closes over the dial, but for
// the warm light carried at the needle's point (a blackout has none: reach
// 0). A few slow motes drift in it.
uniform float half_units = 190.0;
uniform vec2 lamp = vec2(0.0, -78.0);
uniform float reach = 44.0;
uniform float dark = 0.0;
uniform float depth = 0.965;
uniform float t = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	// It closes in from the rim to the middle as it comes.
	float front = mix(150.0, -70.0, dark);
	float shade = smoothstep(front, front + 70.0, r) * (1.0 - smoothstep(122.0, half_units - 4.0, r));
	float flick = 1.0 + 0.03 * sin(t * 7.1) + 0.025 * sin(t * 11.3);
	float d = distance(p, lamp) / max(reach * flick, 0.001);
	float lit = 1.0 - smoothstep(0.45, 1.0, d);
	float halo = exp(-d * d * 1.1);
	vec3 col = mix(vec3(0.008, 0.02, 0.035), vec3(0.85, 0.52, 0.2), halo * 0.35 * (1.0 - lit * 0.4));
	float a = shade * mix(depth, 0.1, lit);
	// Motes: soft, few and slow.
	float m = 0.0;
	for (int i = 0; i < 9; i++) {
		float f = float(i);
		float ang = hash(vec2(f, 1.0)) * TAU + t * 0.05 * (hash(vec2(f, 2.0)) - 0.3);
		vec2 at = vec2(cos(ang), sin(ang)) * (25.0 + 75.0 * hash(vec2(f, 3.0))) + vec2(6.0 * sin(t * 0.5 + f), 8.0 * cos(t * 0.37 + f * 2.0));
		float g = exp(-pow(distance(p, at) / 4.5, 2.0));
		m += g * (0.25 + 0.2 * sin(t * 0.8 + f * 1.7));
	}
	col += vec3(0.2, 0.62, 0.62) * m * dark;
	COLOR = vec4(col, a);
}
