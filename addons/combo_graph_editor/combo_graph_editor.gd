@tool
extends VBoxContainer

const ComboStateNode := preload("res://addons/combo_graph_editor/combo_state_node.gd")
const LAST_GRAPH_SETTING := "digitellus/combo_graph_editor/last_graph_path"
const UI_VERSION := 5

var _plugin: EditorPlugin = null
var _undo = null
var _graph: ComboGraph = null
var _graph_edit: GraphEdit = null
var _type_picker: OptionButton = null
var _search: LineEdit = null
var _status: RichTextLabel = null
var _graph_selector: OptionButton = null
var _built: bool = false
var _focus_after_rebuild: bool = false

func setup(plugin: EditorPlugin) -> void:
	_plugin = plugin
	_undo = plugin.get_undo_redo()
	ensure_current_ui()

func _process(_delta: float) -> void:
	ensure_current_ui()

func ensure_current_ui() -> void:
	if _built and int(get_meta(&"combo_graph_ui_version", 0)) == UI_VERSION:
		return
	var previous_path := _graph.resource_path if _graph != null else ""
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_graph_edit = null
	_type_picker = null
	_search = null
	_status = null
	_graph_selector = null
	_built = false
	set_meta(&"combo_graph_ui_version", UI_VERSION)
	_build_ui()
	if previous_path != "":
		call_deferred("_load_graph_path", previous_path)

func edit_graph(graph: ComboGraph) -> void:
	_focus_after_rebuild = true
	_graph = graph
	_sync_graph_selector(graph.resource_path)
	if _plugin != null and graph.resource_path != "":
		_plugin.get_editor_interface().get_editor_settings().set_setting(LAST_GRAPH_SETTING, graph.resource_path)
	_rebuild()

func load_graph_object(value: Object) -> bool:
	if value is Resource and (value as Resource).resource_path != "":
		return _load_graph_path((value as Resource).resource_path)
	var graph := value as ComboGraph
	if graph == null or not graph.has_method(&"validate"):
		return false
	edit_graph(graph)
	return true

func _load_graph_path(path: String) -> bool:
	if path == "" or path.get_extension().to_lower() != "tres" or not ResourceLoader.exists(path):
		return false
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not loaded is ComboGraph or not loaded.has_method(&"validate"):
		_show_status("Could not create a tool-enabled ComboGraph from %s" % path, true)
		return false
	edit_graph(loaded as ComboGraph)
	return true

func _refresh_graph_selector() -> void:
	if _graph_selector == null:
		return
	_graph_selector.clear()
	_graph_selector.add_item("Select ComboGraph…")
	_graph_selector.set_item_metadata(0, "")
	var paths: Array[String] = []
	for file_name in DirAccess.get_files_at("res://data/combos"):
		if file_name.get_extension().to_lower() == "tres":
			paths.append("res://data/combos/%s" % file_name)
	paths.sort()
	for path in paths:
		_graph_selector.add_item(path.get_file())
		_graph_selector.set_item_metadata(_graph_selector.item_count - 1, path)
	var target := ""
	if _plugin != null:
		var settings := _plugin.get_editor_interface().get_editor_settings()
		if settings.has_setting(LAST_GRAPH_SETTING):
			target = str(settings.get_setting(LAST_GRAPH_SETTING))
	if target not in paths:
		target = paths[0] if not paths.is_empty() else ""
	if target != "" and not _load_graph_path(target):
		_show_status("Failed to auto-load %s" % target, true)

func _on_graph_selector_item_selected(index: int) -> void:
	var path := str(_graph_selector.get_item_metadata(index))
	if path != "":
		_load_graph_path(path)

func _sync_graph_selector(path: String) -> void:
	if _graph_selector == null or path == "":
		return
	for index in range(_graph_selector.item_count):
		if str(_graph_selector.get_item_metadata(index)) == path:
			_graph_selector.select(index)
			return

