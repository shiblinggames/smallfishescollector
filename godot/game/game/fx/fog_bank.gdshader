shader_type canvas_item;
// THE CLOUD OVER UNSAILED WATER (game/exp_fog.gd), painted (Kong, 2026-12-28).
uniform sampler2D u_cover : filter_linear, repeat_disable;
uniform vec2 u_span;
uniform float u_time;
uniform float u_dark;
// THE BANK ROUND THE ANCHORAGE while no crew is seated (0 parted, 1 lying),
// and where the quad starts on the sea.
uniform float u_shut = 0.0;
uniform vec2 u_from;
uniform vec3 u_home = vec3(0.0, -1500.0, 5100.0);
#include "res://game/fx/seam_line.gdshaderinc"
const float CELL = 520.0;

varying vec2 v_w;

void vertex() {
	v_w = VERTEX;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float cover(vec2 w) {
	float c = w.y < u_span.y ? texture(u_cover, w / u_span).r : 0.0;
	if (u_shut > 0.0) {
		vec2 p = w + u_from;
		vec2 d = p - u_home.xy;
		float out_by = length(d) - edge_r(d, u_home.z);
		float lie = smoothstep(-60.0, 620.0, out_by + (vnoise(p * 0.0021) - 0.5) * 420.0);
		lie *= 1.0 - smoothstep(-620.0, -200.0, p.y - seam_y(p.x, u_home.y));
		// It parts from the near edge out.
		c = max(c, lie * smoothstep(0.0, 1.0, u_shut * 2.2 - 1.2 + min(out_by, 6000.0) / 5000.0));
	}
	return c;
}

// THE BANK, heaped in rows: every puff a round, the nearer (lower on the
// screen) laid over the one behind, so what shows is a scallop of lit tops.
// A puff is as big as the cover at its own centre lets it be, so the bank
// lifts puff by puff and its edge stays a drawn one.
const vec3 LIT = vec3(0.690, 0.750, 0.755);
const vec3 MID = vec3(0.600, 0.675, 0.695);
const vec3 LOW = vec3(0.505, 0.595, 0.630);

// Lit along its round top, falling away in two washes.
vec3 puff(vec4 b, float bris) {
	float l = -b.y - b.x * 0.25 + bris * 0.22;
	return mix(mix(LOW, MID, smoothstep(-0.18, 0.06, l)), LIT, smoothstep(0.40, 0.52, l));
}

vec4 lay(vec4 under, vec3 c, float a) {
	float o = a + under.a * (1.0 - a);
	return vec4(o > 0.0 ? (c * a + under.rgb * under.a * (1.0 - a)) / o : c, o);
}

vec4 fog(vec2 w, float t) {
	// The brush: the same slant as the sea's.
	vec2 st = vec2(dot(w, vec2(0.978, 0.208)), dot(w, vec2(-0.208, 0.978)));
	float bris = vnoise(st * vec2(0.008, 0.10)) - 0.5;
	vec2 wq = w + (vec2(vnoise(w * 0.012), vnoise(w * 0.012 + 31.0)) - 0.5) * 22.0;
	vec2 g = wq / CELL;
	vec2 gi = floor(g);
	float front = -1e6;
	float back = -1e6;
	vec4 best = vec4(0.0);
	vec4 behind = vec4(0.0);
	float px = max(fwidth(g.x), 0.0001) * 1.2;
	for (int y = -2; y <= 2; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = gi + vec2(float(x), float(y));
			float h1 = hash(id);
			float h2 = hash(id + 57.3);
			vec2 at = id + 0.5 + (vec2(h1, h2) - 0.5) * vec2(0.70, 0.60);
			at += vec2(sin(t * 0.13 + h1 * 40.0), cos(t * 0.11 + h2 * 40.0)) * 0.05;
			float rad = (0.58 + 0.42 * hash(id + 19.1)) * smoothstep(0.10, 0.75, cover(at * CELL));
			vec2 o = (g - at) * vec2(0.88, 0.80);
			float in_by = rad - length(o);
			if (rad > 0.05 && in_by > 0.0) {
				vec4 it = vec4(o / rad, h1, min(1.0, in_by / px) * smoothstep(0.14, 0.30, rad));
				if (at.y > front) {
					back = front;
					behind = best;
					front = at.y;
					best = it;
				} else if (at.y > back) {
					back = at.y;
					behind = it;
				}
			}
		}
	}
	// Under the puffs, where the bank is thick, there is always more of it.
	float base = smoothstep(0.93, 0.95, cover(w));
	vec4 col = vec4(LOW, base);
	if (back > -1e5) { col = lay(col, puff(behind, bris), behind.w); }
	if (front > -1e5) { col = lay(col, puff(best, bris), best.w); }
	return col;
}

void fragment() {
	vec4 c = fog(v_w, u_time);
	// The world's night CanvasModulate dims this once already: only a slight
	// cool shift here, never a second darkening.
	c.rgb = mix(c.rgb, c.rgb * vec3(0.85, 0.92, 1.0), u_dark * 0.4);
	COLOR = c;
}
