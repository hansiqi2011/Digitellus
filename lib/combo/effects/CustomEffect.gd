class_name CustomEffect
extends ComboEffect

## GDScript 定制效果。
## 子类 override apply() 实现任意自定义逻辑。
##
## 用法：
##   在编辑器中创建 CustomEffect 子类脚本，
##   override apply(ctx: HitContext) -> void，
##   在函数体内修改 ctx 的可写字段，或调用
##   ctx.attacker / ctx.target 上的任意方法。
##
## 注意：apply() 在两个时机可能被调用：
##   1. _on_swing_start()：target = null，勿访问 ctx.target
##   2. _on_hit()：target 已填充，可安全访问
##
## 示例（子类）：
##   func apply(ctx: HitContext) -> void:
##       if ctx.target == null: return
##       # 命中时回复攻击者 5 点 HP
##       ctx.attacker.hp = mini(ctx.attacker.hp + 5, ctx.attacker.MAX_HP)

func apply(_ctx: HitContext) -> void:
	pass  # 子类必须 override
