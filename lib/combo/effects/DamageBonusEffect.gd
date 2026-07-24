class_name DamageBonusEffect
extends ComboEffect

## 伤害固定加值。
## ctx.final_damage += bonus
## bonus 可为负值（减伤）。
## 在 _on_hit() 执行（target 已填充）。

@export var bonus: int = 0

func apply(ctx: HitContext) -> void:
	if ctx.target == null:
		return  # 仅在命中时生效
	ctx.final_damage += bonus
