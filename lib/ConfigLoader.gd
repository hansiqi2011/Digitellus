class_name ConfigLoader
extends RefCounted

## JSON 序列化框架（schema-driven serialization）。
##
## 使用方式：
##   ConfigLoader.apply(schema, target, data)   # Dictionary → Object
##   ConfigLoader.extract(schema, target)        # Object → Dictionary
##   ConfigLoader.clean(schema, data)            # Dictionary → Dictionary（不写入对象）
##
## ── 原生类型 SCHEMA 格式 ──────────────────────────────────────
##   {
##     "field": { "type": "int",         "default": 0              },
##     "field": { "type": "float",       "default": 0.0            },
##     "field": { "type": "bool",        "default": false          },
##     "field": { "type": "String",      "default": ""             },
##     "field": { "type": "Array",       "default": []             },
##     "field": { "type": "Dictionary",  "default": {}             },
##     "field": { "type": "Vector2",     "default": {"x":0,"y":0}  },
##     "field": { "type": "Color",       "default": {"r":1,"g":1,"b":1,"a":1} },
##   }
##
## ── 嵌套类实例 SCHEMA 格式（type == TYPE_CLASS）──────────────
##   "field": {
##       "type":              TYPE_CLASS,
##       "class_constructor": SomeClass,          # 用于 new()，不可省略
##       "schema":            SOME_SCHEMA_DICT,   # 子字段的 SCHEMA
##       "default":           USE_SCHEMA,         # 或 USE_NULL
##   }
##
##   default = USE_SCHEMA：data 缺失时按 schema 递归填充默认值新建实例
##   default = USE_NULL  ：data 缺失时将字段置为 null（可选字段）
##
##   apply() 行为：
##     - data 中有该键 → 取已有实例（或新建）后递归 apply
##     - data 中无该键，default=USE_SCHEMA → 新建实例并递归 apply({})
##     - data 中无该键，default=USE_NULL   → 置 null
##
##   extract() 行为：
##     - 字段为 null → 输出 null
##     - 字段为实例  → 递归 extract，输出子 Dictionary
##
## 所有方法均为静态，无需实例化。

# ══════════════════════════════════════════════════════════════
# 类型常量
# ══════════════════════════════════════════════════════════════

const TYPE_INT        = "int"
const TYPE_FLOAT      = "float"
const TYPE_BOOL       = "bool"
const TYPE_STRING     = "String"
const TYPE_ARRAY      = "Array"
const TYPE_DICT       = "Dictionary"
const TYPE_VECTOR2    = "Vector2"
const TYPE_COLOR      = "Color"
const TYPE_CLASS      = "class"   # 嵌套类实例

## type == TYPE_CLASS 时，data 缺失则按 schema 递归填充默认值新建实例。
const USE_SCHEMA = "_CL_USE_SCHEMA_"
## type == TYPE_CLASS 时，data 缺失则将字段置为 null。
const USE_NULL   = "_CL_USE_NULL_"

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 将 data Dictionary 按照 schema 赋值到 target 对象的属性。
## 缺失字段使用 schema 中的 default 值。
static func apply(schema: Dictionary, target: Object, data: Dictionary) -> void:
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)

		if type == TYPE_CLASS:
			_apply_class(key, spec, target, data)
		else:
			var raw   = data.get(key, spec.get("default", null))
			var value = _coerce(raw, type, spec.get("default", null))
			target.set(key, value)

## 从 target 对象按照 schema 提取属性为 Dictionary。
static func extract(schema: Dictionary, target: Object) -> Dictionary:
	var out: Dictionary = {}
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)

		if type == TYPE_CLASS:
			var instance = target.get(key)
			if instance == null:
				out[key] = null
			else:
				out[key] = extract(spec.get("schema", {}), instance)
		else:
			var value = target.get(key)
			out[key]  = _serialize(value, type)
	return out

