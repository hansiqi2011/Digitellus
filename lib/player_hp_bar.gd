extends ProgressBar

## 玩家生命值条。
## 每帧读取玩家 hp/MAX_HP 更新显示。
## 受击时填充色变红，随后 0.4s 渐变恢复原色。

@export var player_path: NodePath = NodePath("")

const COLOR_NORMAL: Color = Color(0.2, 0.8, 0.2, 1.0)   # 正常：绿色
const COLOR_HIT:    Color = Color(1.0, 0.15, 0.15, 1.0) # 受击：红色
const COLOR_MID:    Color = Color(1.0, 0.85, 0.0, 1.0)  # 中间：黄色

var _player: Entity = null
var _fill_style: StyleBoxFlat = null

func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	value = 1.0
	# 创建可动态修改填充色的 StyleBoxFlat
	_fill_style = StyleBoxFlat.new()
	_fill_style.bg_color = COLOR_NORMAL
	add_theme_stylebox_override("fill", _fill_style)
	if player_path != NodePath(""):
		_player = get_node(player_path) as Entity
		_player.hit_received.connect(_on_hit_received)

func _process(_delta: float) -> void:
	if _player == null:
		return
	value = float(_player.hp) / float(_player.MAX_HP)

func _on_hit_received(_src) -> void:
	if _fill_style == null:
		return
	# 死亡时立即清零并保持红色，不启动渐变（游戏即将暂停）
	if _player != null and not _player.is_alive:
		value = 0.0
		_fill_style.bg_color = COLOR_HIT
		return
	_fill_style.bg_color = COLOR_HIT
	var tween := create_tween()
	tween.tween_property(_fill_style, "bg_color", COLOR_MID,    0.2)
	tween.tween_property(_fill_style, "bg_color", COLOR_NORMAL, 0.2)
