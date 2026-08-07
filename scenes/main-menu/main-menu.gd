extends "res://scenes/base.gd"

# ══════════════════════════════════════════════════════════════
# 节点引用
# ══════════════════════════════════════════════════════════════

@onready var _continue_btn:     Button         = $ButtonsVBox/ContinueButton
@onready var _save_slot_panel:  SaveSlotPanel  = $SaveSlotPanel

# ══════════════════════════════════════════════════════════════
# 主菜单场景不触发自动存档
# ══════════════════════════════════════════════════════════════

func _should_auto_save() -> bool:
	return false

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	# 检查是否有任意存档存在，决定 continue 按钮是否可用
	var any_save := false
	for n in range(1, SaveSlotPanel.SLOT_COUNT + 1):
		if SaveSystem.has_save(n, false) or SaveSystem.has_save(n, true):
			any_save = true
			break
	_continue_btn.disabled = not any_save

# ══════════════════════════════════════════════════════════════
# 按钮回调
# ══════════════════════════════════════════════════════════════

func _on_new_game_pressed() -> void:
	_save_slot_panel.open("new_game")

func _on_continue_pressed() -> void:
	_save_slot_panel.open("load")
