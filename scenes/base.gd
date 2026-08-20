## base.gd
## 所有场景的公共父类脚本。
## 根节点为 Control（Full Rect），自动随视口拉伸填满窗口。
## 子场景的 UI 子节点通过锚点（anchor）实现自适应布局，无需手动监听 size_changed。

extends Control

class_name SceneBase

# ══════════════════════════════════════════════════════════════
# 可存档节点注册表（静态，跨场景持久）
# ══════════════════════════════════════════════════════════════

## 所有向本基类注册的可存档节点。
## 节点销毁时自动从列表中清除（通过 tree_exiting 信号）。
static var _saveables: Array[Node] = []

## 注册一个可存档节点。
## 节点必须实现 save_state() -> Dictionary 和 load_state(SaveData) -> void。
static func register_saveable(node: Node) -> void:
	assert(node.has_method("save_state"),
		"register_saveable: '%s' must implement save_state()" % node.name)
	assert(node.has_method("load_state"),
		"register_saveable: '%s' must implement load_state()" % node.name)
	if not _saveables.has(node):
		_saveables.append(node)
		# 节点销毁时自动注销
		node.tree_exiting.connect(_on_saveable_exiting.bind(node))

## 注销一个可存档节点（通常无需手动调用，tree_exiting 自动触发）。
static func unregister_saveable(node: Node) -> void:
	_saveables.erase(node)

## 返回当前有效的可存档节点列表（自动过滤已销毁节点）。
static func get_saveables() -> Array[Node]:
	_saveables = _saveables.filter(func(n): return is_instance_valid(n))
	return _saveables

static func _on_saveable_exiting(node: Node) -> void:
	_saveables.erase(node)

# ══════════════════════════════════════════════════════════════
# 读档还原
# ══════════════════════════════════════════════════════════════

## 场景就绪后检查是否有待应用的存档数据。
## 等一帧确保所有子节点（Player 等）的 _ready() 已全部执行完毕，
## 此时再调用 load_state() 才能安全覆盖 _apply_config() 写入的默认值。
func _ready() -> void:
	if SaveSystem.pending_load:
		SaveSystem.pending_load = false
		await get_tree().process_frame
		var data := SaveSystem.current_data
		if data != null:
			for node in SceneBase.get_saveables():
				if is_instance_valid(node) and node.has_method("load_state"):
					node.call("load_state", data)

	elif SaveSystem.pending_new_game:
		SaveSystem.pending_new_game = false
		await get_tree().process_frame
		# 节点以场景默认状态就绪，collect 收集实际初始状态写入存档
		var scene_path := get_tree().current_scene.scene_file_path
		SaveSystem.current_data.collect(
			SceneBase.get_saveables(), scene_path, 0.0
		)
		SaveSystem._write_file(SaveSystem.current_slot, false, SaveSystem.current_data.to_dict())
		print("[SaveSystem] new game initial state saved → slot_%d_manual.json" % SaveSystem.current_slot)

# ══════════════════════════════════════════════════════════════
# 自动存档接入
# ══════════════════════════════════════════════════════════════

## 子类 override 并返回 false 可禁用该场景的自动存档。
func _should_auto_save() -> bool:
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		if not _should_auto_save():
			return
		if not is_instance_valid(SaveSystem):
			# AutoLoad 还未就绪时跳过（场景启动阶段）
			return
		SaveSystem.auto_save()

# ══════════════════════════════════════════════════════════════
# Ctrl+S 手动存档
# ══════════════════════════════════════════════════════════════

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_manual"):
		SaveSystem.save_manual()
