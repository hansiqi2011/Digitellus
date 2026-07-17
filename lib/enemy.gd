class_name Enemy
extends Entity

## 通用 AI 敌人基类。
## 负责从 JSON 加载配置、通过 AIEntityFactory 动态挂载行为包、
## 驱动 AI 物理循环、Debug Draw 以及 HUD 信息输出。
## 具体敌人型号（KAsR-03、KAsR-04 等）继承此类，
## 差异完全由各自的 JSON 配置体现，无需覆写任何方法。

const EntityFactory := preload("res://lib/EntityFactory.gd")
const AIEntityFactory := preload("res://lib/AIEntityFactory.gd")

# ══════════════════════════════════════════════════════════════
# 配置
# ══════════════════════════════════════════════════════════════

## JSON 配置文件路径，必须在 Inspector 中显式指定。
## 留空时打印警告并跳过配置（使用 Entity 默认值）。
#@export_file("*.json") var config_path: String = ""

## 追击目标节点，在 Inspector 中指定。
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
# 行为包引用（由 _ready() 中按名称获取）
# ══════════════════════════════════════════════════════════════

var _movement_behavior: MovementBehaviorBase
var _attack_behavior: AttackBehavior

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

	super._ready()

	# 行为包由 AIEntityFactory.build_ai() 通过 add_child 挂载，此时可按名查找
	_movement_behavior = get_node_or_null("MovementBehavior") as MovementBehaviorBase
	_attack_behavior = get_node_or_null("AttackBehavior") as AttackBehavior

	# 解析追击目标
	var target_node: Node2D = null
	if target_path != NodePath(""):
		target_node = get_node(target_path) as Node2D

	# 初始化行为包
	if _movement_behavior != null:
		_movement_behavior.setup(target_node, global_position.x)
		_movement_behavior.mode_changed.connect(_on_ai_mode_changed)
		ai_mode = _movement_behavior.get_current_behavior_name()
		# 若行为包支持受击通知，连接信号
		if _movement_behavior.has_method("on_hit_received"):
			hit_received.connect(
				func(_src): _movement_behavior.on_hit_received()
			)

	if _attack_behavior != null:
		_attack_behavior.setup(target_node)

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW
# ══════════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if show_movement_debug:
		queue_redraw()
	super._process(_delta)

func _draw() -> void:
	if show_movement_debug and _movement_behavior != null:
		_movement_behavior.draw_debug(self, global_position)

# ══════════════════════════════════════════════════════════════
# 攻击
# ══════════════════════════════════════════════════════════════

func do_attack() -> void:
	print("[%s] attack" % name)
	# 直接传入 MeleeAttackState 的范围，不写入 attack_range 字段
	var range := _attack_behavior.get_attack_range() if _attack_behavior != null else attack_range
	activate_hit_area()

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	if _movement_behavior != null:
		dir = _movement_behavior.get_dir(global_position)
	var wants_jump := _movement_behavior.get_wants_jump(global_position) if _movement_behavior != null else false
	var wants_attack := _attack_behavior.get_wants_attack(global_position) if _attack_behavior != null else false

	# 根据移动方向更新朝向（dir == 0 时保持上一帧朝向）
	if dir > 0.0:
		facing_right = true
	elif dir < 0.0:
		facing_right = false

	do_gravity(delta)
	do_jump(wants_jump)
	do_horizontal_move(delta)
	if wants_attack:
		do_attack()

	super._physics_process(delta)

# ══════════════════════════════════════════════════════════════
# 信号响应
# ══════════════════════════════════════════════════════════════

func _on_ai_mode_changed(new_mode: String) -> void:
	ai_mode = _movement_behavior.get_current_behavior_name()
	# AI 状态名与移动模式名一致时直接切换；不存在则回退到默认模式
	if _movement_modes.has(new_mode):
		set_movement_mode(new_mode)
	else:
		set_movement_mode(DEFAULT_MODE)

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

## 返回近战攻击冷却进度：0.0 = 刚攻击，1.0 = 可再次攻击。
func get_attack_cooldown_progress() -> float:
	if _attack_behavior == null:
		return 1.0
	var state := _attack_behavior.attack_state
	if state == null or state.attack_cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(state.get_cooldown_remaining() / state.attack_cooldown, 0.0, 1.0)

func _format_hud_field(field: String) -> String:
	match field:
		# ai_mode 是普通属性，走基类 _: 分支自动读取
		# atk_cd 需要计算，显式处理
		"atk_cd":
			var cd := "%.1fs" % _attack_behavior.get_cooldown_remaining() \
				if _attack_behavior != null else "N/A"
			return "  ATK-CD:  %s" % cd
	return super._format_hud_field(field)
