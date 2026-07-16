extends "res://scenes/base.gd"

# 每块地面砖的宽度（像素），需与场景中 ColorRect 宽度保持一致
const TILE_WIDTH := 2048.0
# 摄像机相对玩家的 Y 轴偏移，负值表示在玩家头顶上方
const CAM_OFFSET_Y := -100.0

## 一键开关所有 debug draw（HitArea 碰撞形状 + 敌人 AI 行为图形）。
@export var show_debug: bool = true :
	set(value):
		show_debug = value
		if is_inside_tree():
			_apply_debug(value)

## 开关 HitArea body_entered / body_exited 事件日志。
@export var log_hit_area_events: bool = false :
	set(value):
		log_hit_area_events = value
		Entity.hit_area_log_enabled = value

@onready var player: CharacterBody2D = $Judas
@onready var camera: Camera2D = $Camera2D
@onready var tile_a: StaticBody2D = $InfiniteGround/TileA
@onready var tile_b: StaticBody2D = $InfiniteGround/TileB
@onready var hud: Label = $HUD/StatsLabel
@onready var background: Sprite2D = $Background

func _ready() -> void:
	_apply_debug(show_debug)
	Entity.hit_area_log_enabled = log_hit_area_events

	# 注册需要显示在 HUD 上的 Entity，顺序即显示顺序
	hud.register_entity($Judas, "Judas")
	hud.register_entity($'KAsR-03', "KAsR-03")
	# hud.register_entity($'KAsR-04', "KAsR-04")

func _apply_debug(enabled: bool) -> void:
	# HitArea / CollisionShape2D 的显示由引擎全局 hint 控制
	get_tree().debug_collisions_hint = enabled
	# 敌人 AI 行为图形由各 Enemy 节点的 show_movement_debug 控制
	for node in get_children():
		if node is Enemy:
			(node as Enemy).show_movement_debug = enabled

func _process(_delta: float) -> void:
	# 摄像机水平跟随玩家，Y 轴锁定为玩家头顶固定偏移（不随跳跃抖动）
	camera.global_position = Vector2(player.global_position.x, player.global_position.y + CAM_OFFSET_Y)
	# 背景跟随相机，始终铺满视口（Sprite2D 以中心为原点，与相机对齐）
	background.global_position = camera.global_position

	# 无限地面：将移出视野的砖块挪到另一侧
	_reposition_tile(tile_a, tile_b)
	_reposition_tile(tile_b, tile_a)

func _reposition_tile(tile: StaticBody2D, other: StaticBody2D) -> void:
	var px := player.global_position.x
	if tile.global_position.x < px - TILE_WIDTH:
		tile.global_position.x = other.global_position.x + TILE_WIDTH
	elif tile.global_position.x > px + TILE_WIDTH:
		tile.global_position.x = other.global_position.x - TILE_WIDTH
