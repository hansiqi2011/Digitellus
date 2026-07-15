class_name AITransition
extends Resource

## 状态转换条件基类（Resource）。
##
## 每个实例描述一条转换规则：
##   from_state → to_state，当 should_trigger() 返回 true 时激活。
##
## 子类实现具体条件（距离、被击、到达等），
## 行为包统一持有 Array[AITransition]，每帧遍历，无需内联转换逻辑。
##
## 调用约定：
##   行为包在 setup() 后调用 init(target_node)，注入目标引用。
##   行为包在每帧调用 evaluate(host_position, current_state, delta) → to_state or ""。

# ══════════════════════════════════════════════════════════════
# 转换描述
# ══════════════════════════════════════════════════════════════

## 触发此转换所需的当前状态名（空字符串 = 任意状态均可触发）。
@export var from_state: String = ""

## 触发成功后切换至的目标状态名。
@export var to_state: String = ""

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
## current_state：当前激活状态名。
## host_position：宿主世界坐标。
## delta：物理帧时长（供计时类条件使用）。
## 返回切换目标状态名；若不触发则返回空字符串。
func evaluate(host_position: Vector2, current_state: String, delta: float) -> String:
	if from_state != "" and current_state != from_state:
		return ""
	if should_trigger(host_position, delta):
		return to_state
	return ""

## 子类实现：返回本帧条件是否满足（不含 from_state 校验，由基类处理）。
func should_trigger(_host_position: Vector2, _delta: float) -> bool:
	return false

## 子类实现：具体绘制逻辑（from_state 校验已由基类完成）。
func _draw_debug(_canvas: CanvasItem, _host_position: Vector2) -> void:
	pass

## 重置内部计时器等运行时状态（切换离开 from_state 时由行为包调用）。
func reset() -> void:
	pass

## Debug 绘制。仅在 current_state == from_state（或 from_state 为空）时绘制，
## 避免非激活转换干扰画面。由 MovementBehaviorBase.draw_debug() 统一调用。
func draw_debug(canvas: CanvasItem, host_position: Vector2, current_state: String) -> void:
	if from_state != "" and current_state != from_state:
		return
	_draw_debug(canvas, host_position)
