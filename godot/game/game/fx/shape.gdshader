shader_type canvas_item;
// Only a picture's shape, in one flat tone (Side.shape): something not met yet.
uniform vec4 tint : source_color = vec4(0.05, 0.13, 0.17, 0.3);

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * texture(TEXTURE, UV).a);
}
