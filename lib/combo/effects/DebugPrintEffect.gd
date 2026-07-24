class_name DebugPrintEffect
extends ComboEffect

## Debug 输出效果。
## 在连招节点被激活时打印一条自定义消息到控制台。
## 消息中可使用以下占位符（运行时替换）：
##   {attacker}     → 攻击者节点名
##   {target}       → 目标节点名（无目标时显示 "none"）
##   {damage}       → base_damage
##   {final_damage} → final_damage（前序效果修改后）
##   {combo_index}  → 连招序号（0起计）
##   {attack_id}    → 当前攻击姿势 id

@export var message: String = "[Combo] {attacker} → {target} | {attack_id} | dmg {final_damage} | index {combo_index}"

func apply(ctx: HitContext) -> void:
	var msg := message
	msg = msg.replace("{attacker}",     ctx.attacker.name if ctx.attacker != null else "none")
	msg = msg.replace("{target}",       ctx.target.name  if ctx.target   != null else "none")
	msg = msg.replace("{damage}",       str(ctx.base_damage))
	msg = msg.replace("{final_damage}", str(ctx.final_damage))
	msg = msg.replace("{combo_index}",  str(ctx.combo_index))
	msg = msg.replace("{attack_id}",    str(ctx.attack_id))
	print(msg)
