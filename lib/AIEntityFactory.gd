## AIEntityFactory
## 解析 JSON 中的 "ai" 字段，动态创建 AIBehavior 节点并挂载到 Entity。
##
## JSON 格式（新架构，Phase 模型）：
##   "ai": {
##     "behaviors": [
##       {
##         "type": "patrol_chase",        ← 可选，有 type 则复用注册子类
##         "initial_phase": "patrol",     ← 可选，无则由子类 _ready 设置
##         "phases": {
##           "patrol": {
##             "movement_mode_id": "walk",
##             "attack_mode_id": "",
##             "states": [
##               { "type": "patrol", "patrol_range": 200.0 }
##             ]
##           },
##           "chase": {
##             "movement_mode_id": "chase",
##             "attack_mode_id": "melee",
##             "states": [
##               { "type": "chase" },
##               { "type": "melee", "attack_range": 80.0 }
##             ]
##           }
##         },
##         "transitions": [
##           { "type": "distance", "from": "patrol", "to": "chase",
##             "threshold": 200.0, "comparator": "less" },
##           { "type": "distance", "from": "chase",  "to": "patrol",
##             "threshold": 500.0, "comparator": "greater" }
##         ]
##       }
##     ]
##   }

extends RefCounted

# ══════════════════════════════════════════════════════════════
# 注册表
# ══════════════════════════════════════════════════════════════

const _BEHAVIOR_REGISTRY: Dictionary = {
	"patrol_chase": preload("res://lib/ai/behaviors/patrol_chase_behavior.gd"),
	"idle_chase":   preload("res://lib/ai/behaviors/idle_chase_behavior.gd"),
	"guard_chase":  preload("res://lib/ai/behaviors/guard_chase_behavior.gd"),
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
	var script = _BEHAVIOR_REGISTRY.get(type, null) if type != "" else null

	var behavior: AIBehavior
	if script != null:
		behavior = script.new()
		behavior.name = type
	else:
		# 无 type 或 type 未知：从零装配通用 AIBehavior
		behavior = AIBehavior.new()
		behavior.name = "behavior" if type == "" else type

	# 装配 phases
	var phases_cfg: Dictionary = cfg.get("phases", {})
	for phase_name in phases_cfg:
		var phase := _build_phase(phases_cfg[phase_name])
		behavior.phases[phase_name] = phase

	# 装配 transitions
	var transitions_cfg: Array = cfg.get("transitions", [])
	if transitions_cfg.is_empty():
		transitions_cfg = _default_transitions_for(type, cfg)
	for t_cfg in transitions_cfg:
		var transition := _build_transition(t_cfg)
		if transition != null:
			behavior.transitions.append(transition)

	# 显式 initial_phase（优先于子类 _ready 中的默认值）
	var explicit_initial: String = cfg.get("initial_phase", "")
	if explicit_initial != "":
		behavior.initial_phase = explicit_initial

	return behavior

# ══════════════════════════════════════════════════════════════
# Phase 构建
# ══════════════════════════════════════════════════════════════

static func _build_phase(cfg: Dictionary) -> Phase:
	var phase := Phase.new()
	phase.movement_mode_id = str(cfg.get("movement_mode_id", ""))
	phase.attack_mode_id   = str(cfg.get("attack_mode_id",   ""))
	var states_cfg: Array = cfg.get("states", [])
	for s_cfg in states_cfg:
		var state := _build_state(s_cfg)
		if state != null:
			phase.states.append(state)
	return phase

# ══════════════════════════════════════════════════════════════
# State 构建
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
			(state as PatrolState).patrol_range      = float(cfg.get("patrol_range", 200.0))
		"guard":
			(state as GuardState).guard_facing_right  = bool(cfg.get("guard_facing_right", true))
		"melee":
			(state as MeleeAttackState).attack_range  = float(cfg.get("attack_range", 80.0))
		"move_to", "idle", "chase":
			pass  # 无静态配置，运行时注入
	return state

# ══════════════════════════════════════════════════════════════
# Transition 构建
# ══════════════════════════════════════════════════════════════

static func _build_transition(cfg: Dictionary) -> AITransition:
	var type: String = cfg.get("type", "")
	var script = _TRANSITION_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown transition type '%s'." % type)
		return null

	var t: AITransition = script.new()
	t.from_phase = str(cfg.get("from", ""))
	t.to_phase   = str(cfg.get("to",   ""))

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
# 默认 Transition 生成（向后兼容，无 phases/transitions 字段时回退）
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
