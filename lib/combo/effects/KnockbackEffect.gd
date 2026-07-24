class_name KnockbackEffect
extends ComboEffect

## 覆盖击退/击飞效果。
## 将 ctx.knockback 替换为指定的 KnockbackData。
## null = 明确禁用击退（优先于 AttackMode 的默认值）。
## 在 _on_hit() 执行（target 已填充）。

## 击退数据。null = 禁用本次攻击的击退效果。
@export var knockback: KnockbackData = null

## 是否明确禁用击退（优先于 knockback 字段）。
@export var disable_knockback: bool = false

func apply(ctx: HitContext) -> void:
	if ctx.target == null:
		return  # 仅在命中时生效
	if disable_knockback:
		ctx.knockback = null
	else:
		ctx.knockback = knockback
