shader_type canvas_item;
// WATER IN THE DIAL'S MIDDLE (game/dial_tricks.gd): while the ring rocks it
// tips like a glass half full; while it turns it winds into a small vortex.
uniform float half_units = 58.0;
uniform float tilt = 0.0;
uniform float swirl = 0.0;
uniform float rot = 0.0;
uniform float strength = 0.0;
uniform float t = 0.0;
uniform vec3 sea = vec3(0.13, 0.4, 0.47);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_units;
	float r = length(p);
	float disc = 1.0 - smoothstep(half_units - 2.5, half_units - 1.0, r);
	vec2 q = vec2(p.x * cos(tilt) + p.y * sin(tilt), -p.x * sin(tilt) + p.y * cos(tilt));
	float top = 4.0 + 2.6 * sin(q.x * 0.11 + t * 2.6) + 1.2 * sin(q.x * 0.23 - t * 3.7);
	float under = smoothstep(top - 0.8, top + 0.8, q.y);
	float edge = under * (1.0 - smoothstep(top + 1.2, top + 4.5, q.y));
	float depth = clamp((q.y - top) / 60.0, 0.0, 1.0);
	vec4 glass = vec4(mix(mix(sea * 1.9, sea * 1.05, smoothstep(0.3, 0.33, depth)), vec3(0.93, 0.98, 0.97), edge * 0.8), under * 0.8);
	float a = atan(p.y, p.x) - rot - 2.6 * log(max(r, 1.0) / 20.0);
	float wind = sin(a * 3.0) * 0.5 + 0.5;
	float arm = smoothstep(0.9, 0.93, wind);
	vec3 turning = mix(sea * 0.8, sea * 1.35, smoothstep(0.5, 0.53, wind));
	vec4 eddy = vec4(mix(turning, vec3(0.9, 0.97, 0.96), arm * 0.75), 0.8);
	vec4 c = mix(glass, eddy, swirl);
	COLOR = vec4(c.rgb, c.a * disc * strength);
}
