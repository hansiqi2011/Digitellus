class_name SaveMigrator
extends RefCounted

## 存档版本迁移器。
##
## 当存档文件的 meta.version 低于 SaveData.CURRENT_VERSION 时，
## migrate() 会链式执行所有迁移函数，将数据升级到最新版本。
##
## 添加新版本时：
##   1. 将 SaveData.CURRENT_VERSION 加 1。
##   2. 在此文件添加对应的 _migrate_vN_to_vM() 函数。
##   3. 在 migrate() 的 match 链中添加对应分支。

## 对外入口：将 data 从其 version 升级到 CURRENT_VERSION。
## 返回升级后的 Dictionary（可能是同一个对象，也可能是新对象）。
static func migrate(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("meta", {}).get("version", 0))

	if version == SaveData.CURRENT_VERSION:
		return data  # 已是最新版，无需迁移

	if version > SaveData.CURRENT_VERSION:
		push_warning("SaveMigrator: save version %d is newer than current %d. Ignoring." % [
			version, SaveData.CURRENT_VERSION
		])
		return data

	# 链式迁移
	while version < SaveData.CURRENT_VERSION:
		match version:
			0:
				data = _migrate_v0_to_v1(data)
			1:
				data = _migrate_v1_to_v2(data)
			_:
				push_error("SaveMigrator: no migration path from version %d." % version)
				break
		version = int(data.get("meta", {}).get("version", version + 1))

	return data

# ══════════════════════════════════════════════════════════════
# 迁移函数
# ══════════════════════════════════════════════════════════════

## v0 → v1：初始版本（v0 为无 version 字段的旧存档）。
static func _migrate_v0_to_v1(data: Dictionary) -> Dictionary:
	if not data.has("meta"):
		data["meta"] = {}
	data["meta"]["version"]   = 1
	data["meta"].setdefault("timestamp", 0)
	data["meta"].setdefault("playtime",  0.0)

	if not data.has("scene"):
		data["scene"] = {}
	data["scene"].setdefault("current_scene",   "")
	data["scene"].setdefault("player_position", { "x": 0.0, "y": 0.0 })

	if not data.has("player"):
		data["player"] = {}
	data["player"].setdefault("hp",      100)
	data["player"].setdefault("stamina", 100.0)
	data["player"].setdefault("weapon",  "")

	if not data.has("weapons"):
		data["weapons"] = {}

	if not data.has("plot"):
		data["plot"] = {}
	data["plot"].setdefault("dialogue_flags", {})
	data["plot"].setdefault("event_flags",    {})
	data["plot"].setdefault("choices",        {})
	data["plot"].setdefault("special_data",   {})

	return data

## v1 → v2：存档结构重构。
## - 去除 scene.player_position（position 现在存于 entities.Judas.global_position）
## - 去除顶层 player 字典，玩家数据迁入 entities.Judas
## - 新增顶层 entities 字典
static func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	data["meta"]["version"] = 2

	# 将旧 player 字典 + scene.player_position 合并为 entities.Judas
	var player: Dictionary = data.get("player", {})
	var pos: Dictionary    = data.get("scene",  {}).get("player_position", { "x": 0.0, "y": 0.0 })
	if not data.has("entities"):
		data["entities"] = {}
	data["entities"]["Judas"] = {
		"hp":              player.get("hp",      100),
		"is_alive":        true,
		"global_position": pos,
		"stamina":         player.get("stamina", 100.0),
		"weapon":          player.get("weapon",  ""),
	}

	# 清理旧字段
	data.erase("player")
	if data.has("scene"):
		data["scene"].erase("player_position")

	data["scene"].setdefault("current_scene", "")

	return data
