shader_type canvas_item;
render_mode unshaded;
// THE WORLD CHART'S SHEET AND SEA (game/world_map.gd), PAINTED FLAT (Kong,
// 2026-12-28: the chart to match the rest of the new art; the old one was a
// grainy watercolour). Clean cream paper; each water one flat tone of the sea's
// own colour, a step deeper the further out, its edge brushed; a few long thin
// brush strokes for waves; an inked outline round it all with a second, lighter
// line outside it, as a mapmaker draws a coast. No grain, no blur, no vignette.

uniform vec2 u_center = vec2(0.0, 9000.0);
uniform float u_scale = 0.03;
uniform vec2 u_res = vec2(1600.0, 900.0);
uniform float u_dark = 0.0;
uniform float u_outer = 22600.0;
// The waters' edges (widened with the sea), the reef and its arch, and the
// anchorage beyond it (game/north.gd).
uniform vec4 u_bands_a = vec4(1400.0, 3800.0, 6900.0, 10900.0);
uniform vec2 u_bands_b = vec2(16000.0, 22600.0);
uniform float u_wall = -1500.0;
uniform vec2 u_gate = vec2(-900.0, 430.0);
// HOME, one circle on the reef (x, y, radius): the anchorage its top half, the
// Mainland's home water its bottom half.
uniform vec3 u_anchor = vec3(0.0, -1500.0, 5100.0);
#include "res://game/fx/reef_line.gdshaderinc"
const vec3 PAPER = vec3(0.91, 0.855, 0.73);
const vec3 INK = vec3(0.16, 0.21, 0.24);
const vec3 ROCK = vec3(0.60, 0.56, 0.50);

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

float band(int i) {
	if (i < 4) return u_bands_a[i];
	return u_bands_b[i - 4];
}

// One flat tone for each water, harbour to the Ancient Deep.
vec3 tone(int i) {
	if (i <= 0) return vec3(0.52, 0.74, 0.70);
	if (i == 1) return vec3(0.40, 0.65, 0.66);
	if (i == 2) return vec3(0.29, 0.54, 0.59);
	if (i == 3) return vec3(0.21, 0.43, 0.51);
	if (i == 4) return vec3(0.16, 0.33, 0.43);
	return vec3(0.13, 0.25, 0.35);
}

// Thin waves, the brush dragged nearly level; kept about one size on the
// screen, two sets crossing over as the chart is zoomed.
float strokes(vec2 w, float k) {
	vec2 p = w * k;
	p = vec2(p.x * 0.978 + p.y * 0.208, p.y * 0.978 - p.x * 0.208);
	float here = smoothstep(0.55, 0.70, vnoise(p * vec2(0.006, 0.010) + 11.0));
	float line = vnoise(p * vec2(0.022, 0.21));
	return smoothstep(0.76, 0.81, line) * here;
}

