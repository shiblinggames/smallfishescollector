shader_type canvas_item;
// A PAINTED PANEL (game/paper.gd): the menus' ground since Kong, 2026-12-28
// ("the paper UI look also doesn't match the new art style"). Flat paint, a
// barely lighter pass of the brush across it, and an ink outline drawn with a
// loaded brush: thick here, thin there, a little unsteady. No grain, stain or
// torn edge. With u_wash it is a dab of paint instead (behind an item's art):
// one flat tone and a lighter one, frayed along the stroke.
#include "res://game/fx/menu_sea.gdshaderinc"

uniform vec2 u_size = vec2(400.0, 300.0);
uniform vec4 u_paper : source_color = vec4(0.91, 0.855, 0.73, 1.0);
uniform vec4 u_wash : source_color = vec4(0.0);
uniform float u_inset = 7.0;
uniform float u_seed = 0.0;
uniform vec4 u_ink : source_color = vec4(0.14, 0.10, 0.08, 1.0);

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = UV * u_size;
	vec2 s = px + u_seed * 137.0;
	// Along the brush: the sea's own slant.
	vec2 st = vec2(dot(s, vec2(0.978, 0.208)), dot(s, vec2(-0.208, 0.978)));
	float bris = vnoise(vec2(st.x * 0.025, st.y * 0.55)) - 0.5;
	if (u_wash.a > 0.0) {
		vec2 c = (UV - 0.5) * 2.0;
		float r = length(c * vec2(0.94, 1.12)) + (vnoise(st * vec2(0.020, 0.045)) - 0.5) * 0.30 + bris * 0.22;
		float body = 1.0 - smoothstep(0.78, 0.81, r);
		float lit = smoothstep(0.48, 0.54, vnoise(st * vec2(0.016, 0.060) + 9.0) + bris * 0.30);
		COLOR = vec4(mix(sea_tone(u_paper.rgb), u_wash.rgb, 0.34 - lit * 0.10), body * u_wash.a);
	} else {
		vec2 h = u_size * 0.5 - u_inset * 0.6;
		vec2 q = abs(px - u_size * 0.5) - h + 13.0;
		float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 13.0;
		d += (vnoise(s * 0.018) - 0.5) * 2.4 + (vnoise(s * 0.07) - 0.5) * 0.7;
		vec3 col = sea_panel(u_paper.rgb, px, u_size.y, u_seed);
		float wide = 2.6 + (vnoise(s * 0.012 + 40.0) - 0.4) * 1.8;
		col = mix(u_ink.rgb * mix(vec3(1.0), sea_tone(vec3(0.12)) / 0.12, 0.7), col, smoothstep(wide - 0.6, wide + 0.6, -d));
		COLOR = vec4(col, (1.0 - smoothstep(-0.7, 0.7, d)) * u_paper.a);
	}
}
