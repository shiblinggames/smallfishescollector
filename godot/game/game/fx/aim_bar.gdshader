shader_type canvas_item;
render_mode unshaded;
// THE AIM BAR'S FACE: the same plain dark bar in every fight (Kong, 2026-12-29:
// "too many variations of the aim bar can be a bit too distracting"). A flat
// slip cut on the slant, a darker track in it cut on the same slant, and the
// fishing dial's ticks at its edges. The mark, the needle and the rest are
// drawn over it by game/aim_bar.gd.

uniform vec2 u_size = vec2(720.0, 142.0);
uniform vec4 u_track = vec4(30.0, 26.0, 660.0, 48.0);

const vec3 CARD = vec3(0.13, 0.115, 0.1);
const vec3 UNDER = vec3(0.07, 0.06, 0.055);
const vec3 INK = vec3(0.9, 0.86, 0.76);

float sd_box(vec2 p, vec2 b) {
	vec2 q = abs(p) - b;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = UV * u_size;
	vec2 th = u_track.zw * 0.5;
	vec2 q = p - u_track.xy - th;
	vec2 s = q + vec2(q.y * 0.16, 0.0);
	float card = sd_box(s, th + vec2(17.0, 11.0));
	float track = sd_box(s, th + vec2(6.0, 0.0));
	float each = u_track.z / 24.0;
	float tick = 1.0 - smoothstep(0.4, 1.4, abs(fract(q.x / each + 0.5) - 0.5) * each);
	float off = abs(q.y) - th.y;
	vec3 c = mix(CARD, INK, tick * step(3.0, off) * step(off, 7.0) * step(abs(q.x), th.x + 1.0) * 0.4);
	c = mix(c, UNDER, 1.0 - smoothstep(-0.5, 0.5, track));
	COLOR = vec4(c, 0.95 * (1.0 - smoothstep(-0.5, 0.5, card)));
}
