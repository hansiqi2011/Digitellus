@tool
class_name ChargeBehavior
extends ComboBehavior

@export var config: ChargeConfig = null

func enter(runtime: ComboRuntime, cause: ComboEvent) -> void:
	if config == null:
		push_error("ChargeBehavior requires ChargeConfig.")
		runtime.reset(&"invalid_charge_config")
		return
	runtime.begin_charge(config, cause)

func exit(_runtime: ComboRuntime, cause: ComboEvent) -> ComboStepResult:
	return cause.payload as ChargeResult
