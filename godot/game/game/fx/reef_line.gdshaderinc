// The reef's line and spread and the anchorage's wall, as game/north.gd has
// them (reef_y, reef_half, edge_r): change both or neither.
float reef_y(float x, float wall) {
	float ax = abs(x);
	float far = smoothstep(4900.0, 8200.0, ax);
	float near = (1.0 - smoothstep(3300.0, 4700.0, ax)) * smoothstep(1000.0, 2300.0, abs(x + 900.0));
	float s = 0.5 + 0.275 * sin(x / 3100.0 + 0.6) + 0.15 * sin(x / 1270.0 + 2.2) + 0.075 * sin(x / 520.0 + 4.1);
	return wall + far * 1550.0 * s - near * 420.0 * s;
}

float reef_half(float x) {
	float s = 0.5 + 0.3 * sin(x / 1630.0 + 1.3) + 0.2 * sin(x / 690.0 + 5.0);
	return 75.0 + 230.0 * s * smoothstep(900.0, 2200.0, abs(x + 900.0));
}

// d: from the anchorage's middle.
float edge_r(vec2 d, float r) {
	float t = atan(d.x, -d.y) / 1.5707963;
	t = clamp(t, -1.1, 1.1);
	return r + 800.0 * (1.0 - smoothstep(0.24, 0.44, abs(t))) + smoothstep(0.16, 0.44, abs(t)) * (420.0 + 480.0 * sin(t * 4.1 + 2.4) + 230.0 * sin(t * 9.7 + 0.6) + 90.0 * sin(t * 23.0));
}
