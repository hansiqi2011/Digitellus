class_name StunEffect
extends HitModifier

@export_range(0.0, 10.0, 0.01) var duration: float = 0.3

func apply(context: HitContext) -> void:
	context.stun_duration = duration
