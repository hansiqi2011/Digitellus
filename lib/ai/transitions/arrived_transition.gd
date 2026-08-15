class_name ArrivedTransition
extends AITransition

## 到达目标点触发转换（Resource）。
##
## 宿主水平坐标与 target_x 的距离 < arrival_threshold 时触发。
## 用于 return → guard 这类"走到目的地才切换"的状态转换。
## target_x 由行为包在 setup() 后写入（守卫点 X 坐标）。
##
## JSON 配置示例：
##   { "type": "arrived", "from": "return", "to": "guard", "arrival_threshold": 8.0 }

# ══════════════════════════════════════════════════════════════
# 配置参数
# ══════════════════════════════════════════════════════════════

func get_own_schema() -> Dictionary:
	return {
		"arrival_threshold": { "type": "float", "default": 8.0 },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 到达判定阈值（px）。
@export var arrival_threshold: float = 8.0

# ══════════════════════════════════════════════════════════════
# 运行时参数（由行为包在 setup() 中写入）
# ══════════════════════════════════════════════════════════════

## 目标点世界 X 坐标。
var target_x: float = 0.0

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func should_trigger(host_position: Vector2, _delta: float) -> bool:
	return abs(host_position.x - target_x) < arrival_threshold

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

const _COLOR_ZONE:     Color = Color(0.2, 0.9, 0.4, 0.20)
const _COLOR_ZONE_RIM: Color = Color(0.2, 0.9, 0.4, 0.80)
const _COLOR_TARGET:   Color = Color(0.2, 0.9, 0.4, 0.90)

func _draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	var local_x := target_x - host_position.x
	# 到达区域：目标点左右各 arrival_threshold 的竖条
	var rect := Rect2(local_x - arrival_threshold, -24.0, arrival_threshold * 2.0, 24.0)
	canvas.draw_rect(rect, _COLOR_ZONE)
	canvas.draw_rect(rect, _COLOR_ZONE_RIM, false, 1.5)
	# 目标点十字
	var tp := Vector2(local_x, 0.0)
	canvas.draw_line(tp + Vector2(-8, 0), tp + Vector2(8,  0), _COLOR_TARGET, 2.0)
	canvas.draw_line(tp + Vector2(0, -8), tp + Vector2(0,  8), _COLOR_TARGET, 2.0)
