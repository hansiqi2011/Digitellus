## AIEntityFactory
## 解析 JSON 中的 "ai" 字段，动态创建行为包（AIBehavior Node）和状态（AIState Resource），
## 并将它们挂载到 Entity 上。
##
## 用法（由 enemy.gd._ready() 调用）：
##   AIEntityFactory.build_ai(self, data)
##
## JSON "ai" 字段结构（三层）：
##   ai
##   ├── movement
##   │   ├── type              → 行为包注册表键（如 "patrol_chase"、"idle_chase"）
##   │   ├── trigger_range
##   │   ├── disengage_range
##   │   └── states
##   │       ├── patrol/idle   → { type: "patrol"/"idle", ... }
##   │       └── chase         → { type: "chase" }
##   └── attack
##       ├── type              → 行为包注册表键（如 "melee_attack"）
##       └── states
##           └── melee         → { type: "melee", attack_range: ..., attack_cooldown: ... }

extends RefCounted

# ══════════════════════════════════════════════════════════════
# 注册表
# ══════════════════════════════════════════════════════════════

## 移动行为包注册表：type 字符串 → 脚本。
const _MOVEMENT_BEHAVIOR_REGISTRY: Dictionary = {
	"patrol_chase": preload("res://lib/ai/behaviors/patrol_chase_behavior.gd"),
	"idle_chase": preload("res://lib/ai/behaviors/idle_chase_behavior.gd"),
	"guard_chase": preload("res://lib/ai/behaviors/guard_chase_behavior.gd"),
}

## 攻击行为包注册表：type 字符串 → 脚本。
const _ATTACK_BEHAVIOR_REGISTRY: Dictionary = {
	"melee_attack": preload("res://lib/ai/behaviors/attack_behavior.gd"),
}

const _BEHAVIOR_REGISTRY: Dictionary = {
	"patrol_chase": preload("res://lib/ai/behaviors/patrol_chase_behavior.gd"),
	"idle_chase": preload("res://lib/ai/behaviors/idle_chase_behavior.gd"),
	"guard_chase": preload("res://lib/ai/behaviors/guard_chase_behavior.gd"),
	"melee_attack": preload("res://lib/ai/behaviors/attack_behavior.gd"),
}

## 决策器注册表：type 字符串 → 脚本。
const _STATE_REGISTRY: Dictionary = {
	"patrol": preload("res://lib/ai/states/patrol_state.gd"),
	"idle": preload("res://lib/ai/states/idle_state.gd"),
	"guard": preload("res://lib/ai/states/guard_state.gd"),
	"chase": preload("res://lib/ai/states/chase_state.gd"),
	"return": preload("res://lib/ai/states/return_state.gd"),
	"melee": preload("res://lib/ai/states/melee_attack_state.gd"),
}

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 解析 data["ai"]，创建并挂载所有行为包到 entity。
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

	var trigger := float(cfg.get("trigger_range", 300.0))
	var disengage := float(cfg.get("disengage_range", 500.0))

	# 按行为包类型注入参数和状态
	match type:
		"patrol_chase":
			var b := behavior as PatrolChaseBehavior
			b.trigger_range = trigger
			b.disengage_range = disengage
			var states: Dictionary = cfg.get("states", {})
			for key in states:
				var state := _build_state(states[key])
				if state == null:
					continue
				match key:
					"patrol": b.patrol_state = state as PatrolState
					"chase": b.chase_state = state as ChaseState
					_: push_warning("AIEntityFactory: unknown state key '%s' in patrol_chase." % key)

		"idle_chase":
			var b := behavior as IdleChaseBehavior
			b.trigger_range = trigger
			b.disengage_range = disengage
			var states: Dictionary = cfg.get("states", {})
			for key in states:
				var state := _build_state(states[key])
				if state == null:
					continue
				match key:
					"idle": b.idle_state = state as IdleState
					"chase": b.chase_state = state as ChaseState
					_: push_warning("AIEntityFactory: unknown state key '%s' in idle_chase." % key)

		"guard_chase":
			var b := behavior as GuardChaseBehavior
			b.disengage_range = disengage
			b.disengage_delay = float(cfg.get("disengage_delay", 2.0))
			var states: Dictionary = cfg.get("states", {})
			for key in states:
				var state := _build_state(states[key])
				if state == null:
					continue
				match key:
					"guard": b.guard_state = state as GuardState
					"chase": b.chase_state = state as ChaseState
					"return": b.return_state = state as ReturnState
					_: push_warning("AIEntityFactory: unknown state key '%s' in guard_chase." % key)

	return behavior

static func _build_attack_behavior(cfg: Dictionary) -> AttackBehavior:
	var type: String = cfg.get("type", "")
	var script = _ATTACK_BEHAVIOR_REGISTRY.get(type, null)
	if script == null:
		push_warning("AIEntityFactory: unknown attack behavior type '%s'." % type)
		return null

	var behavior: AttackBehavior = script.new()
	behavior.name = "AttackBehavior"

	var states: Dictionary = cfg.get("states", {})
	for key in states:
		var state := _build_state(states[key])
		if state == null:
			continue
		match key:
			"melee": behavior.attack_state = state as MeleeAttackState
			_: push_warning("AIEntityFactory: unknown state key '%s' in attack." % key)

	return behavior

# ══════════════════════════════════════════════════════════════
# 决策器构建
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
			(state as PatrolState).patrol_range = float(cfg.get("patrol_range", 200.0))
		"idle":
			pass
		"guard":
			(state as GuardState).guard_facing_right = bool(cfg.get("guard_facing_right", true))
		"chase":
			pass
		"return":
			(state as ReturnState).arrival_threshold = float(cfg.get("arrival_threshold", 8.0))
		"melee":
			(state as MeleeAttackState).attack_range = float(cfg.get("attack_range", 80.0))
			(state as MeleeAttackState).attack_cooldown = float(cfg.get("attack_cooldown", 1.5))

	return state
