class_name MoveToState
extends AIState

## 移动到目标点决策器（Resource）。
## 引导宿主朝 target_x 水平移动，返回移动方向。
##
## 注意：到达判定由 ArrivedTransition 负责，此类职责仅限于
## "计算朝目标点的移动方向"，与具体场景语义（返回守卫点等）无关。

# ══════════════════════════════════════════════════════════════
# 配置参数（由行为包在 setup() 中注入）
# ══════════════════════════════════════════════════════════════

## 目标点 X 坐标（世界坐标）。
var target_x: float = 0.0

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_MOVE_TO:     Color = Color(0.9, 0.6, 0.1, 0.5)
const _COLOR_MOVE_TO_RIM: Color = Color(0.9, 0.6, 0.1, 0.9)

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func get_dir(host_position: Vector2) -> float:
	var dx := target_x - host_position.x
	# 极近时停止（ArrivedTransition 会在同帧触发状态切换）
	if abs(dx) < 1.0:
		return 0.0
	return sign(dx)

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	var local_x := target_x - host_position.x
	canvas.draw_circle(Vector2(local_x, 0.0), 6.0, _COLOR_MOVE_TO)
	canvas.draw_arc(Vector2(local_x, 0.0), 6.0, 0.0, TAU, 16, _COLOR_MOVE_TO_RIM, 1.5)
	canvas.draw_dashed_line(Vector2.ZERO, Vector2(local_x, 0.0), _COLOR_MOVE_TO_RIM, 1.0, 8.0)
