shader_type canvas_item;
// THE WATER SHE PUSHES ASIDE (Godot over the web baseline): drawn behind a
// floating thing, from its own shape. Measured along the row just above the
// waterline, the thing's width is spread into a flattened ring at the water:
// a narrow pale lip heaped against it, and a wider darker trough where the
// water is pushed down and away. It breathes with the swell. Seen through the
// faded part under the waterline (fx/waterline.gdshader) and past its ends.
// cut, depth and aspect as fx/waterline.gdshader. The sprite's region is
// grown past the picture (Skipper.collar_of) so the ring is not cut off at
// the picture's edge. Drawn as ellipses from the measured span, so it is
// smooth (sampling the picture along the row stepped into bars).
uniform float cut = 0.9;
// The keel's slope, as fx/waterline.gdshader: the ring tilts with the hull.
uniform float tilt = 0.0;
uniform sampler2D foot : filter_linear, repeat_disable;
uniform float bowed = 0.0;
// THE SEA STAYS LEVEL while she rolls and rides (a ship): how far she stands
// off the water now, and how much more of her is under toward her bow, as
// shares of the picture's height. way: how fast she goes, 0 to 1.
uniform float heave = 0.0;
uniform float lean = 0.0;
uniform float way = 0.0;
uniform float depth = 0.05;
uniform float aspect = 1.0;
uniform float phase = 0.0;
uniform float ref = 1.0;
uniform float strength = 1.0;
// The curve of a small boat's waterline, as fx/waterline.gdshader.
uniform float arc = 0.0;
// Where the thing is at the water, left and right, as fractions of its width
// (measured once on the CPU: Skipper.collar_of).
uniform vec2 span = vec2(0.2, 0.8);
uniform vec4 foam : source_color = vec4(0.9, 0.95, 0.94, 1.0);
uniform vec4 trough : source_color = vec4(0.03, 0.12, 0.16, 1.0);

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
	float breathe = sin(TIME * 1.6 + phase) * 0.5 + 0.5;
	float hw = max(span.y - span.x, 0.001) * 0.5;
	float cx = (span.x + span.y) * 0.5;
	float cut_here = bowed > 0.5 ? texture(foot, vec2(clamp(UV.x, 0.0, 1.0), 0.5)).r - cut : cut + tilt * (UV.x - 0.5);
	if (arc > 0.0) {
		float e = (UV.x - cx) / hw;
		cut_here -= arc * min(e * e, 1.6);
	}
	float dy = (UV.y - cut_here) / depth;
	// The lip: a thin lens heaped against her at the water, thickest
	// amidships, running a little past bow and stern, thinner below.
	float ex = (UV.x - cx) / (hw * (1.04 + 0.03 * breathe) + depth * 0.4 / max(aspect, 0.05));
	float body = sqrt(max(1.0 - ex * ex, 0.0));
	float lh = (dy > 0.0 ? 0.35 : 0.6) * (0.3 + 0.7 * body);
	float lip = body * exp(-pow(dy / max(lh, 0.001), 2.0));
	// The trough: a wider, deeper lens of water pushed down and out.
	float ex2 = (UV.x - cx) / (hw * 1.16 + depth * 1.2 / max(aspect, 0.05));
	float body2 = sqrt(max(1.0 - ex2 * ex2, 0.0));
	float sh = 0.5 + 1.5 * body2;
	float sink = smoothstep(0.0, 0.5, body2) * exp(-pow((dy - 0.4 * sh) / sh, 2.0));
	// Not over the thing itself above the water (it hides it there anyway).
	float own = texture(TEXTURE, clamp(UV, vec2(0.0), vec2(1.0))).a * step(UV.y, cut_here) * step(0.0, UV.x) * step(UV.x, 1.0) * step(0.0, UV.y);
	float ripple = 0.8 + 0.2 * sin(UV.x * aspect * ref * 26.0 - TIME * 2.2 + phase);
	float a_lip = lip * ripple * (0.2 + 0.07 * breathe);
	float a_sink = max(sink - lip, 0.0) * 0.28;
	float a = (a_lip + a_sink) * (1.0 - own) * strength;
	vec3 col = mix(trough.rgb, foam.rgb, a_lip / max(a_lip + a_sink, 0.0001));
	if (bowed > 0.5) {
		// A SHIP: the dark of her hull on the water close under her, and broken
		// white water, a little of it at rest; under way it heaps at the bow,
		// streams aft along her side and boils behind the stern.
		float u = (UV.x - span.x) / max(span.y - span.x, 0.001);
		float in_x = smoothstep(-0.05, 0.06, u) * smoothstep(1.05, 0.94, u);
		float shade = in_x * smoothstep(-0.3, 0.2, dy) * (1.0 - smoothstep(0.3, 2.6, dy)) * 0.42;
		float px = UV.x * aspect * ref;
		float n = speck(vec2(px * 7.0 + TIME * (0.15 + way * 1.6), dy * 2.6 - TIME * 0.2)) * 0.65
			+ speck(vec2(px * 16.0 + TIME * (0.25 + way * 2.6), dy * 4.5)) * 0.35;
		float bow = smoothstep(0.6, 1.0, u) * (1.0 - smoothstep(0.98, 1.14, u));
		float aft = smoothstep(0.14, 0.0, u) * smoothstep(-0.3 - 0.1 * way, -0.02, u);
		float mid = in_x * (0.35 + 0.65 * way);
		float wide = 0.3 + way * (0.25 + 0.6 * bow + 0.7 * aft);
		// Thinning to a point ahead of her and astern.
		wide *= mix(1.0, 0.35, smoothstep(0.97, 1.1, u)) * mix(1.0, 0.45, smoothstep(-0.02, -0.4, u));
		float here = max(mid, way * max(bow, aft));
		float band = exp(-pow((dy - wide * 0.35) / wide, 2.0)) * here;
		float white = smoothstep(0.55, 0.64, n * 0.8 + band * 0.4) * smoothstep(0.08, 0.3, band);
		float wa = white * (0.24 + 0.22 * way);
		a = max(shade, wa) * (1.0 - own) * strength;
		col = mix(trough.rgb, foam.rgb, wa / max(max(shade, wa), 0.0001));
		a = max(a, wa * (1.0 - own));
	}
	COLOR = vec4(col, a) * v_mod;
}
