class_name ComboEffect
extends Resource

## 连招节点效果基类。
## 子类 override apply() 修改 HitContext 中的可写字段。
## 只负责执行效果，不进行任何条件判断。
##
## 使用方式：
##   ComboNode.effects: Array[ComboEffect]
##   按数组顺序全部执行，无短路。
##   apply() 在两个时机被调用：
##     1. _on_swing_start()：攻击开始前（target = null）
##     2. _on_hit()：命中目标后（target 已填充）

func apply(_ctx: HitContext) -> void:
	pass
