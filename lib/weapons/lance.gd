class_name Lance
extends Weapon

## 骑枪。
## 特殊效果：速度（velocity 的模）越快，命中伤害越大。
##
## 最终伤害 = damage + floor(speed * data_speed_damage_scale)
## 其中 speed = swing_velocity.length()，在挥击瞬间由宿主传入。
##
## 配置参数 data_speed_damage_scale 从 JSON 读取：
##   data_speed_damage_scale: 每单位速度（px/s）贡献的额外伤害系数。
##   例：speed=400, scale=0.05 → 额外伤害 20，总伤害 = damage + 20。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 WeaponFactory 写入）
# ══════════════════════════════════════════════════════════════

## 速度伤害系数：每 px/s 速度贡献的额外伤害。
var data_speed_damage_scale: float = 0.05

# ══════════════════════════════════════════════════════════════
# 特殊效果实现
# ══════════════════════════════════════════════════════════════

## override：根据挥击瞬间速度计算最终伤害，返回实际伤害值。
func on_hit(target: Entity) -> int:
	var v: Vector2     = swing_velocity
	var bonus_damage   := int(v.length() * data_speed_damage_scale)
	var final_damage   := damage + bonus_damage
	target.take_damage(final_damage, self)
	return final_damage

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION（override：处理 lance 专属字段）
# ══════════════════════════════════════════════════════════════

func get_own_schema() -> Dictionary:
	return {
		"data_speed_damage_scale": { "type": "float", "default": 0.05 },
	}

func get_schema() -> Dictionary:
	return ConfigLoader.merge_schema(super.get_schema(), get_own_schema())

func _apply_config(data: Dictionary) -> void:
	super._apply_config(data)
	ConfigLoader.apply(get_own_schema(), self, data)
