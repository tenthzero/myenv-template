# tags: what=env-check; can-do=check-local-env-health,report-issues,quick-version-check,compare-scoop-npm-inventory; use-for=环境自检,健康检查,安装验证,路径冲突,版本检查,清单同步,快速检查
param(
  [string]$OutFile = '',
  [switch]$PassThru,
  [switch]$Quick,
  [switch]$Json
)
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'scan-rules.ps1')

# Optional config: myenv.config.json
$config = $null
$configPath = Join-Path $root 'myenv.config.json'
if(Test-Path -LiteralPath $configPath){
  try { $config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $config = $null }
}
function Cfg([string]$name, $default){
  if($null -ne $config -and ($config.PSObject.Properties.Name -contains $name)){
    $v = $config.$name
    if($null -ne $v){ return $v }
  }
  return $default
}

$results = New-Object System.Collections.Generic.List[object]
function Add-Result([string]$level,[string]$area,[string]$item,[string]$detail,[string]$action='') {
  $results.Add([pscustomobject]@{Level=$level;Area=$area;Item=$item;Detail=$detail;Action=$action}) | Out-Null
}
function Has-Cmd([string]$name){ return [bool](Get-Command $name -ErrorAction SilentlyContinue) }
function Get-VersionToken([string]$name,[string]$text){
  $text = $text -replace '\x1b\[[0-9;?]*[A-Za-z]', ''
  $rules = @{
    scoop    = '(?im)^\s*v?(\d+\.\d+(?:\.\d+)?)\b'
    ollama   = '(?i)version(?:\s+is)?\s+v?(\d+\.\d+(?:\.\d+)?)'
    node     = '(?m)^\s*v?(\d+\.\d+(?:\.\d+)?)\s*$'
    npm      = '(?m)^\s*v?(\d+\.\d+(?:\.\d+)?)\s*$'
    git      = '(?im)^git version\s+(\d+\.\d+(?:\.\d+)?)'
    gh       = '(?im)^gh version\s+(\d+\.\d+(?:\.\d+)?)'
    rg       = '(?im)^ripgrep\s+(\d+\.\d+(?:\.\d+)?)'
    fd       = '(?im)^fd\s+(\d+\.\d+(?:\.\d+)?)'
    fzf      = '(?m)^\s*(\d+\.\d+(?:\.\d+)?)\b'
    jq       = '(?im)^jq-(\d+\.\d+(?:\.\d+)?)'
    pandoc   = '(?im)^pandoc(?:\.exe)?\s+(\d+\.\d+(?:\.\d+)?)'
    postman  = '(?m)^\s*v?(\d+\.\d+(?:\.\d+)?)\s*$'
    py       = '(?im)^Python\s+(\d+\.\d+(?:\.\d+)?)'
    python   = '(?im)^Python\s+(\d+\.\d+(?:\.\d+)?)'
    opencode = '(?im)^opencode\s+v?(\d+\.\d+(?:\.\d+)?)'
    code     = '(?m)^\s*(\d+\.\d+(?:\.\d+)?)\s*$'
  }
  $rx = $rules[$name]
  if(-not $rx){ return '' }
  if($text -match $rx){ return $Matches[1] }
  return ''
}
function Get-CmdVersion([string]$name,[string[]]$cmdArgs){
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if(-not $cmd){ return @{Found=$false;Version='';VersionOk=$false;Raw='';Exit=$null} }
  try {
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = $null
    $out = & $name @cmdArgs 6>&1 2>&1 | ForEach-Object { $_.ToString() }
    $exit = $LASTEXITCODE
    if($null -eq $exit){ $exit = if($?){ 0 } else { 1 } }
    $ErrorActionPreference = $prev
    $text = (($out | Where-Object { $_ -ne $null }) -join "`n").Trim()
    $ver = Get-VersionToken $name $text
    $versionOk = [bool]$ver
    if(-not $versionOk){ $ver = 'version parse uncertain' }
    return @{Found=$true;Version=$ver;VersionOk=$versionOk;Raw=$text;Exit=$exit}
  } catch { return @{Found=$true;Version='(version check failed)';VersionOk=$false;Raw='(version check failed)';Exit=$null} }
}

