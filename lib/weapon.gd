class_name Weapon
extends Node

## 武器基类（Node）。
## 持有属性和冷却管理，不自建 HitArea。
## HitArea 由宿主 Entity 基类统一持有；swing() 将武器范围写入宿主后调用
## activate_hit_area() 激活，命中回调由 Player._on_hit_area_body_entered()
## 转发给 Weapon.on_hit()（A1 架构）。
##
## 子类可 override on_hit() 实现特殊效果；
## override _apply_config() 以处理武器专属 JSON 字段。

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

## 挥击瞬间宿主的速度（px/s），由 swing() 写入，供 on_hit() 读取。
## 子类特殊效果（如速度加成伤害）通过此字段获取冲击速度。
var _swing_velocity: Vector2 = Vector2.ZERO

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色
# ══════════════════════════════════════════════════════════════

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	pass

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 冷却是否结束，可以挥击。
func can_swing() -> bool:
	return _cooldown_timer <= 0.0
## 执行挥击。
## 将武器的 attack_range 写入宿主 Entity，然后直接激活宿主的 HitArea。
## 不调用 host.do_attack()，避免 Player.do_attack() 覆写引发无限递归。
## host_velocity：宿主挥击瞬间的速度，写入 _swing_velocity 供 on_hit() 读取。
func swing(host_velocity: Vector2 = Vector2.ZERO) -> void:
	if not can_swing():
		return
	_swing_velocity = host_velocity
	var host := get_parent() as Entity
	if host == null:
		return
	# 直接传入武器范围，不写入 host.attack_range，避免污染初始化值
	host.activate_hit_area(attack_range)
	_cooldown_timer = attack_cooldown

## 命中回调。由 Player._on_hit_area_body_entered() 调用。
## 子类 override 以实现特殊效果（如速度加成伤害）。
## 返回实际造成的伤害值，供日志记录。
func on_hit(target: Entity) -> int:
	target.take_damage(damage, self)
	return damage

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
