shader_type canvas_item;
// 제목 글자. 강철빛 글자 위로 이따금 섬광이 지나가고, 칼자국을 따라 둘로 갈라진다.
// 같은 글자를 두 번 놓고 한쪽씩 그린다.

uniform vec2 size = vec2(1000.0, 240.0);
// 칼자국의 어느 쪽을 그릴지. 1은 위, -1은 아래.
uniform float side = 1.0;
uniform float slope = 0.17;
uniform vec3 bright : source_color = vec3(0.94, 0.96, 1.0);
uniform vec3 deep : source_color = vec3(0.44, 0.53, 0.72);
uniform vec3 ember : source_color = vec3(1.0, 0.6, 0.24);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 from_center = at - size * 0.5;
	float below = dot(from_center, normalize(vec2(slope, 1.0)));
	// 외곽선은 어두우므로 그대로 두고, 흰 글자에만 색을 입힌다.
	float face = smoothstep(0.3, 0.9, COLOR.r);
	vec3 steel = mix(bright, deep, smoothstep(0.28, 0.78, at.y / size.y));
	float sweep = at.x / size.x + at.y / size.y * 0.25 - (fract(TIME / 5.0) * 3.0 - 0.4);
	steel += vec3(1.0, 0.85, 0.6) * exp(-sweep * sweep * 260.0) * 0.8;
	steel = mix(steel, ember * 1.5, exp(-abs(below) / 6.0));
	COLOR.rgb = mix(COLOR.rgb, steel, face);
	COLOR.a *= clamp(0.5 - below * side, 0.0, 1.0);
}
