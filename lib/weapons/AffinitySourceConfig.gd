class_name AffinitySourceConfig
extends Resource

## 适配度单来源权重配置。
## 每个字段对应一种积累来源，由武器 JSON 中的 affinity.sources 独立配置。
## 未配置的来源默认为 0（即该来源不积累适配度）。

func get_own_schema() -> Dictionary:
	return {
		"per_use":    { "type": "float", "default": 0.0 },
		"per_damage": { "type": "float", "default": 0.0 },
		"per_combo":  { "type": "float", "default": 0.0 },
		"per_kill":   { "type": "float", "default": 0.0 },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 每次使用该武器攻击（进入 WINDUP/SWING）时积累的适配度。
@export var per_use: float = 0.0

## 每点造成的伤害积累的适配度。
@export var per_damage: float = 0.0

## 每次完成连招节点（成功 advance）积累的适配度。
@export var per_combo: float = 0.0

## 每次击杀敌人积累的适配度。
@export var per_kill: float = 0.0
