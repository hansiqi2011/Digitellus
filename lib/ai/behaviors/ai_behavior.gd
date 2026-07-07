class_name AIBehavior
extends Node

## 行为包基类（Node，第二层）。
## 持有一个或多个 AIDecider（Resource），管理它们的生命周期与调用。
## 子类负责具体的状态机逻辑，对上层（KAsR03 等）提供统一的查询接口。
##
## 调用约定：
##   宿主在 _ready() 中调用 setup(...) 注入静态引用（target 等）。
##   宿主在 _physics_process 中调用 get_dir / get_wants_jump / get_wants_attack，
##   并将 host_position 作为参数传入。

# ══════════════════════════════════════════════════════════════
# 接口方法（虚方法，子类按需 override）
# ══════════════════════════════════════════════════════════════

## 返回本帧水平移动方向（-1.0 / 0.0 / +1.0）。
## host_position：宿主当前世界坐标，每帧由宿主传入。
func get_dir(_host_position: Vector2) -> float:
	return 0.0

## 返回本帧是否发出跳跃指令。
func get_wants_jump(_host_position: Vector2) -> bool:
	return false

## 返回本帧是否发出攻击指令。
func get_wants_attack(_host_position: Vector2) -> bool:
	return false
