class_name ReturnState
extends AIState

## 返回决策器（Resource）。
## 引导宿主向守卫点（guard_origin_x）移动，返回移动方向。
##
## 注意：到达判定已由 ArrivedTransition 负责，此类不再发出信号，
## 职责仅限于"计算朝向守卫点的移动方向"。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 AIEntityFactory / GuardChaseBehavior 写入）
# ══════════════════════════════════════════════════════════════

## 守卫点 X 坐标（世界坐标），由行为包在 setup() 中注入。
var guard_origin_x: float = 0.0

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_RETURN:     Color = Color(0.9, 0.6, 0.1, 0.5)
const _COLOR_RETURN_RIM: Color = Color(0.9, 0.6, 0.1, 0.9)

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func get_dir(host_position: Vector2) -> float:
	var dx := guard_origin_x - host_position.x
	# 极近时停止（ArrivedTransition 会在同帧触发状态切换）
	if abs(dx) < 1.0:
		return 0.0
	return sign(dx)

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	var target_local_x := guard_origin_x - host_position.x
	canvas.draw_circle(Vector2(target_local_x, 0.0), 6.0, _COLOR_RETURN)
	canvas.draw_arc(Vector2(target_local_x, 0.0), 6.0, 0.0, TAU, 16, _COLOR_RETURN_RIM, 1.5)
	canvas.draw_dashed_line(Vector2.ZERO, Vector2(target_local_x, 0.0), _COLOR_RETURN_RIM, 1.0, 8.0)
