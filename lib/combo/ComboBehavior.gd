@tool
class_name ComboBehavior
extends Resource

func enter(_runtime: ComboRuntime, _cause: ComboEvent) -> void:
	pass

func exit(_runtime: ComboRuntime, cause: ComboEvent) -> ComboStepResult:
	return cause.payload as ComboStepResult
