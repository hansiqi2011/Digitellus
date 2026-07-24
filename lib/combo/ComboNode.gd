class_name ComboNode
extends Resource

## 连招树中的一个节点。
##
## 结构：
##   conditions：触发此节点所需满足的条件（OR of ANDs）
##   effects：   到达此节点时执行的效果列表（顺序执行）
##   children：  子节点列表（树形结构，有序）
##
## 触发条件求值逻辑：
##   外层 Array 元素间 OR（任意一组满足即可）
##   内层 Array 元素间 AND（所有条件同时满足）
##   空外层 Array → 返回 false（不可触发）
##   空内层 Array → 返回 true（无条件满足，等同于 AlwaysCondition）
##
## 根节点约定：
##   conditions = [[AlwaysCondition 实例]]（永远可触发）
##   effects = []
##   children = [第一层招式节点列表]

# ══════════════════════════════════════════════════════════════
# 触发条件
# ══════════════════════════════════════════════════════════════

## 触发条件：Array[ConditionGroup]
## 外层 OR（任意一个 ConditionGroup 满足即可）
## 内层 AND（ConditionGroup.conditions 所有条件同时满足）
## 根节点约定：[ConditionGroup(conditions=[])]（空 AND 组 = 无条件满足）
@export var conditions: Array[ConditionGroup] = []

# ══════════════════════════════════════════════════════════════
# 效果
# ══════════════════════════════════════════════════════════════

## 效果列表，按顺序全部执行。
@export var effects: Array[ComboEffect] = []

# ══════════════════════════════════════════════════════════════
# 树结构
# ══════════════════════════════════════════════════════════════

## 子节点列表（有序）。匹配时按顺序检查，多个同时满足时报错。
@export var children: Array[ComboNode] = []

# ══════════════════════════════════════════════════════════════
# 运行时方法
# ══════════════════════════════════════════════════════════════

## 求值触发条件：是否满足触发此节点的条件。
## OR of ANDs：外层任意一组 AND 满足即返回 true。
func is_triggered(ctx: HitContext) -> bool:
	if conditions.is_empty():
		return false
	for group in conditions:  # OR
		if group != null and group.is_met(ctx):
			return true
	return false

## 在 children 中找到满足 ctx 的子节点。
## 若多个子节点同时满足，打印警告并返回第一个。
## 无匹配时返回 null。
func find_matching_child(ctx: HitContext) -> ComboNode:
	var matched: ComboNode = null
	for child in children:
		if child.is_triggered(ctx):
			if matched != null:
				push_warning("ComboNode: multiple children match condition simultaneously. Check combo tree design.")
				break
			matched = child
	return matched

## 执行所有效果。
func apply_effects(ctx: HitContext) -> void:
	for effect in effects:
		effect.apply(ctx)

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════
