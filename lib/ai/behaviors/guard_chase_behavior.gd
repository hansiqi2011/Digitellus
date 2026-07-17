class_name GuardChaseBehavior
extends MovementBehaviorBase

## 守卫-追击移动行为包（Node，第二层）。
##
## 状态：guard → chase → move_to → guard
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。

func _ready() -> void:
	initial_state = "guard"
	super._ready()

func _on_movement_setup(target_node: Node2D, origin_x: float) -> void:
	var chase := states.get("chase") as ChaseState
	if chase != null:
		chase.target = target_node
	var move_to := states.get("move_to") as MoveToState
	if move_to != null:
		move_to.target_x = origin_x
	for t in transitions:
		if t is ArrivedTransition:
			(t as ArrivedTransition).target_x = origin_x

func _on_enter_state(state_name: String) -> void:
	if state_name == "guard":
		var guard := states.get("guard") as GuardState
		if guard != null and _entity != null:
			guard.apply_facing(_entity)
