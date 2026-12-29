shader_type canvas_item;
// THE CHAPTER CARD'S PAINTING, LAID IN WITH A BROAD BRUSH (2026-12-29; it was
// a watercolor soaking into the page): level strokes run across from the left,
// each at its own pace, and stop at one clean slanted cut on the right, as every
// side panel's (never a torn edge). box is the node's size (local px); progress 0 to 1.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 box = vec2(560.0, 250.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// Strokes: tall ones, and the hairs in them.
	float s = noise(vec2(local.x / 260.0, local.y / 34.0)) * 0.65 + noise(vec2(local.x / 90.0 + 7.0, local.y / 7.0)) * 0.35;
	float stop = box.x - 6.0 - 44.0 * (local.y / box.y);
	float laid = mix(-260.0, box.x + 260.0, progress) - 420.0 * (s - 0.5);
	float edge = min(stop, laid);
	COLOR.a *= 1.0 - smoothstep(edge - 1.0, edge + 1.0, local.x);
}
