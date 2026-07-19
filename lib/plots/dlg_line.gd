class_name DlgLine
extends RefCounted

## 对话语句基类。
## 所有具体语句类型继承此类。

# ══════════════════════════════════════════════════════════════
# 子类：DlgDialogueLine — : 对话语句
# ══════════════════════════════════════════════════════════════

class DlgDialogueLine extends DlgLine:
	## 角色 ID（裸字符串，唯一标识）
	var character_id:   String = ""
	## 角色显示名（"..."格式，省略则用资源默认名）
	var display_name:   String = ""
	## 角色身份（&...，空字符串=已显式清空，null=未指定/顺延）
	var identity        = null   # String or null
	## 头像差分编号（-1：未指定/顺延，0：不显示，>=1：差分编号）
	var portrait:       int    = -1
	## 是否为非画面角色（%标记）
	var is_offscreen:   bool   = false
	## 对齐方式（null=未指定/顺延，false=左对齐，true=右对齐）
	## < 标识符 → false，> 标识符 → true，省略 → null（顺延）
	var align_right = null   # bool or null
	## 话语正文（md格式）
	var text:           String = ""

# ══════════════════════════════════════════════════════════════
# 子类：DlgChoiceLine — | 选择器
# ══════════════════════════════════════════════════════════════

class DlgChoiceLine extends DlgLine:
	## 选项文本列表（按索引）
	var options:  Array[String] = []
	## 各分支语句列表：{ 索引 int: Array[DlgLine] }
	## 未出现的索引对应分支为空
	var branches: Dictionary    = {}

# ══════════════════════════════════════════════════════════════
# 子类：DlgTitleLine — + 全屏标题
# ══════════════════════════════════════════════════════════════

class DlgTitleLine extends DlgLine:
	## 章节编号（顶部小字）
	var chapter:    String = ""
	## 章节大标题
	var title:      String = ""
	## 章节小标题（可省略）
	var subtitle:   String = ""

# ══════════════════════════════════════════════════════════════
# 子类：DlgNarrationLine — ; 旁白
# ══════════════════════════════════════════════════════════════

class DlgNarrationLine extends DlgLine:
	## 旁白正文（md格式）
	var text: String = ""

# ══════════════════════════════════════════════════════════════
# 子类：DlgScriptLine — $ GDScript 代码
# ══════════════════════════════════════════════════════════════

class DlgScriptLine extends DlgLine:
	## 要执行的 GDScript 代码字符串
	var code: String = ""

# ══════════════════════════════════════════════════════════════
# 子类：DlgEventLine — % 触发事件
# ══════════════════════════════════════════════════════════════

class DlgEventLine extends DlgLine:
	## 事件名称
	var event_name: String = ""

# ══════════════════════════════════════════════════════════════
# 子类：DlgCommandLine — > 预定义命令
# ══════════════════════════════════════════════════════════════

class DlgCommandLine extends DlgLine:
	## 命令名（如 "end"、"break"、"reselect"）
	var command: String = ""
	## 具名参数表：{ 参数名: 值 }
	var params:  Dictionary = {}

# ══════════════════════════════════════════════════════════════
# 子类：DlgErrorLine — 解析错误占位
# ══════════════════════════════════════════════════════════════

class DlgErrorLine extends DlgLine:
	## 错误描述
	var message:  String = ""
	## 出错的原始行号
	var line_num: int    = -1
	## 出错的原始内容
	var raw:      String = ""
