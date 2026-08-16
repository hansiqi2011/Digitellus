class_name SaveSlot
extends RefCounted

## 单个存档槽的摘要信息，供存档选择 UI 展示。
## 不包含完整存档数据，仅包含足够展示的元信息。

## 槽编号（1~4）。
var slot_n: int = 0

## 是否为自动存档版本。
var is_auto: bool = false

## 存档文件是否存在。
var exists: bool = false

## 存档时的场景路径（如 "res://scenes/level_01.tscn"）。
var scene_path: String = ""

## 存档时的 Unix 时间戳。
var timestamp: int = 0

## 累计游戏时长（秒）。
var playtime: float = 0.0

## 存档格式版本号。
var version: int = 0

# ══════════════════════════════════════════════════════════════
# 工厂方法
# ══════════════════════════════════════════════════════════════

## 从完整存档 Dictionary 构建摘要。
static func from_dict(p_slot_n: int, p_is_auto: bool, data: Dictionary) -> SaveSlot:
	var ss       := SaveSlot.new()
	ss.slot_n    = p_slot_n
	ss.is_auto   = p_is_auto
	ss.exists    = true
	var meta: Dictionary  = data.get("meta",  {})
	var scene: Dictionary = data.get("scene", {})
	ss.version   = int(meta.get("version",   0))
	ss.timestamp = int(meta.get("timestamp", 0))
	ss.playtime  = float(meta.get("playtime", 0.0))
	ss.scene_path = str(scene.get("current_scene", ""))
	return ss

## 构建一个表示"槽为空"的摘要。
static func make_empty(p_slot_n: int, p_is_auto: bool) -> SaveSlot:
	var ss     := SaveSlot.new()
	ss.slot_n  = p_slot_n
	ss.is_auto = p_is_auto
	ss.exists  = false
	return ss

# ══════════════════════════════════════════════════════════════
# 展示辅助
# ══════════════════════════════════════════════════════════════

## 返回人类可读的时间戳字符串。
func timestamp_string() -> String:
	if not exists:
		return ""
	var dt := Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d %02d:%02d" % [
		dt["year"], dt["month"], dt["day"],
		dt["hour"], dt["minute"]
	]

## 返回人类可读的游戏时长字符串（hh:mm:ss）。
func playtime_string() -> String:
	if not exists:
		return ""
	var total := int(playtime)
	var h: int = total / 3600
	var m: int = (total % 3600) / 60
	var s: int = total % 60
	return "%02d:%02d:%02d" % [h, m, s]

## 返回文件名（不含路径）。
func filename() -> String:
	var suffix := "auto" if is_auto else "manual"
	return "slot_%d_%s.json" % [slot_n, suffix]

## 返回完整的 user:// 路径。
func filepath() -> String:
	return "user://saves/" + filename()
