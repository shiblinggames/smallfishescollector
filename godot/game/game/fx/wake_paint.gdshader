shader_type canvas_item;
// A HULL'S WAKE, painted as the sea is (game/wake_paint.gd): two arms of foam
// opening behind her, frayed by the bristles and breaking up as they age, a
// boil of white close under the stern, and the water between them turned a
// shade lighter. Hard edges, flat tones; it breaks apart, it never blurs.
// UV: how far along her track (hundreds of units, fixed to the water), and
// across it (-1 to 1). COLOR: age, force, turn (0.5 is straight), half-width.
varying vec4 v_at;

void vertex() {
	v_at = COLOR;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float age = v_at.r;
	float force = v_at.g;
	float turn = (v_at.b - 0.5) * 2.0;
	float w = v_at.a * 256.0;
	float x = UV.x * 100.0;
	float y = UV.y * w;
	float side = UV.y < 0.0 ? -1.0 : 1.0;
	// Never thinner than the screen can draw.
	float px = max(fwidth(y), 0.001);
	float off = side > 0.0 ? 0.0 : 71.0;
	float bris = noise(vec2(x / 26.0, y / 3.2 + off)) - 0.5;
	float slow = noise(vec2(x / 58.0 + off, 3.0));
	// The arms: thicker where she leans on the water in a turn.
	float lean = 1.0 + 1.5 * clamp(turn * side, 0.0, 1.0) - 0.4 * clamp(-turn * side, 0.0, 1.0);
	float thick = mix(7.0, 2.4, sqrt(age)) * (0.45 + 0.55 * force) * lean;
	thick = max(thick * (0.55 + 0.9 * slow), px * 0.7);
	float d = abs(abs(y) - w * 0.80 + bris * min(9.0, w * 0.3));
	float arm = 1.0 - smoothstep(thick - px * 0.6, thick + px * 0.6, d);
	float gaps = age * 1.25 - 0.22;
	float left = noise(vec2(x / 34.0 + off * 2.0, 9.0)) * 0.7 + (bris + 0.5) * 0.3;
	arm *= smoothstep(gaps, gaps + 0.05, left);
	// A second, finer line outside the first as it opens.
	float d2 = abs(abs(y) - w * 0.96 + bris * 5.0);
	float fine = (1.0 - smoothstep(px * 0.5 + 0.8, px * 1.1 + 0.8, d2)) * smoothstep(0.55, 0.60, left) * step(0.10, age) * (1.0 - smoothstep(0.5, 0.75, age));
	// The boil under her stern.
	float boil_w = mix(9.0, 24.0, sqrt(age)) * (0.5 + 0.5 * force);
	float n = noise(vec2(x / 15.0, y / 5.5)) * 0.65 + noise(vec2(x / 40.0, y / 9.0 + 40.0)) * 0.35;
	float need = 0.30 + age * 1.15 + 0.25 * smoothstep(boil_w * 0.4, boil_w, abs(y)) + (1.0 - force) * 0.25;
	float boil = smoothstep(need, need + 0.04, n) * step(abs(y), boil_w * 1.3);
	// Water she has turned over.
	float inner = (1.0 - smoothstep(w * 0.80 - px, w * 0.80, abs(y) + bris * 7.0)) * step(age * 1.5 - 0.15, noise(vec2(x / 62.0, y / 15.0 + 20.0)) * 0.75 + (bris + 0.5) * 0.25);
	float a = inner * 0.13 * (0.4 + 0.6 * force);
	a = max(a, fine * 0.40);
	a = max(a, boil * 0.62);
	a = max(a, arm * mix(0.76, 0.5, age));
	COLOR = vec4(0.87, 0.95, 0.92, a);
}
