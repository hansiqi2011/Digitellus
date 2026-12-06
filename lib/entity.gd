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
var AIR_CONTROL: float = 0.0

# 重力缩放倍率（相对项目默认重力）。0 = 不受重力（飞行单位）。
var GRAVITY_SCALE: float = 1.0

# ── 运动：跳跃 ───────────────────────────────────────────────
var ALLOW_JUMP: bool = false
var JUMP_FORCE: float = -500.0
var JUMP_HORIZONTAL_DAMPING: float = 0.8

# ── 运动：默认模式 ────────────────────────────────────────────
var DEFAULT_MODE: String = ""

# ══════════════════════════════════════════════════════════════
# AUTO-CALCULATED PSEUDO-CONSTANTS
# 由 _apply_movement_mode() 推导，切换模式时自动刷新。勿直接赋值。
# ══════════════════════════════════════════════════════════════

var _current_speed: float = 300.0
var _HORIZONTAL_ACCELERATION: float = 0.0
var _DRAG_ACCEL: float = 0.0
var _DRAG_BRAKE: float = 0.0

# ══════════════════════════════════════════════════════════════
# MOVEMENT MODE REGISTRY
# ══════════════════════════════════════════════════════════════

var _movement_modes: Dictionary = {}
var _current_mode_name: String = ""

# ══════════════════════════════════════════════════════════════
# MEMBER VARIABLES（运行时状态）
# ══════════════════════════════════════════════════════════════

# ── 状态 ──────────────────────────────────────────────────────
var hp: int = 0
var is_alive: bool = true
var facing_right: bool = true:
	set(value):
		if facing_right == value:
			return
		facing_right = value
		if _attack_debug_node != null:
			_attack_debug_node.queue_redraw()

# ── 运动 ──────────────────────────────────────────────────────
## 当前帧水平输入方向（-1 / 0 / +1），由子类的 _physics_process 写入。
var dir: float = 0.0
var takeoff_vel_x: float = 0.0
var _jumped_this_frame: bool = false
var acceleration: Vector2 = Vector2.ZERO

# ── 战斗：基础属性 ────────────────────────────────────────────
var attack: int = 10   # 无 AttackMode 时的备用伤害值
var defense: int = 5

# ── 战斗：AttackMode 注册表与引用 ────────────────────────────
## 攻击模式注册表：{ mode_name: AttackMode }
var _attack_modes: Dictionary = {}
var _current_attack_mode_name: String = ""
var _current_attack_mode: AttackMode = null   # 当前激活的 AttackMode 引用
var DEFAULT_ATTACK_MODE: String = ""

## 当前攻击独享的运行时上下文；共享 AttackMode 始终只读。
var _current_attack_context: AttackContext = null
var _active_charge: ActiveCharge = null

# ── 实体状态机 ───────────────────────────────────────────────
## 描述实体当前处于什么行动状态。
## 不局限于攻击流程，也包含硬直、被格挡等非攻击状态。
enum EntityState {
	IDLE,
	CHARGING,
	WINDUP,
	SWING,
	COOLDOWN,
	PARRIED,
	STUNNED
}
var _attack_phase: EntityState = EntityState.IDLE
var _attack_phase_timer: float = 0.0
## 本次 SWING 期间已命中的目标列表，SWING 结束时清空，防止同一目标多次命中。
var _hit_targets: Array = []

## 硬直状态：_stun_timer > 0 时锁定所有输入和攻击流程。
var _stun_timer: float = 0.0

## 击退状态：剩余时间 > 0 时无法自主移动。
var _knockback_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO

## 全局开关：是否输出命中事件日志。
static var hit_area_log_enabled: bool = false

## 攻击判定扫描的碰撞层掩码。
## 默认 1（layer 1 = player），即敌人只打玩家。
## Player 在 _ready() 中覆写为 2（layer 2 = enemy）。
var hit_area_mask: int = 1

## 攻击判定形状（复用，避免每次攻击都 new）。
var _attack_shape: CircleShape2D = CircleShape2D.new()


