class_name AITransition
extends Resource

## 状态转换条件基类（Resource）。
##
## 每个实例描述一条转换规则：
##   from_phase → to_phase，当 should_trigger() 返回 true 时激活。
##
## 子类实现具体条件（距离、被击、到达等），
## AIBehavior 统一持有 Array[AITransition]，每帧遍历，无需内联转换逻辑。
##
## 调用约定：
##   AIBehavior 在 setup() 后调用 init(target_node)，注入目标引用。
##   AIBehavior 在每帧调用 evaluate(host_position, current_phase, delta) → to_phase or ""。

# ══════════════════════════════════════════════════════════════
# 转换描述
# ══════════════════════════════════════════════════════════════

## 触发此转换所需的当前 Phase 名（空字符串 = 任意 Phase 均可触发）。
@export var from_phase: String = ""

## 触发成功后切换至的目标 Phase 名。
@export var to_phase: String = ""

# ══════════════════════════════════════════════════════════════
# 运行时引用（由行为包在 setup 后注入）
# ══════════════════════════════════════════════════════════════

## 追击目标节点引用，部分条件（如距离）需要此引用。
var target: Node2D = null

# ══════════════════════════════════════════════════════════════
# 接口
# ══════════════════════════════════════════════════════════════

## 注入运行时引用。子类 override 以接收额外参数。
func init(target_node: Node2D) -> void:
	target = target_node

## 核心条件判断。
## current_phase：当前激活 Phase 名。
## host_position：宿主世界坐标。
## delta：物理帧时长（供计时类条件使用）。
## 返回切换目标 Phase 名；若不触发则返回空字符串。
func evaluate(host_position: Vector2, current_phase: String, delta: float) -> String:
	if from_phase != "" and current_phase != from_phase:
		return ""
	if should_trigger(host_position, delta):
		return to_phase
	return ""

## 子类实现：返回本帧条件是否满足（不含 from_phase 校验，由基类处理）。
func should_trigger(_host_position: Vector2, _delta: float) -> bool:
	return false

## 子类实现：具体绘制逻辑（from_phase 校验已由基类完成）。
func _draw_debug(_canvas: CanvasItem, _host_position: Vector2) -> void:
	pass

## 重置内部计时器等运行时状态（切换离开 from_phase 时由行为包调用）。
func reset() -> void:
	pass

## Debug 绘制。仅在 current_phase == from_phase（或 from_phase 为空）时绘制，
## 避免非激活转换干扰画面。由 AIBehavior.draw_debug() 统一调用。
func draw_debug(canvas: CanvasItem, host_position: Vector2, current_phase: String) -> void:
	if from_phase != "" and current_phase != from_phase:
		return
	_draw_debug(canvas, host_position)
