class_name MeleeAttackState
extends AIState

## 攻击决策器（Resource）。
## 独立于移动决策器运行，与 patrol/chase 切换无关。
## 当目标进入 attack_range 时，每隔 attack_cooldown 秒触发一次攻击。
##
## 注意：_cooldown_timer 和 _wants_attack 是运行时状态。
## 若多个敌人共享同一 AttackState Resource，请在行为包 _ready() 中调用 .duplicate()。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

## 攻击触发距离（px）。
@export var attack_range: float = 80.0

## 两次攻击之间的最短间隔（s）。
@export var attack_cooldown: float = 1.5

# ══════════════════════════════════════════════════════════════
# 运行时状态（由 AttackBehavior 在 setup() 中注入）
# ══════════════════════════════════════════════════════════════

## 攻击目标节点，由 AttackBehavior 在 setup() 中推送。
var target: Node2D = null

var _cooldown_timer: float = 0.0
var _wants_attack: bool = false

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_ATTACK: Color = Color(1.0, 0.2, 0.2, 0.35)
const _COLOR_ATTACK_ACTIVE: Color = Color(1.0, 0.85, 0.2, 0.75) # 黄色高不透明：攻击范围（攻击中）
const _COLOR_ATTACK_RIM: Color = Color(1.0, 0.2, 0.2, 0.9)

# ══════════════════════════════════════════════════════════════
# 帧更新（由 AttackBehavior._process() 每帧调用）
# ══════════════════════════════════════════════════════════════

func tick(delta: float, host_position: Vector2) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
		return
	if target == null:
		return
	if host_position.distance_to(target.global_position) <= attack_range:
		_wants_attack = true
		_cooldown_timer = attack_cooldown

# ══════════════════════════════════════════════════════════════
# 接口实现
# ══════════════════════════════════════════════════════════════

func get_wants_attack(_host_position: Vector2) -> bool:
	if _wants_attack:
		_wants_attack = false
		return true
	return false

func draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	var t := 1.0 - clampf(_cooldown_timer / attack_cooldown, 0.0, 1.0)
	var alpha := lerpf(_COLOR_ATTACK_ACTIVE.a, _COLOR_ATTACK.a, t)
	var fill_color := Color(_COLOR_ATTACK.r, _COLOR_ATTACK.g, _COLOR_ATTACK.b, alpha)
	canvas.draw_circle(Vector2.ZERO, attack_range, fill_color)
	canvas.draw_arc(Vector2.ZERO, attack_range, 0.0, TAU, 32, _COLOR_ATTACK_RIM, 1.5)

# ══════════════════════════════════════════════════════════════
# 供外部读取的状态
# ══════════════════════════════════════════════════════════════

func get_cooldown_remaining() -> float:
	return maxf(_cooldown_timer, 0.0)
