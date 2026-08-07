## WeaponRegistry
## 武器注册表：将武器 id（字符串）映射到配置文件路径和脚本路径。
##
## 新增武器时在 _REGISTRY 中添加一条记录即可，无需修改其他文件。
##
## 条目格式：
##   "weapon_id": {
##       "config": "res://data/weapons/xxx.json",   ← 配置文件路径
##       "script": preload("res://lib/weapons/xxx.gd")  ← 武器脚本
##   }

extends RefCounted

const _REGISTRY: Dictionary = {
	"sword": {
		"config": "res://data/weapons/sword_basic.json",
		"script": preload("res://lib/weapons/sword.gd"),
	},
	"lance": {
		"config": "res://data/weapons/lance_basic.json",
		"script": preload("res://lib/weapons/lance.gd"),
	},
}

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 返回 id 对应的配置文件路径。不存在时返回空字符串并打印警告。
static func get_config_path(weapon_id: String) -> String:
	if not _REGISTRY.has(weapon_id):
		push_warning("WeaponRegistry: unknown weapon id '%s'." % weapon_id)
		return ""
	return _REGISTRY[weapon_id]["config"]

## 返回 id 对应的武器脚本。不存在时返回 null 并打印警告。
static func get_weapon_script(weapon_id: String) -> GDScript:
	if not _REGISTRY.has(weapon_id):
		push_warning("WeaponRegistry: unknown weapon id '%s'." % weapon_id)
		return null
	return _REGISTRY[weapon_id]["script"]

## 返回所有已注册的武器 id 列表。
static func get_all_ids() -> Array:
	return _REGISTRY.keys()

## 检查 id 是否已注册。
static func has(weapon_id: String) -> bool:
	return _REGISTRY.has(weapon_id)

## 通过配置文件路径反查 weapon_id。找不到时返回空字符串。
static func get_id_by_config(config_path: String) -> String:
	for wid in _REGISTRY:
		if _REGISTRY[wid]["config"] == config_path:
			return wid
	return ""
