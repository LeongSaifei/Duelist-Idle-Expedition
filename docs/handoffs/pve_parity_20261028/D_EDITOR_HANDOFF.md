# D_EDITOR 交接
状态：完成（仅静态检查，未跑 Godot）

文件：仅 tools/battle_lab/pve/pve_editor.gd（另加 .local 下静态检查脚本）。

接口：新增 signal back_requested、func request_back() -> void。脏文档先确认后 emit，不脏直接 emit；不 quit/不切场景；测试或预览未退出时拒绝。工具栏「返回战斗台」(BackToLabButton)只调 request_back。root：editor.tscn 根 Control 挂本脚本，connect back_requested 恢复红蓝台；隐藏编辑器即保留草稿。原有 API 不变；预览改调 set_level(副本, [])。

适配：职业默认值全部来自 compat_config.classes/class_ids/class_fields（删除旧数值；body_size→radius 兜底）；保存/打开/战斗测试统一走 _validate_level，数据层 validate 后再跑 map_legality.validate_map，对角缝一律拒绝；保存失败不写盘、文档保留。面板明确 range=攻击者中心→受击边缘（命中=range+目标受击半径，不加攻击者身体）、radius=受击/绘制不参与寻路，并说明 F 仅法师/射手。

未验证：compat_config.gd 未落地，按合同假设；UI 交互未实测；仅静态检查。

注意：C 的 pve_tester.gd ~1967 地形文案仍旧语义（E 已指出），未改；hard_7x10_6v10.json 有对角缝，编辑器会拒绝，需 root 决定修地形；E 预览只读。未改 tank7/warrior24-hp160/mage12/archer15。
