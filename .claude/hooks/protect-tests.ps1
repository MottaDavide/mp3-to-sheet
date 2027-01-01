# PreToolUse hook: chiede conferma prima che Claude modifichi file di test.
$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    $data = $raw | ConvertFrom-Json
    $filePath = $data.tool_input.file_path
} catch {
    exit 0
}
if ([string]::IsNullOrWhiteSpace($filePath)) { exit 0 }

# Path relativo alla root del progetto (mai quello assoluto: una cartella padre
# che si chiama "test" farebbe scattare il controllo su tutto).
$projectDir = $env:CLAUDE_PROJECT_DIR
$norm = $filePath -replace '\\', '/'
if ($projectDir) {
    $root = ($projectDir -replace '\\', '/').TrimEnd('/') + '/'
    if ($norm.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
        $norm = $norm.Substring($root.Length)
    } elseif ([System.IO.Path]::IsPathRooted($filePath)) {
        # Fuori dal progetto: non è un nostro test.
        exit 0
    }
}

$parts = $norm.Split('/') | Where-Object { $_ -ne '' }
if (-not $parts) { exit 0 }
$name = $parts[-1]
$dirs = @()
if ($parts.Count -gt 1) { $dirs = $parts[0..($parts.Count - 2)] }

$isTest = $false
# Python
if ($name -match '^(?i)(test_.*\.py|.*_test\.py|conftest\.py)$') { $isTest = $true }
# JS/TS (frontend)
if ($name -match '^(?i).*\.(test|spec)\.(js|jsx|ts|tsx|mjs|cjs)$') { $isTest = $true }
foreach ($d in $dirs) {
    if ($d -match '^(?i)(test|tests|__tests__)$') { $isTest = $true }
}

if ($isTest) {
    $out = @{
        hookSpecificOutput = @{
            hookEventName            = 'PreToolUse'
            permissionDecision       = 'ask'
            # [char]0xE8 = "è": evita problemi di encoding in PowerShell 5.1 (file senza BOM)
            permissionDecisionReason = "$norm $([char]0xE8) un test: se i test falliscono correggi il codice, non il test. Confermi?"
        }
    }
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    [Console]::Out.Write(($out | ConvertTo-Json -Compress -Depth 5))
}
exit 0
