class_name SaveData
extends RefCounted

## 运行时存档数据容器。
##
## 持有当前游戏所有需要持久化的数据，分属六个子字典：
##   meta     - 存档元信息（版本、时间戳、游戏时长）
##   scene    - 当前场景路径
##   entities - 场景中所有 Entity 的运行时状态 { node_name: { ...fields } }
##   weapons  - 所有武器的适配度/解锁状态 { weapon_id: { ...affinity } }
##   plot     - 剧情数据（对话标志、事件标志、选择记录、special_data）
##
## collect()  从场景树注册的可存档节点收集当前状态。
## apply()    将数据还原到场景树（切换场景后调用）。
## to_dict()  序列化为可 JSON 化的 Dictionary。
## from_dict() 从 Dictionary 反序列化。

const CURRENT_VERSION: int = 2

# ══════════════════════════════════════════════════════════════
# 数据属性
# ══════════════════════════════════════════════════════════════

var meta: Dictionary     = {}
var scene: Dictionary    = {}
var entities: Dictionary = {}   ## { node_name: { ...save_schema fields } }
var weapons: Dictionary  = {}   ## { weapon_id: { ...affinity save_schema } }
var plot: Dictionary     = {}

## plot.special_data 的运行时实例存储。{ key: SpecialData }
## 序列化时通过 SpecialDataRegistry.save_all() 转为字典。
var _special_data_store: Dictionary = {}

# ══════════════════════════════════════════════════════════════
# 工厂方法
# ══════════════════════════════════════════════════════════════

## 创建一个空的新存档数据容器（新游戏用）。
## 运行时状态（hp、position 等）不再写死默认值——
## SaveSystem.new_game() 切换到初始场景后，
## 节点以场景默认位置/配置出生，再由 collect() 收集实际状态写入存档。
static func make_default(initial_scene: String) -> SaveData:
	var sd := SaveData.new()
	sd.meta = {
		"version":   CURRENT_VERSION,
		"timestamp": int(Time.get_unix_time_from_system()),
		"playtime":  0.0,
	}
	sd.scene    = { "current_scene": initial_scene }
	sd.entities = {}
	sd.weapons  = {}
	sd.plot = {
		"dialogue_flags": {},
		"event_flags":    {},
		"choices":        {},
		"special_data":   {},
	}
	sd._special_data_store = SpecialDataRegistry.load_all({})
	return sd

# ══════════════════════════════════════════════════════════════
# 收集 / 还原
# ══════════════════════════════════════════════════════════════

## 从已注册的可存档节点收集当前游戏状态。
## saveables: 场景基类注册表中的节点列表。
## current_scene_path: 当前场景的 res:// 路径。
func collect(saveables: Array, current_scene_path: String, playtime_delta: float) -> void:
	# meta
	meta["version"]   = CURRENT_VERSION
	meta["timestamp"] = int(Time.get_unix_time_from_system())
	meta["playtime"]  = float(meta.get("playtime", 0.0)) + playtime_delta

	# scene
	scene["current_scene"] = current_scene_path

	# 从各节点收集
	for node in saveables:
		if not is_instance_valid(node):
			continue
		if not node.has_method("save_state"):
			continue
		var state: Dictionary = node.call("save_state")
		_merge_node_state(state)

	# special_data 序列化
	plot["special_data"] = SpecialDataRegistry.save_all(_special_data_store)

## 将数据还原到各节点（切换到存档场景后调用）。
func apply(saveables: Array) -> void:
	for node in saveables:
		if not is_instance_valid(node):
			continue
		if not node.has_method("load_state"):
			continue
		node.call("load_state", self)

# ══════════════════════════════════════════════════════════════
# 序列化
# ══════════════════════════════════════════════════════════════

func to_dict() -> Dictionary:
	var p := plot.duplicate(true)
	p["special_data"] = SpecialDataRegistry.save_all(_special_data_store)
	return {
		"meta":     meta.duplicate(),
		"scene":    scene.duplicate(),
		"entities": entities.duplicate(true),
		"weapons":  weapons.duplicate(true),
		"plot":     p,
	}

func from_dict(data: Dictionary) -> void:
	meta     = data.get("meta",     {}).duplicate()
	scene    = data.get("scene",    {}).duplicate()
	entities = data.get("entities", {}).duplicate(true)
	weapons  = data.get("weapons",  {}).duplicate(true)
	plot     = data.get("plot",     {}).duplicate(true)
	# 反序列化 special_data 实例
	var sd_raw: Dictionary = plot.get("special_data", {})
	_special_data_store = SpecialDataRegistry.load_all(sd_raw)

# ══════════════════════════════════════════════════════════════
# special_data 便捷访问
# ══════════════════════════════════════════════════════════════

## 获取指定键的 SpecialData 实例，不存在则新建。
func get_special(key: String) -> SpecialData:
	return SpecialDataRegistry.get_or_create(_special_data_store, key)

## 便捷方法：获取主线信赖值实例。
func get_main_trust() -> MainTrustData:
	return get_special("main_trust") as MainTrustData

# ══════════════════════════════════════════════════════════════
# plot 便捷方法
# ══════════════════════════════════════════════════════════════

func set_dialogue_flag(dialogue_id: String, value: bool = true) -> void:
	if not plot.has("dialogue_flags"):
		plot["dialogue_flags"] = {}
	plot["dialogue_flags"][dialogue_id] = value

func get_dialogue_flag(dialogue_id: String) -> bool:
	return plot.get("dialogue_flags", {}).get(dialogue_id, false)

func set_event_flag(event_name: String, value: bool = true) -> void:
	if not plot.has("event_flags"):
		plot["event_flags"] = {}
	plot["event_flags"][event_name] = value

func get_event_flag(event_name: String) -> bool:
	return plot.get("event_flags", {}).get(event_name, false)

func record_choice(dialogue_id: String, choice) -> void:
	if not plot.has("choices"):
		plot["choices"] = {}
	if not plot["choices"].has(dialogue_id):
		plot["choices"][dialogue_id] = []
	plot["choices"][dialogue_id].append(choice)

func get_choices(dialogue_id: String) -> Array:
	return plot.get("choices", {}).get(dialogue_id, [])

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════

## 将节点的 save_state() 返回值按约定键合并到对应字段。
## 节点的 save_state() 应返回包含以下可选键的 Dictionary：
##   "entities" → 合并到 self.entities（{ node_name: { ...fields } }）
##   "weapons"  → 合并到 self.weapons（{ weapon_id: { ...affinity } }）
##   "plot"     → 合并到 self.plot（对话标志等）
func _merge_node_state(state: Dictionary) -> void:
	if state.has("entities"):
		for node_name in state["entities"]:
			entities[node_name] = state["entities"][node_name]
	if state.has("weapons"):
		for wid in state["weapons"]:
			weapons[wid] = state["weapons"][wid]
	if state.has("plot"):
		var p: Dictionary = state["plot"]
		if p.has("dialogue_flags"):
			if not plot.has("dialogue_flags"):
				plot["dialogue_flags"] = {}
			plot["dialogue_flags"].merge(p["dialogue_flags"], true)
		if p.has("event_flags"):
			if not plot.has("event_flags"):
				plot["event_flags"] = {}
			plot["event_flags"].merge(p["event_flags"], true)
		if p.has("choices"):
			if not plot.has("choices"):
				plot["choices"] = {}
			for dlg_id in p["choices"]:
				if not plot["choices"].has(dlg_id):
					plot["choices"][dlg_id] = []
				for c in p["choices"][dlg_id]:
					plot["choices"][dlg_id].append(c)
