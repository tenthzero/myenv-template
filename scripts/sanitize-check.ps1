# tags: what=sanitize-check; can-do=scan-staged-secrets; use-for=凭据扫描,密钥扫描,secret scan,pre-commit
param(
  [switch]$Staged,
  [string[]]$Paths = @()
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$targets = @()
if($Paths.Count -gt 0){
  $targets = $Paths
} elseif($Staged){
  Push-Location $root
  try {
    $prevOut = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    $targets = @(& git -c core.quotepath=false diff --cached --name-only --diff-filter=ACMR 2>$null)
    try { [Console]::OutputEncoding = $prevOut } catch {}
  } finally { Pop-Location }
  $targets = @($targets | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
} else {
  $targets = @(Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\(\.git|reviews|exports|node_modules)\\' } |
    ForEach-Object { $_.FullName })
}

. (Join-Path $PSScriptRoot 'scan-rules.ps1')

$sensitiveNameRx = '(?i)(^\.env($|\.)|credential|secret|password|passwd|api[_-]?key|cookie|^auth\.json$|^id_(rsa|dsa|ecdsa|ed25519)|\.(pem|key|pfx|p12|kdbx|jks|keystore)$)'
$hits = New-Object System.Collections.Generic.List[string]
$scanned = 0
$textExtensions = '^\.(md|txt|ps1|psm1|json|jsonc|ya?ml|toml|ini|conf|cfg|cmd|bat|py|js|ts|tsx|jsx|sh|go|rs|java|c|cpp|h|hpp|xml|html|css|env|properties)$'
foreach($t in $targets){
  $p = $null
  try {
    $p = if([IO.Path]::IsPathRooted($t)){ $t } else { Join-Path $root $t }
  } catch {
    $p = Join-Path $root $t
  }
  if(-not (Test-Path -LiteralPath $p -PathType Leaf)){ continue }
  $fi = Get-Item -LiteralPath $p
  if($fi.Name -match $sensitiveNameRx){
    $hits.Add("$t [sensitive-filename]") | Out-Null
    continue
  }
  if($fi.Length -gt 1MB){ continue }
  $ext = $fi.Extension.ToLowerInvariant()
  if($ext -and $ext -notmatch $textExtensions -and $fi.Name -notmatch '^(\.gitignore|\.gitattributes|\.editorconfig)$'){ continue }
  try { $content = Get-Content -LiteralPath $p -Raw -Encoding UTF8 -ErrorAction Stop } catch { continue }
  if($null -eq $content){ continue }
  $scanned++
  foreach($pat in $SecretPatterns){
    $matched = $false
    foreach($m in [regex]::Matches($content, $pat.rx)){
      if($pat.ContainsKey('valueGroup')){
        $vg = $m.Groups[$pat.valueGroup].Value
        if(Test-SecretPlaceholder $vg){ continue }
      }
      $matched = $true
      break
    }
    if($matched){
      $hits.Add("$t [$($pat.name)]") | Out-Null
      break
    }
  }
}

if($hits.Count -gt 0){
  foreach($h in $hits){ Write-Output "SECRET_SCAN_HIT $h" }
  Write-Output "SECRET_SCAN_FAILED hits=$($hits.Count)"
  exit 1
} else {
  Write-Output "SECRET_SCAN_OK scanned=$scanned"
  exit 0
}
