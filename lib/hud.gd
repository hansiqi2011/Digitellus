extends Label

## HUD 调试面板。
## 由 test-level.gd 在 _ready() 中调用 register_entity() 注入要显示的 Entity 列表。
## 每帧调用各 Entity 的 get_hud_stats() 拼接文本，不感知具体子类细节。

# 已注册的 Entity 列表，元素为 [entity, label_name] 对
var _entries: Array = []

@onready var player = get_node("../../Judas")

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 注册一个 Entity 到 HUD 显示列表。
## entity：要显示的 Entity 节点。
## label_name：标题行显示的名称；留空则使用节点名。
func register_entity(entity: Entity, label_name: String = "") -> void:
	_entries.append([entity, label_name])

# ══════════════════════════════════════════════════════════════
# LOOP
# ══════════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	var lines: Array[String] = []
	lines.append("FPS: %d" % roundi(1.0 / delta))

	for entry in _entries:
		var entity: Entity = entry[0]
		var label: String = entry[1]
		if entity == null:
			continue
		lines.append("")
		lines.append(entity.get_hud_stats(label))

	# lines.append("weapon locked entities [%s]" % ", ".join(player._weapon._hit_area.get_overlapping_bodies()))
	text = "\n".join(lines)
