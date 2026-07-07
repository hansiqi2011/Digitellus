class_name GuardChaseBehavior
extends MovementBehaviorBase

## 守卫-追击移动行为包（Node，第二层）。
##
## 四状态机：
##   guard  → （被攻击） → chase
##   chase  → （目标脱离范围并持续 disengage_delay 秒） → return
##   return → （抵达守卫点） → guard
##
## 触发 chase 的条件：宿主接收到 on_hit_received 信号（被攻击），而非距离检测。
## 返回 guard 的条件：目标超出 disengage_range 后持续 disengage_delay 秒。

# ══════════════════════════════════════════════════════════════
# 运行时配置（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 守卫决策器，由工厂注入。
var guard_state: GuardState

## 追击决策器，由工厂注入。
var chase_state: ChaseState

## 返回决策器，由工厂注入。
var return_state: ReturnState

## 放弃追击的距离阈值（px）：目标超出此距离开始计时。
var disengage_range: float = 400.0

## 目标脱离后需持续的时间（s）才切换至 return 状态。
var disengage_delay: float = 2.0

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var target: Node2D = null
var _current_mode: String = "guard"
var _current_state: AIState

# 目标超出 disengage_range 后的持续计时（s）
var _disengage_timer: float = 0.0

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_current_state = guard_state
	# 监听 return_state 的抵达信号
	if return_state != null:
		return_state.arrived_at_guard_point.connect(_on_arrived_at_guard_point)

# ══════════════════════════════════════════════════════════════
# 接口实现（override MovementBehaviorBase）
# ══════════════════════════════════════════════════════════════

## setup：注入目标引用和守卫点坐标。
## guard_origin_x 同时写入 GuardState（用于朝向恢复）和 ReturnState（用于导航）。
func setup(target_node: Node2D, origin_x: float) -> void:
	target = target_node
	if chase_state != null:
		chase_state.target = target_node
	if return_state != null:
		return_state.guard_origin_x = origin_x

func get_current_behavior_name() -> String:
	return _current_mode

func get_dir(host_position: Vector2) -> float:
	_update_chase_disengage(host_position)
	if _current_state == null:
		return 0.0
	return _current_state.get_dir(host_position)

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	# 当前决策器绘制自身图形
	if _current_state != null:
		_current_state.draw_debug(canvas, host_position)
	# chase 状态额外绘制视线范围圆（脱离范围）
	if _current_mode == "chase" and chase_state != null:
		chase_state.draw_debug_with_range(canvas, disengage_range)

# ══════════════════════════════════════════════════════════════
# 状态机
# ══════════════════════════════════════════════════════════════

## 每帧由 get_dir 调用：在 chase 状态下检测目标是否持续超出脱离范围。
func _update_chase_disengage(host_position: Vector2) -> void:
	if _current_mode != "chase" or target == null:
		_disengage_timer = 0.0
		return

	var dist := host_position.distance_to(target.global_position)
	if dist > disengage_range:
		_disengage_timer += get_process_delta_time()
		if _disengage_timer >= disengage_delay:
			_disengage_timer = 0.0
			_switch_to("return")
	else:
		_disengage_timer = 0.0

## 被攻击时由 enemy.gd 调用，触发 chase。
func on_hit_received() -> void:
	if _current_mode != "guard":
		return
	_switch_to("chase")

## ReturnState 抵达守卫点信号回调。
func _on_arrived_at_guard_point() -> void:
	_switch_to("guard")

func _switch_to(mode: String) -> void:
	if _current_mode == mode:
		return
	_current_mode = mode
	match mode:
		"guard":
			_current_state = guard_state
			# 恢复守卫朝向
			var host := get_parent() as Entity
			if host != null and guard_state != null:
				guard_state.apply_facing(host)
		"chase":
			_current_state = chase_state
		"return":
			_current_state = return_state
	mode_changed.emit(mode)
