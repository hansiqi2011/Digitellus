class_name Weapon
extends Node

## 武器基类（Node）。
## 持有基础属性，管理攻击冷却，创建并维护 HitArea（Area2D）。
## 子类可 override on_hit() 实现特殊效果；
## override _apply_config() 以处理武器专属 JSON 字段。
##
## 物理层约定：
##   HitArea collision_layer = 0（不作为被检测目标）
##   HitArea collision_mask  = layer 2（"enemy"）← 检测敌人
##   玩家实体本身 collision_layer 含 layer 1（"player"）

# ══════════════════════════════════════════════════════════════
# 配置伪常量（由 WeaponFactory 写入）
# ══════════════════════════════════════════════════════════════

## 武器名称。
var weapon_name: String = ""

## 每次挥击的基础伤害值。
var damage: int = 10

## 攻击范围（px），决定 HitArea 的形状半径。
var attack_range: float = 80.0

## 两次攻击之间的最短间隔（s）。
var attack_cooldown: float = 0.5

## 重量类型："light"（轻型）/ "heavy"（重型）。
var weight: String = "light"

## 刃型类型："sharp"（锐器）/ "blunt"（钝器）。
var edge_type: String = "sharp"

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _cooldown_timer: float = 0.0
var _hit_area: Area2D

## 挥击瞬间宿主的速度（px/s），由 swing() 写入，供 on_hit() 读取。
## 子类特殊效果（如速度加成伤害）通过此字段获取冲击速度。
var _swing_velocity: Vector2 = Vector2.ZERO

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色
# ══════════════════════════════════════════════════════════════

const _COLOR_RANGE: Color = Color(1.0, 0.85, 0.2, 0.25) # 黄色半透明：攻击范围（待机）
const _COLOR_RANGE_ACTIVE: Color = Color(1.0, 0.85, 0.2, 0.75) # 黄色高不透明：攻击范围（攻击中）
const _COLOR_RANGE_RIM: Color = Color(1.0, 0.85, 0.2, 0.9) # 黄色实线：攻击范围边框

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_setup_hit_area()

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if (get_parent().facing_right):
		_hit_area.position = Vector2(attack_range / 2.0, 0.0)
	else:
		_hit_area.position = Vector2(-attack_range / 2.0, 0.0)
		

# ══════════════════════════════════════════════════════════════
# HitArea 初始化
# ══════════════════════════════════════════════════════════════

func _setup_hit_area() -> void:
	_hit_area = Area2D.new()
	_hit_area.name = "HitArea"
	# 不作为被检测目标，只主动检测 layer 2（enemy）
	_hit_area.collision_layer = 0
	_hit_area.collision_mask = 2 # layer 2 = enemy
	# 平时关闭监测，仅在 swing() 期间短暂开启，避免 get_overlapping_bodies() 时序问题
	_hit_area.monitoring = false

	var shape := CircleShape2D.new()
	shape.radius = attack_range / 2.0

	var col := CollisionShape2D.new()
	col.shape = shape
	_hit_area.add_child(col)
	add_child(_hit_area)

	# 连接 body_entered 信号：物理步更新后由 Godot 主动回调，命中判定准确
	_hit_area.body_entered.connect(_on_hit_area_body_entered)

	# 默认朝右
	if (get_parent().facing_right):
		_hit_area.position = Vector2(attack_range / 2.0, 0.0)
	else:
		_hit_area.position = Vector2(-attack_range / 2.0, 0.0)

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 冷却是否结束，可以挥击。
func can_swing() -> bool:
	return _cooldown_timer <= 0.0
## 执行挥击。
## facing_right：宿主当前朝向，决定 HitArea 偏移方向。
## host_velocity：宿主挥击瞬间的速度，写入 _swing_velocity 供 on_hit() 使用。
func swing(facing_right: bool, host_velocity: Vector2 = Vector2.ZERO) -> void:
	if not can_swing():
		return

	_swing_velocity = host_velocity

	# 根据朝向设置 HitArea 位置
	var offset_x := attack_range / 2.0 if facing_right else -attack_range / 2.0
	_hit_area.position = Vector2(offset_x, 0.0)

	# 开启监测：body_entered 将在下一物理步 Area2D 更新重叠列表后触发
	_hit_area.monitoring = true
	# 延迟一个物理帧后关闭，确保 body_entered 信号已在物理步中被派发
	get_tree().create_timer(get_physics_process_delta_time()).timeout.connect(
		func(): _hit_area.monitoring = false
	)

	_cooldown_timer = attack_cooldown

## HitArea body_entered 信号回调：物理步后由 Godot 主动调用，命中判定准确。
func _on_hit_area_body_entered(body: Node2D) -> void:
	if body is Entity:
		var dealt := on_hit(body as Entity)
		print("[%s] hit [%s] for %d damage" % [get_parent().name, body.name, dealt])

## 命中回调。子类 override 以实现特殊效果。
## 返回实际造成的伤害值，供调用方（如 _on_hit_area_body_entered）记录日志。
## 基类默认对目标造成 damage 伤害。
func on_hit(target: Entity) -> int:
	target.take_damage(damage, self)
	return damage

# ══════════════════════════════════════════════════════════════
# DEBUG DRAW
# ══════════════════════════════════════════════════════════════

## 绘制攻击范围调试图形，随朝向偏移到正确一侧。
## 攻击触发时填充色不透明度跳至峰值，随冷却进度线性渐变回基准值。
## 由宿主（Player）的 _draw() 中调用，传入 self 和当前朝向。
func draw_debug(canvas: CanvasItem, facing_right: bool) -> void:
	var offset_x := attack_range / 2.0 if facing_right else -attack_range / 2.0
	var center := Vector2(offset_x, 0.0)
	# t: 冷却进度 0.0（刚攻击）→ 1.0（冷却结束），线性插值 alpha
	var t := 1.0 - clampf(_cooldown_timer / attack_cooldown, 0.0, 1.0)
	var alpha := lerpf(_COLOR_RANGE_ACTIVE.a, _COLOR_RANGE.a, t)
	var fill_color := Color(_COLOR_RANGE.r, _COLOR_RANGE.g, _COLOR_RANGE.b, alpha)
	canvas.draw_circle(center, attack_range / 2.0, fill_color)
	canvas.draw_arc(center, attack_range / 2.0, 0.0, TAU, 32, _COLOR_RANGE_RIM, 1.5)

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION（由 WeaponFactory 调用）
# ══════════════════════════════════════════════════════════════

## 从 JSON Dictionary 批量设置属性。
## 子类 override 时需在开头调用 super._apply_config(data)。
func _apply_config(data: Dictionary) -> void:
	if data.has("name"): weapon_name = str(data["name"])
	if data.has("damage"): damage = int(data["damage"])
	if data.has("range"): attack_range = float(data["range"])
	if data.has("cooldown"): attack_cooldown = float(data["cooldown"])
	if data.has("weight"): weight = str(data["weight"])
	if data.has("edge_type"): edge_type = str(data["edge_type"])

## 返回冷却剩余时间（s），供 HUD 读取。
## 返回冷却剩余时间（s），供 HUD 读取。
func get_cooldown_remaining() -> float:
	return maxf(_cooldown_timer, 0.0)