## 合并两个 schema Dictionary，返回新对象（base + extension，extension 优先）。
## 用于 get_schema() 的子类 override 实现。每次返回新对象，无需调用方 duplicate()。
##
## ── Schema 继承规范 ──────────────────────────────────────────────────────────
## 所有需要 JSON 序列化的类遵循以下约定：
##
##   ## 本类新增字段（只含本层，不含父类字段）
##   func get_own_schema() -> Dictionary:
##       return { "field": { "type": "...", "default": ... }, ... }
##
##   ## 完整 schema（根类直接返回，子类合并后返回）
##   # 根类：
##   func get_schema() -> Dictionary:
##       return get_own_schema()
##   # 子类：
##   func get_schema() -> Dictionary:
##       return ConfigLoader.merge_schema(super.get_schema(), get_own_schema())
##
## 调用方一律使用 obj.get_schema()，无需感知继承层级。
## ────────────────────────────────────────────────────────────────────────────
static func merge_schema(base: Dictionary, extension: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	result.merge(extension, true)
	return result

## 仅从 data Dictionary 中按 schema 提取并返回一个干净的 Dictionary，
## 不写入任何对象。用于数据中转或存档迁移。
static func clean(schema: Dictionary, data: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)

		if type == TYPE_CLASS:
			var sub_raw = data.get(key, null)
			if sub_raw is Dictionary:
				out[key] = clean(spec.get("schema", {}), sub_raw)
			else:
				out[key] = null
		else:
			var raw  = data.get(key, spec.get("default", null))
			out[key] = _coerce(raw, type, spec.get("default", null))
	return out

# ══════════════════════════════════════════════════════════════
# 嵌套类实例处理
# ══════════════════════════════════════════════════════════════

static func _apply_class(
		key: String,
		spec: Dictionary,
		target: Object,
		data: Dictionary) -> void:

	var sub_schema:      Dictionary = spec.get("schema", {})
	var ctor                        = spec.get("class_constructor", null)
	var default_mode:   String      = spec.get("default", USE_NULL)
	var sub_data                    = data.get(key, null)

	if sub_data == null:
		# data 中不含该键
		match default_mode:
			USE_NULL:
				target.set(key, null)
			USE_SCHEMA:
				var instance = _new_instance(ctor, key)
				if instance != null:
					apply(sub_schema, instance, {})  # 用 schema 默认值填充
				target.set(key, instance)
			_:
				push_warning("ConfigLoader: unknown default mode '%s' for class field '%s'."
						% [default_mode, key])
				target.set(key, null)
		return

	if not sub_data is Dictionary:
		push_warning("ConfigLoader: expected Dictionary for class field '%s', got %s."
				% [key, typeof(sub_data)])
		target.set(key, null)
		return

	# 取已有实例或新建
	var instance = target.get(key)
	if not is_instance_valid(instance):
		instance = _new_instance(ctor, key)
	if instance != null:
		apply(sub_schema, instance, sub_data)  # 递归
	target.set(key, instance)

## 调用 class_constructor.new()，失败时打印警告并返回 null。
static func _new_instance(ctor, key: String) -> Object:
	if ctor == null:
		push_warning("ConfigLoader: class_constructor is null for field '%s'." % key)
		return null
	return ctor.new()

# ══════════════════════════════════════════════════════════════
# 类型强制转换（JSON → GDScript）
# ══════════════════════════════════════════════════════════════

static func _coerce(raw, type: String, default_val):
	if raw == null:
		return _default_value(type, default_val)
	match type:
		TYPE_INT:
			return int(raw)
		TYPE_FLOAT:
			return float(raw)
		TYPE_BOOL:
			if raw is bool:   return raw
			if raw is int:    return raw != 0
			if raw is String: return raw.to_lower() == "true"
			return bool(raw)
		TYPE_STRING:
			return str(raw)
		TYPE_ARRAY:
			if raw is Array: return raw.duplicate()
			return []
		TYPE_DICT:
			if raw is Dictionary: return raw.duplicate()
			return {}
		TYPE_VECTOR2:
			return _coerce_vector2(raw, default_val)
		TYPE_COLOR:
			return _coerce_color(raw, default_val)
		_:
			push_warning("ConfigLoader: unknown type '%s', returning raw value." % type)
			return raw

static func _coerce_vector2(raw, default_val) -> Vector2:
	if raw is Vector2:
		return raw
	if raw is Dictionary:
		return Vector2(float(raw.get("x", 0.0)), float(raw.get("y", 0.0)))
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if default_val is Vector2:
		return default_val
	return Vector2.ZERO

static func _coerce_color(raw, default_val) -> Color:
	if raw is Color:
		return raw
	if raw is Dictionary:
		return Color(
			float(raw.get("r", 1.0)),
			float(raw.get("g", 1.0)),
			float(raw.get("b", 1.0)),
			float(raw.get("a", 1.0))
		)
	if raw is String:
		return Color(raw)
	if default_val is Color:
		return default_val
	return Color.WHITE

# ══════════════════════════════════════════════════════════════
# 序列化（GDScript → JSON 兼容 Dictionary）
# ══════════════════════════════════════════════════════════════

static func _serialize(value, type: String):
	match type:
		TYPE_VECTOR2:
			if value is Vector2:
				return { "x": value.x, "y": value.y }
			return { "x": 0.0, "y": 0.0 }
		TYPE_COLOR:
			if value is Color:
				return { "r": value.r, "g": value.g, "b": value.b, "a": value.a }
			return { "r": 1.0, "g": 1.0, "b": 1.0, "a": 1.0 }
		TYPE_ARRAY:
			if value is Array: return value.duplicate()
			return []
		TYPE_DICT:
			if value is Dictionary: return value.duplicate()
			return {}
		_:
			return value

# ══════════════════════════════════════════════════════════════
# 默认值生成
# ══════════════════════════════════════════════════════════════

static func _default_value(type: String, hint):
	if hint != null and hint != USE_SCHEMA and hint != USE_NULL:
		return _coerce(hint, type, null)
	match type:
		TYPE_INT:        return 0
		TYPE_FLOAT:      return 0.0
		TYPE_BOOL:       return false
		TYPE_STRING:     return ""
		TYPE_ARRAY:      return []
		TYPE_DICT:       return {}
		TYPE_VECTOR2:    return Vector2.ZERO
		TYPE_COLOR:      return Color.WHITE
		_:               return null
