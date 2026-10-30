# Fast metadata snapshots avoid booting the editor for an unchanged checkout.
# A missing/changed source, engine or imported file always invalidates the stamp.
#
# The launcher has to answer one question without starting the engine: does the
# runtime need an editor import pass? Only files Godot *imports* can make that
# necessary -- textures, audio, fonts, models. Scripts (.gd), scenes (.tscn) and
# text resources (.tres) are parsed straight from disk by the runtime and never
# produce an import artifact, so editing one must not cost a full filesystem
# rescan. That rescan is not cheap: 26 s on this project, and the launcher used to
# pay it after every single script edit.
#
# The one script-level exception is `class_name`. A newly declared global class
# only becomes visible once the editor rewrites `.godot/global_script_class_cache.cfg`,
# so the set of declared names is part of the fingerprint even though the script
# files themselves are not. This project declares none (everything is `preload`ed),
# which keeps that signature constant across ordinary script edits.
$script:ImportedAssetExtensions = @(
    '.png', '.jpg', '.jpeg', '.svg', '.svgz', '.webp', '.bmp', '.tga', '.exr', '.hdr',
    '.dds', '.ktx', '.wav', '.ogg', '.mp3', '.ttf', '.otf', '.woff', '.woff2',
    '.glb', '.gltf', '.obj', '.fbx', '.dae', '.blend', '.escn', '.res'
)
$script:ImportedAssetLookup = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($extension in $script:ImportedAssetExtensions) { [void]$script:ImportedAssetLookup.Add($extension) }
$script:ScriptLookup = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
[void]$script:ScriptLookup.Add('.gd')
# Bump when the meaning of the record changes so stale stamps invalidate once.
$script:StampVersion = 2

function Get-ProjectSourceFiles([string]$ProjectRoot) {
    $root = [IO.Path]::GetFullPath($ProjectRoot)
    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($root)
    $files = New-Object 'System.Collections.Generic.List[IO.FileInfo]'
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        if ($directory -ne $root -and [IO.File]::Exists((Join-Path $directory '.gdignore'))) { continue }
        # Collecting FileInfo objects natively instead of emitting them through the
        # PowerShell pipeline takes this walk from 1.8 s to 0.37 s. Streaming 7.4k
        # objects was the single largest cost of the whole launch check.
        $info = [IO.DirectoryInfo]::new($directory)
        foreach ($file in $info.GetFiles()) {
            # Godot does not import hidden project files.
            if ($file.Name.StartsWith('.')) { continue }
            $files.Add($file)
        }
        foreach ($child in $info.GetDirectories()) {
            if ($child.Name.StartsWith('.')) { continue }
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $pending.Push($child.FullName)
        }
    }
    , $files
}

function Get-TextHash([string]$Text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
        return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '')
    } finally { $sha.Dispose() }
}

function Reset-FailedProjectImports([string]$ProjectRoot) {
    foreach ($file in (Get-ProjectSourceFiles $ProjectRoot)) {
        if ($file.Extension -ne '.import') { continue }
        $metadata = [IO.File]::ReadAllText($file.FullName)
        if ($metadata -match '(?m)^valid\s*=\s*false\s*$') {
            # Godot otherwise skips a failed import even after its source is fixed.
            # Clear only the failure flag: retain the UID and every import setting.
            $metadata = [regex]::Replace($metadata, '(?m)^valid\s*=\s*false\s*$', '')
            [IO.File]::WriteAllText($file.FullName, $metadata, (New-Object Text.UTF8Encoding($false)))
        }
    }
}

## The global class names the editor would register for the current scripts.
## Returns a constant when nothing declares `class_name`, which is the normal case
## here -- so an ordinary edit to a script body never disturbs the fingerprint.
function Get-GlobalClassSignature($Files, [string]$Root) {
    $declarations = New-Object 'System.Collections.Generic.List[string]'
    foreach ($file in $Files) {
        if (-not $script:ScriptLookup.Contains($file.Extension)) { continue }
        try { $source = [IO.File]::ReadAllText($file.FullName) } catch { continue }
        foreach ($match in [regex]::Matches($source, '(?m)^[ \t]*class_name[ \t]+([A-Za-z_]\w*)')) {
            $declarations.Add($file.FullName.Substring($Root.Length) + '|' + $match.Groups[1].Value)
        }
    }
    if ($declarations.Count -eq 0) { return 'none' }
    $declarations.Sort([StringComparer]::Ordinal)
    return (Get-TextHash ([string]::Join("`n", $declarations)))
}