signal charge_started
signal charge_ready
signal charge_full
signal charge_resolved(result: ChargeResult)
# ── 重力 ──────────────────────────────────────────────────────
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_setup_attack_debug_draw()
	SceneBase.register_saveable(self)

func _process(_delta: float) -> void:
	if _attack_debug_node != null:
		_attack_debug_node.queue_redraw()

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW（攻击扇形）
# ══════════════════════════════════════════════════════════════

var _attack_debug_node: Node2D = null

func _setup_attack_debug_draw() -> void:
	_attack_debug_node = Node2D.new()
	_attack_debug_node.name = "_AttackDebug"
	_attack_debug_node.draw.connect(_draw_attack_range)
	add_child(_attack_debug_node)

func _draw_attack_range() -> void:
	var mode = _get_active_attack_mode()
	if mode == null:
		return
	var r: float = mode.attack_range
	var a: float = mode.angle
	var base_angle := 0.0 if facing_right else PI
	var half := a * 0.5
	var arc_from := base_angle - half
	var arc_to := base_angle + half
	var steps := 32
	var rim := Color(1.0, 0.0, 0.0, 0.9)
	_draw_sector(_attack_debug_node, arc_from, arc_to, r, Color(1.0, 0.0, 0.0, _HIT_AREA_ALPHA_IDLE), steps)
	match _attack_phase:
		EntityState.CHARGING:
			_draw_sector(_attack_debug_node, arc_from, arc_to, r * get_charge_ratio(), Color(0.2, 0.7, 1.0, _HIT_AREA_ALPHA_ACTIVE), steps)
		EntityState.WINDUP:
			if mode.windup > 0.0:
				var progress := 1.0 - clampf(_attack_phase_timer / mode.windup, 0.0, 1.0)
				_draw_sector(_attack_debug_node, arc_from, arc_to, r * progress, Color(1.0, 0.8, 0.0, _HIT_AREA_ALPHA_ACTIVE), steps)
		EntityState.SWING:
			_draw_sector(_attack_debug_node, arc_from, arc_to, r, Color(1.0, 0.0, 0.0, _HIT_AREA_ALPHA_ACTIVE), steps)
		EntityState.COOLDOWN:
			var progress := clampf(_attack_phase_timer / maxf(mode.cooldown, 0.001), 0.0, 1.0)
			_draw_sector(_attack_debug_node, arc_from, arc_to, r * progress, Color(0.5, 0.5, 0.5, _HIT_AREA_ALPHA_ACTIVE), steps)
		EntityState.PARRIED:
			var progress := clampf(_attack_phase_timer / maxf(mode.parried_duration, 0.001), 0.0, 1.0)
			_draw_sector(_attack_debug_node, arc_from, arc_to, r * progress, Color(0.6, 0.6, 0.6, _HIT_AREA_ALPHA_ACTIVE), steps)
		EntityState.STUNNED:
			_draw_sector(_attack_debug_node, arc_from, arc_to, r, Color(0.5, 0.0, 0.8, _HIT_AREA_ALPHA_ACTIVE), steps)
	_attack_debug_node.draw_arc(Vector2.ZERO, r, arc_from, arc_to, steps, rim, 1.5)
	_attack_debug_node.draw_line(Vector2.ZERO, Vector2(cos(arc_from), sin(arc_from)) * r, rim, 1.5)
	_attack_debug_node.draw_line(Vector2.ZERO, Vector2(cos(arc_to), sin(arc_to)) * r, rim, 1.5)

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
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	_tick_attack_phase(delta)
	velocity += acceleration * delta
	move_and_slide()
	acceleration = Vector2.ZERO
	_jumped_this_frame = false

