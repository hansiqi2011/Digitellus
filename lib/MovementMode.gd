class_name MovementMode
extends Resource

## 单个运动模式的参数容器。
##
## SCHEMA 用于 ConfigLoader，对应 JSON 中 movement.modes[name] 对象。

func get_own_schema() -> Dictionary:
	return {
		"speed":     { "type": "float", "default": 300.0 },
		"tau_accel": { "type": "float", "default": 0.20  },
		"tau_brake": { "type": "float", "default": 0.12  },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 单个运动模式的参数容器。
## 由 entity.gd 的运动模式注册表持有。
## 切换模式时，entity 从此 Resource 读取参数并推导 auto-calculated 常量。

# 平衡速度（px/s）：此模式下地面匀速运动的速度上限。
@export var speed: float = 300.0

# 加速特征时间（s）：按键后速度达到 speed × 63.2% 所需时间。
@export var tau_accel: float = 0.20

# 制动特征时间（s）：松键后速度衰减到原速度 × 36.8% 所需时间。
@export var tau_brake: float = 0.12

## tau_accel 或 tau_brake 任意一个为 0 时视为瞬时模式：
## do_horizontal_move 会直接将 velocity.x 设为目标速度，跳过加速度积分。
var is_instant: bool:
	get: return tau_accel == 0.0 or tau_brake == 0.0

func _init(p_speed: float = 300.0, p_tau_accel: float = 0.20, p_tau_brake: float = 0.12) -> void:
	speed     = p_speed
	tau_accel = p_tau_accel
	tau_brake = p_tau_brake
