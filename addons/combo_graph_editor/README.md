# Combo Graph Editor

Godot 内置的键盘优先 `ComboGraph` 编辑器。点击编辑器顶部 **Combo Graph** 主屏标签，可在完整中央区域编辑状态、转移、入口和验证结果；宽度随左右 Dock 调整。

## 操作

- 工具栏下拉框会扫描 `data/combos/*.tres`，自动载入上次使用的图；首次打开时载入第一张图
- Inspector 已显示 ComboGraph 时，也可点击 `Load Inspector`，它会按资源路径重新载入
- 点击 `Pop Out` 可打开独立浮动窗口，并自由拖动窗口边缘调整宽度和高度
- `A`：按工具栏类型添加状态
- `Delete`：删除选中状态
- `F2`：重命名状态并原子更新全部引用
- `Ctrl+D`：复制选中状态
- `/`：搜索并定位状态
- `F`：将现有节点缩放并居中到可见画布
- 从节点绿色端口拖到目标节点：创建转移
- 拖动已有转移端口：重定向
- 小地图使用持久化的 `ComboState.editor_position` 计算节点范围和当前视口
- 右键断开连线：删除转移
- 选择节点或点击转移的 `E`：在原生 Inspector 编辑 Resource

所有拓扑修改使用 Godot Editor Undo/Redo。画布直接读写 `.tres`，不维护第二种数据格式。节点位置保存在 `ComboState.editor_position`，不参与运行时逻辑。
