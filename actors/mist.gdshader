shader_type canvas_item;
// 바닥에 깔려 흐르는 옅은 안개. 패링의 불빛을 받으면 함께 물든다.

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform float density = 0.42;
uniform float moon = 2.6;

void fragment() {
	float slow = texture(TEXTURE, UV * vec2(1.1, 0.9) + vec2(TIME * 0.012, 0.0)).r;
	float fast = texture(TEXTURE, UV * vec2(2.3, 1.7) - vec2(TIME * 0.021, TIME * 0.004)).r;
	float cloud = smoothstep(0.38, 0.95, slow * 0.65 + fast * 0.45);
	float band = smoothstep(0.0, 0.42, UV.y) * smoothstep(1.0, 0.55, UV.y);
	COLOR = vec4(vec3(0.42, 0.48, 0.58) * mix(moon, 1.0, lit), cloud * band * density);
}

void light() {
	LIGHT = vec4(COLOR.rgb / mix(moon, 1.0, lit) * LIGHT_COLOR.rgb * LIGHT_ENERGY * 0.55, LIGHT_COLOR.a);
}
