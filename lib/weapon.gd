class_name Weapon
extends Node

## 武器基类（Node）。
## 仅持有配置数据（range、damage、cooldown）和命中计算逻辑（on_hit）。
## 冷却管理已移至 Entity.try_attack()，此类不再需要 _cooldown_timer。
##
## 子类可 override on_hit() 实现特殊效果（如速度加成伤害）；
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

## 扇形攻击张角（弧度）。默认 PI（180°）。
var attack_angle: float = PI

## 重量类型："light"（轻型）/ "heavy"（重型）。
var weight: String = "light"

## 刃型类型："sharp"（锐器）/ "blunt"（钝器）。
var edge_type: String = "sharp"

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

## 挥击瞬间宿主的速度（px/s），由 Player.try_attack() 写入，供子类 on_hit() 读取。
## Lance 等子类通过此字段获取冲击速度，基类 on_hit() 不使用此字段。
var swing_velocity: Vector2 = Vector2.ZERO

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色
# ══════════════════════════════════════════════════════════════

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════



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
	if data.has("weight"):        weight       = str(data["weight"])
	if data.has("edge_type"):     edge_type    = str(data["edge_type"])
	if data.has("attack_angle"):  attack_angle = Entity._parse_angle(data["attack_angle"])


