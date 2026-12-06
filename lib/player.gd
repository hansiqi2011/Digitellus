class_name Player
extends Entity

const EntityFactory := preload("res://lib/EntityFactory.gd")
const WeaponFactory := preload("res://lib/WeaponFactory.gd")

@export_category("Configuration")
const DEFAULT_CONFIG_PATH := "res://data/entities/player-controled-roles/Judas.json"
const ATTACK_BINDINGS: Dictionary = {
	&"Player_attack_slash_horizontal": &"slash_horizontal",
	&"Player_attack_slash_down": &"slash_down",
	&"Player_attack_thrust": &"thrust",
}

@export var weapon_id: String = ""

# ══════════════════════════════════════════════════════════════
# CONFIGURABLE PSEUDO-CONSTANTS（体力系统）
# ══════════════════════════════════════════════════════════════

var MAX_STAMINA: float = 100.0
var STAMINA_DRAIN_RATE: float = 25.0
var STAMINA_REGEN_RATE: float = 15.0
var SPRINT_SPEED_MAX: float = 750.0

# ══════════════════════════════════════════════════════════════
# MEMBER VARIABLES
# ══════════════════════════════════════════════════════════════

var stamina: float = MAX_STAMINA
var _sprint_locked: bool = false
var _last_dir: int = 0
var _wants_sprint: bool = false
var _sprint_mode: MovementMode
var history_accel: Vector2

var _weapon: Weapon = null
var _combo: ComboRuntime = ComboRuntime.new()
var _current_direction: StringName = &""

## SWING 期间先到先得的后继输入。
## { attack_id, action_name, direction, held }
var _attack_queue: Array[Dictionary] = []

## 头顶意外触发提示节点（场景中的 AccidentalComboHint 子节点）。
var _accidental_hint: AccidentalComboHint = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	hit_area_mask = 2

	var path := config_path if config_path != "" else DEFAULT_CONFIG_PATH
	var data := EntityFactory.load_config(path)
	if not data.is_empty():
		_apply_config(data)
	else:
		_apply_defaults()

	_sprint_mode = get_movement_mode_resource("sprint")
	if _sprint_mode != null:
		SPRINT_SPEED_MAX = _sprint_mode.speed

	stamina = MAX_STAMINA
	super._ready()
	charge_resolved.connect(_on_charge_resolved)

	if weapon_id != "":
		_equip_weapon_internal(weapon_id)

	_accidental_hint = _find_or_create_accidental_hint()
	print("player.gd ready")

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION
# ══════════════════════════════════════════════════════════════

func _apply_config(data: Dictionary) -> void:
	super._apply_config(data)
	var st: Dictionary = data.get("stamina", {})
	if st.has("max_stamina"): MAX_STAMINA        = float(st["max_stamina"])
	if st.has("drain_rate"):  STAMINA_DRAIN_RATE = float(st["drain_rate"])
	if st.has("regen_rate"):  STAMINA_REGEN_RATE = float(st["regen_rate"])

func _apply_defaults() -> void:
	MAX_HP = 100
	attack = 15
	defense = 8
	ALLOW_JUMP = true
	JUMP_FORCE = -500.0
	AIR_CONTROL = 0.15
	GRAVITY_SCALE = 1.0
	ALLOW_ATTACK = true
	var walk_mode   := MovementMode.new(500.0, 0.15, 0.08)
	var sprint_mode := MovementMode.new(750.0, 0.15, 0.08)
	register_movement_mode("walk",   walk_mode)
	register_movement_mode("sprint", sprint_mode)
	set_movement_mode("walk")

# ══════════════════════════════════════════════════════════════
# 武器装备 API
# ══════════════════════════════════════════════════════════════

func equip_weapon(new_weapon_id: String) -> bool:
	if _attack_phase != EntityState.IDLE:
		return false
	_equip_weapon_internal(new_weapon_id)
	return true

func _equip_weapon_internal(new_weapon_id: String) -> void:
	var weapon := WeaponFactory.create_by_id(new_weapon_id)
	if weapon == null:
		return
	_weapon = weapon
	register_attack_mode("weapon", _weapon)
	set_attack_mode("weapon")
	for attack_id in _weapon.attacks:
		if attack_id != "default":
			register_attack_mode(attack_id, _weapon.attacks[attack_id])
	_combo.configure(self, _weapon.combo_graph, _weapon.affinity)

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	_combo.tick(delta)
	# 硬直期间锁定所有输入（物理由基类照常处理）
	if _stun_timer > 0.0:
		do_gravity(delta)
		do_horizontal_move(delta)
		super._physics_process(delta)
		return

	if Input.is_action_just_pressed("Player_sprint_lock"):
		_sprint_locked = !_sprint_locked
	_wants_sprint = _sprint_locked or Input.is_action_pressed("Player_sprint")

	if Input.is_action_just_pressed("Player_move_left"):
		_last_dir = -1
	elif Input.is_action_just_pressed("Player_move_right"):
		_last_dir = 1

	var left  := Input.is_action_pressed("Player_move_left")
	var right := Input.is_action_pressed("Player_move_right")
	if left and right:
		dir = float(_last_dir)
	else:
		dir = Input.get_axis("Player_move_left", "Player_move_right")

	if dir > 0.0 and not facing_right:
		_attempt_turn(true)
	elif dir < 0.0 and facing_right:
		_attempt_turn(false)

	_current_direction = _compute_direction_string()

	do_gravity(delta)
	do_jump(true)
	do_horizontal_move(delta)
	super._physics_process(delta)

