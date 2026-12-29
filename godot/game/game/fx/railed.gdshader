shader_type canvas_item;
// STANDING BEHIND THE RAIL (game/helmsman.gd): whoever is aboard is hidden
// below the near rail's top edge, which runs through three points given as
// shares of the ship's picture. to_ship takes a corner of this sprite to that
// share.
uniform mat3 to_ship;
uniform vec2 a;
uniform vec2 b;
uniform vec2 c;
varying vec2 at;

void vertex() {
	at = (to_ship * vec3(VERTEX, 1.0)).xy;
}

void fragment() {
	float rail = at.x < b.x ? mix(a.y, b.y, (at.x - a.x) / (b.x - a.x)) : mix(b.y, c.y, (at.x - b.x) / (c.x - b.x));
	float px = max(fwidth(at.y), 0.0001);
	// The rail's shade on them, just over it.
	COLOR.rgb *= mix(0.72, 1.0, smoothstep(0.0, 0.03, rail - at.y));
	COLOR.a *= smoothstep(-px, px, rail - at.y);
}
