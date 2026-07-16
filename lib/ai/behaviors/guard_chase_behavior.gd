class_name GuardChaseBehavior
extends MovementBehaviorBase

## 守卫-追击移动行为包（Node，第二层）。
##
## 状态：guard → chase → return → guard
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。
##
## 工厂负责注入：
##   states["guard"]   = GuardState
##   states["chase"]   = ChaseState
##   states["move_to"] = MoveToState
##   transitions = [
##     HitTransition     (from="guard",   to="chase"),
##     DistanceTransition(from="chase",   to="move_to", threshold=disengage_range,
##                        comparator="greater", hold_duration=disengage_delay),
##     ArrivedTransition (from="move_to", to="guard",   arrival_threshold=...),
##   ]

# ══════════════════════════════════════════════════════════════
# 初始化
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	initial_state = "guard"
	super._ready()

# ══════════════════════════════════════════════════════════════
# setup 副作用
# ══════════════════════════════════════════════════════════════

func _on_setup(target_node: Node2D, origin_x: float) -> void:
	# ChaseState 需要目标引用
	var chase := states.get("chase") as ChaseState
	if chase != null:
		chase.target = target_node
	# MoveToState 需要目标点 X 坐标（用于计算移动方向）
	var move_to := states.get("move_to") as MoveToState
	if move_to != null:
		move_to.target_x = origin_x
	# ArrivedTransition 需要守卫点 X 坐标（用于到达判定）
	for t in transitions:
		if t is ArrivedTransition:
			(t as ArrivedTransition).target_x = origin_x

# ══════════════════════════════════════════════════════════════
# 进入状态副作用
# ══════════════════════════════════════════════════════════════

func _on_enter_state(state_name: String) -> void:
	if state_name == "guard":
		# 恢复守卫朝向
		var guard := states.get("guard") as GuardState
		var host := get_parent() as Entity
		if guard != null and host != null:
			guard.apply_facing(host)

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

func _draw_state_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	# 当前状态绘制自身图形（守卫菱形、返回路径等）
	if _current_state != null:
		_current_state.draw_debug(canvas, host_position)
	# 追击状态额外绘制追击箭头（ChaseState.draw_debug 仅有箭头，与守卫/返回图形分离）
	if _current_state_name == "chase":
		var chase := states.get("chase") as ChaseState
		if chase != null:
			chase.draw_debug(canvas, host_position)
