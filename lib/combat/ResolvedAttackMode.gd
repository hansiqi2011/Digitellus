class_name ResolvedAttackMode
extends RefCounted

## 一次攻击独享的参数快照。不得写回共享 AttackMode Resource。
var damage: int = 10
var attack_range: float = 40.0
var cooldown: float = 0.5
var windup: float = 0.0
var swing: float = 0.1
var angle: float = PI
var parried_duration: float = 0.8
var knockback: KnockbackData = null

static func from_mode(mode: AttackMode) -> ResolvedAttackMode:
	assert(mode != null)
	var resolved := ResolvedAttackMode.new()
	resolved.damage = mode.damage
	resolved.attack_range = mode.attack_range
	resolved.cooldown = mode.cooldown
	resolved.windup = mode.windup
	resolved.swing = mode.swing
	resolved.angle = mode.angle
	resolved.parried_duration = mode.parried_duration
	resolved.knockback = mode.knockback.copy() if mode.knockback != null else null
	return resolved
