# Entity System Reconstruction

## Architecture Overview

```
MovementMode (Resource)
    └── speed: float
    └── tau_accel: float
    └── tau_brake: float

Entity (CharacterBody2D)
    └── _movement_modes: Dictionary[String, MovementMode]
    └── _current_mode_name: String
    └── auto-calculated: _current_speed, _HORIZONTAL_ACCELERATION,
                         _DRAG_ACCEL, _DRAG_BRAKE
    └── API: register_movement_mode(), set_movement_mode()

Player (Entity)
    └── modes: "walk", "sprint"
    └── stamina system (player-only)
    └── sprint speed degrades with stamina_ratio (Plan A)
```

---

## MovementMode Resource

**File:** `MovementMode.gd`

| Field | Type | Description |
|-------|------|-------------|
| `speed` | float | 平衡速度（px/s），此模式地面匀速上限 |
| `tau_accel` | float | 加速特征时间（s）：达到 speed × 63.2% 所需时间 |
| `tau_brake` | float | 制动特征时间（s）：松键后速度衰减到 36.8% 所需时间 |

---

## Entity Configurable Pseudo-Constants

*(set per-subclass in _ready before super._ready())*

### state
| Variable | Type | Default |
|----------|------|---------|
| `MAX_HP` | int | 100 |
| `ALLOW_MOVE` | bool | true |
| `ALLOW_ATTACK` | bool | true |

### movement
| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `AIR_CONTROL` | float | 0.0 | 空中水平加速度系数，独立于运动模式 |
| `GRAVITY_SCALE` | float | 1.0 | 重力缩放倍率 |
| `ALLOW_JUMP` | bool | false | |
| `JUMP_FORCE` | float | -500.0 | 仅 ALLOW_JUMP=true 时有效 |

### combat
- TODO

---

## Entity Auto-Calculated Pseudo-Constants

*(derived in _apply_movement_mode(), called on set_movement_mode())*

| Variable | Formula | Description |
|----------|---------|-------------|
| `_current_speed` | `mode.speed` | 当前模式平衡速度 |
| `_DRAG_ACCEL` | `1 / mode.tau_accel` | 加速阶段阻尼系数 |
| `_DRAG_BRAKE` | `1 / mode.tau_brake` | 制动阶段阻尼系数 |
| `_HORIZONTAL_ACCELERATION` | `mode.speed × _DRAG_ACCEL` | 水平驱动加速度（px/s²） |

**物理自洽条件（平衡速度推导）：**
```
v_eq = _HORIZONTAL_ACCELERATION / _DRAG_ACCEL
     = (speed × _DRAG_ACCEL) / _DRAG_ACCEL
     = speed  ✓
```

---

## Entity Member Variables

### state
| Variable | Type | Init |
|----------|------|------|
| `hp` | int | MAX_HP |
| `is_alive` | bool | true |
| `facing_right` | bool | true |

### movement
| Variable | Type | Description |
|----------|------|-------------|
| `dir` | float | 当前帧水平输入方向 -1/0/+1 |
| `takeoff_vel_x` | float | 起跳瞬间水平速度，空中上限钳制用 |

### combat
| Variable | Type |
|----------|------|
| `attack` | int |
| `defense` | int |

---

## Entity API

```gdscript
register_movement_mode(name: String, mode: MovementMode) -> void
    # 注册或覆盖一个运动模式；若当前正使用该模式则立即刷新参数

set_movement_mode(name: String) -> void
    # 切换激活模式，自动刷新 auto-calculated 参数

get_movement_mode() -> String
    # 返回当前模式名

get_movement_mode_resource(name: String) -> MovementMode
    # 返回 Resource 引用，用于运行时动态修改参数
```

---

## Player-Specific Design

### Movement Modes
| Mode | speed | tau_accel | tau_brake |
|------|-------|-----------|-----------|
| `"walk"` | 500.0 | 0.15 | 0.08 |
| `"sprint"` | 750.0 → 动态 | 0.15 | 0.08 |

### Stamina System（player.gd only）
- `MAX_STAMINA = 100`, `DRAIN = 25/s`, `REGEN = 15/s`
- 冲刺且实际移动时消耗；不冲刺时恢复
- `sprint.speed` 随 `stamina_ratio` 线性退化：
  ```
  sprint.speed = WALK_SPEED + (SPRINT_SPEED_MAX - WALK_SPEED) × stamina_ratio
  ```
- 体力耗尽 → 自动切回 walk 模式

### Physics: Ground vs Air
```
Ground:
  velocity.x += input_dir × _HORIZONTAL_ACCELERATION × delta
  drag = _DRAG_BRAKE (if braking) else _DRAG_ACCEL
  velocity.x -= velocity.x × drag × delta
  velocity.x  = clamp(velocity.x, -_current_speed, +_current_speed)

Air (no drag, parabolic):
  velocity.x += input_dir × _HORIZONTAL_ACCELERATION × AIR_CONTROL × delta
  clamp: original direction ≤ takeoff_vel_x, reverse direction ≤ _current_speed
```

---

## Methods
- `register_movement_mode` / `set_movement_mode` / `get_movement_mode` / `get_movement_mode_resource` — Entity
- `do_attack()` — Player (override in subclasses)
- `do_jump()` — inline in _physics_process (records takeoff_vel_x)