# ══════════════════════════════════════════════════════════════
# 输入处理
# ══════════════════════════════════════════════════════════════

func _unhandled_input(event: InputEvent) -> void:
	if _stun_timer > 0.0:
		return
	var attack_event := _get_attack_event(event)
	if attack_event.is_empty():
		return
	var attack_id: StringName = attack_event["attack_id"]
	var action_name: StringName = attack_event["action_name"]
	var pressed: bool = attack_event["pressed"]
	if is_charging():
		if not pressed and _active_charge.input_action == action_name:
			release_charge()
		return
	if pressed:
		match _attack_phase:
			EntityState.IDLE:
				var combo_event := ComboEvent.make(ComboEvent.Kind.ATTACK_PRESSED, attack_id, action_name, _current_direction, true)
				if not _combo.handle_event(combo_event):
					_start_attack(attack_id)
			EntityState.SWING:
				if _attack_queue.is_empty():
					_attack_queue.append({"attack_id": attack_id, "action_name": action_name, "direction": _current_direction, "held": true})
	else:
		for queued in _attack_queue:
			if queued["action_name"] == action_name:
				queued["held"] = false
				break
# ══════════════════════════════════════════════════════════════
# ACTION OVERRIDES
# ══════════════════════════════════════════════════════════════

func do_jump(_wants_jump: bool = false) -> void:
	super.do_jump(Input.is_action_just_pressed("Player_jump"))

func do_horizontal_move(delta: float) -> void:
	var moving: bool = abs(velocity.x) > 10.0

	if _wants_sprint and stamina > 0.0:
		if moving:
			stamina -= STAMINA_DRAIN_RATE * delta
		stamina = max(stamina, 0.0)
		if _sprint_mode != null:
			var stamina_ratio := stamina / MAX_STAMINA
			var walk_speed: float = get_movement_mode_resource(DEFAULT_MODE).speed
			var new_speed: float = lerp(walk_speed, SPRINT_SPEED_MAX, stamina_ratio)
			if not is_equal_approx(_sprint_mode.speed, new_speed):
				_sprint_mode.speed = new_speed
				register_movement_mode("sprint", _sprint_mode)
		set_movement_mode("sprint")
	else:
		stamina = min(stamina + STAMINA_REGEN_RATE * delta, MAX_STAMINA)
		set_movement_mode(DEFAULT_MODE)

	super.do_horizontal_move(delta)
	history_accel = acceleration


# ══════════════════════════════════════════════════════════════
# Entity 虚方法 override
# ══════════════════════════════════════════════════════════════

func _on_swing_start() -> void:
	_combo.handle_event(ComboEvent.make(ComboEvent.Kind.SWING_STARTED, _current_attack_context.attack_id if _current_attack_context != null else &""))

func _after_hit(result: HitResult) -> void:
	if _weapon != null and _weapon.affinity != null:
		_weapon.affinity.on_damage_dealt(result.damage_dealt)
		if result.killed:
			_weapon.affinity.on_kill()
	_combo.handle_event(ComboEvent.make(ComboEvent.Kind.HIT_REGISTERED, _current_attack_context.attack_id, &"", _current_direction, false, result))
	print("[%s] hit [%s] for %d damage" % [name, result.target.name, result.damage_dealt])

func _on_parry_success() -> void:
	super._on_parry_success()
	_combo.handle_event(ComboEvent.make(ComboEvent.Kind.PARRY_SUCCEEDED, _current_attack_context.attack_id if _current_attack_context != null else &""))

