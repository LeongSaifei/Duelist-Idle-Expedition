# C_TESTER
先读同目录CONTRACT.md，按需读参考文件。

所有权：tools/battle_lab/pve/pve_tester.gd、board_view.gd。旧最新tester移植新BufferedPlayback，战斗逻辑只后台推进；固定1x，删/禁战斗倍率。参照B卡公开接口；UI不再自己step PveSim、不再使用旧导航加载器。把old board复制版绘制参数对齐point snapshot，保留地形/固定输出格/弹体/AOE/调试射程与目标。UI默认玩家取compat最新7/24/12/15和warrior160。日志10/300展开自动pause收起不resume、阵容独立读写和seed/重试/输入锁/0.5s真实延迟/显示PvE及缓冲诊断。预览调用E的set_context等原接口，编辑器试运行back支持。可以加tester back按钮供root回红蓝台；不要改lab.gd。确保窗口1280x850布局可用、中文正常对比度。

## 交接

状态：完成（仅静态检查，未跑 Godot）。

改动：
- pve_tester.gd：固定 1x 后台 BufferedPlayback；删除倍率、导航预热和 UI 自行 step；advance/pause/resume/single_step/close 走 B 接口；日志10/300、展开自动暂停、收起不恢复；0.5s 真实结果显示；seed/重试/输入锁/阵容读写保留；职业默认只读 compat（含 warrior160）；新增 BufferLabel/DefaultsLabel，移除 SpeedOption；预览优先 set_context（1/2/3参自适应）兼容 set_level；保留 back_requested/set_back_available 及旧 API。
- board_view.gd：radius 取 snapshot，缺失回退 body_size/hurt_radius；调试射程环改为 range（不加自身半径）；地形/F/弹体/AOE/索敌/固定格保留。

接口：Tester 旧 API 不变；is_loading()/loading_progress() 改报缓冲状态。Playback 依赖 B 卡签名。

未验证：未跑 Godot；compat_config、buffered_playback、E 的 set_context 未落地；事件去重用“drain 非空优先”。

给 D/E/root：D 嵌入时 back 默认可见，可调 set_back_available；E 建议 set_context(level, placements[, seed]) 返回错误数组；root 独立窗口最小 1280x850，嵌入不改主窗口；旧测试引用 SpeedOption 需改。B 若改事件语义请同步。
