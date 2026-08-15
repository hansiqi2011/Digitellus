class_name DistanceTransition
extends AITransition

## 距离触发转换（Resource）。
##
## 当宿主与目标的距离满足 comparator 条件时触发。
## 可选 hold_duration：条件需持续满足指定秒数才真正触发（防抖，用于脱离追击场景）。
##
## JSON 配置示例：
##   { "type": "distance", "from": "patrol", "to": "chase",
##     "threshold": 200.0, "comparator": "less" }
##
##   { "type": "distance", "from": "chase", "to": "return",
##     "threshold": 500.0, "comparator": "greater", "hold_duration": 2.0 }

# ══════════════════════════════════════════════════════════════
# 配置参数
# ══════════════════════════════════════════════════════════════

## SCHEMA 用于 ConfigLoader，对应 JSON 中 transitions[] 中 type=="distance" 的对象。
## from/to 字段由 AITransition 基类持有，在 AIEntityFactory._build_transition() 中单独处理。
static var SCHEMA: Dictionary = {
	"threshold":     { "type": "float",  "default": 300.0  },
	"comparator":    { "type": "String", "default": "less"  },
	"hold_duration": { "type": "float",  "default": 0.0    },
}

## 距离阈值（px）。
@export var threshold: float = 300.0

## 比较方式："less"（距离 < threshold 时触发）/ "greater"（距离 > threshold 时触发）。
@export_enum("less", "greater") var comparator: String = "less"

## 条件需持续满足的时长（s）。0 = 即时触发（无防抖）。
@export var hold_duration: float = 0.0

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _hold_timer: float = 0.0

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func should_trigger(host_position: Vector2, delta: float) -> bool:
	if target == null:
		return false
	var dist := host_position.distance_to(target.global_position)
	var condition_met := (dist < threshold) if comparator == "less" else (dist > threshold)
	if not condition_met:
		_hold_timer = 0.0
		return false
	if hold_duration <= 0.0:
		return true
	_hold_timer += delta
	if _hold_timer >= hold_duration:
		_hold_timer = 0.0
		return true
	return false

func reset() -> void:
	_hold_timer = 0.0

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

# less（接近触发）：暖黄色；greater（脱离触发）：冷蓝色
const _COLOR_LESS:         Color = Color(1.0, 0.85, 0.1, 0.12)
const _COLOR_LESS_RIM:     Color = Color(1.0, 0.85, 0.1, 0.70)
const _COLOR_GREATER:      Color = Color(0.3, 0.75, 1.0, 0.10)
const _COLOR_GREATER_RIM:  Color = Color(0.3, 0.75, 1.0, 0.65)
const _COLOR_HOLD_ARC:     Color = Color(1.0, 0.45, 0.1, 0.90)  # 橙色：计时进度弧

func _draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	var fill := _COLOR_LESS     if comparator == "less" else _COLOR_GREATER
	var rim  := _COLOR_LESS_RIM if comparator == "less" else _COLOR_GREATER_RIM
	canvas.draw_circle(Vector2.ZERO, threshold, fill)
	canvas.draw_arc(Vector2.ZERO, threshold, 0.0, TAU, 64, rim, 1.5)
	# hold_duration > 0 时，在圆内侧叠加弧线显示计时进度（从顶部顺时针）
	if hold_duration > 0.0 and _hold_timer > 0.0:
		var progress := clampf(_hold_timer / hold_duration, 0.0, 1.0)
		var end_angle := -PI * 0.5 + progress * TAU  # 从 12 点钟方向顺时针
		var arc_r := threshold - 4.0
		canvas.draw_arc(Vector2.ZERO, arc_r, -PI * 0.5, end_angle, 48, _COLOR_HOLD_ARC, 3.0)
