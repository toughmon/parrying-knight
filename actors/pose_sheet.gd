class_name PoseSheet
extends Resource
## 캐릭터 한 명의 자세 6장이 담긴 그림과 그 위의 기준점.
## 좌표는 모두 원본 시트(assets/prototype/**/*-pose-sheet.png)의 픽셀이다.

enum Frame { IDLE, WINDUP, HOLD, STRIKE, RECOIL, KNEEL }

## 그림자 그림의 칸 하나(시트 픽셀)와 그 안의 발 위치. tools/cut_sprites.py가 3×2칸, 1/4 크기로 만든다.
const SHADOW_CELL := Vector2(880, 800)
const SHADOW_FOOT := Vector2(440, 700)
const SHADOW_SHRINK := 4.0

@export var texture: Texture2D
## 바닥에 드리우는 그림자. 발이 화면에 나오지 않는 캐릭터는 비워 둔다.
@export var shadow: Texture2D
@export var scale := 1.8
## 빛을 받을 때의 밝기. 원화의 밝기 차이를 맞춘다.
@export var brightness := 1.6
## 보라색 불꽃처럼 어둠 속에서도 스스로 빛나는 정도.
@export var glow := 0.0
## 좌우를 뒤집어 그린다. 적과 기사의 칼이 X자로 맞물리게 할 때 쓴다.
@export var flip := false
## 무기가 맞부딪히는 순간의 자세와, 그 그림에서 접점이 되는 칼날 위의 점.
@export var contact_frame := Frame.STRIKE
@export var contact := Vector2.ZERO
@export var regions: Array[Rect2] = []
## 두 발 사이의 바닥. 자세가 바뀌어도 이 점을 기준으로 선다.
@export var feet: PackedVector2Array
## 자세마다 칼날의 [손잡이 쪽, 끝]. 쌍검이면 네 점이다.
@export var blades: Array[PackedVector2Array] = []
@export var eyes: Array[PackedVector2Array] = []


func shadow_region(frame: Frame) -> Rect2:
	var cell := SHADOW_CELL / SHADOW_SHRINK
	return Rect2(Vector2(frame % 3, frame / 3) * cell, cell)


func blade_count() -> int:
	return blades[Frame.IDLE].size() / 2
