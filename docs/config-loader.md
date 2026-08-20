# ConfigLoader

`lib/ConfigLoader.gd`

Schema 驱动的 JSON 序列化框架。所有方法为静态，无需实例化。

---

## 核心概念

ConfigLoader 在 **Dictionary**（JSON 数据）与 **GDScript 对象属性**之间做双向映射，映射规则由 **schema** 描述。

```
JSON Dictionary  ──apply()──►  GDScript Object
GDScript Object  ──extract()──► JSON Dictionary
```

---

## 公开 API

### `apply(schema, target, data)`

将 `data` Dictionary 按照 `schema` 赋值到 `target` 对象的属性。

- `data` 中存在的键：读取并强制转换为 schema 声明的类型后写入 `target`
- `data` 中缺失的键：使用 schema 中的 `default` 值写入 `target`

```gdscript
ConfigLoader.apply(my_schema, self, json_dict)
```

### `extract(schema, target)`

从 `target` 对象按照 `schema` 提取属性，返回 JSON 兼容的 Dictionary。

```gdscript
var dict := ConfigLoader.extract(my_schema, self)
```

### `clean(schema, data)`

仅对 `data` Dictionary 做类型转换和默认值补全，返回新 Dictionary，不写入任何对象。用于数据中转或存档迁移。

```gdscript
var cleaned := ConfigLoader.clean(my_schema, raw_dict)
```

### `merge_schema(base, extension)`

合并两个 schema，返回新 Dictionary（`base` + `extension`，`extension` 优先覆盖同名键）。每次返回新对象，调用方无需 `duplicate()`。

