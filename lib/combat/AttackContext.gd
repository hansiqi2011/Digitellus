class_name AttackContext
extends RefCounted

## 一次攻击从启动到结束共享的运行时上下文。
var attacker: Entity = null
var weapon: Weapon = null
var source_mode: AttackMode = null
var mode: ResolvedAttackMode = null
var source_state_id: StringName = &""
var attack_id: StringName = &""
var direction: StringName = &""
var combo_index: int = 0
var charge_result: ChargeResult = null

## 进入 SWING 时采样一次，在本次 SWING 内冻结。
var captured_velocity: Vector2 = Vector2.ZERO

var attack_modifiers: Array[AttackModifier] = []
var hit_modifiers: Array[HitModifier] = []
var hit_effects: Array[HitEffect] = []

var hit_any: bool = false
var parried_any: bool = false
