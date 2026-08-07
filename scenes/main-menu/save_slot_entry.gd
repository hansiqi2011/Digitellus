class_name SaveSlotEntry
extends PanelContainer

## 单个存档条目组件（manual 或 auto 之一）。
## 由 SaveSlotPanel 实例化并填充数据。
##
## 信号 entry_pressed 由面板监听，携带槽编号和类型。

signal entry_pressed(slot_n: int, is_auto: bool)

# ══════════════════════════════════════════════════════════════
# 节点引用（由 _ready 获取）
# ══════════════════════════════════════════════════════════════

@onready var _label_type:      Label  = $VBox/LabelType
@onready var _label_timestamp: Label  = $VBox/LabelTimestamp
@onready var _label_playtime:  Label  = $VBox/LabelPlaytime
@onready var _label_scene:     Label  = $VBox/LabelScene
@onready var _screenshot_rect: TextureRect = $VBox/ScreenshotRect
@onready var _btn:             Button = $VBox/Button

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _slot_info: SaveSlot = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_btn.pressed.connect(_on_btn_pressed)

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 填充条目数据并设置交互状态。
## mode: "new_game" | "load"
func setup(slot_info: SaveSlot, mode: String) -> void:
	_slot_info = slot_info

	var type_str := "[ AUTO ]" if slot_info.is_auto else "[ MANUAL ]"
	_label_type.text = type_str

	if slot_info.exists:
		_label_timestamp.text = slot_info.timestamp_string()
		_label_playtime.text  = slot_info.playtime_string()
		# 简化场景路径显示（取最后一段文件名，去掉扩展名）
		var scene_name := slot_info.scene_path.get_file().get_basename()
		_label_scene.text = scene_name if scene_name != "" else "---"
		# 截图占位（将来替换为实际截图）
		_screenshot_rect.texture = null
	else:
		_label_timestamp.text = "---"
		_label_playtime.text  = "---"
		_label_scene.text     = "---"
		_screenshot_rect.texture = null

	# 按钮文字和可用性
	match mode:
		"new_game":
			_btn.text     = "select"
			_btn.disabled = false
		"load":
			_btn.disabled = not slot_info.exists
			_btn.text     = "load" if slot_info.exists else "empty"

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════

func _on_btn_pressed() -> void:
	if _slot_info == null:
		return
	entry_pressed.emit(_slot_info.slot_n, _slot_info.is_auto)
