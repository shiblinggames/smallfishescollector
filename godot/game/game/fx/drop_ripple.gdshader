shader_type canvas_item;
// RINGS FROM ONE POINT ON THE WATER (game/drop_ripple.gd): a line going in, a
// nibble, a fish breaking the surface. A raised surface, not drawn rings (Kong,
// 2026-12-30: "too 2d, doesn't have the right depth effect/angle"): swells with
// a height, seen from the boat's own low angle, lit on their backs and in shade
// on the faces they turn to us.
// COLOR: its own number, -, -, its strength.
// INSTANCE_CUSTOM: how far it runs (world px), its age 0..1.
varying vec2 v_p;
varying vec4 v_c;
varying vec2 v_k;

void vertex() {
	v_k = INSTANCE_CUSTOM.xy;
	v_p = VERTEX * 2.3 * v_k.x;
	v_c = COLOR;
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

// How far the water is seen from the side: the boat is painted lower than the
// sea's own plane, and round her a flatter ring reads true.
const float FLAT = 0.70;

// THE WATER'S HEIGHT, r from where it broke: a dimple that springs back, and a
// train of swells running out from it, highest in the middle of the train.
float lift(float r, float grow, float age) {
	float run = grow * (0.10 + 0.90 * (1.0 - pow(1.0 - age, 1.8)));
	float len = grow * mix(0.27, 0.40, age);
	float back = (r - run) / len;
	float train = exp(-pow((back + 0.75) / 0.95, 2.0)) * smoothstep(0.55, 0.0, back);
	float h = cos(back * 6.2832) * train;
	float hole = exp(-pow(r / (grow * 0.15), 2.0)) * cos(age * 13.0) * exp(-age * 7.0);
	return h * pow(1.0 - age, 1.15) * smoothstep(0.0, 0.06, age) - hole * 0.8;
}

void fragment() {
	float own = v_c.r * 97.0;
	float grow = v_k.x;
	float age = v_k.y;
	vec2 g = vec2(v_p.x, v_p.y / FLAT);
	float tall = grow * 0.052;
	// A swell stands up the screen, so what is seen here is water a little
	// nearer than it would be flat: walk to it.
	vec2 q = g;
	float wob = (noise(normalize(g + 0.001) * 1.7 + vec2(own, age)) - 0.5) * 0.16;
	for (int i = 0; i < 6; i++) {
		q.y = mix(q.y, g.y + lift(length(q) * (1.0 + wob), grow, age) * tall, 0.7);
	}
	float r = length(q) * (1.0 + wob);
	float e = grow * 0.03;
	float h = lift(r, grow, age);
	float slope = (lift(r + e, grow, age) - lift(r - e, grow, age)) / (2.0 * e) * grow * 0.062;
	vec2 dir = q / max(length(q), 0.001);
	// Nearer swells stand bigger than those beyond.
	float near = smoothstep(-1.0, 1.0, dir.y);
	float size = mix(0.60, 1.0, near);
	// The light is behind and to the left: a swell's back catches it, the face
	// it turns to us is in shade.
	float lit = dot(dir * slope, normalize(vec2(0.45, 0.90))) * size;
	float bris = (noise(vec2(q.x * 0.035, q.y * 0.30) + own) - 0.5) * 0.10;
	float px = clamp(fwidth(lit), 0.02, 0.12);
	float back1 = smoothstep(0.13 - px, 0.13 + px, lit + bris);
	float back2 = smoothstep(0.40 - px, 0.40 + px, lit + bris);
	float face1 = smoothstep(0.10 - px, 0.10 + px, -lit + bris);
	float face2 = smoothstep(0.36 - px, 0.36 + px, -lit + bris);
	// The very top of a swell, a bright line on the near ones.
	float top = smoothstep(0.62, 0.80, h * size) * smoothstep(0.25, 0.75, near);
	vec3 col = vec3(0.03, 0.14, 0.19);
	float a = face1 * 0.34 + face2 * 0.26;
	vec3 up = mix(vec3(0.34, 0.58, 0.62), vec3(0.58, 0.80, 0.82), back2);
	float ua = back1 * 0.42 + back2 * 0.20;
	col = mix(col, up, step(a, ua));
	a = max(a, ua);
	col = mix(col, vec3(0.80, 0.93, 0.93), top);
	a = max(a, top * 0.72);
	COLOR = vec4(col, a * v_c.a * smoothstep(1.12, 0.95, r / grow));
}
