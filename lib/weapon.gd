class_name Weapon
extends AttackMode

## 武器基类（Resource）。
## 继承 AttackMode，自身即为一种攻击模式。
## 装备时直接注册到 Entity 的攻击模式注册表，无需额外包装。
##
## 子类可 override on_hit() 实现特殊伤害效果（如速度加成、元素附魔等）。
## override _apply_config() 以处理武器专属 JSON 字段。

# ══════════════════════════════════════════════════════════════
# 武器专属字段（AttackMode 中无对应字段）
# ══════════════════════════════════════════════════════════════

## 武器名称（显示用）。
var weapon_name: String = ""

## 重量类型：\"light\"（轻型）/ \"heavy\"（重型）。
## 影响动画、格挡判定等（待实现）。
var weight: String = "light"

## 刃型类型：\"sharp\"（锐器）/ \"blunt\"（钝器）。
## 影响伤害类型计算（待实现）。
var edge_type: String = "sharp"

## 挥击瞬间宿主的速度（px/s），由 Player.try_attack() 写入，供子类 on_hit() 读取。
## Lance 等子类通过此字段获取冲击速度实现速度加成伤害。
var swing_velocity: Vector2 = Vector2.ZERO

# ══════════════════════════════════════════════════════════════
# 命中回调（虚方法）
# ══════════════════════════════════════════════════════════════

## 命中回调。由 Player._on_hit() 调用。
## 子类 override 以实现特殊效果（如速度加成伤害、元素附魔等）。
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
	if data.has("name"):         weapon_name = str(data["name"])
	if data.has("damage"):       damage      = int(data["damage"])
	if data.has("range"):        range       = float(data["range"])
	if data.has("cooldown"):     cooldown    = float(data["cooldown"])
	if data.has("windup"):       windup      = float(data["windup"])
	if data.has("swing"):        swing       = float(data["swing"])
	if data.has("weight"):       weight      = str(data["weight"])
	if data.has("edge_type"):    edge_type   = str(data["edge_type"])
	if data.has("attack_angle"): angle       = Entity._parse_angle(data["attack_angle"])
