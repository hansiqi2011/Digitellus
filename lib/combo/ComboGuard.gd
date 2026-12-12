@tool
class_name ComboGuard
extends Resource

## 纯判断，不得修改 runtime、event 或游戏状态。
func is_satisfied(_runtime: ComboRuntime, _event: ComboEvent) -> bool:
	return false
