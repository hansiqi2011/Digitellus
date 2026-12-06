class_name KnockbackData
extends Resource

## 击退/击飞效果参数容器。
##
## SCHEMA 用于 ConfigLoader，对应 JSON 中的 knockback 对象。

func get_own_schema() -> Dictionary:
	return {
		"type":     { "type": "String", "default": "horizontal" },
		"force_x":  { "type": "float",  "default": 300.0        },
		"force_y":  { "type": "float",  "default": -400.0       },
		"duration": { "type": "float",  "default": 0.2          },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 击退/击飞效果参数容器。
## 挂载在 AttackMode.knockback 上作为默认值；运行时必须先复制。
##
## 类型：
##   "horizontal" — 纯水平击退，force_y 无效
##   "launch"     — 击飞：水平 + 垂直冲量，使目标腾空

## 击退类型：\"horizontal\" | \"launch\"
@export var type: String = "horizontal"

## 水平冲量（px/s）。
## 正值 = 朝攻击者的朝向方向；负值 = 朝攻击者身后（罕见）。
## 实际方向由 apply_knockback() 根据攻击者 facing_right 自动翻转。
@export var force_x: float = 300.0

## 垂直冲量（px/s），负值 = 向上。仅 launch 类型生效。
@export var force_y: float = -400.0

## 被击退期间无法自主移动的持续时间（s）。
@export var duration: float = 0.2

func copy() -> KnockbackData:
	var result := KnockbackData.new()
	result.type = type
	result.force_x = force_x
	result.force_y = force_y
	result.duration = duration
	return result
