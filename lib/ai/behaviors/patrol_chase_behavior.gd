class_name PatrolChaseBehavior
extends MovementBehaviorBase

## 巡逻-追击移动行为包（Node，第二层）。
##
## 状态：patrol ↔ chase
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。

func _ready() -> void:
	initial_state = "patrol"
	super._ready()

func _on_movement_setup(target_node: Node2D, origin_x: float) -> void:
	var patrol := states.get("patrol") as PatrolState
	if patrol != null:
		patrol.patrol_origin = origin_x
	var chase := states.get("chase") as ChaseState
	if chase != null:
		chase.target = target_node
