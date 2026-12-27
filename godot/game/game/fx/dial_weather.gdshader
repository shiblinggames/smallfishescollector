shader_type canvas_item;
// WEATHER ON THE GLASS (game/dial_tricks.gd): beads of rain that gather and
// run, fog at the rim, a storm's lightning on the face. Clear glass between:
// the zones and the needle are never hidden. rain, fog, flash 0 to 1.
uniform float half_units = 112.0;
uniform float rain = 0.0;
uniform float fog = 0.0;
uniform float flash = 0.0;
uniform float t = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec4 over(vec4 top, vec4 under) {
	float a = top.a + under.a * (1.0 - top.a);
	return vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / max(a, 0.0001), a);
}
// A bead: a dark foot, a lit head, a small bright point.
vec4 bead(vec2 d, float s) {
	float r = length(d) / s;
	float body = 1.0 - smoothstep(0.8, 1.0, r);
	float up = clamp(-d.y / s * 0.5 + 0.5, 0.0, 1.0);
	float spot = 1.0 - smoothstep(0.1, 0.32, distance(d / s, vec2(-0.3, -0.38)));
	float rim = smoothstep(0.5, 1.0, r);
	return vec4(mix(mix(vec3(0.75, 0.88, 0.92), vec3(0.1, 0.22, 0.28), up * rim), vec3(1.0), spot), body * max(0.16 + 0.42 * rim, spot * 0.95));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	float glass = 1.0 - smoothstep(103.0, 106.0, r);
	vec4 c = vec4(0.88, 0.94, 1.0, flash * 0.28);
	// Beads that come and go where they land.
	vec2 g = p / 15.0;
	vec2 id = floor(g);
	float h = hash(id + 3.0);
	float life = fract(t * (0.1 + 0.08 * h) + h * 7.0);
	vec2 at = (id + 0.5 + (vec2(hash(id + 11.0), hash(id + 23.0)) - 0.5) * 0.55) * 15.0;
	if (h < rain * 0.62) {
		c = over(bead(p - at, (1.4 + 2.6 * hash(id + 31.0)) * smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.85, 1.0, life))+ 0.001), c);
	}
	// Runs: one a lane, waiting, then sliding with a wet track behind.
	float lane = floor(p.x / 26.0);
	float lh = hash(vec2(lane, 5.0));
	float clock = t * (0.13 + 0.07 * lh) + lh * 9.0;
	float turn = floor(clock);
	if (hash(vec2(lane, turn)) < rain * 0.75) {
		float u = fract(clock);
		float y = mix(-112.0, 122.0, pow(u, 1.7)) + 4.0 * sin(u * 24.0);
		float x = (lane + 0.3 + 0.4 * hash(vec2(turn, lane))) * 26.0;
		x += 3.0 * (noise(vec2(p.y * 0.06, lane + turn)) - 0.5);
		float above = y - p.y;
		float track = (1.0 - smoothstep(0.7, 1.7, abs(p.x - x))) * step(0.0, above) * (1.0 - smoothstep(10.0, 60.0, above));
		c = over(vec4(0.85, 0.94, 0.97, track * 0.35), c);
		c = over(bead(vec2(p.x - x, (p.y - y) * 0.8), 3.4), c);
	}
	float n = noise(p * 0.04 + t * vec2(0.12, 0.05)) * 0.6 + noise(p * 0.1 - t * 0.09) * 0.4;
	float mist = smoothstep(80.0, 106.0, r + (n - 0.5) * 34.0) * 0.72 * fog;
	c = over(vec4(0.86, 0.9, 0.91, mist), c);
	COLOR = vec4(c.rgb, c.a * glass);
}