func _on_swing_ended() -> void:
	var result := AttackResult.new()
	if _current_attack_context != null:
		result.source_state_id = _current_attack_context.source_state_id
		result.attack_id = _current_attack_context.attack_id
		result.hit_any = _current_attack_context.hit_any
		result.parried_any = _current_attack_context.parried_any
	_combo.record_attack_result(result)
	if _attack_queue.is_empty():
		_combo.handle_event(ComboEvent.make(ComboEvent.Kind.ATTACK_FINISHED, result.attack_id, &"", _current_direction, false, result))
		_combo.reset(&"combo_finished")
		return
	var queued: Dictionary = _attack_queue.pop_front()
	var attack_id: StringName = queued["attack_id"]
	var action_name: StringName = queued["action_name"]
	var held: bool = bool(queued["held"]) and Input.is_action_pressed(action_name)
	var combo_event := ComboEvent.make(ComboEvent.Kind.BUFFERED_ATTACK, attack_id, action_name, queued["direction"], held, result)
	_attack_phase = EntityState.IDLE
	if not _combo.handle_event(combo_event):
		_combo.reset(&"buffer_fallback")
		_start_attack(attack_id)
# ══════════════════════════════════════════════════════════════
# 攻击流程辅助
# ══════════════════════════════════════════════════════════════

func _start_attack(attack_id: StringName) -> bool:
	if _weapon == null:
		return false
	var mode := _weapon.attacks.get(String(attack_id), _weapon) as AttackMode
	return _start_resolved_attack(mode, attack_id, &"", null, false, [], [], [])

func start_combo_attack(behavior: AttackBehavior, cause: ComboEvent, runtime: ComboRuntime) -> void:
	if _weapon == null or behavior == null:
		return
	var mode := _weapon.attacks.get(String(behavior.attack_mode_id), _weapon) as AttackMode
	var charge_result := runtime.get_charge_result(behavior.charge_source_state_id) if behavior.charge_source_state_id != &"" else null
	var state := runtime.get_current_state()
	var source_state_id := state.state_id if state != null else &""
	var started := _start_resolved_attack(mode, behavior.attack_mode_id, source_state_id, charge_result, behavior.skip_windup, behavior.attack_modifiers, behavior.hit_modifiers, behavior.hit_effects, cause.direction, runtime.get_combo_index())
	if started:
		if _combo.last_was_accidental and _accidental_hint != null:
			_accidental_hint.show_hint()
		_on_combo_node_triggered(state, _combo.last_was_accidental)

func _start_resolved_attack(
	mode: AttackMode,
	attack_id: StringName,
	source_state_id: StringName,
	charge_result: ChargeResult,
	skip_windup: bool,
	node_attack_modifiers: Array,
	node_hit_modifiers: Array,
	node_hit_effects: Array,
	direction: StringName = &"",
	combo_index: int = 0
) -> bool:
	if mode == null:
		return false
	var context := AttackContext.new()
	context.attacker = self
	context.weapon = _weapon
	context.source_mode = mode
	context.mode = ResolvedAttackMode.from_mode(mode)
	context.source_state_id = source_state_id
	context.attack_id = attack_id
	context.direction = direction if direction != &"" else _current_direction
	context.combo_index = combo_index
	context.charge_result = charge_result
	if charge_result != null and charge_result.config != null:
		charge_result.config.apply_gains(context.mode, charge_result.elapsed)
	context.attack_modifiers.append_array(_weapon.attack_modifiers)
	context.attack_modifiers.append_array(node_attack_modifiers)
	context.hit_modifiers.append_array(_weapon.hit_modifiers)
	context.hit_modifiers.append_array(node_hit_modifiers)
	context.hit_effects.append_array(_weapon.hit_effects)
	context.hit_effects.append_array(node_hit_effects)
	var started := start_attack_context(context, skip_windup)
	if started and _weapon.affinity != null:
		_weapon.affinity.on_weapon_used()
		if source_state_id != &"":
			_weapon.affinity.on_combo_advanced()
	return started

func _on_charge_resolved(result: ChargeResult) -> void:
	var kind := ComboEvent.Kind.CHARGE_INTERRUPTED
	match result.outcome:
		ChargeResult.Outcome.SUCCEEDED:
			kind = ComboEvent.Kind.CHARGE_SUCCEEDED
		ChargeResult.Outcome.FAILED:
			kind = ComboEvent.Kind.CHARGE_FAILED
	_combo.handle_event(ComboEvent.make(kind, &"", &"", _current_direction, false, result))

func _attempt_turn(new_facing_right: bool) -> void:
	if is_charging():
		match _active_charge.config.turn_policy:
			ChargeConfig.ActionPolicy.BLOCK:
				return
			ChargeConfig.ActionPolicy.CANCEL:
				cancel_charge(&"turn")
	facing_right = new_facing_right

func _get_attack_event(event: InputEvent) -> Dictionary:
	for action_name in ATTACK_BINDINGS:
		if event.is_action_pressed(action_name, false):
			return {"attack_id": ATTACK_BINDINGS[action_name], "action_name": action_name, "pressed": true}
		if event.is_action_released(action_name):
			return {"attack_id": ATTACK_BINDINGS[action_name], "action_name": action_name, "pressed": false}
	return {}

