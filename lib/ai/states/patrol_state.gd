class_name PatrolState
extends AIState

## 巡逻行为（Resource）。
## 在以 patrol_origin 为中心、patrol_range 为半径的范围内左右往返。
##
## 注意：_patrol_dir 是运行时状态。若多个敌人实例共享同一 PatrolState Resource，
## 方向状态会相互干扰。工厂构建时务必对此 Resource 调用 .duplicate()。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

func get_own_schema() -> Dictionary:
	return {
		"patrol_range": { "type": "float", "default": 200.0 },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 巡逻半径（px）。
@export var patrol_range: float = 200.0

## 巡逻中心 X 坐标（世界坐标），由行为包在 setup() 中推送。
var patrol_origin: float = 0.0

# ══════════════════════════════════════════════════════════════
# 运行时状态
# ══════════════════════════════════════════════════════════════

var _patrol_dir: int = 1

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_ORIGIN: Color = Color(1.0, 1.0, 0.0, 0.8)
const _COLOR_BOUNDARY: Color = Color(1.0, 0.5, 0.0, 0.6)
const _COLOR_RANGE_BAR: Color = Color(1.0, 1.0, 1.0, 0.25)
const _DEBUG_HEIGHT: float = 48.0

# ══════════════════════════════════════════════════════════════
# AIState 接口
# ══════════════════════════════════════════════════════════════

func tick(_delta: float, entity: Entity) -> void:
	var pos := entity.global_position
	var d := _get_dir(pos)
	entity.dir += d
	if d > 0.0:
		entity.facing_right = true
	elif d < 0.0:
		entity.facing_right = false

# ══════════════════════════════════════════════════════════════
# 内部逻辑
# ══════════════════════════════════════════════════════════════

func _get_dir(host_position: Vector2) -> float:
	if host_position.x >= patrol_origin + patrol_range:
		_patrol_dir = -1
	elif host_position.x <= patrol_origin - patrol_range:
		_patrol_dir = 1
	return float(_patrol_dir)

func draw_debug(canvas: CanvasItem, host_position: Vector2) -> void:
	var origin_local_x: float = patrol_origin - host_position.x
	var h: float = _DEBUG_HEIGHT

	# 范围横条（半透明矩形）
	canvas.draw_rect(
		Rect2(origin_local_x - patrol_range, -h, patrol_range * 2.0, h),
		_COLOR_RANGE_BAR
	)
	# 左边界竖线
	canvas.draw_line(
		Vector2(origin_local_x - patrol_range, 0.0),
		Vector2(origin_local_x - patrol_range, -h),
		_COLOR_BOUNDARY, 2.0
	)
	# 右边界竖线
	canvas.draw_line(
		Vector2(origin_local_x + patrol_range, 0.0),
		Vector2(origin_local_x + patrol_range, -h),
		_COLOR_BOUNDARY, 2.0
	)
	# 巡逻中心竖线
	canvas.draw_line(
		Vector2(origin_local_x, 0.0),
		Vector2(origin_local_x, -h - 12.0),
		_COLOR_ORIGIN, 2.0
	)
	# 巡逻中心顶部小横杠
	canvas.draw_line(
		Vector2(origin_local_x - 8.0, -h - 12.0),
		Vector2(origin_local_x + 8.0, -h - 12.0),
		_COLOR_ORIGIN, 2.0
	)
