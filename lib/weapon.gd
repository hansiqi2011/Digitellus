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

## 武器注册表 ID（由 WeaponFactory 创建时写入，对应 WeaponRegistry 中的键）。
var weapon_id: String = ""

# ══════════════════════════════════════════════════════════════
# SCHEMA（ConfigLoader 序列化规范）
# ══════════════════════════════════════════════════════════════

## Weapon 自身字段的静态 schema（非多态，供子类 get_schema() 调用）。
static func _weapon_schema() -> Dictionary:
	return {
		"weapon_name": { "type": "String", "default": ""      },
		"weight":      { "type": "String", "default": "light" },
		"edge_type":   { "type": "String", "default": "sharp" },
	}

func get_own_schema() -> Dictionary:
	return Weapon._weapon_schema()

## 完整 schema（含 AttackMode 继承字段，非多态路径）。
func get_schema() -> Dictionary:
	return ConfigLoader.merge_schema(
		AttackMode._attack_mode_schema(),
		Weapon._weapon_schema()
	)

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

## 攻击姿势注册表：{ attack_id: AttackMode }
## 由 _apply_config() 从 JSON 的 attacks 字段构建。
## 含武器本身作为 "default" 姿势（fallback）。
var attacks: Dictionary = {}

## 连招图。由 _apply_config() 从 JSON 的 combo 字段构建。
## null = 无连招（普通单击攻击）。
var combo_graph: ComboGraph = null

## 适配度系统。由 _apply_config() 从 JSON 的 affinity 字段构建。
## null = 该武器不积累适配度（无解锁功能）。
var affinity: WeaponAffinity = null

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
	# JSON 中 "name" 对应字段 "weapon_name"，"parried" 对应 "parried_duration"，先统一做键名映射
	var remapped := _remap_weapon_data(data)
	# 用完整 schema（含 AttackMode 继承字段）一次性 apply（angle 单独处理）
	ConfigLoader.apply(get_schema(), self, remapped)
	if data.has("attack_angle"):
		angle = Entity._parse_angle(data["attack_angle"])

	# 将武器本身注册为 "default" 姿势（无 attacks 字段时的 fallback）
	attacks["default"] = self

	# 解析具名攻击姿势（用 AttackMode schema，以武器自身属性为默认值）
	var attacks_cfg: Dictionary = data.get("attacks", {})
	for attack_id in attacks_cfg:
		var a: Dictionary = attacks_cfg[attack_id]
		var am := AttackMode.new()
		# 先继承武器自身属性作为默认值，再按姿势数据覆盖
		ConfigLoader.apply(am.get_schema(), am, _inherit_defaults(a))
		am.angle = Entity._parse_angle(a["attack_angle"]) if a.has("attack_angle") else angle
		attacks[attack_id] = am

	# 加载连招图（.tres 文件路径）
	if data.has("combo"):
		var combo_path: String = str(data["combo"])
		if combo_path != "" and ResourceLoader.exists(combo_path):
			combo_graph = load(combo_path) as ComboGraph
		elif combo_path != "":
			push_warning("Weapon: combo graph not found at '%s'" % combo_path)

	# 解析适配度配置
	if data.has("affinity"):
		affinity = _parse_affinity(data["affinity"])

## 将 JSON 键名映射为 schema 字段名。
## 不一致处：JSON "name" → 字段 "weapon_name"，JSON "parried" → 字段 "parried_duration"。
static func _remap_weapon_data(src: Dictionary) -> Dictionary:
	var out := src.duplicate()
	if out.has("name"):
		out["weapon_name"] = out["name"]
		out.erase("name")
	if out.has("parried"):
		out["parried_duration"] = out["parried"]
		out.erase("parried")
	return out

## 以武器自身属性为基础，用姿势数据覆盖，返回合并后的字典。
## 用于具名攻击姿势：未指定的字段继承武器默认值。
func _inherit_defaults(a: Dictionary) -> Dictionary:
	var base := {
		"damage":           damage,
		"attack_range":     attack_range,
		"cooldown":         cooldown,
		"windup":           windup,
		"swing":            swing,
		"parried_duration": parried_duration,
		"knockback":        null,
	}
	var remapped := _remap_weapon_data(a)
	base.merge(remapped, true)  # remapped 中的键优先覆盖 base
	# knockback 继承：若姿势未指定 knockback，沿用武器的 KnockbackData（按引用）
	if not remapped.has("knockback") and knockback != null:
		base["knockback"] = { "type": knockback.type, "force_x": knockback.force_x,
							  "force_y": knockback.force_y, "duration": knockback.duration }
	return base

## 从 JSON 字典构建 WeaponAffinity，或返回 null。
static func _parse_affinity(cfg) -> WeaponAffinity:
	if cfg == null or not cfg is Dictionary:
		return null
	var wa := WeaponAffinity.new()
	ConfigLoader.apply(wa.get_schema(), wa, cfg)
	return wa
