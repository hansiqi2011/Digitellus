@tool
class_name AttackBehavior
extends ComboBehavior

@export var attack_mode_id: StringName = &""
@export var charge_source_state_id: StringName = &""
@export var skip_windup: bool = false
@export var attack_modifiers: Array[AttackModifier] = []
@export var hit_modifiers: Array[HitModifier] = []
@export var hit_effects: Array[HitEffect] = []

func enter(runtime: ComboRuntime, cause: ComboEvent) -> void:
	runtime.start_attack(self, cause)
