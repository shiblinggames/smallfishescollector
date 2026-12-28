// THE WATER IN THE MENUS (Kong, 2026-12-28: "the solid brown ui feels so
// stale", and the fishing side's cream with it). A panel takes its hue from
// the water the boat lies in (menu_sea, set by Paper.set_sea) and keeps its
// own lightness, so the words read the same on every sea; and it moves: broad
// strokes of a barely lighter and a barely darker paint, sliding slowly.
// Paper.tone (game/paper.gd) is the same recipe for what is not drawn by a
// shader: keep the two alike.
global uniform vec4 menu_sea : source_color;

float ms_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ms_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(ms_hash(i), ms_hash(i + vec2(1.0, 0.0)), u.x), mix(ms_hash(i + vec2(0.0, 1.0)), ms_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 sea_tone(vec3 c) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float sl = max(0.02, dot(menu_sea.rgb, vec3(0.299, 0.587, 0.114)));
	// A strong water (the deep's purple and crimson) is muted, and a dark one
	// darkens the panel with it, so it never outshines the sea behind it.
	vec3 dev = menu_sea.rgb / sl - 1.0;
	vec3 hue = 1.0 + dev * min(1.0, 0.58 / max(0.01, max(abs(dev.r), max(abs(dev.g), abs(dev.b)))));
	vec3 dark = l * mix(0.74, 1.06, smoothstep(0.03, 0.22, sl)) * mix(vec3(1.0), hue, 0.74);
	vec3 pale = mix(c, min(vec3(1.0), l * mix(vec3(1.0), hue, 0.13)), 0.46);
	vec3 o = mix(c, dark, 1.0 - smoothstep(0.24, 0.36, l));
	return mix(o, pale, smoothstep(0.58, 0.72, l));
}

// A button or a card set on a panel: only the old brown of the dark paper (and
// the dark ink a day button is filled with) and
// the plain cream go with the water; a fill that
// means something (gold, red, a rarity) is left alone.
vec3 sea_brown(vec3 c) {
	float l = max(0.01, dot(c, vec3(0.299, 0.587, 0.114)));
	float is = (1.0 - smoothstep(0.24, 0.34, length(c / l - vec3(1.18, 0.96, 0.79)))) * (1.0 - smoothstep(0.30, 0.36, l));
	is = max(is, (1.0 - smoothstep(0.10, 0.20, length(c / l - vec3(1.06, 1.0, 0.85)))) * smoothstep(0.60, 0.72, l));
	return mix(c, sea_tone(c), is);
}

// px: in pixels of the panel; h: its height; seed: its own strokes.
vec3 sea_panel(vec3 c, vec2 px, float h, float seed) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float night = 1.0 - smoothstep(0.24, 0.36, l);
	vec2 st = vec2(dot(px, vec2(0.978, 0.208)), dot(px, vec2(-0.208, 0.978)));
	float bris = ms_noise(vec2(st.x * 0.012, st.y * 0.30) + seed) - 0.5;
	float n = ms_noise(vec2(st.x * 0.0020 - TIME * 0.022, st.y * 0.0090 + seed)) + bris * 0.13;
	float m = ms_noise(vec2(st.x * 0.0026 + TIME * 0.016, st.y * 0.0110 + seed + 31.0)) + bris * 0.13;
	float k = smoothstep(0.56, 0.63, n) - 0.8 * smoothstep(0.60, 0.67, m);
	float fall = 0.5 - clamp(px.y / max(1.0, h), 0.0, 1.0);
	return sea_tone(c) * (1.0 + k * mix(0.022, 0.085, night) + fall * mix(0.03, 0.24, night) * smoothstep(60.0, 420.0, h));
}
