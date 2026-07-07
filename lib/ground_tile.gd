extends Node2D

# 地面尺寸（需与碰撞体一致）
const TILE_W := 2048.0
const TILE_H := 64.0
# 格子间距（px）
const GRID_STEP := 64.0

const COLOR_BG   := Color(0.55, 0.40, 0.20, 1.0)  # 深棕底色
const COLOR_LINE := Color(0.75, 0.58, 0.32, 1.0)  # 浅棕格线

func _draw() -> void:
	# 绘制底色矩形
	draw_rect(Rect2(-TILE_W / 2.0, -TILE_H / 2.0, TILE_W, TILE_H), COLOR_BG)
	# 绘制等间距竖线（格子纹路，移动时可见位移）
	var x := -TILE_W / 2.0
	while x <= TILE_W / 2.0:
		draw_line(Vector2(x, -TILE_H / 2.0), Vector2(x, TILE_H / 2.0), COLOR_LINE, 1.0)
		x += GRID_STEP
