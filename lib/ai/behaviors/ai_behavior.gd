class_name AIBehavior
extends Node

## AI 行为包基类 —— 通用有限状态机（Phase 图）。
##
## 架构：
##   behavior 是一个有向图，节点为 Phase，边为 AITransition。
##   每个 Phase 携带 movement_mode_id、attack_mode_id 和并行执行的 states[]。
##   切换 Phase 时自动写入 Entity 的 mode 字段，无需外部感知。
##
## Enemy/NPC 对所有 behavior 一视同仁，只调 setup_behavior() 和 tick_physics()。
##
## 子类（如 PatrolChaseBehavior）是高频预设的快捷方式：
##   工厂读到 type 字段时查注册表复用子类；无 type 时从零装配 AIBehavior.new()。

# ══════════════════════════════════════════════════════════════
# 数据（由工厂灌装）
# ══════════════════════════════════════════════════════════════

## Phase 注册表：{ phase_name: Phase }
var phases: Dictionary = {}

## Transition 列表，按顺序评估，首个触发者生效。
var transitions: Array[AITransition] = []

## 初始 Phase 名，由子类或工厂设置。
var initial_phase: String = ""

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _entity: Entity = null
var _current_phase_name: String = ""
var _current_phase: Phase = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	if initial_phase != "":
		_switch_to(initial_phase)

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 由 Enemy/NPC 在 _ready() 后调用，注入宿主引用和运行时配置。
func setup_behavior(entity: Entity, cfg: Dictionary) -> void:
	_entity = entity
	_on_setup(cfg)
	# 补偿初始 Phase 在 _entity 为 null 时未能写入 mode 的情况
	if _current_phase != null:
		_apply_phase_modes(_current_phase)

## 由 Enemy/NPC._physics_process() 在物理积分前显式调用。
func tick_physics(delta: float) -> void:
	if _entity == null or _current_phase == null:
		return
	# 硬直期间：暂停所有 AI 行为（不移动、不攻击）
	if _entity._stun_timer > 0.0:
		return
	# 1. 评估 transitions
	_evaluate_transitions(delta)
	# 2. 并行执行当前 Phase 的所有 states（无条件）
	for state in _current_phase.states:
		state.tick(delta, _entity)

## 返回当前 Phase 名（供外部 HUD 等读取）。
func get_current_phase_name() -> String:
	return _current_phase_name

## 强制切换到指定 Phase（供存档系统读档时还原 AI 状态）。
func restore_phase(phase_name: String) -> void:
	if phase_name != "":
		_switch_to(phase_name)

## 子类 override：处理 setup 时专属注入逻辑（如向 states 注入 target）。
func _on_setup(_cfg: Dictionary) -> void:
	pass

## 子类 override：进入新 Phase 时的额外副作用（如恢复守卫朝向）。
func _on_enter_phase(_phase_name: String) -> void:
	pass

# ══════════════════════════════════════════════════════════════
# 被击通知（由 Enemy hit_received 信号转发）
# ══════════════════════════════════════════════════════════════

## 遍历所有 HitTransition，置位触发标志。
func on_hit_received() -> void:
	for t in transitions:
		if t is HitTransition:
			(t as HitTransition).notify_hit()

# ══════════════════════════════════════════════════════════════
# FSM 核心
# ══════════════════════════════════════════════════════════════

func _evaluate_transitions(delta: float) -> void:
	var host_pos := _entity.global_position if _entity else Vector2.ZERO
	for t in transitions:
		var next := t.evaluate(host_pos, _current_phase_name, delta)
		if next != "":
			_switch_to(next)
			return

func _switch_to(phase_name: String) -> void:
	if _current_phase_name == phase_name:
		return
	# 重置离开 Phase 相关 transition 的计时器
	for t in transitions:
		if t.from_phase == _current_phase_name:
			t.reset()
	_current_phase_name = phase_name
	_current_phase = phases.get(phase_name, null)
	if _current_phase == null and phase_name != "":
		push_warning("%s: _switch_to('%s') — phase not found." % [name, phase_name])
		return
	if _entity != null and _current_phase != null:
		_apply_phase_modes(_current_phase)
	_on_enter_phase(phase_name)

func _apply_phase_modes(phase: Phase) -> void:
	# movement_mode_id：空字符串 = 不切换
	if phase.movement_mode_id != "":
		_entity.set_movement_mode(phase.movement_mode_id)
	# attack_mode_id：空字符串 = 不切换；其他值 = 切换到对应 AttackMode（更新攻击参数）
	if phase.attack_mode_id != "":
		_entity.set_attack_mode(phase.attack_mode_id)
