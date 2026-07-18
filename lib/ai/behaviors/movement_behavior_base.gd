class_name MovementBehaviorBase
extends AIBehavior

## 移动行为包抽象基类（Node，第二层）。
##
## 在自己的 _physics_process 中：
##   1. 评估 transitions，切换当前状态
##   2. 从当前状态读取 dir，累加写入 _entity.dir
##   3. 根据 dir 更新 _entity.facing_right
##
## 时序：physics_process_priority = 0（默认），
##      Entity.physics_process_priority = 1，
##      确保本类先于 Entity 执行，Entity 读到的 dir 是本帧最新值。

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 状态切换完成后通知宿主（用于更新 ai_mode、切换移动模式等）。
signal mode_changed(new_mode: String)

# ══════════════════════════════════════════════════════════════
# 运行时数据（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 状态注册表：状态名 → AIState Resource。
var states: Dictionary = {}

## 转换规则列表，按顺序评估，首个触发者生效。
var transitions: Array[AITransition] = []

## 初始状态名，由子类设置。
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

## 由 Enemy._physics_process() 在物理积分前显式调用，确保时序正确。
func tick_physics(delta: float) -> void:
	if _entity == null:
		return
	var pos := _entity.global_position
	_evaluate_transitions(pos, delta)
	if _current_state == null:
		return
	var d := _current_state.get_dir(pos)
	# 累加语义：多个 behavior 可叠加 dir（约定职责不重叠时等同于直接赋值）
	_entity.dir += d
	# 更新朝向
	if d > 0.0:
		_entity.facing_right = true
	elif d < 0.0:
		_entity.facing_right = false

# ══════════════════════════════════════════════════════════════
# setup
# ══════════════════════════════════════════════════════════════

## 子类 override：注入 target_node、origin_x 等到具体 state/transition。
func _on_setup(cfg: Dictionary) -> void:
	var target_node: Node2D = cfg.get("target_node", null)
	var origin_x: float    = cfg.get("origin_x",    0.0)
	for t in transitions:
		t.init(target_node)
	_on_movement_setup(target_node, origin_x)
	# 初始状态的 attack_mode_id 在此同步，弥补 _ready() 时 _entity 为 null 的问题
	if _entity != null and _current_state != null:
		_entity.set_attack_mode(_current_state.attack_mode_id)

## 子类 override：行为包专属的注入逻辑。
func _on_movement_setup(_target_node: Node2D, _origin_x: float) -> void:
	pass

## 返回当前激活状态名（供 HUD 等外部读取）。
func get_current_behavior_name() -> String:
	return _current_state_name

# ══════════════════════════════════════════════════════════════
# 被击通知（由 enemy.gd 的 hit_received 信号触发）
# ══════════════════════════════════════════════════════════════

func on_hit_received() -> void:
	for t in transitions:
		if t is HitTransition:
			(t as HitTransition).notify_hit()

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	for t in transitions:
		t.draw_debug(canvas, host_position, _current_state_name)
	if _current_state != null:
		_current_state.draw_debug(canvas, host_position)

# ══════════════════════════════════════════════════════════════
# 状态机核心
# ══════════════════════════════════════════════════════════════

func _evaluate_transitions(host_position: Vector2, delta: float) -> void:
	for t in transitions:
		var next := t.evaluate(host_position, _current_state_name, delta)
		if next != "":
			_switch_to(next)
			return

func _switch_to(state_name: String) -> void:
	if _current_state_name == state_name:
		return
	for t in transitions:
		if t.from_state == _current_state_name:
			t.reset()
	_current_state_name = state_name
	_current_state = states.get(state_name, null)
	if _current_state == null and state_name != "":
		push_warning("%s: _switch_to('%s') — state not found." % [name, state_name])
	# 将新状态的 attack_mode_id 同步到 entity，由 entity.try_attack() 统一检查
	if _entity != null and _current_state != null:
		_entity.set_attack_mode(_current_state.attack_mode_id)
	_on_enter_state(state_name)
	mode_changed.emit(state_name)

## 子类 override：进入新状态时的副作用。
func _on_enter_state(_state_name: String) -> void:
	pass
