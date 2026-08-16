# Digitellus 战斗机制说明

> 本文档描述当前已实现的战斗系统，供开发者参考。  
> 美术与动画尚为占位符，以下所有机制在逻辑层面均已完整运行。

---

## 目录

1. [实体状态机](#1-实体状态机)
2. [攻击模式参数](#2-攻击模式参数)
3. [命中判定](#3-命中判定)
4. [格挡（Parry）](#4-格挡parry)
5. [击退](#5-击退)
6. [硬直（Stun）](#6-硬直stun)
7. [伤害与死亡](#7-伤害与死亡)
8. [玩家输入与攻击操作](#8-玩家输入与攻击操作)
9. [武器系统](#9-武器系统)
10. [连击系统](#10-连击系统)
11. [武器熟练度与解锁系统](#11-武器熟练度与解锁系统)
12. [敌人 AI 战斗行为](#12-敌人-ai-战斗行为)

---

## 1. 实体状态机

所有战斗实体（玩家、敌人）共用同一套攻击状态机（`EntityState`），共 6 个状态：

```
IDLE ──────► WINDUP ──────► SWING ──────► COOLDOWN ──────► IDLE
                │                │
                │        (格挡成功时，对方进入)
                │                ▼
                └──────────── PARRIED
                                        ↕ (任意时刻可被强制进入)
                                     STUNNED
```

| 状态 | 说明 |
|---|---|
| `IDLE` | 待机，可接受攻击指令 |
| `WINDUP` | 攻击前摇，持续 `windup` 秒；结束瞬间触发格挡判定 |
| `SWING` | 攻击有效帧，每物理帧执行命中扫描 |
| `COOLDOWN` | 攻击后摇，持续 `cooldown` 秒；冷却结束后回到 `IDLE` |
| `PARRIED` | 被格挡，持续 `parried_duration` 秒；此时间通常长于普通冷却 |
| `STUNNED` | 硬直，由 `_stun_timer` 驱动；锁定所有输入和攻击，物理照常运行 |

> **优先级**：`STUNNED` 可在任意时刻覆盖其他状态，硬直结束后强制回到 `IDLE`。

---

## 2. 攻击模式参数

每次攻击由一个 `AttackMode` Resource 参数化定义（`lib/AttackMode.gd`）：

| 参数 | 类型 | 说明 |
|---|---|---|
| `damage` | int | 基础伤害值 |
| `range` | float | 命中判定半径（像素） |
| `angle` | float | 命中扇形的**总**张角（弧度），支持 `PI`、`TAU` 表达式 |
| `windup` | float | 前摇持续时间（秒），为 `0.0` 时直接进入 SWING |
| `swing` | float | 攻击有效帧持续时间（秒） |
| `cooldown` | float | 后摇持续时间（秒） |
| `parried_duration` | float | 被格挡时的锁定时长（秒） |
| `knockback` | KnockbackData | 命中时施加的击退参数，见[击退](#5-击退)一节 |

武器的每种攻击动作（`slash_horizontal`、`slash_down`、`thrust`）各自拥有独立的 `AttackMode` 实例，可以有完全不同的参数。

---

## 3. 命中判定

`SWING` 阶段内，每物理帧执行一次扇形区域扫描（`entity.gd:_execute_attack_frame()`）：

1. 以实体中心为圆心，`range` 为半径，对目标物理层（`hit_area_mask`）执行圆形重叠查询。
2. 对查询结果中的每个碰撞体，计算其方向与实体朝向的夹角，仅保留**夹角 ≤ `angle / 2`** 的目标（扇形过滤）。
3. 每个目标**每次 SWING 只命中一次**（`_hit_targets` 列表防重）。

物理层分配：

| 层 | 名称 | 用途 |
|---|---|---|
| 1 | `player` | 玩家碰撞体 |
| 2 | `enemy` | 敌人碰撞体 |
| 3 | `player_weapon` | 玩家武器判定区（预留） |
| 4 | `ground` | 地面碰撞体 |

- 玩家的 `hit_area_mask = 2`，只扫描敌人。
- 敌人的 `hit_area_mask = 1`，只扫描玩家。

---

## 4. 格挡（Parry）

格挡是**双向对撞**触发的，不需要玩家主动防御操作。

### 触发条件

在 `WINDUP` 结束的瞬间（即将转入 `SWING` 时），实体对碰撞范围内的对手执行格挡扫描（`_check_parry()`），同时满足以下三个条件时触发：

1. **对方正处于 `WINDUP` 阶段**（即将挥击，尚未命中）
2. **对方在我方攻击扇形范围内**（我方能打到对方）
3. **我方在对方攻击扇形范围内**（对方能打到我方）

### 结果

| 角色 | 结果 |
|---|---|
| 格挡方（WINDUP 归零者） | 正常进入 `SWING`，本次攻击生效 |
| 被格挡方 | 立即进入 `PARRIED`，持续 `parried_duration` 秒，攻击被中断 |

### 设计意图

格挡本质上是"以快打慢"——前摇更短的攻击会先于对手完成 `WINDUP`，从而打断对手。`parried_duration` 通常长于 `cooldown`，是对激进进攻的额外惩罚。

---

## 5. 击退

命中目标后，根据攻击模式的 `knockback` 字段（`KnockbackData`）施加击退效果。

### 击退类型

| 类型 | 效果 | 参数 |
|---|---|---|
| `horizontal` | 沿攻击者朝向施加水平冲量 | `force_x`（水平力度）、`duration`（持续时间） |
| `launch` | 同时施加水平和垂直冲量（击飞） | `force_x`、`force_y`（向上为负）、`duration` |

### 行为细节

- 击退期间，`_knockback_timer > 0`，目标的水平速度被冲量速度**完全覆盖**，无法自主移动。
- `launch` 类型的垂直冲量**仅施加一帧**（`_knockback_velocity.y` 在第一帧后清零），之后由重力接管。
- 击退不中断攻击状态机（被击退的实体仍可在击退过程中完成 `SWING`）。

### 各攻击参数参考（剑）

| 攻击动作 | 类型 | force_x | duration |
|---|---|---|---|
| slash_horizontal | horizontal | 250 | 0.15s |
| slash_down | horizontal | 300 | 0.20s |
| thrust | horizontal | 400 | 0.25s |

### 各攻击参数参考（骑枪）

| 攻击动作 | 类型 | force_x | force_y | duration |
|---|---|---|---|---|
| slash_down | horizontal | 400 | — | 0.25s |
| slash_horizontal | horizontal | 350 | — | 0.20s |
| thrust | launch | 500 | -300 | 0.30s |

---

## 6. 硬直（Stun）

`apply_stun(duration)` 可在任意时刻对实体施加硬直：

- 立即将攻击状态强制设为 `STUNNED`，清空 `_hit_targets`。
- `_stun_timer` 倒计时，归零后攻击状态回到 `IDLE`。
- 硬直期间，物理运动（重力、击退）照常运行，**只有输入和攻击流程被锁定**。
- 硬直可由连击效果（`StunEffect`）触发，见[连击系统](#10-连击系统)。

---

## 7. 伤害与死亡

### 受伤

`take_damage(amount, source_weapon)` 统一受伤接口：

1. `hp -= amount`，最低为 0。
2. 触发 `hit_received` 信号（AI 的受击过渡依赖此信号）。
3. 触发**受击闪烁**（Hit Flash）：找到实体上的第一个 `Polygon2D` 子节点，将其颜色 Tween 到闪烁色后恢复，持续 0.2 秒。
   - 玩家闪烁色：蓝色 `(0.4, 0.7, 1.0)`
   - 敌人闪烁色：白色 `(1.0, 1.0, 1.0)`（基类默认）

### 死亡

- `hp == 0` → `is_alive = false` → 节点 `PROCESS_MODE_DISABLED`（停止所有处理）。
- **敌人**：调用 `queue_free()` 从场景中移除。
- **玩家**：调用场景中的 `GameOverScreen.show_game_over()`，并 `tree.paused = true` 暂停游戏。

---

## 8. 玩家输入与攻击操作

### 攻击按键

| 按键 | 攻击 ID | 说明 |
|---|---|---|
| `J` | `slash_horizontal` | 横斩 |
| `K` | `slash_down` | 下劈 |
| `L` | `thrust` | 突刺 |

### 输入缓冲

玩家在 **`SWING` 阶段**按下攻击键时，输入会被存入 `_attack_queue`（每次 SWING 仅保留一个）。`SWING` 结束时（`_on_swing_ended`），从队列取出指令：

- 若与当前连击树的子节点**匹配** → 进入连击接续（不进入 `COOLDOWN`）。
- 若**不匹配** → 重置连击状态，以普通攻击发起下一次攻击（进入 `WINDUP`/`SWING`）。

在 `WINDUP` 阶段按下攻击键**不会缓冲**，`COOLDOWN` 阶段按下攻击键**不会缓冲**，需等到 `IDLE` 后重新按键。

---

## 9. 武器系统

武器由 JSON 配置文件定义，通过 `WeaponFactory → WeaponRegistry` 加载。武器（`Weapon`）本身是 `AttackMode` 的子类，可直接作为默认攻击模式使用。

### 剑（sword_basic）

| 属性 | 值 |
|---|---|
| 重量 | light |
| 默认伤害 | 20 |
| 判定范围 | 80 px |
| 攻击扇角 | 90°（PI/2） |
| 前摇 | 0.0s（无前摇） |
| 攻击持续 | 0.12s |
| 冷却 | 0.30s |
| 被格挡惩罚 | 0.60s |
| 特性 | 轻快，无前摇，连击流畅 |

**剑的攻击动作对比：**

| 动作 | 伤害 | 范围 | 扇角 | 前摇 | 冷却 |
|---|---|---|---|---|---|
| slash_horizontal | 20 | 80 px | 90° | 0.00s | 0.30s |
| slash_down | 25 | 70 px | 60° | 0.08s | 0.40s |
| thrust | 15 | 110 px | 30° | 0.05s | 0.35s |

### 骑枪（lance_basic）

| 属性 | 值 |
|---|---|
| 重量 | heavy |
| 默认伤害 | 15 |
| 判定范围 | 110 px |
| 攻击扇角 | 45°（PI/4） |
| 前摇 | 0.15s |
| 攻击持续 | 0.18s |
| 冷却 | 1.20s |
| 被格挡惩罚 | 1.00s |
| 特性 | 重击，冷却极长，**速度伤害加成** |

**速度伤害加成**（`lance.gd`）：攻击时记录当前速度 `swing_velocity`，每 1 px/s → +`0.05` 附加伤害。例如以 300 px/s 冲刺攻击时，附加伤害 +15。

**骑枪的攻击动作对比：**

| 动作 | 伤害 | 范围 | 扇角 | 前摇 | 冷却 | 击退类型 |
|---|---|---|---|---|---|---|
| slash_down | 22 | 100 px | 45° | 0.20s | 1.40s | horizontal |
| slash_horizontal | 15 | 110 px | 60° | 0.15s | 1.20s | horizontal |
| thrust | 18 | 140 px | 22.5° | 0.18s | 1.30s | **launch** |

---

## 10. 连击系统

连击系统通过**树状结构**（`ComboGraph`）定义攻击序列，运行时由 `ComboController` 遍历。

### 数据结构

```
ComboGraph
└── root: ComboNode
    ├── 子节点 A（conditions, effects）
    │   ├── 子节点 A1
    │   └── 子节点 A2
    └── 子节点 B（conditions, effects）
```

每个 `ComboNode` 包含：
- `node_id`：唯一标识符，用于解锁系统
- `conditions`：触发条件（OR 组 of AND 组），见下文
- `effects`：命中效果，见下文
- `children`：下一步可接续的节点列表

### 触发流程

```
攻击按键按下
    ↓
IDLE 状态 → _start_attack(attack_id)
    ↓
ComboController.start(ctx) → 在根节点子集中匹配条件
    ↓
找到匹配节点 → 执行该节点 effects（可修改本次攻击参数）
    ↓
SWING 期间，玩家按下下一个攻击键 → 缓冲至 _attack_queue
    ↓
SWING 结束 → _on_swing_ended()
    ↓
ComboController.advance(ctx) → 在当前节点子集中匹配条件
    ↓
找到匹配节点 → 执行 effects，直接进入下一次 SWING（跳过 COOLDOWN）
找不到匹配 → reset()，以普通攻击重新开始
```

### 连击条件（ComboCondition）

| 类型 | 触发时机 |
|---|---|
| `AlwaysCondition` | 无条件，始终匹配 |
| `AttackIdCondition` | 要求本次攻击 ID 匹配（如 `slash_horizontal`） |
| `DirectionCondition` | 要求当前移动方向（`up` / `down` / `left` / `right`） |
| `OnHitCondition` | 要求本次 SWING 命中了目标 |
| `OnParryCondition` | 要求本次 SWING 格挡成功 |
| `CustomCondition` | 任意 GDScript 表达式 |

条件组结构：`ConditionGroup` 内为 **AND** 关系，多个 `ConditionGroup` 之间为 **OR** 关系。

### 连击效果（ComboEffect）

| 类型 | 作用 |
|---|---|
| `DamageMultiplierEffect` | 乘算伤害系数（如 `×1.5`） |
| `DamageBonusEffect` | 加算固定伤害 |
| `DamageExpressionEffect` | 任意 GDScript 伤害表达式 |
| `KnockbackEffect` | 覆盖本次攻击的击退参数 |
| `StunEffect` | 命中时对目标施加指定时长的硬直 |
| `OverrideAttackModeEffect` | 将本次攻击的 `AttackMode` 替换为另一个已注册的模式 |
| `CancelWindupEffect` | 取消前摇，连击接续时直接进入 SWING（零延迟） |
| `DebugPrintEffect` | 输出调试日志 |
| `CustomEffect` | 任意 GDScript 逻辑 |

效果通过 `HitContext` 传递和修改。`HitContext` 包含攻击者、目标、`attack_id`、`direction`、基础伤害、最终伤害、击退数据、硬直时长等字段；效果执行后，这些字段的修改会被后续逻辑采用。

---

## 11. 武器熟练度与解锁系统

每把武器携带一个独立的 `WeaponAffinity` 实例，记录该武器的使用进度并控制连击节点的解锁状态。

### 熟练度积累

| 来源 | 积累量 |
|---|---|
| 每次使用武器（进入 WINDUP/SWING） | +1.0 |
| 每点造成的伤害 | +0.2 × 伤害量 |
| 连击节点成功接续（advance） | +5.0 |
| 击杀目标 | +15.0 |

每积累 **100 点**熟练度，产生 **1 个解锁点**（超出部分顺延至下一轮）。

### 解锁点消费

- 解锁点可**主动消费**（1 点 = 1 个节点）以永久解锁连击节点。
- 解锁的节点在连击树中可正常触发。

### 意外触发

**未解锁的连击节点**仍有概率被"意外触发"：

```
触发概率 = min(base_prob + prob_step × 该节点触发次数, max_prob)
         = min(5% + 10% × n, 60%)
```

| 触发次数 | 概率 |
|---|---|
| 0 次 | 5% |
| 1 次 | 15% |
| 2 次 | 25% |
| 3 次 | 35% |
| 4 次 | 45% |
| 5 次 | **自动永久解锁** |

意外触发成功时，玩家头顶会显示**灯泡提示**（`AccidentalComboHint`），提示玩家该节点可以解锁。

### 存档支持

熟练度状态（`affinity`、`unlock_points`、`unlocked_nodes`、`accidental_counts` 等）全量序列化至存档文件，跨会话持久保存。

---

## 12. 敌人 AI 战斗行为

敌人 AI 由 JSON 配置驱动，通过 `AIEntityFactory` 在运行时组装为节点树（`AIBehavior → Phase → AIState + AITransition`）。

### AI 阶段（Phase）

每个 Phase 定义当前阶段使用的移动模式（`movement_mode_id`）和攻击模式（`attack_mode_id`），以及并行执行的状态列表。

### AI 状态（AIState）

| 类型 | 行为 |
|---|---|
| `patrol` | 在 `patrol_range` 范围内左右巡逻 |
| `idle` | 原地待机 |
| `guard` | 面向固定方向站立 |
| `chase` | 向目标（玩家）移动 |
| `move_to` | 移动到指定世界坐标 X |
| `melee` | 当距目标 ≤ `attack_range` 时调用 `try_attack()` |

### AI 过渡（AITransition）

| 类型 | 触发条件 |
|---|---|
| `distance` | 与目标距离超过/低于阈值（可配置 `hold_duration` 防抖） |
| `hit` | 接收到 `hit_received` 信号（被玩家攻击） |
| `arrived` | 距目标位置 ≤ `arrival_threshold` |

### KAsR-03 行为示例

```
[ patrol 阶段 ]  移动模式: walk (100 px/s)
  状态: patrol (±200 px 巡逻)
  ↓ 玩家距离 < 200 px
[ chase 阶段 ]   移动模式: chase (150 px/s) | 攻击模式: melee
  状态: chase (追击) + melee (距离 < 80 px 时攻击)
  ↓ 玩家距离 > 500 px
[ patrol 阶段 ]
```

**KAsR-03 近战攻击参数：**

| 参数 | 值 |
|---|---|
| 伤害 | 12 |
| 范围 | 80 px |
| 扇角 | 90°（PI/2） |
| 前摇 | 0.20s |
| 攻击持续 | 0.15s |
| 冷却 | 1.50s |

---

## 附录：调试可视化

所有实体在编辑器和运行时均实时绘制攻击扇形（`_draw_attack_range`）：

| 状态 | 颜色 | 说明 |
|---|---|---|
| IDLE | 红色（低透明度） | 始终显示攻击范围轮廓 |
| WINDUP | 黄色（内层随进度缩放） | 显示前摇进度 |
| SWING | 红色（高透明度） | 命中有效区域高亮 |
| COOLDOWN | 灰色（随冷却进度缩小） | 显示冷却剩余时间 |
| PARRIED | 灰色（随被格挡进度缩小） | 被格挡锁定状态 |
| STUNNED | 紫色 | 硬直中 |

敌人 AI 调试绘制（`show_ai_debug = true`）还会显示巡逻范围、感知距离、追击半径等圆环。
