shader_type canvas_item;
// SITTING IN THE WATER, NOT ON IT (Godot over the web baseline; replaces the
// web's soak plate). Put on anything afloat: the hull, the bottle. Below a
// lapping waterline the picture bends with the water, takes the sea's colour
// and fades out by the keel, so the bottom is under the surface and not a
// painted edge resting on it. Just above it the wood is wet and dark; at it,
// a bright lip where the water climbs the side.
// cut is where the water meets this picture, depth how far below that the
// keel is, both as fractions of its height; aspect is its width / height.
uniform float cut = 0.9;
// The keel's slope: how much lower the waterline sits per picture-width to
// the right, as a share of the picture's height (a hull drawn with its stern
// riding higher than its bow; Skipper.keel_tilt measures it).
uniform float tilt = 0.0;
// A ship turned toward us or away meets the water along her own bottom, not a
// straight line: foot holds it, column by column (HullViews), and cut is then
// how far above it the water stands. bowed 1 uses it.
uniform sampler2D foot : filter_linear, repeat_disable;
uniform float bowed = 0.0;
// THE SEA STAYS LEVEL while she rolls and rides (a ship): how far she stands
// off the water now, and how much more of her is under toward her bow, as
// shares of the picture's height. way: how fast she goes, 0 to 1.
uniform float heave = 0.0;
uniform float lean = 0.0;
uniform float way = 0.0;
uniform vec2 ends = vec2(0.1, 0.9);
uniform float depth = 0.05;
// A SMALL BOAT (Kong, 2026-12-28: "the water line looks weird on the fishing
// boat"; even little teeth on a straight cut): the water meets her along a
// curve, rising by arc toward her bow and stern, since her bottom is round and
// seen from a little above. mid and half_w: her middle and half her length at
// the water, in this picture. 0 is off.
uniform float arc = 0.0;
uniform float mid = 0.5;
uniform float half_w = 0.4;
uniform float aspect = 1.0;
uniform float phase = 0.0;
// This picture's height against the captain's sheet, so the lapping is the
// same size on every hull (a boat overlay is a far shorter picture).
uniform float ref = 1.0;
// How hard the water laps at it (a rock's long face is calmer than a hull's).
uniform float lap_amp = 1.0;
// How much of the sea's colour lies over all of it, so it sits back in the
// water and does not catch the eye (the finds; 0 for everything else).
uniform float quiet = 0.0;
uniform vec4 sea : source_color = vec4(0.17, 0.34, 0.39, 1.0);
uniform vec4 foam : source_color = vec4(0.88, 0.94, 0.93, 1.0);

varying vec4 v_mod;

float speck(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5);
	float b = fract(sin(dot(i + vec2(1, 0), vec2(127.1, 311.7))) * 43758.5);
	float c = fract(sin(dot(i + vec2(0, 1), vec2(127.1, 311.7))) * 43758.5);
	float d = fract(sin(dot(i + vec2(1, 1), vec2(127.1, 311.7))) * 43758.5);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	float x = UV.x * aspect * ref;
	float lap = (sin(x * 34.0 + TIME * 2.0 + phase) * 0.6 + sin(x * 67.0 - TIME * 2.7 + phase * 1.7) * 0.4) * depth * 0.16 * lap_amp;
	float e = (UV.x - mid) / max(half_w, 0.001);
	if (arc > 0.0) {
		// Two long slow swells along her, never the same twice: the same few on
		// her however large she is drawn.
		lap = (sin(e * 4.3 + TIME * 1.1 + phase) * 0.6 + sin(e * 7.7 - TIME * 1.6 + phase * 1.7) * 0.4) * depth * 0.09 - arc * min(e * e, 1.6);
	}
	// A SHIP (Kong, 2026-12-28: "the water lines on the boats during the fights
	// don't look right"; the quick little laps were lace at that distance): the
	// same few long swells along her, from bow to stern.
	float u = clamp((UV.x - ends.x) / max(ends.y - ends.x, 0.01), 0.0, 1.0);
	if (bowed > 0.5) {
		e = u * 2.0 - 1.0;
		lap = (sin(e * 4.3 + TIME * 1.1 + phase) * 0.6 + sin(e * 7.7 - TIME * 1.6 + phase * 1.7) * 0.4) * depth * 0.12;
	}
	bool eased = arc > 0.0 || bowed > 0.5;
	float below = UV.y - ((bowed > 0.5 ? texture(foot, vec2(UV.x, 0.5)).r - cut - heave - lean * (UV.x - (ends.x + ends.y) * 0.5) : cut + tilt * (UV.x - 0.5)) + lap);
	float sub = clamp(below / max(depth, 0.0001), 0.0, 1.0);
	vec2 uv = UV;
	// Under the surface the picture wavers sideways, more the deeper it is.
	uv.x += sin(UV.y * ref * 240.0 - TIME * 3.0 + phase) * 0.006 * sub / max(aspect * ref, 0.05);
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, sea.rgb, quiet);
	// Wet just above the water.
	float wet = (1.0 - smoothstep(0.0, depth * 0.7, -below)) * step(below, 0.0);
	c.rgb *= 1.0 - wet * 0.2;
	if (eased) {
		// Her own planks through the water: darker, greener, soon gone. The
		// edge is eased over a pixel or two, so it is never a staircase.
		float px = max(fwidth(below), 0.00001);
		float under = smoothstep(-px, px, below);
		// (A ship's shallow foot shows a little longer than a small boat's.)
		vec3 tint = bowed > 0.5 ? mix(vec3(0.6, 0.76, 0.78), vec3(0.26, 0.5, 0.55), sub) : mix(vec3(0.5, 0.66, 0.7), vec3(0.2, 0.42, 0.48), sub);
		float seen = bowed > 0.5 ? 0.8 * (1.0 - smoothstep(0.1, 1.0, sub)) : 0.62 * (1.0 - smoothstep(0.0, 0.85, sub));
		c.rgb *= mix(vec3(1.0), tint, under);
		c.a *= mix(1.0, seen, under);
	} else if (below > 0.0) {
		c.rgb = mix(c.rgb, sea.rgb, 0.4 + 0.45 * sub);
		c.a *= mix(0.72, 0.0, smoothstep(0.0, 1.0, sub));
	}
	// The lip: where the water climbs the side, catching the light.
	float lip = exp(-pow(below / (depth * 0.14), 2.0));
	if (eased) {
		// Broken, so it is water catching light and not a drawn outline.
		lip *= smoothstep(-0.2, 0.7, sin(e * 6.3 + TIME * 0.7 + phase) * 0.6 + sin(e * 11.0 - TIME * 0.45 + phase * 2.3) * 0.4);
	}
	c.rgb = mix(c.rgb, foam.rgb, lip * 0.3);
	if (bowed > 0.5) {
		// White water climbing her side: heaped at the cutwater, thinning aft.
		// None of it while she lies still.
		float up = -below / depth;
		float high = 0.06 + way * (0.12 + 0.45 * smoothstep(0.6, 0.92, u)) * smoothstep(1.02, 0.86, u);
		float n = speck(vec2(x * 11.0 + TIME * (0.25 + way * 2.2), TIME * 0.6));
		float wash = smoothstep(high, high * 0.7, up + (n - 0.5) * high * 1.5) * step(-0.6, up);
		c.rgb = mix(c.rgb, foam.rgb, wash * 0.48 * smoothstep(0.08, 0.6, way));
	}
	COLOR = c * v_mod;
}
