class_name ChaseState
extends AIState

## 追击状态（Resource）。
## 每帧朝目标方向输出移动指令。
## 纯计算，无切换检测逻辑（切换由 MovementBehavior 负责）。

# ══════════════════════════════════════════════════════════════
# 运行时状态（由行为包在 setup() 中注入）
# ══════════════════════════════════════════════════════════════

## 追击目标节点，由 MovementBehavior 在 setup() 中推送。
var target: Node2D = null

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_SIGHT: Color = Color(0.4, 0.8, 1.0, 0.35)
const _COLOR_SIGHT_RIM: Color = Color(0.4, 0.8, 1.0, 0.9)

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func get_dir(host_position: Vector2) -> float:
	if target == null:
		return 0.0
	return sign(target.global_position.x - host_position.x)

## 绘制视线范围圆（以宿主为圆心）。
## trigger_range 由行为包传入，状态自身不持有该值。
func draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	pass

## 带范围参数的绘制重载，由 MovementBehavior 调用。
func draw_debug_with_range(canvas: CanvasItem, trigger_range: float) -> void:
	canvas.draw_circle(Vector2.ZERO, trigger_range, _COLOR_SIGHT)
	canvas.draw_arc(Vector2.ZERO, trigger_range, 0.0, TAU, 48, _COLOR_SIGHT_RIM, 1.5)
