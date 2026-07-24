class_name ConditionGroup
extends Resource

## 一组 AND 关系的触发条件。
## ComboNode.conditions 是 Array[ConditionGroup]（OR 关系），
## 每个 ConditionGroup 内部的 conditions 是 Array[ComboCondition]（AND 关系）。
##
## 空 conditions 数组 → 视为无条件满足（等同于只含 AlwaysCondition）。

@export var conditions: Array[ComboCondition] = []

## 求值：所有条件均满足时返回 true（AND 逻辑）。
## 空数组返回 true。
func is_met(ctx: HitContext) -> bool:
	for condition in conditions:
		if not condition.is_met(ctx):
			return false
	return true
