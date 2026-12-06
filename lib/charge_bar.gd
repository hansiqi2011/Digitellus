extends ProgressBar

@export var player_path: NodePath
var _player: Player = null

func _ready() -> void:
	_player = get_node_or_null(player_path) as Player
	min_value = 0.0
	max_value = 100.0
	show_percentage = true
	visible = false

func _process(_delta: float) -> void:
	if _player == null:
		visible = false
		return
	visible = _player.is_charging()
	if not visible:
		return
	value = _player.get_charge_ratio() * 100.0
	if is_equal_approx(value, 100.0):
		modulate = Color(0.35, 1.0, 0.45)
	elif _player.can_release_charge():
		modulate = Color(1.0, 0.85, 0.25)
	else:
		modulate = Color(0.35, 0.7, 1.0)
