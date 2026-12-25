shader_type canvas_item;
// 봉화가 꺼진 그림과 켜진 그림을 섞는다. 밝기는 tools/build_*.py에서 맞춰 두었다.

uniform sampler2D lit_texture : filter_linear;
uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform float lit_gain = 2.6;
// 봉화가 꺼졌을 때 달빛으로 보이는 밝기. 불빛의 세기에는 영향을 주지 않는다.
// 적이 딛고 선 바닥은 평소에도 보여야 공중에 뜬 것처럼 보이지 않는다.
uniform float moon_wall = 1.5;
uniform float moon_floor = 2.6;
// 적이 선 자리에 고이는 달빛. 발과 그림자가 또렷이 보이게 한다.
uniform float moon_pool = 4.6;
uniform vec2 pool_center = vec2(0.52, 0.645);
// 불꽃이나 물에 비친 빛이 그려진 영역. 왼쪽, 위, 오른쪽, 아래(UV).
uniform vec4 flame_box = vec4(0.38, -0.1, 0.62, 0.073);

vec3 moonlight(vec2 uv) {
	vec2 away = (uv - pool_center) / vec2(0.36, 0.115);
	float ground = smoothstep(0.44, 0.52, uv.y);
	// 고인 달빛은 색이 옅다. 어둠의 남색이 그대로 밝아지면 바닥만 파랗게 튄다.
	vec3 pool = moon_pool * exp(-dot(away, away)) * vec3(1.25, 1.05, 0.72);
	return mix(mix(vec3(moon_wall), moon_floor + pool, ground), vec3(1.0), lit);
}

void fragment() {
	// 그 영역만 일렁이게 한다.
	vec2 from_edge = min(UV - flame_box.xy, flame_box.zw - UV);
	float flame = smoothstep(0.0, 0.07, from_edge.x) * smoothstep(0.0, 0.03, from_edge.y);
	vec2 sway = vec2(sin(TIME * 9.0 + UV.y * 160.0), sin(TIME * 7.0 + UV.x * 90.0)) * vec2(0.006, 0.003) * flame;
	vec3 off = texture(TEXTURE, UV).rgb;
	vec3 on = texture(lit_texture, UV + sway).rgb * lit_gain;
	COLOR = vec4(mix(off, on, lit) * moonlight(UV), 1.0);
}

void light() {
	LIGHT = vec4(COLOR.rgb / moonlight(UV) * LIGHT_COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
}
