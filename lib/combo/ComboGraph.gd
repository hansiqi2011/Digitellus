@tool
class_name ComboGraph
extends Resource

## 事件驱动连招状态图。共享 Resource 只保存静态配置。
@export var entry_state_id: StringName = &"entry"
@export var states: Array[ComboState] = []

func build_index() -> Dictionary:
	var index: Dictionary = {}
	for state in states:
		if state != null and state.state_id != &"" and not index.has(state.state_id):
			index[state.state_id] = state
	for error in validate():
		push_error("ComboGraph: %s" % error)
	return index

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var index: Dictionary = {}
	for state in states:
		if state == null:
			errors.append("graph contains a null state")
			continue
		if state.state_id == &"":
			errors.append("graph contains a state with an empty id")
			continue
		if index.has(state.state_id):
			errors.append("duplicate state id '%s'" % state.state_id)
		else:
			index[state.state_id] = state
	if not index.has(entry_state_id):
		errors.append("entry state '%s' does not exist" % entry_state_id)
	for state in states:
		if state == null or state.state_id == &"":
			continue
		var transition_keys: Dictionary = {}
		for transition in state.transitions:
			if transition == null:
				errors.append("state '%s' contains a null transition" % state.state_id)
				continue
			if not index.has(transition.target_state_id):
				errors.append("transition from '%s' targets missing state '%s'" % [state.state_id, transition.target_state_id])
			var key := "%d:%s:%s" % [transition.event_kind, transition.attack_id, transition.target_state_id]
			if transition.guards.is_empty() and transition_keys.has(key):
				errors.append("state '%s' contains a duplicate unguarded transition '%s'" % [state.state_id, key])
			transition_keys[key] = true
		if state.behavior is ChargeBehavior:
			var charge_behavior := state.behavior as ChargeBehavior
			if charge_behavior.config == null:
				errors.append("charge state '%s' has no ChargeConfig" % state.state_id)
			else:
				for error in charge_behavior.config.validate():
					errors.append("charge state '%s': %s" % [state.state_id, error])
	if index.has(entry_state_id):
		var reachable: Dictionary = {}
		var pending: Array[StringName] = [entry_state_id]
		while not pending.is_empty():
			var current: StringName = pending.pop_back()
			if reachable.has(current):
				continue
			reachable[current] = true
			var state := index.get(current, null) as ComboState
			if state != null:
				for transition in state.transitions:
					if transition != null and index.has(transition.target_state_id):
						pending.append(transition.target_state_id)
		for state_id in index:
			if not reachable.has(state_id):
				errors.append("state '%s' is unreachable from entry" % state_id)
	return errors
