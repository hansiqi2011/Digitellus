class_name ConfigLoader
extends RefCounted

## JSON 序列化框架。
##
## 使用方式：
##   1. 在需要 JSON 序列化的类中声明静态常量 SCHEMA。
##   2. 调用 ConfigLoader.apply(schema, target, data) 从 Dictionary 赋值到对象。
##   3. 调用 ConfigLoader.extract(schema, target) 从对象提取为 Dictionary。
##
## SCHEMA 格式：
##   {
##     "field_name": { "type": "int",   "default": 0       },
##     "field_name": { "type": "float", "default": 0.0     },
##     "field_name": { "type": "bool",  "default": false   },
##     "field_name": { "type": "String","default": ""      },
##     "field_name": { "type": "Array", "default": []      },
##     "field_name": { "type": "Dictionary", "default": {} },
##     "field_name": { "type": "Vector2",
##                     "default": { "x": 0.0, "y": 0.0 }  },
##     "field_name": { "type": "Color",
##                     "default": { "r":1.0,"g":1.0,"b":1.0,"a":1.0 } },
##   }
##
## 自定义类型（Vector2、Color 等）使用嵌套 Dictionary 表示，
## apply() 时递归展开，extract() 时递归折叠。
##
## 所有方法均为静态，无需实例化。

# ══════════════════════════════════════════════════════════════
# 支持的类型常量
# ══════════════════════════════════════════════════════════════

const TYPE_INT        = "int"
const TYPE_FLOAT      = "float"
const TYPE_BOOL       = "bool"
const TYPE_STRING     = "String"
const TYPE_ARRAY      = "Array"
const TYPE_DICT       = "Dictionary"
const TYPE_VECTOR2    = "Vector2"
const TYPE_COLOR      = "Color"

# ══════════════════════════════════════════════════════════════
# 公开 API
# ══════════════════════════════════════════════════════════════

## 将 data Dictionary 按照 schema 赋值到 target 对象的属性。
## 缺失字段使用 schema 中的 default 值。
## target 可以是 Object（用 set()）或 Dictionary（直接赋值）。
static func apply(schema: Dictionary, target: Object, data: Dictionary) -> void:
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)
		var raw              = data.get(key, spec.get("default", null))
		var value            = _coerce(raw, type, spec.get("default", null))
		target.set(key, value)

## 从 target 对象按照 schema 提取属性为 Dictionary。
static func extract(schema: Dictionary, target: Object) -> Dictionary:
	var out: Dictionary = {}
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)
		var value            = target.get(key)
		out[key] = _serialize(value, type)
	return out

## 仅从 data Dictionary 中按 schema 提取并返回一个干净的 Dictionary，
## 不写入任何对象。用于数据中转或存档迁移。
static func clean(schema: Dictionary, data: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in schema:
		var spec: Dictionary = schema[key]
		var type: String     = spec.get("type", TYPE_STRING)
		var raw              = data.get(key, spec.get("default", null))
		out[key] = _coerce(raw, type, spec.get("default", null))
	return out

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
		var x := float(raw.get("x", 0.0))
		var y := float(raw.get("y", 0.0))
		return Vector2(x, y)
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if default_val is Vector2:
		return default_val
	return Vector2.ZERO

static func _coerce_color(raw, default_val) -> Color:
	if raw is Color:
		return raw
	if raw is Dictionary:
		var r := float(raw.get("r", 1.0))
		var g := float(raw.get("g", 1.0))
		var b := float(raw.get("b", 1.0))
		var a := float(raw.get("a", 1.0))
		return Color(r, g, b, a)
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
	if hint != null:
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
