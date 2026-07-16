## AIEntityFactory
## 解析 JSON 中的 "ai" 字段，动态创建行为包（AIBehavior Node）、
## 状态（AIState Resource）和转换（AITransition Resource），
## 并将行为包挂载到 Entity 上。
##
## 用法（由 enemy.gd._ready() 调用）：
##   AIEntityFactory.build_ai(self, data)
##
## JSON "ai" 字段结构：
##   ai
##   ├── movement
##   │   ├── type                  → 行为包类型（"patrol_chase" / "idle_chase" / "guard_chase"）
##   │   ├── states                → 状态字典（同前）
##   │   └── transitions           → 转换数组（新增）
##   │       └── [ { "type": "distance", "from": "patrol", "to": "chase",
##   │               "threshold": 200.0, "comparator": "less" }, ... ]
##   └── attack
##       ├── type
##       └── states

extends RefCounted

# ══════════════════════════════════════════════════════════════
# 注册表
# ══════════════════════════════════════════════════════════════

const _MOVEMENT_BEHAVIOR_REGISTRY: Dictionary = {
	"patrol_chase": preload("res://lib/ai/behaviors/patrol_chase_behavior.gd"),
	"idle_chase":   preload("res://lib/ai/behaviors/idle_chase_behavior.gd"),
	"guard_chase":  preload("res://lib/ai/behaviors/guard_chase_behavior.gd"),
}

const _ATTACK_BEHAVIOR_REGISTRY: Dictionary = {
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
	if ai_data.has("movement"):
		var behavior := _build_movement_behavior(ai_data["movement"])
		if behavior != null:
			entity.add_child(behavior)
	if ai_data.has("attack"):
		var behavior := _build_attack_behavior(ai_data["attack"])
		if behavior != null:
			entity.add_child(behavior)

# ══════════════════════════════════════════════════════════════
# 行为包构建
# ══════════════════════════════════════════════════════════════

static func _build_movement_behavior(cfg: Dictionary) -> MovementBehaviorBase:
	var type: String = cfg.get("type", "")
	var script = _MOVEMENT_BEHAVIOR_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown movement behavior type '%s'." % type)
		return null

	var behavior: MovementBehaviorBase = script.new()
	behavior.name = "MovementBehavior"

	# 装配状态
	var states_cfg: Dictionary = cfg.get("states", {})
	for key in states_cfg:
		var state := _build_state(states_cfg[key])
		if state != null:
			behavior.states[key] = state

	# 装配转换（JSON 显式配置优先）
	var transitions_cfg: Array = cfg.get("transitions", [])
	if transitions_cfg.is_empty():
		# 无显式配置时，根据行为包类型生成默认转换
		transitions_cfg = _default_transitions_for(type, cfg)

	for t_cfg in transitions_cfg:
		var transition := _build_transition(t_cfg)
		if transition != null:
			behavior.transitions.append(transition)

	return behavior

static func _build_attack_behavior(cfg: Dictionary) -> AttackBehavior:
	var type: String = cfg.get("type", "")
	var script = _ATTACK_BEHAVIOR_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown attack behavior type '%s'." % type)
		return null

	var behavior: AttackBehavior = script.new()
	behavior.name = "AttackBehavior"

	var states_cfg: Dictionary = cfg.get("states", {})
	for key in states_cfg:
		var state := _build_state(states_cfg[key])
		if state == null:
			continue
		match key:
			"melee": behavior.attack_state = state as MeleeAttackState
			_: push_warning("AIEntityFactory: unknown state key '%s' in attack." % key)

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
	match type:
		"patrol":
			(state as PatrolState).patrol_range      = float(cfg.get("patrol_range",      200.0))
		"guard":
			(state as GuardState).guard_facing_right  = bool(cfg.get("guard_facing_right", true))
		"move_to":
			pass  # target_x 由行为包在 setup() 中注入，MoveToState 无需 JSON 配置
		"melee":
			(state as MeleeAttackState).attack_range    = float(cfg.get("attack_range",    80.0))
			(state as MeleeAttackState).attack_cooldown = float(cfg.get("attack_cooldown", 1.5))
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
			pass  # HitTransition 无额外参数

	return t

# ══════════════════════════════════════════════════════════════
# 默认转换生成（当 JSON 未显式提供 transitions 时的向后兼容回退）
# ══════════════════════════════════════════════════════════════

static func _default_transitions_for(behavior_type: String, cfg: Dictionary) -> Array:
	var trigger    := float(cfg.get("trigger_range",    300.0))
	var disengage  := float(cfg.get("disengage_range",  500.0))
	var delay      := float(cfg.get("disengage_delay",  2.0))
	var arrival    := float(cfg.get("arrival_threshold", 8.0))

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
