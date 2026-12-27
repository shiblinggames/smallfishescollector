// A GOLDEN FISH (Godot port, stage 1; Kong 2026-09-30, "shader glows on art").
//
// The web gilds a fish with a CSS filter stack (grayscale, sepia, saturate,
// hue-rotate, two drop-shadows), which pixelated in motion. Here the art is
// turned to gold by its own brightness, worked like beaten metal (2026-12-26):
// its painted lights and darks are read as relief, a lamp passes slowly over
// it, and a broad band of light slides across now and then. The glow is drawn
// round the silhouette from the alpha, crisp at any size.

shader_type canvas_item;

uniform float glow = 1.0;

float lum_at(sampler2D tex, vec2 uv) {
	vec4 c = textureLod(tex, uv, 1.5);
	return dot(c.rgb, vec3(0.299, 0.587, 0.114)) * c.a;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// The relief: the slope of the painting's own brightness.
	float e = 0.008;
	vec2 slope = vec2(lum_at(TEXTURE, UV + vec2(e, 0.0)) - lum_at(TEXTURE, UV - vec2(e, 0.0)),
		lum_at(TEXTURE, UV + vec2(0.0, e)) - lum_at(TEXTURE, UV - vec2(0.0, e)));
	vec3 n = normalize(vec3(-slope * 3.2, 1.0));
	float turn = TIME * 0.45;
	vec3 lamp = normalize(vec3(0.75 * cos(turn), -0.65 + 0.2 * sin(turn), 0.75));
	float lit = max(dot(n, lamp), 0.0);
	float gleam = pow(max(dot(n, normalize(lamp + vec3(0.0, 0.0, 1.0))), 0.0), 26.0);
	float tone = clamp(lum * 0.72 + (lit - 0.6) * 0.62, 0.0, 1.0);
	vec3 gold = mix(vec3(0.36, 0.18, 0.03), vec3(0.86, 0.57, 0.14), smoothstep(0.02, 0.5, tone));
	gold = mix(gold, vec3(1.0, 0.89, 0.52), smoothstep(0.42, 0.92, tone));
	gold += vec3(1.0, 0.88, 0.6) * gleam * 0.3;
	// The band: soft and wide, every six seconds, brighter on what is raised.
	float at = UV.x + UV.y * 0.45 - (fract(TIME / 6.0) * 3.4 - 0.7);
	float band = exp(-at * at * 42.0) + 0.45 * exp(-(at + 0.2) * (at + 0.2) * 260.0);
	gold += vec3(1.0, 0.93, 0.72) * band * (0.2 + 0.45 * lum);
	// The halo: alpha sampled around the pixel, where the fish is not.
	float around = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) / 12.0 * 6.2832;
		around += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * 0.035).a;
	}
	around /= 12.0;
	vec4 halo = vec4(0.98, 0.75, 0.25, around * (1.0 - tex.a) * 0.75 * glow);
	COLOR = mix(halo, vec4(gold, tex.a), tex.a);
}
