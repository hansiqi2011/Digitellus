extends Node2D

# 拖尾点的存活时间（秒）——越长淡出越慢
const LIFETIME    := 2.5
# 每隔多少秒记录一个新拖尾点
const INTERVAL    := 0.03
# 拖尾点的最大半径（px）
const MAX_RADIUS  := 4.0
# 拖尾颜色（与 Judas 蓝色一致）
const COLOR       := Color(0.267, 0.533, 1.0)

# 每个元素：{ pos: Vector2, age: float }
var _points: Array = []
var _timer: float  = 0.0

# 拖尾点的发射原点：Judas 底部中心，相对 Judas 局部坐标
# Judas 的 Polygon2D 底边 Y = +32
const _EMIT_OFFSET := Vector2(0.0, 32.0)

func _process(delta: float) -> void:
	# 更新所有点的年龄，移除过期点
	var i := _points.size() - 1
	while i >= 0:
		_points[i].age += delta
		if _points[i].age >= LIFETIME:
			_points.remove_at(i)
		i -= 1

	# 按间隔记录新点（世界坐标）
	_timer += delta
	if _timer >= INTERVAL:
		_timer = 0.0
		var world_pos: Vector2 = get_parent().global_position + _EMIT_OFFSET
		_points.append({ "pos": world_pos, "age": 0.0 })

	queue_redraw()

func _draw() -> void:
	for pt in _points:
		# 0.0 = 新生（不透明）→ 1.0 = 即将消亡（完全透明）
		var t: float = pt.age / LIFETIME
		var alpha  := 1.0 - t
		var radius := MAX_RADIUS * (1.0 - t * 0.5)  # 半径随时间略微收缩
		# _draw 使用局部坐标，需将世界坐标转换回来
		var local_pos: Vector2 = to_local(pt.pos)
		draw_circle(local_pos, radius, Color(COLOR.r, COLOR.g, COLOR.b, alpha))
