shader_type canvas_item;
// RINGS FROM ONE POINT ON THE WATER (game/drop_ripple.gd): a line going in, a
// nibble, a fish breaking the surface. The strokes of fx/rest_ripple.gdshader:
// broad and bright on the near side, thin on the far, a dark dip behind each.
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

void fragment() {
	float own = v_c.r * 97.0;
	float grow = v_k.x;
	float age = v_k.y;
	float r = length(v_p);
	vec2 turn = v_p / max(r, 0.001);
	float d = r + (noise(turn * 1.9 + vec2(own, age * 1.5)) - 0.5) * min(r * 0.18, grow * 0.10);
	float near = smoothstep(-0.75, 0.85, turn.y);
	float px = max(fwidth(r), 0.3);
	// The first ring leads; the ones after it start later and never catch it.
	float crest = 0.0;
	float dark = 0.0;
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float a = (age - n * 0.15) / (1.0 - n * 0.15);
		if (a <= 0.0) {
			continue;
		}
		float at = grow * (1.0 - n * 0.24) * (0.06 + 0.94 * (1.0 - pow(1.0 - a, 1.9)));
		float fade = min(a * 9.0, 1.0) * pow(1.0 - a, 1.25) * (1.0 - n * 0.24);
		float gate = noise(turn * mix(1.6, 3.4, a) + vec2(n * 7.3 + own, own + n * 3.1));
		float left = smoothstep(0.0, 0.24, gate - mix(0.02, 0.44, a) - 0.12 * (1.0 - near));
		float wide = (0.8 + grow * mix(0.012, 0.042, near)) * mix(1.0, 0.6, a) * left;
		float c = (1.0 - smoothstep(wide - px, wide + px, abs(d - at))) * left;
		float back = at - d;
		float k = smoothstep(wide * 0.3, wide, back) * (1.0 - smoothstep(wide * 1.7, wide * 3.6, back)) * left;
		crest = max(crest, c * fade);
		dark = max(dark, k * fade);
	}
	float a_crest = crest * mix(0.24, 0.78, near) * v_c.a;
	float a_dark = dark * (1.0 - crest) * mix(0.10, 0.55, near) * v_c.a;
	COLOR = vec4(mix(vec3(0.03, 0.14, 0.19), vec3(0.56, 0.80, 0.82), step(a_dark, a_crest)), max(a_crest, a_dark));
}
