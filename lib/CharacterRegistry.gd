extends Node

## CharacterRegistry — 全局角色注册表（Autoload）。
##
## 维护角色 ID → 角色元数据的映射，供对话系统（DialogueReader、DialogueDisplay）查询：
##   - 默认显示名（省略 "..." 时使用）
##   - 头像资源路径规则（按差分编号定位图片）
##
## 注册方式：
##   CharacterRegistry.register("Judas", {
##       "display_name": "Judas",
##       "portrait_dir": "res://assets/portraits/Judas/",
##       "portrait_ext": "png",        # 可选，默认 "png"
##       "portrait_default": 1,        # 可选，默认差分编号
##   })
##
## 头像路径规则：<portrait_dir><id>_<portrait>.png
##   例：res://assets/portraits/Judas/Judas_1.png

# ══════════════════════════════════════════════════════════════
# 内部注册表
# ══════════════════════════════════════════════════════════════

var _registry: Dictionary = {}

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

## 注册一个角色。data 字典字段见文件头说明。
func register(char_id: String, data: Dictionary) -> void:
	_registry[char_id] = {
		"display_name":    str(data.get("display_name",    char_id)),
		"portrait_dir":    str(data.get("portrait_dir",    "")),
		"portrait_ext":    str(data.get("portrait_ext",    "png")),
		"portrait_default": int(data.get("portrait_default", 1)),
	}

## 返回角色的默认显示名。未注册时返回 char_id 本身。
func get_display_name(char_id: String) -> String:
	return _registry.get(char_id, {}).get("display_name", char_id)

## 返回角色指定差分的头像 Texture2D。
## portrait: 差分编号（0 = 不显示，-1 = 使用默认编号）。
## 未注册或文件不存在时返回 null。
func get_portrait(char_id: String, portrait: int = -1) -> Texture2D:
	var entry: Dictionary = _registry.get(char_id, {})
	if entry.is_empty():
		return null

	var idx := portrait if portrait >= 1 else int(entry.get("portrait_default", 1))
	var dir  := str(entry.get("portrait_dir", ""))
	var ext  := str(entry.get("portrait_ext", "png"))
	if dir == "":
		return null

	var path := "%s%s_%d.%s" % [dir, char_id, idx, ext]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

## 返回角色是否已注册。
func has(char_id: String) -> bool:
	return _registry.has(char_id)
