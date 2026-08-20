class_name DialogueReader
extends RefCounted

## 流式对话文件解析器。
## 用法：
##   var reader := DialogueReader.new()
##   if reader.open("res://data/plots/dialogues/0-1.dgtl.dlg"):
##       while reader.has_next():
##           var line = reader.next()
##           # 处理 line（DlgLine 子类实例）
##       reader.close()

# ══════════════════════════════════════════════════════════════
# 常量
# ══════════════════════════════════════════════════════════════

const INDENT_SPACES: int = 4 # 每层缩进的空格数

# ══════════════════════════════════════════════════════════════
# 内部状态
# ══════════════════════════════════════════════════════════════

var _lines: Array[String] = [] # 文件所有原始行
var _pos: int = 0 # 当前行索引
var _is_open: bool = false

## 当前说话角色的各项属性缓存（在有 [] 的 : 行时更新）
var _current_char_id: String = ""
var _current_display_name: String = ""
var _current_portrait: int = 1

## 每个角色的独立缓存 { char_id: { "identity": String, "align_right": bool } }
var _char_cache: Dictionary = {}

## 预读队列：解析选择器时可能产生多条 DlgLine，缓存在此
var _queue: Array = []

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

func open(path: String) -> bool:
	_reset()
	if not FileAccess.file_exists(path):
		push_error("DialogueReader: file not found: %s" % path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DialogueReader: cannot open file: %s" % path)
		return false
	var raw := file.get_as_text()
	file.close()
	_lines.assign(raw.split("\n"))
	_is_open = true
	return true

func has_next() -> bool:
	return _is_open and (_queue.size() > 0 or _pos < _lines.size())

func next() -> DlgLine:
	if not _is_open:
		return _make_error(-1, "", "Reader is not open.")
	# 先消费预读队列
	if _queue.size() > 0:
		return _queue.pop_front()
	return _parse_next_line()

func close() -> void:
	_reset()

# ══════════════════════════════════════════════════════════════
# 内部：重置状态
# ══════════════════════════════════════════════════════════════

func _reset() -> void:
	_lines.clear()
	_pos = 0
	_is_open = false
	_current_char_id = ""
	_current_display_name = ""
	_current_portrait = 1
	_char_cache.clear()
	_queue.clear()

# ══════════════════════════════════════════════════════════════
# 内部：逐行解析主循环
# ══════════════════════════════════════════════════════════════

func _parse_next_line() -> DlgLine:
	while _pos < _lines.size():
		var line_num := _pos
		var raw := _lines[_pos]
		_pos += 1

		# 跳过空行
		if raw.strip_edges() == "":
			continue

		# 计算缩进深度（此处顶层调用期望 depth=0）
		var depth := _get_indent_depth(raw, line_num)
		if depth < 0:
			# 缩进错误已在 _get_indent_depth 内报告
			continue
		var stripped := _strip_indent(raw, depth)

		return _dispatch(stripped, depth, line_num)

	_is_open = false
	return null

# ══════════════════════════════════════════════════════════════
# 内部：根据行首字符分发
# ══════════════════════════════════════════════════════════════

func _dispatch(stripped: String, depth: int, line_num: int) -> DlgLine:
	if stripped.begins_with("#"):
		# 注释：跳过，继续读下一行
		return _parse_next_line()
	elif stripped.begins_with(":"):
		return _parse_dialogue(stripped, depth, line_num)
	elif stripped.begins_with("|"):
		return _parse_choice(stripped, depth, line_num)
	elif stripped.begins_with("+"):
		return _parse_title(stripped, line_num)
	elif stripped.begins_with(";"):
		return _parse_narration(stripped, line_num)
	elif stripped.begins_with("$"):
		return _parse_script(stripped, line_num)
	elif stripped.begins_with("%"):
		return _parse_event(stripped, line_num)
	elif stripped.begins_with(">"):
		return _parse_command(stripped, line_num)
	else:
		return _make_error(line_num, stripped,
			"Unknown line prefix. Line must start with ':', ';', '|', '+', '$', '%%', '>', or '#'.")

# ══════════════════════════════════════════════════════════════
# 内部：解析 : 对话行
# ══════════════════════════════════════════════════════════════

func _parse_dialogue(stripped: String, _depth: int, line_num: int) -> DlgLine:
	# 去掉开头的 ':'
	var rest := stripped.substr(1)

	var char_id := _current_char_id
	var display_name := _current_display_name
	var portrait := _current_portrait
	var identity     = null  # null = 顺延
	var align_right  = null  # null = 顺延
	var is_offscreen := false

	# 尝试解析 [] 属性块
	if rest.lstrip(" \t").begins_with("["):
		var lstripped := rest.lstrip(" \t")
		var bracket_end := _find_bracket_end(lstripped, 0)
		if bracket_end < 0:
			return _make_error(line_num, stripped, "Unclosed '[' in dialogue attribute block.")
		var attr_block := lstripped.substr(1, bracket_end - 1)
		rest = lstripped.substr(bracket_end + 1)

		var attrs := {
			"char_id":      char_id,
			"display_name": display_name,
			"portrait":     portrait,
			"identity":     identity,
			"align_right":  align_right,
			"is_offscreen": is_offscreen,
		}
		var parse_err := _parse_char_attrs(attr_block, line_num, attrs)
		if parse_err != "":
			return _make_error(line_num, stripped, parse_err)

		char_id      = attrs["char_id"]
		display_name = attrs["display_name"]
		portrait     = attrs["portrait"]
		identity     = attrs["identity"]
		align_right  = attrs["align_right"]
		is_offscreen = attrs["is_offscreen"]

		# 更新当前说话角色缓存
		_current_char_id      = char_id
		_current_display_name = display_name
		_current_portrait     = portrait
		# 每角色独立缓存：写入 identity 和 align_right
		if not _char_cache.has(char_id):
			_char_cache[char_id] = {}
		if identity != null:
			_char_cache[char_id]["identity"] = identity
		if align_right != null:
			_char_cache[char_id]["align_right"] = align_right

	# 无 []，或已显式解析：从缓存补全未指定字段
	var cache: Dictionary = _char_cache.get(char_id, {})
	if identity == null:
		identity = cache.get("identity", "")
	if align_right == null:
		align_right = cache.get("align_right", false)

	# 话语部分：忽略角色描述和话语之间的空格
	var text := _unescape(rest.lstrip(" \t"))

	var dlg := DlgLine.DlgDialogueLine.new()
	dlg.character_id = char_id
	dlg.display_name = display_name
	dlg.portrait     = portrait
	dlg.identity     = identity
	dlg.align_right  = align_right
	dlg.is_offscreen = is_offscreen
	dlg.text         = text
	return dlg

# ══════════════════════════════════════════════════════════════
# 内部：解析 [] 内的角色属性
# ══════════════════════════════════════════════════════════════

func _parse_char_attrs(block: String, _line_num: int, attrs: Dictionary) -> String:
	## attrs 为 out 参数字典，包含 char_id/display_name/portrait/identity/align_right/is_offscreen
	## 字段标识规则：
	##   #...       → 角色 ID（必填）
	##   :...       → 显示名（裸字符串或 :\"...\" 引号包裹以支持空格）
	##   &...  / &  → 身份 / 显式清空为空字符串
	##   $N         → 差分编号
	##   <          → 角色信息区左对齐
	##   >          → 角色信息区右对齐
	##   %          → 独立存在，表示非画面角色
	var tokens := _tokenize_attr_block(block)
	var found_id := false

	for token in tokens:
		if token == "":
			continue
		elif token.begins_with("#"):
			# 角色 ID
			if found_id:
				return "Multiple character IDs in attribute block: '%s'" % token
			var id := token.substr(1)
			attrs["char_id"] = id
			found_id = true
			if attrs["display_name"] == "":
				attrs["display_name"] = CharacterRegistry.get_display_name(id)
		elif token.begins_with(":"):
			# 显示名：:裸字符串 或 :"引号字符串"
			var val := token.substr(1)
			if val.begins_with("\"") and val.ends_with("\"") and val.length() >= 2:
				attrs["display_name"] = val.substr(1, val.length() - 2)
			else:
				attrs["display_name"] = val
		elif token == "&":
			attrs["identity"] = ""
		elif token.begins_with("&"):
			var val := token.substr(1)
			if val.begins_with("\"") and val.ends_with("\"") and val.length() >= 2:
				attrs["identity"] = val.substr(1, val.length() - 2)
			else:
				attrs["identity"] = val
		elif token.begins_with("$"):
			var num_str := token.substr(1)
			if not num_str.is_valid_int():
				return "Invalid portrait number: '%s'" % token
			attrs["portrait"] = num_str.to_int()
		elif token == "<":
			attrs["align_right"] = false
		elif token == ">":
			attrs["align_right"] = true
		elif token == "%":
			attrs["is_offscreen"] = true
		else:
			return "Unknown token in attribute block: '%s'" % token

	if not found_id:
		return "Missing character ID (#...) in attribute block '[]'."
	return ""

# ══════════════════════════════════════════════════════════════
# 内部：解析 | 选择器
# ══════════════════════════════════════════════════════════════

func _parse_choice(stripped: String, depth: int, line_num: int) -> DlgLine:
	# 格式：|[`A`, `B`, `C`]
	var rest := stripped.substr(1).lstrip(" \t")
	if not rest.begins_with("["):
		return _make_error(line_num, stripped, "Choice line must have '[`...`]' after '|'.")

	var bracket_end := _find_bracket_end(rest, 0)
	if bracket_end < 0:
		return _make_error(line_num, stripped, "Unclosed '[' in choice options.")

	var options_raw := rest.substr(1, bracket_end - 1)
	var options := _parse_backtick_array(options_raw)
	if options.is_empty():
		return _make_error(line_num, stripped, "Choice line has no options.")

	var choice := DlgLine.DlgChoiceLine.new()
	choice.options = options

	# 收集缩进分支（depth+1 层的 "- N" 行）
	var branch_depth := depth + 1
	while _pos < _lines.size():
		var next_raw := _lines[_pos]
		if next_raw.strip_edges() == "":
			_pos += 1
			continue
		var nd := _get_indent_depth(next_raw, _pos)
		if nd != branch_depth:
			break
		_pos += 1
		var ns := _strip_indent(next_raw, nd)

		if not ns.begins_with("- "):
			return _make_error(_pos - 1, next_raw, "Expected '- <index>' inside choice block.")

		var idx_str := ns.substr(2).strip_edges()
		if not idx_str.is_valid_int():
			return _make_error(_pos - 1, next_raw, "Choice branch index is not a valid integer: '%s'" % idx_str)
		var idx := idx_str.to_int()
		if idx < 0 or idx >= options.size():
			return _make_error(_pos - 1, next_raw,
				"Choice branch index %d out of range (0..%d)." % [idx, options.size() - 1])

		# 收集该分支的内容行（depth+2 层）
		# 逐行收集，每次 _dispatch 后立即记录，不依赖 _dispatch 内部读取
		var branch_lines: Array = []
		var content_depth := branch_depth + 1
		while _pos < _lines.size():
			var cr := _lines[_pos]
			if cr.strip_edges() == "":
				_pos += 1
				continue
			var cd := _get_indent_depth(cr, _pos)
			if cd < content_depth:
				break
			# 只处理 content_depth 层的行，更深层（续行）由 _dispatch 内部处理
			if cd > content_depth:
				_pos += 1
				continue
			_pos += 1
			var cs := _strip_indent(cr, content_depth)
			var branch_line := _dispatch(cs, content_depth, _pos - 1)
			if branch_line != null:
				branch_lines.append(branch_line)

		choice.branches[idx] = branch_lines
		print("[DEBUG] branch %d: %d lines" % [idx, branch_lines.size()])

	return choice

# ══════════════════════════════════════════════════════════════
# 内部：解析 + 标题行
# ══════════════════════════════════════════════════════════════

func _parse_title(stripped: String, line_num: int) -> DlgLine:
	# 格式：+[`章节编号`, `大标题`, `小标题`]
	var rest := stripped.substr(1).lstrip(" \t")
	if not rest.begins_with("["):
		return _make_error(line_num, stripped, "Title line must have '[`...`]' after '+'.")
	var bracket_end := _find_bracket_end(rest, 0)
	if bracket_end < 0:
		return _make_error(line_num, stripped, "Unclosed '[' in title.")

	var items := _parse_backtick_array(rest.substr(1, bracket_end - 1))
	if items.size() < 2:
		return _make_error(line_num, stripped, "Title line requires at least chapter number and main title.")

	var t := DlgLine.DlgTitleLine.new()
	t.chapter = items[0]
	t.title = items[1]
	t.subtitle = items[2] if items.size() >= 3 else ""
	return t

# ══════════════════════════════════════════════════════════════
# 内部：解析 ; 旁白行
# ══════════════════════════════════════════════════════════════

func _parse_narration(stripped: String, _line_num: int) -> DlgLine:
	var n := DlgLine.DlgNarrationLine.new()
	n.text = _unescape(stripped.substr(1).lstrip(" \t"))
	return n

# ══════════════════════════════════════════════════════════════
# 内部：解析 $ GDScript 行
# ══════════════════════════════════════════════════════════════

func _parse_script(stripped: String, _line_num: int) -> DlgLine:
	var s := DlgLine.DlgScriptLine.new()
	s.code = _unescape(stripped.substr(1).lstrip(" \t"))
	return s

# ══════════════════════════════════════════════════════════════
# 内部：解析 % 触发事件行
# ══════════════════════════════════════════════════════════════

func _parse_event(stripped: String, _line_num: int) -> DlgLine:
	var e := DlgLine.DlgEventLine.new()
	e.event_name = _unescape(stripped.substr(1).lstrip(" \t"))
	return e

# ══════════════════════════════════════════════════════════════
# 内部：解析 > 命令行
# ══════════════════════════════════════════════════════════════

func _parse_command(stripped: String, line_num: int) -> DlgLine:
	var rest := stripped.substr(1).lstrip(" \t")
	var tokens := rest.split(" ", false)
	if tokens.is_empty():
		return _make_error(line_num, stripped, "Empty command after '>'.")

	var c := DlgLine.DlgCommandLine.new()
	c.command = tokens[0].to_lower()

	# 解析参数：支持 "key:value" 命名参数和纯位置参数
	var positional := 0
	for i in range(1, tokens.size()):
		var tok := tokens[i]
		if ":" in tok:
			var kv := tok.split(":", false, 1)
			c.params[kv[0]] = kv[1]
		else:
			# 位置参数用数字索引存储
			c.params[positional] = tok
			positional += 1

	return c

# ══════════════════════════════════════════════════════════════
# 工具：计算行缩进深度
# ══════════════════════════════════════════════════════════════

func _get_indent_depth(raw: String, line_num: int) -> int:
	var spaces := 0
	var tabs := 0
	for ch in raw:
		if ch == "\t":
			tabs += 1
		elif ch == " ":
			spaces += 1
		else:
			break

	if tabs > 0 and spaces > 0:
		push_error("DialogueReader line %d: mixed tabs and spaces." % line_num)
		return -1

	if tabs > 0:
		return tabs
	if spaces > 0:
		if spaces % INDENT_SPACES != 0:
			push_error("DialogueReader line %d: indent (%d spaces) is not a multiple of %d." \
				% [line_num, spaces, INDENT_SPACES])
			return -1
		return spaces / INDENT_SPACES as int
	return 0

func _strip_indent(raw: String, depth: int) -> String:
	# 按 depth 级剥掉缩进
	if raw.begins_with("\t"):
		return raw.substr(depth)
	return raw.substr(depth * INDENT_SPACES)

# ══════════════════════════════════════════════════════════════
# 正则：转义序列或目标字符，用于 _find_bracket_end / _parse_backtick_array
# ══════════════════════════════════════════════════════════════

## 匹配：转义序列（\+任意字符）| 括号字符
## 捕获组 1 = 真实括号（未转义）
static var _rx_bracket: RegEx = RegEx.create_from_string(r"\\[\s\S]|(\[|\])")

## 匹配：转义序列 | 反引号
## 捕获组 1 = 真实反引号（未转义）
static var _rx_backtick: RegEx = RegEx.create_from_string(r"\\[\s\S]|(`)")

# ══════════════════════════════════════════════════════════════
# 工具：在字符串中找到配对的 ] 位置（感知 \[ \] 转义）
# ══════════════════════════════════════════════════════════════

func _find_bracket_end(s: String, start: int) -> int:
	var depth := 0
	for m in _rx_bracket.search_all(s, start):
		var ch := m.get_string(1)
		if ch == "":
			continue  # 转义序列，跳过
		if ch == "[":
			depth += 1
		else:
			depth -= 1
			if depth == 0:
				return m.get_start(1)
	return -1

# ══════════════════════════════════════════════════════════════
# 工具：解析反引号数组 `A`, `B`, `C`（感知 \` 转义）
# ══════════════════════════════════════════════════════════════

func _parse_backtick_array(raw: String) -> Array[String]:
	var result: Array[String] = []
	var in_item := false
	var item_start := 0
	for m in _rx_backtick.search_all(raw):
		if m.get_string(1) == "":
			continue  # 转义序列，跳过
		# 真实反引号
		if not in_item:
			in_item   = true
			item_start = m.get_end(1)
		else:
			# 提取 item_start..m.get_start(1) 并 unescape
			result.append(_unescape(raw.substr(item_start, m.get_start(1) - item_start)))
			in_item = false
	return result

# ══════════════════════════════════════════════════════════════
# 工具：对 [] 内容分词（尊重 "..." 引号）
# ══════════════════════════════════════════════════════════════

func _tokenize_attr_block(block: String) -> Array[String]:
	var tokens: Array[String] = []
	var current := ""
	var in_quote := false
	var i := 0
	while i < block.length():
		var ch := block[i]
		if ch == "\\" and i + 1 < block.length():
			# 转义：跳过转义字符，保留下一个字符
			current += block[i + 1]
			i += 2
			continue
		if ch == "\"" || ch == "\'" || ch == "`":
			in_quote = !in_quote
			current += ch
		elif ch == " " and not in_quote:
			if current != "":
				tokens.append(current)
				current = ""
		else:
			current += ch
		i += 1
	if current != "":
		tokens.append(current)
	return tokens

# ══════════════════════════════════════════════════════════════
# 工具：处理转义字符
# ══════════════════════════════════════════════════════════════

func _unescape(s: String) -> String:
	var result := ""
	var i := 0
	while i < s.length():
		if s[i] == "\\" and i + 1 < s.length():
			result += s[i + 1]
			i += 2
		else:
			result += s[i]
			i += 1
	return result

# ══════════════════════════════════════════════════════════════
# 工具：创建错误行
# ══════════════════════════════════════════════════════════════

func _make_error(line_num: int, raw: String, msg: String) -> DlgLine.DlgErrorLine:
	push_error("DialogueReader line %d: %s" % [line_num, msg])
	var e := DlgLine.DlgErrorLine.new()
	e.message = msg
	e.line_num = line_num
	e.raw = raw
	return e
