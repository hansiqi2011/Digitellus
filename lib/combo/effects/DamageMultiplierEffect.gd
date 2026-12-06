class_name DamageMultiplierEffect
extends HitModifier

@export var multiplier: float = 1.0

func apply(context: HitContext) -> void:
	context.final_damage = roundi(float(context.final_damage) * multiplier)
