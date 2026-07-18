class_name Player
extends Entity

const EntityFactory := preload("res://lib/EntityFactory.gd")
const WeaponFactory := preload("res://lib/WeaponFactory.gd")

@export_category("Configuration")
# 在 Inspector 中指定 JSON 配置路径。
# 留空时使用下方 DEFAULT_CONFIG_PATH 作为回退。
#@export_file("*.json") var config_path: String = ""
const DEFAULT_CONFIG_PATH := "res://data/entities/player-controled-roles/Judas.json"

## 武器 id，在 Inspector 中指定（如 "sword"、"lance"）。
## 留空则不装备武器。id 必须已在 WeaponRegistry 中注册。
@export var weapon_id: String = ""

# ══════════════════════════════════════════════════════════════
# CONFIGURABLE PSEUDO-CONSTANTS（体力系统，由 JSON 或默认值初始化）
# ══════════════════════════════════════════════════════════════

var MAX_STAMINA: float = 100.0
var STAMINA_DRAIN_RATE: float = 25.0 # 冲刺移动时每秒消耗
var STAMINA_REGEN_RATE: float = 15.0 # 不冲刺时每秒恢复

# sprint 满体力时的最大速度（从 JSON modes.sprint.speed 读取）
var SPRINT_SPEED_MAX: float = 750.0

# ══════════════════════════════════════════════════════════════
# MEMBER VARIABLES
# ══════════════════════════════════════════════════════════════

var stamina: float = MAX_STAMINA
var _sprint_locked: bool = false
var _last_dir: int = 0 # Last Input Priority 追踪
var _wants_sprint: bool = false

# sprint 模式的 Resource 引用，保存起来方便运行时动态修改 speed
var _sprint_mode: MovementMode

var history_accel: Vector2

## 当前装备的武器节点，由 _ready() 从 weapon_id 加载。
var _weapon: Weapon = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	# Player 的 HitArea 扫描 enemy 层（layer 2 = 2），在 super._ready() 创建 HitArea 前设置
	hit_area_mask = 2  # layer 2 = enemy

	# 通过 EntityFactory 加载并应用 JSON 配置（含体力参数和运动模式）
	var path := config_path if config_path != "" else DEFAULT_CONFIG_PATH
	var data := EntityFactory.load_config(path)
	if not data.is_empty():
		_apply_config(data)
	else:
		_apply_defaults()

	# 缓存 sprint 模式 Resource 引用（供运行时动态修改 speed）
	_sprint_mode = get_movement_mode_resource("sprint")
	if _sprint_mode != null:
		SPRINT_SPEED_MAX = _sprint_mode.speed

	stamina = MAX_STAMINA

	super._ready()

	# 加载并装备武器（在 super._ready() 之后，以便用武器范围修正 HitArea 初始半径）
	if weapon_id != "":
		_weapon = WeaponFactory.create_by_id(weapon_id)
		if _weapon != null:
			_weapon.name = "Weapon"
			add_child(_weapon)
			# 将武器配置同步到 Entity，初始化 HitArea 大小和冷却
			attack_range    = _weapon.attack_range
			attack_cooldown = _weapon.attack_cooldown
			activate_hit_area(_weapon.attack_range)
			_hit_area.monitoring = false  # 修正后立即关闭，不实际触发命中

	print("player.gd ready")

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION（override：处理 player 专属的 stamina 块）
# ══════════════════════════════════════════════════════════════

func _apply_config(data: Dictionary) -> void:
	super._apply_config(data)

	var st: Dictionary = data.get("stamina", {})
	if st.has("max_stamina"): MAX_STAMINA = float(st["max_stamina"])
	if st.has("drain_rate"): STAMINA_DRAIN_RATE = float(st["drain_rate"])
	if st.has("regen_rate"): STAMINA_REGEN_RATE = float(st["regen_rate"])

# 加载失败时的内置默认值（保底回退）
func _apply_defaults() -> void:
	MAX_HP = 100
	attack = 15
	defense = 8
	ALLOW_JUMP = true
	JUMP_FORCE = -500.0
	AIR_CONTROL = 0.15
	GRAVITY_SCALE = 1.0
	ALLOW_ATTACK = true

	var walk_mode := MovementMode.new(500.0, 0.15, 0.08)
	var sprint_mode := MovementMode.new(750.0, 0.15, 0.08)
	register_movement_mode("walk", walk_mode)
	register_movement_mode("sprint", sprint_mode)
	set_movement_mode("walk")

