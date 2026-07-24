class_name CancelWindupEffect
extends ComboEffect

## 跳过下一招的 WINDUP，直接进入 SWING。
## 将 ctx.cancel_windup 置为 true。
## 在 _on_swing_ended() / 连招接续时执行。
##
## 注意：此效果与命中无关，在接续判断时执行，
## 不应依赖 ctx.target（接续时 target 为 null）。

func apply(ctx: HitContext) -> void:
	ctx.cancel_windup = true
