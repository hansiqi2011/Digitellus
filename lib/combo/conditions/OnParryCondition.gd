class_name OnParryCondition
extends ComboCondition

## 检查上一招 SWING 期间是否成功格挡了对方的攻击。
## ctx.parried_this_swing 由 ComboController.on_parry_success() 置 true。

func is_met(ctx: HitContext) -> bool:
	return ctx.parried_this_swing
