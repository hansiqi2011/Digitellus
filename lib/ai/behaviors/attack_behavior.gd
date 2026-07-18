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

## 攻击冷却（s），由工厂从 JSON 写入，_on_setup() 时同步到 Entity。
var attack_cooldown: float = 1.5

# ══════════════════════════════════════════════════════════════
# setup
# ══════════════════════════════════════════════════════════════

func _on_setup(cfg: Dictionary) -> void:
	var target_node: Node2D = cfg.get("target_node", null)
	if attack_state != null:
		attack_state.target = target_node
	# 将攻击范围和冷却配置同步到 Entity，供 try_attack() 统一使用
	if _entity != null and attack_state != null:
		_entity.attack_range    = attack_state.attack_range
		_entity.attack_cooldown = attack_cooldown

# ══════════════════════════════════════════════════════════════
# 帧更新：驱动冷却计时，条件满足时直接调用 entity.do_attack()
# ══════════════════════════════════════════════════════════════

## 由 Enemy._physics_process() 在物理积分前显式调用，确保时序正确。
func tick_physics(_delta: float) -> void:
	if attack_state == null or _entity == null:
		return
	var pos := _entity.global_position
	if attack_state.is_in_range(pos):
		_entity.try_attack()

func get_attack_range() -> float:
	if attack_state == null:
		return 0.0
	return attack_state.attack_range
