class_name WeaponAffinity
extends Resource

## 武器适配度系统：运行时状态 + 配置。
## 每把武器持有一个独立实例，记录该武器的适配度进度和解锁点数。
##
## 适配度（affinity）：
##   - 只增不减，从各来源积累（使用/伤害/连招/击杀）。
##   - 每积累 unlock_threshold 点适配度，产生 1 个解锁点。
##   - 产生解锁点后，适配度从 0 重新计算（仅消耗已超过阈值的部分）。
##
## 解锁点数（unlock_points）：
##   - 无上限，玩家打开面板时可消费以解锁连招节点或武器功能。

# ══════════════════════════════════════════════════════════════
# 配置（由 JSON 写入，运行时只读）
# ══════════════════════════════════════════════════════════════

## 产生一个解锁点所需的适配度总量。
@export var unlock_threshold: float = 100.0

## 各来源的积累权重配置。
@export var sources: AffinitySourceConfig = null

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

## 当前适配度进度（0 ~ unlock_threshold）。
var affinity: float = 0.0

## 当前可消费的解锁点数（无上限）。
var unlock_points: int = 0

## 已积累的适配度总量（仅增不减，用于统计）。
var total_affinity_earned: float = 0.0

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 解锁点数增加时触发。参数：新增点数、当前总点数。
signal unlock_point_gained(amount: int, total: int)

## 适配度发生变化时触发（含每次增量）。
signal affinity_changed(new_affinity: float, delta: float)

# ══════════════════════════════════════════════════════════════
# 积累 API
# ══════════════════════════════════════════════════════════════

## 使用武器攻击时调用（进入 WINDUP 或直接 SWING）。
func on_weapon_used() -> void:
	if sources == null:
		return
	_add(sources.per_use)

## 命中目标并造成伤害时调用。
func on_damage_dealt(amount: int) -> void:
	if sources == null or amount <= 0:
		return
	_add(sources.per_damage * float(amount))

## 连招节点成功接续（advance）时调用。
func on_combo_advanced() -> void:
	if sources == null:
		return
	_add(sources.per_combo)

## 击杀目标时调用。
func on_kill() -> void:
	if sources == null:
		return
	_add(sources.per_kill)

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════

## 增加适配度，检测阈值，必要时产生解锁点。
func _add(amount: float) -> void:
	if amount <= 0.0:
		return
	if unlock_threshold <= 0.0:
		return

	affinity += amount
	total_affinity_earned += amount
	affinity_changed.emit(affinity, amount)

	# 检测是否跨越阈值，可能一次性跨越多个（如大量伤害）
	var points_gained := 0
	while affinity >= unlock_threshold:
		affinity -= unlock_threshold
		points_gained += 1

	if points_gained > 0:
		unlock_points += points_gained
		unlock_point_gained.emit(points_gained, unlock_points)
		print("[WeaponAffinity] +%d unlock point(s) → total=%d (affinity=%.1f)" % [
			points_gained, unlock_points, affinity
		])

# ══════════════════════════════════════════════════════════════
# 存档辅助（供将来存档系统使用）
# ══════════════════════════════════════════════════════════════

## 导出运行时状态为 Dictionary，供存档系统序列化。
func save_state() -> Dictionary:
	return {
		"affinity":             affinity,
		"unlock_points":        unlock_points,
		"total_affinity_earned": total_affinity_earned,
	}

## 从 Dictionary 恢复运行时状态，供存档系统反序列化。
func load_state(data: Dictionary) -> void:
	affinity              = float(data.get("affinity",              0.0))
	unlock_points         = int(data.get("unlock_points",           0))
	total_affinity_earned = float(data.get("total_affinity_earned", 0.0))
