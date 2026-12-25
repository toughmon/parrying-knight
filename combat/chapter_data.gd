class_name ChapterData
extends Resource
## 챕터 하나의 이름과 무대. 적(EnemyData)이 자기 챕터를 가리킨다.

@export var title := ""
@export var place := ""
@export_group("Stage")
## 봉화가 꺼진 배경과 켜진 배경. 크기가 같아야 한다.
@export var dark: Texture2D
@export var lit: Texture2D
## 그림 위에서 봉화의 위치와, 켜진 그림에서 불꽃이나 물에 비친 빛이 일렁이는 영역(픽셀).
@export var beacon := Vector2.ZERO
@export var flame := Rect2()
