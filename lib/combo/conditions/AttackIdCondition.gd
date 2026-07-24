class_name AttackIdCondition
extends ComboCondition

## 检查玩家按下的攻击键是否匹配指定的攻击姿势 id。
## ctx.attack_id 由 Player._unhandled_input() 写入。

@export var expected_id: String = ""

func is_met(ctx: HitContext) -> bool:
	return ctx.attack_id == expected_id
