@tool
class_name ComboState
extends Resource

@export var state_id: StringName = &""
@export var behavior: ComboBehavior = null
@export var transitions: Array[ComboTransition] = []
@export_range(0.0, 60.0, 0.01) var timeout: float = 0.0
@export var unlock_id: StringName = &""

## 仅供编辑器持久化画布布局，不参与运行时决策。
@export_storage var editor_position: Vector2 = Vector2.ZERO
