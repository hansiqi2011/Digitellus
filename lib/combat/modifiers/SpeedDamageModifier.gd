class_name SpeedDamageModifier
extends AttackModifier

@export var damage_per_speed: float = 0.05

func apply(context: AttackContext) -> void:
	if context == null or context.mode == null:
		return
	context.mode.damage += floori(context.captured_velocity.length() * damage_per_speed)
