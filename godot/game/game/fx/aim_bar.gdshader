shader_type canvas_item;
render_mode unshaded;
// THE AIM BAR (Godot over the web, 2026-10-04): flat, in the game's own clean
// UI (Kong: "more flat looking to still match our overall aesthetic"; earlier,
// not the fishing dial's look). A dark lacquer slip cut on the slant round
// a darker track; the bands solid and flat (a muted amber graze, the
// hit green, the crit a solid gold seam), the one under the needle at full
// strength and the rest held back; plain range ticks; a lock flashes the band
// it hit. No bevels, no gloss, no glow. game/aim_bar.gd draws the needle, the
// words and what the enemy does to the bar on top.

uniform vec2 u_size = vec2(720.0, 130.0);
uniform vec4 u_track = vec4(30.0, 22.0, 660.0, 40.0);
uniform float u_zone = 0.5;
uniform float u_hit = 0.06;
uniform float u_graze = 0.1;
uniform float u_crit_c = 0.5;
uniform float u_crit = 0.02;
uniform int u_lit = 0;          // 0 none, 1 graze, 2 hit, 3 crit
uniform float u_burst = 0.0;
uniform vec3 u_burst_col = vec3(1.0, 0.85, 0.4);
uniform float u_burst_x = 0.5;
uniform float u_needle = 0.5;

// The bands' colours come from AimBar.LIT_COL (one palette for the bands, the
// needle, the embers and the result word); these defaults mirror it.
uniform vec3 u_graze_col = vec3(0.92, 0.7, 0.38);
uniform vec3 u_hit_col = vec3(0.498, 0.839, 0.627);
uniform vec3 u_crit_col = vec3(0.961, 0.812, 0.416);

// WHOSE FIGHT IT IS (Kong, 2026-12-29: the fishing dial's faces, for fights):
// the card, the track and the ink, and what the card is made of (AimBar.FACES).
uniform vec3 u_card = vec3(0.12, 0.1, 0.085);
uniform vec3 u_under = vec3(0.07, 0.06, 0.055);
uniform vec3 u_ink = vec3(0.9, 0.86, 0.76);
uniform int u_kind = 0;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

float line_at(float d, float w) {
	return 1.0 - smoothstep(w, w + 1.0, abs(d));
}

// What the card is made of, in flat strokes: how much ink there is at p.
float made_of(vec2 p) {
	if (u_kind == 1) {
		// Deck planks: seams, their butts, and a little grain.
		float row = floor(p.y / 13.0);
		float seam = line_at(mod(p.y, 13.0) - 6.5, 0.5);
		float butt = line_at(mod(p.x + rnd(vec2(row, 3.0)) * 190.0, 190.0) - 95.0, 0.6);
		return max(max(seam, butt) * 0.5, step(0.72, grain(vec2(p.x * 0.03, p.y * 0.6))) * 0.12);
	}
	if (u_kind == 2) {
		// Barnacles: rings of all sizes, crowded together.
		float ink = 0.0;
		vec2 c = floor(p / 19.0);
		for (int a = -1; a <= 1; a++) {
			for (int b = -1; b <= 1; b++) {
				vec2 k = c + vec2(float(a), float(b));
				vec2 at = (k + 0.2 + 0.6 * vec2(rnd(k), rnd(k + 7.3))) * 19.0;
				float r = 3.0 + 5.5 * rnd(k + 2.1);
				float d = length(p - at);
				ink = max(ink, max(line_at(d - r, 0.7) * 0.5, (1.0 - smoothstep(r * 0.3, r * 0.3 + 1.0, d)) * 0.4));
			}
		}
		return ink;
	}
	if (u_kind == 3) {
		// A sea chart: its grid, and a course pricked across it.
		float g = max(line_at(mod(p.x, 44.0) - 22.0, 0.4), line_at(mod(p.y, 22.0) - 11.0, 0.4)) * 0.3;
		float way = line_at(p.y - (45.0 + 24.0 * sin(p.x * 0.011)), 0.9) * step(0.45, fract(p.x / 15.0)) * 0.7;
		return max(g, way);
	}
	if (u_kind == 4) {
		// The Gullet: ribs, leaning.
		float x = p.x + 0.012 * (p.y - 42.0) * (p.y - 42.0);
		return (1.0 - smoothstep(3.5, 5.0, abs(mod(x, 34.0) - 17.0))) * 0.24;
	}
	if (u_kind == 5) {
		// The Coffers: coins laid like scales.
		float row = floor(p.y / 11.0);
		vec2 q = vec2(mod(p.x + mod(row, 2.0) * 11.0, 22.0) - 11.0, mod(p.y, 11.0));
		return line_at(length(q) - 10.5, 0.6) * 0.42;
	}
	if (u_kind == 6) {
		// A ledger: ruled lines, two of them for the sums.
		float r = line_at(mod(p.y, 11.0) - 5.5, 0.4) * 0.34;
		return max(r, max(line_at(mod(p.x, 150.0) - 40.0, 0.5), line_at(mod(p.x, 150.0) - 44.0, 0.5)) * 0.5);
	}
	if (u_kind == 7) {
		// Mangrove roots, crossing.
		float a = line_at(sin(p.x * 0.05 + p.y * 0.035) * 9.0 + mod(p.y + p.x * 0.10, 26.0) - 13.0, 1.4);
		float b = line_at(sin(p.x * 0.034 + 2.0) * 12.0 + mod(p.y - p.x * 0.16, 34.0) - 17.0, 0.9);
		return max(a * 0.34, b * 0.26);
	}
	if (u_kind == 8) {
		// The Don's pinstripe.
		return line_at(mod(p.x + p.y * 0.16, 13.0) - 6.5, 0.35) * 0.4;
	}
	if (u_kind == 9) {
		// Far down: light wavering through the water.
		float w = sin(p.x * 0.05 + sin(p.y * 0.09 + TIME * 0.5) * 1.6 + TIME * 0.35) + sin(p.x * 0.031 - p.y * 0.06 - TIME * 0.3);
		return smoothstep(1.25, 1.55, w) * 0.3;
	}
	return 0.0;
}

