class_name AlwaysCondition
extends ComboCondition

## 永远返回 true。
## 用于根节点，使根节点无条件可达。

func is_met(_ctx: HitContext) -> bool:
	return true
