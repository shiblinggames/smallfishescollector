shader_type canvas_item;
// A ROCK STANDING IN THE SEA (Kong, 2026-12-28: "the waterlines on the rocks
// don't look good or natural"). The water meets the stone along the stone's
// own foot, not in one straight line across the picture: foot holds, column by
// column, how far down the picture the rock is painted (Shore.foot_of). The
// foam round it is the sea's own (water.gdshader, THE SHORE), as the islands'.
uniform sampler2D foot : filter_linear, repeat_disable;
// The picture's size in the sea's units, and a number of its own.
uniform vec2 size = vec2(400.0, 300.0);
uniform float seed = 0.0;
uniform vec4 sea : source_color = vec4(0.13, 0.27, 0.32, 1.0);

varying vec4 v_mod;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float x = UV.x * size.x;
	// How far above the rock's own foot this is.
	float up = (texture(foot, vec2(UV.x, 0.5)).r - UV.y) * size.y;
	// The sea rises and falls against it, slowly, and never evenly.
	float line = 7.0 + noise(vec2(x * 0.022 + seed, TIME * 0.22)) * 9.0 + sin(TIME * 0.7 + seed + x * 0.006) * 2.5;
	float over = up - line;
	// Dark and wet where it has just been, with a ragged top.
	float wet = 1.0 - smoothstep(4.0, 26.0 + noise(vec2(x * 0.035, seed * 3.0)) * 20.0, over);
	c.rgb *= 1.0 - wet * 0.30;
	// Under it, the stone goes the sea's colour and is gone.
	float under = 1.0 - smoothstep(-5.0, 3.0, over);
	c.rgb = mix(c.rgb, sea.rgb, under * 0.7);
	c.a *= smoothstep(-13.0, 1.0, over);
	// A thin broken thread of foam where they meet.
	float thread = exp(-pow(over / 2.6, 2.0)) * smoothstep(0.42, 0.78, noise(vec2(x * 0.03 + seed * 5.0, TIME * 0.16 + 4.0)));
	c.rgb = mix(c.rgb, vec3(0.80, 0.88, 0.88), thread * 0.34);
	COLOR = c * v_mod;
}
