class_name PatrolChaseBehavior
extends AIBehavior

## 巡逻-追击行为包预设（Node）。
##
## Phases：patrol ↔ chase
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。
## 工厂遇到 type="patrol_chase" 时复用此子类。

func _ready() -> void:
	initial_phase = "patrol"
	super._ready()

func _on_setup(cfg: Dictionary) -> void:
	var target_node: Node2D = cfg.get("target_node", null)
	var origin_x: float    = cfg.get("origin_x",    0.0)
	for t in transitions:
		t.init(target_node)
	for phase in phases.values():
		for state in phase.states:
			if state is PatrolState:
				(state as PatrolState).patrol_origin = origin_x
			elif state is ChaseState:
				(state as ChaseState).target = target_node
			elif state is MeleeAttackState:
				(state as MeleeAttackState).target = target_node

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	for t in transitions:
		t.draw_debug(canvas, host_position, _current_phase_name)
	if _current_phase != null:
		for state in _current_phase.states:
			if state.has_method("draw_debug"):
				state.draw_debug(canvas, host_position)
