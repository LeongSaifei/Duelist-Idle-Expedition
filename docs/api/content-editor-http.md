<!-- doc-meta: kind=generated status=generated -->
# 本地内容编辑器 HTTP API 参考

[API 参考索引](README.md) · [内容注册与编辑器指南](../development/content-registration.md) · [检查与验收](../development/testing.md)

本页由 `tools/api_doc_extractor.py` 从 `tools/content_editor/server.py` 自动抽取生成，涵盖全部 `GET` / `POST` 路由与本地安全守卫契约，严禁手工编辑生成区块。运行 `python3 tools/sync_docs_generated.py` 同步最新路由。

<!-- GENERATED:BEGIN:api_content_editor_http -->
> 以下 HTTP 接口清单由 `python3 tools/sync_docs_generated.py` 直接解析 `tools/content_editor/server.py` AST 生成（共 **12** 条路由）；严禁手工修改生成区。

### 访问安全与通用响应约定

- **本地绑定**：仅接受 `Host: 127.0.0.1:<port>` 或 `localhost:<port>`（非本地返回 `403`）。
- **POST 校验头**：所有 `POST` 接口必须携带同源 `Origin`、自定义头 `X-Content-Editor: 1`、`Content-Type: application/json`，且请求体 `0 < Content-Length <= 100000`。
- **通用状态码**：`200` 成功、`403` 来源/请求头非法、`404` 未知地址或图标、`409` 磁盘修订冲突（保留草稿不覆写）、`422` 校验失败或参数非法。

### 路由清单

| Method | Endpoint | 请求参数 / 载荷 | 行为与响应 |
| --- | --- | --- | --- |
| `GET` | `/api/ai-tasks` | 无 | 返回待处理的「交给 AI 完善」任务书列表 |
| `GET` | `/api/catalog` | `?module=<name>`（可选） | 返回指定模块或全量可编辑目录记录、修订版本与工作区路径 |
| `GET` | `/icon-image/<id>` | 路径参数 `id` | 返回已登记图标的原始 SVG/PNG 预览字节 |
| `GET` | `/resource-icon/<id>` | 路径参数 `id` | 返回资源图标（`resources/<id>`）的原始预览字节 |
| `POST` | `/api/editor-session` | `{id, active}` | 上报编辑器浏览器标签页心跳/关闭状态，用于空闲自动退出 |
| `POST` | `/api/ai-save` | 任务书保存载荷 | 保存并更新 AI 待补全任务草稿 |
| `POST` | `/api/actor-clip` | `{key, action}` | 导出指定角色动作预览帧片段 |
| `POST` | `/api/references` | `{module, key}` | 查询指定记录在全仓配置与文案中的反向引用列表 |
| `POST` | `/api/stage-art` | 关卡编辑载荷 `{key, ...}` | 调用无头 Godot 渲染并返回 Base64 PNG 关卡预览图 |
| `POST` | `/api/verify` | `{module, key, ...}` | 按模块分派执行发布前校验（文案/人物/关卡/无头物品验证） |
| `POST` | `/api/preview` | 编辑提交载荷 | 执行发布校验与差异预演，返回 `{diff, files}` 不落盘 |
| `POST` | `/api/save` | 编辑提交载荷 | 通过发布校验与并发修订检查后原子写入磁盘（冲突返回 409） |
<!-- GENERATED:END:api_content_editor_http -->
