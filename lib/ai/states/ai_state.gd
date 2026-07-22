class_name AIState
extends Resource

## AI State 基类 —— 极简的每帧行为单元。
##
## 职责：只负责"每帧做什么"，通过 tick() 直接操作 entity。
## 不携带任何 mode 信息（movement_mode / attack_mode 由 Phase 统一管理）。
##
## 子类示例：
##   PatrolState    → entity.dir += get_dir(entity.global_position)
##   ChaseState     → entity.dir += sign(target.x - entity.x)
##   MeleeAttackState → is_in_range() → entity.try_attack()

## 每帧执行，由 Phase 调用。entity 为宿主 Entity 引用。
## 子类 override 以实现具体行为。
func tick(_delta: float, _entity: Entity) -> void:
	pass
