class_name Entity
extends CharacterBody2D

# MovementMode 已通过 class_name 声明为全局类，无需 preload，直接使用即可。

@export_category("Configuration")
@export_file(".json") var config_path: String = ""

# ══════════════════════════════════════════════════════════════
# CONFIGURABLE PSEUDO-CONSTANTS
# 在子类的 _ready() 中覆盖；运行时视为常量。
# ══════════════════════════════════════════════════════════════

# ── 状态 ──────────────────────────────────────────────────────
var MAX_HP: int = 100
var ALLOW_MOVE: bool = true
var ALLOW_ATTACK: bool = true

# ── 运动：通用 ────────────────────────────────────────────────
# 空中水平加速度系数（0.0 = 完全无法调向，1.0 = 与地面相同）。
# 独立于运动模式，对所有模式统一生效。
var AIR_CONTROL: float = 0.0

# 重力缩放倍率（相对项目默认重力）。0 = 不受重力（飞行单位）。
var GRAVITY_SCALE: float = 1.0

# ── 运动：跳跃（仅 ALLOW_JUMP = true 时有效）─────────────────
var ALLOW_JUMP: bool = false
var JUMP_FORCE: float = -500.0
# 起跳瞬间水平速度乘数（0~1）。1.0 = 不削减，0.8 = 起跳时水平速度变为 80%。
var JUMP_HORIZONTAL_DAMPING: float = 0.8

# ── 运动：默认模式 ────────────────────────────────────────────
# 无外部切换指令时应回退的运动模式名。
# 由 _apply_config 从 JSON 的 movement.default_mode 写入。
var DEFAULT_MODE: String = ""

# ══════════════════════════════════════════════════════════════
# AUTO-CALCULATED PSEUDO-CONSTANTS
# 由 _apply_movement_mode() 推导，切换模式时自动刷新。勿直接赋值。
# ══════════════════════════════════════════════════════════════

# 当前模式的平衡速度（从 MovementMode.speed 复制，供外部读取）
var _current_speed: float = 300.0

# 水平驱动加速度（px/s²）= speed / tau_accel
var _HORIZONTAL_ACCELERATION: float = 0.0

# 加速阶段阻尼系数 = 1 / tau_accel（按键方向与速度方向一致时使用）
var _DRAG_ACCEL: float = 0.0

# 制动阶段阻尼系数 = 1 / tau_brake（无输入或反向输入时使用）
var _DRAG_BRAKE: float = 0.0

# ══════════════════════════════════════════════════════════════
# MOVEMENT MODE REGISTRY
# ══════════════════════════════════════════════════════════════

# 运动模式注册表：{ mode_name: MovementMode }
var _movement_modes: Dictionary = {}

# 当前激活的模式名（空字符串表示未初始化）
var _current_mode_name: String = ""

# ══════════════════════════════════════════════════════════════
# MEMBER VARIABLES（运行时状态）
# ══════════════════════════════════════════════════════════════

# ── 状态 ──────────────────────────────────────────────────────
var hp: int = 0 # _ready() 中初始化为 MAX_HP
var is_alive: bool = true
var facing_right: bool = true :
	set(value):
		if facing_right == value:
			return
		facing_right = value
		if _attack_debug_node != null:
			_attack_debug_node.queue_redraw()

# ── 运动 ──────────────────────────────────────────────────────
## 当前帧水平输入方向（-1 / 0 / +1），由子类的 _physics_process 写入，
## 供 do_horizontal_move() 读取。
var dir: float = 0.0
var takeoff_vel_x: float = 0.0 # 起跳瞬间记录的水平速度
## 本帧是否执行了跳跃。由 do_jump() 置 true，_physics_process 末尾重置。
## 用于在跳跃当帧让 do_horizontal_move 走空中分支，
## 因为 is_on_floor() 在 move_and_slide() 执行前不会刷新。
var _jumped_this_frame: bool = false

## 本帧净加速度（px/s²）。每帧由 Entity._physics_process 重置为零，
## 各 do_...() 方法向其写入各自负责的分量，最终统一积分到 velocity。
var acceleration: Vector2 = Vector2.ZERO

# ── 战斗 ──────────────────────────────────────────────────────
var attack: int = 10
var defense: int = 5
var attack_range: float = 40.0
var attack_cooldown: float = 0.5
## 扇形攻击的张角（弧度）。PI = 180°（半圆），TAU = 360°（全圆）。
var attack_angle: float = PI

