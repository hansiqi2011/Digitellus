class_name PreviousAttackHitGuard
extends ComboGuard

func is_satisfied(runtime: ComboRuntime, _event: ComboEvent) -> bool:
	var result := runtime.get_latest_attack_result()
	return result != null and result.hit_any
