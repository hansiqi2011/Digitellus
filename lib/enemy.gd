class_name Enemy
extends Entity

## 通用 AI 敌人基类。
## 负责从 JSON 加载配置、通过 AIEntityFactory 动态挂载行为包。
## 行为包（AIBehavior 子类）作为子节点，在自己的 _physics_process 中
## 直接操作 Entity 属性（dir、facing_right 等）和调用方法（do_attack 等）。
## 本类的 _physics_process 只负责物理积分，不感知任何 behavior 细节。

const EntityFactory   := preload("res://lib/EntityFactory.gd")
const AIEntityFactory := preload("res://lib/AIEntityFactory.gd")

# ══════════════════════════════════════════════════════════════
# 配置
# ══════════════════════════════════════════════════════════════

@export var target_path: NodePath = NodePath("")

# ══════════════════════════════════════════════════════════════
# 状态（供 HUD 等外部读取）
# ══════════════════════════════════════════════════════════════

var ai_mode: String = ""

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW 配置
# ══════════════════════════════════════════════════════════════

@export var show_movement_debug: bool = true

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	hud_stats_fields = ["hp", "atk", "def", "spd_x", "spd_y", "ai_mode"]

	if config_path == "":
		push_warning("Enemy (%s): config_path is empty, skipping JSON config." % name)
	else:
		var data := EntityFactory.load_config(config_path)
		if not data.is_empty():
			_apply_config(data)
			AIEntityFactory.build_ai(self, data)
		else:
			push_warning("Enemy (%s): failed to load config '%s'." % [name, config_path])

	# Entity._ready() 在此之前设置 physics_process_priority = 1，
	# 确保 behavior 子节点（priority=0）先于 Entity 执行 _physics_process
	super._ready()

	# 解析追击目标
	var target_node: Node2D = null
	if target_path != NodePath(""):
		target_node = get_node(target_path) as Node2D

	# 初始化所有 behavior 子节点
	for child in get_children():
		if child is AIBehavior:
			var cfg := {"target_node": target_node, "origin_x": global_position.x}
			(child as AIBehavior).setup_behavior(self, cfg)
			# 监听 mode_changed 信号（MovementBehaviorBase 及其子类发出）
			if child.has_signal("mode_changed"):
				child.mode_changed.connect(_on_ai_mode_changed)
				if child is MovementBehaviorBase:
					ai_mode = (child as MovementBehaviorBase).get_current_behavior_name()
			# 连接受击信号
			if child.has_method("on_hit_received"):
				hit_received.connect(func(_src): (child as AIBehavior).on_hit_received() if child.has_method("on_hit_received") else null)

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW
# ══════════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if show_movement_debug:
		queue_redraw()
	super._process(_delta)

func _draw() -> void:
	if not show_movement_debug:
		return
	for child in get_children():
		if child is MovementBehaviorBase:
			(child as MovementBehaviorBase).draw_debug(self, global_position)

# ══════════════════════════════════════════════════════════════
# 攻击
# ══════════════════════════════════════════════════════════════

func do_attack() -> void:
	print("[%s] attack" % name)
	# 从 AttackBehavior 子节点获取攻击范围
	var range := attack_range
	for child in get_children():
		if child is AttackBehavior:
			range = (child as AttackBehavior).get_attack_range()
			break
	activate_hit_area(range)

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# 先手动驱动所有 behavior（写入 dir 等），再执行物理积分
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	# 死亡后从场景树移除自身
	if not is_alive:
		queue_free()
		return
	# 重置 dir，behavior 将在本帧累加写入
	dir = 0.0
	# 驱动所有 behavior（时序保证：在物理积分之前）
	for child in get_children():
		if child is AIBehavior and child.has_method("tick_physics"):
			child.tick_physics(delta)
	# 物理积分
	do_gravity(delta)
	do_jump(false)
	do_horizontal_move(delta)
	super._physics_process(delta)

# ══════════════════════════════════════════════════════════════
# 信号响应
# ══════════════════════════════════════════════════════════════

func _on_ai_mode_changed(new_mode: String) -> void:
	ai_mode = new_mode
	if _movement_modes.has(new_mode):
		set_movement_mode(new_mode)
	else:
		set_movement_mode(DEFAULT_MODE)

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

func get_attack_cooldown_progress() -> float:
	for child in get_children():
		if child is AttackBehavior:
			var b := child as AttackBehavior
			if b.attack_state == null or b.attack_state.attack_cooldown <= 0.0:
				return 1.0
			return 1.0 - clampf(b.attack_state.get_cooldown_remaining() / b.attack_state.attack_cooldown, 0.0, 1.0)
	return 1.0

func _get_hit_flash_color() -> Color:
	return Color(1.0, 0.25, 0.25, 1.0)  # 红色：敌人受击特效

func _format_hud_field(field: String) -> String:
	match field:
		"atk_cd":
			for child in get_children():
				if child is AttackBehavior:
					return "  ATK-CD:  %.1fs" % (child as AttackBehavior).get_cooldown_remaining()
			return "  ATK-CD:  N/A"
	return super._format_hud_field(field)
