shader_type canvas_item;
render_mode unshaded;
// 바닥에 드리우는 그림자. 그림의 빨강은 몸 전체, 초록은 발바닥이 닿은 곳이다.

uniform vec2 channel = vec2(1.0, 0.0);

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	COLOR = vec4(0.0, 0.003, 0.012, dot(ink.rg, channel) * COLOR.a);
}
