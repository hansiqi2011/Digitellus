class_name DamageExpressionModifier
extends HitModifier

## 纯计算表达式；不暴露 Entity 对象或副作用入口。
@export_multiline var expression: String = ""

var _compiled: Expression = null
var _compiled_source: String = ""

func apply(context: HitContext) -> void:
	if context == null or expression.strip_edges() == "":
		return
	if not _ensure_compiled():
		return
	var attack := context.attack
	var target_hp := context.target.hp if context.target != null else 0
	var target_max_hp := context.target.MAX_HP if context.target != null else 0
	var values: Array = [
		context.base_damage,
		context.final_damage,
		attack.combo_index,
		attack.captured_velocity,
		target_hp,
		target_max_hp,
		attack.charge_result.ratio if attack.charge_result != null else 0.0,
	]
	var result = _compiled.execute(values, null)
	if _compiled.has_execute_failed():
		push_error("DamageExpressionModifier execute failed: %s" % _compiled.get_error_text())
		return
	context.final_damage = roundi(float(result))

func _ensure_compiled() -> bool:
	if _compiled != null and _compiled_source == expression:
		return true
	var compiled := Expression.new()
	var names := ["base_value", "current_value", "combo_index", "attack_velocity", "target_hp", "target_max_hp", "charge_ratio"]
	var error := compiled.parse(expression, names)
	if error != OK:
		push_error("DamageExpressionModifier parse failed for '%s': %s" % [expression, compiled.get_error_text()])
		_compiled = null
		_compiled_source = ""
		return false
	_compiled = compiled
	_compiled_source = expression
	return true
