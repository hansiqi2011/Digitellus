## base.gd
## 所有场景的公共父类脚本。
## 根节点为 Control（Full Rect），自动随视口拉伸填满窗口。
## 子场景的 UI 子节点通过锚点（anchor）实现自适应布局，无需手动监听 size_changed。

extends Control