func _build_ui() -> void:
	if _built:
		return
	_built = true
	set_process(true)
	custom_minimum_size = Vector2(0.0, 420.0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var toolbar := HBoxContainer.new()
	_type_picker = OptionButton.new()
	_type_picker.add_item("Checkpoint")
	_type_picker.add_item("Charge")
	_type_picker.add_item("Attack")
	_type_picker.add_item("Recovery")
	toolbar.add_child(_type_picker)
	var add_button := Button.new()
	add_button.text = "Add [A]"
	_graph_selector = OptionButton.new()
	_graph_selector.custom_minimum_size.x = 220.0
	_graph_selector.item_selected.connect(_on_graph_selector_item_selected)
	toolbar.add_child(_graph_selector)
	add_button.pressed.connect(_add_state)
	toolbar.add_child(add_button)
	var validate_button := Button.new()
	validate_button.text = "Validate"
	validate_button.pressed.connect(_validate_graph)
	toolbar.add_child(validate_button)
	var focus_button := Button.new()
	focus_button.text = "Focus [F]"
	focus_button.tooltip_text = "Fit existing states into the visible canvas"
	focus_button.pressed.connect(_focus_graph)
	toolbar.add_child(focus_button)
	var load_button := Button.new()
	load_button.text = "Load Inspector"
	load_button.tooltip_text = "Load the ComboGraph currently shown in the Inspector"
	load_button.pressed.connect(load_inspector_graph)
	toolbar.add_child(load_button)
	var pop_out_button := Button.new()
	pop_out_button.text = "Pop Out"
	pop_out_button.tooltip_text = "Open a freely resizable Combo Graph window"
	pop_out_button.pressed.connect(_pop_out)
	toolbar.add_child(pop_out_button)
	_search = LineEdit.new()
	_search.placeholder_text = "Search state [/]"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_submitted.connect(_search_state)
	toolbar.add_child(_search)
	var help := Label.new()
	help.text = "Del remove · F2 rename · Ctrl+D duplicate · drag ports to connect"
	help.modulate = Color(0.7, 0.7, 0.7)
	toolbar.add_child(help)
	add_child(toolbar)


	_graph_edit = GraphEdit.new()
	_graph_edit.name = "GraphEdit"
	_graph_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 节点位置已持久化，GraphEdit 可以据此正确计算小地图视口。
	_graph_edit.minimap_enabled = true
	_graph_edit.focus_mode = Control.FOCUS_ALL
	_graph_edit.connection_request.connect(_on_connection_request)
	_graph_edit.disconnection_request.connect(_on_disconnection_request)
	_graph_edit.gui_input.connect(_on_graph_gui_input)
	if _graph_edit.has_signal("delete_nodes_request"):
		_graph_edit.connect("delete_nodes_request", Callable(self, "_on_delete_nodes_request"))
	if _graph_edit.has_signal("node_selected"):
		_graph_edit.connect("node_selected", Callable(self, "_on_node_selected"))
	add_child(_graph_edit)
	# 文件选择由显式下拉框驱动，不依赖 Inspector 或每帧轮询。

	_status = RichTextLabel.new()
	_status.custom_minimum_size.y = 58.0
	_status.fit_content = true
	_status.bbcode_enabled = true
	add_child(_status)
	_show_status("Select a ComboGraph resource to edit.", false)
	call_deferred("_refresh_graph_selector")

func _pop_out() -> void:
	if _plugin == null or _graph == null or not _plugin.has_method(&"open_floating_editor"):
		return
	_plugin.call(&"open_floating_editor", _graph.resource_path)

func _rebuild() -> void:
	if _graph_edit == null:
		return
	_graph_edit.clear_connections()
	for child in _graph_edit.get_children():
		if child is GraphNode:
			_graph_edit.remove_child(child)
			child.queue_free()
	if _graph == null:
		_show_status("Select a ComboGraph resource to edit.", false)
		return
	if not _graph.has_method(&"validate"):
		_show_status("ComboGraph is still a placeholder instance; reselect it in the Resource Picker.", true)
		return

	var errors: PackedStringArray = _graph.validate()
	var layout_index := 0
	for state in _graph.states:
		if state == null:
			continue
		var node = ComboStateNode.new()
		_graph_edit.add_child(node)
		node.setup(state, state.state_id == _graph.entry_state_id, _state_has_error(state.state_id, errors))
		node.inspect_requested.connect(_inspect_resource)
		node.transition_inspect_requested.connect(_inspect_resource)
		if state.editor_position == Vector2.ZERO:
			node.position_offset = Vector2(40.0 + float(layout_index % 3) * 360.0, 40.0 + float(layout_index / 3) * 240.0)
		layout_index += 1
		node.rename_requested.connect(_rename_state)
		if node.has_signal("dragged"):
			node.connect("dragged", Callable(self, "_on_node_dragged").bind(state))
		_connect_change_signal(state)
		for transition in state.transitions:
			_connect_change_signal(transition)

	for state in _graph.states:
		if state == null or not _graph_edit.has_node(NodePath(String(state.state_id))):
			continue
		for index in range(state.transitions.size()):
			var transition := state.transitions[index]
			if transition != null and _graph_edit.has_node(NodePath(String(transition.target_state_id))):
				_graph_edit.connect_node(state.state_id, index, transition.target_state_id, 0)
	_validate_graph()
	if _focus_after_rebuild:
		_focus_after_rebuild = false
		call_deferred("_focus_graph_after_layout")

func _connect_change_signal(resource: Resource) -> void:
	if resource == null:
		return
	var callable := Callable(self, "_on_subresource_changed")
	if not resource.changed.is_connected(callable):
		resource.changed.connect(callable)

func _on_subresource_changed() -> void:
	call_deferred("_rebuild")

func _add_state() -> void:
	if _graph == null:
		return
	var state := ComboState.new()
	state.state_id = _unique_state_id(_type_picker.get_item_text(_type_picker.selected).to_snake_case())
	state.editor_position = _graph_edit.scroll_offset + _graph_edit.size * 0.5 / _graph_edit.zoom
	match _type_picker.selected:
		1:
			var charge := ChargeBehavior.new()
			charge.config = ChargeConfig.new()
			state.behavior = charge
		2:
			state.behavior = AttackBehavior.new()
		3:
			state.behavior = RecoveryBehavior.new()
	var next_states: Array[ComboState] = _graph.states.duplicate()
	next_states.append(state)
	_commit_graph_states("Add combo state", next_states)
	_inspect_resource(state)

func _duplicate_selected() -> void:
	if _graph == null:
		return
	var selected := _selected_state_nodes()
	if selected.is_empty():
		return
	var next_states: Array[ComboState] = _graph.states.duplicate()
	for node in selected:
		var copy := node.state.duplicate(true) as ComboState
		copy.state_id = _unique_state_id(String(node.state.state_id) + "_copy", next_states)
		copy.editor_position = node.state.editor_position + Vector2(48.0, 48.0)
		next_states.append(copy)
	_commit_graph_states("Duplicate combo state", next_states)

func _delete_states(ids: Array[StringName]) -> void:
	if _graph == null or ids.is_empty():
		return
	var deleting: Dictionary = {}
	for state_id in ids:
		deleting[state_id] = true
	if deleting.has(_graph.entry_state_id):
		_show_status("The entry state cannot be deleted. Choose another entry first.", true)
		return
	var next_states: Array[ComboState] = []
	for state in _graph.states:
		if state != null and not deleting.has(state.state_id):
			next_states.append(state)
	_undo.create_action("Delete combo state")
	_undo.add_do_property(_graph, &"states", next_states)
	_undo.add_undo_property(_graph, &"states", _graph.states.duplicate())
	for state in next_states:
		var filtered: Array[ComboTransition] = []
		for transition in state.transitions:
			if transition != null and not deleting.has(transition.target_state_id):
				filtered.append(transition)
		if filtered.size() != state.transitions.size():
			_undo.add_do_property(state, &"transitions", filtered)
			_undo.add_undo_property(state, &"transitions", state.transitions.duplicate())
	_undo.add_do_method(self, "_after_model_changed")
	_undo.add_undo_method(self, "_after_model_changed")
	_undo.commit_action()

func _rename_state(state: ComboState, new_id: StringName) -> void:
	if _graph == null or state == null or new_id == &"" or new_id == state.state_id:
		return
	for candidate in _graph.states:
		if candidate != state and candidate != null and candidate.state_id == new_id:
			_show_status("State id '%s' already exists." % new_id, true)
			_rebuild()
			return
	var old_id := state.state_id
	_undo.create_action("Rename combo state")
	_undo.add_do_property(state, &"state_id", new_id)
	_undo.add_undo_property(state, &"state_id", old_id)
	if _graph.entry_state_id == old_id:
		_undo.add_do_property(_graph, &"entry_state_id", new_id)
		_undo.add_undo_property(_graph, &"entry_state_id", old_id)
	for candidate in _graph.states:
		if candidate == null:
			continue
		for transition in candidate.transitions:
			if transition != null and transition.target_state_id == old_id:
				_undo.add_do_property(transition, &"target_state_id", new_id)
				_undo.add_undo_property(transition, &"target_state_id", old_id)
		if candidate.behavior is AttackBehavior:
			var attack := candidate.behavior as AttackBehavior
			if attack.charge_source_state_id == old_id:
				_undo.add_do_property(attack, &"charge_source_state_id", new_id)
				_undo.add_undo_property(attack, &"charge_source_state_id", old_id)
	_undo.add_do_method(self, "_after_model_changed")
	_undo.add_undo_method(self, "_after_model_changed")
	_undo.commit_action()

func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, _to_port: int) -> void:
	if _graph == null or from_node == to_node:
		return
	var source := _find_state(from_node)
	if source == null:
		return
	if from_port < source.transitions.size():
		var existing := source.transitions[from_port]
		_undo.create_action("Retarget combo transition")
		_undo.add_do_property(existing, &"target_state_id", to_node)
		_undo.add_undo_property(existing, &"target_state_id", existing.target_state_id)
		_undo.add_do_method(self, "_after_model_changed")
		_undo.add_undo_method(self, "_after_model_changed")
		_undo.commit_action()
		return
	var transition := ComboTransition.new()
	transition.target_state_id = to_node
	var next: Array[ComboTransition] = source.transitions.duplicate()
	next.append(transition)
	_commit_transitions("Add combo transition", source, next)
	_inspect_resource(transition)

