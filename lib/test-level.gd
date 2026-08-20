extends "res://scenes/base.gd"

# 每块地面砖的宽度（像素），需与场景中 ColorRect 宽度保持一致
const TILE_WIDTH := 2048.0
# 摄像机相对玩家的 Y 轴偏移，负值表示在玩家头顶上方
const CAM_OFFSET_Y := -100.0

## 一键开关所有 debug draw（HitArea 碰撞形状 + 敌人 AI 行为图形）。
@export var show_debug: bool = true:
	set(value):
		show_debug = value
		if is_inside_tree():
			_apply_debug(value)

## 开关 HitArea body_entered / body_exited 事件日志。
@export var log_hit_area_events: bool = false:
	set(value):
		log_hit_area_events = value
		Entity.hit_area_log_enabled = value

## 要在 HUD 中显示状态的实体列表，在 Inspector 中设置。
## 元素为场景内节点路径，顺序即 HUD 显示顺序。
@export var hud_entities: Array[NodePath] = []

@onready var player: CharacterBody2D = $Judas
@onready var camera: Camera2D = $Camera2D
@onready var tile_a: StaticBody2D = $InfiniteGround/TileA
@onready var tile_b: StaticBody2D = $InfiniteGround/TileB
@onready var hud: Label = $HUD/StatsLabel
@onready var background: Sprite2D = $Background
@onready var pause_menu = $PauseMenu
@onready var dialogue: DialogueDisplay = $DialogueDisplay
@onready var btn_test_dialogue: Button = $HUD/BtnTestDialogue

func _ready() -> void:
	super._ready()
	_apply_debug(show_debug)
	Entity.hit_area_log_enabled = log_hit_area_events

	# 将 hud_entities 列表中的节点注册到 HUD
	for node_path in hud_entities:
		var node := get_node_or_null(node_path)
		if node is Entity:
			hud.register_entity(node as Entity)

	# 连接对话信号
	dialogue.dialogue_ended.connect(_on_dialogue_ended)
	dialogue.event_triggered.connect(_on_dialogue_event)

	# 测试对话按钮
	btn_test_dialogue.pressed.connect(func():
		start_dialogue("res://data/plots/dialogues/test!.dgtl.dlg")
	)

## 触发对话。path：res:// 路径，指向 .dgtl.dlg 文件。
func start_dialogue(path: String) -> void:
	dialogue.start(path)

func _on_dialogue_ended() -> void:
	pass  # 对话结束后的逻辑在此扩展

func _on_dialogue_event(_event_name: String) -> void:
	pass  # 处理 % 语句触发的事件，在此扩展

func _apply_debug(enabled: bool) -> void:
	# 敌人 AI 行为图形由各 Enemy 节点的 show_ai_debug 控制
	# 攻击范围圆由 Entity._draw() 手绘，无需 debug_collisions_hint
	for node in get_children():
		if node is Enemy:
			(node as Enemy).show_ai_debug = enabled

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if event is InputEventKey and event.is_action_pressed("ui_cancel") and not event.echo:
		pause_menu.toggle()

func _process(_delta: float) -> void:
	# 摄像机水平跟随玩家，Y 轴锁定为玩家头顶固定偏移（不随跳跃抖动）
	camera.global_position = Vector2(player.global_position.x, player.global_position.y + CAM_OFFSET_Y)
	# 背景跟随相机，始终铺满视口（Sprite2D 以中心为原点，与相机对齐）
	background.global_position = camera.global_position

	# 无限地面：将移出视野的砖块挪到另一侧
	# _reposition_tile(tile_a, tile_b)
	# _reposition_tile(tile_b, tile_a)

func _reposition_tile(tile: StaticBody2D, other: StaticBody2D) -> void:
	var px := player.global_position.x
	if tile.global_position.x < px - TILE_WIDTH:
		tile.global_position.x = other.global_position.x + TILE_WIDTH
	elif tile.global_position.x > px + TILE_WIDTH:
		tile.global_position.x = other.global_position.x - TILE_WIDTH
