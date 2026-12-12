@tool
class_name ChargeConfig
extends Resource

enum FullPolicy {
	HOLD,
	AUTO_RELEASE,
}

enum ActionPolicy {
	ALLOW,
	BLOCK,
	CANCEL,
}

@export_range(0.0, 60.0, 0.01) var required_duration: float = 0.0
@export_range(0.01, 60.0, 0.01) var max_duration: float = 1.0
@export var full_policy: FullPolicy = FullPolicy.HOLD

@export var movement_policy: ActionPolicy = ActionPolicy.ALLOW
@export var jump_policy: ActionPolicy = ActionPolicy.ALLOW
@export var turn_policy: ActionPolicy = ActionPolicy.ALLOW
@export_range(0.0, 2.0, 0.05) var movement_speed_multiplier: float = 1.0
@export var cancel_on_damage: bool = false

@export var gains: Array[ChargeGain] = []

func apply_gains(mode: ResolvedAttackMode, elapsed: float) -> void:
	for gain in gains:
		if gain != null:
			gain.apply_to(mode, minf(elapsed, max_duration))

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if max_duration <= 0.0:
		errors.append("max_duration must be greater than zero")
	if required_duration < 0.0 or required_duration > max_duration:
		errors.append("required_duration must be inside [0, max_duration]")
	if movement_speed_multiplier < 0.0:
		errors.append("movement_speed_multiplier cannot be negative")
	var parameters: Dictionary = {}
	for gain in gains:
		if gain == null:
			errors.append("gains contains null")
			continue
		if parameters.has(gain.parameter):
			errors.append("duplicate gain for '%s'" % gain.parameter)
		parameters[gain.parameter] = true
		errors.append_array(gain.validate(max_duration))
	return errors