## 攻击模式注册表：{ mode_name: AttackMode }
var _attack_modes: Dictionary = {}
var _current_attack_mode_name: String = ""
var DEFAULT_ATTACK_MODE: String = ""

## 攻击冷却计时器（s），由 _execute_attack() 设置，_physics_process 倒计时。
var _attack_cooldown_timer: float = 0.0

## 攻击预备时间（s）。0 = 无预备，直接命中。
var attack_windup: float = 0.0

## 预备计时器（s）。> 0 表示正在预备中，归零时执行命中判定。
var _windup_timer: float = 0.0

## 全局开关：是否输出 HitArea body_entered/body_exited 事件日志。
## 由场景脚本（test-level.gd）统一控制。
static var hit_area_log_enabled: bool = false

## 攻击判定扫描的碰撞层掩码。
## 默认 1（layer 1 = player），即敌人只打玩家。
## Player 在 _ready() 中覆写为 2（layer 2 = enemy），只打敌人。
var hit_area_mask: int = 1  # layer 1 = player

## 攻击判定形状（复用，避免每次攻击都 new）。
var _attack_shape: CircleShape2D = CircleShape2D.new()

# ── 重力（从项目设置读取，子类可覆盖）────────────────────────
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	hp = MAX_HP
	_attack_shape.radius = attack_range
	_setup_attack_debug_draw()

func _process(_delta: float) -> void:
	if _attack_debug_node != null:
		_attack_debug_node.queue_redraw()

## 攻击范围 debug 绘制节点，内部管理，不污染子类的 _draw()。
var _attack_debug_node: Node2D = null

func _setup_attack_debug_draw() -> void:
	_attack_debug_node = Node2D.new()
	_attack_debug_node.name = "_AttackDebug"
	_attack_debug_node.draw.connect(_draw_attack_range)
	add_child(_attack_debug_node)

func _draw_attack_range() -> void:
	var base_angle := 0.0 if facing_right else PI
	var half       := attack_angle * 0.5
	var arc_from   := base_angle - half
	var arc_to     := base_angle + half
	var steps      := 32
	var rim        := Color(1.0, 0.0, 0.0, 0.9)

	# ── 外层扇形（始终）：低透明度底色 ──────────────────────────
	var base_fill := Color(1.0, 0.0, 0.0, _HIT_AREA_ALPHA_IDLE)
	_draw_sector(_attack_debug_node, arc_from, arc_to, attack_range, base_fill, steps)

	# ── 内层扇形（进度）─────────────────────────────────────────
	if _windup_timer > 0.0 and attack_windup > 0.0:
		# 预备阶段：从圆心向外扩散，progress 0→1
		var progress := 1.0 - clampf(_windup_timer / attack_windup, 0.0, 1.0)
		var inner_r  := attack_range * progress
		var fill     := Color(1.0, 0.0, 0.0, _HIT_AREA_ALPHA_ACTIVE)
		_draw_sector(_attack_debug_node, arc_from, arc_to, inner_r, fill, steps)
	elif _attack_cooldown_timer > 0.0:
		# 冷却阶段：高透明度区域从外向内收缩（progress 1→0）
		var progress := clampf(_attack_cooldown_timer / attack_cooldown, 0.0, 1.0)
		var inner_r  := attack_range * progress
		var fill     := Color(1.0, 0.0, 0.0, _HIT_AREA_ALPHA_ACTIVE)
		_draw_sector(_attack_debug_node, arc_from, arc_to, inner_r, fill, steps)

	# ── 边框（始终）──────────────────────────────────────────────
	_attack_debug_node.draw_arc(Vector2.ZERO, attack_range, arc_from, arc_to, steps, rim, 1.5)
	_attack_debug_node.draw_line(Vector2.ZERO, Vector2(cos(arc_from), sin(arc_from)) * attack_range, rim, 1.5)
	_attack_debug_node.draw_line(Vector2.ZERO, Vector2(cos(arc_to),   sin(arc_to))   * attack_range, rim, 1.5)

