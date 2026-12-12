@tool
class_name ChargeGain
extends Resource

enum Operation {
	MULTIPLY,
	ADD,
	SET,
}

@export var parameter: StringName = &""
@export var operation: Operation = Operation.MULTIPLY
@export var points: Array[ChargeGainPoint] = []

func evaluate(elapsed: float) -> float:
	assert(not points.is_empty())
	if elapsed <= points[0].time:
		return points[0].value
	for index in range(1, points.size()):
		var right := points[index]
		if elapsed <= right.time:
			var left := points[index - 1]
			var weight := inverse_lerp(left.time, right.time, elapsed)
			return lerpf(left.value, right.value, weight)
	return points[-1].value

func apply_to(mode: ResolvedAttackMode, elapsed: float) -> void:
	var curve_value := evaluate(elapsed)
	match parameter:
		&"damage":
			mode.damage = maxi(0, roundi(_apply_operation(float(mode.damage), curve_value)))
		&"attack_range":
			mode.attack_range = maxf(0.0, _apply_operation(mode.attack_range, curve_value))
		&"angle":
			mode.angle = maxf(0.0, _apply_operation(mode.angle, curve_value))
		&"windup":
			mode.windup = maxf(0.0, _apply_operation(mode.windup, curve_value))
		&"swing":
			mode.swing = maxf(0.0, _apply_operation(mode.swing, curve_value))
		&"cooldown":
			mode.cooldown = maxf(0.0, _apply_operation(mode.cooldown, curve_value))
		&"parried_duration":
			mode.parried_duration = maxf(0.0, _apply_operation(mode.parried_duration, curve_value))
		&"knockback.force_x":
			if mode.knockback != null:
				mode.knockback.force_x = _apply_operation(mode.knockback.force_x, curve_value)
		&"knockback.force_y":
			if mode.knockback != null:
				mode.knockback.force_y = _apply_operation(mode.knockback.force_y, curve_value)
		&"knockback.duration":
			if mode.knockback != null:
				mode.knockback.duration = maxf(0.0, _apply_operation(mode.knockback.duration, curve_value))
		_:
			push_error("ChargeGain: unsupported parameter '%s'." % parameter)

func validate(max_duration: float) -> PackedStringArray:
	var errors := PackedStringArray()
	var allowed := [
		&"damage", &"attack_range", &"angle", &"windup", &"swing", &"cooldown",
		&"parried_duration", &"knockback.force_x", &"knockback.force_y", &"knockback.duration"
	]
	if parameter not in allowed:
		errors.append("unsupported parameter '%s'" % parameter)
	if points.is_empty():
		errors.append("'%s' has no interpolation points" % parameter)
		return errors
	var previous_time := -1.0
	for point in points:
		if point == null:
			errors.append("'%s' contains a null point" % parameter)
			continue
		if point.time < 0.0 or point.time > max_duration:
			errors.append("'%s' point time %.3f is outside [0, %.3f]" % [parameter, point.time, max_duration])
		if point.time <= previous_time:
			errors.append("'%s' point times must increase strictly" % parameter)
		previous_time = point.time
	return errors

func _apply_operation(base: float, value: float) -> float:
	match operation:
		Operation.MULTIPLY:
			return base * value
		Operation.ADD:
			return base + value
		Operation.SET:
			return value
	return base