func _tick_attack_phase(delta: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer -= delta
		if _stun_timer <= 0.0:
			_stun_timer = 0.0
			_attack_phase = EntityState.IDLE
		return
	if _attack_phase == EntityState.CHARGING:
		_tick_charge(delta)
		return
	var mode = _get_active_attack_mode()
	match _attack_phase:
		EntityState.WINDUP:
			_attack_phase_timer -= delta
			if _attack_phase_timer <= 0.0:
				var parry_source := _check_parry()
				if parry_source != null:
					parry_source._enter_parried()
					_enter_swing()
					_on_parry_success()
				else:
					_enter_swing()
		EntityState.SWING:
			_execute_attack_frame()
			_attack_phase_timer -= delta
			if _attack_phase_timer <= 0.0:
				_hit_targets.clear()
				_on_swing_ended()
				if _attack_phase == EntityState.SWING:
					_attack_phase_timer = mode.cooldown if mode != null else 0.0
					_attack_phase = EntityState.COOLDOWN
		EntityState.COOLDOWN:
			_attack_phase_timer -= delta
			if _attack_phase_timer <= 0.0:
				_attack_phase_timer = 0.0
				_attack_phase = EntityState.IDLE
				_current_attack_context = null
		EntityState.PARRIED:
			_attack_phase_timer -= delta
			if _attack_phase_timer <= 0.0:
				_attack_phase_timer = 0.0
				_attack_phase = EntityState.IDLE
				_current_attack_context = null
		EntityState.STUNNED:
			pass

# ══════════════════════════════════════════════════════════════
# ACTION API
# ══════════════════════════════════════════════════════════════

func do_gravity(_delta: float) -> void:
	if not is_on_floor():
		acceleration.y += _gravity * GRAVITY_SCALE

func do_jump(wants_jump: bool = false) -> void:
	if is_charging() and wants_jump:
		match _active_charge.config.jump_policy:
			ChargeConfig.ActionPolicy.BLOCK:
				return
			ChargeConfig.ActionPolicy.CANCEL:
				cancel_charge(&"jump")
	if ALLOW_JUMP and wants_jump and is_on_floor():
		takeoff_vel_x = velocity.x * JUMP_HORIZONTAL_DAMPING
		velocity.x = takeoff_vel_x
		velocity.y = JUMP_FORCE
		_jumped_this_frame = true

func do_horizontal_move(delta: float) -> void:
	if _knockback_timer > 0.0:
		_knockback_timer -= delta
		velocity.x = _knockback_velocity.x
		if _knockback_velocity.y != 0.0:
			velocity.y = _knockback_velocity.y
			_knockback_velocity.y = 0.0
		return
	var movement_scale := 1.0
	var input_dir := dir
	if is_charging():
		match _active_charge.config.movement_policy:
			ChargeConfig.ActionPolicy.BLOCK:
				input_dir = 0.0
			ChargeConfig.ActionPolicy.CANCEL:
				if not is_zero_approx(input_dir):
					cancel_charge(&"movement")
		if is_charging():
			movement_scale = _active_charge.config.movement_speed_multiplier
	var speed_limit := _current_speed * movement_scale
	var on_ground := is_on_floor() and not _jumped_this_frame
	var mode := get_movement_mode_resource(_current_mode_name)
	if on_ground:
		if mode != null and mode.is_instant:
			velocity.x = input_dir * speed_limit
		else:
			acceleration.x += input_dir * _HORIZONTAL_ACCELERATION * movement_scale
			var is_braking: bool = input_dir == 0.0 or sign(input_dir) != sign(velocity.x)
			var drag := _DRAG_BRAKE if is_braking else _DRAG_ACCEL
			velocity.x -= velocity.x * minf(drag * delta, 0.99)
			velocity.x = clamp(velocity.x, -speed_limit, speed_limit)
	else:
		acceleration.x += input_dir * _HORIZONTAL_ACCELERATION * AIR_CONTROL * movement_scale
		if takeoff_vel_x >= 0.0:
			velocity.x = clamp(velocity.x, -speed_limit, max(takeoff_vel_x, 0.0))
		else:
			velocity.x = clamp(velocity.x, min(takeoff_vel_x, 0.0), speed_limit)

# ══════════════════════════════════════════════════════════════

# ══════════════════════════════════════════════════════════════
# CHARGE / ATTACK EXECUTION API
# ══════════════════════════════════════════════════════════════

func begin_charge(config: ChargeConfig, source_state_id: StringName, input_action: StringName) -> bool:
	if config == null or _attack_phase != EntityState.IDLE or not ALLOW_ATTACK or _stun_timer > 0.0:
		return false
	_active_charge = ActiveCharge.new(config, source_state_id, input_action)
	_attack_phase = EntityState.CHARGING
	_attack_phase_timer = 0.0
	charge_started.emit()
	return true

func release_charge() -> ChargeResult:
	if _active_charge == null:
		return null
	var outcome := ChargeResult.Outcome.SUCCEEDED if _active_charge.elapsed >= _active_charge.config.required_duration else ChargeResult.Outcome.FAILED
	return _resolve_charge(outcome, &"")

func cancel_charge(reason: StringName) -> ChargeResult:
	if _active_charge == null:
		return null
	return _resolve_charge(ChargeResult.Outcome.INTERRUPTED, reason)

func _resolve_charge(outcome: ChargeResult.Outcome, reason: StringName) -> ChargeResult:
	var active := _active_charge
	var result := ChargeResult.new()
	result.source_state_id = active.source_state_id
	result.outcome = outcome
	result.elapsed = minf(active.elapsed, active.config.max_duration)
	result.ratio = clampf(result.elapsed / active.config.max_duration, 0.0, 1.0)
	result.was_full = result.elapsed >= active.config.max_duration
	result.interrupt_reason = reason
	result.config = active.config
	_active_charge = null
	_attack_phase = EntityState.IDLE
	_attack_phase_timer = 0.0
	charge_resolved.emit(result)
	return result

func _tick_charge(delta: float) -> void:
	if _active_charge == null:
		_attack_phase = EntityState.IDLE
		return
	_active_charge.elapsed = minf(_active_charge.elapsed + delta, _active_charge.config.max_duration)
	if not _active_charge.ready_emitted and _active_charge.elapsed >= _active_charge.config.required_duration:
		_active_charge.ready_emitted = true
		charge_ready.emit()
	if not _active_charge.full_emitted and _active_charge.elapsed >= _active_charge.config.max_duration:
		_active_charge.full_emitted = true
		charge_full.emit()
		if _active_charge.config.full_policy == ChargeConfig.FullPolicy.AUTO_RELEASE:
			release_charge()

func is_charging() -> bool:
	return _active_charge != null

func get_charge_elapsed() -> float:
	return _active_charge.elapsed if _active_charge != null else 0.0

func get_charge_ratio() -> float:
	return clampf(_active_charge.elapsed / _active_charge.config.max_duration, 0.0, 1.0) if _active_charge != null else 0.0

func can_release_charge() -> bool:
	return _active_charge != null and _active_charge.elapsed >= _active_charge.config.required_duration

func can_turn_while_charging() -> bool:
	return _active_charge == null or _active_charge.config.turn_policy != ChargeConfig.ActionPolicy.BLOCK

func begin_recovery(duration: float) -> void:
	if _attack_phase == EntityState.IDLE:
		_attack_phase = EntityState.COOLDOWN
		_attack_phase_timer = maxf(duration, 0.0)

func start_attack_context(context: AttackContext, skip_windup: bool = false) -> bool:
	if context == null or context.mode == null or not ALLOW_ATTACK or _attack_phase != EntityState.IDLE or _stun_timer > 0.0:
		return false
	_current_attack_context = context
	_current_attack_mode = context.source_mode
	_current_attack_mode_name = String(context.attack_id)
	if skip_windup or context.mode.windup <= 0.0:
		_enter_swing()
	else:
		_attack_phase_timer = context.mode.windup
		_attack_phase = EntityState.WINDUP
	return true

func _get_active_attack_mode():
	return _current_attack_context.mode if _current_attack_context != null else _current_attack_mode

func _enter_swing() -> void:
	var mode = _get_active_attack_mode()
	if mode == null:
		_attack_phase = EntityState.IDLE
		return
	if _current_attack_context != null:
		_current_attack_context.captured_velocity = velocity
		for modifier in _current_attack_context.attack_modifiers:
			if modifier != null:
				modifier.apply(_current_attack_context)
	_attack_phase_timer = mode.swing
	_attack_phase = EntityState.SWING
	_hit_targets.clear()
	_on_swing_start()
# ATTACK MODE API
# ══════════════════════════════════════════════════════════════

## 注册一个攻击模式（Weapon 也是 AttackMode，可直接注册）。
func register_attack_mode(mode_name: String, mode: AttackMode) -> void:
	_attack_modes[mode_name] = mode
	if _current_attack_mode_name == mode_name:
		_current_attack_mode = mode

## 切换到已注册的攻击模式。空字符串 = 清除当前模式（不应用参数）。
func set_attack_mode(mode_name: String) -> void:
	if mode_name == _current_attack_mode_name:
		return
	_current_attack_mode_name = mode_name
	if mode_name == "":
		_current_attack_mode = null
		return
	var mode := _attack_modes.get(mode_name, null) as AttackMode
	if mode == null:
		push_warning("Entity: attack mode '%s' is not registered." % mode_name)
		return
	_current_attack_mode = mode

## 返回当前攻击模式名。
func get_attack_mode() -> String:
	return _current_attack_mode_name

## 返回已注册的 AttackMode Resource。
func get_attack_mode_resource(mode_name: String) -> AttackMode:
	return _attack_modes.get(mode_name, null)

# ══════════════════════════════════════════════════════════════
# ATTACK EXECUTION
# ══════════════════════════════════════════════════════════════

func _check_parry() -> Entity:
	var mode = _get_active_attack_mode()
	if mode == null:
		return null
	_attack_shape.radius = mode.attack_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _attack_shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = hit_area_mask
	query.exclude = [get_rid()]
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		var body := hit["collider"] as Entity
		if body == null or body._attack_phase != EntityState.WINDUP:
			continue
		var body_mode = body._get_active_attack_mode()
		if body_mode != null and _is_in_attack_sector(body.global_position, mode, global_position, facing_right) and _is_in_attack_sector(global_position, body_mode, body.global_position, body.facing_right):
			return body
	return null

static func _is_in_attack_sector(target_pos: Vector2, mode, origin: Vector2, src_facing_right: bool) -> bool:
	var to := target_pos - origin
	if to.length() > mode.attack_range:
		return false
	if to.length_squared() == 0.0:
		return true
	var facing_dir := Vector2.RIGHT if src_facing_right else Vector2.LEFT
	return abs(facing_dir.angle_to(to.normalized())) <= mode.angle * 0.5

func _enter_parried() -> void:
	var mode = _get_active_attack_mode()
	_attack_phase_timer = mode.parried_duration if mode != null else 0.8
	_attack_phase = EntityState.PARRIED
	_hit_targets.clear()
	_on_attack_interrupted(&"parried")

func _on_parry_success() -> void:
	if _current_attack_context != null:
		_current_attack_context.parried_any = true

func _on_swing_start() -> void:
	pass

func _on_swing_ended() -> void:
	pass

func _on_attack_interrupted(_reason: StringName) -> void:
	pass

func try_attack() -> void:
	if _current_attack_mode == null:
		return
	var context := AttackContext.new()
	context.attacker = self
	context.source_mode = _current_attack_mode
	context.mode = ResolvedAttackMode.from_mode(_current_attack_mode)
	context.attack_id = _current_attack_mode_name
	start_attack_context(context)

## SWING 期间每帧调用：扫描范围内目标，跳过已命中者。
func _execute_attack_frame() -> void:
	var mode = _get_active_attack_mode()
	if mode == null:
		return
	_attack_shape.radius = mode.attack_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _attack_shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = hit_area_mask
	query.exclude = [get_rid()]
	var facing_dir := Vector2.RIGHT if facing_right else Vector2.LEFT
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		var body := hit["collider"] as Entity
		if body == null or _hit_targets.has(body):
			continue
		var to_target := body.global_position - global_position
		if to_target.length_squared() > 0.0 and abs(facing_dir.angle_to(to_target.normalized())) > mode.angle * 0.5:
			continue
		_hit_targets.append(body)
		_on_hit(body)

func _on_hit(body: Node2D) -> void:
	if not body is Entity or _current_attack_context == null:
		return
	var context := HitContext.from_attack(_current_attack_context, body as Entity)
	for modifier in _current_attack_context.hit_modifiers:
		if modifier != null:
			modifier.apply(context)
	if context.is_cancelled:
		return
	context.target.take_damage(context.final_damage, _current_attack_context.weapon)
	_apply_knockback_to(context.target, context.knockback)
	if context.stun_duration > 0.0:
		context.target.apply_stun(context.stun_duration)
	_current_attack_context.hit_any = true
	var result := HitResult.new()
	result.attack = _current_attack_context
	result.attacker = self
	result.target = context.target
	result.damage_dealt = context.final_damage
	result.killed = not context.target.is_alive
	result.knockback_applied = context.knockback != null
	result.stun_applied = context.stun_duration > 0.0
	for effect in _current_attack_context.hit_effects:
		if effect != null:
			effect.apply(result)
	_after_hit(result)
	_log_hit(body)

func _after_hit(_result: HitResult) -> void:
	pass

## 将击退效果施加到目标。knockback_data 为 null 时不击退。
## 子类（Player）可在 _on_hit() 中改用连招节点的 override 值后再调此方法。
func _apply_knockback_to(target: Node2D, knockback_data: KnockbackData) -> void:
	if knockback_data == null:
		return
	if not target is Entity:
		return
	(target as Entity).apply_knockback(knockback_data, facing_right)

## 接受击退冲量，进入击退状态。
func apply_knockback(data: KnockbackData, source_facing_right: bool) -> void:
	var dir_x := 1.0 if source_facing_right else -1.0
	_knockback_velocity = Vector2(data.force_x * dir_x, 0.0)
	if data.type == "launch":
		_knockback_velocity.y = data.force_y
	_knockback_timer = data.duration

## 施加硬直：锁定输入和攻击流程，物理照常运行。
## 强制中断当前攻击状态（进入 STUNNED），硬直结束后回到 IDLE。
func apply_stun(duration: float) -> void:
	if duration <= 0.0:
		return
	if is_charging():
		cancel_charge(&"stunned")
	_attack_phase = EntityState.STUNNED
	_attack_phase_timer = 0.0
	_current_attack_context = null
	_hit_targets.clear()
	_stun_timer = duration
	_on_attack_interrupted(&"stunned")

## 保留向后兼容。
func do_attack() -> void:
	try_attack()

func _log_hit(body: Node2D) -> void:
	if Entity.hit_area_log_enabled:
		print("[Hit] [%s] → %s" % [name, body.name])

# ══════════════════════════════════════════════════════════════
# DAMAGE / DEATH
# ══════════════════════════════════════════════════════════════

## 受击接口。
func take_damage(amount: int, _source_weapon: Weapon = null) -> void:
	if not is_alive:
		return
	if is_charging() and _active_charge.config.cancel_on_damage:
		cancel_charge(&"damage")
	hp = max(hp - amount, 0)
	if hp == 0:
		if is_charging():
			cancel_charge(&"death")
		is_alive = false
		process_mode = Node.PROCESS_MODE_DISABLED
		_on_death()
		_on_attack_interrupted(&"death")
	hit_received.emit(_source_weapon)
	_play_hit_flash()

func _on_death() -> void:
	pass

func _get_hit_flash_color() -> Color:
	return Color(1.0, 1.0, 1.0, 1.0)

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

signal hit_received(source_weapon: Node)

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

const _HIT_AREA_ALPHA_IDLE:   float = 0.08
const _HIT_AREA_ALPHA_ACTIVE: float = 0.55

@export var hud_stats_fields: Array[String] = ["hp", "atk", "def", "spd_x", "spd_y", "atk_phase"]

func get_hud_stats(label_name: String = "") -> String:
	var name_str: String = label_name if label_name != "" else str(name)
	var lines: Array[String] = ["[ %s ]" % name_str]
	for field in hud_stats_fields:
		var line := _format_hud_field(field)
		if line != "":
			lines.append(line)
	return "\n".join(lines)

func _format_hud_field(field: String) -> String:
	match field:
		"hp":        return "  HP:      %d / %d" % [hp, MAX_HP]
		"atk":       return "  ATK:     %d" % attack
		"def":       return "  DEF:     %d" % defense
		"spd_x":     return "  spd-x:   %.0f" % velocity.x
		"spd_y":     return "  spd-y:   %.0f" % velocity.y
		"atk_phase":
			var phase_name: String = EntityState.keys()[_attack_phase]
			if _attack_phase == EntityState.IDLE:
				return "  state:   idle"
			if _attack_phase == EntityState.CHARGING:
				return "  charge:  %.0f%% %s" % [get_charge_ratio() * 100.0, "ready" if can_release_charge() else "charging"]
			if _attack_phase == EntityState.STUNNED:
				return "  state:   stunned (%.2fs)" % _stun_timer
			return "  state:   %s (%.2fs)" % [phase_name.to_lower(), _attack_phase_timer]
		_:
			var val = get(field)
			if val != null:
				return "  %s: %s" % [field, str(val)]
			return ""

# ══════════════════════════════════════════════════════════════
# MOVEMENT MODE API
# ══════════════════════════════════════════════════════════════

func register_movement_mode(mode_name: String, mode: MovementMode) -> void:
	_movement_modes[mode_name] = mode
	if _current_mode_name == mode_name:
		_apply_movement_mode(mode)

func set_movement_mode(mode_name: String) -> void:
	if not _movement_modes.has(mode_name):
		push_warning("Entity: movement mode '%s' is not registered." % mode_name)
		return
	if _current_mode_name == mode_name:
		return
	_current_mode_name = mode_name
	_apply_movement_mode(_movement_modes[mode_name])

func get_movement_mode() -> String:
	return _current_mode_name

func get_movement_mode_resource(mode_name: String) -> MovementMode:
	return _movement_modes.get(mode_name, null)

func _apply_movement_mode(mode: MovementMode) -> void:
	_current_speed = mode.speed
	if mode.is_instant:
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

func _apply_config(data: Dictionary) -> void:
	# ── state ──────────────────────────────────────────────────
	# schema 键名与属性名一致（大写），JSON 键名通过 _remap 映射
	ConfigLoader.apply({
		"MAX_HP": { "type": "int", "default": 100 },
	}, self, _remap_keys(data.get("state", {}), { "max_hp": "MAX_HP" }))

	# ── abilities ───────────────────────────────────────────────
	ConfigLoader.apply({
		"ALLOW_MOVE":   { "type": "bool", "default": true },
		"ALLOW_ATTACK": { "type": "bool", "default": true },
	}, self, _remap_keys(data.get("abilities", {}), {
		"allow_move":   "ALLOW_MOVE",
		"allow_attack": "ALLOW_ATTACK",
	}))

	# ── combat ─────────────────────────────────────────────────
	# attack / defense 属性名本身是小写，无需映射
	ConfigLoader.apply({
		"attack":  { "type": "int", "default": 10 },
		"defense": { "type": "int", "default": 5  },
	}, self, data.get("combat", {}))

	# ── attack modes ────────────────────────────────────────────
	var combat: Dictionary = data.get("combat", {})
	var attack_modes_cfg: Dictionary = combat.get("modes", {})
	for mode_name in attack_modes_cfg:
		var m: Dictionary = attack_modes_cfg[mode_name]
		var am := AttackMode.new()
		# 以 entity 的 attack 属性为 damage 默认值
		var m_with_defaults := { "damage": attack }
		m_with_defaults.merge(m, true)
		ConfigLoader.apply(am.get_schema(), am, m_with_defaults)
		am.angle = _parse_angle(m["attack_angle"]) if m.has("attack_angle") else PI
		register_attack_mode(mode_name, am)

	var default_attack_mode: String = combat.get("default_mode", "")
	if default_attack_mode != "":
		DEFAULT_ATTACK_MODE = default_attack_mode
		set_attack_mode(default_attack_mode)

	# ── movement ───────────────────────────────────────────────
	var mov: Dictionary = data.get("movement", {})
	ConfigLoader.apply({
		"AIR_CONTROL":             { "type": "float", "default": 0.0    },
		"GRAVITY_SCALE":           { "type": "float", "default": 1.0    },
		"ALLOW_JUMP":              { "type": "bool",  "default": false   },
		"JUMP_FORCE":              { "type": "float", "default": -500.0  },
		"JUMP_HORIZONTAL_DAMPING": { "type": "float", "default": 0.8    },
	}, self, _remap_keys(mov, {
		"air_control":             "AIR_CONTROL",
		"gravity_scale":           "GRAVITY_SCALE",
		"allow_jump":              "ALLOW_JUMP",
		"jump_force":              "JUMP_FORCE",
		"jump_horizontal_damping": "JUMP_HORIZONTAL_DAMPING",
	}))

	# ── movement modes ─────────────────────────────────────────
	var modes: Dictionary = mov.get("modes", {})
	for mode_name in modes:
		var mm := MovementMode.new()
		ConfigLoader.apply(mm.get_schema(), mm, modes[mode_name])
		register_movement_mode(mode_name, mm)

	var default_mode: String = mov.get("default_mode", "")
	if default_mode != "":
		DEFAULT_MODE = default_mode
		set_movement_mode(default_mode)

	# hp 初始化为满血（出厂配置的合理初始状态）
	# 读档时 load_state() 会在此之后再次覆盖为存档值
	hp = MAX_HP

# ══════════════════════════════════════════════════════════════
# 存档接口（ConfigLoader schema 驱动）
# ══════════════════════════════════════════════════════════════

## Entity 自身 save schema 的静态方法（非多态，供子类 get_save_schema() 精确调用）。
static func _entity_save_schema() -> Dictionary:
	return {
		"hp":              { "type": "int",     "default": 0    },
		"is_alive":        { "type": "bool",    "default": true },
		"global_position": { "type": "Vector2", "default": { "x": 0.0, "y": 0.0 } },
	}

func get_own_save_schema() -> Dictionary:
	return Entity._entity_save_schema()

## 根类：直接调静态方法，不经过多态的 get_own_save_schema()。
func get_save_schema() -> Dictionary:
	return Entity._entity_save_schema()

## 序列化当前运行时状态。返回值将由 SaveData._merge_node_state() 分发。
## save_state() 的返回格式约定：{ "entities": { node_name: { ...fields } } }
func save_state() -> Dictionary:
	var data := ConfigLoader.extract(get_save_schema(), self)
	return { "entities": { name: data } }

## 从存档还原运行时状态。
func load_state(save_data: SaveData) -> void:
	var data: Dictionary = save_data.entities.get(name, {})
	if data.is_empty():
		return
	ConfigLoader.apply(get_save_schema(), self, data)
	if not is_alive:
		queue_free()

## 将 src 字典中的键按 mapping 重命名（{ 旧键: 新键 }），返回新字典。
## 仅重命名 mapping 中出现的键，其余键原样保留。
static func _remap_keys(src: Dictionary, mapping: Dictionary) -> Dictionary:
	var out := src.duplicate()
	for old_key in mapping:
		if out.has(old_key):
			var new_key: String = mapping[old_key]
			out[new_key] = out[old_key]
			out.erase(old_key)
	return out

## 将角度字段值（数字或含 PI/TAU 的表达式字符串）解析为弧度 float。
static func _parse_angle(val) -> float:
	if val is float or val is int:
		return float(val)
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