供 `get_schema()` 的子类 override 使用，见[Schema 继承](#schema-继承)。

```gdscript
return ConfigLoader.merge_schema(super.get_schema(), get_own_schema())
```

---

## Schema 格式

Schema 是一个 Dictionary，每个键对应目标对象的一个属性名，值为描述该属性的规格 Dictionary。

### 原生类型

```gdscript
{
    "field_name": { "type": "<类型字符串>", "default": <默认值> },
}
```

支持的类型字符串：

| `type` | GDScript 类型 | JSON 表示 |
|--------|--------------|-----------|
| `"int"` | `int` | 数字 |
| `"float"` | `float` | 数字 |
| `"bool"` | `bool` | `true` / `false` |
| `"String"` | `String` | 字符串 |
| `"Array"` | `Array` | 数组 |
| `"Dictionary"` | `Dictionary` | 对象 |
| `"Vector2"` | `Vector2` | `{"x": 0.0, "y": 0.0}` |
| `"Color"` | `Color` | `{"r": 1.0, "g": 1.0, "b": 1.0, "a": 1.0}` |

`default` 的类型与 `type` 对应，缺失时使用零值（`0`、`0.0`、`false`、`""` 等）。

### 嵌套类实例（`"class"`）

当属性是另一个类的实例时，使用 `"type": "class"`：

```gdscript
"field_name": {
    "type":              "class",
    "class_constructor": SomeClass,        # 用于 new()，不可省略
    "schema":            some_schema_dict, # 子字段的 schema
    "default":           ConfigLoader.USE_SCHEMA,  # 或 USE_NULL
}
```

**`default` 的两种取值：**

| 取值 | data 中无该键时的行为 |
|------|----------------------|
| `USE_SCHEMA`（`"_CL_USE_SCHEMA_"`） | 新建实例，按 schema 递归填充默认值 |
| `USE_NULL`（`"_CL_USE_NULL_"`） | 将字段置为 `null`（可选字段） |

> **注意**：`"class"` 和 `USE_SCHEMA`/`USE_NULL` 是字符串字面量，不是 `const` 引用。这是因为 GDScript 的 `const` 初始化表达式不允许跨类引用，在 schema 中直接写字符串即可。对应常量：`ConfigLoader.TYPE_CLASS`、`ConfigLoader.USE_SCHEMA`、`ConfigLoader.USE_NULL`。

**`apply()` 的行为：**

- `data` 中有该键（值为 Dictionary）→ 取已有实例（或新建）后递归 `apply`
- `data` 中无该键，`default = USE_SCHEMA` → 新建实例并用空字典递归 `apply`（填充默认值）
- `data` 中无该键，`default = USE_NULL` → 置 `null`

**`extract()` 的行为：**

- 字段为 `null` → 输出 `null`
- 字段为实例 → 递归 `extract`，输出子 Dictionary

---

## Schema 继承

当需要序列化的类有继承关系时，遵循以下规范，确保子类的 schema 包含所有祖先字段，且不因 GDScript 多态调用规则产生遗漏。

### 规范

```gdscript
## 本类新增字段（只含本层，不含父类字段）。
func get_own_schema() -> Dictionary:
    return { "field": { "type": "...", "default": ... }, ... }

## 完整 schema（含继承链所有字段）。
## 根类：直接返回，不调 super（根类无父类 schema）。
func get_schema() -> Dictionary:
    return get_own_schema()

## 子类（仅需在继承链的第一个子类定义，更深的子类直接继承）：
func get_schema() -> Dictionary:
    return ConfigLoader.merge_schema(super.get_schema(), get_own_schema())
```

调用方一律使用 `obj.get_schema()`，无需感知继承层级。

### 多态问题与解法

GDScript 中，实例方法调用是多态的——即使在父类代码中调用 `get_own_schema()`，实际执行的也是当前实例的最派生类版本。这会导致根类的 `get_schema()` 如果写成 `return get_own_schema()`，在子类实例上会调用子类的 `get_own_schema()`，从而丢失父类字段。

**解法**：根类用静态方法封装自己的 schema 字面量，`get_schema()` 调用该静态方法而非 `get_own_schema()`：

```gdscript
# 根类（如 AttackMode）
static func _attack_mode_schema() -> Dictionary:
    return { "damage": { "type": "int", "default": 10 }, ... }

func get_own_schema() -> Dictionary:
    return AttackMode._attack_mode_schema()

func get_schema() -> Dictionary:
    return AttackMode._attack_mode_schema()  # 非多态，精确调用

# 子类（如 Weapon）
static func _weapon_schema() -> Dictionary:
    return { "weapon_name": { "type": "String", "default": "" }, ... }

func get_own_schema() -> Dictionary:
    return Weapon._weapon_schema()

func get_schema() -> Dictionary:
    return ConfigLoader.merge_schema(
        AttackMode._attack_mode_schema(),  # 精确调用父类静态方法
        Weapon._weapon_schema()
    )

# 二级及以上子类（如 Lance）
# 只需定义 get_own_schema()，不需要写 get_schema()
# 继承来的 Weapon.get_schema() 会多态调用 Lance.get_own_schema() ✓
func get_own_schema() -> Dictionary:
    return { "data_speed_damage_scale": { "type": "float", "default": 0.05 } }
```

### 规则总结

| 层级 | 需要定义 | 原因 |
|------|---------|------|
| 根类 | `get_own_schema()` + `get_schema()`（调静态方法） | 避免多态问题 |
| 一级子类 | `get_own_schema()` + `get_schema()`（调 merge_schema） | 引入通用公式供继承 |
| 二级及以上子类 | 仅 `get_own_schema()` | 继承父类 `get_schema()` 即可 |

---

## 键名映射

当 JSON 键名与 GDScript 属性名不一致时（如 JSON 用小写 `"allow_jump"` 而属性名为大写 `ALLOW_JUMP`），需要在传入 `apply()` 前做键名映射，schema 中使用属性的实际名称。

可参考 `entity.gd` 中的 `_remap_keys()` 辅助方法模式：

```gdscript
static func _remap_keys(src: Dictionary, mapping: Dictionary) -> Dictionary:
    var out := src.duplicate()
    for old_key in mapping:
        if out.has(old_key):
            out[mapping[old_key]] = out[old_key]
            out.erase(old_key)
    return out

# 使用
ConfigLoader.apply(
    { "ALLOW_JUMP": { "type": "bool", "default": false }, ... },
    self,
    _remap_keys(json_data, { "allow_jump": "ALLOW_JUMP", ... })
)
```

---

## 完整示例

```gdscript
# KnockbackData.gd
class_name KnockbackData
extends Resource

func get_own_schema() -> Dictionary:
    return {
        "type":     { "type": "String", "default": "horizontal" },
        "force_x":  { "type": "float",  "default": 300.0 },
        "force_y":  { "type": "float",  "default": -400.0 },
        "duration": { "type": "float",  "default": 0.2 },
    }

func get_schema() -> Dictionary:
    return get_own_schema()

var type:     String = "horizontal"
var force_x:  float  = 300.0
var force_y:  float  = -400.0
var duration: float  = 0.2
```

```gdscript
# 从 JSON 数据填充对象
var kb := KnockbackData.new()
ConfigLoader.apply(kb.get_schema(), kb, {
    "type": "launch",
    "force_x": 500.0,
    "force_y": -600.0,
    # duration 缺失 → 使用默认值 0.2
})

# 从对象提取为 Dictionary
var dict := ConfigLoader.extract(kb.get_schema(), kb)
# → { "type": "launch", "force_x": 500.0, "force_y": -600.0, "duration": 0.2 }
```

---

## 当前使用情况

以下类已实现 `get_own_schema()` / `get_schema()`：

| 类 | 文件 | 继承层级 |
|----|------|---------|
| `KnockbackData` | `lib/KnockbackData.gd` | 根类 |
| `AttackMode` | `lib/AttackMode.gd` | 根类 |
| `Weapon` | `lib/weapon.gd` | 一级子类（AttackMode） |
| `Lance` | `lib/weapons/lance.gd` | 二级子类（Weapon） |
| `MovementMode` | `lib/MovementMode.gd` | 根类 |
| `AffinitySourceConfig` | `lib/weapons/AffinitySourceConfig.gd` | 根类 |
| `WeaponAffinity` | `lib/weapons/WeaponAffinity.gd` | 根类 |
| `Phase` | `lib/ai/Phase.gd` | 根类 |
| `PatrolState` | `lib/ai/states/patrol_state.gd` | 根类 |
| `GuardState` | `lib/ai/states/guard_state.gd` | 根类 |
| `MeleeAttackState` | `lib/ai/states/melee_attack_state.gd` | 根类 |
| `DistanceTransition` | `lib/ai/transitions/distance_transition.gd` | 根类 |
| `ArrivedTransition` | `lib/ai/transitions/arrived_transition.gd` | 根类 |
