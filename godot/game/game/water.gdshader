// THE WATER, PAINTED (Kong, 2026-12-28: beside the new islands the old sea
// "looks like it's from a different game"; a first flat one was "a little too
// cartoony"). It is brushed as the islands are: three tones of the water's own
// colour (Chart.sea_at, blended on the CPU by place and hour), laid in washes,
// long low swells and a few thin strokes, every edge frayed by the bristles.
// No blur, no smoke, no glitter: light on the water is strokes catching it.
//
//   WASHES   lighter far off, deeper toward you, uneven;
//   SWELL    long bands lying across the screen, one tone either side;
//   STROKES  short thin waves in loose groups, drifting and dying; the sun's
//            and the moon's roads are these strokes, lit;
//   FOAM     broken brush lines round the land, running up and falling back;
//   WAKES, CURRENTS, WEATHER, LAMPS lie over it as before (the lantern's
//   warm pool on the water at night included).

shader_type canvas_item;
render_mode unshaded;

uniform vec2 u_cam = vec2(0.0);
uniform float u_zoom = 1.0;
uniform vec2 u_res = vec2(1600.0, 900.0);
uniform vec3 u_shallow;
uniform vec3 u_mid;
uniform vec3 u_deep;
// THE NORTH'S three tones, and whether the seam where the two seas meet is on
// the screen (SeaAtmos.two_seas); off, the first three are the water here.
uniform vec3 u_n_shallow;
uniform vec3 u_n_mid;
uniform vec3 u_n_deep;
uniform float u_seam = 0.0;
uniform float u_wall = -1500.0; // mirrors Explore.NORTH_WALL
#include "res://game/fx/seam_line.gdshaderinc"
uniform float u_dark = 0.0;
uniform float u_warm = 0.0;
uniform vec2 u_light = vec2(-0.7, -0.7);
// How high the sun (or moon) stands, 0 on the horizon to 1 overhead, and how
// strong its shadows are now (sea.gd, from SeaClock.sky).
uniform float u_sun_h = 0.7;
uniform float u_shadow = 1.0;
uniform float u_swell = 1.0;
uniform float u_rush = 0.0;
uniform float u_lantern = 0.0;
// THE DISTURBANCE (game/sea_field.gd): height from every wake, hull, cast and
// splash, at half the screen's resolution.
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform vec2 u_field_px = vec2(0.00125, 0.0022);
uniform float u_field_on = 0.0;
// THE CURRENTS (game/sea_field.gd's flow map): rg the way the water runs, b
// how strongly. The channel runs deeper and its surface streams along it.
uniform sampler2D u_flow : filter_linear, repeat_disable;
uniform float u_flow_on = 0.0;
// UNDER THE SURFACE (sea_field.gd's under layer): the shoals, laid beneath the
// water's own surface and bent by it.
uniform sampler2D u_under : filter_linear, repeat_disable;
// THE SHORE (game/shore.gd): Godot's distance field to the islands' painted
// plates, in screen pixels.
uniform float u_shore_on = 1.0;
// How much of the land is there (0 in a fight, where it has faded away: its
// foam and shadow go with it).
uniform float u_land = 1.0;
// LAMPS reflected on the water at night: screen uv of the water under each
// light (x, y), its width in px (z) and strength (w); and their colours.
uniform vec4 u_lamps[16];
uniform vec4 u_lamp_cols[16];
uniform int u_lamp_n = 0;
// BLOOMS (lib/seaBlooms.ts): bioluminescent water, (x, y, r, on) in world px.
uniform vec4 u_blooms[4];
// SQUALLS (core/weather.gd): (x, y, r, power) in world px.
// The front over the sea (core/weather.gd): its direction, and where its
// leading and trailing edges are along it from u_front_c; u_front_w is how
// dark its cloud (0 for fog and wind).
uniform vec4 u_front = vec4(1.0, 0.0, -1e6, -1e6);
uniform vec2 u_front_c = vec2(0.0);
uniform float u_front_w = 0.0;
// MOORINGS (game/berth.gd): (x, y, r, lit) in world px.
uniform vec4 u_berths[4];
// A lightning flash, 0 to 1.
uniform float u_flash = 0.0;
// THE LANTERN'S BEAM on the water (sea.gd): where it starts on screen (0-1),
// the way it points on screen, how far (px at zoom 1) and how strong.
uniform vec4 u_beam = vec4(0.5, 0.5, 1.0, 0.0);
uniform float u_beam_len = 400.0;
uniform float u_beam_k = 0.0;

