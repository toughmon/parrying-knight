class_name EnemyData
extends Resource
## 적 하나. 새 적은 자세 시트와 공격 리소스를 묶어 이 파일만 추가하면 된다.

const LABELS := {
	&"posture_max": "균형",
}

## 기록을 저장할 때 쓰는 이름. 바꾸면 기록이 새로 시작된다.
@export var id := &""
@export var display_name := ""
## 싸우는 무대. 보스의 뒤 단계에는 비워 둔다.
@export var chapter: ChapterData
@export_range(3, 90, 3) var posture_max := 12.0
## 첫 공격은 항상 맨 앞의 것이고, 그 뒤로는 섞여 나온다.
@export var patterns: Array[AttackPattern] = []
@export var sheet: PoseSheet
@export var tint := Color.WHITE
@export var eye_color := Color(0.62, 0.86, 1.0)
## 무거운 무기일수록 섬광과 휘두르는 소리가 낮다.
@export_range(0.5, 1.5, 0.01) var weapon_pitch := 1.0
@export_group("Boss")
## 균형이 무너지면 처형 대신 이 단계로 넘어간다. 공명은 이어지고 하트는 하나 되찾는다.
@export var next_phase: EnemyData
## 난전. 균형이 finale_below 이하가 되면 바로 한 번 나오고, 그 뒤로는 다른 공격과 섞인다.
@export var finale: AttackPattern
@export var finale_below := 0.0


## 이 적의 모든 단계.
func phases() -> Array[EnemyData]:
	var all: Array[EnemyData] = [self]
	while all[-1].next_phase:
		all.append(all[-1].next_phase)
	return all


func all_patterns() -> Array[AttackPattern]:
	var all := patterns.duplicate()
	if finale:
		all.append(finale)
	return all
