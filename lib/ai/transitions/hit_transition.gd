class_name HitTransition
extends AITransition

## 被击触发转换（Resource）。
##
## 宿主被攻击时触发（一次性标志位，由行为包调用 notify_hit() 置位）。
## 用于 guard → chase 这类"被打才反应"的状态转换。
##
## JSON 配置示例：
##   { "type": "hit", "from": "guard", "to": "chase" }

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _hit_flag: bool = false

# ══════════════════════════════════════════════════════════════
# 外部接口
# ══════════════════════════════════════════════════════════════

## 由行为包在收到 hit_received 信号时调用，置位触发标志。
func notify_hit() -> void:
	_hit_flag = true

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func should_trigger(_host_position: Vector2, _delta: float) -> bool:
	if _hit_flag:
		_hit_flag = false
		return true
	return false

func reset() -> void:
	_hit_flag = false

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

# 待机：暗红菱形；被击后一帧：亮红高亮
const _COLOR_IDLE:    Color = Color(0.9, 0.2, 0.2, 0.45)
const _COLOR_IDLE_RIM:Color = Color(0.9, 0.2, 0.2, 0.85)
const _COLOR_HIT:     Color = Color(1.0, 0.9, 0.1, 0.95)  # 被击瞬间高亮黄

const _ICON_SIZE: float = 10.0
const _OFFSET: Vector2 = Vector2(28.0, -48.0)  # 显示在宿主右上方，与 GuardState 图形错开

func _draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	var fill := _COLOR_HIT if _hit_flag else _COLOR_IDLE
	var rim  := _COLOR_HIT if _hit_flag else _COLOR_IDLE_RIM
	var s := _ICON_SIZE
	# 菱形四顶点
	var pts := PackedVector2Array([
		_OFFSET + Vector2(0,   -s),
		_OFFSET + Vector2(s,    0),
		_OFFSET + Vector2(0,    s),
		_OFFSET + Vector2(-s,   0),
	])
	canvas.draw_colored_polygon(pts, fill)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), rim, 1.5)
	# 闪电符号（竖线 + 斜线）表示"电击/被打"语义
	canvas.draw_line(_OFFSET + Vector2(2, -s * 0.6), _OFFSET + Vector2(-2, 0.0),      rim, 1.5)
	canvas.draw_line(_OFFSET + Vector2(-2, 0.0),     _OFFSET + Vector2(2,  s * 0.6),  rim, 1.5)