# ══════════════════════════════════════════════════════════════
# PHYSICS LOOP
# 仅负责采集输入、更新 dir 与冲刺状态，然后调用各 do_...() 方法，
# 最后交由 super._physics_process 完成积分与 move_and_slide。
# ══════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	# ── 冲刺意图 ──────────────────────────────────────────────
	if Input.is_action_just_pressed("Player_sprint_lock"):
		_sprint_locked = !_sprint_locked
	_wants_sprint = _sprint_locked or Input.is_action_pressed("Player_sprint")

	# ── 方向输入（Last Input Priority）───────────────────────
	if Input.is_action_just_pressed("Player_move_left"):
		_last_dir = -1
	elif Input.is_action_just_pressed("Player_move_right"):
		_last_dir = 1

	var left := Input.is_action_pressed("Player_move_left")
	var right := Input.is_action_pressed("Player_move_right")
	if left and right:
		dir = float(_last_dir)
	else:
		dir = Input.get_axis("Player_move_left", "Player_move_right")

	# ── 同步朝向 ──────────────────────────────────────────────
	if dir > 0.0:
		facing_right = true
	elif dir < 0.0:
		facing_right = false

	# ── 调用 Entity Action API ────────────────────────────────
	do_gravity(delta)
	do_jump(true)
	do_horizontal_move(delta)

	# ── 积分 + move_and_slide（由基类执行）───────────────────
	super._physics_process(delta)

# ══════════════════════════════════════════════════════════════
# ACTION OVERRIDES
# ══════════════════════════════════════════════════════════════

func do_jump(_wants_jump: bool = false) -> void:
	super.do_jump(Input.is_action_just_pressed("Player_jump"))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Player_attack", false):
		do_attack()

## do_horizontal_move：注入体力/冲刺逻辑后调用基类执行通用水平物理。
func do_horizontal_move(delta: float) -> void:
	# ── 体力更新 + 动态调整 sprint 模式的 speed ───────────────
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

	# ── 通用水平物理由基类执行 ────────────────────────────────
	super.do_horizontal_move(delta)
	history_accel = acceleration

## 攻击入口 override：将 Weapon 配置同步到 Entity 后，走基类 try_attack() 统一逻辑。
func try_attack() -> void:
	if _weapon == null:
		return
	# 将武器配置同步到 Entity，try_attack() 使用这些值
	attack_range   = _weapon.attack_range
	attack_cooldown = _weapon.attack_cooldown
	# 记录挥击速度供 on_hit() 使用（Lance 速度加成）
	_weapon._swing_velocity = velocity
	print("[Judas] attack")
	super.try_attack()

## A1 命中回调 override：命中时调用 Weapon.on_hit()，若无武器则用基础伤害。
func _on_hit_area_body_entered(body: Node2D) -> void:
	if body == self:
		return
	if not body is Entity:
		return
	var dealt: int
	if _weapon != null:
		dealt = _weapon.on_hit(body as Entity)
	else:
		dealt = attack
		(body as Entity).take_damage(dealt, null)
	print("[%s] hit [%s] for %d damage" % [name, body.name, dealt])

# ══════════════════════════════════════════════════════════════
# DEBUG HUD
# ══════════════════════════════════════════════════════════════

## 冷却进度由基类统一读取 _attack_cooldown_timer，无需 override。

func _format_hud_field(field: String) -> String:
	match field:
		# stamina/acl_x/acl_y 是普通属性，走基类 _: 分支自动读取
		# 以下字段需要特殊格式化，显式处理
		"stamina": return "  SP:      %.0f / %.0f" % [stamina, MAX_STAMINA]
		"weapon":
			var weapon_str := "%s (CD: %.1fs)" % [_weapon.weapon_name, _weapon.get_cooldown_remaining()] \
				if _weapon != null else "none"
			return "  weapon:  %s" % weapon_str
	return super._format_hud_field(field)

func _get_hit_flash_color() -> Color:
	return Color(0.4, 0.7, 1.0, 1.0)  # 蓝色：玩家受击特效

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
