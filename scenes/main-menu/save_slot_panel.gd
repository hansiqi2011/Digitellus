class_name SaveSlotPanel
extends CanvasLayer

## 存档选择叠加面板。
## 在主菜单上叠加显示，不切换场景。
##
## 支持两种模式：
##   "new_game" — 选择槽后调用 SaveSystem.new_game(slot)，若有存档先弹出确认框
##   "load"     — 选择非空条目后调用 SaveSystem.load_save(slot, is_auto)
##
## 使用方式：
##   panel.open("new_game")   # 或 "load"
##   panel.close()

const SLOT_COUNT := 4
const EntryScene := preload("res://scenes/main-menu/save_slot_entry.tscn")

# ══════════════════════════════════════════════════════════════
# 节点引用
# ══════════════════════════════════════════════════════════════

@onready var _title_label:   Label             = $Background/VBox/TitleLabel
@onready var _slots_vbox:    VBoxContainer     = $Background/VBox/SlotsVBox
@onready var _cancel_btn:    Button            = $Background/VBox/CancelButton
@onready var _confirm_dialog: ConfirmationDialog = $ConfirmDialog

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _mode: String = "new_game"

## 待确认的目标（新游戏覆盖确认时暂存）。
var _pending_slot: int  = -1
var _pending_auto: bool = false

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	layer = 10
	hide()
	_cancel_btn.pressed.connect(close)
	_confirm_dialog.confirmed.connect(_on_overwrite_confirmed)

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 打开面板，填充当前存档信息。
func open(mode: String) -> void:
	_mode = mode
	_title_label.text = "SELECT SIMULATION SLOT" if mode == "new_game" \
						else "LOAD SIMULATION"
	_populate_slots()
	show()

## 关闭面板。
func close() -> void:
	hide()

# ══════════════════════════════════════════════════════════════
# 内部：填充槽列表
# ══════════════════════════════════════════════════════════════

func _populate_slots() -> void:
	# 清空旧内容
	for child in _slots_vbox.get_children():
		child.queue_free()

	for n in range(1, SLOT_COUNT + 1):
		# 每个槽：一行 HBoxContainer，左 manual，右 auto
		# 先加入场景树，确保子节点 add_child 时能触发 _ready / @onready
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_slots_vbox.add_child(row)

		# 槽编号标签
		var slot_label := Label.new()
		slot_label.text = "SLOT %d" % n
		slot_label.custom_minimum_size = Vector2(60.0, 0.0)
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(slot_label)

		# manual 条目
		var manual_info := SaveSystem.get_slot_info(n, false)
		var manual_entry := EntryScene.instantiate() as SaveSlotEntry
		manual_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(manual_entry)
		manual_entry.setup(manual_info, _mode)
		manual_entry.entry_pressed.connect(_on_entry_pressed)

		# auto 条目
		var auto_info := SaveSystem.get_slot_info(n, true)
		var auto_entry := EntryScene.instantiate() as SaveSlotEntry
		auto_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(auto_entry)
		auto_entry.setup(auto_info, _mode)
		auto_entry.entry_pressed.connect(_on_entry_pressed)

# ══════════════════════════════════════════════════════════════
# 内部：条目交互
# ══════════════════════════════════════════════════════════════

func _on_entry_pressed(slot_n: int, is_auto: bool) -> void:
	match _mode:
		"new_game":
			# 若该槽（manual）已有存档，弹出覆盖确认框
			if SaveSystem.has_save(slot_n, false) or SaveSystem.has_save(slot_n, true):
				_pending_slot = slot_n
				_pending_auto = is_auto
				_confirm_dialog.dialog_text = \
					"SLOT %d already contains a simulation record.\nOverwrite?" % slot_n
				_confirm_dialog.popup_centered()
			else:
				_do_new_game(slot_n)
		"load":
			if SaveSystem.has_save(slot_n, is_auto):
				close()
				SaveSystem.load_save(slot_n, is_auto)

func _on_overwrite_confirmed() -> void:
	if _pending_slot > 0:
		_do_new_game(_pending_slot)
	_pending_slot = -1

func _do_new_game(slot_n: int) -> void:
	close()
	SaveSystem.new_game(slot_n)
