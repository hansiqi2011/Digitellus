class_name CustomCondition
extends ComboCondition

## GDScript 定制触发条件。
## 子类 override is_met() 实现任意自定义判断逻辑。
## 不产生任何副作用。
##
## 用法：
##   在编辑器中创建 CustomCondition 子类脚本，
##   override is_met(ctx: HitContext) -> bool，
##   然后在 Inspector 中将脚本赋给 ComboNode.conditions 中的某个 ConditionEntry。

func is_met(_ctx: HitContext) -> bool:
	return false  # 子类必须 override，默认不触发
