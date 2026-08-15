class_name Phase
extends Resource

## 行为有向图中的节点（Phase）。
##
## SCHEMA 仅覆盖可直接赋值的字段（movement_mode_id / attack_mode_id）。
## states 是多态数组，由 AIEntityFactory._build_phase() 单独处理。

func get_own_schema() -> Dictionary:
	return {
		"movement_mode_id": { "type": "String", "default": "" },
		"attack_mode_id":   { "type": "String", "default": "" },
	}

func get_schema() -> Dictionary:
	return get_own_schema()

## 行为有向图中的节点（Phase）。
## 每个 Phase 是一个信息综合体，描述"处于此阶段时应激活什么模式、并行运行哪些 State"。
##
## 当 AIBehavior 切换到某个 Phase 时：
##   1. movement_mode_id 写入 Entity（"" = 不切换）
##   2. attack_mode_id   写入 Entity（"" = 不切换，"none" = 禁用攻击）
##   3. _current_phase.states 中所有 AIState 在每帧无条件并行执行

## 进入此 Phase 时切换到的移动模式。空字符串 = 不切换。
@export var movement_mode_id: String = ""

## 进入此 Phase 时切换到的攻击模式。
## ""     = 不切换（保持当前模式）
## 其他值 = 切换到对应 AttackMode，更新攻击参数（damage/range/windup/angle）
## 注意：是否尝试攻击由 Phase.states 中是否存在 MeleeAttackState 决定，
##       而非由此字段控制。
@export var attack_mode_id: String = ""

## 此 Phase 中并行执行的 AIState 列表（无条件、无顺序依赖）。
@export var states: Array[AIState] = []
