class_name MovementBehaviorBase
extends AIBehavior

## 移动行为包抽象基类（Node，第二层）。
## 所有具体移动行为包继承此类。
##
## 定义统一接口：
##   - setup(target_node, origin_x)：由宿主 _ready() 调用，注入目标和初始坐标
##   - get_current_behavior_name()：返回当前实际行为名，供 HUD 读取
##   - draw_debug(canvas, host_position)：由宿主 _draw() 调用
##
## 信号 mode_changed(new_mode) 在状态切换时发出，
## new_mode 为语义正确的行为名（如 "patrol"、"idle"、"chase"）。

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 状态切换完成后通知宿主。
## new_mode 为切换后的实际行为名（"patrol"/"idle"/"chase" 等）。
signal mode_changed(new_mode: String)

# ══════════════════════════════════════════════════════════════
# 接口方法（虚方法，子类必须 override）
# ══════════════════════════════════════════════════════════════

## 注入追击目标和初始坐标。由宿主 _ready() 在行为包挂载后调用。
func setup(_target_node: Node2D, _origin_x: float) -> void:
	pass

## 返回当前激活状态的行为名称（如 "patrol"、"idle"、"chase"）。
func get_current_behavior_name() -> String:
	return ""
