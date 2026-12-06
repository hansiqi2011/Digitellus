class_name ComboGraph
extends Resource

## 事件驱动连招状态图。共享 Resource 只保存静态配置。
@export var entry_state_id: StringName = &"entry"
@export var states: Array[ComboState] = []

func build_index() -> Dictionary:
	var index: Dictionary = {}
	for state in states:
		if state == null:
			push_error("ComboGraph contains a null state.")
			continue
		if state.state_id == &"":
			push_error("ComboGraph contains a state with an empty id.")
			continue
		if index.has(state.state_id):
			push_error("ComboGraph contains duplicate state id '%s'." % state.state_id)
			continue
		index[state.state_id] = state
	if not index.has(entry_state_id):
		push_error("ComboGraph entry state '%s' does not exist." % entry_state_id)
	for state in index.values():
		for transition in state.transitions:
			if transition == null:
				push_error("ComboGraph state '%s' contains a null transition." % state.state_id)
			elif not index.has(transition.target_state_id):
				push_error("ComboGraph transition from '%s' targets missing state '%s'." % [state.state_id, transition.target_state_id])
		if state.behavior is ChargeBehavior:
			var charge_behavior := state.behavior as ChargeBehavior
			if charge_behavior.config == null:
				push_error("ComboGraph charge state '%s' has no ChargeConfig." % state.state_id)
			else:
				for error in charge_behavior.config.validate():
					push_error("ComboGraph charge state '%s': %s" % [state.state_id, error])
	return index