## 将当前帧的 dir + 垂直输入转换为方向字符串。
func _compute_direction_string() -> String:
	var up   := Input.is_action_pressed("Player_move_up")   if InputMap.has_action("Player_move_up")   else false
	var down := Input.is_action_pressed("Player_move_down") if InputMap.has_action("Player_move_down") else false
	if up:        return "up"
	if down:      return "down"
	if dir > 0.0: return "right"
	if dir < 0.0: return "left"
	return ""

# ══════════════════════════════════════════════════════════════
# 视觉反馈
# ══════════════════════════════════════════════════════════════

## 连招节点触发时的占位动画提示。
## 正式动画就位后，在此调用 AnimationPlayer 播放对应动画。
## is_accidental = true 时为意外触发（可播放不同动画）。
func _on_combo_node_triggered(state: ComboState, is_accidental: bool) -> void:
	var label := "[ACCIDENTAL] " if is_accidental else ""
	print("[ComboAnim] %strigger state '%s'" % [label, state.state_id if state != null else &""])

## 查找或创建 AccidentalComboHint 子节点。
func _find_or_create_accidental_hint() -> AccidentalComboHint:
	# 优先查找场景中已有的实例（设计师手动放置）
	for child in get_children():
		if child is AccidentalComboHint:
			return child as AccidentalComboHint
	# 不存在则自动创建
	var hint := AccidentalComboHint.new()
	hint.name = "AccidentalComboHint"
	add_child(hint)
	return hint

# ══════════════════════════════════════════════════════════════
# 存档接口
# ══════════════════════════════════════════════════════════════

## Player 新增字段的 save schema（stamina 可直接 extract，weapon 单独处理）。
func get_own_save_schema() -> Dictionary:
	return {
		"stamina": { "type": "float", "default": 100.0 },
	}

## 完整 save schema（含 Entity 通用字段，精确引用静态方法避免多态问题）。
func get_save_schema() -> Dictionary:
	return ConfigLoader.merge_schema(Entity._entity_save_schema(), get_own_save_schema())

## 序列化玩家运行时状态。
func save_state() -> Dictionary:
	# Entity 通用字段（hp、is_alive、global_position）+ Player 新增字段（stamina）
	var entity_data := ConfigLoader.extract(get_save_schema(), self)

	# weapon 不是 self 的直接属性，单独处理
	var wid := _get_current_weapon_id()
	entity_data["weapon"] = wid

	# 武器适配度状态
	var weapons_dict: Dictionary = {}
	if _weapon != null and _weapon.affinity != null and wid != "":
		weapons_dict[wid] = ConfigLoader.extract(_weapon.affinity.get_save_schema(), _weapon.affinity)

	return {
		"entities": { name: entity_data },
		"weapons":  weapons_dict,
	}

## 从存档还原玩家运行时状态。
func load_state(save_data: SaveData) -> void:
	var data: Dictionary = save_data.entities.get(name, {})
	if data.is_empty():
		return

	# Entity 通用字段 + stamina
	ConfigLoader.apply(get_save_schema(), self, data)

	# 武器（不在 schema 中，单独处理）
	var wid: String = str(data.get("weapon", ""))
	if wid != "" and wid != _get_current_weapon_id():
		_equip_weapon_internal(wid)

	# 武器适配度状态
	if _weapon != null and _weapon.affinity != null and wid != "":
		var wdata = save_data.weapons.get(wid, null)
		if wdata is Dictionary:
			ConfigLoader.apply(_weapon.affinity.get_save_schema(), _weapon.affinity, wdata)

	if not is_alive:
		_on_player_died()

## 返回当前装备武器的 ID。
func _get_current_weapon_id() -> String:
	if _weapon == null:
		return ""
	return _weapon.weapon_id

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

func _format_hud_field(field: String) -> String:
	match field:
		"stamina":
			return "  SP:      %.0f / %.0f" % [stamina, MAX_STAMINA]
		"weapon":
			var weapon_str := _weapon.weapon_name if _weapon != null else "none"
			return "  weapon:  %s" % weapon_str
	return super._format_hud_field(field)

func _get_hit_flash_color() -> Color:
	return Color(0.4, 0.7, 1.0, 1.0)

func _on_attack_interrupted(reason: StringName) -> void:
	_attack_queue.clear()
	_combo.reset(reason)

func take_damage(amount: int, _source_weapon: Weapon = null) -> void:
	print("[Judas] suffer damage of %d" % amount)
	super.take_damage(amount, _source_weapon)
	if not is_alive:
		_on_player_died()

func _on_player_died() -> void:
	print("[Judas] died — Game Over")
	var screen := get_node_or_null("/root/" + get_tree().current_scene.name + "/GameOverScreen")
	if screen != null and screen.has_method("show_game_over"):
		screen.show_game_over(get_tree().current_scene.scene_file_path)
	get_tree().paused = true
