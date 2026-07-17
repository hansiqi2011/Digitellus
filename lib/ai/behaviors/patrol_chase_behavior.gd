class_name PatrolChaseBehavior
extends MovementBehaviorBase

## 巡逻-追击移动行为包（Node，第二层）。
##
## 状态：patrol ↔ chase
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。
##
## 工厂负责注入：
##   states["patrol"] = PatrolState
##   states["chase"]  = ChaseState
##   transitions = [
##     DistanceTransition(from="patrol", to="chase", threshold=trigger_range, comparator="less"),
##     DistanceTransition(from="chase",  to="patrol", threshold=disengage_range, comparator="greater"),
##   ]

# ══════════════════════════════════════════════════════════════
# 初始化
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	initial_state = "patrol"
	super._ready()

# ══════════════════════════════════════════════════════════════
# setup 副作用
# ══════════════════════════════════════════════════════════════

func _on_setup(target_node: Node2D, origin_x: float) -> void:
	# PatrolState 需要 patrol_origin（守卫点 X 坐标）
	var patrol := states.get("patrol") as PatrolState
	if patrol != null:
		patrol.patrol_origin = origin_x
	# ChaseState 需要目标引用
	var chase := states.get("chase") as ChaseState
	if chase != null:
		chase.target = target_node

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

func _draw_extra_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	# 追击状态：叠加追击箭头（基类已绘制当前 state 图形，此处仅补充箭头）
	if _current_state_name == "chase":
		var chase := states.get("chase") as ChaseState
		if chase != null:
			chase.draw_debug(canvas, host_position)
