class_name AttackBehavior
extends AIBehavior

## 攻击行为包（Node，第二层）。
##
## 在自己的 _physics_process 中驱动 MeleeAttackState 的冷却计时，
## 当 attack_state 触发时直接调用 _entity.do_attack()。
## Entity 无需感知此行为包的存在。

# ══════════════════════════════════════════════════════════════
# 运行时配置（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 攻击决策器 Resource，由工厂注入。
var attack_state: MeleeAttackState

# ══════════════════════════════════════════════════════════════
# setup
# ══════════════════════════════════════════════════════════════

func _on_setup(cfg: Dictionary) -> void:
	var target_node: Node2D = cfg.get("target_node", null)
	if attack_state != null:
		attack_state.target = target_node

# ══════════════════════════════════════════════════════════════
# 帧更新：驱动冷却计时，条件满足时直接调用 entity.do_attack()
# ══════════════════════════════════════════════════════════════

## 由 Enemy._physics_process() 在物理积分前显式调用，确保时序正确。
func tick_physics(delta: float) -> void:
	if attack_state == null or _entity == null:
		return
	var pos := _entity.global_position
	attack_state.tick(delta, pos)
	if attack_state.get_wants_attack(pos) and _is_attack_allowed():
		_entity.do_attack()

## 按类型遍历兄弟节点找 MovementBehaviorBase，读取当前状态的 allow_attack。
## 找不到移动状态机时默认允许攻击（向后兼容）。
func _is_attack_allowed() -> bool:
	for sibling in _entity.get_children():
		if sibling is MovementBehaviorBase:
			var cur := (sibling as MovementBehaviorBase)._current_state
			if cur != null:
				return cur.allow_attack
	return true

# ══════════════════════════════════════════════════════════════
# 供外部读取的状态（HUD、debug 等）
# ══════════════════════════════════════════════════════════════

func get_cooldown_remaining() -> float:
	if attack_state == null:
		return 0.0
	return attack_state.get_cooldown_remaining()

func get_attack_range() -> float:
	if attack_state == null:
		return 0.0
	return attack_state.attack_range