# 1) Commands / versions (configurable via myenv.config.json: command_checks)
$defaultCmds = @(
  @{n='scoop';args=@('--version')}, @{n='node';args=@('--version')}, @{n='npm';args=@('--version')}, @{n='git';args=@('--version')},
  @{n='gh';args=@('--version')}, @{n='rg';args=@('--version')}, @{n='fd';args=@('--version')}, @{n='fzf';args=@('--version')}, @{n='jq';args=@('--version')},
  @{n='py';args=@('-3.12','-V')}, @{n='python';args=@('--version')}
)
$cmds = @()
$cfgCmds = Cfg 'command_checks' $null
if($cfgCmds){
  foreach($c in $cfgCmds){
    $name = if($c.name){ "$($c.name)" } elseif($c.n){ "$($c.n)" } else { '' }
    if(-not $name){ continue }
    $args = @(); if($c.args){ $args = @($c.args | ForEach-Object { "$_" }) }
    $cmds += @{n=$name;args=$args}
  }
} else {
  $cmds = $defaultCmds
}
foreach($c in $cmds){
  $r = Get-CmdVersion $c.n $c.args
  if(-not $r.Found){ Add-Result 'WARN' 'command' $c.n 'not found in PATH' '确认是否需要；如需要按 scoop>npm>winget 安装并更新本仓库 inventory/paths（或告知维护者）'; continue }
  $exitText = if($null -eq $r.Exit){ 'null' } else { "$($r.Exit)" }
  $detail = "exit=$exitText; version: $($r.Version)"
  $level = 'PASS'
  $action = ''
  if($r.Exit -ne 0 -or -not $r.VersionOk){
    $level = 'WARN'
    if($r.Exit -ne 0){ $action = "命令退出码非 0，手动确认 $($c.n) $($c.args -join ' ')" }
    else { $action = "版本解析失败，手动确认 $($c.n) $($c.args -join ' ') 输出格式" }
  }
  Add-Result $level 'command' $c.n $detail $action
}

