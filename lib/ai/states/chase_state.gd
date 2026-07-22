class_name ChaseState
extends AIState

## 追击行为（Resource）。
## 每帧朝目标方向输出移动指令，直接写入 entity.dir。

# ══════════════════════════════════════════════════════════════
# 运行时状态（由行为包在 setup() 中注入）
# ══════════════════════════════════════════════════════════════

## 追击目标节点，由 AIBehavior 在 setup() 中推送。
var target: Node2D = null

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_SIGHT:    Color = Color(0.4, 0.8, 1.0, 0.35)
const _COLOR_SIGHT_RIM: Color = Color(0.4, 0.8, 1.0, 0.9)
const _COLOR_ARROW:    Color = Color(0.4, 0.8, 1.0, 0.95)
const _ARROW_HEAD_LEN: float = 14.0   # 箭头头部长度（px）
const _ARROW_HEAD_ANGLE: float = 0.42 # 箭头翼角（rad，约 24°）

# ══════════════════════════════════════════════════════════════
# AIState 接口
# ══════════════════════════════════════════════════════════════

func tick(_delta: float, entity: Entity) -> void:
	if target == null:
		return
	var d: float = sign(target.global_position.x - entity.global_position.x)
	entity.dir += d
	if d > 0.0:
		entity.facing_right = true
	elif d < 0.0:
		entity.facing_right = false

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

## 绘制追击视线圆（以宿主为圆心，半径由行为包传入）。
## range：触发追击的距离阈值，由行为包从对应 DistanceTransition 读取后传入。
func draw_chase_range(canvas: CanvasItem, trigger_range: float) -> void:
	canvas.draw_circle(Vector2.ZERO, trigger_range, _COLOR_SIGHT)
	canvas.draw_arc(Vector2.ZERO, trigger_range, 0.0, TAU, 48, _COLOR_SIGHT_RIM, 1.5)

## 绘制追击箭头：从宿主（本地原点）指向目标（本地坐标）。
## host_position：宿主世界坐标，用于将目标世界坐标转为本地坐标。
func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	if target == null:
		return
	# 目标在宿主本地坐标系中的位置
	var to := target.global_position - host_position
	if to.length() < 1.0:
		return
	# 箭杆
	canvas.draw_line(Vector2.ZERO, to, _COLOR_ARROW, 2.0)
	# 箭头两翼
	var dir := to.normalized()
	var tip := to
	var wing_l := (dir * _ARROW_HEAD_LEN).rotated(PI - _ARROW_HEAD_ANGLE)
	var wing_r := (dir * _ARROW_HEAD_LEN).rotated(-(PI - _ARROW_HEAD_ANGLE))
	canvas.draw_line(tip, tip + wing_l, _COLOR_ARROW, 2.0)
	canvas.draw_line(tip, tip + wing_r, _COLOR_ARROW, 2.0)
