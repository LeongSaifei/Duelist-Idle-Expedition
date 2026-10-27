# Fast metadata snapshots avoid booting the editor for an unchanged checkout.
# A missing/changed source, engine or imported file always invalidates the stamp.
function Get-ProjectSourceFiles([string]$ProjectRoot) {
    $root = [IO.Path]::GetFullPath($ProjectRoot)
    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($root)
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        if ($directory -ne $root -and [IO.File]::Exists((Join-Path $directory '.gdignore'))) { continue }
        foreach ($file in (New-Object IO.DirectoryInfo($directory)).GetFiles()) {
            # Godot does not import hidden project files.
            if ($file.Name.StartsWith('.')) { continue }
            $file
        }
        foreach ($child in (New-Object IO.DirectoryInfo($directory)).GetDirectories()) {
            if (-not $child.Name.StartsWith('.') -and -not ($child.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                $pending.Push($child.FullName)
            }
        }
    }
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

function Get-ProjectImportFingerprint([string]$ProjectRoot, [string]$EnginePath, [switch]$ValidateImports) {
    $root = [IO.Path]::GetFullPath($ProjectRoot)
    $lines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($file in (Get-ProjectSourceFiles $root)) {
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
    $imported = Join-Path $root '.godot/imported'
    if (-not [IO.Directory]::Exists($imported)) { return '' }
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
    $lines.Add($engine.FullName + '|' + $engine.Length + '|' + $engine.LastWriteTimeUtc.Ticks)
    if ($EnginePath -match '_console\.exe$') {
        $engine = New-Object IO.FileInfo(($EnginePath -replace '_console\.exe$', '.exe'))
        $lines.Add($engine.FullName + '|' + $engine.Length + '|' + $engine.LastWriteTimeUtc.Ticks)
    }
    $lines.Sort([StringComparer]::Ordinal)
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes([string]::Join("`n", $lines))
        return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '')
    } finally { $sha.Dispose() }
}

function Test-ProjectImportCache([string]$ProjectRoot, [string]$EnginePath) {
    try {
        $stamp = Join-Path $ProjectRoot '.godot/launcher-import.json'
        if (-not [IO.File]::Exists($stamp)) { return $false }
        $saved = [IO.File]::ReadAllText($stamp) | ConvertFrom-Json
        if ($saved.version -ne 1) { return $false }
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
        $json = @{ version = 1; fingerprint = $Fingerprint } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($temporary, $json)
        Move-Item -LiteralPath $temporary -Destination $stamp -Force
    } catch {
        # A cache optimization must not prevent a successfully imported game opening.
        Write-Warning ('Could not record the asset cache: ' + $_.Exception.Message)
    }
}