if($Quick){
  $qc = @($results | Where-Object { $_.Area -eq 'command' })
  $qp = @($qc | Where-Object {$_.Level -eq 'PASS'}).Count
  $qw = @($qc | Where-Object {$_.Level -eq 'WARN'}).Count
  $qf = @($qc | Where-Object {$_.Level -eq 'FAIL'}).Count
  if($Json){
    $obj = [ordered]@{ mode='quick'; summary=@{pass=$qp;warn=$qw;fail=$qf}; results=@($qc | ForEach-Object { [ordered]@{level=$_.Level;item=$_.Item;detail=$_.Detail;action=$_.Action} }) }
    $j = ($obj | ConvertTo-Json -Depth 6)
    if($OutFile){
      $dir = Split-Path -Parent $OutFile
      if($dir -and !(Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
      [IO.File]::WriteAllText($OutFile, $j, (New-Object Text.UTF8Encoding($false)))
      Write-Output "ENV_CHECK_JSON_OK`t$OutFile"
    } else { Write-Output $j }
  } else {
    foreach($r in $qc){ Write-Output ("[{0}] {1}: {2}" -f $r.Level, $r.Item, $r.Detail) }
    Write-Output ("Summary: PASS=$qp WARN=$qw FAIL=$qf")
  }
  return
}

# 1b) Ollama service health (optional, local API probe)
if(Has-Cmd 'ollama'){
  $ollamaUrl = 'http://127.0.0.1:11434/api/version'
  try {
    $resp = Invoke-WebRequest -UseBasicParsing -Uri $ollamaUrl -TimeoutSec 2 -ErrorAction Stop
    if($resp.StatusCode -eq 200){
      $body = (($resp.Content | Out-String) -replace "`r?`n",' ').Trim()
      Add-Result 'PASS' 'service' 'ollama api' "reachable; $ollamaUrl; response: $body" ''
    } else {
      Add-Result 'WARN' 'service' 'ollama api' "unexpected HTTP status $($resp.StatusCode) from $ollamaUrl" '检查 Ollama 服务状态'
    }
  } catch {
    Add-Result 'INFO' 'service' 'ollama api' "not running at $ollamaUrl (default off is normal); reason: $($_.Exception.Message)" 'Ollama 默认不常驻；需要时再启动 `ollama serve` 后复测'
  }
}

# 1c) Site certificate watch (optional, config: site_watch / cert_warn_days)
$siteWatch = @(Cfg 'site_watch' @())
$certWarnDays = [int](Cfg 'cert_warn_days' 14)
if($siteWatch.Count -gt 0){
  foreach($site in $siteWatch){
    $name = if($site.name){ "$($site.name)" } else { '' }
    $hostName = if($site.host){ "$($site.host)" } else { '' }
    $port = if($site.port){ [int]$site.port } else { 443 }
    if(-not $hostName){ continue }
    # Skip obvious placeholder from example config
    if($hostName -eq 'example.com' -and ($name -eq 'example' -or -not $name)){
      Add-Result 'INFO' 'site-cert' 'site_watch' 'placeholder example.com skipped (configure myenv.config.json)' '请在配置文件中填写要监控的站点'
      continue
    }
    $label = if($name){ "$name ($hostName`:$port)" } else { "$hostName`:$port" }
    try {
      $tcp = New-Object System.Net.Sockets.TcpClient
      $iar = $tcp.BeginConnect($hostName, $port, $null, $null)
      $ok = $iar.AsyncWaitHandle.WaitOne(5000, $false)
      if(-not $ok){ try{$tcp.Close()}catch{}; Add-Result 'WARN' 'site-cert' $label 'connect timeout (5s)' '检查网络、DNS 或端口配置'; continue }
      $tcp.EndConnect($iar) | Out-Null
      $stream = $tcp.GetStream()
      $ssl = New-Object System.Net.Security.SslStream($stream, $false, ({ $true }))
      $ssl.AuthenticateAsClient($hostName)
      $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $ssl.RemoteCertificate
      $notAfter = $cert.NotAfter
      $daysLeft = [int]([math]::Floor(($notAfter - (Get-Date)).TotalDays))
      $detail = "expires=$($notAfter.ToString('yyyy-MM-dd HH:mm:ss')) days_left=$daysLeft"
      try { $ssl.Close() } catch {}
      try { $stream.Close() } catch {}
      try { $tcp.Close() } catch {}
      if($daysLeft -lt 0){
        Add-Result 'FAIL' 'site-cert' $label "EXPIRED; $detail" '立即更新证书或移除已失效的站点配置'
      } elseif($daysLeft -le $certWarnDays){
        Add-Result 'WARN' 'site-cert' $label "expiring soon; $detail" "证书将在 ${daysLeft} 天内到期，预警阈值为 ${certWarnDays} 天"
      } else {
        Add-Result 'PASS' 'site-cert' $label $detail ''
      }
    } catch {
      $msg = $_.Exception.Message
      if($_.Exception.InnerException -and $_.Exception.InnerException.Message){ $msg = $msg + ' | ' + $_.Exception.InnerException.Message }
      Add-Result 'WARN' 'site-cert' $label "check failed: $msg" '检查 DNS、网络、TLS、SNI 和站点配置'
      try { $tcp.Close() } catch {}
    }
  }
}

# 2) Key paths (repo paths + paths.md marker block + config.extra_paths)
$paths = @(
  $root,(Join-Path $root 'inventory'),(Join-Path $root 'scripts'),(Join-Path $root 'skills'),(Join-Path $root 'preferences'),(Join-Path $root 'templates'),(Join-Path $root 'notes'),(Join-Path $root 'agents')
)
$pathsMd = Join-Path $root 'paths.md'
$machinePaths = @()
if(Test-Path -LiteralPath $pathsMd){
  $pmRaw = Get-Content -LiteralPath $pathsMd -Raw -Encoding UTF8
  if($pmRaw -match '(?s)<!--\s*env-check:paths:start\s*-->(.*?)<!--\s*env-check:paths:end\s*-->'){
    $section = $Matches[1]
    $machinePaths = @([regex]::Matches($section, '`([^`]+)`') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -match '^[A-Za-z]:\\|^/' } | Select-Object -Unique)
  }
}
if($machinePaths.Count -gt 0){
  $paths += $machinePaths
  Add-Result 'INFO' 'path' 'paths.md marker block' ("loaded $($machinePaths.Count) key path(s)") ''
} else {
  Add-Result 'WARN' 'path' 'paths.md marker block' 'no key paths parsed' '检查 paths.md 的 env-check:paths 标记块是否存在且包含反引号包裹的绝对路径'
}
$extraPaths = @(Cfg 'extra_paths' @())
foreach($ep in $extraPaths){ if($ep){ $paths += "$ep" } }
foreach($p in ($paths | Select-Object -Unique)){
  if(Test-Path -LiteralPath $p){ Add-Result 'PASS' 'path' $p 'exists' '' }
  else { Add-Result 'WARN' 'path' $p 'missing' '确认是否已迁移/卸载并同步更新 paths.md/inventory' }
}

# 3) Known PATH conflicts/residues (generic)
$machinePath = [Environment]::GetEnvironmentVariable('Path','Machine')
$userPath = [Environment]::GetEnvironmentVariable('Path','User')
$allPath = (($machinePath + ';' + $userPath) -split ';') | Where-Object { $_ -and $_.Trim() }
$cursorResidue = $allPath | Where-Object { $_ -match 'cursor\\resources\\app\\bin' }
if($cursorResidue){ Add-Result 'WARN' 'path-conflict' 'Cursor PATH residue' (($cursorResidue | Select-Object -Unique) -join ' | ') '若 Cursor 已删除，清理系统/用户 PATH 残留（先备份）' }
else { Add-Result 'PASS' 'path-conflict' 'Cursor PATH residue' 'not found' '' }

# Python default (if py launcher exists)
try {
  $pyDefault = (& py -3.12 -V 2>&1 | Select-Object -First 1 | Out-String).Trim()
  if($pyDefault){ Add-Result 'PASS' 'python' 'py -3.12' $pyDefault '' }
} catch { Add-Result 'INFO' 'python' 'py launcher' 'py -3.12 check skipped/failed' '按需配置 Python；无 py launcher 时可忽略' }

# 4) Repo hygiene
try {
  Push-Location $root
  $gitStatus = (& git status --short 2>&1 | Out-String).Trim()
  if([string]::IsNullOrWhiteSpace($gitStatus)){ Add-Result 'PASS' 'repo' 'git status' 'clean' '' }
  else { Add-Result 'WARN' 'repo' 'git status' (($gitStatus -split "`r?`n" | Select-Object -First 8) -join ' || ') '确认是否应提交/清理' }
  $branch = (& git status -sb 2>&1 | Select-Object -First 1 | Out-String).Trim()
  Add-Result 'INFO' 'repo' 'branch' $branch ''
  $ahead = 0
  if($branch -match 'ahead\s+(\d+)'){ $ahead = [int]$Matches[1] }
  if($ahead -gt 0){ Add-Result 'WARN' 'repo' 'unpushed commits' "ahead $ahead (local commits not pushed)" '确认是否需要推送到 origin；若仅本地备份可忽略' }
  else { Add-Result 'PASS' 'repo' 'unpushed commits' 'none detected' '' }
  Pop-Location
} catch { try{Pop-Location}catch{}; Add-Result 'WARN' 'repo' 'git' 'git check failed' '' }

# 5) Sensitive filename scan (name/path only)
$susp = @()
try {
  $susp = Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\.git\\' -and $_.FullName -notmatch '\\reviews\\' } |
    Where-Object { $_.Name -match '(?i)(^\.env$|\.env\.|token|secret|password|credential|\.key$|\.pem$|\.pfx$|\.p12$|cookie)' } |
    Select-Object -ExpandProperty FullName
} catch {}
if($susp -and $susp.Count -gt 0){
  $sample = ($susp | Select-Object -First 10) -join ' || '
  Add-Result 'WARN' 'security' 'suspicious filenames' $sample '确认是否敏感；不要将凭据内容入库（只记录位置/用途）'
} else {
  Add-Result 'PASS' 'security' 'suspicious filenames' 'none found by name pattern' ''
}

# 5b) Lightweight content scan (no values printed)
$contentHits = @()
try {
  $textFiles = Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\.git\\' -and $_.FullName -notmatch '\\reviews\\' -and $_.FullName -notmatch '\\exports\\' } |
    Where-Object { $_.Extension -match '^\.(md|txt|ps1|json|jsonc|ya?ml|toml|ini|conf|cmd|bat|py|js|ts)$' } |
    Where-Object { $_.Length -lt 512kb }
  foreach($f in $textFiles){
    $t = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if(-not $t){ continue }
    foreach($p in $SecretPatterns){
      $matched = $false
      foreach($m in [regex]::Matches($t, $p.rx)){
        if($p.ContainsKey('valueGroup')){
          $vg = $m.Groups[$p.valueGroup].Value
          if(Test-SecretPlaceholder $vg){ continue }
        }
        $matched = $true
        break
      }
      if($matched){ $contentHits += ("$($f.FullName) [$($p.name)]"); break }
    }
    if($contentHits.Count -ge 10){ break }
  }
} catch {}
if($contentHits.Count -gt 0){
  Add-Result 'WARN' 'security' 'content scan' (($contentHits | Select-Object -First 10) -join ' || ') '疑似敏感内容命中（仅报告位置/类型，不输出值）；请人工确认并清理/忽略'
} else {
  Add-Result 'PASS' 'security' 'content scan' 'no suspicious token patterns found in text files (lightweight scan)' ''
}

# 6) Tags discoverability (skills/scripts)
$missingTags = @()
Get-ChildItem -LiteralPath (Join-Path $root 'skills') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
  $sf = Join-Path $_.FullName 'SKILL.md'
  if(Test-Path $sf){ $c = Get-Content -LiteralPath $sf -Raw -ErrorAction SilentlyContinue; if($c -notmatch 'what:' -or $c -notmatch 'can-do:' -or $c -notmatch 'use-for:'){ $missingTags += $sf } }
}
Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Filter '*.ps1' -File -ErrorAction SilentlyContinue | ForEach-Object {
  $c = Get-Content -LiteralPath $_.FullName -Raw -ErrorAction SilentlyContinue
  if($c -notmatch '# tags:'){ $missingTags += $_.FullName }
}
if($missingTags.Count -gt 0){ Add-Result 'WARN' 'discoverability' 'missing tags' (($missingTags | Select-Object -First 10) -join ' || ') '补 what/can-do/use-for 标签' }
else { Add-Result 'PASS' 'discoverability' 'tags' 'skills/scripts tags present' '' }

