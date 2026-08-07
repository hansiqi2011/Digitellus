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
	if data.has("name"):            weapon_name      = str(data["name"])
	if data.has("damage"):          damage           = int(data["damage"])
	if data.has("range"):           range            = float(data["range"])
	if data.has("cooldown"):        cooldown         = float(data["cooldown"])
	if data.has("windup"):          windup           = float(data["windup"])
	if data.has("swing"):           swing            = float(data["swing"])
	if data.has("parried"):         parried_duration = float(data["parried"])
	if data.has("weight"):          weight           = str(data["weight"])
	if data.has("edge_type"):       edge_type        = str(data["edge_type"])
	if data.has("attack_angle"):    angle            = Entity._parse_angle(data["attack_angle"])
	if data.has("knockback"):       knockback        = _parse_knockback(data["knockback"])

	# 将武器本身注册为 "default" 姿势（无 attacks 字段时的 fallback）
	attacks["default"] = self

	# 解析具名攻击姿势
	var attacks_cfg: Dictionary = data.get("attacks", {})
	for attack_id in attacks_cfg:
		var a: Dictionary = attacks_cfg[attack_id]
		var am := AttackMode.new(
			int(a.get("damage",           damage)),
			float(a.get("range",          range)),
			float(a.get("cooldown",       cooldown)),
			float(a.get("windup",         windup)),
			float(a.get("swing",          swing)),
			Entity._parse_angle(a.get("attack_angle", angle)) if a.has("attack_angle") else angle,
			float(a.get("parried",        parried_duration)),
			_parse_knockback(a["knockback"]) if a.has("knockback") else knockback
		)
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

## 从 JSON 字典构建 WeaponAffinity，或返回 null。
static func _parse_affinity(cfg) -> WeaponAffinity:
	if cfg == null or not cfg is Dictionary:
		return null
	var wa := WeaponAffinity.new()
	if cfg.has("unlock_threshold"):     wa.unlock_threshold     = float(cfg["unlock_threshold"])
	if cfg.has("auto_unlock_count"):    wa.auto_unlock_count    = int(cfg["auto_unlock_count"])
	if cfg.has("accidental_base_prob"): wa.accidental_base_prob = float(cfg["accidental_base_prob"])
	if cfg.has("accidental_prob_step"): wa.accidental_prob_step = float(cfg["accidental_prob_step"])
	if cfg.has("accidental_max_prob"):  wa.accidental_max_prob  = float(cfg["accidental_max_prob"])
	var src_cfg: Dictionary = cfg.get("sources", {})
	var src := AffinitySourceConfig.new()
	if src_cfg.has("per_use"):    src.per_use    = float(src_cfg["per_use"])
	if src_cfg.has("per_damage"): src.per_damage = float(src_cfg["per_damage"])
	if src_cfg.has("per_combo"):  src.per_combo  = float(src_cfg["per_combo"])
	if src_cfg.has("per_kill"):   src.per_kill   = float(src_cfg["per_kill"])
	wa.sources = src
	return wa

## 从 JSON 字典构建 KnockbackData，或返回 null。
static func _parse_knockback(cfg) -> KnockbackData:
	if cfg == null or not cfg is Dictionary:
		return null
	var kb := KnockbackData.new()
	if cfg.has("type"):     kb.type     = str(cfg["type"])
	if cfg.has("force_x"): kb.force_x  = float(cfg["force_x"])
	if cfg.has("force_y"): kb.force_y  = float(cfg["force_y"])
	if cfg.has("duration"): kb.duration = float(cfg["duration"])
	return kb