const float GROUND = 0.58; // mirrors Chart.GROUND (the ground squash)
// The world's two lights, one value each (the visual spec, 1.3):
// GLOW_TEAL mirrors Kit.GLOW_TEAL (= Kit.TEAL, the night's biolum glow),
// LAMP mirrors Kit.LAMP (lanterns, berths, her beam, town lights).
const vec3 GLOW_TEAL = vec3(0.37, 0.92, 0.83);
const vec3 LAMP = vec3(1.0, 0.76, 0.46);
const vec2 WIND = vec2(0.8231, 0.5679);

// The way the brush was dragged: nearly level across the screen.
const vec2 BRUSH = vec2(0.978, 0.208);
// The painting's own scale: one of its units is a screen pixel at the sea's
// ordinary zoom.
const float PAINT = 0.55;

vec2 along_wind(vec2 p, float k) {
	return vec2(dot(p, WIND), dot(p, vec2(-WIND.y, WIND.x)) * k);
}

// NOT THE WEB'S sin() HASH. fract(sin(x) * 43758) leans on sin being exact
// for large x, and GPUs are not: on a desktop card through Vulkan it broke the
// sea into hard angular blocks. This one (Dave Hoskins' hash12) is fract and
// dot only, the same everywhere.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float wash3(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.0) * 0.29 + vnoise(p * 4.3 + 7.0) * 0.16;
}

