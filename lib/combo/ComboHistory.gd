class_name ComboHistory
extends RefCounted

var _results: Dictionary = {}

func set_result(state_id: StringName, result: ComboStepResult) -> void:
	if state_id != &"" and result != null:
		_results[state_id] = result

func get_result(state_id: StringName) -> ComboStepResult:
	return _results.get(state_id, null) as ComboStepResult

func clear() -> void:
	_results.clear()