function Get-ProjectImportFingerprint([string]$ProjectRoot, [string]$EnginePath, [switch]$ValidateImports) {
    $root = [IO.Path]::GetFullPath($ProjectRoot)
    $imported = Join-Path $root '.godot/imported'
    if (-not [IO.Directory]::Exists($imported)) { return '' }
    $files = Get-ProjectSourceFiles $root
    $lines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($file in $files) {
        # Deliberately skips scripts, scenes, docs and tools: none of them produce
        # an import artifact, so changing them cannot make an import necessary.
        if (-not ($script:ImportedAssetLookup.Contains($file.Extension) -or $file.Extension -eq '.import')) { continue }
        if ($ValidateImports -and $file.Extension -eq '.import') {
            $metadata = [IO.File]::ReadAllText($file.FullName)
            if ($metadata -match '(?m)^valid\s*=\s*false\s*$') { return '' }
            foreach ($target in [regex]::Matches($metadata, 'res://(\.godot/imported/[^"\r\n]+)')) {
                if (-not [IO.File]::Exists((Join-Path $root $target.Groups[1].Value))) { return '' }
            }
        }
        $lines.Add($file.FullName.Substring($root.Length) + '|' + $file.Length + '|' + $file.LastWriteTimeUtc.Ticks)
    }
    # Validate the entire import cache, not just a sentinel or the Git revision.
    # This catches partially removed textures as well as a deleted .godot folder.
    foreach ($file in (New-Object IO.DirectoryInfo($imported)).GetFiles('*', [IO.SearchOption]::AllDirectories)) {
        $lines.Add($file.FullName.Substring($root.Length) + '|' + $file.Length + '|' + $file.LastWriteTimeUtc.Ticks)
    }
    foreach ($name in @('uid_cache.bin', 'global_script_class_cache.cfg')) {
        $path = Join-Path $root ('.godot/' + $name)
        if (-not [IO.File]::Exists($path)) { return '' }
        $file = New-Object IO.FileInfo($path)
        $lines.Add($name + '|' + $file.Length + '|' + $file.LastWriteTimeUtc.Ticks)
    }
    $engine = New-Object IO.FileInfo([IO.Path]::GetFullPath($EnginePath))
    $lines.Add('engine|' + $engine.FullName + '|' + $engine.Length + '|' + $engine.LastWriteTimeUtc.Ticks)
    if ($EnginePath -match '_console\.exe$') {
        $engine = New-Object IO.FileInfo(($EnginePath -replace '_console\.exe$', '.exe'))
        $lines.Add('engine|' + $engine.FullName + '|' + $engine.Length + '|' + $engine.LastWriteTimeUtc.Ticks)
    }
    $lines.Add('classes|' + (Get-GlobalClassSignature $files $root))
    $lines.Sort([StringComparer]::Ordinal)
    return (Get-TextHash ([string]::Join("`n", $lines)))
}

function Test-ProjectImportCache([string]$ProjectRoot, [string]$EnginePath) {
    try {
        $stamp = Join-Path $ProjectRoot '.godot/launcher-import.json'
        if (-not [IO.File]::Exists($stamp)) { return $false }
        $saved = [IO.File]::ReadAllText($stamp) | ConvertFrom-Json
        if ($saved.version -ne $script:StampVersion) { return $false }
        $current = Get-ProjectImportFingerprint $ProjectRoot $EnginePath
        return $current -and $current -ceq $saved.fingerprint
    } catch { return $false }
}

function Save-ProjectImportCache([string]$ProjectRoot, [string]$EnginePath, [string]$Fingerprint = '') {
    try {
        if (-not $Fingerprint) { $Fingerprint = Get-ProjectImportFingerprint $ProjectRoot $EnginePath -ValidateImports }
        if (-not $Fingerprint) { return }
        $stamp = Join-Path $ProjectRoot '.godot/launcher-import.json'
        $temporary = $stamp + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
        $json = @{ version = $script:StampVersion; fingerprint = $Fingerprint } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($temporary, $json)
        Move-Item -LiteralPath $temporary -Destination $stamp -Force
    } catch {
        # A cache optimization must not prevent a successfully imported game opening.
        Write-Warning ('Could not record the asset cache: ' + $_.Exception.Message)
    }
}
