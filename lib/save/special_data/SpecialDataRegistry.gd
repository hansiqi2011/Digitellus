class_name SpecialDataRegistry
extends RefCounted

## special_data 键名 → 类 的全局注册表。
##
## 新增 SpecialData 子类时：
##   1. 创建子类文件（继承 SpecialData）。
##   2. 在此处的 REGISTRY 中添加一行。
##
## save_all / load_all 由 SaveData 调用，无需手动调用。

const REGISTRY: Dictionary = {
	"main_trust": preload("res://lib/save/special_data/MainTrustData.gd"),
}

## 将所有已注册的 SpecialData 实例序列化到 Dictionary。
## store：{ key: SpecialData instance }（运行时持有）
static func save_all(store: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in REGISTRY:
		if store.has(key) and store[key] is SpecialData:
			out[key] = (store[key] as SpecialData).save_state()
	return out

## 从 Dictionary 恢复所有已注册的 SpecialData 实例。
## 返回新的 store Dictionary。
static func load_all(data: Dictionary) -> Dictionary:
	var store: Dictionary = {}
	for key in REGISTRY:
		var script = REGISTRY[key]
		var instance: SpecialData = script.new()
		if data.has(key) and data[key] is Dictionary:
			instance.load_state(data[key])
		store[key] = instance
	return store

## 获取或创建指定键的 SpecialData 实例（从 store 中取，不存在则新建）。
static func get_or_create(store: Dictionary, key: String) -> SpecialData:
	if store.has(key) and store[key] is SpecialData:
		return store[key] as SpecialData
	if not REGISTRY.has(key):
		push_error("SpecialDataRegistry: unknown key '%s'" % key)
		return null
	var instance: SpecialData = REGISTRY[key].new()
	store[key] = instance
	return instance
