class_name AttackPattern
extends Resource
## 공격 하나의 박자. 새 공격은 이 리소스를 추가해서 만든다.

const LABELS := {
	&"windup_ms": "준비 → 접점 (ms)",
	&"glint_lead_ms": "섬광 → 접점 (ms)",
	&"swing_ms": "휘두르는 시간 (ms)",
	&"recovery_ms": "접점 후 회복 (ms)",
}

@export_range(400, 2000, 10) var windup_ms := 800.0
## 무기마다 고정한다. 장검 400ms.
@export_range(150, 900, 10) var glint_lead_ms := 400.0
@export_range(60, 400, 10) var swing_ms := 140.0
@export_range(250, 1200, 10) var recovery_ms := 450.0