float sd_box(vec2 p, vec2 c, vec2 b, float r) {
	vec2 q = abs(p - c) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * u_size;
	vec2 tc = u_track.xy + u_track.zw * 0.5;
	vec2 th = u_track.zw * 0.5;
	float d_track = sd_box(p, tc, th, 0.0);
	// The panel is a slip cut on the slant, as the plates and the menus are.
	vec2 ps = p + vec2((p.y - tc.y) * 0.16, (p.x - tc.x) * 0.004);
	float d_body = sd_box(ps, tc, th + vec2(18.0, 12.0), 0.0);
	vec4 col = vec4(0.0);

	// THE PANEL: flat lacquer, no edge.
	if (d_body < 0.5) {
		vec3 c = mix(u_card, u_ink, made_of(ps) * 0.8);
		// Ticks at the card's edges, as round the fishing dial's face.
		float tick = line_at((fract(((p.x - u_track.x) / u_track.z) * 24.0 + 0.5) - 0.5) * u_track.z / 24.0, 0.4);
		float off = abs(p.y - tc.y) - th.y;
		c = mix(c, u_ink, tick * step(2.5, off) * step(off, 7.5) * step(abs(p.x - tc.x), th.x + 1.0) * 0.75);
		col = vec4(c, 0.96 * (1.0 - smoothstep(-0.5, 0.5, d_body)));
	}

	// The crit seam stands proud of the track, top and bottom.
	{
		float px_u0 = u_track.z;
		float dc0 = abs((p.x - u_track.x) / px_u0 - u_crit_c) * px_u0;
		float cw0 = max(1.6, u_crit * px_u0);
		float over = abs(p.y - tc.y) - th.y;
		if (dc0 < cw0 && over > 0.0 && over < 6.0) {
			col = vec4(u_crit_col, (1.0 - smoothstep(cw0 - 1.2, cw0, dc0)) * 0.95);
		}
	}
	// THE TRACK: flat and dark, the bands solid on it.
	if (d_track < 0.5) {
		float u = (p.x - u_track.x) / u_track.z;
		float px_u = u_track.z;
		vec3 c = mix(u_under, u_ink, made_of(ps) * 0.14);
		// Plain range ticks along its foot.
		float maj = abs(fract(u * 12.0 + 0.5) - 0.5) * px_u / 12.0;
		float foot = step(tc.y + th.y * 0.45, p.y);
		c = mix(c, vec3(1.0), (1.0 - step(0.75, maj)) * 0.08 * foot);
		float dz = abs(u - u_zone) * px_u;
		float dc = abs(u - u_crit_c) * px_u;
		float yy = p.y - tc.y;
		// THE ZONE, redrawn (Kong, 2026-10-05: the blocks "look really ugly"):
		// the graze a faint wash fading at its ends; the hit an inset flat
		// piece with its corners just eased; the crit a crisp gold seam.
		float gw = (u_hit + u_graze) * px_u;
		if (dz < gw) {
			float fade = 1.0 - smoothstep(gw - 14.0, gw, dz);
			c = mix(c, u_graze_col, (u_lit == 1 ? 0.42 : 0.22) * fade);
		}
		float hw = u_hit * px_u;
		float d_hit = sd_box(vec2(abs(u - u_zone) * px_u, yy), vec2(0.0), vec2(hw, th.y - 4.0), 3.0);
		if (d_hit < 0.5) {
			float inside = 1.0 - smoothstep(-0.5, 0.5, d_hit);
			vec3 hc = mix(u_under, u_hit_col, u_lit == 2 ? 1.0 : 0.72);
			c = mix(c, hc, inside);
		}
		float cw = max(1.6, u_crit * px_u);
		if (dc < cw) {
			float core = 1.0 - smoothstep(cw - 1.2, cw, dc);
			c = mix(c, u_crit_col, (u_lit == 3 ? 1.0 : 0.9) * core);
		}
		// A lock flashes the band it hit (flat, fading).
		c = mix(c, u_burst_col, u_burst * 0.5 * (1.0 - step(70.0, abs(p.x - (u_track.x + u_burst_x * px_u)))));
		col = vec4(c, 1.0 - smoothstep(-0.5, 0.5, d_track));
	}
	COLOR = col;
}