## 绘制扇形多边形辅助方法。
func _draw_sector(node: Node2D, arc_from: float, arc_to: float, radius: float, color: Color, steps: int) -> void:
	if radius <= 0.0:
		return
	var pts := PackedVector2Array()
	pts.append(Vector2.ZERO)
	for i in range(steps + 1):
		var a := lerpf(arc_from, arc_to, float(i) / float(steps))
		pts.append(Vector2(cos(a), sin(a)) * radius)
	node.draw_colored_polygon(pts, color)

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# 子类的 _physics_process 应在处理输入、调用 do_...() 后，
# 调用 super._physics_process(delta) 执行积分与 move_and_slide。
# ══════════════════════════════════════════════════════════════


func _physics_process(delta: float) -> void:
	# 攻击冷却倒计时
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer -= delta
	# 预备倒计时：归零时执行实际命中
	if _windup_timer > 0.0:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_windup_timer = 0.0
			_execute_attack()
	# 统一积分：将本帧各 do_...() 写入的加速度分量合并到 velocity
	velocity += acceleration * delta
	move_and_slide()
	# 每帧结束后重置，供下一帧各 do_...() 重新写入
	acceleration = Vector2.ZERO
	_jumped_this_frame = false

# ══════════════════════════════════════════════════════════════
# ACTION API
# 以下方法在基类中均为空实现（相当于虚方法）。
# 子类按需 override，不需要的方法不必 override。
# ══════════════════════════════════════════════════════════════

## 将重力写入 acceleration.y。
## 子类 _physics_process 中调用，然后 super._physics_process 完成积分。
func do_gravity(_delta: float) -> void:
	if not is_on_floor():
		acceleration.y += _gravity * GRAVITY_SCALE

## 处理跳跃：直接修改 velocity.y（瞬时冲量，不经过 acceleration）。
## wants_jump 由子类根据输入或 AI 决策传入。
## 满足条件时记录 takeoff_vel_x、施加 JUMP_FORCE、置 _jumped_this_frame。
func do_jump(wants_jump: bool = false) -> void:
	if ALLOW_JUMP and wants_jump and is_on_floor():
		takeoff_vel_x = velocity.x * JUMP_HORIZONTAL_DAMPING
		velocity.x = takeoff_vel_x
		velocity.y = JUMP_FORCE
		_jumped_this_frame = true

## 处理水平移动：读取 dir，写入 acceleration.x，并应用阻尼与速度钳制。
## 阻尼直接修改 velocity.x（比例衰减，不适合纳入 acceleration）。
## 子类可 override 以注入额外逻辑（如体力系统），但需在末尾调用 super.do_horizontal_move(delta)。
func do_horizontal_move(delta: float) -> void:
	var on_ground := is_on_floor() and not _jumped_this_frame
	var mode := get_movement_mode_resource(_current_mode_name)

	if on_ground:
		if mode != null and mode.is_instant:
			# 瞬时模式：直接设置速度到目标值，无加速过程
			velocity.x = dir * _current_speed
		else:
			acceleration.x += dir * _HORIZONTAL_ACCELERATION

			var is_braking: bool = dir == 0.0 or sign(dir) != sign(velocity.x)
			var drag := _DRAG_BRAKE if is_braking else _DRAG_ACCEL
			# 钳制 drag * delta 到 [0, 1)，防止 tau < delta 时欧拉积分发散导致速度反向
			velocity.x -= velocity.x * minf(drag * delta, 0.99)

			velocity.x = clamp(velocity.x, -_current_speed, _current_speed)
	else:
		# 空中：AIR_CONTROL 缩减加速度，无阻尼
		acceleration.x += dir * _HORIZONTAL_ACCELERATION * AIR_CONTROL

		if takeoff_vel_x >= 0.0:
			velocity.x = clamp(velocity.x, -_current_speed, max(takeoff_vel_x, 0.0))
		else:
			velocity.x = clamp(velocity.x, min(takeoff_vel_x, 0.0), _current_speed)

## 注册一个攻击模式。
func register_attack_mode(mode_name: String, mode: AttackMode) -> void:
	_attack_modes[mode_name] = mode
	if _current_attack_mode_name == mode_name:
		_apply_attack_mode(mode)

## 切换到已注册的攻击模式。模式名为空字符串表示禁止攻击。
func set_attack_mode(mode_name: String) -> void:
	if mode_name == _current_attack_mode_name:
		return
	_current_attack_mode_name = mode_name
	if mode_name == "":
		return  # 空字符串 = 禁止攻击，不应用任何模式参数
	var mode := _attack_modes.get(mode_name, null) as AttackMode
	if mode == null:
		push_warning("Entity: attack mode '%s' is not registered." % mode_name)
		return
	_apply_attack_mode(mode)

