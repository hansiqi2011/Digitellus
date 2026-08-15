class_name MeleeAttackState
extends AIState

## 近战攻击行为（Resource）。
## 每帧检测目标是否在攻击范围内，在范围内则调用 entity.try_attack()。
## 冷却和允许攻击检查已统一移至 Entity.try_attack()，
## 此类仅负责"范围判定 + 触发"。

func get_own_schema() -> Dictionary:
	return {
		"attack_range": { "type": "float", "default": 80.0 },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 攻击触发距离（px）。
@export var attack_range: float = 80.0

## 攻击目标节点，由 AIBehavior 在 setup() 中推送。
var target: Node2D = null

# ══════════════════════════════════════════════════════════════
# AIState 接口
# ══════════════════════════════════════════════════════════════

func tick(_delta: float, entity: Entity) -> void:
	if target == null:
		return
	if entity.global_position.distance_to(target.global_position) <= attack_range:
		entity.try_attack()
