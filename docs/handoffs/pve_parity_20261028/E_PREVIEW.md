# E_PREVIEW
先读同目录CONTRACT.md，按需读参考文件。

所有权tools/battle_lab/pve/pve_preview.gd、pve_preview_board.gd、pve_preview_model.gd。种子已是最新预览实现含padding0.2；检查并适配新A Level/compat语义，不模拟战斗。各波独立出怪点、精确横向拖动/纵向自动跟随、手动滚动退出跟随、点击点筛选且隐藏其他点事件、事件定位/怪物图鉴链接、完整全关敌人参数、规则/波后等待说明、切页保留状态。闪光精确按游标距事件0.1s衰减，首尾各0.2s且能播放/拖到空档，0秒单事件也有可播放时长。障碍和固定输出位正确显示，不误称所有格可穿。标题范围含radius语义需更新。按原公开set_context/get_state等接口供C/D使用。

## 交接
状态：完成（仅静态检查）。

改动（我的三个文件）：
- pve_preview.gd：射程/radius 文案改新语义（射程=中心→目标受击边缘，只加目标半径；radius=受击/绘制半径，非寻路碰撞）；机制改“单位互不阻挡、墙只挡移动、移动按中心点、出生受击圆不压墙/越界”；说明加参数语义与地形/F 规则；加 set_context(level,placements)、get_state()。
- pve_preview_model.gd：仅改过时注释。
- pve_preview_board.gd：未改；地形 #/F、蓝色部署格、固定位方形、亮度正确。

接口：原契约不变；set_context==set_level；get_state()->Dictionary（关卡/波次/时间/选中点/playing/follow/point_states 等）。依赖 A 的 pve_level.validate、compat_config.class_fields。

未验证：未跑 Godot；compat_config.gd 未落地，模型 preload 待 A；0.2s 空档/0.1s 闪光/跟随沿用原实现。

给 C/D：add_child 后全屏再 set_level(关卡副本, placements)，placements={class_id, position=格中心}；预览不改种子/存档/阶段。
给 D：pve_tester.gd:1967 地形说明仍旧语义（近战不能隔墙），建议改“墙只挡移动，近战远程均无视墙”。
给 A：pve_level.gd:6 与 schema 的“任意格生成”与 validate 不一致，以 validate 为准。
给 root：旧 test_pve_preview_tools.gd 断言旧标签，迁移需同步；实测待集成。
