shader_type canvas_item;
render_mode unshaded;
// THE CHART'S CLOUD (game/world_map.gd): water not yet sailed lies under the
// same heaped cloud as at sea: flat puffs with lit tops, one in front of the
// other. A puff is there while the water under its middle is unsailed (the
// captain's real fog grid, stamped soft at four times its resolution), so a
// sailed stretch opens puff by puff, with a scalloped edge.

uniform sampler2D u_fog : filter_linear, repeat_disable;
uniform vec2 u_center = vec2(0.0, 9000.0);
uniform float u_scale = 0.03;
uniform vec2 u_res = vec2(1600.0, 900.0);
uniform vec2 u_origin = vec2(-22600.0, -1500.0);
uniform vec2 u_span = vec2(45500.0, 24500.0);
uniform float u_dark = 0.0;
uniform float u_outer = 22600.0;
uniform float u_wall = -1500.0;
// 0: the fishing sea's cloud (south of the seam). 1: the campaign's, north of
// it, over its own grid (its edge cells carried on out to the sea's rim).
uniform int u_side = 0;
// HOME (x, y, radius): only a thin veil lies on what is unsailed of it, so the
// whole of its circle always reads.
uniform vec3 u_home = vec3(0.0, -1500.0, 5100.0);
#include "res://game/fx/seam_line.gdshaderinc"
const float CELL = 1500.0;
// About how wide a puff stands on the screen when the chart is drawn far out.
const float PUFF_PX = 95.0;
const vec3 LIT = vec3(0.80, 0.85, 0.82);
const vec3 SHADE = vec3(0.65, 0.73, 0.73);
const vec3 LOW = vec3(0.56, 0.65, 0.67);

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

float wash3(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.0) * 0.29 + vnoise(p * 4.3 + 7.0) * 0.16;
}

// How far inside the sea's brushed rim (fx/chart_paper.gdshader's own wobble).
float inside(vec2 c) {
	float wob = (wash3(c * 0.0006) - 0.5) * 170.0;
	if (u_side == 1) {
		return sqrt(max(u_outer * u_outer - u_wall * u_wall, 0.0)) - length(c - vec2(0.0, u_wall)) - wob;
	}
	return u_outer - length(c) - wob;
}

// How far onto this cloud's own side of the seam's straight line a point is.
// Puffs are told by their middles, so where one side is clear the other's
// cloud ends in round tops and never a ruled edge.
float own(vec2 c) {
	return u_side == 1 ? u_wall - c.y : c.y - u_wall;
}

float sailed(vec2 c) {
	return texture(u_fog, clamp((c - u_origin) / u_span, vec2(0.004), vec2(0.996))).r;
}

// One heap of puffs, `cell` world px apart, back to front.
vec4 heap(vec2 w, float cell, float aa) {
	// The rows are closer together than the puffs are wide, so each stands
	// before the one behind it.
	vec2 grid = vec2(cell, cell * 0.62);
	vec2 g = floor(w / grid);
	vec4 o = vec4(0.0);
	float k = CELL / cell;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 id = g + vec2(float(i), float(j));
			float a = hash(id + 0.5);
			float b = hash(id + 17.3);
			vec2 c = (id + vec2(0.5) + (vec2(a, b) - 0.5) * 0.7) * grid;
			float rad = cell * (0.62 + 0.42 * hash(id + 41.7));
			vec2 q = (w - c) / vec2(rad, rad * 0.78);
			// A brushed edge.
			float d = length(q) + (vnoise(w * vec2(0.0022, 0.0075) * k) - 0.5) * 0.07;
			if (d > 1.05 || own(c) < 0.0 || sailed(c) > 0.42) continue;
			float in_a = 1.0 - smoothstep(1.0 - aa / rad, 1.0 + aa / rad, d);
			float bristle = (vnoise(w * vec2(0.0016, 0.012) * k + id) - 0.5) * 0.34;
			float up = -q.y + bristle - abs(q.x) * 0.12;
			vec3 col = mix(LOW, SHADE, smoothstep(-0.42, -0.36, up));
			col = mix(col, LIT, smoothstep(0.16, 0.22, up));
			o.rgb = mix(o.a > 0.0 ? o.rgb : col, col, in_a);
			o.a = max(o.a, in_a);
		}
	}
	return o;
}

void fragment() {
	vec2 px = (UV - 0.5) * u_res;
	vec2 w = u_center + px / u_scale;
	float aa = 0.8 / u_scale;
	bool mine = own(w) > -5000.0;
	COLOR = vec4(0.0);
	float rim = inside(w);
	if (mine && rim > 0.0) {
		// Bigger puffs the further out the chart is drawn, so a few heaps are
		// seen and never a crowd; one size gives way to the next as it zooms.
		float lod = max(log2(PUFF_PX / (CELL * u_scale)), 0.0);
		float turn = smoothstep(0.35, 0.65, fract(lod));
		float cell = CELL * exp2(floor(lod));
		vec4 o = heap(w, cell, aa);
		if (turn > 0.0) {
			o = mix(o, heap(w, cell * 2.0, aa), turn);
		}
		// Water she has truly sailed is never under a big puff's skirt.
		float s = sailed(w) + (vnoise(w * 0.0016) - 0.5) * 0.2;
		// And water she has not shows no gap between the heaps.
		float under = (1.0 - smoothstep(0.24, 0.28, s)) * step(cell * 0.5, own(w));
		o = vec4(mix(LOW, o.rgb, o.a), max(o.a, under));
		o.a *= 1.0 - smoothstep(0.62, 0.66, s);
		o.a *= smoothstep(1.5 / u_scale, 2.7 / u_scale, rim);
		o.a *= mix(0.3, 1.0, smoothstep(-0.7 / u_scale, 0.7 / u_scale, length(w - u_home.xy) - (w.y < u_wall ? edge_r(w - u_home.xy, u_home.z) : u_home.z)));
		o.rgb = mix(o.rgb, o.rgb * vec3(0.56, 0.58, 0.64), u_dark * 0.55);
		COLOR = o;
	}
}
