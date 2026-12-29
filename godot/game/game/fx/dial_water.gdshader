shader_type canvas_item;
// THE WATER ROUND A TURNING DIAL (game/dial_tricks.gd): a pool behind the
// face, pulled into a whirlpool while the ring turns (swirl 1) or lapping
// while it rocks (swirl 0). Painted as the sea is: three flat tones, hard
// brushed edges, no smoke. Units are the dial's 220 box, from its centre.
uniform float half_units = 180.0;
uniform float rot = 0.0;
uniform float swirl = 1.0;
uniform float strength = 0.0;
uniform float t = 0.0;
uniform vec3 sea = vec3(0.13, 0.4, 0.47);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.9) * 0.15; }

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	// Turn the point back by the ring's turn, more the further in (the pull).
	float back = -(rot + swirl * (1.9 * log(max(r, 1.0) / 100.0) + t * 0.25));
	vec2 q = mat2(vec2(cos(back), sin(back)), vec2(-sin(back), cos(back))) * p;
	float a = atan(q.y, q.x);
	float n = fbm(q * 0.035 + 11.0);
	float outer = 130.0 + 9.0 * (n - 0.5) * 2.0;
	float pool = smoothstep(96.0, 104.0, r) * (1.0 - smoothstep(outer - 3.0, outer, r));
	// Turning: five long arms of foam. Rocking: rings lapping outward.
	float arms = sin(a * 5.0 + (n - 0.5) * 5.0) * 0.5 + 0.5;
	float laps = sin(r * 0.42 - t * 2.4 + (n - 0.5) * 6.0) * 0.5 + 0.5;
	float line = mix(laps, arms, swirl);
	float foam = smoothstep(0.86, 0.89, line - 0.35 * fbm(q * 0.09) + 0.12);
	float band = line * 0.7 + n * 0.5;
	vec3 col = mix(sea * 0.62, sea, smoothstep(0.42, 0.46, band));
	col = mix(col, sea * 1.45, smoothstep(0.76, 0.8, band));
	col = mix(col, vec3(0.86, 0.94, 0.93), foam * 0.85);
	COLOR = vec4(col, pool * 0.92 * strength);
}
