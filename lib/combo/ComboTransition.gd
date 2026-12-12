@tool
class_name ComboTransition
extends Resource

@export var event_kind: ComboEvent.Kind = ComboEvent.Kind.ATTACK_PRESSED
@export var attack_id: StringName = &""
@export var guards: Array[ComboGuard] = []
@export var target_state_id: StringName = &""

func matches(runtime: ComboRuntime, event: ComboEvent) -> bool:
	if event.kind != event_kind:
		return false
	if attack_id != &"" and event.attack_id != attack_id:
		return false
	for guard in guards:
		if guard == null or not guard.is_satisfied(runtime, event):
			return false
	return true
