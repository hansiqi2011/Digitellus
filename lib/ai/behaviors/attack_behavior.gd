class_name AttackBehavior
extends AIBehavior

## 攻击行为包（Node，第二层）。
## 持有一个 AttackState Resource，负责驱动其帧更新（tick），
## 并向上层提供 get_wants_attack() 接口。
## 与移动状态（patrol/chase）完全独立，持续运行。
##
## State 由 AIEntityFactory 在运行时注入，不再通过 @export / Inspector 指定。

# ══════════════════════════════════════════════════════════════
# 运行时配置（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 攻击决策器 Resource，由工厂注入。
var attack_state: MeleeAttackState

# ══════════════════════════════════════════════════════════════
# 初始化（由宿主 _ready() 调用）
# ══════════════════════════════════════════════════════════════

func setup(target_node: Node2D) -> void:
	if attack_state != null:
		attack_state.target = target_node

# ══════════════════════════════════════════════════════════════
# 帧更新（驱动 AttackState 的冷却计时）
# ══════════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	if attack_state == null:
		return
	var host := get_parent() as Node2D
	if host == null:
		return
	attack_state.tick(delta, host.global_position)

# ══════════════════════════════════════════════════════════════
# 接口实现（override AIBehavior）
# ══════════════════════════════════════════════════════════════

func get_wants_attack(host_position: Vector2) -> bool:
	if attack_state == null:
		return false
	return attack_state.get_wants_attack(host_position)

# ══════════════════════════════════════════════════════════════
# Debug Draw 转发
# ══════════════════════════════════════════════════════════════

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	print("melee behavior draw debug enabled")
	if attack_state != null:
		attack_state.draw_debug(canvas, host_position)

# ══════════════════════════════════════════════════════════════
# 供外部读取的状态（HUD 等）
# ══════════════════════════════════════════════════════════════

func get_cooldown_remaining() -> float:
	if attack_state == null:
		return 0.0
	return attack_state.get_cooldown_remaining()

func get_attack_range() -> float:
	if attack_state == null:
		return 0.0
	return attack_state.attack_range