# 7) Inventory index consistency
$invDir = Join-Path $root 'inventory'
$idxPath = Join-Path $invDir 'index.md'
if(Test-Path -LiteralPath $idxPath){
  $idxText = Get-Content -LiteralPath $idxPath -Raw -Encoding UTF8
  $invFiles = @(Get-ChildItem -LiteralPath $invDir -Filter '*.md' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'index.md' } | Select-Object -ExpandProperty Name)
  $missingInIndex = @($invFiles | Where-Object { $idxText -notmatch [regex]::Escape($_) })
  if($missingInIndex.Count -gt 0){
    Add-Result 'WARN' 'inventory' 'index coverage' ("not listed in index.md: " + ($missingInIndex -join ', ')) '更新 inventory/index.md'
  } else {
    Add-Result 'PASS' 'inventory' 'index coverage' 'all inventory/*.md listed in index.md' ''
  }
} else {
  Add-Result 'WARN' 'inventory' 'index.md' 'missing' '创建 inventory/index.md'
}

# 7b) Live inventory sync (best effort: scoop + npm global only)
function Get-InventoryTable([string]$invPath,[string]$heading){
  $map = @{}
  if(-not (Test-Path -LiteralPath $invPath)){ return $map }
  $inSection = $false
  foreach($line in (Get-Content -LiteralPath $invPath -Encoding UTF8 -ErrorAction SilentlyContinue)){
    if($line -match '^##\s+'){
      $inSection = ($line.Trim() -eq $heading)
      continue
    }
    if(-not $inSection){ continue }
    if($line -match '^\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|'){
      $k = $Matches[1].Trim(); $v = $Matches[2].Trim()
      if(-not $k -or $k -match '^[-:]+$' -or $k -in @('Name','Package')){ continue }
      $map[$k] = $v
    }
  }
  return $map
}
# scoop inventory vs live scoop list
try {
  $scoopOut = @(& scoop list 6>&1 2>&1)
  $liveScoop = @{}
  foreach($o in $scoopOut){
    if($o -and $o.PSObject.Properties['Name'] -and $o.PSObject.Properties['Version']){
      $n = "$($o.Name)".Trim(); $v = "$($o.Version)".Trim()
      if($n -and $n -ne 'Name'){ $liveScoop[$n] = $v }
      continue
    }
    $txt = (("$o") -replace '\x1b\[[0-9;?]*[A-Za-z]', '')
    foreach($line in ($txt -split "`r?`n")){
      if($line -match '^\s*([A-Za-z0-9][A-Za-z0-9._+-]*)\s+(\S+)\s+\S+\s+\d{4}-\d{2}-\d{2}'){ $liveScoop[$Matches[1]] = $Matches[2] }
    }
  }
  if($liveScoop.Count -eq 0){
    Add-Result 'WARN' 'inventory' 'scoop inventory sync' 'unable to parse live scoop list output' '手动运行 scoop list 并对照 inventory/scoop.md'
  } else {
    $invScoop = Get-InventoryTable (Join-Path $invDir 'scoop.md') '## 已安装应用'
    $missing = @($liveScoop.Keys | Where-Object { -not $invScoop.ContainsKey($_) } | Sort-Object)
    $extra = @($invScoop.Keys | Where-Object { -not $liveScoop.ContainsKey($_) } | Sort-Object)
    $vDiff = @()
    $unverified = @()
    foreach($k in $liveScoop.Keys){
      if($invScoop.ContainsKey($k)){
        $iv = $invScoop[$k]
        if($iv -and $iv -match '^\('){ $unverified += "$k(live=$($liveScoop[$k]) inventory=$iv)" }
        elseif($iv -and $iv -ne $liveScoop[$k]){ $vDiff += "$k(live=$($liveScoop[$k]) inventory=$iv)" }
      }
    }
    $parts = @()
    if($missing.Count){ $parts += "installed not in inventory: $($missing -join ', ')" }
    if($extra.Count){ $parts += "in inventory not installed: $($extra -join ', ')" }
    if($vDiff.Count){ $parts += "version mismatch: $($vDiff -join ', ')" }
    if($unverified.Count){ $parts += "version unverified: $($unverified -join ', ')" }
    if($parts.Count){
      $scoopAction = if($unverified.Count){ '核对占位版本并更新 inventory/scoop.md（或先运行 refresh-inventory.ps1）' } else { '同步更新 inventory/scoop.md' }
      Add-Result 'WARN' 'inventory' 'scoop inventory sync' ($parts -join ' || ') $scoopAction
    } else {
      Add-Result 'PASS' 'inventory' 'scoop inventory sync' "matches live scoop list ($($liveScoop.Count) packages)" ''
    }
  }
} catch { Add-Result 'WARN' 'inventory' 'scoop inventory sync' "scoop list failed: $($_.Exception.Message)" '手动运行 scoop list 对照 inventory/scoop.md' }
# npm global inventory vs live npm -g list --json
try {
  $npmRaw = (& npm -g list --depth=0 --json 2>$null | ForEach-Object { "$_" }) -join "`n"
  $npmObj = $null
  try { $npmObj = $npmRaw | ConvertFrom-Json } catch {}
  if(-not $npmObj -or -not $npmObj.dependencies){
    Add-Result 'WARN' 'inventory' 'npm inventory sync' 'unable to parse npm global JSON output' '手动运行 npm -g list --depth=0 对照 inventory/npm-global.md'
  } else {
    $liveNpm = @{}
    foreach($prop in $npmObj.dependencies.PSObject.Properties){
      $ver = if($prop.Value -and $prop.Value.version){ "$($prop.Value.version)" } else { '' }
      $liveNpm[$prop.Name] = $ver
    }
    $invNpm = Get-InventoryTable (Join-Path $invDir 'npm-global.md') '## 全局包'
    $missing = @($liveNpm.Keys | Where-Object { -not $invNpm.ContainsKey($_) } | Sort-Object)
    $extra = @($invNpm.Keys | Where-Object { -not $liveNpm.ContainsKey($_) } | Sort-Object)
    $vDiff = @()
    $unverified = @()
    foreach($k in $liveNpm.Keys){
      if($invNpm.ContainsKey($k)){
        $iv = $invNpm[$k]; $lv = $liveNpm[$k]
        $liveLabel = if($lv){ $lv } else { 'none' }
        if(-not $lv -or ($iv -and $iv -match '^\(')){ $unverified += "$k(live=$liveLabel inventory=$iv)" }
        elseif($iv -and $iv -ne $lv){ $vDiff += "$k(live=$lv inventory=$iv)" }
      }
    }
    $parts = @()
    if($missing.Count){ $parts += "installed not in inventory: $($missing -join ', ')" }
    if($extra.Count){ $parts += "in inventory not installed: $($extra -join ', ')" }
    if($vDiff.Count){ $parts += "version mismatch: $($vDiff -join ', ')" }
    if($unverified.Count){ $parts += "version unverified: $($unverified -join ', ')" }
    if($parts.Count){
      $npmAction = if($unverified.Count){ '核对占位/空版本并更新 inventory/npm-global.md' } else { '同步更新 inventory/npm-global.md' }
      Add-Result 'WARN' 'inventory' 'npm inventory sync' ($parts -join ' || ') $npmAction
    } else {
      Add-Result 'PASS' 'inventory' 'npm inventory sync' "matches live npm global list ($($liveNpm.Count) packages)" ''
    }
  }
} catch { Add-Result 'WARN' 'inventory' 'npm inventory sync' "npm list failed: $($_.Exception.Message)" '手动运行 npm -g list --depth=0 对照 inventory/npm-global.md' }

