class_name DirectionGuard
extends ComboGuard

@export var expected_direction: StringName = &""

func is_satisfied(_runtime: ComboRuntime, event: ComboEvent) -> bool:
	return expected_direction == &"" or event.direction == expected_direction
