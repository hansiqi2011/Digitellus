class_name Player
extends Entity

const EntityFactory := preload("res://lib/EntityFactory.gd")
const WeaponFactory := preload("res://lib/WeaponFactory.gd")

@export_category("Configuration")
const DEFAULT_CONFIG_PATH := "res://data/entities/player-controled-roles/Judas.json"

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
var _combo: ComboController = ComboController.new()
var _current_direction: String = ""

## SWING 期间的输入队列（先到先得，仅保留第一个）。
## 每项：{ "attack_id": String, "direction": String }
var _attack_queue: Array = []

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

	if weapon_id != "":
		_equip_weapon_internal(weapon_id)

	# 查找或创建意外触发提示节点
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
	var w := WeaponFactory.create_by_id(new_weapon_id)
	if w == null:
		return
	_weapon = w
	register_attack_mode("weapon", _weapon)
	set_attack_mode("weapon")
	for attack_id in _weapon.attacks:
		if attack_id != "default":
			register_attack_mode(attack_id, _weapon.attacks[attack_id])
	_combo.set_graph(_weapon.combo_graph)
	_combo.set_affinity(_weapon.affinity)

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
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

	if dir > 0.0:
		facing_right = true
	elif dir < 0.0:
		facing_right = false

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
	var attack_id := _get_attack_id_from_event(event)
	if attack_id == "":
		return
	match _attack_phase:
		EntityState.IDLE:
			_start_attack(attack_id)
		EntityState.SWING:
			if _attack_queue.is_empty():
				_attack_queue.append({
					"attack_id": attack_id,
					"direction": _current_direction
				})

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

func try_attack() -> void:
	if _weapon != null:
		_weapon.swing_velocity = velocity
	super.try_attack()

# ══════════════════════════════════════════════════════════════
# Entity 虚方法 override
# ══════════════════════════════════════════════════════════════

## SWING 开始：通知 ComboController，并执行当前节点的攻击启动效果。
func _on_swing_start() -> void:
	_combo.on_swing_start()
	var node := _combo.get_current_node()
	if node == null:
		return
	# 构建攻击前 HitContext（target = null）
	var ctx := _build_hit_context(null)
	# 执行效果（如 OverrideAttackModeEffect 可在此修改 AttackMode）
	node.apply_effects(ctx)

## 命中回调：构建 HitContext，执行节点效果，统一应用结果。
func _on_hit(body: Node2D) -> void:
	if not body is Entity:
		return
	var target_entity := body as Entity
	var ctx := _build_hit_context(target_entity)

	# 执行当前节点效果（修改 ctx）
	var node := _combo.get_current_node()
	if node != null:
		node.apply_effects(ctx)

	if ctx.is_cancelled:
		return

	# 造成伤害
	var dealt: int = ctx.final_damage
	if _weapon != null:
		# 让 Weapon.on_hit() 计算伤害（如 Lance 的速度加成）
		# 但使用 ctx.final_damage 作为 base，覆盖 Weapon 的默认 damage
		var original_damage := _weapon.damage
		_weapon.damage = ctx.final_damage
		dealt = _weapon.on_hit(target_entity)
		_weapon.damage = original_damage
	else:
		target_entity.take_damage(dealt, null)

	# 适配度：造成伤害
	if _weapon != null and _weapon.affinity != null:
		_weapon.affinity.on_damage_dealt(dealt)

	# 适配度：击杀
	if not target_entity.is_alive and _weapon != null and _weapon.affinity != null:
		_weapon.affinity.on_kill()

	# 通知连招控制器命中
	_combo.on_hit_registered()

	# 施加击退
	_apply_knockback_to(body, ctx.knockback)

	# 施加硬直
	if ctx.stun_duration > 0.0:
		target_entity.apply_stun(ctx.stun_duration)

	print("[%s] hit [%s] for %d damage" % [name, body.name, dealt])
	_log_hit(body)

## 格挡成功回调。
func _on_parry_success() -> void:
	_combo.on_parry_success()

## SWING 结束：从队列取出输入，尝试连招接续或发起普通攻击。
func _on_swing_ended() -> void:
	if _attack_queue.is_empty():
		_combo.reset()
		return

	var queued: Dictionary = _attack_queue.pop_front()
	var next_attack_id: String = queued["attack_id"]
	var next_direction: String = queued["direction"]

	# 构建接续用 HitContext
	var ctx := _combo.build_continuation_context(self, next_attack_id, next_direction)

	# 尝试在当前节点的 children 中找匹配的下一招
	var next_node := _combo.advance(ctx)
	if next_node != null:
		# 连招接续：执行节点效果（含 CancelWindupEffect）
		next_node.apply_effects(ctx)
		_apply_combo_node(next_node, ctx)
		# 适配度：连招节点成功接续
		if _weapon != null and _weapon.affinity != null:
			_weapon.affinity.on_combo_advanced()
		# 视觉提示：意外触发时显示灯泡
		if _combo.last_was_accidental and _accidental_hint != null:
			_accidental_hint.show_hint()
		# 连招节点触发占位动画
		_on_combo_node_triggered(next_node, _combo.last_was_accidental)
	else:
		# 不是合法后继 → 普通攻击
		_combo.reset()
		_start_attack(next_attack_id, false)

