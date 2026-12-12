@tool
extends GraphNode

signal inspect_requested(resource: Resource)
signal rename_requested(state: ComboState, new_id: StringName)
signal transition_inspect_requested(transition: ComboTransition)

var state: ComboState = null
var _id_edit: LineEdit = null

func setup(value: ComboState, is_entry: bool, has_error: bool) -> void:
	state = value
	name = String(state.state_id)
	title = _behavior_name(state.behavior)
	position_offset = state.editor_position

	var header := HBoxContainer.new()
	_id_edit = LineEdit.new()
	_id_edit.text = String(state.state_id)
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.tooltip_text = "State ID — F2 to rename"
	_id_edit.text_submitted.connect(_on_id_submitted)
	header.add_child(_id_edit)
	var inspect_button := Button.new()
	inspect_button.text = "Inspect"
	inspect_button.pressed.connect(func(): inspect_requested.emit(state))
	header.add_child(inspect_button)
	add_child(header)
	set_slot(0, true, 0, Color(0.45, 0.75, 1.0), false, 0, Color.WHITE)

	for index in range(state.transitions.size()):
		var transition := state.transitions[index]
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = _transition_label(transition)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.tooltip_text = label.text
		row.add_child(label)
		var edit_button := Button.new()
		edit_button.text = "E"
		edit_button.tooltip_text = "Inspect transition"
		edit_button.pressed.connect(func(): transition_inspect_requested.emit(transition))
		row.add_child(edit_button)
		add_child(row)
		set_slot(index + 1, false, 0, Color.WHITE, true, 0, Color(1.0, 0.75, 0.3))

	var new_row := Label.new()
	new_row.text = "+ drag to create transition"
	new_row.modulate = Color(0.65, 0.65, 0.65)
	add_child(new_row)
	set_slot(state.transitions.size() + 1, false, 0, Color.WHITE, true, 0, Color(0.45, 0.85, 0.55))

	if has_error:
		modulate = Color(1.0, 0.55, 0.55)
	elif is_entry:
		modulate = Color(0.65, 1.0, 0.7)
	else:
		modulate = Color.WHITE

func focus_id_editor() -> void:
	if _id_edit != null:
		_id_edit.grab_focus()
		_id_edit.select_all()

func transition_index_for_output_port(port: int) -> int:
	return port

func _on_id_submitted(value: String) -> void:
	var trimmed := value.strip_edges()
	if trimmed == "":
		_id_edit.text = String(state.state_id)
		return
	rename_requested.emit(state, StringName(trimmed))

func _behavior_name(behavior: ComboBehavior) -> String:
	if behavior == null:
		return "Checkpoint"
	if behavior is ChargeBehavior:
		return "Charge"
	if behavior is AttackBehavior:
		var attack := behavior as AttackBehavior
		return "Attack: %s" % attack.attack_mode_id
	if behavior is RecoveryBehavior:
		return "Recovery"
	return behavior.get_class()

func _transition_label(transition: ComboTransition) -> String:
	if transition == null:
		return "<null transition>"
	var event_name := str(transition.event_kind)
	var keys := ComboEvent.Kind.keys()
	if transition.event_kind >= 0 and transition.event_kind < keys.size():
		event_name = keys[transition.event_kind]
	if transition.attack_id != &"":
		event_name += ": %s" % transition.attack_id
	if not transition.guards.is_empty():
		event_name += " + %d guard(s)" % transition.guards.size()
	return "%s → %s" % [event_name, transition.target_state_id]
