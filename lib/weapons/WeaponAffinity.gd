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
##
## 意外触发（accidental trigger）：
##   - 未解锁节点有一定概率被意外触发。
##   - 概率随每个节点的意外触发计数上升。
##   - 达到 auto_unlock_count 次意外触发后，该节点自动解锁。

# ══════════════════════════════════════════════════════════════
# CONFIG SCHEMA（用于 ConfigLoader）
# ══════════════════════════════════════════════════════════════

func get_own_schema() -> Dictionary:
	return {
		"unlock_threshold":     { "type": "float", "default": 100.0 },
		"auto_unlock_count":    { "type": "int",   "default": 5     },
		"accidental_base_prob": { "type": "float", "default": 0.05  },
		"accidental_prob_step": { "type": "float", "default": 0.10  },
		"accidental_max_prob":  { "type": "float", "default": 0.60  },
		"sources": {
			"type":              "class",
			"class_constructor": AffinitySourceConfig,
			"schema":            AffinitySourceConfig.new().get_own_schema(),
			"default":           "_CL_USE_SCHEMA_",
		},
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 运行时状态字段的 save schema（与配置字段完全分离）。
func get_save_schema() -> Dictionary:
	return {
		"affinity":              { "type": "float",      "default": 0.0 },
		"unlock_points":         { "type": "int",        "default": 0   },
		"total_affinity_earned": { "type": "float",      "default": 0.0 },
		"unlocked_nodes":        { "type": "Dictionary", "default": {}  },
		"accidental_counts":     { "type": "Dictionary", "default": {}  },
	}

# ══════════════════════════════════════════════════════════════
# 配置（由 JSON 写入，运行时只读）
# ══════════════════════════════════════════════════════════════

## 产生一个解锁点所需的适配度总量。
@export var unlock_threshold: float = 100.0

## 各来源的积累权重配置。
@export var sources: AffinitySourceConfig = null

## 意外触发达到此次数后，节点自动解锁（0 = 禁用自动解锁）。
@export var auto_unlock_count: int = 5

## 意外触发概率曲线：probability = min(base_prob + prob_step * count, max_prob)
@export var accidental_base_prob: float = 0.05   # 第 0 次时的基础概率
@export var accidental_prob_step: float = 0.10   # 每次触发计数增加的概率
@export var accidental_max_prob:  float = 0.60   # 概率上限

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

## 当前适配度进度（0 ~ unlock_threshold）。
var affinity: float = 0.0

## 当前可消费的解锁点数（无上限）。
var unlock_points: int = 0

## 已积累的适配度总量（仅增不减，用于统计）。
var total_affinity_earned: float = 0.0

## 已解锁的节点 ID 集合。{ node_id: true }
var unlocked_nodes: Dictionary = {}

## 各节点的意外触发计数。{ node_id: int }
var accidental_counts: Dictionary = {}

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 解锁点数增加时触发。参数：新增点数、当前总点数。
signal unlock_point_gained(amount: int, total: int)

## 适配度发生变化时触发（含每次增量）。
signal affinity_changed(new_affinity: float, delta: float)

## 节点被解锁时触发（主动消费或自动解锁）。参数：node_id, 是否主动解锁。
signal node_unlocked(node_id: String, by_player: bool)

## 节点被意外触发时触发（用于视觉提示）。参数：node_id, 当前触发计数。
signal accidental_triggered(node_id: String, count: int)

# ══════════════════════════════════════════════════════════════
# 解锁查询 API
# ══════════════════════════════════════════════════════════════

## 节点是否已解锁（node_id 为空 = 根节点，始终视为已解锁）。
func is_node_unlocked(node_id: String) -> bool:
	if node_id == "":
		return true
	return unlocked_nodes.has(node_id)

## 是否可以消费 1 个解锁点来解锁指定节点。
func can_unlock_node(node_id: String) -> bool:
	if is_node_unlocked(node_id):
		return false
	return unlock_points >= 1

## 消费 1 个解锁点，主动解锁节点。返回是否成功。
func spend_unlock_point(node_id: String) -> bool:
	if not can_unlock_node(node_id):
		return false
	unlock_points -= 1
	_mark_unlocked(node_id, true)
	return true

# ══════════════════════════════════════════════════════════════
# 意外触发 API
# ══════════════════════════════════════════════════════════════

## 判断未解锁节点本次是否意外触发，并更新计数。
## 若触发，同时检查是否达到自动解锁阈值。
## 返回 true = 本次意外触发成功，应允许执行该节点。
func try_accidental_trigger(node_id: String) -> bool:
	if node_id == "" or is_node_unlocked(node_id):
		return false  # 已解锁节点走正常路径

	var count: int = accidental_counts.get(node_id, 0)
	var prob := minf(accidental_base_prob + accidental_prob_step * float(count),
					 accidental_max_prob)

	if randf() > prob:
		return false  # 本次未触发

	# 意外触发成功
	count += 1
	accidental_counts[node_id] = count
	accidental_triggered.emit(node_id, count)
	print("[WeaponAffinity] accidental trigger '%s' (count=%d, prob=%.0f%%)" % [
		node_id, count, prob * 100.0
	])

	# 检查自动解锁
	if auto_unlock_count > 0 and count >= auto_unlock_count:
		_mark_unlocked(node_id, false)

	return true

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

	# 检测是否跨越阈值（可能一次性跨越多个）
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

## 将节点标记为已解锁，发出信号。
func _mark_unlocked(node_id: String, by_player: bool) -> void:
	if unlocked_nodes.has(node_id):
		return
	unlocked_nodes[node_id] = true
	node_unlocked.emit(node_id, by_player)
	print("[WeaponAffinity] node '%s' unlocked (by_player=%s)" % [node_id, by_player])

# ══════════════════════════════════════════════════════════════
# 存档辅助（供将来存档系统使用）
# ══════════════════════════════════════════════════════════════

## 导出运行时状态为 Dictionary，供存档系统序列化。
func save_state() -> Dictionary:
	return {
		"affinity":              affinity,
		"unlock_points":         unlock_points,
		"total_affinity_earned": total_affinity_earned,
		"unlocked_nodes":        unlocked_nodes.duplicate(),
		"accidental_counts":     accidental_counts.duplicate(),
	}

## 从 Dictionary 恢复运行时状态，供存档系统反序列化。
func load_state(data: Dictionary) -> void:
	affinity              = float(data.get("affinity",              0.0))
	unlock_points         = int(data.get("unlock_points",           0))
	total_affinity_earned = float(data.get("total_affinity_earned", 0.0))
	unlocked_nodes        = data.get("unlocked_nodes",    {}).duplicate()
	accidental_counts     = data.get("accidental_counts", {}).duplicate()
