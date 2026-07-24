class_name DirectionCondition
extends ComboCondition

## 检查当前 WASD 移动方向是否匹配。
## ctx.direction 由 Player._compute_direction_string() 写入。
## expected_direction 为空字符串时等同于 AlwaysCondition（任意方向）。

@export var expected_direction: String = ""

func is_met(ctx: HitContext) -> bool:
	if expected_direction == "":
		return true
	return ctx.direction == expected_direction
