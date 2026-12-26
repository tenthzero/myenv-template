# tags: what=refresh-inventory; can-do=refresh-env-inventory-exports; use-for=刷新清单,盘点导出,环境盘点
# refresh-inventory.ps1 - refresh auto inventory exports (read-only to system, writes into this repo)
# Usage: powershell -ExecutionPolicy Bypass -File .\scripts\refresh-inventory.ps1

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$exports = Join-Path $root 'exports'
New-Item -ItemType Directory -Force -Path $exports | Out-Null

Write-Host "Refreshing exports to $exports ..."

# winget
try {
  winget list --accept-source-agreements 2>&1 | Out-File -FilePath (Join-Path $exports 'winget_list.txt') -Encoding utf8
  Write-Host "[OK] winget_list.txt"
} catch { Write-Host "[WARN] winget export failed: $($_.Exception.Message)" }

# registry uninstall inventory
try {
  $paths=@('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')
  Get-ItemProperty $paths -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName } |
    Select-Object DisplayName,DisplayVersion,Publisher,InstallLocation |
    Sort-Object DisplayName -Unique |
    ConvertTo-Json -Depth 4 |
    Out-File -FilePath (Join-Path $exports 'uninstall_registry.json') -Encoding utf8
  Write-Host "[OK] uninstall_registry.json"
} catch { Write-Host "[WARN] registry export failed: $($_.Exception.Message)" }

# services
try {
  Get-Service | Where-Object {$_.Status -eq 'Running' -or $_.DisplayName -match 'mysql|redis|postgres|mongo|docker|nginx|apache|ssh|wsl|sql'} |
    Select-Object Name,DisplayName,Status,StartType |
    Sort-Object DisplayName |
    ConvertTo-Json -Depth 3 |
    Out-File (Join-Path $exports 'services.json') -Encoding utf8
  Write-Host "[OK] services.json"
} catch { Write-Host "[WARN] services export failed: $($_.Exception.Message)" }

# commands probe
try {
  $cmds='scoop','node','npm','git','winget','python','py','pip','pipx','uv','cargo','go','rustc','java','javac','dotnet','code','cursor','pwsh','powershell','mysql','redis-server','psql','mongod','docker','wsl','conda','pnpm','yarn','npx','deveco','opencode','workbuddy','claw','adb','ffmpeg'
  $res=@()
  foreach($c in $cmds){
    $g=Get-Command $c -ErrorAction SilentlyContinue | Select-Object -First 1
    if($g){ $res += [pscustomobject]@{name=$c; source=$g.Source} }
  }
  $res | ConvertTo-Json -Depth 3 | Out-File (Join-Path $exports 'commands.json') -Encoding utf8
  $res | Format-Table -AutoSize | Out-String | Out-File (Join-Path $exports 'commands.txt') -Encoding utf8
  Write-Host "[OK] commands.json/txt"
} catch { Write-Host "[WARN] commands probe failed: $($_.Exception.Message)" }

# scoop/npm snapshots
try { scoop list 2>&1 | Out-File -FilePath (Join-Path $exports 'scoop_list.txt') -Encoding utf8; Write-Host "[OK] scoop_list.txt" } catch {}
try { npm -g list --depth=0 2>&1 | Out-File -FilePath (Join-Path $exports 'npm_global.txt') -Encoding utf8; Write-Host "[OK] npm_global.txt" } catch {}

Write-Host "Done. Review changes, then regenerate markdown summaries if needed." -ForegroundColor Cyan