## 将 AttackMode 参数写入 Entity 对应字段。
func _apply_attack_mode(mode: AttackMode) -> void:
	attack          = mode.damage
	attack_range    = mode.attack_range
	attack_cooldown = mode.attack_cooldown
	attack_windup   = mode.windup
	attack_angle    = mode.attack_angle

## 返回当前攻击模式名。
func get_attack_mode() -> String:
	return _current_attack_mode_name

## 返回已注册的 AttackMode Resource。
func get_attack_mode_resource(mode_name: String) -> AttackMode:
	return _attack_modes.get(mode_name, null)

## 统一攻击入口：检查冷却和权限后，启动预备计时（或立即命中）。
## 子类可 override 以注入额外逻辑（如同步武器参数）。
func try_attack() -> void:
	if _attack_cooldown_timer > 0.0:
		return
	if _windup_timer > 0.0:
		return  # 已在预备中
	if not ALLOW_ATTACK:
		return
	if attack_windup > 0.0:
		_windup_timer = attack_windup  # 进入预备阶段
	else:
		_execute_attack()              # 无预备，直接命中

## 执行实际命中判定，由 try_attack() 或预备计时归零时调用。
func _execute_attack() -> void:
	_attack_shape.radius = attack_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape          = _attack_shape
	query.transform      = Transform2D(0.0, global_position)
	query.collision_mask = hit_area_mask
	query.exclude        = [get_rid()]
	var hits := get_world_2d().direct_space_state.intersect_shape(query)
	var facing_dir := Vector2.RIGHT if facing_right else Vector2.LEFT
	var half_angle := attack_angle * 0.5
	for hit in hits:
		var body := hit["collider"] as Node2D
		if body == null:
			continue
		var to_target := (body.global_position - global_position)
		if to_target.length_squared() > 0.0:
			var angle := facing_dir.angle_to(to_target.normalized())
			if abs(angle) > half_angle:
				continue
		_on_hit(body)
	_attack_cooldown_timer = attack_cooldown

## 命中回调虚方法（A1 模式）。基类默认直接用 attack 属性造成伤害。
## Player override 以转发给 Weapon.on_hit()。
func _on_hit(body: Node2D) -> void:
	if body is Entity:
		(body as Entity).take_damage(attack, null)

## 保留向后兼容，直接调 try_attack()。
func do_attack() -> void:
	try_attack()

## 命中事件日志。
func _log_hit(body: Node2D) -> void:
	if Entity.hit_area_log_enabled:
		print("[Hit] [%s] → %s" % [name, body.name])

## 受击接口。由武器的 on_hit() 调用。
## amount：原始伤害值（防御减免留待后续实现）。
## source_weapon：来源武器节点，供未来特殊效果使用（如燃烧、减速等）。
func take_damage(amount: int, _source_weapon: Weapon = null) -> void:
	if not is_alive:
		return
	hp = max(hp - amount, 0)
	if hp == 0:
		is_alive = false
		process_mode = Node.PROCESS_MODE_DISABLED
		_on_death()
	hit_received.emit(_source_weapon)
	_play_hit_flash()

## 死亡回调虚方法。子类 override 以实现死亡后处理（如删除节点）。
func _on_death() -> void:
	pass

## 受击闪烁颜色。子类覆写以实现不同效果。
func _get_hit_flash_color() -> Color:
	return Color(1.0, 1.0, 1.0, 1.0)  # 基类默认白色

## 受击闪烁：找到第一个 Polygon2D，快速切换到闪烁色后渐变恢复原色。
func _play_hit_flash() -> void:
	var poly := _find_polygon()
	if poly == null:
		return
	var original_color := poly.color
	poly.color = _get_hit_flash_color()
	var tween := create_tween()
	tween.tween_property(poly, "color", original_color, 0.2)

func _find_polygon() -> Polygon2D:
	for child in get_children():
		if child is Polygon2D:
			return child as Polygon2D
	return null

## 受击信号。take_damage() 每次调用时发出，无论是否造成伤害。
## source_weapon：来源武器节点（可为 null）。
signal hit_received(source_weapon: Node)

# ══════════════════════════════════════════════════════════════
# DEBUG HUD AREA COOLDOWN VISUAL
# ══════════════════════════════════════════════════════════════

