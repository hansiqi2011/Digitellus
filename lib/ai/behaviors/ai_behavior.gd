class_name AIBehavior
extends Node

## 行为包基类（Node，第二层）。
##
## 新架构：behavior 主控模式。
## behavior 作为 Entity 的子节点，在自己的 _physics_process 中
## 直接读取 / 修改宿主 Entity 的属性（如 dir、facing_right），
## 或直接调用宿主方法（如 do_attack()）。
## Entity 无需感知 behavior 的存在，只负责物理积分。
##
## 时序保证：
##   behavior 节点的 physics_process_priority 默认为 0，
##   Entity（CharacterBody2D）的 physics_process_priority 设为 1，
##   确保 behavior 先于 Entity 执行 _physics_process，
##   Entity 读取到的 dir 等属性是本帧 behavior 写入的最新值。
##
## 调用约定：
##   工厂调用 setup_behavior(entity, cfg) 注入宿主引用和配置。
##   子类在 _physics_process 中直接操作 _entity。

# ══════════════════════════════════════════════════════════════
# 运行时引用
# ══════════════════════════════════════════════════════════════

## 宿主 Entity 引用，由 setup_behavior() 注入。
var _entity: Entity = null

# ══════════════════════════════════════════════════════════════
# 接口方法（虚方法，子类按需 override）
# ══════════════════════════════════════════════════════════════

## 注入宿主引用和配置，由工厂在 add_child 后调用。
## entity：宿主 Entity 节点。
## cfg：JSON 中该 behavior 的配置字典（含 target_node 等运行时引用）。
func setup_behavior(entity: Entity, cfg: Dictionary) -> void:
	_entity = entity
	_on_setup(cfg)

## 子类 override：处理 setup 时的具体注入逻辑。
func _on_setup(_cfg: Dictionary) -> void:
	pass

## Debug 绘制（由宿主 _draw() 调用）。子类按需 override。
func draw_debug(_canvas: CanvasItem, _host_position: Vector2) -> void:
	pass
