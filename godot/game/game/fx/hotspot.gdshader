shader_type canvas_item;
// A HOTSPOT, painted as the sea is (game/hotspot_patch.gd): a flat patch with
// a brushed edge and a broken line of strokes round it, never a glow. What is
// in it says what it is. kind 0, a shoal: pale water, fish breaking the top.
// 1, a trench: the bottom stepping down into the dark. 2, flotsam: a slick of
// still water (its planks are drawn over it). Units are world pixels.
uniform float half_px = 100.0;
uniform float radius = 90.0;
uniform int kind = 0;
uniform float tier = 1.0;
uniform float t = 0.0;
uniform float fade = 1.0;
uniform vec3 col = vec3(0.4, 0.8, 0.6);
// The chart's picture of it stands on no sea, so it brings its own.
uniform vec4 sea = vec4(0.0);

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

// Short strokes, each rising, lying a moment and going, more of them the
// higher `much` is.
float strokes(vec2 q, vec2 cell, float much, float quick, float off) {
	vec2 g = q / cell;
	vec2 id = floor(g);
	float h = hash(id + off);
	float clock = t * quick * (0.7 + 0.6 * h) + h * 9.0;
	float turn = floor(clock);
	float life = fract(clock);
	if (hash(id + vec2(turn, off * 3.0)) > much) { return 0.0; }
	vec2 at = (id + 0.5 + (vec2(hash(id + turn + 11.0), hash(id - turn + 23.0)) - 0.5) * vec2(0.4, 0.6)) * cell;
	vec2 d = q - at;
	float len = cell.x * (0.18 + 0.2 * hash(id + 5.0)) * smoothstep(0.0, 0.25, life);
	float x = d.x / max(len, 0.001);
	float w = cell.y * 0.13 * (1.0 - x * x) * (1.0 - smoothstep(0.55, 1.0, life));
	// Bowed a little, as a fish's back or a ripple's is.
	return abs(x) < 1.0 ? step(abs(d.y + x * x * cell.y * 0.16), w) : 0.0;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_px;
	float u = radius / 100.0;
	// q: a hundredth of its radius. b: the brush, the same size on every water.
	vec2 q = p / u;
	vec2 b = p / 4.6;
	float r = length(q);
	float n = noise(vec2(b.x / 19.0 + t * 0.05, b.y / 3.6)) * 0.6 + noise(vec2(b.x / 46.0, b.y / 13.0 - t * 0.04) + 9.0) * 0.4;
	float d = r + (n - 0.5) * 15.0;
	float strong = 0.75 + 0.125 * tier;
	vec4 c = vec4(sea.rgb, sea.a * step(d, 116.0));
	vec3 pale = mix(col, vec3(0.93, 0.98, 0.96), 0.55);
	if (kind == 1) {
		// Three ledges going down, a lit lip on each.
		vec3 deep = mix(col * 0.32, vec3(0.03, 0.05, 0.12), 0.45);
		for (int i = 0; i < 3; i++) {
			float e = 97.0 - float(i) * (25.0 - tier * 1.5);
			float dd = d + (noise(vec2(b.x / 15.0 + float(i) * 7.0, b.y / 4.0)) - 0.5) * 9.0;
			c = over(vec4(deep * (1.0 - 0.18 * float(i)), step(dd, e) * (0.24 + 0.05 * tier)), c);
			float lip = step(abs(dd - e), 3.0) * step(0.66, noise(vec2(b.x / 16.0 + t * 0.09, b.y / 2.2 + float(i) * 5.0)));
			c = over(vec4(mix(col, pale, 0.4), lip * 0.5), c);
		}
	} else {
		c = over(vec4(kind == 0 ? mix(col, vec3(0.7, 0.92, 0.9), 0.25) : vec3(0.55, 0.74, 0.74), step(d, 97.0) * (kind == 0 ? 0.17 : 0.13) * strong), c);
		c = over(vec4(kind == 0 ? mix(col, vec3(0.8, 0.95, 0.92), 0.45) : vec3(0.62, 0.8, 0.78), step(d + (n - 0.5) * 20.0, 64.0) * 0.1 * strong), c);
		float in_it = step(d, 88.0);
		if (kind == 0) {
			c = over(vec4(pale, strokes(b, vec2(20.0, 9.0), 0.16 + 0.17 * tier, 0.55 + 0.12 * tier, 3.0) * in_it * 0.85), c);
			c = over(vec4(pale, strokes(b + 7.0, vec2(13.0, 7.0), 0.06 + 0.13 * tier, 0.8 + 0.2 * tier, 41.0) * in_it * 0.6), c);
		} else {
			c = over(vec4(pale, strokes(b, vec2(34.0, 10.0), 0.3, 0.12, 3.0) * in_it * 0.3), c);
		}
	}
	// The edge: the sea's own short level strokes, gathered along it in its
	// color, with water between them. Never a line drawn round it.
	float band = 1.0 - smoothstep(10.0, 34.0, abs(r + (n - 0.5) * 7.0 - 95.0) * u);
	float lay = noise(vec2(b.x / 13.0 + t * 0.12, b.y / 2.9 + 31.0)) * 0.76 + noise(vec2(b.x / 5.0 - t * 0.08, b.y / 1.3)) * 0.24;
	float need = mix(0.95, 0.53 - 0.02 * tier, band);
	c = over(vec4(mix(col, pale, 0.35), step(need, lay) * step(0.02, band) * (0.38 + 0.1 * tier)), c);
	COLOR = vec4(c.rgb, c.a * fade);
}
