extends Node

## 存档系统 AutoLoad 单例。
## 路径：res://lib/save/SaveSystem.gd
## 在 project.godot 中注册为 "SaveSystem"。
##
## 职责：
##   - 持有当前运行时存档数据（current_data）
##   - 提供唯一保存入口 save(to_auto)
##   - 提供读档、新游戏、删档、槽信息查询接口
##   - 管理当前槽编号、自动存档开关
##
## 与场景基类（base.gd）协作：
##   - 场景退出时基类调用 auto_save()
##   - Ctrl+S 调用 save_manual()

# ══════════════════════════════════════════════════════════════
# 常量
# ══════════════════════════════════════════════════════════════

const SAVE_DIR     := "user://saves/"
const SLOT_COUNT   := 4
const INITIAL_SCENE := "res://lib/test-level.tscn"  # 新游戏起始场景（占位）

# ══════════════════════════════════════════════════════════════
# 全局状态
# ══════════════════════════════════════════════════════════════

## 当前存档槽编号（1~4），手动与自动保存共用。
var current_slot: int = 1

## 自动存档开关。
var auto_save_enabled: bool = true

## 当前运行时存档数据。
var current_data: SaveData = null

## 场景切换完成后是否需要将 current_data 应用到场景节点。
## load_save() 置 true，base.gd 在场景就绪后读取并重置为 false。
var pending_load: bool = false

## 场景切换完成后是否需要执行新游戏首次 collect 并写入存档。
## new_game() 置 true，base.gd 在场景就绪后读取并重置为 false。
var pending_new_game: bool = false

## 场景开始时间（用于计算本次游玩时长）。
var _session_start_time: float = 0.0

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 存档完成（成功或失败）。
signal save_completed(slot_n: int, is_auto: bool, success: bool)

## 读档完成（成功或失败）。
signal load_completed(slot_n: int, is_auto: bool, success: bool)

## 新游戏创建完成。
signal new_game_created(slot_n: int)

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_ensure_save_dir()
	_session_start_time = Time.get_ticks_msec() / 1000.0

# ══════════════════════════════════════════════════════════════
# 新游戏
# ══════════════════════════════════════════════════════════════

## 在指定槽创建新游戏存档，切换到初始场景后由 base.gd 完成首次 collect 并写入。
func new_game(slot_n: int) -> void:
	current_slot        = slot_n
	current_data        = SaveData.make_default(INITIAL_SCENE)
	_session_start_time = Time.get_ticks_msec() / 1000.0
	pending_new_game    = true
	new_game_created.emit(slot_n)
	get_tree().change_scene_to_file(INITIAL_SCENE)

# ══════════════════════════════════════════════════════════════
# 保存
# ══════════════════════════════════════════════════════════════

## 唯一保存入口。
## to_auto=false → slot_N_manual.json
## to_auto=true  → slot_N_auto.json
func save(to_auto: bool) -> void:
	if current_data == null:
		# 直接运行场景（不经由主菜单）时自动创建默认存档数据
		current_data = SaveData.make_default(_get_current_scene_path())
		print("[SaveSystem] current_data was null, created default for scene: %s" % _get_current_scene_path())

	var scene_path := _get_current_scene_path()
	var playtime_delta := _consume_session_time()
	var saveables := _get_saveables()

	current_data.collect(saveables, scene_path, playtime_delta)
	var dict := current_data.to_dict()

	var ok := _write_file(current_slot, to_auto, dict)
	save_completed.emit(current_slot, to_auto, ok)

	if ok:
		print("[SaveSystem] saved → slot_%d_%s.json" % [
			current_slot, "auto" if to_auto else "manual"
		])

## 手动存档（Ctrl+S 触发）。
func save_manual() -> void:
	save(false)

## 自动存档（场景退出、对话结束等触发）。
func auto_save() -> void:
	if auto_save_enabled:
		save(true)

# ══════════════════════════════════════════════════════════════
# 读档
# ══════════════════════════════════════════════════════════════

## 读取指定槽的存档并切换场景。
## from_auto=false → slot_N_manual.json
## from_auto=true  → slot_N_auto.json
func load_save(slot_n: int, from_auto: bool) -> void:
	var dict := _read_file(slot_n, from_auto)
	if dict.is_empty():
		push_warning("SaveSystem.load_save(): file not found or empty.")
		load_completed.emit(slot_n, from_auto, false)
		return

	dict = SaveMigrator.migrate(dict)

	current_slot = slot_n
	current_data = SaveData.new()
	current_data.from_dict(dict)
	_session_start_time = Time.get_ticks_msec() / 1000.0
	pending_load = true

	var target_scene: String = current_data.scene.get("current_scene", INITIAL_SCENE)
	load_completed.emit(slot_n, from_auto, true)

	# 切换场景（占位：将来替换为带淡入淡出的专用流程）
	get_tree().change_scene_to_file(target_scene)

# ══════════════════════════════════════════════════════════════
# 查询
# ══════════════════════════════════════════════════════════════

## 返回指定槽指定类型的摘要（供 UI 展示）。
func get_slot_info(slot_n: int, is_auto: bool) -> SaveSlot:
	var dict := _read_file(slot_n, is_auto)
	if dict.is_empty():
		return SaveSlot.make_empty(slot_n, is_auto)
	return SaveSlot.from_dict(slot_n, is_auto, dict)

## 指定槽是否存在存档文件。
func has_save(slot_n: int, is_auto: bool) -> bool:
	return FileAccess.file_exists(_slot_path(slot_n, is_auto))

## 删除指定槽的存档文件。
func delete_save(slot_n: int, is_auto: bool) -> void:
	var path := _slot_path(slot_n, is_auto)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		print("[SaveSystem] deleted %s" % path)

# ══════════════════════════════════════════════════════════════
# 内部：文件 I/O
# ══════════════════════════════════════════════════════════════

func _slot_path(slot_n: int, is_auto: bool) -> String:
	var suffix := "auto" if is_auto else "manual"
	return SAVE_DIR + "slot_%d_%s.json" % [slot_n, suffix]

func _write_file(slot_n: int, is_auto: bool, data: Dictionary) -> bool:
	var path := _slot_path(slot_n, is_auto)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: cannot open '%s' for writing (error=%d)" % [
			path, FileAccess.get_open_error()
		])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true

func _read_file(slot_n: int, is_auto: bool) -> Dictionary:
	var path := _slot_path(slot_n, is_auto)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveSystem: cannot open '%s' for reading (error=%d)" % [
			path, FileAccess.get_open_error()
		])
		return {}
	var text   := file.get_as_text()
	file.close()
	var result: Variant = JSON.parse_string(text)
	if result == null or not result is Dictionary:
		push_error("SaveSystem: failed to parse JSON in '%s'" % path)
		return {}
	return result as Dictionary

func _ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)

# ══════════════════════════════════════════════════════════════
# 内部：场景 / 时间 / 节点收集
# ══════════════════════════════════════════════════════════════

func _get_current_scene_path() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path

## 消费并重置本次会话时长（秒）。
func _consume_session_time() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	var delta := now - _session_start_time
	_session_start_time = now
	return delta

## 从场景基类静态注册表获取所有可存档节点。
func _get_saveables() -> Array:
	return SceneBase.get_saveables()
