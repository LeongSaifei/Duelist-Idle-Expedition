param(
    # The game picks the first free loopback port in this range; the window scans for it.
    [int]$PortBase = 8765,
    [int]$PortTries = 24,
    # Headless self-check: fill the table, run one round trip through /api/values and
    # print the result instead of showing a window. Used to verify the wiring on a
    # machine where nobody is watching the screen. With -Shot it also renders the
    # fully laid out window to a PNG (opacity 0, never flashed on screen) so the
    # layout can be eyeballed without sitting in front of the machine.
    [switch]$SelfTest,
    [string]$Shot = ''
)
$ErrorActionPreference = 'Stop'

# ─────────────────────────────────────────────────────────────────────────────
# 数值修改器 · 原生的 Windows 窗口
#
# 以前这张表是一个 HTML 页面，游戏把浏览器叫起来。现在改成窗口：和传统单机游戏的
# 修改器一样，一个独立进程、一块深色面板、两边数值互相同步。游戏那边只留一个
# 只监听 127.0.0.1 的 HTTP 口（scripts/dev/tuning_server.gd），窗口 2 秒拉一次表。
#
# 三条约定：
# 1. **进程外**。窗口不碰游戏内存、不读存档，只走 `/api/values`；
#    写进去的覆盖值由游戏自己落到 user://tuning.json。
# 2. **谁先起来都行**。窗口比游戏先开就每 2 秒重扫一遍端口，找到了自己接上。
# 3. **值一律走字符串**。游戏把数字格式化好再发过来（整数不带小数点），
#    窗口只负责显示与回填，不再抄一份格式口径。
# ─────────────────────────────────────────────────────────────────────────────

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# 本机挂着 HTTP 代理（HTTP_PROXY / http_proxy 都有），默认代理会把 127.0.0.1 的请求
# 也往外发。一个没有地址的 WebProxy 等于"全部直连"。
$noProxy = New-Object System.Net.WebProxy
[System.Net.WebRequest]::DefaultWebProxy = $noProxy

# ── 配色 ────────────────────────────────────────────────────────────────────
$bg = [Drawing.Color]::FromArgb(31, 31, 31)
$panel = [Drawing.Color]::FromArgb(38, 38, 38)
$field = [Drawing.Color]::FromArgb(48, 48, 48)
$line = [Drawing.Color]::FromArgb(64, 64, 64)
$ink = [Drawing.Color]::FromArgb(233, 228, 218)
$dim = [Drawing.Color]::FromArgb(150, 145, 136)
$accent = [Drawing.Color]::FromArgb(224, 137, 74)
$good = [Drawing.Color]::FromArgb(111, 191, 139)
$bad = [Drawing.Color]::FromArgb(224, 102, 102)
$badField = [Drawing.Color]::FromArgb(84, 40, 40)
$pick = [Drawing.Color]::FromArgb(58, 48, 40)
$uiFont = New-Object Drawing.Font('Microsoft YaHei UI', 9)
$smallFont = New-Object Drawing.Font('Microsoft YaHei UI', 8.25)
$numberFont = New-Object Drawing.Font('Consolas', 9.75)

$script:root = ''
$script:built = $false
$script:signature = ''
$script:total = 0
$script:overridden = 0
$script:rows = @()
$script:rowByKey = @{}
$script:rowByBox = @{}
$script:rowByReset = @{}
$script:closing = $false

# ── 与游戏对话 ──────────────────────────────────────────────────────────────