# Render markdown
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss K'
$pass = @($results | Where-Object {$_.Level -eq 'PASS'}).Count
$warn = @($results | Where-Object {$_.Level -eq 'WARN'}).Count
$fail = @($results | Where-Object {$_.Level -eq 'FAIL'}).Count
$info = @($results | Where-Object {$_.Level -eq 'INFO'}).Count
$lines = @()
$lines += "# Env Check Report"
$lines += ""
$lines += "- Time: $now"
$lines += "- Root: $root"
$lines += "- Summary: PASS=$pass WARN=$warn FAIL=$fail INFO=$info"
$lines += "- Scope: command/version checks (PASS requires exit 0 + parsed version), optional site certificate watch (site_watch), key paths, PATH residues, Ollama API (not running = INFO by default; on-demand), git hygiene, shared lightweight secret scan, tags, inventory index coverage + live name/version sync for scoop/npm only."
$lines += "- Note: PASS means the specific check passed. Full inventory consistency beyond scoop/npm is not verified by this report; use refresh-inventory.ps1/manual review."
$lines += ""
$lines += "## Results"
$lines += ""
$lines += "| Level | Area | Item | Detail | Action |"
$lines += "|---|---|---|---|---|"
foreach($r in $results){
  $d = ($r.Detail -replace '\|','/' -replace "`r?`n",' ').Trim()
  $a = ($r.Action -replace '\|','/' -replace "`r?`n",' ').Trim()
  $lines += "| $($r.Level) | $($r.Area) | $($r.Item) | $d | $a |"
}
$report = $lines -join "`n"
if($OutFile){
  $dir = Split-Path -Parent $OutFile
  if($dir -and !(Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [IO.File]::WriteAllText($OutFile, $report, (New-Object Text.UTF8Encoding($false)))
  Write-Output "ENV_CHECK_OK`t$OutFile"
}
if($Json){
  $obj = [ordered]@{
    time=$now; root=$root; summary=@{pass=$pass;warn=$warn;fail=$fail;info=$info};
    results=@($results | ForEach-Object { [ordered]@{level=$_.Level;area=$_.Area;item=$_.Item;detail=$_.Detail;action=$_.Action} })
  }
  $j = ($obj | ConvertTo-Json -Depth 6)
  $jsonPath = ''
  if($OutFile){
    $jsonPath = [IO.Path]::ChangeExtension($OutFile, '.json')
    [IO.File]::WriteAllText($jsonPath, $j, (New-Object Text.UTF8Encoding($false)))
    Write-Output "ENV_CHECK_JSON_OK`t$jsonPath"
  } else { Write-Output $j }
}
if(-not $Json){ $report }
