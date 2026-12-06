class_name HitContext
extends RefCounted

## 单个目标独享的命中计算上下文。
var attack: AttackContext = null
var attacker: Entity = null
var target: Entity = null
var base_damage: int = 0
var final_damage: int = 0
var knockback: KnockbackData = null
var stun_duration: float = 0.0
var is_cancelled: bool = false

static func from_attack(attack_context: AttackContext, hit_target: Entity) -> HitContext:
	assert(attack_context != null and attack_context.mode != null)
	var context := HitContext.new()
	context.attack = attack_context
	context.attacker = attack_context.attacker
	context.target = hit_target
	context.base_damage = attack_context.mode.damage
	context.final_damage = context.base_damage
	context.knockback = attack_context.mode.knockback.copy() if attack_context.mode.knockback != null else null
	return context
