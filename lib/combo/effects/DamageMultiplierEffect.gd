class_name DamageMultiplierEffect
extends ComboEffect

## 伤害乘法加成。
## ctx.final_damage *= multiplier
## 在 _on_hit() 执行（target 已填充）。

@export var multiplier: float = 1.0

func apply(ctx: HitContext) -> void:
	if ctx.target == null:
		return  # 仅在命中时生效
	ctx.final_damage = int(float(ctx.final_damage) * multiplier)
