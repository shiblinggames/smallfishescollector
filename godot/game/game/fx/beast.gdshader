shader_type canvas_item;
// A BIG ANIMAL IN THE WATER (game/sea_beasts.gd). Its painting, bent as it
// swims (bend: the tail, side to side; flap: wings and flippers), sunk into
// the water's own colour (sink), softened (soft, the shadow far down), and cut
// off at the waterline (line, on the canvas) where it rises through it.
uniform float sink = 0.0;
uniform vec3 water : source_color = vec3(0.15, 0.3, 0.35);
uniform float bend = 0.0;
uniform float flap = 0.0;
uniform float beat = 2.0;
uniform float phase = 0.0;
uniform float line = 1000000.0;
uniform float soft = 0.0;
// rim: only a dark shape, in the faint cold light of the water it stirs.
uniform float rim = 0.0;
varying float wy;
varying vec4 mod_;

void vertex() {
	mod_ = COLOR;
	wy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

float inside(vec2 uv) {
	vec2 i = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return i.x * i.y;
}

void fragment() {
	vec2 uv = UV;
	float tail = 1.0 - uv.x;
	uv.y += sin(TIME * beat + phase - uv.x * 4.0) * bend * tail * tail;
	uv.y = 0.5 + (uv.y - 0.5) * (1.0 + flap * (0.5 + 0.5 * sin(TIME * beat + phase)));
	uv += sink * 0.005 * vec2(sin(TIME * 1.7 + UV.y * 22.0), sin(TIME * 1.3 + UV.x * 18.0));
	vec4 c;
	if (soft > 0.0) {
		c = vec4(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 2.4;
			vec2 at = uv + vec2(cos(a), sin(a) * 1.7) * soft * sqrt((float(i) + 0.5) / 12.0);
			c += texture(TEXTURE, at) * inside(at);
		}
		c /= 12.0;
	} else {
		c = texture(TEXTURE, uv) * inside(uv);
	}
	if (rim > 0.0) {
		float round_ = 0.0;
		for (int i = 0; i < 14; i++) {
			float a = float(i) * 2.4;
			vec2 at = uv + vec2(cos(a), sin(a) * 1.7) * 0.05 * sqrt((float(i) + 0.5) / 14.0);
			round_ += texture(TEXTURE, at).a * inside(at);
		}
		float edge = clamp(round_ / 14.0 - c.a * 0.9, 0.0, 1.0);
		float stir = 0.7 + 0.3 * sin(TIME * 0.9 + UV.x * 9.0 + UV.y * 5.0);
		c = vec4(mix(vec3(0.0, 0.01, 0.015), vec3(0.24, 0.5, 0.52), edge / max(edge + c.a, 0.001)), c.a * 0.62 + edge * rim * stir);
	}
	c.rgb = mix(c.rgb, water, sink * 0.7);
	c.a *= 1.0 - smoothstep(line - 2.0, line + 3.0, wy);
	COLOR = c * mod_;
}
