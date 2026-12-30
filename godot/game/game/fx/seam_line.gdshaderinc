// Where the two seas meet, and the anchorage's edge, as game/north.gd has
// them (seam_y, edge_r): change both or neither.
float seam_y(float x, float wall) {
	float ax = abs(x);
	float far = smoothstep(4900.0, 8200.0, ax);
	float near = (1.0 - smoothstep(3300.0, 4700.0, ax)) * smoothstep(1000.0, 2300.0, abs(x + 900.0));
	float s = 0.5 + 0.275 * sin(x / 3100.0 + 0.6) + 0.15 * sin(x / 1270.0 + 2.2) + 0.075 * sin(x / 520.0 + 4.1);
	return wall + far * 1550.0 * s - near * 1000.0 * s;
}

// d: from the anchorage's middle.
float edge_r(vec2 d, float r) {
	float t = atan(d.x, -d.y) / 1.5707963;
	t = clamp(t, -1.1, 1.1);
	return r + 800.0 * (1.0 - smoothstep(0.24, 0.44, abs(t))) + smoothstep(0.16, 0.44, abs(t)) * (420.0 + 480.0 * sin(t * 4.1 + 2.4) + 230.0 * sin(t * 9.7 + 0.6) + 90.0 * sin(t * 23.0));
}
