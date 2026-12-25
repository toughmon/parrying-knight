class_name KingSword
## 보스에게서 조각을 되찾을 때마다 길어지는 왕의 검. 조각이 없으면 0단계, 다섯을 모두 찾으면 온전하다.

const TEXTURE := preload("res://assets/sprites/sword.png")
## 시트에 여섯 단계가 손잡이를 맞춰 나란히 있다.
const CELL := Vector2(272, 1172)
const SHARDS := 5
## 단계마다 칼날의 끝이 있는 높이.
const TOPS: Array[float] = [508.0, 308.0, 170.0, 57.0, 5.0, 2.0]
## 어둡게 그려진 강철을 밝힌다.
const STEEL := Color(1.55, 1.55, 1.6)


## foot은 손잡이 끝이 놓일 곳, height는 온전한 검의 키.
static func draw(on: CanvasItem, shards: int, foot: Vector2, height: float, tint := STEEL) -> void:
	_draw_part(on, shards, 0.0, CELL.y, foot, height, tint)


## shards번째 조각. 앞 단계의 부러진 면과 조금 겹친다.
static func draw_shard(on: CanvasItem, shards: int, foot: Vector2, height: float, tint: Color) -> void:
	var top := TOPS[shards]
	_draw_part(on, shards, top, maxf(TOPS[shards - 1] + 60.0, top + 220.0), foot, height, tint)


static func _draw_part(on: CanvasItem, shards: int, top: float, bottom: float, foot: Vector2, height: float, tint: Color) -> void:
	var grow := height / CELL.y
	var part := Rect2(CELL.x * shards, top, CELL.x, bottom - top)
	on.draw_texture_rect_region(TEXTURE, Rect2(foot + Vector2(-CELL.x / 2.0, top - CELL.y) * grow, part.size * grow), part, tint)
