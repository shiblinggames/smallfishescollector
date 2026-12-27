shader_type canvas_item;
// A NEW FISH PAINTED INTO THE LOG (Kong, 2026-12-26): it starts as the dark
// shape it was, and its colour bleeds out from the middle behind a wet edge,
// a little darker and richer until it dries. progress 0 to 1.
uniform float progress = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 q = UV * 7.0 + seed;
	float n = noise(q) * 0.55 + noise(q * 2.7) * 0.3 + noise(q * 6.1) * 0.15;
	float d = length((UV - vec2(0.5)) * vec2(1.0, 1.3)) + (n - 0.5) * 0.42;
	float front = mix(-0.12, 0.92, progress);
	float wet = 1.0 - smoothstep(front - 0.07, front, d);
	// Pigment pools at the edge of the wash, and all of it dries lighter.
	float pool = wet * smoothstep(front - 0.2, front - 0.04, d) * (1.0 - smoothstep(0.8, 1.0, progress));
	float damp = 1.0 - smoothstep(0.55, 1.0, progress);
	float g = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	vec3 paint = mix(t.rgb, mix(vec3(g), t.rgb, 1.35) * 0.9, damp * 0.7) * (1.0 - 0.35 * pool);
	COLOR = mix(vec4(0.0, 0.0, 0.0, t.a * 0.26), vec4(paint, t.a), wet);
}
