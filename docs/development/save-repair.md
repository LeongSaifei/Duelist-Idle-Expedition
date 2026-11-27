# 存档损坏的修复手册

[返回开发文档](README.md)

写给**改过存档相关代码之后的 agent / 组员**：如果玩家反馈"进度没了""退回一级了""变成新旅团了"，
按这份手册处理。目标不是把代码改对（那是另一件事），而是**先把玩家那份档救回来**。

---

## 0. 先记住三件事

1. **存档坏"判"不坏"写"。** 读档的判据只有一个：`scripts/services/save_store.gd::validate()`。
   它里面任何一处 `return {}` 都会让**整份**存档被判定为无效——不是丢掉某个字段，是整份作废。
2. **作废之后游戏会自动覆盖。** `read()` 失败时会把原档复制成 `expedition_v1.json.damaged`，
   然后返回空字典，游戏按 `Data.starting_state()` 开一个新旅团，随后的自动保存直接把主存档写掉。
   所以**文件本身通常还是好的，坏的是"新代码能不能读懂它"**。
3. **先停手。** 再启动一次游戏就可能再覆盖一次。救援前先把整个存档目录复制一份。

---

## 1. 存档在哪

```
%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\
```

（`project.godot` 的 `config/name` 就是 `远征旅团 · Expedition Guild`，目录名带空格和间隔号，
命令里一定要加引号。Godot 里的 `user://` 就是这层目录。）

| 文件 | 是什么 |
| --- | --- |
| `expedition_v1.json` | 主存档。游戏只认这一个。 |
| `expedition_v1.json.bak` | 上一次成功写盘前的主存档副本（`write()` 自动维护）。 |
| `expedition_v1.json.damaged` | **读档失败时被改名保留下来的原档**，救援主目标。 |
| `expedition_v1.json.before-reset-<unix>-<usec>.json` | 每次"重新开始"前的备份，可回滚。 |
| `expedition_v1.json.new-guild-*` / `.v6-from-branch-*` | 人工留底的副本（本仓库的惯例），不是游戏写的。 |
| `tuning.json` | 数值修改器的落盘参数，和存档无关。 |

---

## 2. 症状 → 走哪条路

| 症状 | 大概率原因 | 走 |
| --- | --- | --- |
| 打开游戏是新旅团（营火 Lv.1、3 个人、33 金币），并且目录里有 `.damaged` | 老档过不了新版 `validate()` | **A** |
| 有 `.damaged`，但内容明显比 `.bak` 旧 | 上一次主存档也坏过 | **C** |
| 主存档在，但游戏提示"存档来自较新版本，已暂停自动保存" | `CURRENT_VERSION` 比档里的 `version` 小（回退了代码） | **A**（把 `CURRENT_VERSION` 抬回去，别改档） |
| 档能读，但队伍被裁、成员变少、职业变了 | `restore_state()` 的夹紧逻辑 | 不修档，改代码 |
| 只想把金币/材料/营火捞回来，人和队伍都可以重来 | 结构已经对不上 | **D** |

---

## 3. 第一步永远是备份（不可跳过）

```powershell
$dir = Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item -LiteralPath $dir -Destination "$dir.rescue-$stamp" -Recurse
```

---

## 4. 挑一份最好的候选

不要凭文件名猜。把每份候选的关键字段打出来，**认"营火等级 / 金币 / 已通关数 / 旅团人数"**，
玩家记得最清楚的就是这几个数：

