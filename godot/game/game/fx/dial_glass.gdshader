shader_type canvas_item;
// EACH WATER UNDER THE DIAL'S GLASS (game/dial_tricks.gd): what lies in the
// face's middle, and only a breath of it over the ring, so the zones always
// read. water: 0 Shallows (sunlight through ripples), 1 Open Waters (long
// swells), 2 Deep (shafts of cold light), 3 Abyss (glowing specks in the
// black), 4 Ancient Deep (dark water coiling, in flat tones).
uniform float half_units = 104.0;
uniform int water = 0;
uniform float t = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.9) * 0.15; }

// How far a point is from the seam between two drifting cells.
float seam(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = 8.0; float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = vec2(hash(i + o), hash(i + o + 47.0));
			float d = length(o + 0.5 + 0.42 * sin(t * 0.7 + 6.28 * h) - f);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return b - a;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	float middle = 1.0 - smoothstep(55.5, 58.0, r);
	float face = 1.0 - smoothstep(100.0, 104.0, r);
	vec4 c = vec4(0.0);
	if (water == 0) {
		// Sun through ripples: soft bright seams between drifting cells.
		vec2 q = p * 0.042 + 0.35 * vec2(sin(p.y * 0.06 + t * 0.6), cos(p.x * 0.05 - t * 0.5));
		float web = pow(1.0 - smoothstep(0.0, 0.34, seam(q)), 1.6);
		web = max(web, 0.55 * pow(1.0 - smoothstep(0.0, 0.3, seam(q * 1.7 + 8.0)), 2.0));
		c = mix(vec4(0.36, 0.68, 0.71, 0.5), vec4(1.0, 0.99, 0.91, 0.9), web);
		c.a *= mix(0.0, 1.0, middle);
		c = mix(vec4(1.0, 0.98, 0.86, web * 0.12), c, middle);
	} else if (water == 1) {
		float y = p.y + 5.0 * sin(p.x * 0.05 + t * 0.7) + 7.0 * (fbm(p * 0.03 + t * 0.06) - 0.5);
		float s = fract(y / 19.0 - t * 0.11);
		float crest = smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.1, 0.42, s));
		vec3 sea = mix(vec3(0.3, 0.58, 0.62), vec3(0.16, 0.43, 0.52), s);
		c = vec4(mix(sea, vec3(0.93, 0.98, 0.96), crest * 0.75), 0.5 + 0.3 * crest);
		c.a *= middle;
	} else if (water == 2) {
		float a = atan(p.x, p.y + 130.0);
		float shafts = fbm(vec2(a * 9.0 + t * 0.08, t * 0.05)) * fbm(vec2(a * 21.0 - t * 0.05, 3.0));
		float fade = 1.0 - smoothstep(-60.0, 62.0, p.y);
		vec3 sea = mix(vec3(0.05, 0.16, 0.28), vec3(0.16, 0.4, 0.55), fade);
		c = vec4(sea + vec3(0.55, 0.78, 0.86) * smoothstep(0.17, 0.5, shafts) * fade * 0.8, 0.92 * middle);
	} else if (water == 3) {
		vec3 sea = mix(vec3(0.012, 0.03, 0.05), vec3(0.03, 0.09, 0.12), fbm(p * 0.025 + t * 0.03));
		float g = 0.0;
		for (int i = 0; i < 12; i++) {
			float f = float(i);
			vec2 at = (vec2(hash(vec2(f, 1.0)), hash(vec2(f, 2.0))) - 0.5) * 104.0;
			at += vec2(9.0 * sin(t * 0.23 + f * 1.9), 7.0 * cos(t * 0.19 + f * 2.7));
			float s = 1.6 + 2.2 * hash(vec2(f, 5.0));
			float dd = distance(p, at) / s;
			g += (exp(-dd * dd) + 0.22 * exp(-dd * dd * 0.09)) * (0.45 + 0.45 * sin(t * (0.5 + 0.5 * hash(vec2(f, 3.0))) + f * 2.3));
		}
		c = vec4(sea + vec3(0.25, 0.85, 0.78) * max(g, 0.0), 0.96 * middle);
	} else {
		vec2 q = p * 0.028;
		float w = fbm(q + vec2(t * 0.05, -t * 0.03));
		float s = fbm(q + 2.4 * vec2(w, fbm(q + 5.0 - t * 0.04)));
		vec3 sea = mix(vec3(0.04, 0.045, 0.09), vec3(0.09, 0.1, 0.19), smoothstep(0.42, 0.44, s));
		sea = mix(sea, vec3(0.17, 0.19, 0.32), smoothstep(0.56, 0.58, s));
		sea = mix(sea, vec3(0.55, 0.62, 0.72), smoothstep(0.68, 0.69, s) * 0.6);
		c = vec4(sea, 0.96 * middle);
	}
	COLOR = vec4(c.rgb, c.a * face);
}
