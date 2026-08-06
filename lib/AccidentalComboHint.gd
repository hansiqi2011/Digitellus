class_name AccidentalComboHint
extends Node2D

## 意外触发连招时，显示在玩家头顶的"灯泡"占位视觉提示。
##
## 使用方式：
##   作为 Player 的子节点添加到场景中。
##   Player 在 _on_accidental_trigger() 中调用 show_hint()。
##
## 占位实现：
##   使用纯代码绘制圆形 + 矩形模拟灯泡图案。
##   正式美术资源就位后，替换为 Sprite2D + AnimationPlayer 即可。

# ══════════════════════════════════════════════════════════════
# 配置
# ══════════════════════════════════════════════════════════════

## 提示显示时长（秒）。
@export var display_duration: float = 1.2

## 灯泡相对角色的偏移（通常在头顶）。
@export var offset: Vector2 = Vector2(0.0, -80.0)

## 灯泡颜色。
@export var bulb_color: Color = Color(1.0, 0.95, 0.3, 1.0)

## 淡出时长（秒）。
@export var fade_duration: float = 0.3

# ══════════════════════════════════════════════════════════════
# 内部状态
# ══════════════════════════════════════════════════════════════

var _timer: float = 0.0
var _visible_hint: bool = false
var _tween: Tween = null

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	position = offset
	modulate.a = 0.0
	visible = false

func _process(delta: float) -> void:
	if not _visible_hint:
		return
	_timer -= delta
	if _timer <= 0.0:
		_start_fade_out()

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 显示灯泡提示。每次调用重置计时器。
func show_hint() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

	visible = true
	modulate.a = 1.0
	_visible_hint = true
	_timer = display_duration
	queue_redraw()

# ══════════════════════════════════════════════════════════════
# 绘制（占位灯泡图案）
# ══════════════════════════════════════════════════════════════

func _draw() -> void:
	# 灯泡球体
	draw_circle(Vector2.ZERO, 10.0, bulb_color)
	# 灯泡底座（矩形）
	draw_rect(Rect2(-4.0, 9.0, 8.0, 5.0), bulb_color.darkened(0.2))
	# 外轮廓
	draw_arc(Vector2.ZERO, 10.5, 0.0, TAU, 24, Color(0.8, 0.7, 0.0, 0.8), 1.5)

# ══════════════════════════════════════════════════════════════
# 内部
# ══════════════════════════════════════════════════════════════

func _start_fade_out() -> void:
	_visible_hint = false
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	_tween.tween_callback(func(): visible = false)
