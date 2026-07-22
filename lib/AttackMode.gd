class_name AttackMode
extends Resource

## 单个攻击模式的参数容器。
## 由 entity.gd 的攻击模式注册表持有。
## 切换模式时，entity 从此 Resource 读取参数并写入对应字段。
##
## 设计与 MovementMode 对称：
##   JSON combat.modes.<name> → AttackMode → register_attack_mode → set_attack_mode

## 基础伤害值。
@export var damage: int = 10

## 攻击范围半径（px）。
@export var attack_range: float = 40.0

## 攻击冷却时间（s）。
@export var attack_cooldown: float = 0.5

## 攻击预备时间（s）。从 start_windup() 到实际命中的延迟。0 = 无预备。
@export var windup: float = 0.0

## 扇形攻击张角（弧度）。PI = 180°，TAU = 360°。
@export var attack_angle: float = PI

func _init(
	p_damage:          int   = 10,
	p_attack_range:    float = 40.0,
	p_attack_cooldown: float = 0.5,
	p_windup:          float = 0.0,
	p_attack_angle:    float = PI
) -> void:
	damage          = p_damage
	attack_range    = p_attack_range
	attack_cooldown = p_attack_cooldown
	windup          = p_windup
	attack_angle    = p_attack_angle
