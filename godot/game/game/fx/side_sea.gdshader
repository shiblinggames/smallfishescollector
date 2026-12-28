shader_type canvas_item;
render_mode unshaded;

// THE OPEN SIDE OF A MENU (game/side.gd; Kong, 2026-12-28: "darken and/or blur
// the background slightly when the image is against just the background"): the
// water under it softened and dimmed, and darker still in a wide pool behind
// what is shown there. Nothing else is drawn on it.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 pool = vec2(0.76, 0.5);
uniform float dim = 0.20;
uniform float soft = 2.0;

void fragment() {
	vec2 px = exp2(soft) * SCREEN_PIXEL_SIZE * 0.6;
	// Kept a little inside the picture: its last rows blur into nothing.
	vec2 at = clamp(SCREEN_UV, px * 2.5, 1.0 - px * 2.5);
	vec3 c = textureLod(screen, at, soft).rgb * 0.36;
	c += textureLod(screen, at + px, soft).rgb * 0.16;
	c += textureLod(screen, at - px, soft).rgb * 0.16;
	c += textureLod(screen, at + vec2(px.x, -px.y), soft).rgb * 0.16;
	c += textureLod(screen, at + vec2(-px.x, px.y), soft).rgb * 0.16;
	vec2 d = (UV - pool) * vec2(1.75, 1.0);
	float k = 1.0 - smoothstep(0.05, 0.75, length(d));
	COLOR = vec4(c * (1.0 - dim) * (1.0 - 0.30 * k), 1.0);
}