void fragment() {
	vec2 uv = UV;

	// Screen to world, undoing the squash so a wave is as long across as along.
	vec2 px = (uv - 0.5) * u_res;
	vec2 world = u_cam + vec2(px.x, px.y / GROUND) / u_zoom;

	// TWO SEAS: which one this water is, the warm and the cold running into each
	// other in tongues along the seam. seam: how far north of the line it is.
	vec3 t_shallow = u_shallow;
	vec3 t_mid = u_mid;
	vec3 t_deep = u_deep;
	float seam = 1e6;
	if (u_seam > 0.5) {
		seam = seam_y(world.x, u_wall) - world.y;
		if (abs(seam) < 900.0) {
			seam += (vnoise(world * vec2(0.0021, 0.0030) + vec2(TIME * 0.012, 3.0)) - 0.5) * 210.0;
			seam += (vnoise(world * vec2(0.0072, 0.0120) - vec2(TIME * 0.020, 0.0)) - 0.5) * 70.0;
		}
		float cold = smoothstep(-26.0, 26.0, seam) * 0.72 + smoothstep(-40.0, 420.0, seam) * 0.28;
		t_shallow = mix(u_shallow, u_n_shallow, cold);
		t_mid = mix(u_mid, u_n_mid, cold);
		t_deep = mix(u_deep, u_n_deep, cold);
	}

	// The water's own three tones, and the pale one its foam is.
	vec3 c_mid = mix(t_mid, t_shallow, 0.10);
	vec3 c_deep = mix(t_deep, t_mid, 0.28);
	vec3 c_lite = mix(t_mid, t_shallow, 0.62);
	vec3 c_foam = mix(vec3(0.87, 0.90, 0.84), t_shallow * 1.5 + vec3(0.10), u_dark * 0.65);
	float depth = 1.0 - uv.y;
	float recede = depth * depth;
	vec2 w = (world - u_cam) * (0.0016 * (1.0 + recede * 1.5)) + u_cam * 0.0016;

	// DISTURBED: how stirred the water is here, and which way it slopes.
	float fh = 0.0;
	vec2 fg = vec2(0.0);
	if (u_field_on > 0.5) {
		fh = texture(u_field, SCREEN_UV).r;
		fg = vec2(
			texture(u_field, SCREEN_UV + vec2(u_field_px.x, 0.0)).r - texture(u_field, SCREEN_UV - vec2(u_field_px.x, 0.0)).r,
			texture(u_field, SCREEN_UV + vec2(0.0, u_field_px.y)).r - texture(u_field, SCREEN_UV - vec2(0.0, u_field_px.y)).r);
		// The swell itself is pushed around by it.
		w += fg * 0.35;
	}

	// A slow swell under everything: it carries the strokes and bends what is
	// seen through the water.
	vec2 wa = along_wind(w, 0.62);
	float d1 = vnoise(wa + vec2(TIME * 0.020, TIME * -0.013));
	float swell = d1 - 0.5;

	// How deep under the front's cloud this water is: between its edges, built
	// up over 1,600px, the edges frayed by noise so they read as weather and
	// not a ruled line; heavier and lighter in patches across it.
	float storm = 0.0;
	if (u_front_w > 0.0) {
		float fs = dot(world - u_front_c, u_front.xy) + (vnoise(world * 0.0007 + vec2(TIME * 0.008, 0.0)) - 0.5) * 1800.0;
		storm = clamp((u_front.z - fs) / 1600.0, 0.0, 1.0) * clamp((fs - u_front.w) / 1600.0, 0.0, 1.0);
		storm *= u_front_w * (0.72 + 0.28 * vnoise(world * 0.00035 - vec2(0.0, TIME * 0.006)));
	}
	// The cloud's ragged texture.
	storm *= smoothstep(0.15, 0.6, vnoise(world * 0.0012 + vec2(TIME * 0.01, 0.0)) * 0.5 + storm * 0.9);
	swell *= 1.0 + storm * 1.6;

	// THE BRUSH. m is the water in the painting's units; b runs along the
	// strokes and across them. Seen from far off the bristles are let go
	// (finer than a pixel, they would only crawl).
	vec2 m = world * PAINT;
	vec2 b = vec2(dot(m, BRUSH), dot(m, vec2(-BRUSH.y, BRUSH.x))) + vec2(swell * 14.0 + TIME * -5.0, swell * 9.0) + fg * 60.0;
	// (The bristles keep to their own lines: pushed by the stirred water they
	// tore into teeth round every strong ring.)
	vec2 bs = b - fg * 60.0;
	float bris = (vnoise(bs * vec2(0.03, 0.42)) * 0.6 + vnoise(bs * vec2(0.07, 0.90) + 5.0) * 0.4 - 0.5) * smoothstep(0.22, 0.5, u_zoom);
	float rough = u_swell + storm * 1.2;
	// Washes: clearer far off, deeper toward you, never even.
	float g = uv.y * 0.9 + (vnoise(m * vec2(0.0016, 0.0024)) * 0.66 + vnoise(m * vec2(0.0036, 0.0054) + 3.0) * 0.34 - 0.5) * 1.1;
	vec3 col = mix(c_mid, c_deep, clamp((g - 0.18 + bris * 0.10) / 0.75, 0.0, 1.0) * 0.80);
	// The swell: long low bands, a tone darker and a tone lighter.
	float sw = wash3(b * vec2(0.0042, 0.0165) + vec2(TIME * 0.012, TIME * 0.020)) + bris * 0.10;
	col = mix(col, c_deep, smoothstep(0.52, 0.58, sw) * min(0.42 * rough, 0.7));
	col = mix(col, c_lite, (1.0 - smoothstep(0.365, 0.425, sw)) * 0.30);
	// What swims beneath: refracted by the swell and the stirred water. A
	// shadow in the water, never a highlight: pale fish read as glitter.
	vec2 refr = vec2(swell * 0.010, swell * 0.006) + fg * 0.02;
	vec4 fish = texture(u_under, SCREEN_UV + refr);
	col *= 1.0 - clamp(fish.a, 0.0, 1.0) * 0.42;
	// Small waves: a few thin strokes, in loose groups. The groups drift one
	// way and the strokes another, so each one swells, thins and is gone.
	float lay = vnoise(vec2(b.x * 0.016, b.y * 0.10 + vnoise(b * 0.012) * 2.4) + vec2(TIME * 0.05, 0.0));
	float grp = vnoise(b * vec2(0.0045, 0.0065) + vec2(9.0 - TIME * 0.035, TIME * 0.02));
	float wave = lay + (grp - 0.5) * 0.40 + bris * 0.05 + (rough - 1.0) * 0.035;
	float stroke = smoothstep(0.86, 0.91, wave) * (1.0 - 0.35 * u_rush);
	col = mix(col, c_lite, stroke * 0.55);
	// Up close (a cast, a fight) the big strokes are the size of a boat: finer
	// ones come in between them.
	float near = smoothstep(0.75, 1.3, u_zoom);
	if (near > 0.0) {
		float small = vnoise(vec2(b.x * 0.036, b.y * 0.24 + vnoise(b * 0.03 + 11.0) * 2.0) - vec2(TIME * 0.06, 0.0)) + (grp - 0.5) * 0.3 + bris * 0.05;
		col = mix(col, c_lite, smoothstep(0.88, 0.93, small) * 0.42 * near);
	}
	// THE SEAM'S FOAM AND WEED: a broken line where they meet, looser ones
	// trailing off it on the warm side, and weed gathered along them.
	if (abs(seam) < 330.0) {
		float thick = max(1.0, 0.5 / u_zoom);
		float s = seam * PAINT + bris * 7.0;
		float along = vnoise(vec2(m.x * 0.021 + TIME * 0.03, 2.0 + m.y * 0.004));
		float fleck = vnoise(m * vec2(0.055, 0.16) + vec2(TIME * 0.05, 0.0));
		float line = clamp((2.0 + 6.5 * along - abs(s)) / thick / 1.4, 0.0, 1.0) * smoothstep(0.30, 0.40, along * 0.6 + fleck * 0.5);
		float loose = 0.0;
		for (int k = 0; k < 3; k++) {
			float at = -22.0 - 26.0 * float(k) + (vnoise(vec2(m.x * 0.008 + float(k) * 9.1, TIME * 0.02)) - 0.5) * 34.0;
			loose += clamp((1.7 - abs(s - at) / thick) / 1.2, 0.0, 1.0) * smoothstep(0.55, 0.64, vnoise(vec2(m.x * 0.024 + float(k) * 5.7 - TIME * 0.02, float(k)))) * (0.62 - 0.14 * float(k));
		}
		float trail = clamp((1.4 - abs(s - 17.0 - along * 14.0) / thick) / 1.2, 0.0, 1.0) * smoothstep(0.58, 0.68, fleck) * 0.5;
		// Weed: short dark dabs lying along the line, in rafts.
		vec2 wc = vec2(m.x * 0.030 - TIME * 0.006, s * 0.115);
		vec2 wi = floor(wc);
		float wh = hash(wi + 3.7);
		vec2 wf = fract(wc) - vec2(0.3 + 0.4 * hash(wi + 9.1), 0.5);
		wf.y += wf.x * (wh - 0.5) * 0.9;
		float raft = smoothstep(0.52, 0.66, vnoise(vec2(m.x * 0.0085, 7.0))) * (1.0 - smoothstep(26.0, 62.0, abs(s + 12.0)));
		float weed = (1.0 - smoothstep(0.75, 1.0, length(wf / vec2(0.36, 0.24)) + bris * 0.5)) * step(0.42, wh) * raft * smoothstep(0.16, 0.4, u_zoom);
		col = mix(col, mix(vec3(0.24, 0.31, 0.15), vec3(0.36, 0.38, 0.18), step(0.7, wh)) * mix(1.0, 0.40, u_dark), weed * 0.85);
		float white = clamp(line * 0.80 + loose + trail, 0.0, 1.0);
		col = mix(col, c_foam, white * (1.0 - u_dark * 0.25));
		col += white * GLOW_TEAL * u_dark * 0.05;
	}
	// The stirred water: its slope lit on one side and shaded on the other, in
	// two tones like everything else.
	float lean = dot(fg, normalize(u_light)) + bris * 0.008;
	col *= 1.0 + dot(fg, normalize(u_light)) * 0.35;
	col = mix(col, c_lite, smoothstep(0.035, 0.075, lean) * 0.45);
	col = mix(col, c_deep, smoothstep(0.035, 0.075, -lean) * 0.45);

	// Golden hour: fire at the horizon end, gold around it, a little everywhere.
	// The fire sits on the sun's side of the sky: the east in the morning, the
	// west at sunset.
	float ts = clamp(bris * 0.05 + length((uv - vec2(0.5 + u_light.x * 0.5, -0.10)) / vec2(1.30, 1.04)), 0.0, 1.0);
	float horizon = 1.0 - smoothstep(0.0, 0.72, ts);
	float ember = 1.0 - smoothstep(0.0, 0.30, ts);
	vec3 gold = vec3(1.00, 0.56, 0.20);
	vec3 fire = vec3(0.98, 0.26, 0.11);
	vec3 warm_col = mix(gold, fire, ember * 0.85);
	col = mix(col, col * 0.34 + warm_col * 0.92, u_warm * horizon * 0.88);
	col = mix(col, col * vec3(0.92, 0.80, 0.86) + gold * 0.10, u_warm * 0.50);

	// THE LIGHT'S ROAD toward the sun, or the moon: the strokes there are more,
	// and lit. Broad and strong when it is low.
	{
		vec2 lp = vec2(px.x, px.y / GROUND);
		vec2 axis = normalize(u_light);
		float along_l = dot(lp, axis) / (u_res.x * 0.5);
		float half_w = mix(0.10, 0.34, 1.0 - depth) * u_res.x * 0.5;
		float lane = exp(-pow(dot(lp, vec2(axis.y, -axis.x)) / max(1.0, half_w), 2.0)) * smoothstep(-0.5, 0.9, along_l);
		float lit = smoothstep(0.80, 0.85, wave + lane * 0.16) * lane;
		vec3 light_col = mix(mix(c_foam, vec3(1.0, 0.70, 0.36), u_warm), vec3(0.62, 0.74, 0.88), u_dark);
		col = mix(col, light_col, lit * mix(mix(0.42, 0.14, u_sun_h), 0.40, u_dark) * (1.0 - 0.6 * u_rush));
	}

	// Whitecaps, only when it is rough: the heart of the biggest strokes.
	float rag = vnoise(wa * 7.0 + vec2(TIME * 0.09, TIME * -0.05));
	float crest = smoothstep(0.96, 1.0, wave) * smoothstep(1.0, 1.8, rough);
	col = mix(col, c_foam, crest * 0.55 * (1.0 - u_dark * 0.5));

	// SQUALL: the water goes slate and choppy, whipped white on the crests,
	// and pocked by rain.
	if (storm > 0.01) {
		vec3 slate = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.78, 0.86, 0.92);
		col = mix(col, slate * 0.72, storm * 0.7);
		vec2 rc = world / 34.0;
		vec2 cell = floor(rc);
		float rh = hash(cell);
		float ph = fract(TIME * (1.1 + rh) + rh * 7.0);
		vec2 rp = (fract(rc) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6) * 34.0;
		float ring = exp(-pow((length(vec2(rp.x, rp.y)) - ph * 9.0) / 1.4, 2.0)) * (1.0 - ph);
		col += vec3(0.8, 0.88, 0.95) * ring * storm * 0.14 * step(0.62, rh);
	}
	col += vec3(0.75, 0.82, 1.0) * u_flash * 0.35;

	// Foam where it is most stirred, dabbed on.
	float froth = smoothstep(0.42, 0.56, fh + bris * 0.45 + (rag - 0.5) * 0.35);
	col = mix(col, c_foam, froth * 0.34 * (1.0 - u_dark * 0.5));
	// AT NIGHT THE STIRRED WATER GLOWS: plankton lighting up in the wake, round
	// a cast, under a hull that moves.
	col += GLOW_TEAL * smoothstep(0.05, 0.7, fh) * u_dark * 0.55 * (0.7 + 0.3 * rag);
	col += GLOW_TEAL * smoothstep(0.5, 1.0, fh) * u_dark * 0.46;

	// LANTERN: warm light pooled on the water around the boat, at night. The
	// boat is always at the middle of the screen.
	if (u_lantern > 0.001) {
		vec2 off = vec2(px.x, px.y / GROUND);
		float pool = exp(-dot(off, off) / (260.0 * 260.0));
		float shimmer = 0.75 + 0.25 * vnoise(w * 9.0 + vec2(TIME * 0.3, -TIME * 0.2));
		col += LAMP * pool * shimmer * 0.16 * u_lantern;
	}

	// THE CURRENTS: the water in a lane is a touch deeper and bluer, and its
	// surface streams along the lane: long streaks, stretched the way it runs,
	// carried by two-phase flow mapping so they never stretch out of shape.
	if (u_flow_on > 0.5) {
		vec4 fl = texture(u_flow, SCREEN_UV);
		float fs = fl.b;
		if (fs > 0.01) {
			// The way it runs, averaged over a little ring, so where one
			// stretch of lane meets the next the turn is smooth, not a step.
			vec2 acc = (fl.rg * 2.0 - 1.0) * fl.b;
			for (int r = 0; r < 8; r++) {
				float an = float(r) * 0.785398;
				vec4 o = texture(u_flow, SCREEN_UV + vec2(cos(an), sin(an)) * u_field_px * 14.0);
				acc += (o.rg * 2.0 - 1.0) * o.b;
			}
			vec2 fd = normalize(acc + vec2(0.0001));
			vec2 fp = vec2(-fd.y, fd.x);
			float ph0 = fract(TIME * 0.12);
			float ph1 = fract(TIME * 0.12 + 0.5);
			float n0 = 0.0;
			float n1 = 0.0;
			for (int k = 0; k < 2; k++) {
				float ph = k == 0 ? ph0 : ph1;
				// Noise smeared along the flow (a short run of samples down
				// the lane), so the streaks are long the way the water runs
				// and never break where the lane bends.
				vec2 q = world * 0.016 - fd * ph * 4.0 + float(k) * vec2(13.7, 5.9);
				float n = 0.0;
				for (int j = 0; j < 8; j++) {
					n += vnoise(q + fd * float(j) * 0.55);
				}
				n = n / 8.0 * 0.85 + vnoise(q * 2.7 + 3.3) * 0.15;
				if (k == 0) n0 = n; else n1 = n;
			}
			float w = abs(1.0 - 2.0 * ph0);
			float streak = mix(n0, n1, w);
			// NOT A ROAD (Kong, 2026-10-01: they read as highway lanes). The
			// edge wanders: the strength is broken by slow noise, so the
			// current swells and narrows and frays out into the still water
			// rather than stopping at a line. The tint is light; it is the
			// moving streaks that say "current", and they gather in some
			// stretches and thin in others.
			vec2 fq = world * 0.0016 + vec2(TIME * 0.015, 0.0);
			float fray = (vnoise(fq) * 0.6 + vnoise(fq * 2.1 + 3.7) * 0.4 - 0.5) * 0.9 + (vnoise(world * 0.006 - fd * TIME * 0.4) - 0.5) * 0.35;
			float body = smoothstep(0.05, 0.85, fs + fray * (1.0 - fs * 0.6));
			vec2 gq = world * 0.0008 - fd * TIME * 0.05;
			float gather = 0.55 + 0.45 * smoothstep(0.3, 0.7, vnoise(gq) * 0.6 + vnoise(gq * 2.1 + 1.3) * 0.4);
			col = mix(col, col * vec3(0.9, 0.96, 1.0) + vec3(0.0, 0.015, 0.03), body * 0.3);
			col = mix(col, c_lite, smoothstep(0.56, 0.66, streak + bris * 0.08) * body * gather * 0.62);
			// Where it frays: small eddies turning off the current, broken,
			// not a seam.
			float edge = smoothstep(0.02, 0.25, body) * (1.0 - smoothstep(0.25, 0.6, body));
			vec2 er = world * 0.022 + fp * sin(TIME * 0.6 + dot(world, fd) * 0.004) * 0.6;
			float eddy = smoothstep(0.68, 0.86, vnoise(er + fd * TIME * 0.5));
			col = mix(col, c_lite, edge * eddy * 0.35);
		}
	}

	// THE ISLANDS' SHADOWS on the water: marched from here toward the sun
	// through the distance field; long and soft when the sun is low.
	if (u_shore_on > 0.5 && u_land > 0.01 && u_shadow > 0.01) {
		vec2 sp = screen_uv_to_sdf(SCREEN_UV);
		vec2 dir = normalize(vec2(u_light.x, u_light.y * GROUND));
		float reach = mix(300.0, 60.0, u_sun_h) * u_zoom;
		float lit = 1.0;
		float tt = 6.0;
		for (int i = 0; i < 18; i++) {
			float dd = texture_sdf(sp + dir * tt);
			if (dd < 0.5) { lit = 0.0; break; }
			lit = min(lit, 6.0 * dd / tt);
			tt += max(dd, 5.0);
			if (tt > reach) break;
		}
		float fade = 1.0 - smoothstep(reach * 0.35, reach, tt);
		col *= mix(1.0, 0.70, (1.0 - clamp(lit, 0.0, 1.0)) * u_shadow * mix(1.0, 0.55, u_sun_h) * fade * u_land);
	}

	// THE SHORE. Near land the water shoals: lighter and clearer over sand, and
	// foam laps in toward the beach in bands that run up and fall back.
	if (u_shore_on > 0.5 && u_land > 0.01) {
		// Measured on the water's plane, not the screen: a step down the
		// screen is 1/GROUND of a step on the plane, so the bands run thinner
		// above and below an island than at its sides, as the boats' rings do.
		vec2 ssp = screen_uv_to_sdf(SCREEN_UV);
		float s0 = texture_sdf(ssp);
		vec2 g = vec2(texture_sdf(ssp + vec2(2.0, 0.0)) - texture_sdf(ssp - vec2(2.0, 0.0)), texture_sdf(ssp + vec2(0.0, 2.0)) - texture_sdf(ssp - vec2(0.0, 2.0)));
		float gl = length(g);
		vec2 gn = gl > 0.0001 ? g / gl : vec2(1.0, 0.0);
		// Farther out the plane's stretch eases to one number for every
		// direction: between two shores the direction flips, and the shoal
		// would crease along the line where it does.
		float zs = s0 / max(u_zoom, 0.01);
		float sd = zs * mix(length(vec2(gn.x, gn.y / GROUND)), 1.3, smoothstep(30.0, 110.0, zs));
		if (sd < 420.0) {
			// The bed showing, let out through two brushed steps; then foam:
			// a line at the land and one that runs up and falls back.
			float ds = sd * PAINT;
			float wob = wash3(m * 0.016 + vec2(TIME * 0.02, 0.0)) * 40.0 - 20.0;
			vec3 bed = mix(c_lite, vec3(0.44, 0.70, 0.62) * mix(1.0, 0.42, u_dark), 0.38);
			col = mix(col, bed, clamp((64.0 + wob - ds + bris * 16.0) / 34.0, 0.0, 1.0) * 0.36 * u_land);
			col = mix(col, bed, clamp((26.0 + wob * 0.6 - ds + bris * 10.0) / 10.0, 0.0, 1.0) * 0.44 * u_land);
			float thick = max(1.0, 0.55 / u_zoom);
			float breath = sin(TIME * 0.7 + wob * 0.12) * 1.6;
			float edge = clamp((2.2 - abs(ds - 6.0 - wob * 0.10 - breath) / thick) / 1.2, 0.0, 1.0) * smoothstep(0.36, 0.48, vnoise(m * 0.05 + vec2(TIME * 0.10, 0.0)));
			float lap = 0.0;
			for (int k = 0; k < 2; k++) {
				float ph = fract(TIME * 0.075 + float(k) * 0.5);
				float at = mix(40.0, 10.0, ph) + wob * 0.45;
				lap += clamp((1.6 - abs(ds - at) / thick) / 1.2, 0.0, 1.0) * sin(ph * 3.14159) * smoothstep(0.52, 0.62, vnoise(m * 0.032 + vec2(float(k) * 7.3, TIME * 0.04)));
			}
			float white = clamp(edge * 0.72 + lap * 0.46, 0.0, 1.0) * u_land;
			col = mix(col, c_foam, white * (1.0 - u_dark * 0.25));
			col += white * GLOW_TEAL * u_dark * 0.05;
		}
	}

	// MOORINGS: a ring of loose brush strokes on the water, nothing filled in;
	// it warms while she is in it.
	for (int bi = 0; bi < 4; bi++) {
		vec4 B = u_berths[bi];
		if (B.z < 1.0) continue;
		float bd = length(world - B.xy) / B.z;
		if (bd > 1.25) continue;
		float wob = (vnoise(world * 0.006 + vec2(float(bi) * 3.1, TIME * 0.03)) - 0.5) * 0.10;
		float inside = 1.0 - smoothstep(0.82, 1.0, bd + wob);
		float edge = (1.0 - smoothstep(0.004, 0.011, abs(bd + wob * 0.9 - 0.96 + bris * 0.03)));
		float broken = smoothstep(0.50, 0.60, vnoise(world * 0.020 + vec2(TIME * 0.05, float(bi))));
		col = mix(col, c_lite, edge * broken * 0.50 * B.w);
		vec3 warm = LAMP;
		col += warm * (inside * 0.03 + edge * broken * 0.16) * B.w;
		col += warm * inside * 0.04 * u_dark * B.w;
	}

	// NIGHT ON THE WATER.
	if (u_dark > 0.05) {
		// Every lamp throws a column down the water toward the viewer, broken
		// into ripples by the swell and by whatever stirred it.
		vec2 scr = SCREEN_UV * u_res;
		for (int i = 0; i < 16; i++) {
			if (i >= u_lamp_n) break;
			vec4 L = u_lamps[i];
			vec2 at = L.xy * u_res;
			float dy = scr.y - at.y;
			if (dy < -6.0 || dy > 260.0 * u_zoom) continue;
			float wob = sin(dy * 0.21 / u_zoom - TIME * 2.6 + float(i)) * 3.0 + (fg.x * 900.0);
			float wid = L.z * u_zoom * (0.55 + dy / (260.0 * u_zoom));
			float across = exp(-pow((scr.x - at.x - wob) / max(wid, 1.0), 2.0));
			float down = exp(-max(dy, 0.0) / (110.0 * u_zoom)) * smoothstep(-6.0, 4.0, dy);
			float broken = 0.62 + 0.38 * sin(dy * 0.55 / u_zoom + TIME * 3.4 + swell * 9.0 + vnoise(vec2(dy * 0.05, TIME)) * 4.0);
			// Only once it is properly dark: in the golden light a lamp's column
			// read as the sun's.
			col += u_lamp_cols[i].rgb * across * down * broken * L.w * u_dark * smoothstep(0.3, 0.75, u_dark);
		}
		// Her lantern's beam, thrown ahead of the bow onto the water and broken
		// by the swell.
		if (u_beam_k > 0.01) {
			vec2 bo = u_beam.xy * u_res;
			vec2 bd = normalize(u_beam.zw + vec2(0.0001));
			vec2 bv = scr - bo;
			float b_along = dot(bv, bd);
			float b_across = abs(dot(bv, vec2(-bd.y, bd.x)));
			float b_len = u_beam_len * u_zoom;
			if (b_along > -20.0 && b_along < b_len * 1.2) {
				float b_half = 10.0 * u_zoom + max(b_along, 0.0) * 0.42;
				float cone = 1.0 - smoothstep(b_half * 0.35, b_half, b_across);
				float fall = (1.0 - smoothstep(b_len * 0.2, b_len * 1.2, b_along)) * smoothstep(-20.0, 30.0 * u_zoom, b_along);
				float rip = 0.72 + 0.28 * sin(b_along * 0.07 / u_zoom - TIME * 2.2 + swell * 8.0);
				col += LAMP * cone * fall * rip * u_beam_k * 0.32 * u_dark;
			}
		}
		// Stars, caught and lost on the swell.
		vec2 sg = floor(scr / 9.0);
		float sh = hash(sg + floor(u_cam / 900.0));
		if (sh > 0.9965) {
			vec2 c = (sg + 0.5) * 9.0;
			float tw = 0.5 + 0.5 * sin(TIME * (2.0 + sh * 40.0) + sh * 90.0);
			float dot_ = exp(-dot(scr - c, scr - c) / 2.2);
			col += vec3(0.85, 0.9, 1.0) * dot_ * tw * u_dark * 0.55 * smoothstep(0.35, 0.7, d1);
		}
		// The blooms: patches of water that glow when it is dark.
		for (int b = 0; b < 4; b++) {
			vec4 B = u_blooms[b];
			if (B.w < 0.5) continue;
			float dd = length(world - B.xy);
			if (dd > B.z) continue;
			float kk = 1.0 - max(0.0, (dd - 0.33 * B.z) / (0.67 * B.z));
			float e = kk * kk * (3.0 - 2.0 * kk);
			float mottle = smoothstep(0.35, 0.85, vnoise(wa * 1.6 + vec2(TIME * 0.012, -TIME * 0.009)));
			float breathe = 0.75 + 0.25 * sin(TIME * 0.35 + world.x * 0.0007);
			col += e * mottle * breathe * GLOW_TEAL * 0.126 * u_dark;
			// Stirred water in a bloom burns brighter.
			col += e * GLOW_TEAL * 1.08 * smoothstep(0.05, 0.6, fh) * u_dark * 0.6;
		}
	}

	// Dither away banding.
	float n0 = hash(FRAGCOORD.xy);
	float n1 = hash(FRAGCOORD.xy + vec2(17.31, 91.7));
	col += (n0 + n1 - 1.0) / 255.0;

	COLOR = vec4(col, 1.0);
}
