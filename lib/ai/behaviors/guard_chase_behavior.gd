class_name GuardChaseBehavior
extends AIBehavior

## 守卫-追击行为包预设（Node）。
##
## Phases：guard → chase → move_to → guard
## 转换逻辑完全由注入的 AITransition 列表驱动，此类不含内联条件。
## 工厂遇到 type="guard_chase" 时复用此子类。

func _ready() -> void:
	initial_phase = "guard"
	super._ready()

func _on_setup(cfg: Dictionary) -> void:
	var target_node: Node2D = cfg.get("target_node", null)
	var origin_x: float    = cfg.get("origin_x",    0.0)
	for t in transitions:
		t.init(target_node)
		if t is ArrivedTransition:
			(t as ArrivedTransition).target_x = origin_x
	for phase in phases.values():
		for state in phase.states:
			if state is ChaseState:
				(state as ChaseState).target = target_node
			elif state is MoveToState:
				(state as MoveToState).target_x = origin_x
			elif state is MeleeAttackState:
				(state as MeleeAttackState).target = target_node

## 进入 guard Phase 时恢复守卫朝向。
func _on_enter_phase(phase_name: String) -> void:
	if phase_name == "guard" and _entity != null:
		var guard_phase := phases.get("guard") as Phase
		if guard_phase == null:
			return
		for state in guard_phase.states:
			if state is GuardState:
				(state as GuardState).apply_facing(_entity)
				break

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	for t in transitions:
		t.draw_debug(canvas, host_position, _current_phase_name)
	if _current_phase != null:
		for state in _current_phase.states:
			if state.has_method("draw_debug"):
				state.draw_debug(canvas, host_position)
