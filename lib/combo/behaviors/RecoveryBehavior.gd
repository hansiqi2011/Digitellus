@tool
class_name RecoveryBehavior
extends ComboBehavior

@export_range(0.0, 10.0, 0.01) var duration: float = 0.25

func enter(runtime: ComboRuntime, _cause: ComboEvent) -> void:
	runtime.begin_recovery(duration)
