class_name MeleeAttackState
extends AIState

## 近战攻击距离检测器（Resource）。
## 冷却和允许攻击检查已统一移至 Entity.try_attack()，
## 此类仅负责判断目标是否在攻击范围内。

## 攻击触发距离（px）。
@export var attack_range: float = 80.0

## 攻击目标节点，由 AttackBehavior 在 setup() 中推送。
var target: Node2D = null

## 返回目标是否在攻击范围内。
func is_in_range(host_position: Vector2) -> bool:
	if target == null:
		return false
	return host_position.distance_to(target.global_position) <= attack_range
