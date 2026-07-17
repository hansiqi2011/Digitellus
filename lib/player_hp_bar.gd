extends ProgressBar

## 玩家生命值条。
## 挂载到 ProgressBar 节点上，每帧读取玩家 hp/MAX_HP 更新显示。

@export var player_path: NodePath = NodePath("")

var _player: Entity = null

func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	value = 1.0
	if player_path != NodePath(""):
		_player = get_node(player_path) as Entity

func _process(_delta: float) -> void:
	if _player == null:
		return
	value = float(_player.hp) / float(_player.MAX_HP)
