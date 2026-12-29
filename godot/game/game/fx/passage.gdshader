shader_type canvas_item;
// THROUGH THE PORTAL (game/portal_ride.gd): the well's water from inside it,
// rushing out past you from the light ahead, in the well's flat tones and
// thin strokes. It closes over the screen from where she went under (u_cover)
// and opens again where she comes up (u_hole), both with a torn edge.
uniform vec2 u_size = vec2(1600.0, 900.0);
uniform vec2 u_at = vec2(800.0, 450.0);
uniform float u_cover = 0.0;
uniform float u_hole = 0.0;
uniform float u_run = 0.0;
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
	vec2 p = (UV * u_size - u_at) / u_size.y;
	float r = max(length(p), 0.004);
	float lr = log(r);
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float arm = ang + lr * 0.22 + u_run * 0.10;
	float out_ = lr - u_run * 1.5;
	float broad = round_noise(vec2(arm * 7.0, out_ * 1.3), 7.0);
	float thin = round_noise(vec2(arm * 30.0, out_ * 1.0 + 11.0), 30.0);
	float d = r * (0.80 + broad * 0.45);
	vec3 deep = u_glow * vec3(0.16, 0.24, 0.28) + vec3(0.010, 0.030, 0.045);
	vec3 lit = min(u_glow * 1.2 + 0.25, vec3(1.0));
	vec3 col = deep;
	col = mix(col, mix(deep, u_glow, 0.28), 1.0 - edge(0.62, d));
	col = mix(col, mix(deep, u_glow, 0.55), 1.0 - edge(0.36, d));
	col = mix(col, mix(deep, u_glow, 0.90), 1.0 - edge(0.19, d));
	col = mix(col, lit, 1.0 - edge(0.085, d));
	col = mix(col, mix(col, lit, 0.55), edge(0.71, thin) * smoothstep(0.06, 0.25, r));
	float torn = (thin - 0.5) * 0.10 + (broad - 0.5) * 0.10;
	// (Shut, there is no hole at all, however torn its edge.)
	float a = (1.0 - edge(u_cover, r + torn)) * mix(1.0, edge(u_hole, r + torn), step(0.001, u_hole));
	// A lit rim where it is torn.
	float rim = max(1.0 - edge(0.020 + 0.03 * thin, abs(r + torn - u_cover)), (1.0 - edge(0.020 + 0.03 * thin, abs(r + torn - u_hole))) * step(0.001, u_hole));
	col = mix(col, lit, rim * 0.85);
	COLOR = vec4(col, a);
}
