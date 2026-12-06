class_name HitResult
extends RefCounted

## 命中提交后的只读约定数据。
var attack: AttackContext = null
var attacker: Entity = null
var target: Entity = null
var damage_dealt: int = 0
var killed: bool = false
var knockback_applied: bool = false
var stun_applied: bool = false
