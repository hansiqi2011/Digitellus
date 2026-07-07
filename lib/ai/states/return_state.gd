class_name ReturnState
extends AIState

## 返回决策器（Resource）。
## 引导宿主向守卫点（guard_origin）移动，抵达后通知行为包切换回 Guard 状态。
## 抵达判定：宿主与守卫点水平距离 < arrival_threshold。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 AIEntityFactory / GuardChaseBehavior 写入）
# ══════════════════════════════════════════════════════════════

## 守卫点 X 坐标（世界坐标），由行为包在 setup() 中注入。
var guard_origin_x: float = 0.0

## 抵达判定阈值（px），距守卫点水平距离小于此值视为到达。
@export var arrival_threshold: float = 8.0

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 宿主抵达守卫点时发出，通知行为包切换回 guard 状态。
signal arrived_at_guard_point

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_RETURN: Color = Color(0.9, 0.6, 0.1, 0.5) # 橙色半透明
const _COLOR_RETURN_RIM: Color = Color(0.9, 0.6, 0.1, 0.9) # 橙色实线

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func get_dir(host_position: Vector2) -> float:
	var dx := guard_origin_x - host_position.x
	if abs(dx) < arrival_threshold:
		arrived_at_guard_point.emit()
		return 0.0
	return sign(dx)

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	# 守卫点位置（本地坐标）
	var target_local_x := guard_origin_x - host_position.x
	# 目标点小圆
	canvas.draw_circle(Vector2(target_local_x, 0.0), 6.0, _COLOR_RETURN)
	canvas.draw_arc(Vector2(target_local_x, 0.0), 6.0, 0.0, TAU, 16, _COLOR_RETURN_RIM, 1.5)
	# 连线（宿主→守卫点）
	canvas.draw_dashed_line(Vector2.ZERO, Vector2(target_local_x, 0.0), _COLOR_RETURN_RIM, 1.0, 8.0)
