shader_type canvas_item;
render_mode unshaded;
// 빛이 없어도 보이는 차가운 윤곽선. 성문 뒤 왼쪽 위의 달이 비춘 쪽만 밝고, 바닥에 닿은 발로 갈수록 사라진다.

uniform vec4 rim_color : source_color = vec4(0.42, 0.56, 0.82, 1.0);
uniform float width = 2.4;
uniform float foot_y = 1.0;
// 그림을 좌우로 뒤집었으면 -1. 달빛의 방향은 뒤집히지 않는다.
uniform float side = 1.0;
// 밝은 보라색 불꽃이 스스로 빛나는 정도. 0이면 윤곽선만 그린다.
uniform float glow = 0.0;

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * width;
	float near = 0.0;
	float far = 0.0;
	vec2 outward = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7853982;
		vec2 dir = vec2(cos(angle), sin(angle));
		float open = 1.0 - texture(TEXTURE, UV + dir * px).a;
		near = max(near, open);
		outward += dir * open;
		far += 1.0 - texture(TEXTURE, UV + dir * px * 2.6).a;
	}
	float facing = dot(normalize(outward + vec2(0.0001)), normalize(vec2(-0.55 * side, -0.85)));
	float moonlit = mix(0.2, 1.0, smoothstep(-0.5, 0.8, facing));
	float stroke = near * 0.75 + min(far / 8.0, 1.0) * 0.5;
	// 원화의 붓 자국을 따라 끊겼다 이어지게 해서 고른 선으로 보이지 않게 한다.
	float grain = 0.6 + 1.6 * dot(paint.rgb, vec3(0.3, 0.4, 0.3));
	float up = (foot_y - UV.y) / (TEXTURE_PIXEL_SIZE.y * 600.0);
	float grounded = mix(0.12, 1.0, smoothstep(-0.02, 0.3, up));
	float rim = rim_color.a * COLOR.a * min(stroke * moonlit * grain, 1.0) * grounded;
	float flame = glow * COLOR.a * smoothstep(0.45, 0.85, paint.b) * smoothstep(0.1, 0.3, paint.b - paint.g);
	float cover = flame + rim * (1.0 - flame);
	COLOR = vec4((paint.rgb * flame + rim_color.rgb * rim * (1.0 - flame)) / max(cover, 0.0001), cover);
}
