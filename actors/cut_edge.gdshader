shader_type canvas_item;
render_mode unshaded, blend_add;
// 베인 단면을 따라 남는 빛. 그림이 있는 곳에만 보인다. 좌표는 시트의 픽셀이다.

uniform vec2 cut_point;
uniform vec2 cut_normal = vec2(0.0, 1.0);
uniform float width = 16.0;
uniform vec4 glow : source_color = vec4(1.0, 0.86, 0.6, 1.0);

void fragment() {
	float away = abs(dot(UV / TEXTURE_PIXEL_SIZE - cut_point, cut_normal));
	COLOR = vec4(glow.rgb, COLOR.a * exp(-away * away / (width * width)));
}
