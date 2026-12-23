shader_type canvas_item;
// 어둡게 그려진 원화를 밝혀 둔다. 어둡게 만드는 일은 조명이 맡는다.

uniform float gamma = 0.8;
uniform float gain = 1.6;
// 색을 조금 빼서 돌로 된 배경과 같은 공기 속에 있어 보이게 한다. 청록은 환영 공격의 색이라 특히 튀면 안 된다.
uniform float fade = 0.45;
// 불빛이 없을 때 달빛으로 보이는 밝기. 배경처럼 몸도 희미하게 보여야 오려 붙인 것 같지 않다.
uniform float moon = 2.3;
uniform float lit : hint_range(0.0, 1.0) = 0.0;
// 시트 위에서 발이 놓인 높이(UV). 발목은 바닥의 그늘에 잠긴다.
uniform float foot_y = 1.0;
uniform float side = 1.0;

void fragment() {
	float up = (foot_y - UV.y) / (TEXTURE_PIXEL_SIZE.y * 600.0);
	vec3 bright = pow(COLOR.rgb, vec3(gamma)) * gain * mix(0.5, 1.0, smoothstep(0.0, 0.28, up));
	COLOR.rgb = mix(bright, vec3(dot(bright, vec3(0.3, 0.5, 0.2))), fade) * mix(moon, 1.1, lit);
}

void light() {
	LIGHT = vec4(COLOR.rgb / mix(moon, 1.1, lit) * LIGHT_COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
}
