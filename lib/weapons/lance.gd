class_name Lance
extends Weapon

## 骑枪：进入 SWING 时按冻结速度增加本次攻击伤害。
var data_speed_damage_scale: float = 0.05

func get_own_schema() -> Dictionary:
	return {
		"data_speed_damage_scale": { "type": "float", "default": 0.05 },
	}

func _apply_config(data: Dictionary) -> void:
	super._apply_config(data)
	ConfigLoader.apply(get_own_schema(), self, data)
	var modifier := SpeedDamageModifier.new()
	modifier.damage_per_speed = data_speed_damage_scale
	attack_modifiers.append(modifier)