func _on_disconnection_request(from_node: StringName, from_port: int, _to_node: StringName, _to_port: int) -> void:
	var source := _find_state(from_node)
	if source == null or from_port < 0 or from_port >= source.transitions.size():
		return
	var next: Array[ComboTransition] = source.transitions.duplicate()
	next.remove_at(from_port)
	_commit_transitions("Remove combo transition", source, next)

func _on_node_dragged(from: Vector2, to: Vector2, state: ComboState) -> void:
	if state == null or from.is_equal_approx(to):
		return
	_undo.create_action("Move combo state", UndoRedo.MERGE_ENDS)
	_undo.add_do_property(state, &"editor_position", to)
	_undo.add_undo_property(state, &"editor_position", from)
	_undo.add_do_method(self, "_mark_graph_changed")
	_undo.add_undo_method(self, "_after_model_changed")
	_undo.commit_action()

func _on_node_selected(node: Node) -> void:
	if node is GraphNode and "state" in node:
		_inspect_resource(node.state)

func _on_delete_nodes_request(nodes: Array[StringName]) -> void:
	_delete_states(nodes)

func _on_graph_gui_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_DELETE:
		var ids: Array[StringName] = []
		for node in _selected_state_nodes():
			ids.append(node.state.state_id)
		_delete_states(ids)
		_graph_edit.accept_event()
	elif key.keycode == KEY_A and not key.ctrl_pressed:
		_add_state()
		_graph_edit.accept_event()
	elif key.keycode == KEY_D and key.ctrl_pressed:
		_duplicate_selected()
		_graph_edit.accept_event()
	elif key.keycode == KEY_F2:
		var selected := _selected_state_nodes()
		if not selected.is_empty():
			selected[0].focus_id_editor()
		_graph_edit.accept_event()
	elif key.keycode == KEY_SLASH:
		_search.grab_focus()
		_search.select_all()
		_graph_edit.accept_event()
	elif key.keycode == KEY_F and not key.ctrl_pressed:
		_focus_graph()
		_graph_edit.accept_event()

