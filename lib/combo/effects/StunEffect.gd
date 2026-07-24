class_name StunEffect
extends ComboEffect

## 施加硬直效果。
## 将 ctx.stun_duration 设置为指定时长。
## 在 _on_hit() 执行（target 已填充）。
##
## 硬直语义：
##   - 目标无法输入任何操作
##   - 目标当前攻击流程被强制中断（进入 STUNNED 状态）
##   - 物理照常运行（重力、击退冲量仍然生效）

@export var duration: float = 0.3

func apply(ctx: HitContext) -> void:
	if ctx.target == null:
		return  # 仅在命中时生效
	ctx.stun_duration = duration
