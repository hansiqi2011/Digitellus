class_name DamageBonusEffect
extends HitModifier

## 命中提交前增加固定伤害。
@export var bonus: int = 0

func apply(context: HitContext) -> void:
	context.final_damage += bonus