## HitArea debug_color 的 alpha 范围：冷却结束（低）→ 刚攻击（高）。
const _HIT_AREA_ALPHA_IDLE:   float = 0.08
const _HIT_AREA_ALPHA_ACTIVE: float = 0.55

## 返回攻击冷却进度：0.0 = 刚攻击（冷却中），1.0 = 冷却结束（可再次攻击）。
func get_attack_cooldown_progress() -> float:
	if attack_cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(_attack_cooldown_timer / attack_cooldown, 0.0, 1.0)

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

## 要在 HUD 中显示的字段列表，顺序即显示顺序。
## 子类可覆写此变量以添加或精简显示内容。
## 支持的字段名见 _format_hud_field()。
@export var hud_stats_fields: Array[String] = ["hp", "atk", "def", "spd_x", "spd_y", "windup", "cd"]

## 返回供 HUD 显示的调试信息字符串。
## 遍历 hud_stats_fields，调用 _format_hud_field() 格式化每一行。
## label_name：显示在标题行的名称，默认使用节点名。
func get_hud_stats(label_name: String = "") -> String:
	var name_str: String = label_name if label_name != "" else str(name)
	var lines: Array[String] = ["[ %s ]" % name_str]
	for field in hud_stats_fields:
		var line := _format_hud_field(field)
		if line != "":
			lines.append(line)
	return "\n".join(lines)

## 根据字段名返回格式化的单行 HUD 文本。
## 子类 override 以处理自己新增的字段，未识别的字段调用 super。
## 基类 _: 分支：尝试将 field 当作 Entity 属性名直接读取（Object.get()）。
func _format_hud_field(field: String) -> String:
	match field:
		"hp":    return "  HP:      %d / %d" % [hp, MAX_HP]
		"atk":    return "  ATK:     %d" % attack
		"def":    return "  DEF:     %d" % defense
		"spd_x":  return "  spd-x:   %.0f" % velocity.x
		"spd_y":  return "  spd-y:   %.0f" % velocity.y
		"windup": return "  windup:  %.2f / %.2f" % [_windup_timer, attack_windup]
		"cd":     return "  cd:      %.2f / %.2f" % [_attack_cooldown_timer, attack_cooldown]
		_:
			var val = get(field)
			if val != null:
				return "  %s: %s" % [field, str(val)]
			return ""

# ══════════════════════════════════════════════════════════════
# MOVEMENT MODE API
# ══════════════════════════════════════════════════════════════

## 注册一个运动模式。name 为模式标识符（如 "walk"、"sprint"）。
## 可重复调用以覆盖已有模式（用于运行时动态修改参数）。
func register_movement_mode(mode_name: String, mode: MovementMode) -> void:
	_movement_modes[mode_name] = mode
	# 若当前正在使用该模式，立即刷新 auto-calculated 参数
	if _current_mode_name == mode_name:
		_apply_movement_mode(mode)

## 切换到已注册的运动模式。模式不存在时打印警告并保持当前模式。
func set_movement_mode(mode_name: String) -> void:
	if not _movement_modes.has(mode_name):
		push_warning("Entity: movement mode '%s' is not registered." % mode_name)
		return
	if _current_mode_name == mode_name:
		return # 已是当前模式，无需刷新
	_current_mode_name = mode_name
	_apply_movement_mode(_movement_modes[mode_name])

## 返回当前模式名。
func get_movement_mode() -> String:
	return _current_mode_name

## 返回已注册的 MovementMode Resource（用于外部动态修改参数后调用 register 刷新）。
func get_movement_mode_resource(mode_name: String) -> MovementMode:
	return _movement_modes.get(mode_name, null)

# ── 内部：将 MovementMode 推导为 auto-calculated 常量 ─────────
func _apply_movement_mode(mode: MovementMode) -> void:
	_current_speed = mode.speed
	if mode.is_instant:
		# 瞬时模式：tau = 0，do_horizontal_move 直接设置速度，不使用加速度积分。
		# 将加速/阻尼系数置零，防止除以零并确保积分项无副作用。
		_DRAG_ACCEL = 0.0
		_DRAG_BRAKE = 0.0
		_HORIZONTAL_ACCELERATION = 0.0
	else:
		_DRAG_ACCEL = 1.0 / mode.tau_accel
		_DRAG_BRAKE = 1.0 / mode.tau_brake
		_HORIZONTAL_ACCELERATION = mode.speed * _DRAG_ACCEL

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION（由 EntityFactory 调用）
# ══════════════════════════════════════════════════════════════

