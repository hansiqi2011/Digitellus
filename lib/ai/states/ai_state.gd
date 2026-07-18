class_name AIState
extends Resource

## 底层 AI 状态基类（Resource）。
## 纯计算，无场景树依赖，无主动 _process。
## 所有具体决策器继承此类并 override 接口方法。
##
## 参数（patrol_range 等）通过 @export 暴露到 Inspector，
## 或在运行时由行为包（AIBehavior）注入。
## 运行时状态（如 _patrol_dir）定义在子类中，注意避免多实例共享同一 Resource：
## 若需要多个敌人独立运行，请在行为包 _ready() 中对 Resource 调用 .duplicate()。

# ══════════════════════════════════════════════════════════════
# 接口方法（虚方法，子类按需 override）
# ══════════════════════════════════════════════════════════════

## 该状态激活时使用的攻击模式 ID。
## 空字符串 = 禁止攻击；非空字符串 = 切换到对应 AttackMode。
## 由 AIEntityFactory 从 JSON "attack_mode_id" 字段注入。
## 默认 "default"，向后兼容（Entity 初始化时会注册名为 "default" 的基础模式）。
var attack_mode_id: String = "default"

## 返回本帧水平移动方向（-1.0 / 0.0 / +1.0）。
## host_position：宿主当前世界坐标。
func get_dir(_host_position: Vector2) -> float:
	return 0.0

## 返回本帧是否发出跳跃指令。
func get_wants_jump(_host_position: Vector2) -> bool:
	return false

## 返回本帧是否发出攻击指令。
func get_wants_attack(_host_position: Vector2) -> bool:
	return false

## 绘制调试图形。由宿主 _draw() 中调用，将 self（CanvasItem）和当前世界坐标传入。
## 子类按需 override，默认无绘制。
func draw_debug(_canvas: CanvasItem, _host_position: Vector2) -> void:
	pass
