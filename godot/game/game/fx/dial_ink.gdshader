shader_type canvas_item;
// INK ON THE GLASS (game/dial_tricks.gd): blots thrown over part of the
// ring that run down it and thin away. blots: x, y, radius (220 box units).
uniform float half_units = 130.0;
uniform vec4 blots[14];
uniform float grow = 0.0;
uniform float run = 0.0;
uniform float thin = 0.0;
uniform float seed = 0.0;
uniform float strength = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	vec2 w = p + 5.0 * vec2(noise(p * 0.11 + seed) - 0.5, noise(p * 0.11 + seed + 31.0) - 0.5);
	float f = 0.0;
	for (int i = 0; i < 14; i++) {
		vec4 b = blots[i];
		if (b.z <= 0.0) { continue; }
		float rad = b.z * grow;
		vec2 d = w - b.xy;
		// It runs: under each blot, thin streaks of their own lengths.
		float lane = noise(vec2(p.x * 0.17 + seed * 3.0, seed));
		float len = run * pow(smoothstep(0.35, 0.95, lane), 1.6) * b.z * 3.4;
		d.y -= clamp(d.y, 0.0, len);
		f += (rad * rad) / (dot(d, d) + 1.0);
	}
	float body = smoothstep(0.92, 1.12, f);
	float rim = body * (1.0 - smoothstep(1.12, 1.9, f));
	float grain = noise(p * 0.06 + seed * 2.0) * 0.6 + noise(p * 0.17 + seed) * 0.4;
	float left = 1.0 - smoothstep(grain * 0.75, grain * 0.75 + 0.3, thin);
	vec3 col = mix(vec3(0.045, 0.04, 0.085), vec3(0.17, 0.15, 0.3), rim * 0.8);
	COLOR = vec4(col, body * left * 0.97 * strength);
}
