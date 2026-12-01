# scripts/models/ 开发守则（Codex 就近生效）

修改或新建本目录下任何业务模型脚本时，必须遵守以下硬性架构红线：

1. **严格 6 层 DAG 与动作分发**：严禁反向 `preload` / `load` `scripts/views/` 或 `scripts/controllers/`；禁止往 `scripts/models/game_model.gd` 新增巨型 `match action:`；新增玩家动作按业务域注册到 `scripts/models/actions/*_actions.gd` 并由 `ActionRegistry` 分发。
2. **快照必须纯只读零副作用**：任何 `snapshot()` / `snapshot_*()` 函数不得调用 `ensure_state()`、`ensure_inventory()`、`ensure_shop()`、`ensure_daily_offers()` 或修改 `model.state`。
3. **零环引用与静态类型**：拆分出的无环协作模块（`RefCounted`）只以方法参数接收 `model` / `state`，严禁长期持有反向强引用导致退出时 `ObjectDB` 泄漏；所有函数参数与返回值保持 100% 静态类型注解且零未使用变量。
4. **并发、日志与线程**：除 `scripts/battle_core/point_circle/buffered_sim.gd` 专用 `Semaphore` 模拟线程外，禁止使用 `Thread.new()`，后台预热统一走 `WorkerService`；运行时禁裸 `print()`（走 `AppServices.of(self).logger`）。
5. **存档与 UID**：持久化字段变更同步更新 `SaveSchema`、`scripts/services/save_validation/`、迁移链与 `tests/fixtures/saves/v<CURRENT_VERSION>.json` 夹具；新建 `.gd` 必须运行 `Godot --headless --path . --import` 提交 `.gd.uid`。
6. **强类型契约**：跨层战斗/经济数据优先复用 `BattleUnitSpec`（`StatMapper.to_unit_spec()`）与 `EconomyDelta`（`RewardPipeline.to_economy_delta()`）。
