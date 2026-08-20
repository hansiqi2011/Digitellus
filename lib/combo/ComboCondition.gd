class_name ComboCondition
extends Resource

## 连招节点触发条件基类。
## 子类 override is_met() 实现具体条件判断。
## 只负责判断，不产生任何副作用。
##
## 使用方式：
##   ComboNode.conditions: Array[Array[ComboCondition]]
##   外层 Array 元素间 OR 关系（任意一组满足即可）
##   内层 Array 元素间 AND 关系（所有条件同时满足）

func is_met(_ctx: HitContext) -> bool:
	return false
