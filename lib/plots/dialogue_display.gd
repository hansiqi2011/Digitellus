class_name DialogueDisplay
extends CanvasLayer

## 对话显示器。
## 读取 DialogueReader 输出的 DlgLine，驱动 UI 显示。
## process_mode = ALWAYS，暂停时仍可推进对话。
##
## 用法：
##   dialogue_display.start("res://data/plots/dialogues/0-1.dgtl.dlg")

# ══════════════════════════════════════════════════════════════
# 信号
# ══════════════════════════════════════════════════════════════

## 对话正常结束（>end / 文件末尾）
signal dialogue_ended

## 触发事件（% 语句）
signal event_triggered(event_name: String)

# ══════════════════════════════════════════════════════════════
# 节点引用
# ══════════════════════════════════════════════════════════════

@onready var _panel:          Control        = $Panel
@onready var _hbox:           HBoxContainer  = $Panel/HBox
@onready var _char_area:      PanelContainer = $Panel/HBox/CharArea
@onready var _portrait_box:   PanelContainer = $Panel/HBox/CharArea/VBox/PortraitBox
@onready var _portrait:       TextureRect    = $Panel/HBox/CharArea/VBox/PortraitBox/Portrait
@onready var _name_label:     Label          = $Panel/HBox/CharArea/VBox/NameLabel
@onready var _identity_label: Label          = $Panel/HBox/CharArea/VBox/IdentityLabel
@onready var _text_label:     RichTextLabel  = $Panel/HBox/TextArea/TextLabel

@onready var _title_screen:   Control = $TitleScreen
@onready var _chapter_label:  Label   = $TitleScreen/TitleBox/VBox/ChapterLabel
@onready var _title_label:    Label   = $TitleScreen/TitleBox/VBox/TitleLabel
@onready var _subtitle_label: Label   = $TitleScreen/TitleBox/VBox/SubtitleLabel

@onready var _choice_panel:     Control       = $ChoicePanel
@onready var _choice_vbox:      VBoxContainer = $ChoicePanel/VBox
@onready var _narration_panel:  PanelContainer = $NarrationPanel
@onready var _narration_label:  RichTextLabel  = $NarrationPanel/NarrationLabel

# ══════════════════════════════════════════════════════════════
# 内部状态
# ══════════════════════════════════════════════════════════════

## RefCounted — 可以是 DialogueReader 或内部的 _BranchReader，统一用弱类型
var _reader = null
var _waiting_input:  bool           = false
var _in_title:       bool           = false
var _current_choice: DlgLine.DlgChoiceLine = null

## 选择器嵌套栈：每层存 { choice: DlgChoiceLine, reader: DialogueReader }
## 目前用简化方式：选择器分支内容已在解析时内联，栈只用于 break/reselect 计数
var _choice_stack:   Array          = []

# ══════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
		# 消费输入，防止穿透到玩家
		get_viewport().set_input_as_handled()
		if _waiting_input:
			_waiting_input = false
			_advance()

# ══════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════

func start(path: String) -> void:
	_reader = DialogueReader.new()
	if not _reader.open(path):
		push_error("DialogueDisplay: cannot open '%s'" % path)
		return
	show()
	_panel.hide()
	_title_screen.hide()
	_choice_panel.hide()
	_narration_panel.hide()
	_choice_stack.clear()
	# 暂停游戏，阻断玩家操控（DisplayDisplay 自身 ALWAYS，仍可响应输入）
	get_tree().paused = true
	_advance()

func stop() -> void:
	if _reader:
		_reader.close()
		_reader = null
	hide()
	get_tree().paused = false
	dialogue_ended.emit()

# ══════════════════════════════════════════════════════════════
# 内部：推进到下一条
# ══════════════════════════════════════════════════════════════

func _advance() -> void:
	if _reader == null or not _reader.has_next():
		stop()
		return

	var line := _reader.next() as DlgLine
	if line == null:
		stop()
		return

	_handle_line(line)

func _handle_line(line: DlgLine) -> void:
	if line is DlgLine.DlgDialogueLine:
		_show_dialogue(line as DlgLine.DlgDialogueLine)

	elif line is DlgLine.DlgChoiceLine:
		_show_choice(line as DlgLine.DlgChoiceLine)

	elif line is DlgLine.DlgTitleLine:
		_show_title(line as DlgLine.DlgTitleLine)

	elif line is DlgLine.DlgNarrationLine:
		_show_narration(line as DlgLine.DlgNarrationLine)

	elif line is DlgLine.DlgScriptLine:
		_execute_script((line as DlgLine.DlgScriptLine).code)
		_advance()

	elif line is DlgLine.DlgEventLine:
		event_triggered.emit((line as DlgLine.DlgEventLine).event_name)
		_advance()

	elif line is DlgLine.DlgCommandLine:
		_handle_command(line as DlgLine.DlgCommandLine)

	elif line is DlgLine.DlgErrorLine:
		# 错误行：跳过继续（错误已由解析器 push_error）
		_advance()

# ══════════════════════════════════════════════════════════════
# 显示：对话
# ══════════════════════════════════════════════════════════════

