class_name HitContext
extends RefCounted

## 一次攻击命中的完整上下文。
##
## 在 Player._on_hit() 中构建，经过 ComboEffect.apply() 修改后，
## 由 Player._on_hit() 统一执行所有效果。
##
## 只读字段：供 ComboCondition.is_met() 和 ComboEffect.apply() 读取，不应被修改。
## 可写字段：ComboEffect.apply() 可以修改这些字段来改变命中结果。

# ══════════════════════════════════════════════════════════════
# 只读输入
# ══════════════════════════════════════════════════════════════

## 攻击者（玩家角色）。
var attacker: Entity = null

## 被攻击者。null = 攻击前上下文（用于 _on_swing_start）。
var target: Entity = null

## 本次攻击使用的 AttackMode（命中时已激活的模式）。
var attack_mode: AttackMode = null

## 当前连招节点。null = 普通攻击（未走连招树）。
var combo_node: ComboNode = null

## 连招序号（0 = 第一招）。普通攻击时为 0。
var combo_index: int = 0

## AttackMode.damage（未经任何修改的基础伤害）。
var base_damage: int = 0

## 本 SWING 是否命中了至少一个目标（供 OnHitCondition 读取）。
var hit_this_swing: bool = false

## 本 SWING 是否触发了格挡（供 OnParryCondition 读取）。
var parried_this_swing: bool = false

## 当前 WASD 方向字符串（供 DirectionCondition 读取）。
var direction: String = ""

## 玩家按下的攻击键对应的姿势 id（供 AttackIdCondition 读取）。
var attack_id: String = ""

# ══════════════════════════════════════════════════════════════
# 可写输出（ComboEffect.apply() 修改，Player._on_hit() 执行）
# ══════════════════════════════════════════════════════════════

## 最终伤害值。初始值 = base_damage，ComboEffect 可修改。
var final_damage: int = 0

## 击退效果。null = 使用 AttackMode 的默认 knockback。
var knockback: KnockbackData = null

## 硬直时长（s）。0 = 不硬直。
var stun_duration: float = 0.0

## 是否跳过下一招的 WINDUP。由 CancelWindupEffect 置 true。
var cancel_windup: bool = false

## 是否取消本次命中（不造成伤害、不击退、不硬直）。
## CustomEffect 可置 true 实现"特定条件才触发"的效果。
var is_cancelled: bool = false
