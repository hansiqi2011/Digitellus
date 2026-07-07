extends "res://scenes/base.gd"

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		get_tree().change_scene_to_file("res://scenes/main-menu/main-menu.tscn")
