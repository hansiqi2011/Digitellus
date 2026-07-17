extends CanvasLayer

## Game Over 界面。
## 初始隐藏，玩家死亡时由 player.gd 调用 show_game_over() 显示。
## 使用 process_mode = ALWAYS 确保暂停时仍能响应按钮。

@onready var overlay: ColorRect  = $Overlay
@onready var title: Label        = $Panel/VBox/Title
@onready var btn_restart: Button = $Panel/VBox/BtnRestart
@onready var btn_quit: Button    = $Panel/VBox/BtnQuit

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	btn_restart.pressed.connect(_on_restart)
	btn_quit.pressed.connect(_on_quit)

## 由 player.gd 在死亡时调用。
## scene_path：当前场景路径，用于重载。
func show_game_over(scene_path: String) -> void:
	show()
	# 暗屏从全透明渐变到半透明
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_IDLE)  # 暂停时也能运行
	tween.tween_property(overlay, "color", Color(0.0, 0.0, 0.0, 0.65), 0.6)
	_scene_path = scene_path

var _scene_path: String = ""

func _on_restart() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(_scene_path)

func _on_quit() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main-menu/main-menu.tscn")
