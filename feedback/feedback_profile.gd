class_name FeedbackProfile
extends Resource
## 판정 하나의 타격감 강도. Good, Perfect, 처형, 피격이 각각 하나씩 가진다.

const LABELS := {
	&"hitstop_ms": "화면 정지 (ms)",
	&"shake_px": "흔들림 (px)",
	&"shake_ms": "흔들림 길이 (ms)",
	&"zoom": "확대 비율",
	&"recoil": "적이 튕기는 정도",
	&"spark_count": "불꽃 개수",
	&"spark_speed": "불꽃 속도",
	&"flare_px": "접점 섬광 크기",
	&"ring_px": "충격파 크기",
	&"light_radius": "빛 반경",
	&"light_energy": "빛 세기",
	&"light_hold_ms": "빛 유지 (ms)",
	&"light_fade_ms": "빛 사라짐 (ms)",
	&"vibrate_ms": "진동 길이 (ms)",
	&"vibrate_amplitude": "진동 세기",
	&"sound_db": "소리 크기 (dB)",
}

@export_range(0, 300, 5) var hitstop_ms := 50.0
@export_range(0, 60, 1) var shake_px := 4.0
@export_range(50, 800, 10) var shake_ms := 180.0
@export_range(0, 0.15, 0.005) var zoom := 0.0
@export_range(0, 1.5, 0.05) var recoil := 0.35
@export_range(0, 200, 1) var spark_count := 10
@export_range(200, 6000, 50) var spark_speed := 800.0
@export_range(0, 1200, 10) var flare_px := 220.0
@export_range(0, 1400, 10) var ring_px := 0.0
@export_range(100, 2400, 20) var light_radius := 320.0
@export_range(0, 5, 0.1) var light_energy := 1.2
@export_range(0, 1000, 10) var light_hold_ms := 60.0
@export_range(50, 1500, 10) var light_fade_ms := 160.0
@export var light_color := Color(1.0, 0.72, 0.38)
@export_range(0, 150, 1) var vibrate_ms := 15
@export_range(0, 1, 0.05) var vibrate_amplitude := 0.4
@export_range(-30, 6, 1) var sound_db := 0.0
