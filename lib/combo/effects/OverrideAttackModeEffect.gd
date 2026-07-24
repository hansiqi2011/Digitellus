class_name OverrideAttackModeEffect
extends ComboEffect

## 覆盖默认激活的 AttackMode。
## 在 _on_swing_start() 执行，替换由 AttackIdCondition 隐式决定的默认 AttackMode。
##
## 使用场景：同一个攻击键触发，但需要使用非默认的 AttackMode 参数。
## 例：K（下劈）连招第三招使用强化版下劈（slash_down_heavy）。

## 要激活的 AttackMode 名（对应 Weapon.attacks 字典的 key）。
@export var attack_mode_id: String = ""

func apply(ctx: HitContext) -> void:
	if attack_mode_id == "":
		return
	if ctx.attacker == null:
		return
	var mode := ctx.attacker.get_attack_mode_resource(attack_mode_id)
	if mode == null:
		push_warning("OverrideAttackModeEffect: attack mode '%s' not registered." % attack_mode_id)
		return
	ctx.attacker.set_attack_mode(attack_mode_id)
	ctx.attack_mode = mode