func _focus_graph_after_layout() -> void:
	await get_tree().process_frame
	_focus_graph()

func _focus_graph() -> void:
	if _graph_edit == null:
		return
	var bounds := Rect2()
	var has_nodes := false
	for child in _graph_edit.get_children():
		if not child is GraphNode:
			continue
		var node := child as GraphNode
		var node_size := node.size.clamp(Vector2(280.0, 160.0), Vector2(640.0, 360.0))
		var node_rect := Rect2(node.position_offset, node_size)
		bounds = node_rect if not has_nodes else bounds.merge(node_rect)
		has_nodes = true
	if not has_nodes:
		return
	var available := (_graph_edit.size - Vector2(80.0, 80.0)).max(Vector2(1.0, 1.0))
	var fit_zoom := minf(1.0, minf(available.x / maxf(bounds.size.x, 1.0), available.y / maxf(bounds.size.y, 1.0)))
	_graph_edit.zoom = clampf(fit_zoom, _graph_edit.zoom_min, _graph_edit.zoom_max)
	var visible_size := _graph_edit.size / _graph_edit.zoom
	_graph_edit.scroll_offset = bounds.get_center() - visible_size * 0.5

func _search_state(query: String) -> void:
	var needle := query.strip_edges().to_lower()
	if needle == "":
		return
	for child in _graph_edit.get_children():
		if child is GraphNode and String(child.name).to_lower().contains(needle):
			child.selected = true
			_graph_edit.scroll_offset = child.position_offset - _graph_edit.size * 0.5 / _graph_edit.zoom
			_inspect_resource(child.state)
			return
	_show_status("No state matches '%s'." % query, true)

