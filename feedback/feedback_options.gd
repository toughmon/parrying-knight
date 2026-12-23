class_name FeedbackOptions
extends Resource
## 플레이어가 끄거나 줄일 수 있는 연출. 0이면 끔.

const LABELS := {
	&"shake": "화면 흔들림",
	&"flash": "번쩍임",
	&"vibration": "진동",
	&"sound": "소리",
}

@export_range(0, 1, 0.1) var shake := 1.0
@export_range(0, 1, 0.1) var flash := 1.0
@export_range(0, 1, 0.1) var vibration := 1.0
@export_range(0, 1, 0.1) var sound := 1.0
