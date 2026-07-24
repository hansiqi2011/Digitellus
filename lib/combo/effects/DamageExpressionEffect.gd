class_name DamageExpressionEffect
extends ComboEffect

## 通过 GDScript 表达式计算最终伤害。
## 表达式在 HitContext 的语境中执行，结果写入 ctx.final_damage。
## 在 _on_hit() 执行（target 已填充）。
##
## 可用变量：
##   this          → ctx.attacker（玩家角色）
##   target        → ctx.target（被攻击者）
##   damage        → ctx.base_damage（基础伤害）
##   final_damage  → ctx.final_damage（当前最终伤害，含前序效果修改）
##   combo_index   → ctx.combo_index（连招序号，0起计）
##   velocity      → ctx.attacker.velocity（攻击者速度）
##
## 示例：
##   "damage * 2"                              ← 双倍伤害
##   "damage * (1.0 + combo_index * 0.2)"      ← 每多一招加20%
##   "damage * 2 if target.hp < 30 else damage" ← 目标低血量时双倍

@export_multiline var expression: String = ""

func apply(ctx: HitContext) -> void:
	if ctx.target == null:
		return  # 仅在命中时生效
	if expression.strip_edges() == "":
		return

	var expr := Expression.new()
	var var_names := ["this", "target", "damage", "final_damage", "combo_index", "velocity"]
	var err := expr.parse(expression, var_names)
	if err != OK:
		push_warning("DamageExpressionEffect: parse error in '%s': %s" % [expression, expr.get_error_text()])
		return

	var var_values: Array = [
		ctx.attacker,
		ctx.target,
		ctx.base_damage,
		ctx.final_damage,
		ctx.combo_index,
		ctx.attacker.velocity if ctx.attacker != null else Vector2.ZERO
	]
	var result = expr.execute(var_values, ctx.attacker)
	if expr.has_execute_failed():
		push_warning("DamageExpressionEffect: execute failed for '%s': %s" % [expression, expr.get_error_text()])
		return

	ctx.final_damage = int(result)
