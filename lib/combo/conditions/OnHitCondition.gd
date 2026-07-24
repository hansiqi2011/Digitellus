class_name OnHitCondition
extends ComboCondition

## 检查上一招 SWING 期间是否命中了至少一个目标。
## ctx.hit_this_swing 由 ComboController.on_hit_registered() 置 true。

func is_met(ctx: HitContext) -> bool:
	return ctx.hit_this_swing
