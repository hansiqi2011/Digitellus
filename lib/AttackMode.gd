class_name AttackMode
extends Resource

## 单个攻击模式的参数容器。
##
## 注意：angle 字段因支持 "PI / 2" 等表达式字符串，不纳入 schema，
## 由调用方（weapon.gd / entity.gd）单独用 Entity._parse_angle() 处理。
## 注意：JSON 中键名为 "parried"，调用方需在传入 data 前将 "parried" 重命名为 "parried_duration"。

## 返回 AttackMode 自身字段的 schema（静态，非多态）。
## 子类的 get_schema() 通过调用此静态方法获取父类字段，
## 避免 super.get_schema() 内部调 get_own_schema() 时产生多态问题。
static func _attack_mode_schema() -> Dictionary:
	return {
		"damage":           { "type": "int",   "default": 10  },
		"attack_range":     { "type": "float", "default": 40.0 },
		"cooldown":         { "type": "float", "default": 0.5  },
		"windup":           { "type": "float", "default": 0.0  },
		"swing":            { "type": "float", "default": 0.1  },
		"parried_duration": { "type": "float", "default": 0.8  },
		"knockback": {
			"type":              "class",
			"class_constructor": KnockbackData,
			"schema":            KnockbackData.new().get_own_schema(),
			"default":           "_CL_USE_NULL_",
		},
	}

func get_own_schema() -> Dictionary:
	return AttackMode._attack_mode_schema()

## 根类：直接调静态方法，不经过多态的 get_own_schema()。
func get_schema() -> Dictionary:
	return AttackMode._attack_mode_schema()

## 单个攻击模式的参数容器。
## 由 Entity 的攻击模式注册表持有，切换模式时直接替换引用。
##
## Weapon 继承此类，武器本身即为一种 AttackMode，
## 装备武器时直接将 Weapon 实例注册为攻击模式。
##
## 攻击时序：IDLE → WINDUP → SWING → COOLDOWN → IDLE
##   windup：预备时间（s），不判定命中
##   swing： 有效期（s），每帧持续判定命中
##   cooldown：冷却时间（s），不可再次攻击

## 基础伤害值。
@export var damage: int = 10

## 攻击范围半径（px）。
@export var attack_range: float = 40.0

## 攻击冷却时间（s）。
@export var cooldown: float = 0.5

## 攻击预备时间（s）。0 = 无预备，直接进入 SWING。
@export var windup: float = 0.0

## 有效命中持续时间（s）。期间每帧持续扫描，同一目标只命中一次。
@export var swing: float = 0.1

## 扇形攻击张角（弧度）。PI = 180°，TAU = 360°。
@export var angle: float = PI

## 被格挡后的硬直时间（s）。通常长于 cooldown，是格挡的核心收益。
@export var parried_duration: float = 0.8

## 击退效果。null = 不击退。
@export var knockback: KnockbackData = null

func _init(
	p_damage:           int          = 10,
	p_range:            float        = 40.0,
	p_cooldown:         float        = 0.5,
	p_windup:           float        = 0.0,
	p_swing:            float        = 0.1,
	p_angle:            float        = PI,
	p_parried_duration: float        = 0.8,
	p_knockback:        KnockbackData = null
) -> void:
	damage           = p_damage
	attack_range     = p_range
	cooldown         = p_cooldown
	windup           = p_windup
	swing            = p_swing
	angle            = p_angle
	parried_duration = p_parried_duration
	knockback        = p_knockback