```powershell
$dir = Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild'
Get-ChildItem -LiteralPath $dir -Filter 'expedition_v1.json*' | ForEach-Object {
    $json = $null
    try { $json = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
    if ($null -eq $json) { '{0,-46} 不是合法 JSON' -f $_.Name; return }
    '{0,-46} v{1} 营火{2,3} 金币{3,8} 通关{4,3} 成员{5,2} 槽位{6,2}' -f `
        $_.Name, $json.version, $json.camp, $json.gold,
        @($json.cleared).Count, @($json.roster).Count, ($json.slots.PSObject.Properties | Measure-Object).Count
}
```

判定顺序：**营火等级最高 → 已通关最多 → 金币最多**。`.damaged` 通常就是玩家最后一份真档。

---

## 5. 四种修法

### A. 结构落后：让游戏自己迁移（首选）

只要 `version` 比 `CURRENT_VERSION` 低，`validate()` 就会走 `_migrate()`。**迁移代码是对的，档就是好的。**

```powershell
$dir = Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild'
$keep = Join-Path $dir ('expedition_v1.json.replaced-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
if (Test-Path -LiteralPath (Join-Path $dir 'expedition_v1.json')) {
    Move-Item -LiteralPath (Join-Path $dir 'expedition_v1.json') -Destination $keep
}
Copy-Item -LiteralPath (Join-Path $dir 'expedition_v1.json.damaged') `
          -Destination (Join-Path $dir 'expedition_v1.json')
Copy-Item -LiteralPath (Join-Path $dir 'expedition_v1.json.damaged') `
          -Destination (Join-Path $dir 'expedition_v1.json.bak')
```

同时把 `.bak` 一起换掉很重要：`read()` 在主档失败时会退回 `.bak`，留着旧的 `.bak`
等于"修了一半又被它拉回新旅团"。

**前提是迁移链完整。** 如果迁移代码本身漏了补键（见第 7 节），先把代码补齐再走这条，
否则游戏起来还是判坏、还是覆盖。

### B. 结构落后但迁移代码还没修：手工补

`validate()` 的要求很具体，照着补最快。以"六槽位 → 十二槽位"为例：

```powershell
$path = Join-Path (Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild') 'expedition_v1.json.damaged'
$save = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json

# 只补"老档里没有、新代码却要求必须存在"的键。
if ($null -eq $save.party_b) { $save | Add-Member -NotePropertyName party_b -NotePropertyValue @() -Force }

$defaults = [ordered]@{
    s7 = 'knight'; s8 = 'ranger'; s9 = 'cleric'
    s10 = 'mage';  s11 = 'rogue'; s12 = 'warden'
}
foreach ($slot in $defaults.Keys) {
    if ($save.slots.PSObject.Properties.Name -contains $slot) { continue }
    $save.slots | Add-Member -NotePropertyName $slot -Force -NotePropertyValue `
        ([pscustomobject]@{ archetype = $defaults[$slot]; name = $defaults[$slot] })
}
$save.version = 7
$save | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $path -Encoding UTF8
```

关于这几个细节，别自己发明：

- **`name` 不能空**。`_slots_block()` 对空名字直接判坏。没把握就用职业 id 顶上
  （界面上会显示成 `knight`，不好看但能进游戏，进游戏后玩家自己招人时会重掷）。
- **`visual` 可以不写**。`_slots_block()` 对缺省 `visual` 是宽容的，读档时
  `Data.normalize_slots()` 会按职业给一张不撞车的图。**不要**为了补 `visual` 去抄 `VISUAL_POOLS`，
  抄错一个路径反而会被当成脏数据。
- **`version` 不得大于 `CURRENT_VERSION`（现行 15）**。上方脚本以 v6→v7 为例将 `version` 写为 `7`，读档时 `_migrate()` 会自动顺延补齐 v8–v15 的新字段并升至 `15`（无害）；若填大于 `CURRENT_VERSION` 的值，会被"未来版本保护"直接拒绝读取，而且**不再自动保存**。

补完之后按 A 里的命令换回主存档。

### C. 用 `.bak` 或 `.before-reset-*` 回滚

先按第 4 节挑出营火最高那份，然后：

```powershell
$dir = Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild'
Copy-Item -LiteralPath (Join-Path $dir '<选中的文件名>') -Destination (Join-Path $dir 'expedition_v1.json')
```

### D. 只抢救资源（最坏情况）

成员、队伍、天赋全放弃，只把"攒下来的东西"还回去。先删掉主存档让游戏生成一份新档，
进游戏存一次盘，再把下面这几项按老档的值改回去：

`gold` / `wood` / `metals` / `materials.{iron,hide,dust,ash,amber}` / `camp` / `cleared` / `region` / `unlocked`

**不要**改 `slots`、`roster`、`party`：这三处和 `talents`、`spec`、`gear` 互相咬合，
手改十次有九次会被 `validate()` 判坏。宁可给玩家一个新旅团加满资源。

---

## 6. 怎么验证（**不要跑全量测试**）

救援只改了 JSON，跟界面无关，跑 `Start-Game.cmd -Test` 那 1700 项没有任何信息量——
真问题恰恰是"测试全绿、真档全丢"，因为测试喂的是 `Data.starting_state()`（天生是新结构）。

只要三件事对得上就算救回来了：

1. JSON 能被 PowerShell / Python 解析（第 4 节那段脚本不报"不是合法 JSON"）。
2. 进游戏后在营地页核对：**营火等级、金币、木材、旅团人数、已通关关卡数**和备份逐项一致。
3. 打开远征页能看到已通关的关卡是亮的、旅团里每个人还是原来的名字和职业。

如果只想在命令行确认、不想开窗口，写一个临时脚本用引擎跑一遍就行，跑完删掉：

```powershell
# tests/tmp_check_save.gd 里 get_file_as_string("user://expedition_v1.json") → JSON.parse
# → SaveStore.validate() → 打印 camp / gold / roster.size() / slots.size()
& $godot --headless --path $projectRoot -s res://tests/tmp_check_save.gd
```

---

## 7. 防止再犯：改存档结构时必须同时动的五处

这次事故（2026-11-25，槽位 6 → 12 人）就是漏了第 2 条。**五处少一处，玩家就丢一份档。**

1. `SaveStore.CURRENT_VERSION` 抬上去，并在注释里补一行"vN 改了什么"。
2. **`_migrate_vN()` 要把老档缺的键补全**，不是只加新字段。加字段谁都会，
   漏掉的是"新校验要求存在、老档里没有"的那一半。补完必须让老档形状**完全满足**校验。
3. 校验里的上限用**玩法上限常量**（`Data.ROSTER_LIMIT` / `Data.PARTY_LIMIT` / `Data.JOB_LIMIT`），
   **不要写死表长度**（`Data.HEROES.size()` 是职业数，不是人数；写它的时候玩家招到第 7 个人就写不了盘）。
4. `Data.starting_state()` 的新档形状要和新校验一致——它同时也是所有测试的输入，
   所以这一条不修，"测试全绿"就是假象。
5. 在 `tests/gameplay/test_lobby.gd` 补一条 `_migrates_vN()`：拿一份**手写的、真的缺字段的老形状**
   过 `SaveStore.validate()`，断言非空 + 关键数值逐位不变。用 `Data.starting_state()` 改版本号
   是测不出漏补键的（它本来就什么都有）。

自查一个问题就够了：**"把 `CURRENT_VERSION` 减一回滚到老版本，这份档还能读吗？"**
读不了，说明迁移不完整。

---

## 8. 事故记录

| 日期 | 现象 | 根因 | 修复 |
| --- | --- | --- | --- |
| 2026-11-25 | 玩家打开游戏变成新旅团（营火 Lv.9 / 51115 金币 / 14 关全没），目录里多出 `expedition_v1.json.damaged` | `Data.SLOTS` 从 6 扩到 12，`_slots_block()` 要求十二个槽位一个不少，而 v6 档只有六个 → 整份判坏 → `read()` 改名 `.damaged` 并起新旅团 → 自动保存覆盖主存档。`_migrate_v6()` 当时只补了 `party_b`，没补槽位 | `_migrate_v6()` 用 `identity_slots()` 补齐 s7–s12 再走 `normalize_slots`；顺带把校验里的 `Data.HEROES.size()` 换成 `Data.ROSTER_LIMIT`（否则招到第 7 个人写盘也会失败） |
