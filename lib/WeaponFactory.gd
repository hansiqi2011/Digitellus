## WeaponFactory
## 通过武器 id 从 WeaponRegistry 查找配置路径和脚本，创建并初始化 Weapon 实例。
##
## 用法：
##   var weapon = WeaponFactory.create_by_id("sword")
##   add_child(weapon)
##
## 武器 id → 配置路径 + 脚本 的映射由 WeaponRegistry 统一管理。
## 需要新增武器时，只在 WeaponRegistry._REGISTRY 添加一条记录即可。

extends RefCounted

const _Weapon        := preload("res://lib/weapon.gd")
const WeaponRegistry := preload("res://lib/WeaponRegistry.gd")

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 读取并解析 JSON 配置文件，返回原始 Dictionary。
static func load_config(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		push_error("WeaponFactory: file not found: %s" % json_path)
		return {}

	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("WeaponFactory: cannot open file: %s" % json_path)
		return {}

	var raw := file.get_as_text()
	file.close()

	var data = JSON.parse_string(raw)
	if not data is Dictionary:
		push_error("WeaponFactory: JSON parse failed or root is not an object: %s" % json_path)
		return {}

	return data

## 通过武器 id 创建 Weapon 节点。
## 从 WeaponRegistry 查找配置路径和脚本，加载 JSON，应用配置后返回实例。
## 调用方需将其 add_child 到场景树。失败时返回 null 并打印错误。
static func create_by_id(weapon_id: String) -> Weapon:
	if not WeaponRegistry.has(weapon_id):
		push_error("WeaponFactory: weapon id '%s' not found in WeaponRegistry." % weapon_id)
		return null

	var config_path: String = WeaponRegistry.get_config_path(weapon_id)
	var script              = WeaponRegistry.get_weapon_script(weapon_id)

	var data := load_config(config_path)
	if data.is_empty():
		return null

	var weapon: Weapon = (script if script != null else _Weapon).new()
	weapon._apply_config(data)
	weapon.weapon_id = weapon_id  # 记录注册表 ID，供存档系统反查
	return weapon
