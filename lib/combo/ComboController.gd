class_name ComboController
extends RefCounted

## 连招运行时控制器。由 Player 持有。
##
## 职责：
##   - 持有当前节点引用（在连招树中的位置）
##   - 维护本 SWING 的命中/格挡标志
##   - 提供 start/advance 接口供 Player 调用
##   - 结合 WeaponAffinity 执行解锁检查和意外触发
##
## 解锁逻辑：
##   - 节点 node_id == "" → 根节点，始终可触发
##   - affinity == null → 不做解锁限制（向后兼容旧武器）
##   - 节点已解锁 → 正常触发
##   - 节点未解锁 → 通过 affinity.try_accidental_trigger() 决定是否意外触发
##
## 注意：ComboController 不直接处理输入队列，
## 输入队列由 Player._attack_queue 管理，
## Player 在 _on_swing_ended() 中取出队列并调用此控制器。

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _graph: ComboGraph = null
var _current_node: ComboNode = null
var _affinity: WeaponAffinity = null  # 可为 null（无解锁系统武器）

var _hit_this_swing: bool = false
var _parried_this_swing: bool = false

## 本次 advance/start 是否为意外触发（供 Player 读取以触发视觉提示）。
var last_was_accidental: bool = false

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 切换连招图（换武器时调用）。
func set_graph(graph: ComboGraph) -> void:
	_graph = graph
	reset()

## 设置关联的 WeaponAffinity（换武器时调用）。null = 不做解锁限制。
func set_affinity(affinity: WeaponAffinity) -> void:
	_affinity = affinity

## 返回当前节点（只读）。null = 不在连招中。
func get_current_node() -> ComboNode:
	return _current_node

## 返回当前连招序号（0 = 第一招，-1 = 不在连招中）。
func get_combo_index() -> int:
	if _current_node == null or _graph == null:
		return -1
	return _compute_depth(_current_node)

## SWING 开始时调用：清空命中/格挡标志。
func on_swing_start() -> void:
	_hit_this_swing     = false
	_parried_this_swing = false

## 本 SWING 命中目标时调用。
func on_hit_registered() -> void:
	_hit_this_swing = true

## 本 SWING 格挡成功时调用。
func on_parry_success() -> void:
	_parried_this_swing = true

## 构建接续用的 HitContext（不含 target）。
func build_continuation_context(attacker: Entity, attack_id: String, direction: String) -> HitContext:
	var ctx := HitContext.new()
	ctx.attacker           = attacker
	ctx.attack_id          = attack_id
	ctx.direction          = direction
	ctx.hit_this_swing     = _hit_this_swing
	ctx.parried_this_swing = _parried_this_swing
	ctx.combo_node         = _current_node
	ctx.combo_index        = max(get_combo_index(), 0)
	return ctx

## 在当前节点的 children 中找到满足 ctx 的下一个节点，考虑解锁状态。
## 找到（已解锁或意外触发）→ 推进 _current_node，返回该节点。
## 找不到 → 返回 null（调用方应发起普通攻击）。
func advance(ctx: HitContext) -> ComboNode:
	last_was_accidental = false
	var source := _current_node if _current_node != null else (_graph.root if _graph != null else null)
	if source == null:
		return null
	var next := _find_with_unlock_check(source, ctx)
	if next == null:
		return null
	_current_node = next
	return next

## 从根节点开始，找到满足 ctx 的第一层子节点，考虑解锁状态。
func start(ctx: HitContext) -> ComboNode:
	last_was_accidental = false
	if _graph == null or _graph.root == null:
		return null
	_current_node = null
	var next := _find_with_unlock_check(_graph.root, ctx)
	if next == null:
		return null
	_current_node = next
	return next

## 重置连招状态。
func reset() -> void:
	_current_node       = null
	_hit_this_swing     = false
	_parried_this_swing = false
	last_was_accidental = false

## 是否有有效的连招图。
func has_graph() -> bool:
	return _graph != null and _graph.root != null

# ══════════════════════════════════════════════════════════════
# 内部：解锁检查
# ══════════════════════════════════════════════════════════════

## 在 source 的 children 中找满足 ctx 的节点，
## 结合解锁状态和意外触发机制决定返回哪个节点。
func _find_with_unlock_check(source: ComboNode, ctx: HitContext) -> ComboNode:
	# 先找所有条件匹配的候选节点
	var candidates: Array[ComboNode] = []
	for child in source.children:
		if child.is_triggered(ctx):
			candidates.append(child)

	if candidates.is_empty():
		return null

	if candidates.size() > 1:
		push_warning("ComboController: multiple children match simultaneously. Check combo tree design.")

	var matched: ComboNode = candidates[0]

	# 若无 affinity 系统，直接返回（无解锁限制）
	if _affinity == null:
		return matched

	# 根节点（node_id == ""）无需解锁
	if matched.node_id == "":
		return matched

	# 已解锁 → 正常触发
	if _affinity.is_node_unlocked(matched.node_id):
		return matched

	# 未解锁 → 尝试意外触发
	if _affinity.try_accidental_trigger(matched.node_id):
		last_was_accidental = true
		return matched

	# 未触发 → 返回 null（当作普通攻击）
	return null

# ══════════════════════════════════════════════════════════════
# 内部：深度计算
# ══════════════════════════════════════════════════════════════

## 计算节点在树中的深度（距根的层数，根的子节点 = 0）。
func _compute_depth(target: ComboNode) -> int:
	if _graph == null or _graph.root == null:
		return 0
	return _find_depth(_graph.root, target, 0)

func _find_depth(current: ComboNode, target: ComboNode, depth: int) -> int:
	if current == target:
		return depth
	for child in current.children:
		var result := _find_depth(child, target, depth + 1)
		if result >= 0:
			return result
	return -1
