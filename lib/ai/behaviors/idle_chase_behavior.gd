class_name IdleChaseBehavior
extends MovementBehaviorBase

## 待机-追击移动行为包（Node，第二层）。
##
## 状态：idle ↔ chase
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。
##
## 工厂负责注入：
##   states["idle"]  = IdleState
##   states["chase"] = ChaseState
##   transitions = [
##     DistanceTransition(from="idle",  to="chase", threshold=trigger_range,   comparator="less"),
##     DistanceTransition(from="chase", to="idle",  threshold=disengage_range, comparator="greater"),
##   ]

# ══════════════════════════════════════════════════════════════
# 初始化
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	initial_state = "idle"
	super._ready()

# ══════════════════════════════════════════════════════════════
# setup 副作用
# ══════════════════════════════════════════════════════════════

func _on_setup(target_node: Node2D, _origin_x: float) -> void:
	# ChaseState 需要目标引用
	var chase := states.get("chase") as ChaseState
	if chase != null:
		chase.target = target_node

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

func _draw_state_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	# 待机图标（始终显示）
	var idle := states.get("idle") as IdleState
	if idle != null:
		idle.draw_debug(canvas, host_position)
	# 追击状态：绘制追击箭头
	if _current_state_name == "chase":
		var chase := states.get("chase") as ChaseState
		if chase != null:
			chase.draw_debug(canvas, host_position)
