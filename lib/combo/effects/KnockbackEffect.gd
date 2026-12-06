class_name KnockbackEffect
extends HitModifier

## 命中提交前覆盖击退；null 表示禁用击退。
@export var knockback: KnockbackData = null

func apply(context: HitContext) -> void:
	context.knockback = knockback.copy() if knockback != null else null