# ══════════════════════════════════════════════════════════════
# 攻击流程辅助
# ══════════════════════════════════════════════════════════════

## 触发一次攻击。
## use_combo=true 时在连招树中找到对应节点；false 时作为独立普通攻击。
func _start_attack(attack_id: String, use_combo: bool = true) -> void:
	if _weapon == null:
		return
	# 适配度：使用武器
	if _weapon.affinity != null:
		_weapon.affinity.on_weapon_used()
	# 构建触发 HitContext
	var ctx := HitContext.new()
	ctx.attacker  = self
	ctx.attack_id = attack_id
	ctx.direction = _current_direction
	ctx.hit_this_swing     = false
	ctx.parried_this_swing = false
	ctx.combo_index        = 0

	var node: ComboNode = null
	if use_combo:
		node = _combo.start(ctx)

	# 设置默认 AttackMode
	var mode := _weapon.attacks.get(attack_id, _weapon) as AttackMode
	_current_attack_mode = mode
	_current_attack_mode_name = attack_id

	if node != null:
		ctx.attack_mode   = mode
		ctx.combo_node    = node
		ctx.base_damage   = mode.damage if mode != null else attack
		ctx.final_damage  = ctx.base_damage
		ctx.knockback     = mode.knockback if mode != null else null
		# 执行节点效果（OverrideAttackModeEffect 可修改 AttackMode）
		node.apply_effects(ctx)
		# 若效果修改了 AttackMode，同步到 _current_attack_mode
		if ctx.attack_mode != mode:
			_current_attack_mode = ctx.attack_mode
		# 视觉提示：意外触发时显示灯泡
		if _combo.last_was_accidental and _accidental_hint != null:
			_accidental_hint.show_hint()
		# 连招节点触发占位动画
		_on_combo_node_triggered(node, _combo.last_was_accidental)

	if _weapon != null:
		_weapon.swing_velocity = velocity

	if not ALLOW_ATTACK or _attack_phase != EntityState.IDLE or _stun_timer > 0.0:
		return
	if _current_attack_mode == null:
		return
	if _current_attack_mode.windup > 0.0:
		_attack_phase_timer = _current_attack_mode.windup
		_attack_phase = EntityState.WINDUP
	else:
		_attack_phase_timer = _current_attack_mode.swing
		_attack_phase = EntityState.SWING
		_hit_targets.clear()
		_on_swing_start()

## 应用连招节点接续（切换 AttackMode + 决定是否 cancel_windup）。
func _apply_combo_node(node: ComboNode, ctx: HitContext) -> void:
	# 同步 AttackMode（效果可能已修改）
	var mode := ctx.attack_mode
	if mode == null:
		var aid := _get_attack_id_from_node(node)
		mode = _weapon.attacks.get(aid, _weapon) as AttackMode
	_current_attack_mode = mode
	if mode != null:
		_current_attack_mode_name = _get_attack_id_from_node(node)

	if _weapon != null:
		_weapon.swing_velocity = velocity

	if ctx.cancel_windup or (mode != null and mode.windup <= 0.0):
		_attack_phase_timer = mode.swing if mode != null else 0.1
		_attack_phase = EntityState.SWING
		_hit_targets.clear()
		_on_swing_start()
	else:
		_attack_phase_timer = mode.windup if mode != null else 0.0
		_attack_phase = EntityState.WINDUP

## 从节点的 conditions 中提取 AttackIdCondition 的 expected_id。
func _get_attack_id_from_node(node: ComboNode) -> String:
	for group in node.conditions:
		if group is ConditionGroup:
			for cond in group.conditions:
				if cond is AttackIdCondition:
					return (cond as AttackIdCondition).expected_id
	return ""

## 构建命中用 HitContext。
func _build_hit_context(target: Entity) -> HitContext:
	var ctx := HitContext.new()
	ctx.attacker           = self
	ctx.target             = target
	ctx.attack_mode        = _current_attack_mode
	ctx.combo_node         = _combo.get_current_node()
	ctx.combo_index        = max(_combo.get_combo_index(), 0)
	ctx.base_damage        = _current_attack_mode.damage if _current_attack_mode != null else attack
	ctx.final_damage       = ctx.base_damage
	ctx.knockback          = _current_attack_mode.knockback if _current_attack_mode != null else null
	ctx.hit_this_swing     = false
	ctx.parried_this_swing = false
	ctx.direction          = _current_direction
	ctx.attack_id          = _current_attack_mode_name
	return ctx

## 将攻击键事件转换为 attack_id 字符串。
func _get_attack_id_from_event(event: InputEvent) -> String:
	if event.is_action_pressed("Player_attack_slash_horizontal", false): return "slash_horizontal"
	if event.is_action_pressed("Player_attack_slash_down",       false): return "slash_down"
	if event.is_action_pressed("Player_attack_thrust",           false): return "thrust"
	return ""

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
func _on_combo_node_triggered(node: ComboNode, is_accidental: bool) -> void:
	# 占位：仅打印日志，正式动画替换此处逻辑
	var label := "[ACCIDENTAL] " if is_accidental else ""
	print("[ComboAnim] %strigger node '%s'" % [label, node.node_id])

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
