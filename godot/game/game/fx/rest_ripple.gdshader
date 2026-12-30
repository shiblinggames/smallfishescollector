shader_type canvas_item;
// THE WATER ROUND A HULL AT REST (game/rest_ripple.gd): slow ripples leaving
// her own outline on the water, so each is boat-shaped where it starts and
// rounder as it goes. Broad and bright on the near side, thin on the far one,
// a dark trough behind each crest; broken into strokes as the sea is painted.
// COLOR: this hull's own number, -, -, how far at rest.
// INSTANCE_CUSTOM: half her length and half her beam at the water, the way
// she points, the quad's margin round her (world px).
varying vec2 v_p;
varying vec2 v_w;
varying vec4 v_c;
varying vec2 v_hull;
varying float v_out;

const float GAP = 27.0;
const float SPEED = 9.0;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	v_hull = k.xy;
	v_out = k.w;
	// (From the corner itself: a mesh's own UVs run up the screen, not down.)
	v_p = VERTEX * 2.0 * (k.xy + k.w);
	float c = cos(k.z);
	float s = sin(k.z);
	v_w = vec2(v_p.x * c - v_p.y * s, v_p.x * s + v_p.y * c);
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

// How far from her outline: a lens, pointed at bow and stern.
float lens(vec2 p, vec2 h) {
	p = abs(p);
	float d = 0.5 * (h.x * h.x - h.y * h.y) / h.y;
	return (h.x * p.y < d * (p.x - h.x)) ? length(p - vec2(h.x, 0.0)) : length(p - vec2(0.0, -d)) - (d + h.y);
}

void fragment() {
	float own = v_c.r * 97.0;
	float d = lens(v_p, v_hull);
	float around = atan(v_w.y, v_w.x);
	// (Round the hull as a circle through the noise, so it has no seam.)
	vec2 turn = vec2(cos(around), sin(around));
	d += (noise(turn * 2.2 + vec2(own, TIME * 0.12)) - 0.5) * 7.0;
	// Near side 1, far side 0.
	float near = smoothstep(-0.75, 0.85, v_w.y / max(length(v_w), 0.001));
	float u = (d - TIME * SPEED) / GAP + own;
	float id = floor(u);
	float f = fract(u);
	// No two alike, and some hardly there.
	float big = mix(0.35, 1.0, hash(vec2(id, own)));
	float px = max(fwidth(d) / GAP, 0.004);
	float go = clamp(d / v_out, 0.0, 1.0);
	float wide = mix(0.035, 0.19, near) * mix(1.0, 0.5, go) * big;
	float gate = noise(turn * mix(2.4, 4.2, go) + vec2(id * 7.3, own + id * 3.1));
	float left = smoothstep(0.0, 0.24, gate - mix(0.14, 0.58, go) - 0.16 * (1.0 - near));
	wide *= left;
	float crest = (1.0 - smoothstep(wide - px, wide + px, abs(f - 0.6))) * left;
	float dark = smoothstep(0.6 - wide * 3.6, 0.6 - wide * 1.6, f) * (1.0 - smoothstep(0.6 - wide, 0.6 - wide * 0.4, f)) * left;
	float env = smoothstep(0.5, 6.0, d) * pow(1.0 - go, 1.3) * v_c.a;
	float a_crest = crest * env * mix(0.16, 0.62, near);
	float a_dark = dark * env * mix(0.08, 0.50, near) * (1.0 - crest);
	float a = max(a_crest, a_dark);
	COLOR = vec4(mix(vec3(0.03, 0.14, 0.19), vec3(0.50, 0.76, 0.79), step(a_dark, a_crest)), a);
}
