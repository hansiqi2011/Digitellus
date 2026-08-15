class_name GuardState
extends AIState

## 守卫行为（Resource）。
## 原地静止，保持固定朝向（guard_facing_right）。
## 与 IdleState 的区别：有语义明确的"守卫方向"概念，
## 宿主可通过 apply_facing(host) 在切换回 guard Phase 时恢复朝向。

# ══════════════════════════════════════════════════════════════
# 配置参数（由 AIEntityFactory 写入）
# ══════════════════════════════════════════════════════════════

func get_own_schema() -> Dictionary:
	return {
		"guard_facing_right": { "type": "bool", "default": true },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 守卫时的朝向。true = 朝右，false = 朝左。
@export var guard_facing_right: bool = true

# ══════════════════════════════════════════════════════════════
# Debug Draw 颜色常量
# ══════════════════════════════════════════════════════════════

const _COLOR_GUARD: Color = Color(0.2, 0.9, 0.4, 0.5)    # 绿色半透明：守卫标记
const _COLOR_GUARD_RIM: Color = Color(0.2, 0.9, 0.4, 0.9) # 绿色实线：外框
const _TICK_SIZE: float = 12.0

# ══════════════════════════════════════════════════════════════
# AIState 接口
# ══════════════════════════════════════════════════════════════

## 守卫状态不输出移动方向（dir = 0），只维持静止。
## 朝向恢复由 AIBehavior._on_enter_phase() 调用 apply_facing() 完成。
func tick(_delta: float, _entity: Entity) -> void:
	pass  # dir 保持 0，entity 不移动

# ══════════════════════════════════════════════════════════════
# 辅助方法
# ══════════════════════════════════════════════════════════════

## 将宿主 Entity 的朝向恢复为守卫方向。
## 由行为包在切换回 guard Phase 时调用。
func apply_facing(host: Entity) -> void:
	host.facing_right = guard_facing_right

# ══════════════════════════════════════════════════════════════
# Debug Draw
# ══════════════════════════════════════════════════════════════

## 绘制守卫标记：菱形 + 方向小箭头。
## 整体上移，避免被宿主 Polygon2D 遮挡。
func draw_debug(canvas: CanvasItem, _host_position: Vector2) -> void:
	# 偏移量：将标记绘制在宿主头顶上方
	const OFFSET := Vector2(0.0, -52.0)

	# 菱形
	var pts := PackedVector2Array([
		OFFSET + Vector2(0.0, -_TICK_SIZE),
		OFFSET + Vector2(_TICK_SIZE, 0.0),
		OFFSET + Vector2(0.0, _TICK_SIZE),
		OFFSET + Vector2(-_TICK_SIZE, 0.0),
	])
	canvas.draw_colored_polygon(pts, _COLOR_GUARD)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), _COLOR_GUARD_RIM, 1.5)

	# 朝向箭头
	var arrow_x := _TICK_SIZE * 1.5 if guard_facing_right else -_TICK_SIZE * 1.5
	canvas.draw_line(OFFSET, OFFSET + Vector2(arrow_x, 0.0), _COLOR_GUARD_RIM, 1.5)
	var tip := OFFSET + Vector2(arrow_x, 0.0)
	var sign_x := 1.0 if guard_facing_right else -1.0
	canvas.draw_line(tip, tip + Vector2(-sign_x * 5.0, -5.0), _COLOR_GUARD_RIM, 1.5)
	canvas.draw_line(tip, tip + Vector2(-sign_x * 5.0, 5.0), _COLOR_GUARD_RIM, 1.5)