void fragment() {
	vec2 px = (UV - 0.5) * u_res;
	vec2 w = u_center + px / u_scale;
	float aa = 1.0 / u_scale;
	float r = length(w);
	float north = length(w - u_anchor.xy);
	// The hand's wobble: slow for the shape, quick for the bristles.
	float wob = (wash3(w * 0.0006) - 0.5) * 340.0;
	float fray = (vnoise(px * vec2(0.05, 0.35)) - 0.5) * 3.0 * aa;

	vec3 col = PAPER * (0.985 + 0.03 * smoothstep(0.47, 0.53, wash3(w * vec2(0.00010, 0.00042) + 4.0)));

	// ONE CIRCLE (Kong, 2026-10-02), cut through by the reef: the fishing sea
	// south of it, the anchorage and the campaign's water north.
	float line_y = reef_y(w.x, u_wall);
	bool south = w.y > line_y;
	float wall_r = edge_r(w - u_anchor.xy, u_anchor.z);
	float cut_r = sqrt(max(u_outer * u_outer - u_wall * u_wall, 0.0));
	float north_r = length(w - vec2(0.0, u_wall));
	float rim = (south ? r - u_outer : north_r - cut_r) + wob * 0.5;
	float sea_in = 1.0 - smoothstep(-0.7 * aa, 0.7 * aa, rim);
	if (sea_in > 0.0) {
		vec3 sea = tone(0);
		if (south) {
			// Home takes in the Shallows; the bands begin past it.
			sea = tone(2);
			for (int i = 2; i < 5; i++) {
				sea = mix(sea, tone(i + 1), smoothstep(-0.7 * aa, 0.7 * aa, r + wob + fray - band(i)));
			}
			sea = mix(sea, tone(0), 1.0 - smoothstep(-0.7 * aa, 0.7 * aa, north - u_anchor.z));
		} else {
			// Colder and greyer beyond the reef, the anchorage lighter.
			sea = mix(vec3(0.24, 0.38, 0.43), vec3(0.19, 0.31, 0.37), smoothstep(-0.7 * aa, 0.7 * aa, north_r + wob * 1.6 + fray - cut_r * 0.62));
			sea = mix(sea, tone(0), 1.0 - smoothstep(-0.7 * aa, 0.7 * aa, north - wall_r));
		}
		// A broad wash, one shade either way, and the waves.
		sea *= 0.975 + 0.05 * smoothstep(0.47, 0.53, wash3(w * vec2(0.00016, 0.0006) + 9.0));
		float lod = log2(u_scale / 0.02);
		float k0 = 0.02 * exp2(floor(lod));
		float st = mix(strokes(w, k0), strokes(w, k0 * 2.0), smoothstep(0.25, 0.75, fract(lod)));
		sea = mix(sea, mix(sea, vec3(0.80, 0.90, 0.86), 0.34), st);
		col = mix(col, sea, sea_in);
	}
	// The outline, and its echo on the paper.
	float edge = abs(rim) * u_scale;
	float press = 0.75 + 0.7 * vnoise(w * 0.0011);
	col = mix(col, INK, (1.0 - smoothstep(press, press + 1.0, edge)) * 0.8);
	float echo = abs(rim * u_scale - 7.0);
	col = mix(col, INK, (1.0 - smoothstep(0.3, 1.2, echo)) * 0.26 * step(0.35, vnoise(w * 0.0009 + 3.0)));

	// Home's lower rim, inked: open water, no wall.
	if (south) {
		float low = abs(north - u_anchor.z) * u_scale;
		col = mix(col, INK, (1.0 - smoothstep(press * 0.7, press * 0.7 + 1.0, low)) * 0.55);
	}

	// THE REEF: a wall of pale rock, lit above and dark at its foot, broken at
	// the arch. The anchorage's own wall the same, broken at the Sea Gate.
	float thick = clamp(70.0 * u_scale, 2.2, 9.0);
	float jag = (vnoise(w * 0.0045) - 0.5) * thick * 1.3;
	// (As broad as the rock is there, and no hair line.)
	float reef_thick = clamp((reef_half(w.x) + 40.0) * 1.3 * u_scale, 1.6, 40.0);
	float reef = (w.y - line_y) * u_scale + jag * 0.5;
	float open_arch = 1.0 - smoothstep(u_gate.y - 0.5 * aa, u_gate.y + 0.5 * aa, abs(w.x - u_gate.x));
	float span = 1.0 - smoothstep(cut_r - aa, cut_r + aa, abs(w.x));
	float ring = (north - wall_r) * u_scale + jag * 0.5;
	float open_gate = 1.0 - smoothstep(620.0, 660.0, length(w - (u_anchor.xy - vec2(0.0, u_anchor.z))));
	float a_reef = (1.0 - smoothstep(reef_thick * 0.5, reef_thick * 0.5 + 1.0, abs(reef))) * (1.0 - open_arch) * span * sea_in;
	float a_ring = (1.0 - smoothstep(thick * 0.4, thick * 0.4 + 1.0, abs(ring))) * (1.0 - open_gate) * (south ? 0.0 : 1.0);
	float a_rock = max(a_reef, a_ring);
	float shade = a_reef >= a_ring ? step(0.0, reef) : step(0.0, -ring);
	col = mix(col, mix(ROCK, ROCK * 0.62, shade), a_rock);

	// At night, by lamplight.
	col = mix(col, col * vec3(0.60, 0.56, 0.56), u_dark * 0.55);
	COLOR = vec4(col, 1.0);
}
