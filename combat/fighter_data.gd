class_name FighterData
extends Resource
## 플레이어 캐릭터 하나. 하트와 판정 폭, 헛침 경직은 모두 같고, 균형을 깎는 방식만 다르다.
## 기본값은 기사의 규칙이다. 누구를 골라도 승률은 비슷해야 하며 테스트가 확인한다.

const LABELS := {
	&"perfect_damage": "Perfect 피해",
	&"good_damage": "Good 피해",
	&"counter_every": "반격까지 공명",
	&"counter_damage": "반격 피해",
}

## 고른 캐릭터를 저장할 때 쓰는 이름.
@export var id := &""
@export var display_name := ""
## 메인 화면에 보여 줄 싸우는 방식 한 줄.
@export var style := ""
@export var sheet: PoseSheet
## 부러진 칼끝에 남은 불씨. 투명하면 그리지 않는다.
@export var ember := Color.TRANSPARENT
## 별을 모두 이만큼 모으면 합류한다. 0이면 처음부터 고를 수 있다.
@export_range(0, 200, 1) var stars := 0
@export_group("Rules")
@export_range(0, 10, 0.5) var perfect_damage := 3.0
@export_range(0, 10, 0.5) var good_damage := 1.0
## 공명이 이만큼 쌓일 때마다 스스로 반격한다.
@export_range(2, 10, 1) var counter_every := 5
@export_range(0, 20, 0.5) var counter_damage := 6.0
## Good으로 막아도 공명이 이어지고 쌓인다. 아니면 Good에 끊긴다.
@export var good_resonates := false
