class_name IdleChaseBehavior
extends MovementBehaviorBase

## 待机-追击移动行为包（Node，第二层）。
## 默认状态：待机（IdleState）。
## 玩家进入 trigger_range 时切换至追击（ChaseState），
## 超出 disengage_range 时切回待机。
## 状态名："idle" ↔ "chase"

# ══════════════════════════════════════════════════════════════
# 运行时配置（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 待机决策器，由工厂注入。
var idle_state: IdleState

## 追击决策器，由工厂注入。
var chase_state: ChaseState

## 触发追击的距离阈值（px）。
var trigger_range: float = 200.0

## 放弃追击的距离阈值（px）。
var disengage_range: float = 350.0

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var target: Node2D = null
var _current_mode: String = "idle"
var _current_state: AIState

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_current_state = idle_state

# ══════════════════════════════════════════════════════════════
# 接口实现（override MovementBehaviorBase）
# ══════════════════════════════════════════════════════════════

func setup(target_node: Node2D, _origin_x: float) -> void:
	target = target_node
	# IdleState 不需要 origin_x，ChaseState 需要目标引用
	if chase_state != null:
		chase_state.target = target_node

func get_current_behavior_name() -> String:
	return _current_mode

func get_dir(host_position: Vector2) -> float:
	_check_switch(host_position)
	if _current_state == null:
		return 0.0
	return _current_state.get_dir(host_position)

func draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	# 待机标记由 IdleState 负责绘制
	if idle_state != null:
		idle_state.draw_debug(canvas, _host_position)
	# 视线范围圆由 ChaseState 负责绘制
	if chase_state != null:
		chase_state.draw_debug_with_range(canvas, trigger_range)

# ══════════════════════════════════════════════════════════════
# 状态机
# ══════════════════════════════════════════════════════════════

func _check_switch(host_position: Vector2) -> void:
	if target == null:
		return
	var dist: float = host_position.distance_to(target.global_position)
	if _current_mode == "idle" and dist < trigger_range:
		_switch_to("chase")
	elif _current_mode == "chase" and dist > disengage_range:
		_switch_to("idle")

func _switch_to(mode: String) -> void:
	if _current_mode == mode:
		return
	_current_mode = mode
	match mode:
		"idle":
			_current_state = idle_state
		"chase":
			_current_state = chase_state
	mode_changed.emit(mode)
