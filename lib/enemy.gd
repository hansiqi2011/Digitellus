class_name Enemy
extends Entity

## 通用 AI 敌人基类。
## 负责从 JSON 加载配置、通过 AIEntityFactory 动态挂载行为包。
## 行为包（AIBehavior 子类）作为子节点，在 tick_physics() 中
## 直接操作 Entity 属性（dir、facing_right 等）和调用方法（try_attack 等）。
## 本类的 _physics_process 只负责物理积分，不感知任何 behavior 细节。

const EntityFactory   := preload("res://lib/EntityFactory.gd")
const AIEntityFactory := preload("res://lib/AIEntityFactory.gd")

# ══════════════════════════════════════════════════════════════
# 配置
# ══════════════════════════════════════════════════════════════

@export var target_path: NodePath = NodePath("")

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW 配置
# ══════════════════════════════════════════════════════════════

@export var show_ai_debug: bool = true

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	if config_path == "":
		push_warning("Enemy (%s): config_path is empty, skipping JSON config." % name)
	else:
		var data := EntityFactory.load_config(config_path)
		if not data.is_empty():
			_apply_config(data)
			AIEntityFactory.build_ai(self, data)
		else:
			push_warning("Enemy (%s): failed to load config '%s'." % [name, config_path])

	super._ready()

	# 解析追击目标
	var target_node: Node2D = null
	if target_path != NodePath(""):
		target_node = get_node(target_path) as Node2D

	# 初始化所有 AIBehavior 子节点
	for child in get_children():
		if child is AIBehavior:
			var cfg := {"target_node": target_node, "origin_x": global_position.x}
			(child as AIBehavior).setup_behavior(self, cfg)
			# 连接受击信号
			var b := child as AIBehavior
			hit_received.connect(func(_src): b.on_hit_received())

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW
# ══════════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if show_ai_debug:
		queue_redraw()
	super._process(_delta)

func _draw() -> void:
	if not show_ai_debug:
		return
	for child in get_children():
		if child is AIBehavior and child.has_method("draw_debug"):
			child.draw_debug(self, global_position)

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
## 先手动驱动所有 behavior（写入 dir 等），再执行物理积分
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	dir = 0.0
	for child in get_children():
		if child is AIBehavior:
			(child as AIBehavior).tick_physics(delta)
	do_gravity(delta)
	do_jump(false)
	do_horizontal_move(delta)
	super._physics_process(delta)

# ══════════════════════════════════════════════════════════════
# 回调
# ══════════════════════════════════════════════════════════════

func _on_hit(body: Node2D) -> void:
	print("[%s] attack → hit [%s]" % [name, body.name])
	super._on_hit(body)

func _on_death() -> void:
	queue_free()

# ══════════════════════════════════════════════════════════════
# 存档接口
# ══════════════════════════════════════════════════════════════

## Enemy 新增 save schema：AI Phase 名称。
func get_own_save_schema() -> Dictionary:
	return {
		"ai_phase": { "type": "String", "default": "" },
	}

func get_save_schema() -> Dictionary:
	return ConfigLoader.merge_schema(Entity._entity_save_schema(), get_own_save_schema())

## 序列化 Entity 通用字段 + AI Phase。
func save_state() -> Dictionary:
	var data := ConfigLoader.extract(get_save_schema(), self)
	# ai_phase 不是 self 的直接属性，从 AIBehavior 子节点读取
	for child in get_children():
		if child is AIBehavior:
			data["ai_phase"] = (child as AIBehavior).get_current_phase_name()
			break
	return { "entities": { name: data } }

## 还原 Entity 通用字段 + AI Phase。
func load_state(save_data: SaveData) -> void:
	var data: Dictionary = save_data.entities.get(name, {})
	if data.is_empty():
		return
	ConfigLoader.apply(get_save_schema(), self, data)
	# 还原 AI Phase
	var phase: String = str(data.get("ai_phase", ""))
	if phase != "":
		for child in get_children():
			if child is AIBehavior:
				(child as AIBehavior).restore_phase(phase)
				break
	if not is_alive:
		queue_free()

func _get_hit_flash_color() -> Color:
	return Color(1.0, 0.25, 0.25, 1.0)  # 红色：敌人受击特效