func _validate_graph() -> void:
	if _graph == null:
		_show_status("Select a ComboGraph resource to edit.", false)
		return
	var errors: PackedStringArray = _graph.validate()
	if errors.is_empty():
		_show_status("Graph is valid · %d state(s)" % _graph.states.size(), false)
	else:
		_show_status("%d error(s):\n• %s" % [errors.size(), "\n• ".join(errors)], true)

func load_inspector_graph() -> void:
	if _plugin == null:
		return
	var edited := _plugin.get_editor_interface().get_inspector().get_edited_object()
	if not load_graph_object(edited):
		_show_status("The Inspector is not showing a loadable ComboGraph resource.", true)

func _commit_graph_states(action: String, next_states: Array[ComboState]) -> void:
	var previous: Array[ComboState] = _graph.states.duplicate()
	_undo.create_action(action)
	_undo.add_do_property(_graph, &"states", next_states)
	_undo.add_undo_property(_graph, &"states", previous)
	_undo.add_do_method(self, "_after_model_changed")
	_undo.add_undo_method(self, "_after_model_changed")
	_undo.commit_action()

func _commit_transitions(action: String, state: ComboState, next: Array[ComboTransition]) -> void:
	var previous: Array[ComboTransition] = state.transitions.duplicate()
	_undo.create_action(action)
	_undo.add_do_property(state, &"transitions", next)
	_undo.add_undo_property(state, &"transitions", previous)
	_undo.add_do_method(self, "_after_model_changed")
	_undo.add_undo_method(self, "_after_model_changed")
	_undo.commit_action()

func _after_model_changed() -> void:
	_mark_graph_changed()
	_rebuild()

func _mark_graph_changed() -> void:
	if _graph != null:
		_graph.emit_changed()

func _inspect_resource(resource: Resource) -> void:
	if resource != null and _plugin != null:
		_plugin.get_editor_interface().inspect_object(resource)

func _find_state(state_id: StringName) -> ComboState:
	if _graph == null:
		return null
	for state in _graph.states:
		if state != null and state.state_id == state_id:
			return state
	return null

func _selected_state_nodes() -> Array:
	var selected: Array = []
	for child in _graph_edit.get_children():
		if child is GraphNode and child.selected:
			selected.append(child)
	return selected

func _unique_state_id(base: String, candidates: Array[ComboState] = []) -> StringName:
	var used: Dictionary = {}
	var source := candidates if not candidates.is_empty() else (_graph.states if _graph != null else [])
	for state in source:
		if state != null:
			used[state.state_id] = true
	var normalized := base if base != "" else "state"
	var candidate := StringName(normalized)
	var suffix := 2
	while used.has(candidate):
		candidate = StringName("%s_%d" % [normalized, suffix])
		suffix += 1
	return candidate

func _state_has_error(state_id: StringName, errors: PackedStringArray) -> bool:
	var quoted := "'%s'" % state_id
	for error in errors:
		if error.contains(quoted):
			return true
	return false

func _show_status(message: String, is_error: bool) -> void:
	if _status == null:
		return
	_status.text = ("[color=#ff7777]%s[/color]" if is_error else "[color=#88dd99]%s[/color]") % message