func _show_dialogue(line: DlgLine.DlgDialogueLine) -> void:
	_title_screen.hide()
	_choice_panel.hide()
	_narration_panel.hide()
	_panel.show()

	_name_label.text     = line.display_name
	_identity_label.text = line.identity if line.identity != null else ""

	# 头像：portrait_box 始终显示以保持 CharArea 宽度；无图时清空纹理
	_portrait_box.show()
	if line.portrait == 0 or line.is_offscreen:
		_portrait.texture = null
	else:
		var tex := CharacterRegistry.get_portrait(line.character_id, line.portrait)
		_portrait.texture = tex

	# 对齐：左对齐时 CharArea 在 HBox 首位，右对齐时移到末位
	var right: bool = line.align_right if line.align_right != null else false
	if right:
		_hbox.move_child(_char_area, _hbox.get_child_count() - 1)
	else:
		_hbox.move_child(_char_area, 0)

	_text_label.text = line.text

	_waiting_input = true

# ══════════════════════════════════════════════════════════════
# 显示：选择器
# ══════════════════════════════════════════════════════════════

func _show_choice(choice: DlgLine.DlgChoiceLine) -> void:
	_panel.hide()
	_title_screen.hide()
	_choice_panel.show()
	_current_choice = choice
	_choice_stack.append(choice)

	# 清空旧按钮
	for child in _choice_vbox.get_children():
		child.queue_free()

	# 生成选项按钮
	for i in range(choice.options.size()):
		var btn := Button.new()
		btn.text = choice.options[i]
		var idx := i  # 捕获
		btn.pressed.connect(func(): _on_choice_selected(idx))
		_choice_vbox.add_child(btn)

func _on_choice_selected(idx: int) -> void:
	_choice_panel.hide()
	if _current_choice == null:
		_advance()
		return

	var branch: Array = _current_choice.branches.get(idx, [])
	# 将分支内容插入队列前端（通过临时 reader 包装）
	_reader = _BranchReader.new(_reader, branch)
	_current_choice = null
	_advance()

# ══════════════════════════════════════════════════════════════
# 显示：标题
# ══════════════════════════════════════════════════════════════

func _show_title(line: DlgLine.DlgTitleLine) -> void:
	_panel.hide()
	_choice_panel.hide()
	_narration_panel.hide()
	_title_screen.show()

	_chapter_label.text     = line.chapter
	_title_label.text       = line.title
	_subtitle_label.text    = line.subtitle
	_subtitle_label.visible = line.subtitle != ""

	_waiting_input = true

# ══════════════════════════════════════════════════════════════
# 显示：旁白
# ══════════════════════════════════════════════════════════════

func _show_narration(line: DlgLine.DlgNarrationLine) -> void:
	_panel.hide()
	_choice_panel.hide()
	_title_screen.hide()
	_narration_panel.show()

	_narration_label.text = line.text

	_waiting_input = true

# ══════════════════════════════════════════════════════════════
# 执行：GDScript 代码
# ══════════════════════════════════════════════════════════════

func _execute_script(code: String) -> void:
	var expr := Expression.new()
	var err  := expr.parse(code)
	if err != OK:
		push_error("DialogueDisplay: script parse error: %s" % expr.get_error_text())
		return
	var result = expr.execute([], self, true)
	if expr.has_execute_failed():
		push_error("DialogueDisplay: script execute error: %s" % expr.get_error_text())

# ══════════════════════════════════════════════════════════════
# 处理：命令
# ══════════════════════════════════════════════════════════════

func _handle_command(cmd: DlgLine.DlgCommandLine) -> void:
	match cmd.command:
		"end":
			stop()

		"break":
			var levels: int = int(cmd.params.get(0, cmd.params.get("level", 1)))
			# 弹出 levels 层选择器栈
			for i in range(levels):
				if _choice_stack.size() > 0:
					_choice_stack.pop_back()
				else:
					# 层级溢出或选择器外 = end
					stop()
					return
			_advance()

		"reselect":
			var levels: int = int(cmd.params.get(0, cmd.params.get("level", 1)))
			if _choice_stack.size() < levels:
				push_error("DialogueDisplay: >reselect %d outside of sufficient choice nesting." % levels)
				_advance()
				return
			var target_choice := _choice_stack[_choice_stack.size() - levels] as DlgLine.DlgChoiceLine
			# 弹出到目标层
			for i in range(levels - 1):
				_choice_stack.pop_back()
			_show_choice(target_choice)

		_:
			push_warning("DialogueDisplay: unknown command '>%s'" % cmd.command)
			_advance()


# ══════════════════════════════════════════════════════════════
# 内部辅助：分支内容 Reader 包装
# ══════════════════════════════════════════════════════════════

## 将已解析的 DlgLine 数组包装为 Reader 接口，
## 分支读完后自动回退到外层 reader。
class _BranchReader extends RefCounted:
	var _outer: RefCounted   # DialogueReader 或另一个 _BranchReader
	var _lines: Array
	var _pos:   int = 0

	func _init(outer, lines: Array) -> void:
		_outer = outer
		_lines = lines

	func has_next() -> bool:
		if _pos < _lines.size():
			return true
		return _outer != null and _outer.has_next()

	func next():
		if _pos < _lines.size():
			var l = _lines[_pos]
			_pos += 1
			return l
		if _outer != null:
			return _outer.next()
		return null

	func close() -> void:
		if _outer != null:
			_outer.close()
