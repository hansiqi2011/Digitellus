extends CanvasLayer

## 暂停菜单。
## process_mode = ALWAYS，确保暂停时仍能响应按钮。
## 由场景脚本通过 toggle() 呼出/关闭。

@onready var btn_resume: Button = $Panel/VBox/BtnResume
@onready var btn_quit:   Button = $Panel/VBox/BtnQuit

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	btn_resume.pressed.connect(_on_resume)
	btn_quit.pressed.connect(_on_quit)

func toggle() -> void:
	if visible:
		_on_resume()
	else:
		show()
		get_tree().paused = true

func _on_resume() -> void:
	hide()
	get_tree().paused = false

func _on_quit() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main-menu/main-menu.tscn")
