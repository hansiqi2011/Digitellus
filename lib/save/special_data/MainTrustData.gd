class_name MainTrustData
extends SpecialData

## 主线信赖值。
## 仅限主线流程，不显示给玩家，影响最终结局。
## 键名："main_trust"（见 SpecialDataRegistry）

const VERSION: int = 1

## 信赖值（整数，正负均可，无硬性上下限）。
var value: int = 0

func save_state() -> Dictionary:
	return {
		"version": VERSION,
		"value":   value,
	}

func load_state(data: Dictionary) -> void:
	value = int(data.get("value", 0))

## 增加信赖值（可传负值以减少）。
func add(amount: int) -> void:
	value += amount

## 重置为初始值。
func reset() -> void:
	value = 0
