# scripts/models/ 开发守则（Codex 就近生效）

修改或新建本目录下任何业务模型脚本时，必须遵守以下硬性架构红线：

1. **严格 MVC 与动作分发**：禁止往 `scripts/models/game_model.gd` 新增巨型 `match action:`；新增玩家动作按业务域注册到 `scripts/models/actions/*_actions.gd` 并由 `ActionRegistry` 分发。
2. **快照必须纯只读零副作用**：任何 `snapshot()` / `snapshot_*()` 函数不得调用 `ensure_state()`、`ensure_inventory()`、`ensure_shop()`、`ensure_daily_offers()` 或修改 `model.state`。
3. **零环引用协作**：拆分出的无环协作模块（`RefCounted`）只以方法参数接收 `model` / `state`，严禁长期持有反向强引用导致退出时 `ObjectDB` 泄漏。
4. **并发与线程**：除 `scripts/battle_core/point_circle/buffered_sim.gd` 专用 `Semaphore` 模拟线程外，禁止使用 `Thread.new()`，后台预热统一走 `WorkerService`。
5. **存档与 UID**：持久化字段变更同步更新 `SaveSchema`、`scripts/services/save_validation/` 与迁移链；新建 `.gd` 必须运行 `Godot --headless --path . --import` 提交 `.gd.uid`。
6. **强类型契约**：跨层战斗/经济数据优先复用 `BattleUnitSpec`（`StatMapper.to_unit_spec()`）与 `EconomyDelta`（`RewardPipeline.to_economy_delta()`）。
