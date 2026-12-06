class_name ChargeResult
extends ComboStepResult

enum Outcome {
	SUCCEEDED,
	FAILED,
	INTERRUPTED,
}

var outcome: Outcome = Outcome.FAILED
var elapsed: float = 0.0
var ratio: float = 0.0
var was_full: bool = false
var interrupt_reason: StringName = &""
var config: ChargeConfig = null
