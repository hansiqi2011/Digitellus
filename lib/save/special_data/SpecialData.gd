class_name SpecialData
extends RefCounted

## plot.special_data 条目的基类。
##
## 每个 SpecialData 子类对应 special_data 字典中的一个键，
## 键名由 SpecialDataRegistry 集中管理。
##
## 子类需要：
##   1. 在 SpecialDataRegistry.REGISTRY 中注册键名 → 类的映射。
##   2. 实现 save_state() 返回可 JSON 序列化的 Dictionary。
##   3. 实现 load_state(data) 从 Dictionary 恢复状态。
##   4. 声明 VERSION 常量，供 SaveMigrator 检测版本变化。

## 数据版本号。子类在修改存档结构时递增此值。
const VERSION: int = 1

## 将当前状态序列化为 Dictionary（含 "version" 字段）。
func save_state() -> Dictionary:
	push_error("SpecialData.save_state() not implemented in %s" % get_script().resource_path)
	return { "version": VERSION }

## 从 Dictionary 恢复状态。
func load_state(_data: Dictionary) -> void:
	push_error("SpecialData.load_state() not implemented in %s" % get_script().resource_path)
