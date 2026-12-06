class_name ActiveCharge
extends RefCounted

var config: ChargeConfig = null
var source_state_id: StringName = &""
var input_action: StringName = &""
var elapsed: float = 0.0
var ready_emitted: bool = false
var full_emitted: bool = false

func _init(
	p_config: ChargeConfig,
	p_source_state_id: StringName,
	p_input_action: StringName
) -> void:
	assert(p_config != null)
	config = p_config
	source_state_id = p_source_state_id
	input_action = p_input_action
