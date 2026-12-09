shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float roll = 0.0;

void fragment() {
	vec2 half_extent = 0.5 / SCREEN_PIXEL_SIZE;
	vec2 position = (SCREEN_UV - 0.5) / SCREEN_PIXEL_SIZE;
	float c = cos(roll);
	float s = sin(roll);
	float fit = c + abs(s) * max(half_extent.x / half_extent.y, half_extent.y / half_extent.x);
	vec2 sample_pixel = mat2(vec2(c,s), vec2(-s,c)) * position / fit;
	COLOR = vec4(texture(scene, vec2(0.5) + sample_pixel * SCREEN_PIXEL_SIZE).rgb, 1.0);
}
