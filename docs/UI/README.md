<!-- doc-meta: kind=index status=active -->
# 页面与操作

[文档导航](../README.md) · [布局、字体与交互](design-principles.md) · [场景编辑](scene-editing.md) · [五职业养成](../gameplay/progression/design.md)

## 居所

点选已招募的角色，右侧卷宗显示属性、技能与养成操作。查看下一级时，同时展示当前值、增加值和所需资材。编队在远征整备完成。

## 图鉴

按人物、魔物、邻里、器物、地志和岁时分卷浏览。详情由正式名、事实表和故事组成；事实表每行最多五项。角色培养入口回到居所。

## 本阵

从庭院进入库房、主殿、招贤馆、茶亭或商铺。主殿管理营地扩建，招贤馆查看来访角色；购买或扩建前列出所需资材。

## 锻造坊

按操作选工位。新旅团在这里管理装备；旧旅团沿用材料熔炉、刀铭铁砧、工坊技艺和战备药油。预览列出产物、消耗和可执行次数。

## 行囊

先选类别和器物，再显示用途与可执行动作。有数量的操作显示本次数量；可陈设小物支持选取或拖入陈设位。

## 商铺

选中商品后调整数量，确认前显示总价。限购、库存、持有数量和可用资材按当前交易方向计算。

## 远征整备

选甲队或乙队、选关、调整成员与站位，再确认出发。读档、选关和离开页面都不会自行开战。

## 战斗

战场显示实际出战队伍及其成员。结算展示本场奖励，返回后清除战斗页的临时状态。

## 关卡地标

十个区域各有五个地标。图片按关卡 ID 登记，脚底锚点固定；图集重建与规格见[图标素材](../../assets/icons/README.md)。

## 功绩阁

进入时优先定位待领奖励。玩家可用键盘选择绘马牌、查看条件或领取奖励；条件数据见[成就规则](../gameplay/ACHIEVEMENTS.md)。

## 历书

月历和未来七日共享营地日期。点击日期查看节庆与气候；在日内曲线上移动可预览，点击可固定时刻。

## 天象

天象告知窗独立显示天气变化，避免抢占当前操作焦点。天气和季节数据见[营地天气](../gameplay/CAMP_WEATHER.md)。

## 设置

显示、音频和操作偏好独立保存。进度页提供存档导入、导出与恢复，开始新旅团前备份原进度。

## 小悬浮窗待办

在 `FloatingReminders.collect()` 登记稳定 ID、状态来源和优先级。相同事项合并显示，处理后消失，空态显示「放松一下吧」。[待办接口](../development/api/integration.md#小悬浮窗待办接口)

## 营地光照与气候图集

建筑、树叶和地表通过共享光照场响应昼夜与降水。减弱动态后停用云层移动、溅水和粒子，保留湿地与积雪状态。

## 页面与渲染模块

<!-- GENERATED:BEGIN:ui_module_map -->
> 以下界面模块分布由 `python3 tools/sync_docs_generated.py` 直接扫描 `scripts/views/`、`scenes/ui/pages/` 与 `assets/` 生成。

| 视图目录 | 职责域 | 脚本数 | 关联着色器 |
| --- | --- | --- | --- |
| `scripts/views/camp/` | 营地、本阵、历书、邻里与天气 | **6** 份脚本 | **14** 份 |
| `scripts/views/codex/` | 图鉴与功绩阁 | **24** 份脚本 | — |
| `scripts/views/expedition/` | 远征地图、双队整备、战场与演武沙盘 | **4** 份脚本 | **6** 份 |
| `scripts/views/forge/` | 锻造坊与近景工位 | **10** 份脚本 | **2** 份 |
| `scripts/views/residence/` | 居所大厅与角色名册 | **9** 份脚本 | **3** 份 |
| `scripts/views/settings/` | settings | **5** 份脚本 | — |
| `scripts/views/shared/` | 界面组合根、设置、窗口、主题与音频 | **0** 份脚本 | **9** 份 |
| `scripts/views/shop_bag/` | 行囊案几与商铺特写 | **11** 份脚本 | **3** 份 |

现行页面场景（`scenes/ui/pages/`，共 **10** 份）：`almanac_page.tscn`、`bag_page.tscn`、`camp_page.tscn`、`expedition_page.tscn`、`forge_page.tscn`、`pvp_page.tscn`、`residence_page.tscn`、`roster_page.tscn`、`settings_page.tscn`、`shop_page.tscn`。
<!-- GENERATED:END:ui_module_map -->
