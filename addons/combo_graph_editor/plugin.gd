@tool
extends EditorPlugin

const ComboGraphEditorPanel := preload("res://addons/combo_graph_editor/combo_graph_editor.gd")

var _panel: Control = null
var _inspector: EditorInspector = null
var _floating_window: Window = null
var _floating_panel: Control = null

func _has_main_screen() -> bool:
	return true

func _get_plugin_name() -> String:
	return "Combo Graph"

func _get_plugin_icon() -> Texture2D:
	return get_editor_interface().get_base_control().get_theme_icon(&"GraphEdit", &"EditorIcons")


func _process(_delta: float) -> void:
	if _panel != null and _panel.has_method(&"ensure_current_ui"):
		_panel.call(&"ensure_current_ui")
	if _floating_panel != null and _floating_panel.has_method(&"ensure_current_ui"):
		_floating_panel.call(&"ensure_current_ui")
func _enter_tree() -> void:
	_remove_legacy_bottom_panels()
	_panel = ComboGraphEditorPanel.new()
	_panel.name = "Combo Graph"
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.setup(self)
	get_editor_interface().get_editor_main_screen().add_child(_panel)
	_panel.visible = false
	_inspector = get_editor_interface().get_inspector()
	if _inspector != null and not _inspector.edited_object_changed.is_connected(_on_inspector_object_changed):
		_inspector.edited_object_changed.connect(_on_inspector_object_changed)
	call_deferred("_on_inspector_object_changed")
	set_process(true)

func _exit_tree() -> void:
	set_process(false)
	if _inspector != null and _inspector.edited_object_changed.is_connected(_on_inspector_object_changed):
		_inspector.edited_object_changed.disconnect(_on_inspector_object_changed)
	_inspector = null
	_close_floating_editor()
	if _panel != null:
		var parent := _panel.get_parent()
		var main_screen := get_editor_interface().get_editor_main_screen()
		if parent == main_screen:
			parent.remove_child(_panel)
		elif parent != null:
			remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
	_panel = null

func _remove_legacy_bottom_panels() -> void:
	var base := get_editor_interface().get_base_control()
	var main_screen := get_editor_interface().get_editor_main_screen()
	for candidate in base.find_children("*", "Control", true, false):
		if candidate == null or main_screen.is_ancestor_of(candidate):
			continue
		var script := candidate.get_script() as Script
		if script != null and script.resource_path == "res://addons/combo_graph_editor/combo_graph_editor.gd":
			remove_control_from_bottom_panel(candidate)
			candidate.queue_free()

func open_floating_editor(graph_path: String = "") -> void:
	if is_instance_valid(_floating_window):
		if graph_path != "":
			_floating_panel.call(&"_load_graph_path", graph_path)
		_floating_window.show()
		_floating_window.grab_focus()
		return
	_floating_window = Window.new()
	_floating_window.title = "Combo Graph Editor"
	_floating_window.min_size = Vector2i(720, 420)
	_floating_window.unresizable = false
	_floating_window.close_requested.connect(_close_floating_editor)
	get_editor_interface().get_base_control().add_child(_floating_window)
	_floating_panel = ComboGraphEditorPanel.new()
	_floating_panel.name = "Floating Combo Graph"
	_floating_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floating_panel.setup(self)
	_floating_window.add_child(_floating_panel)
	if graph_path != "":
		_floating_panel.call_deferred(&"_load_graph_path", graph_path)
	_floating_window.popup_centered(Vector2i(1200, 720))

func _close_floating_editor() -> void:
	if is_instance_valid(_floating_window):
		_floating_window.queue_free()
	_floating_window = null
	_floating_panel = null

func _handles(object: Object) -> bool:
	if object is ComboGraph:
		return true
	if object is Resource:
		var script := (object as Resource).get_script() as Script
		if script == null:
			return false
		var path := script.resource_path
		return path.begins_with("res://lib/combo/") or path.begins_with("res://lib/combat/charge/")
	return false

func _edit(object: Object) -> void:
	if _panel != null:
		_panel.load_graph_object(object)


func _on_inspector_object_changed() -> void:
	if _panel == null or _inspector == null:
		return
	var edited := _inspector.get_edited_object()
	if _panel.load_graph_object(edited):
		get_editor_interface().set_main_screen_editor("Combo Graph")

func _make_visible(visible: bool) -> void:
	if _panel != null:
		_panel.visible = visible
