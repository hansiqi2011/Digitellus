extends Control

const EditorPanelScript := preload("res://addons/combo_graph_editor/combo_graph_editor.gd")

func _ready() -> void:
	var panel := EditorPanelScript.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.ensure_current_ui()
	for _frame in range(4):
		await get_tree().process_frame
	var graph := panel.get("_graph") as ComboGraph
	if graph == null:
		push_error("Combo editor failed to auto-load a graph from data/combos.")
		get_tree().quit(1)
		return
	var graph_edit := panel.get_node("GraphEdit") as GraphEdit
	var rendered_states := 0
	for child in graph_edit.get_children():
		if child is GraphNode:
			rendered_states += 1
	if rendered_states != graph.states.size():
		push_error("Combo editor rendered %d of %d states." % [rendered_states, graph.states.size()])
		if DisplayServer.get_name() == "headless":
			get_tree().quit(1)
		return
	var visible_rect := Rect2(graph_edit.scroll_offset, graph_edit.size / graph_edit.zoom)
	var visible_states := 0
	for child in graph_edit.get_children():
		if child is GraphNode and visible_rect.intersects(Rect2(child.position_offset, child.size.max(Vector2(1.0, 1.0)))):
			visible_states += 1
	if visible_states == 0:
		push_error("Combo editor loaded states outside the visible canvas.")
		if DisplayServer.get_name() == "headless":
			get_tree().quit(1)
		return
	print("PASS: combo graph editor rendered %d states" % rendered_states)
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0)
