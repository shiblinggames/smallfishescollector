shader_type canvas_item;
// A MAELSTROM (game/maelstrom.gd), painted as the sea is (Kong, 2026-12-28):
// a funnel in the water seen from the angle everything on the chart is seen
// from. The plane is squashed by Chart.GROUND (0.58, a view some 35 degrees
// above the water), so a fall of 1 shows as SLANT further down the plane.
// Flat tones step down the wall, thin strokes wind in, torn foam at the lip.
const float SLANT = 1.405;
const float DEEP = 0.62;
uniform float u_turn = 0.0;
uniform float u_rouse = 0.0;
uniform float u_flip = 1.0;
uniform vec3 u_sea : source_color;
uniform vec3 u_mid : source_color;
uniform vec3 u_deep : source_color;
uniform vec3 u_foam : source_color;
uniform vec3 u_eye : source_color;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Noise that closes on itself round the bowl: x wraps every n cells.
float round_noise(vec2 p, float n) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, n);
	float x1 = mod(i.x + 1.0, n);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

// A drawn edge: hard, but never finer than a pixel.
float edge(float at, float v) {
	float w = max(fwidth(v) * 0.8, 0.004);
	return smoothstep(at - w, at + w, v);
}

// How far the water has dropped at radius r (the lip is at 1).
float drop_at(float r) {
	return DEEP * pow(max(0.0, 1.0 - r / 1.25), 2.7);
}

// The point on the funnel's water seen at p, a point of the flat sea: down the
// line of sight from there to the first water it meets. So the far wall lies
// open to view, and the near lip hides what is under it.
vec2 seen(vec2 p) {
	float a = 0.0;
	float b = 0.0;
	for (int i = 1; i <= 16; i++) {
		b = DEEP * float(i) / 16.0;
		if (b >= drop_at(length(p - vec2(0.0, b * SLANT)))) { break; }
		a = b;
	}
	for (int i = 0; i < 5; i++) {
		float m = (a + b) * 0.5;
		if (m >= drop_at(length(p - vec2(0.0, m * SLANT)))) { b = m; } else { a = m; }
	}
	return p - vec2(0.0, b * SLANT);
}

vec4 whirl(vec2 p, float flip, float turn, float rouse, vec3 c_sea, vec3 c_mid, vec3 c_deep, vec3 c_foam, vec3 c_eye) {
	vec2 q = seen(p);
	float r = max(length(q), 0.02);
	float lr = log(r);
	float ang = atan(q.y, q.x * flip) / 6.2831853 + 0.5;
	// Along an arm of the spiral nothing changes quickly; across it, it does.
	float arm = ang + lr * 0.62 + turn;
	float bris = round_noise(vec2(arm * 96.0, lr * 3.0), 96.0) - 0.5;
	bris *= smoothstep(0.08, 0.45, r);
	float broad = round_noise(vec2(arm * 9.0, lr * 1.7 + 3.0), 9.0);
	float thin = round_noise(vec2(arm * 26.0, lr * 2.6 + 11.0), 26.0);
	// The far wall catches the light, the near one is in its own shade.
	float side = -q.y / r * (1.0 - smoothstep(0.75, 1.15, r));
	float d = r + (bris * 0.10 + (broad - 0.5) * 0.16) * (0.35 + r) + side * 0.10;
	// Flat steps down the wall to the dark.
	vec3 col = c_sea;
	col = mix(col, c_mid, 1.0 - edge(0.8675, d));
	col = mix(col, c_deep, 1.0 - edge(0.6060, d));
	col = mix(col, c_deep * 0.58, 1.0 - edge(0.3845, d));
	col = mix(col, c_deep * 0.28, 1.0 - edge(0.2335, d));
	// One broad wash and thin strokes, winding in.
	float up = smoothstep(0.12, 0.8, r);
	float wash = edge(0.57, broad + bris * 0.16);
	float stroke = edge(0.73, thin + bris * 0.14);
	col = mix(col, col * 1.32, wash * 0.6);
	col = mix(col, mix(c_mid * 1.2, c_foam, up * 0.8), stroke * (0.38 + 0.42 * up) * (0.80 + 0.30 * side));
	// Torn foam where the sea goes over the lip.
	float lip = 1.0 - edge(0.014, abs(d - 0.97));
	float lip2 = 1.0 - edge(0.009, abs(d - 0.80));
	float torn = smoothstep(0.50 - rouse * 0.10, 0.58 - rouse * 0.10, thin + bris * 0.2);
	col = mix(col, c_foam, max(lip, lip2 * 0.7) * torn);
	// What light there is at the bottom.
	col = mix(col, c_eye * 0.42, 1.0 - edge(0.108, r));
	col = mix(col, c_eye, (1.0 - edge(0.058, r)) * (0.55 + 0.45 * rouse));
	// Past the lip the sea is itself again, but for strokes drawn toward it.
	float solid = 1.0 - edge(0.9100, d);
	float far = smoothstep(0.90, 1.55, r);
	float draw = smoothstep(0.60 + far * 0.24, 0.64 + far * 0.24, thin * 0.7 + broad * 0.3 + bris * 0.16);
	float a = max(max(solid, lip * torn), draw * 0.75 * (1.0 - smoothstep(1.25, 1.58, r)));
	return vec4(col, a);
}

void fragment() {
	// (A QuadMesh has its picture's foot at the top.)
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 3.2;
	COLOR = whirl(p, u_flip, u_turn, u_rouse, u_sea, u_mid, u_deep, u_foam, u_eye);
}
