class_name IdleState
extends AIState

## 待机行为（Resource）。
## 永远不输出移动方向，使宿主原地静止。
## 用于"定点驻守"型敌人的默认移动状态，
## 语义上区别于 patrol_range=0 的退化情况。

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_IDLE: Color = Color(0.8, 0.8, 0.2, 0.5)      # 黄绿色半透明：待机标记
const _COLOR_IDLE_RIM: Color = Color(0.8, 0.8, 0.2, 0.9)  # 黄绿色实线：外框
const _TICK_SIZE: float = 12.0                              # 十字标记大小（px）

# ══════════════════════════════════════════════════════════════
# AIState 接口
# ══════════════════════════════════════════════════════════════

func tick(_delta: float, _entity: Entity) -> void:
	pass  # dir 保持 0，entity 不移动

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

## 绘制定点待机标记：以宿主为圆心的小圆 + 十字线。
func draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	# 小圆
	canvas.draw_circle(Vector2.ZERO, _TICK_SIZE, _COLOR_IDLE)
	canvas.draw_arc(Vector2.ZERO, _TICK_SIZE, 0.0, TAU, 16, _COLOR_IDLE_RIM, 1.5)
	# 十字线
	canvas.draw_line(Vector2(-_TICK_SIZE, 0.0), Vector2(_TICK_SIZE, 0.0), _COLOR_IDLE_RIM, 1.5)
	canvas.draw_line(Vector2(0.0, -_TICK_SIZE), Vector2(0.0, _TICK_SIZE), _COLOR_IDLE_RIM, 1.5)
