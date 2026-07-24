class_name ComboController
extends RefCounted

## 连招运行时控制器。由 Player 持有。
##
## 职责：
##   - 持有当前节点引用（在连招树中的位置）
##   - 维护本 SWING 的命中/格挡标志
##   - 提供 find_next_node() 接口供 Player 调用
##
## 注意：ComboController 不直接处理输入队列，
## 输入队列由 Player._attack_queue 管理，
## Player 在 _on_swing_ended() 中取出队列并调用此控制器。

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _graph: ComboGraph = null
var _current_node: ComboNode = null

var _hit_this_swing: bool = false
var _parried_this_swing: bool = false

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 切换连招图（换武器时调用）。
func set_graph(graph: ComboGraph) -> void:
	_graph = graph
	reset()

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

## 在当前节点的 children 中找到满足 ctx 的下一个节点。
## 找到 → 推进 _current_node，返回该节点。
## 找不到 → 返回 null（调用方应发起普通攻击）。
func advance(ctx: HitContext) -> ComboNode:
	var source := _current_node if _current_node != null else (_graph.root if _graph != null else null)
	if source == null:
		return null
	var next := source.find_matching_child(ctx)
	if next == null:
		return null
	_current_node = next
	return next

## 从根节点开始，找到满足 ctx 的第一层子节点（开始新连招）。
func start(ctx: HitContext) -> ComboNode:
	if _graph == null or _graph.root == null:
		return null
	_current_node = null
	var next := _graph.root.find_matching_child(ctx)
	if next == null:
		return null
	_current_node = next
	return next

## 重置连招状态。
func reset() -> void:
	_current_node      = null
	_hit_this_swing    = false
	_parried_this_swing = false

## 是否有有效的连招图。
func has_graph() -> bool:
	return _graph != null and _graph.root != null

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════

## 计算节点在树中的深度（距根的层数，根的子节点 = 0）。
## 简化实现：遍历树找到节点，返回深度。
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
