shader_type canvas_item;
// A PORTAL'S WATER (game/well_paint.gd): a calm turning well, painted as the
// sea and the maelstroms are (fx/whirl.gdshader): flat tones stepping in to a
// light under the water, thin strokes winding round, broken foam at the rim.
// It lies flat, it does not fall. Dead water (u_live 0) is grey and still.
uniform float u_turn = 0.0;
// Turns of itself this fast (a picture on a menu; nothing else moves it).
uniform float u_drift = 0.0;
uniform float u_rouse = 0.0;
uniform float u_live = 1.0;
uniform vec3 u_sea : source_color;
uniform vec3 u_glow : source_color;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float round_noise(vec2 p, float n) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, n);
	float x1 = mod(i.x + 1.0, n);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

float edge(float at, float v) {
	float w = max(fwidth(v) * 0.8, 0.004);
	return smoothstep(at - w, at + w, v);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.5;
	float r = max(length(p), 0.03);
	float lr = log(r);
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float arm = ang + lr * 0.42 + u_turn + TIME * u_drift;
	float bris = (round_noise(vec2(arm * 60.0, lr * 3.0), 60.0) - 0.5) * smoothstep(0.1, 0.5, r);
	float broad = round_noise(vec2(arm * 5.0, lr * 1.6 + 3.0), 5.0);
	float thin = round_noise(vec2(arm * 15.0, lr * 2.4 + 11.0), 15.0);
	float d = r + (bris * 0.08 + (broad - 0.5) * 0.20) * (0.3 + r);
	vec3 glow = mix(vec3(dot(u_glow, vec3(0.33))) * 0.55, u_glow, u_live);
	vec3 lit = min(glow * 1.25 + 0.22, vec3(1.0));
	// Flat steps in from the sea's own water to the light under it.
	vec3 col = mix(u_sea * 0.86, glow, 0.16);
	col = mix(col, mix(u_sea * 0.70, glow, 0.34), 1.0 - edge(0.76, d));
	col = mix(col, mix(u_sea * 0.62, glow, 0.56 * mix(0.5, 1.0, u_live)), 1.0 - edge(0.50, d));
	col = mix(col, mix(u_sea * 0.70, glow, 0.92 * mix(0.3, 1.0, u_live)), 1.0 - edge(0.29, d));
	col = mix(col, lit, (1.0 - edge(0.13 + 0.05 * u_rouse, d)) * u_live);
	// Strokes winding in, fewer on dead water.
	float stroke = edge(mix(0.80, 0.70 - 0.06 * u_rouse, u_live), thin + bris * 0.14);
	col = mix(col, mix(col, lit, 0.62), stroke * smoothstep(0.10, 0.32, r) * mix(0.35, 0.8 + 0.2 * u_rouse, u_live));
	// Broken foam at the rim.
	float lip = 1.0 - edge(0.022, abs(d - 0.95));
	float torn = smoothstep(0.46, 0.54, thin + bris * 0.2);
	col = mix(col, mix(lit, vec3(0.86, 0.94, 0.93), 0.6), lip * torn * mix(0.35, 0.9, u_live));
	float body = 1.0 - edge(0.95, d);
	// A few strokes of the sea drawn toward it.
	float draw = edge(0.76 + smoothstep(0.95, 1.2, r) * 0.1, thin * 0.75 + broad * 0.25) * (1.0 - smoothstep(1.05, 1.22, r)) * u_live;
	COLOR = vec4(col, max(max(body * 0.94, lip * torn), draw * 0.5)) * COLOR;
}
