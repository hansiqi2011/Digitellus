class_name ComboGraph
extends Resource

## 连招树。
## 以 root 为根节点，root.children 为第一层可触发招式。
## 由武器 .tres 文件中的 combo_graph 字段持有，
## 在编辑器 Inspector 中手动配置。

## 根节点（抽象入口，conditions = [[AlwaysCondition()]]，无效果）。
@export var root: ComboNode = null