## 一次 HTTP 往返。不用 Invoke-RestMethod：它在 Windows PowerShell 里既没有
## `-NoProxy`，也不给非 2xx 一个能读的响应体 —— 而这里恰好要靠 400 的正文
## 说出"哪几项没写进去"。
function Invoke-Api([string]$Root, [string]$Path, [string]$Body) {
    $request = [System.Net.WebRequest]::Create($Root + $Path)
    $request.Proxy = $noProxy
    $request.Timeout = 2500
    $request.ReadWriteTimeout = 2500
    $request.KeepAlive = $false
    if ($Body) {
        $request.Method = 'POST'
        $request.ContentType = 'application/json; charset=utf-8'
        $bytes = [Text.Encoding]::UTF8.GetBytes($Body)
        $request.ContentLength = $bytes.Length
        $stream = $request.GetRequestStream()
        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
    }
    $response = $null
    try {
        $response = $request.GetResponse()
        $code = [int]$response.StatusCode
    } catch [System.Net.WebException] {
        $failed = $_.Exception.Response
        if (-not $failed) {
            # 连不上：端口没人听、或者对端已经走了。都当成"这一轮没有游戏"。
            return @{ Ok = $false; Code = 0; Text = $_.Exception.Message }
        }
        $code = [int]$failed.StatusCode
        $response = $failed
    }
    try {
        $reader = New-Object IO.StreamReader($response.GetResponseStream(), [Text.Encoding]::UTF8)
        try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally {
        $response.Dispose()
    }
    return @{ Ok = ($code -ge 200 -and $code -lt 300); Code = $code; Text = $text }
}

## 扫一遍候选端口，找到那个真的是修改器服务的。成功时记住它。
## 校验 schema 的形状而不是只看 200 —— 8765 上完全可能是别的程序。
function Find-Root {
    for ($offset = 0; $offset -lt $PortTries; $offset++) {
        $candidate = 'http://127.0.0.1:' + ($PortBase + $offset)
        $result = Invoke-Api $candidate '/api/schema' ''
        if (-not $result.Ok) { continue }
        try { $schema = ConvertFrom-Json $result.Text } catch { continue }
        if (-not $schema.groups) { continue }
        $script:root = $candidate
        return $schema
    }
    return $null
}

# ── 界面 ────────────────────────────────────────────────────────────────────

$form = New-Object Windows.Forms.Form
$form.Text = '数值修改器 · 远征旅团'
$form.Font = $uiFont
$form.BackColor = $bg
$form.ForeColor = $ink
$form.StartPosition = 'CenterScreen'
$form.ClientSize = New-Object Drawing.Size(1000, 720)
$form.MinimumSize = New-Object Drawing.Size(880, 540)
$form.ShowIcon = $false
$form.KeyPreview = $true

$content = New-Object Windows.Forms.Panel
$content.Dock = 'Fill'
$content.BackColor = $bg
$content.AutoScroll = $true

$list = New-Object Windows.Forms.ListBox
$list.Dock = 'Left'
$list.Width = 186
$list.BackColor = $panel
$list.ForeColor = $dim
$list.BorderStyle = 'None'
$list.Font = $uiFont
$list.ItemHeight = 26
$list.DrawMode = 'OwnerDrawFixed'
$list.IntegralHeight = $false

$tip = New-Object Windows.Forms.ToolTip
$tip.AutoPopDelay = 15000
$listBrushBack = New-Object Drawing.SolidBrush($panel)
$listBrushPick = New-Object Drawing.SolidBrush($pick)
$listBrushInk = New-Object Drawing.SolidBrush($ink)
$listBrushDim = New-Object Drawing.SolidBrush($dim)
$list.Add_DrawItem({
    param($sender, $e)
    if ($e.Index -lt 0) { return }
    $picked = (($e.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0)
    $e.Graphics.FillRectangle($listBrushBack, $e.Bounds)
    if ($picked) {
        # 这里必须用 x/y/w/h 那个重载，不能写成 New-Object Drawing.Rectangle(x, y+3, w, h-6)：
        # 脚本语言的逗号优先级比加减高，那一行会被解析成 @(x, y, w, h) - 6，
        # 于是整个绘制回调抛 [System.Object[]] 不含 op_Subtraction，
        # 而 WinForms 会把这个异常变成一个模态的「未处理的异常」对话框压在窗口上。
        $e.Graphics.FillRectangle($listBrushPick, $e.Bounds.X, $e.Bounds.Y + 3,
            $e.Bounds.Width, $e.Bounds.Height - 6)
    }
    $itemBrush = $listBrushDim
    if ($picked) { $itemBrush = $listBrushInk }
    $e.Graphics.DrawString([string]$sender.Items[$e.Index], $sender.Font, $itemBrush,
        [single]($e.Bounds.X + 14), [single]($e.Bounds.Y + 5))
})

$statusPanel = New-Object Windows.Forms.Panel
$statusPanel.Dock = 'Bottom'
$statusPanel.Height = 28
$statusPanel.BackColor = $panel

$status = New-Object Windows.Forms.Label
$status.AutoSize = $false
$status.Dock = 'Fill'
$status.TextAlign = 'MiddleLeft'
$status.Padding = New-Object Windows.Forms.Padding(12, 0, 0, 0)
$status.ForeColor = $dim
$status.Font = $smallFont
$status.Text = '正在连接游戏…'

$saveHint = New-Object Windows.Forms.Label
$saveHint.AutoSize = $false
$saveHint.Dock = 'Right'
$saveHint.Width = 300
$saveHint.TextAlign = 'MiddleRight'
$saveHint.Padding = New-Object Windows.Forms.Padding(0, 0, 12, 0)
$saveHint.ForeColor = $dim
$saveHint.Font = $smallFont
$saveHint.Text = ''

$toolbar = New-Object Windows.Forms.Panel
$toolbar.Dock = 'Top'
$toolbar.Height = 46
$toolbar.BackColor = $bg

$searchLabel = New-Object Windows.Forms.Label
$searchLabel.Text = '搜索'
$searchLabel.AutoSize = $true
$searchLabel.ForeColor = $dim
$searchLabel.Font = $smallFont
$searchLabel.Location = New-Object Drawing.Point(14, 15)

$searchBox = New-Object Windows.Forms.TextBox
$searchBox.Location = New-Object Drawing.Point(52, 11)
$searchBox.Size = New-Object Drawing.Size(260, 24)
$searchBox.BackColor = $field
$searchBox.ForeColor = $ink
$searchBox.BorderStyle = 'FixedSingle'

function New-ToolButton([string]$Text, [int]$X, [int]$Width) {
    $button = New-Object Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object Drawing.Point($X, 9)
    $button.Size = New-Object Drawing.Size($Width, 27)
    $button.FlatStyle = 'Flat'
    $button.BackColor = $field
    $button.ForeColor = $ink
    $button.UseVisualStyleBackColor = $false
    $button.FlatAppearance.BorderColor = $line
    return $button
}

$resetAll = New-ToolButton '全部恢复默认' 330 118
$reloadButton = New-ToolButton '重新读取' 456 90

$header = New-Object Windows.Forms.Panel
$header.Dock = 'Top'
$header.Height = 66
$header.BackColor = $panel

$title = New-Object Windows.Forms.Label
$title.Text = '数值修改器'
$title.AutoSize = $true
$title.ForeColor = $ink
$title.Font = New-Object Drawing.Font('Microsoft YaHei UI', 14, [Drawing.FontStyle]::Bold)
$title.Location = New-Object Drawing.Point(16, 9)

$subtitle = New-Object Windows.Forms.Label
$subtitle.Text = '改完立刻生效，不用重启 · 覆盖值单独存放，不碰进度存档'
$subtitle.AutoSize = $true
$subtitle.ForeColor = $dim
$subtitle.Font = $smallFont
$subtitle.Location = New-Object Drawing.Point(18, 40)

# Docking is resolved from the last child backwards, so Fill goes in first.
$form.Controls.Add($content)
$form.Controls.Add($list)
$form.Controls.Add($statusPanel)
$statusPanel.Controls.Add($status)
$statusPanel.Controls.Add($saveHint)
$form.Controls.Add($toolbar)
$toolbar.Controls.Add($searchLabel)
$toolbar.Controls.Add($searchBox)
$toolbar.Controls.Add($resetAll)
$toolbar.Controls.Add($reloadButton)
$form.Controls.Add($header)
$header.Controls.Add($title)
$header.Controls.Add($subtitle)

# ── 行 ──────────────────────────────────────────────────────────────────────

$rowHeight = 48

function Set-Status([string]$Text, $Color) {
    $status.Text = $Text
    $status.ForeColor = $Color
}

## 整数原样；小数去掉没意义的 .0 尾巴（10000.0 → 10000），其余保留到 4 位。
function Format-Bound($Value) {
    $number = [double]$Value
    if ($number -eq [math]::Truncate($number)) { return [string][long]$number }
    return $number.ToString('0.####', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-RowText($row) {
    $hint = [string]$row.hint
    if ($hint) { $hint = $hint + '  ｜  ' }
    return $hint + '范围 ' + (Format-Bound $row.min) + ' 至 ' + (Format-Bound $row.max) +
        ' · 默认 ' + $row.default
}

function Update-RowVisual($row) {
    $box = $row.box
    if (-not $box.Focused) { $box.Text = [string]$row.value }
    if ($row.overridden) {
        $row.name.Text = '* ' + $row.label
        $row.name.ForeColor = $accent
        $row.reset.Visible = $true
    } else {
        $row.name.Text = [string]$row.label
        $row.name.ForeColor = $ink
        $row.reset.Visible = $false
    }
    $row.hintLabel.Text = Get-RowText $row
}

## 只重排，不重建：搜索每敲一个字、轮询每 2 秒都会走到这里。
function Layout-Rows {
    $width = $content.ClientSize.Width - 24
    if ($width -lt 320) { $width = 320 }
    $y = 8
    foreach ($row in $script:rows) {
        $show = [bool]$row.visible
        $row.name.Visible = $show
        $row.box.Visible = $show
        $row.hintLabel.Visible = $show
        $row.reset.Visible = $show -and [bool]$row.overridden
        if (-not $show) { continue }
        $row.name.Location = New-Object Drawing.Point(12, ($y + 4))
        $row.box.Location = New-Object Drawing.Point(288, ($y + 2))
        $row.reset.Location = New-Object Drawing.Point(400, ($y + 2))
        $row.hintLabel.Location = New-Object Drawing.Point(14, ($y + 29))
        $row.hintLabel.Width = $width
        $y += $rowHeight
    }
    # AutoScroll needs the extent spelled out; the panel cannot know the last row.
    $content.AutoScrollMinSize = New-Object Drawing.Size(0, ($y + 8))
}

function Clear-Content {
    while ($content.Controls.Count -gt 0) {
        $content.Controls[0].Dispose()
    }
    $script:rows = @()
    $script:rowByKey = @{}
    $script:rowByBox = @{}
    $script:rowByReset = @{}
}

function Build-Rows($schema) {
    Clear-Content
    foreach ($group in $schema.groups) {
        foreach ($item in $group.rows) {
            $row = @{
                key = [string]$item.key; label = [string]$item.label; group = [string]$group.name
                kind = [string]$item.kind; min = $item.min; max = $item.max
                hint = [string]$item.hint; default = [string]$item.default
                value = [string]$item.value; overridden = [bool]$item.overridden; visible = $true
            }

            $name = New-Object Windows.Forms.Label
            $name.AutoSize = $false
            $name.Size = New-Object Drawing.Size(268, 20)
            $name.TextAlign = 'MiddleLeft'
            $name.ForeColor = $ink
            $name.Font = $uiFont

            $box = New-Object Windows.Forms.TextBox
            $box.Size = New-Object Drawing.Size(104, 23)
            $box.BackColor = $field
            $box.ForeColor = $ink
            $box.BorderStyle = 'FixedSingle'
            $box.TextAlign = 'Right'
            $box.Font = $numberFont

            $reset = New-Object Windows.Forms.Button
            $reset.Text = '复位'
            $reset.Font = $smallFont
            $reset.Size = New-Object Drawing.Size(40, 23)
            $reset.FlatStyle = 'Flat'
            $reset.BackColor = $field
            $reset.ForeColor = $dim
            $reset.UseVisualStyleBackColor = $false
            $reset.FlatAppearance.BorderColor = $line
            $reset.Visible = $false

            $hintLabel = New-Object Windows.Forms.Label
            $hintLabel.AutoSize = $false
            $hintLabel.Height = 16
            $hintLabel.ForeColor = $dim
            $hintLabel.Font = $smallFont
            $hintLabel.AutoEllipsis = $true

            $row.name = $name
            $row.box = $box
            $row.reset = $reset
            $row.hintLabel = $hintLabel

            $tip.SetToolTip($name, [string]$item.key)
            $tip.SetToolTip($box, [string]$item.key)
            $tip.SetToolTip($reset, '这一项恢复默认（清掉它的覆盖值）')

            $script:rows += $row
            $script:rowByKey[$row.key] = $row
            $script:rowByBox[$box] = $row
            $script:rowByReset[$reset] = $row

            $box.Add_KeyDown({
                param($sender, $event)
                if ($event.KeyCode -eq [Windows.Forms.Keys]::Enter) {
                    $event.SuppressKeyPress = $true
                    Commit-Row $script:rowByBox[$sender]
                }
            })
            $box.Add_Leave({ param($sender, $event) Commit-Row $script:rowByBox[$sender] })
            $box.Add_GotFocus({ param($sender, $event) $sender.SelectAll() })
            $reset.Add_Click({
                param($sender, $event)
                $row = $script:rowByReset[$sender]
                if (-not $row) { return }
                $values = @{}
                $values[$row.key] = $null
                Send-Values $values
            })

            $content.Controls.Add($name)
            $content.Controls.Add($box)
            $content.Controls.Add($reset)
            $content.Controls.Add($hintLabel)
        }
    }
}

function Apply-Schema($schema) {
    $script:total = [int]$schema.total
    $script:overridden = [int]$schema.overridden
    foreach ($group in $schema.groups) {
        foreach ($item in $group.rows) {
            $row = $script:rowByKey[[string]$item.key]
            if (-not $row) { continue }
            $row.value = [string]$item.value
            $row.default = [string]$item.default
            $row.min = $item.min
            $row.max = $item.max
            $row.kind = [string]$item.kind
            $row.label = [string]$item.label
            $row.hint = [string]$item.hint
            $row.overridden = [bool]$item.overridden
            Update-RowVisual $row
        }
    }
    $saveHint.Text = '覆盖值 → ' + [IO.Path]::GetFileName([string]$schema.save_path)
    $tip.SetToolTip($saveHint, [string]$schema.save_path)
}

function Get-Signature($schema) {
    $keys = @()
    foreach ($group in $schema.groups) {
        foreach ($item in $group.rows) { $keys += [string]$item.key }
    }
    return ($keys -join '|')
}

function Reset-GroupList($schema) {
    $names = @('全部')
    foreach ($group in $schema.groups) { $names += [string]$group.name }
    $list.BeginUpdate()
    $list.Items.Clear()
    foreach ($name in $names) { $null = $list.Items.Add($name) }
    $list.EndUpdate()
    $list.SelectedIndex = 0
}

function Update-Filter {
    $needle = $searchBox.Text.Trim().ToLowerInvariant()
    $selected = ''
    if ($list.SelectedItem) { $selected = [string]$list.SelectedItem }
    foreach ($row in $script:rows) {
        if ($needle) {
            # 搜索是**全局**的：选中某个分组时也不会把别的分组里的命中藏起来。
            $hay = ([string]$row.label + ' ' + [string]$row.key + ' ' + [string]$row.group).ToLowerInvariant()
            $row.visible = $hay.Contains($needle)
        } elseif ($selected -and $selected -ne '全部') {
            $row.visible = ($row.group -eq $selected)
        } else {
            $row.visible = $true
        }
    }
    Layout-Rows
}

# ── 写回 ────────────────────────────────────────────────────────────────────

function Commit-Row($row) {
    if (-not $row -or $script:closing) { return }
    $text = $row.box.Text.Trim()
    $number = 0.0
    $parsed = [double]::TryParse($text, [Globalization.NumberStyles]::Float,
        [Globalization.CultureInfo]::InvariantCulture, [ref]$number)
    if (-not $parsed) {
        # 空串或非数字**什么都不写**：退回去并标红。把它当"恢复默认"会让人
        # 清空重打时手一抖就把值抹掉。
        $row.box.BackColor = $badField
        $row.box.Text = [string]$row.value
        Set-Status ('「' + $row.label + '」不是数字，没有写入') $bad
        return
    }
    $row.box.BackColor = $field
    $values = @{}
    $values[$row.key] = $number
    Send-Values $values
}

function Send-Values($values) {
    if (-not $script:root) { $null = Find-Root }
    if (-not $script:root) {
        Set-Status '没找到运行中的游戏 · 每 2 秒重试' $bad
        return
    }
    $body = ConvertTo-Json -InputObject @{ values = $values } -Compress -Depth 4
    $result = Invoke-Api $script:root '/api/values' $body
    if ($result.Code -eq 0) {
        $script:root = ''
        Set-Status '游戏连不上了 · 每 2 秒重试' $bad
        return
    }
    $payload = $null
    try { $payload = ConvertFrom-Json $result.Text } catch { $payload = $null }
    if ($payload -and $payload.schema) { Show-Schema $payload.schema }
    if (-not $result.Ok) {
        $rejected = ''
        if ($payload -and $payload.rejected) { $rejected = ($payload.rejected -join '、') }
        if ($rejected) {
            Set-Status ('这几项没写进去（名字不认识或超出范围）：' + $rejected) $bad
        } elseif ($payload -and $payload.error) {
            Set-Status ([string]$payload.error) $bad
        } else {
            Set-Status '写入失败' $bad
        }
        return
    }
    Set-Status ('已写入 · ' + $script:total + ' 项 · 已改 ' + $script:overridden + ' 项') $good
}

## 拿到一份新表就把它铺到界面上。结构变了才重建控件 —— 重建会把正在输入的焦点吹掉；
## 值没变的那一轮只回填，不重排（重排会让滚动位置跟着抖）。
function Show-Schema($schema) {
    $signature = Get-Signature $schema
    if (-not $script:built -or $signature -ne $script:signature) {
        $script:signature = $signature
        $script:built = $true
        Build-Rows $schema
        Reset-GroupList $schema
        Apply-Schema $schema
        Update-Filter
        return
    }
    Apply-Schema $schema
}

function Refresh {
    if ($script:closing) { return }
    try {
        if (-not $script:root) {
            $schema = Find-Root
            if (-not $schema) {
                Set-Status '没找到运行中的游戏 · 每 2 秒重试（先运行「远征旅团.cmd」）' $bad
                return
            }
            Show-Schema $schema
        } else {
            $result = Invoke-Api $script:root '/api/schema' ''
            if (-not $result.Ok) {
                $script:root = ''
                Set-Status '游戏连不上了 · 每 2 秒重试' $bad
                return
            }
            $schema = ConvertFrom-Json $result.Text
            Show-Schema $schema
        }
        Set-Status ('已连接 ' + $script:root.Replace('http://', '') + ' · ' + $script:total + ' 项 · 已改 ' + $script:overridden + ' 项') $dim
    } catch {
        Set-Status ('读取失败：' + $_.Exception.Message) $bad
    }
}

# ── 事件接线 ────────────────────────────────────────────────────────────────

$list.Add_SelectedIndexChanged({ param($sender, $event) Update-Filter })
$searchBox.Add_TextChanged({ param($sender, $event) Update-Filter })
$reloadButton.Add_Click({ param($sender, $event) $script:root = ''; Refresh })
$resetAll.Add_Click({
    param($sender, $event)
    $answer = [Windows.Forms.MessageBox]::Show('把所有改动恢复成默认？已经花掉的钱不会回滚。',
        '数值修改器', [Windows.Forms.MessageBoxButtons]::YesNo, [Windows.Forms.MessageBoxIcon]::Question)
    if ($answer -ne [Windows.Forms.DialogResult]::Yes) { return }
    if (-not $script:root) { $null = Find-Root }
    if (-not $script:root) { Set-Status '没找到运行中的游戏 · 每 2 秒重试' $bad; return }
    $result = Invoke-Api $script:root '/api/reset' '{}'
    if (-not $result.Ok) { Set-Status '恢复默认失败' $bad; return }
    $payload = ConvertFrom-Json $result.Text
    if ($payload.schema) { Show-Schema $payload.schema }
    Set-Status '已全部恢复默认（覆盖表清空）' $good
})
$form.Add_KeyDown({
    param($sender, $event)
    if ($event.Control -and $event.KeyCode -eq [Windows.Forms.Keys]::F) {
        $searchBox.Focus()
        $event.SuppressKeyPress = $true
    }
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({ param($sender, $event) Refresh })
$form.Add_Shown({
    param($sender, $event)
    Refresh
    $timer.Start()
    $form.Activate()
})
$form.Add_FormClosing({
    param($sender, $event)
    $script:closing = $true
    $timer.Stop()
})

## 自检的输出：既走 stdout，也逐行落到文件。
## 逐行落盘是有意的 —— 窗口那条路上出问题时主机会被带走，这时候只有文件活下来。
function Sf([string]$Text) {
    Write-Output $Text
    if ($script:logPath) { Add-Content -LiteralPath $script:logPath -Value $Text -Encoding UTF8 }
}

## 无窗口自检：铺一遍表、真的画一次、跑一次真正的写回、再把覆盖值撤掉。
##
## 它验的是**最容易被"看起来能用"骗过去的东西**：端口扫到了没有、表铺开没有、
## 行有没有真的排上去（重叠 / 宽度为 0 都算失败）、POST 的 JSON 游戏认不认、
## 清掉覆盖值之后服务端的 `overridden` 有没有跟着回到 0。
function Invoke-SelfTest {
    # 让控件真的拿到窗口句柄并画一次：ListBox 的 owner-draw、行的排布、提示列的
    # 宽度都只有真正走一遍才成立。Opacity 0 + 不进任务栏，屏幕上不会闪。
    if ($Shot) {
        $form.Opacity = 0
        $form.ShowInTaskbar = $false
        $form.Show()
    }
    Refresh
    $visible = @($script:rows | Where-Object { $_.visible })
    $dirty = @($script:rows | Where-Object { $_.overridden })
    Sf ('SELFTEST root=' + $script:root + ' rows=' + $script:rows.Count +
        ' visible=' + $visible.Count + ' overridden=' + $dirty.Count)
    Sf ('SELFTEST status=' + $status.Text)
    Sf ('SELFTEST save=' + $saveHint.Text)
    Sf ('SELFTEST groups=' + (($list.Items | ForEach-Object { [string]$_ }) -join '/'))
    if ($visible.Count -eq 0) {
        Sf 'SELFTEST FAIL no visible row'
        $script:selfCode = 1
        return
    }
    $first = $visible[0]
    $last = $visible[$visible.Count - 1]
    Sf ('SELFTEST first=' + $first.key + ' name=' + $first.name.Text +
        ' value=' + $first.box.Text + ' box@' + $first.box.Location.X + ',' + $first.box.Location.Y +
        ' hintW=' + $first.hintLabel.Width)
    Sf ('SELFTEST last=' + $last.key + ' value=' + $last.box.Text +
        ' box@' + $last.box.Location.X + ',' + $last.box.Location.Y +
        ' hintW=' + $last.hintLabel.Width)
    $failed = 0
    if ($first.box.Location.X -le $first.name.Location.X) { Sf 'SELFTEST FAIL the value box sits on top of the label'; $failed++ }
    if ($last.box.Location.Y -le $first.box.Location.Y) { Sf 'SELFTEST FAIL rows did not stack'; $failed++ }
    if ($first.hintLabel.Width -lt 100) { Sf 'SELFTEST FAIL hint column collapsed'; $failed++ }
    if ($form.Opacity -eq 0 -and -not $form.Visible) { Sf 'SELFTEST FAIL the window never came up'; $failed++ }
    if (-not $script:root) {
        Sf 'SELFTEST FAIL no game on the loopback ports'
        $script:selfCode = 1
        return
    }

    # 写回自检：只挑一项**本来没被改过**的，写它当前的值（等于不改），再撤掉。
    # 这样 POST / 落盘 / 清覆盖三条路都真的走了一遍，结束时状态和开始时一样。
    if (-not $first.overridden) {
        $probe = @{}
        $probe[$first.key] = [double]::Parse($first.box.Text, [Globalization.CultureInfo]::InvariantCulture)
        Send-Values $probe
        $afterWrite = $script:overridden
        $probeClear = @{}
        $probeClear[$first.key] = $null
        Send-Values $probeClear
        Sf ('SELFTEST write=' + $first.key + ' overridden_after_write=' + $afterWrite +
            ' overridden_after_clear=' + $script:overridden + ' status=' + $status.Text)
        if ($afterWrite -lt 1) { Sf 'SELFTEST FAIL the write never reached the game'; $failed++ }
        if ($script:overridden -ne $dirty.Count) { Sf 'SELFTEST FAIL clearing the override did not restore the count'; $failed++ }
    }
    if ($Shot) {
        [Windows.Forms.Application]::DoEvents()
        $bitmap = New-Object Drawing.Bitmap($form.Width, $form.Height)
        $form.DrawToBitmap($bitmap, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
        $bitmap.Save($Shot, [Drawing.Imaging.ImageFormat]::Png)
        $bitmap.Dispose()
        Sf ('SELFTEST shot=' + $Shot)
        $form.Close()
    }
    if ($failed -gt 0) { $script:selfCode = 1; return }
    Sf 'SELFTEST OK'
}

$script:selfCode = 0
$script:logPath = ''
if ($Shot) { $script:logPath = $Shot + '.txt'; Remove-Item -LiteralPath $script:logPath -Force -ErrorAction SilentlyContinue }
# 画/计时器里抛出来的异常默认是一个模态的系统错误框，开发工具不该这样收场：
# 接过来写进报告，窗口继续跑。
[Windows.Forms.Application]::add_ThreadException({
    param($sender, $event)
    $message = 'THREAD-EXCEPTION ' + $event.Exception.Message
    try { Set-Status ('界面出错：' + $event.Exception.Message) $bad } catch { }
    Sf $message
})
if ($SelfTest) {
    try { Invoke-SelfTest } catch {
        Sf ('SELFTEST EXCEPTION ' + $_.Exception.Message)
        Sf ([string]$_.InvocationInfo.PositionMessage)
        $script:selfCode = 1
    }
    exit $script:selfCode
}

[void]$form.ShowDialog()
$timer.Dispose()
$form.Dispose()
