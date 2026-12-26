# tags: what=audit-pack; can-do=build-env-audit-pack,collect-review-evidence; use-for=外部审查,环境审计,打包审查材料
param(
  [string]$OutFile = '',
  [string]$EnvCheckReport = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if(-not $OutFile){ $OutFile = Join-Path $root 'reviews\env-audit-pack-latest.md' }
if(-not $EnvCheckReport){ $EnvCheckReport = Join-Path $root 'exports\env-check-latest.md' }

function Resolve-RelPath([string]$rel){
  return (Join-Path $root ($rel -replace '/','\'))
}
function Read-FileSafe([string]$path){
  if(-not (Test-Path -LiteralPath $path -PathType Leaf)){
    throw "AUDIT_PACK_MISSING_INPUT: $path"
  }
  return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop)
}
function Add-File([System.Collections.Generic.List[string]]$parts,[string]$rel){
  $parts.Add("`n---`n## FILE: $rel`n") | Out-Null
  $parts.Add((Read-FileSafe (Resolve-RelPath $rel))) | Out-Null
}

$fileSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
$files = New-Object System.Collections.Generic.List[string]
function Add-Listed([string]$rel){
  if($fileSet.Add($rel)){ $files.Add($rel) | Out-Null }
}

# Explicit core files. Keep this list limited to files shipped by the template.
@(
  'templates/agent-env-rule.md',
  'templates/backup-manifest.md',
  'README.md','policies.md','AGENTS.md','paths.md',
  'notes/README.md',
  'skills/README.md',
  '.gitignore','.gitattributes','.githooks/pre-commit'
) | ForEach-Object { Add-Listed $_ }

# Markdown collections: preferences, notes, templates, inventories
foreach($relDir in @('preferences','notes','templates','inventory')){
  $dir = Join-Path $root $relDir
  Get-ChildItem -LiteralPath $dir -File -Filter *.md -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
    Add-Listed ($relDir + '/' + $_.Name)
  }
}

# All skill docs (including references)
$skillsDir = Join-Path $root 'skills'
Get-ChildItem -LiteralPath $skillsDir -Recurse -File -Filter *.md -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring($root.Length).TrimStart('\') -replace '\\','/'
  Add-Listed $rel
}

# All scripts
$scriptsDir = Join-Path $root 'scripts'
Get-ChildItem -LiteralPath $scriptsDir -File -Filter *.ps1 -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
  Add-Listed ('scripts/' + $_.Name)
}

$missingFiles = @($files | Where-Object { -not (Test-Path -LiteralPath (Resolve-RelPath $_) -PathType Leaf) })
if($missingFiles.Count -gt 0){
  throw ("AUDIT_PACK_MISSING_FILES: " + ($missingFiles -join ', '))
}
$mustInclude = @(
  'README.md','policies.md','AGENTS.md','paths.md',
  'templates/backup-manifest.md','templates/agent-env-rule.md',
  'scripts/env-check.ps1','scripts/scan-rules.ps1'
)
$missingCoverage = @($mustInclude | Where-Object { -not $fileSet.Contains($_) })
if($missingCoverage.Count -gt 0){
  throw ("AUDIT_PACK_COVERAGE_FAILED: " + ($missingCoverage -join ', '))
}
if(-not (Test-Path -LiteralPath $EnvCheckReport -PathType Leaf)){
  $envCheckScript = Join-Path $PSScriptRoot 'env-check.ps1'
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $envCheckScript -OutFile $EnvCheckReport
  if($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $EnvCheckReport -PathType Leaf)){
    throw "AUDIT_PACK_MISSING_ENV_REPORT: $EnvCheckReport"
  }
}

$parts = New-Object System.Collections.Generic.List[string]
$parts.Add('# Env Audit Pack ()') | Out-Null
$parts.Add('') | Out-Null
$parts.Add('> 生成目的：供外部模型做只读审查。重点关注：角色划分、首次读取确认后登记到平台用户级配置（bootstrap）、平台专属配置放原生用户配置、 仅维护机器环境层的做法是否清晰可执行。') | Out-Null
$parts.Add('> 注意：本包不含密钥值；但包含本机路径/用户名/软件清单等环境细节。私有完整包不要外发；对外审查只发送脱敏版（`scripts/redact-audit-pack.ps1` 生成 `*.redacted.md`），发送前仍需人工复核。') | Out-Null
$parts.Add('> 纳入：核心文档（README/policies/AGENTS/paths）、preferences/、inventory/*.md、notes/*.md、templates/*.md、skills/**/*.md、scripts/*.ps1、exports/env-check-latest.md。') | Out-Null
$parts.Add('> 已排除：`.git/`、`exports/backups/`、其他 `exports/` 原始导出、`reviews/`（含旧审查包与审查结果）、二进制/大文件。') | Out-Null
$parts.Add('') | Out-Null
$parts.Add("## Included") | Out-Null
$parts.Add('') | Out-Null
$parts.Add('- env-check report: ' + $EnvCheckReport) | Out-Null
$parts.Add('- files: ' + $files.Count) | Out-Null
$parts.Add('') | Out-Null
$parts.Add("`n---`n## FILE: exports/env-check-latest.md`n") | Out-Null
$parts.Add((Read-FileSafe $EnvCheckReport)) | Out-Null
foreach($f in $files){ Add-File $parts $f }

$dir = Split-Path -Parent $OutFile
if($dir -and !(Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$text = $parts -join "`n"

# Build into a temp file first; only move to final path after all checks pass.
$tmp = $OutFile + '.tmp'
if(Test-Path -LiteralPath $tmp){ Remove-Item -LiteralPath $tmp -Force }
try {
  [IO.File]::WriteAllText($tmp, $text, (New-Object Text.UTF8Encoding($false)))

  # Round-trip encoding self-check (catch ANSI/mojibake regressions before packaging)
  $check = [IO.File]::ReadAllText($tmp, [Text.Encoding]::UTF8)
  $required = @(
    '确认后写入','机器环境层级','param(','# tags:','## FILE: scripts/env-check.ps1',
    '## FILE: templates/backup-manifest.md'
  )
  $missing = @($required | Where-Object { $check -notmatch [regex]::Escape($_) })
  if($check.IndexOf([char]0x9518) -ge 0){ $missing += 'mojibake-marker' }
  if($missing.Count -gt 0){ throw ("AUDIT_PACK_VERIFY_FAILED: missing=" + ($missing -join ', ')) }

  # Independent safety check on the generated temp package before publishing it
  $checker = Join-Path $PSScriptRoot 'audit-pack-check.ps1'
  if(-not (Test-Path -LiteralPath $checker)){ throw 'AUDIT_PACK_CHECKER_MISSING' }
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $checker -PackFile $tmp
  if($LASTEXITCODE -ne 0){
    throw 'AUDIT_PACK_SAFETY_FAILED: secret-like pattern detected in generated pack; final output was not written'
  }
  Move-Item -LiteralPath $tmp -Destination $OutFile -Force
  Write-Output "AUDIT_PACK_OK`t$OutFile`tfiles=$($files.Count)`tencoded=UTF8"
} finally {
  if(Test-Path -LiteralPath $tmp){ Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
}
