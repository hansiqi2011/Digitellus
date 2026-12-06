class_name ComboState
extends Resource

@export var state_id: StringName = &""
@export var behavior: ComboBehavior = null
@export var transitions: Array[ComboTransition] = []
@export_range(0.0, 60.0, 0.01) var timeout: float = 0.0
@export var unlock_id: StringName = &""
