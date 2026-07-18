## AIEntityFactory
## 解析 JSON 中的 "ai" 字段，动态创建行为包（AIBehavior Node）并挂载到 Entity。
##
## 新架构：behavior 主控模式，取消 movement/attack 的硬编码区分。
## JSON 格式：
##   "ai": {
##     "behaviors": [
##       { "type": "patrol_chase", "states": {...}, "transitions": [...] },
##       { "type": "melee_attack", "states": {...} }
##     ]
##   }

extends RefCounted

# ══════════════════════════════════════════════════════════════
# 统一注册表
# ══════════════════════════════════════════════════════════════

const _BEHAVIOR_REGISTRY: Dictionary = {
	"patrol_chase": preload("res://lib/ai/behaviors/patrol_chase_behavior.gd"),
	"idle_chase":   preload("res://lib/ai/behaviors/idle_chase_behavior.gd"),
	"guard_chase":  preload("res://lib/ai/behaviors/guard_chase_behavior.gd"),
	"melee_attack": preload("res://lib/ai/behaviors/attack_behavior.gd"),
}

const _STATE_REGISTRY: Dictionary = {
	"patrol":  preload("res://lib/ai/states/patrol_state.gd"),
	"idle":    preload("res://lib/ai/states/idle_state.gd"),
	"guard":   preload("res://lib/ai/states/guard_state.gd"),
	"chase":   preload("res://lib/ai/states/chase_state.gd"),
	"move_to": preload("res://lib/ai/states/move_to_state.gd"),
	"melee":   preload("res://lib/ai/states/melee_attack_state.gd"),
}

const _TRANSITION_REGISTRY: Dictionary = {
	"distance": preload("res://lib/ai/transitions/distance_transition.gd"),
	"hit":      preload("res://lib/ai/transitions/hit_transition.gd"),
	"arrived":  preload("res://lib/ai/transitions/arrived_transition.gd"),
}

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

static func build_ai(entity: Node, data: Dictionary) -> void:
	var ai_data: Dictionary = data.get("ai", {})
	if ai_data.is_empty():
		return
	for b_cfg in ai_data.get("behaviors", []):
		var behavior := _build_behavior(b_cfg)
		if behavior != null:
			entity.add_child(behavior)

# ══════════════════════════════════════════════════════════════
# 行为包构建
# ══════════════════════════════════════════════════════════════

static func _build_behavior(cfg: Dictionary) -> AIBehavior:
	var type: String = cfg.get("type", "")
	var script = _BEHAVIOR_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown behavior type '%s'." % type)
		return null

	var behavior: AIBehavior = script.new()
	behavior.name = type  # 节点名即类型名，无需硬编码

	# MovementBehaviorBase 子类：装配 states 和 transitions
	if behavior is MovementBehaviorBase:
		var mb := behavior as MovementBehaviorBase
		var states_cfg: Dictionary = cfg.get("states", {})
		for key in states_cfg:
			var state := _build_state(states_cfg[key])
			if state != null:
				mb.states[key] = state
		var transitions_cfg: Array = cfg.get("transitions", [])
		if transitions_cfg.is_empty():
			transitions_cfg = _default_transitions_for(type, cfg)
		for t_cfg in transitions_cfg:
			var transition := _build_transition(t_cfg)
			if transition != null:
				mb.transitions.append(transition)

	# AttackBehavior：装配 attack_state 和 attack_cooldown
	elif behavior is AttackBehavior:
		var ab := behavior as AttackBehavior
		var states_cfg: Dictionary = cfg.get("states", {})
		for key in states_cfg:
			var state_cfg: Dictionary = states_cfg[key]
			var state := _build_state(state_cfg)
			if state == null:
				continue
			match key:
				"melee":
					ab.attack_state    = state as MeleeAttackState
					ab.attack_cooldown = float(state_cfg.get("attack_cooldown", 1.5))
				_: push_warning("AIEntityFactory: unknown state key '%s' in attack behavior." % key)

	return behavior

# ══════════════════════════════════════════════════════════════
# 状态构建
# ══════════════════════════════════════════════════════════════

static func _build_state(cfg: Dictionary) -> AIState:
	var type: String = cfg.get("type", "")
	var script = _STATE_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown state type '%s'." % type)
		return null

	var state: AIState = script.new()
	# 通用字段：所有 state 类型均支持
	# attack_mode_id: 空字符串 = 禁止攻击，其他值 = 切换到对应 AttackMode，默认 "default"
	state.attack_mode_id = str(cfg.get("attack_mode_id", "default"))
	match type:
		"patrol":
			(state as PatrolState).patrol_range     = float(cfg.get("patrol_range",     200.0))
		"guard":
			(state as GuardState).guard_facing_right = bool(cfg.get("guard_facing_right", true))
		"move_to":
			pass  # target_x 由行为包在 setup 时注入
		"melee":
			(state as MeleeAttackState).attack_range = float(cfg.get("attack_range", 80.0))
			# attack_cooldown 由 AttackBehavior._on_setup() 写入 Entity，不再存于 MeleeAttackState
	return state

# ══════════════════════════════════════════════════════════════
# 转换构建
# ══════════════════════════════════════════════════════════════

static func _build_transition(cfg: Dictionary) -> AITransition:
	var type: String = cfg.get("type", "")
	var script = _TRANSITION_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown transition type '%s'." % type)
		return null

	var t: AITransition = script.new()
	t.from_state = str(cfg.get("from", ""))
	t.to_state   = str(cfg.get("to",   ""))

	match type:
		"distance":
			var dt := t as DistanceTransition
			dt.threshold     = float(cfg.get("threshold",     300.0))
			dt.comparator    = str(cfg.get("comparator",      "less"))
			dt.hold_duration = float(cfg.get("hold_duration", 0.0))
		"arrived":
			(t as ArrivedTransition).arrival_threshold = float(cfg.get("arrival_threshold", 8.0))
		"hit":
			pass

	return t

# ══════════════════════════════════════════════════════════════
# 默认转换生成（向后兼容回退）
# ══════════════════════════════════════════════════════════════

static func _default_transitions_for(behavior_type: String, cfg: Dictionary) -> Array:
	var trigger   := float(cfg.get("trigger_range",    300.0))
	var disengage := float(cfg.get("disengage_range",  500.0))
	var delay     := float(cfg.get("disengage_delay",  2.0))
	var arrival   := float(cfg.get("arrival_threshold", 8.0))

	match behavior_type:
		"patrol_chase":
			return [
				{ "type": "distance", "from": "patrol", "to": "chase",
				  "threshold": trigger,   "comparator": "less" },
				{ "type": "distance", "from": "chase",  "to": "patrol",
				  "threshold": disengage, "comparator": "greater" },
			]
		"idle_chase":
			return [
				{ "type": "distance", "from": "idle",  "to": "chase",
				  "threshold": trigger,   "comparator": "less" },
				{ "type": "distance", "from": "chase", "to": "idle",
				  "threshold": disengage, "comparator": "greater" },
			]
		"guard_chase":
			return [
				{ "type": "hit",      "from": "guard",   "to": "chase" },
				{ "type": "distance", "from": "chase",   "to": "move_to",
				  "threshold": disengage, "comparator": "greater",
				  "hold_duration": delay },
				{ "type": "arrived",  "from": "move_to", "to": "guard",
				  "arrival_threshold": arrival },
			]
	return []
