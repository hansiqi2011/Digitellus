- bug
    - Judas的攻击无法触发攻击对象的反馈。
        - 原因已找到：Judas的Weapon的HitArea：
        For performance reasons (collisions are all processed at the same time) this list（指Array[Node2D] Area2D.get_overlapping_bodies() const的返回值） is modified once during the physics step, not immediately after objects are moved. Consider using signals instead. （来自godot文档）
        请解决。
- todo
    - 引入Event机制作为状态转换信号