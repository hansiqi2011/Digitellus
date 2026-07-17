class_name MovementBehaviorBase
extends AIBehavior

## 移动行为包抽象基类（Node，第二层）。
## 所有具体移动行为包继承此类。
##
## 核心职责：
##   - 持有 states 字典（状态名 → AIState Resource）
##   - 持有 transitions 数组（AITransition Resource 列表）
##   - 每帧调用 _evaluate_transitions() 统一驱动状态切换
##   - 子类通过 _on_enter_state() 处理进入特定状态的副作用
##
## 调用约定：
##   宿主在 _ready() 后调用 setup(target_node, origin_x)，
##   工厂在构建时写入 states 和 transitions。

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 状态切换完成后通知宿主。
signal mode_changed(new_mode: String)

# ══════════════════════════════════════════════════════════════
# 运行时数据（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 状态注册表：状态名 → AIState Resource。
var states: Dictionary = {}

## 转换规则列表，按顺序评估，首个触发者生效。
var transitions: Array[AITransition] = []

## 初始状态名，由子类或工厂设置。
var initial_state: String = ""

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _current_state_name: String = ""
var _current_state: AIState = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	if initial_state != "":
		_switch_to(initial_state)

# ══════════════════════════════════════════════════════════════
# 接口方法（虚方法，子类可 override）
# ══════════════════════════════════════════════════════════════

## 注入追击目标和初始坐标，同时将引用传播给所有 transitions 和 states。
func setup(target_node: Node2D, origin_x: float) -> void:
	for t in transitions:
		t.init(target_node)
	_on_setup(target_node, origin_x)

## 子类 override：处理 setup 时需要注入到具体 state 的参数（如 origin_x、target）。
func _on_setup(_target_node: Node2D, _origin_x: float) -> void:
	pass

## 返回当前激活状态名。
func get_current_behavior_name() -> String:
	return _current_state_name

## 每帧由宿主调用，评估转换并返回移动方向。
func get_dir(host_position: Vector2) -> float:
	_evaluate_transitions(host_position, get_physics_process_delta_time())
	if _current_state == null:
		return 0.0
	return _current_state.get_dir(host_position)

## Debug 绘制：
##   1. 绘制所有激活 transition 的条件图形
##   2. 绘制当前激活状态的 draw_debug()
##   3. 子类通过 _draw_extra_debug() 叠加额外图形（如追击箭头）
func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	for t in transitions:
		t.draw_debug(canvas, host_position, _current_state_name)
	if _current_state != null:
		_current_state.draw_debug(canvas, host_position)
	_draw_extra_debug(canvas, host_position)

## 子类 override：叠加当前状态 draw_debug() 之外的额外图形。
## 默认空实现，不需要额外绘制的行为包无需 override。
func _draw_extra_debug(_canvas: CanvasItem, _host_position: Vector2) -> void:
	pass

# ══════════════════════════════════════════════════════════════
# 被击通知（由 enemy.gd 的 hit_received 信号触发）
# ══════════════════════════════════════════════════════════════

## 遍历所有 HitTransition，调用 notify_hit()。
func on_hit_received() -> void:
	for t in transitions:
		if t is HitTransition:
			(t as HitTransition).notify_hit()

# ══════════════════════════════════════════════════════════════
# 状态机核心
# ══════════════════════════════════════════════════════════════

## 遍历 transitions，首个触发者执行切换。
func _evaluate_transitions(host_position: Vector2, delta: float) -> void:
	for t in transitions:
		var next := t.evaluate(host_position, _current_state_name, delta)
		if next != "":
			_switch_to(next)
			return

func _switch_to(state_name: String) -> void:
	if _current_state_name == state_name:
		return
	# 重置离开状态时相关 transition 的计时器
	for t in transitions:
		if t.from_state == _current_state_name:
			t.reset()
	_current_state_name = state_name
	_current_state = states.get(state_name, null)
	if _current_state == null and state_name != "":
		push_warning("%s: _switch_to('%s') — state not found in states dict." % [name, state_name])
	_on_enter_state(state_name)
	mode_changed.emit(state_name)

## 子类 override：进入新状态时的副作用（如恢复朝向、更新目标等）。
func _on_enter_state(_state_name: String) -> void:
	pass