## 从解析好的 JSON Dictionary 批量设置所有配置参数。
## EntityFactory.create() 在实例化后立即调用此方法。
## 子类可 override 此方法以处理额外的子类专属字段，
## 但必须在开头调用 super._apply_config(data)。
func _apply_config(data: Dictionary) -> void:
	# ── state ──────────────────────────────────────────────────
	var state: Dictionary = data.get("state", {})
	if state.has("max_hp"): MAX_HP = int(state["max_hp"])

	# ── abilities ───────────────────────────────────────────────
	var abilities: Dictionary = data.get("abilities", {})
	if abilities.has("allow_move"): ALLOW_MOVE = bool(abilities["allow_move"])
	if abilities.has("allow_attack"): ALLOW_ATTACK = bool(abilities["allow_attack"])

	# ── combat ─────────────────────────────────────────────────
	var combat: Dictionary = data.get("combat", {})
	if combat.has("attack"):  attack  = int(combat["attack"])
	if combat.has("defense"): defense = int(combat["defense"])

	# ── attack modes ────────────────────────────────────────────
	var attack_modes_cfg: Dictionary = combat.get("modes", {})
	for mode_name in attack_modes_cfg:
		var m: Dictionary = attack_modes_cfg[mode_name]
		var am := AttackMode.new(
			int(m.get("damage",            attack)),
			float(m.get("attack_range",    attack_range)),
			float(m.get("attack_cooldown", attack_cooldown)),
			float(m.get("windup",          0.0)),
			_parse_angle(m.get("attack_angle", attack_angle)) if m.has("attack_angle") else attack_angle
		)
		register_attack_mode(mode_name, am)

	var default_attack_mode: String = combat.get("default_mode", "")
	if default_attack_mode != "":
		DEFAULT_ATTACK_MODE = default_attack_mode
		set_attack_mode(default_attack_mode)

	# ── movement ───────────────────────────────────────────────
	var mov: Dictionary = data.get("movement", {})
	if mov.has("air_control"): AIR_CONTROL = float(mov["air_control"])
	if mov.has("gravity_scale"): GRAVITY_SCALE = float(mov["gravity_scale"])
	if mov.has("allow_jump"): ALLOW_JUMP = bool(mov["allow_jump"])
	if mov.has("jump_force"): JUMP_FORCE = float(mov["jump_force"])
	if mov.has("jump_horizontal_damping"): JUMP_HORIZONTAL_DAMPING = float(mov["jump_horizontal_damping"])

	# ── movement modes ─────────────────────────────────────────
	var modes: Dictionary = mov.get("modes", {})
	for mode_name in modes:
		var m: Dictionary = modes[mode_name]
		var mm := MovementMode.new(
			float(m.get("speed", 300.0)),
			float(m.get("tau_accel", 0.20)),
			float(m.get("tau_brake", 0.12))
		)
		register_movement_mode(mode_name, mm)

	var default_mode: String = mov.get("default_mode", "")
	if default_mode != "":
		DEFAULT_MODE = default_mode
		set_movement_mode(default_mode)

	# ── 初始化运行时状态 ───────────────────────────────────────
	hp = MAX_HP

## 将角度字段值（数字或含 PI/TAU 的表达式字符串）解析为弧度 float。
## 支持：纯数字、以及包含 PI 或 TAU 的简单四则运算表达式。
## 例："PI"、"PI / 6"、"PI * 2"、"TAU / 3"、"PI / 2 + PI / 6" 均合法。
static func _parse_angle(val) -> float:
	if val is float or val is int:
		return float(val)
	# 将独立的 PI/TAU 替换为数值（用正则确保只匹配完整词，避免 HALF_PI 中的 PI 被误替换）
	var expr_str: String = str(val)
	var rx := RegEx.new()
	rx.compile("\\bTAU\\b")
	expr_str = rx.sub(expr_str, str(TAU), true)
	rx.compile("\\bPI\\b")
	expr_str = rx.sub(expr_str, str(PI), true)
	var expr := Expression.new()
	var err := expr.parse(expr_str)
	if err != OK:
		push_warning("Entity._parse_angle: cannot parse '%s', using PI" % val)
		return PI
	var result = expr.execute([], null)
	if expr.has_execute_failed():
		push_warning("Entity._parse_angle: cannot evaluate '%s', using PI" % val)
		return PI
	return float(result)
