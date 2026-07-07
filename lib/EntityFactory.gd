## EntityFactory
## 从 JSON 配置文件创建并初始化 Entity 实例。
##
## 用法：
##   var entity = EntityFactory.create("res://data/entities/enemy_grunt.json")
##
## JSON 根字段 "entity_type" 决定实例化哪个脚本子类（见 _TYPE_REGISTRY）。
## 若 entity_type 未在注册表中，则退回到基类 Entity。

extends RefCounted

const _Entity := preload("res://lib/entity.gd")
# MovementMode 已通过 class_name 声明为全局类，无需 preload。

# ── 类型注册表 ────────────────────────────────────────────────
# 格式：{ "entity_type_string": preload("script.gd") }
# 新增子类时在此注册即可，工厂其余逻辑不需要改动。
const _TYPE_REGISTRY: Dictionary = {
	"KAsR-03": preload("res://lib/KAsR-03.gd"),
	"KAsR-04": preload("res://lib/KAsR-04.gd"),
	# 新增敌人型号：在此注册 entity_type 字符串与对应脚本
}

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 读取并解析 JSON 配置文件，返回原始 Dictionary。
## 供已存在于场景树中的实体（如 enemy.gd）在 _ready() 中直接调用，
## 以便在不重新实例化的情况下应用配置。
## 失败时返回 null 并打印错误。
static func load_config(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		push_error("EntityFactory: file not found: %s" % json_path)
		return {}

	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("EntityFactory: cannot open file: %s" % json_path)
		return {}

	var raw := file.get_as_text()
	file.close()

	var data = JSON.parse_string(raw)
	if not data is Dictionary:
		push_error("EntityFactory: JSON parse failed or root is not an object: %s" % json_path)
		return {}

	return data

## 从 JSON 文件创建 Entity。
## 返回已调用过 _apply_config() 的实例；调用方仍需将其加入场景树。
## 失败时返回 null 并打印错误。
static func create(json_path: String) -> Object:
	# ── 读取并解析 JSON（复用 load_config）────────────────────
	var data := load_config(json_path)
	if data.is_empty():
		return null

	# ── 从注册表查找脚本 ──────────────────────────────────────
	var entity_type: String = data.get("entity_type", "")
	var script = _TYPE_REGISTRY.get(entity_type, null)
	if script == null:
		push_warning("EntityFactory: unknown entity_type '%s', falling back to base Entity." % entity_type)
		script = _Entity

	# ── 实例化并应用配置 ──────────────────────────────────────
	var entity = script.new()
	entity._apply_config(data)
	return entity

# ══════════════════════════════════════════════════════════════
# CONFIG APPLICATION（委托给 entity 实例）
# ══════════════════════════════════════════════════════════════
# _apply_config 的具体实现在 entity.gd 中，工厂只负责调度。
