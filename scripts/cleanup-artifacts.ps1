# tags: what=artifact-cleanup; can-do=classify-and-clean-stale-artifacts; use-for=清理,临时文件,外审文件,旧备份,过时文件
[CmdletBinding()]
param(
  [ValidateSet('reviews','exports','backups','temp','all')]
  [string[]]$Scope = @('temp','exports','reviews'),
  [ValidateRange(-1,3650)]
  [int]$OlderThanDays = -1,
  [ValidateScript({ $_ -eq '' -or $_ -match '^[a-z0-9][a-z0-9_-]*$' })]
  [string]$Agent = '',
  [switch]$Apply,
  [switch]$AllowBackups,
  [switch]$Json
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$reviewsDir = Join-Path $root 'reviews'
$exportsDir = Join-Path $root 'exports'
$backupsDir = Join-Path $exportsDir 'backups'
$tempDir = Join-Path $env:TEMP 'opencode'

$wanted = New-Object System.Collections.Generic.List[string]
foreach($s in $Scope){
  if($s -eq 'all'){
    # 'all' means all non-backup scopes; backups must always be named explicitly.
    foreach($x in @('reviews','exports','temp')){ if(-not $wanted.Contains($x)){ $wanted.Add($x) | Out-Null } }
  } elseif(-not $wanted.Contains($s)){ $wanted.Add($s) | Out-Null }
}
if($Apply -and $wanted.Contains('backups') -and -not $AllowBackups){
  throw 'REFUSED: deleting backups requires explicit -Scope backups -AllowBackups after naming the exact backup directories and receiving user confirmation.'
}

$candidates = New-Object System.Collections.Generic.List[object]

function Get-EffectiveDays([string]$name){
  if($OlderThanDays -ge 0){ return $OlderThanDays }
  if($name -eq 'backups' -or $name -eq 'temp'){ return 7 }
  return 0
}

function Get-PathSize([string]$path){
  $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  if(-not $item){ return [long]0 }
  if(-not $item.PSIsContainer){ return [long]$item.Length }
  $sum = (Get-ChildItem -LiteralPath $path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
  if($null -eq $sum){ return [long]0 }
  return [long]$sum
}

function Add-Candidate([string]$name,[string]$path,[string]$kind,[string]$reason,[datetime]$lastWrite){
  $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  if(-not $item){ return }
  if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){ return }
  $size = [long]0
  if($kind -eq 'dir'){ $size = Get-PathSize $path } else { $size = [long]$item.Length }
  $candidates.Add([pscustomobject]@{
    scope = $name
    path = $item.FullName
    kind = $kind
    size_bytes = $size
    reason = $reason
    last_write_time = $item.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
  }) | Out-Null
}

# reviews: keep the newest dated private pack, newest dated redacted pack, newest external result
if($wanted.Contains('reviews') -and (Test-Path -LiteralPath $reviewsDir)){
  $days = Get-EffectiveDays 'reviews'
  $cutoff = (Get-Date).AddDays(-$days)
  $packRe = '^env-audit-pack-(\d{4}-\d{2}-\d{2})(\.redacted)?\.md$'
  $resultRe = '^external-audit-result-(\d{4}-\d{2}-\d{2})\.md$'
  $records = New-Object System.Collections.Generic.List[object]
  Get-ChildItem -LiteralPath $reviewsDir -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $f = $_
    if($f.Name -match $packRe){
      $group = if($Matches[2]){ 'env-audit-pack-redacted' } else { 'env-audit-pack-private' }
      $records.Add([pscustomobject]@{ File = $f; Group = $group; Date = $Matches[1] }) | Out-Null
    } elseif($f.Name -match $resultRe){
      $records.Add([pscustomobject]@{ File = $f; Group = 'external-audit-result'; Date = $Matches[1] }) | Out-Null
    }
  }
  foreach($grp in ($records | Group-Object Group)){
    $maxDate = ($grp.Group | Sort-Object Date -Descending | Select-Object -First 1).Date
    foreach($rec in $grp.Group){
      if($rec.Date -eq $maxDate){ continue }
      if($rec.File.LastWriteTime -le $cutoff){
        Add-Candidate 'reviews' $rec.File.FullName 'file' ("superseded {0}; keep latest {1}" -f $grp.Name, $maxDate) $rec.File.LastWriteTime
      }
    }
  }
}

# exports: only remove stale temporary/old-copy artifacts; current fixed snapshot exports are kept
if($wanted.Contains('exports') -and (Test-Path -LiteralPath $exportsDir)){
  $days = Get-EffectiveDays 'exports'
  $cutoff = (Get-Date).AddDays(-$days)
  Get-ChildItem -LiteralPath $exportsDir -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
    if($_.Name -eq '.gitkeep'){ return }
    if($_.Name -match '(?i)(\.tmp|\.bak|\.old|\.log|\.download)$|^~' -and $_.LastWriteTime -le $cutoff){
      Add-Candidate 'exports' $_.FullName 'file' 'stale export temp/old-copy suffix' $_.LastWriteTime
    }
  }
}

# backups: always build a full inventory report; only add delete candidates when 'backups' is in Scope
$backupReport = New-Object System.Collections.Generic.List[object]
if(Test-Path -LiteralPath $backupsDir){
  $backupDays = if($OlderThanDays -ge 0){ $OlderThanDays } else { 7 }
  $backupCutoff = (Get-Date).AddDays(-$backupDays)
  $today = (Get-Date).Date
  function Add-BackupReportEntry([string]$agentName,[string]$path){
    $d = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if(-not $d -or -not $d.PSIsContainer){ return }
    if(($d.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){ return }
    $expiry = $null
    $retentionSource = 'none'
    $retentionIssue = ''
    $manifest = Join-Path $d.FullName 'MANIFEST.md'
    $hasManifest = Test-Path -LiteralPath $manifest
    if($hasManifest){
      $lines = Get-Content -LiteralPath $manifest -Encoding UTF8 -ErrorAction SilentlyContinue
      $standardDate = $null
      $legacyDate = $null
      $sawRetentionKey = $false
      foreach($line in $lines){
        if($line -match '(?i)^\s*(?:[-*]\s*)?(?:\*\*)?Retention(?:\*\*)?\s*[:：]'){
          $sawRetentionKey = $true
          if($line -match '(\d{4}-\d{2}-\d{2})\b'){
            try {
              $standardDate = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
            } catch {
              $retentionIssue = 'invalid Retention date'
            }
          }
        }
        if($null -eq $legacyDate){
          if($line -match '(?i)Suggested\s+retention\s*:\s*until\s+(\d{4}-\d{2}-\d{2})\b'){
            $legacyDate = $Matches[1]
          } elseif($line -match '(?i)保留期.*?到期日.*?(\d{4}-\d{2}-\d{2})\b'){
            $legacyDate = $Matches[1]
          }
        }
      }
      if($null -ne $standardDate){
        $expiry = $standardDate
        $retentionSource = 'standard'
      } elseif($legacyDate){
        try {
          $expiry = [datetime]::ParseExact($legacyDate, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
          $retentionSource = 'legacy'
          $retentionIssue = 'legacy retention wording; prefer canonical "Retention: YYYY-MM-DD"'
        } catch {
          $retentionIssue = 'invalid legacy retention date'
        }
      } elseif($sawRetentionKey -and -not $retentionIssue){
        $retentionIssue = 'Retention line has no YYYY-MM-DD date'
      }
    }
    $isCandidate = $false
    $reason = ''
    $status = ''
    if($null -ne $expiry){
      if($expiry -le $today){
        $isCandidate = $true
        $reason = "retention expired on " + $expiry.ToString('yyyy-MM-dd')
        $status = 'expired'
      } else {
        $status = 'not_due'
      }
    } elseif(-not $hasManifest){
      $status = 'no_manifest'
      if($d.LastWriteTime -le $backupCutoff){
        $isCandidate = $true
        $reason = "no MANIFEST/retention date; folder older than $backupDays days"
      }
    } elseif($retentionIssue){
      $status = 'invalid_retention'
      if($d.LastWriteTime -le $backupCutoff){
        $isCandidate = $true
        $reason = "invalid retention in MANIFEST ($retentionIssue); folder older than $backupDays days"
      }
    } else {
      $status = 'no_retention_date'
      if($d.LastWriteTime -le $backupCutoff){
        $isCandidate = $true
        $reason = "no retention date in MANIFEST; folder older than $backupDays days"
      }
    }
    $reportEntry = [pscustomobject]@{
      agent = $agentName
      path = $d.FullName
      size_bytes = (Get-PathSize $d.FullName)
      last_write_time = $d.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
      has_manifest = [bool]$hasManifest
      retention_until = if($null -ne $expiry){ $expiry.ToString('yyyy-MM-dd') } else { $null }
      retention_source = $retentionSource
      retention_issue = $retentionIssue
      status = $status
      candidate = [bool]$isCandidate
      candidate_reason = $reason
    }
    $backupReport.Add($reportEntry) | Out-Null
    if($isCandidate -and $wanted.Contains('backups')){
      Add-Candidate 'backups' $d.FullName 'dir' $reason $d.LastWriteTime
    }
  }
  Get-ChildItem -LiteralPath $backupsDir -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $top = $_
    if(($top.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){ return }
    if($top.Name -match '^\d{8}(-\d{4})?-'){
      if($Agent -eq ''){ Add-BackupReportEntry 'legacy' $top.FullName }
    } else {
      if($Agent -ne '' -and $top.Name -ne $Agent){ return }
      Get-ChildItem -LiteralPath $top.FullName -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
        if(($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){ return }
        Add-BackupReportEntry $top.Name $_.FullName
      }
    }
  }
}

# temp: only %TEMP%\opencode, older-than threshold, never global %TEMP%
if($wanted.Contains('temp') -and (Test-Path -LiteralPath $tempDir)){
  $days = Get-EffectiveDays 'temp'
  $cutoff = (Get-Date).AddDays(-$days)
  Get-ChildItem -LiteralPath $tempDir -Force -ErrorAction SilentlyContinue | ForEach-Object {
    if($_.LastWriteTime -le $cutoff){
      $kind = if($_.PSIsContainer){ 'dir' } else { 'file' }
      Add-Candidate 'temp' $_.FullName $kind ("older than $days days in TEMP\opencode") $_.LastWriteTime
    }
  }
}

function Test-UnderRoot([string]$path,[string]$base){
  $full = [IO.Path]::GetFullPath($path)
  $baseFull = [IO.Path]::GetFullPath($base).TrimEnd('\') + '\'
  return $full.StartsWith($baseFull, [StringComparison]::OrdinalIgnoreCase)
}

function Get-ScopeRoot([string]$name){
  switch($name){
    'reviews' { return $reviewsDir }
    'exports' { return $exportsDir }
    'backups' { return $backupsDir }
    'temp' { return $tempDir }
  }
  return $null
}

$tracked = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
if(Get-Command git -ErrorAction SilentlyContinue){
  try {
    $gitFiles = & git -C $root ls-files 2>$null
    foreach($rel in $gitFiles){
      if($rel){ [void]$tracked.Add([IO.Path]::GetFullPath((Join-Path $root ($rel -replace '/','\')))) }
    }
  } catch {}
}

$results = New-Object System.Collections.Generic.List[object]
$deleted = 0
$failed = 0
foreach($c in ($candidates | Sort-Object scope, path)){
  $status = 'planned'
  $err = $null
  if($Apply){
    try {
      $allowedRoot = Get-ScopeRoot $c.scope
      if(-not $allowedRoot){ throw 'unknown scope' }
      if(-not (Test-UnderRoot $c.path $allowedRoot)){ throw 'path is outside allowed root' }
      $full = [IO.Path]::GetFullPath($c.path)
      if($tracked.Contains($full)){ throw 'refusing to delete a git-tracked file' }
      $item = Get-Item -LiteralPath $c.path -Force -ErrorAction Stop
      if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){ throw 'refusing to delete reparse point' }
      if($item.PSIsContainer){
        [IO.Directory]::Delete($item.FullName, $true)
      } else {
        [IO.File]::Delete($item.FullName)
      }
      $status = 'deleted'
      $deleted++
    } catch {
      $status = 'failed'
      $err = $_.Exception.Message
      $failed++
    }
  }
  $out = [pscustomobject]@{
    scope = $c.scope
    path = $c.path
    kind = $c.kind
    size_bytes = $c.size_bytes
    reason = $c.reason
    last_write_time = $c.last_write_time
    status = $status
  }
  if($err){ $out | Add-Member -NotePropertyName error -NotePropertyValue $err }
  $results.Add($out) | Out-Null
}

$totalBytes = [long]0
if($results.Count -gt 0){ $totalBytes = [long]($results | Measure-Object -Property size_bytes -Sum).Sum }
$backupBytes = [long]0
if($backupReport.Count -gt 0){ $backupBytes = [long]($backupReport | Measure-Object -Property size_bytes -Sum).Sum }
$backupCandidates = @($backupReport | Where-Object { $_.candidate }).Count

if($Json){
  [pscustomobject]@{
    script = 'cleanup-artifacts'
    apply = [bool]$Apply
    scopes = $wanted.ToArray()
    older_than_days = $OlderThanDays
    candidates = $results.Count
    deleted = $deleted
    failed = $failed
    bytes = $totalBytes
    items = $results.ToArray()
    backup_report = [pscustomobject]@{
      total = $backupReport.Count
      candidates = $backupCandidates
      bytes = $backupBytes
      items = $backupReport.ToArray()
    }
  } | ConvertTo-Json -Depth 6
} else {
  foreach($r in $results){
    $line = "{0} [{1}] {2} bytes={3} reason={4}" -f $r.status.ToUpper(), $r.scope, $r.path, $r.size_bytes, $r.reason
    if($r.PSObject.Properties['error']){ $line += " error=" + $r.error }
    Write-Output $line
  }
  Write-Output ("ARTIFACT_CLEANUP_SUMMARY apply={0} candidates={1} deleted={2} failed={3} bytes={4}" -f [bool]$Apply, $results.Count, $deleted, $failed, $totalBytes)
  Write-Output ("BACKUP_REPORT_SUMMARY total={0} candidates={1} bytes={2} (report only; backups are deleted only with explicit -Scope backups -AllowBackups -Apply after user confirmation)" -f $backupReport.Count, $backupCandidates, $backupBytes)
  foreach($b in ($backupReport | Sort-Object agent, path)){
    $ret = if($b.retention_until){ $b.retention_until } else { 'none' }
    Write-Output ("BACKUP [{0}] agent={1} path={2} bytes={3} retention_until={4} source={5} candidate={6}" -f $b.status, $b.agent, $b.path, $b.size_bytes, $ret, $b.retention_source, $b.candidate)
    if($b.status -in @('no_manifest','no_retention_date','invalid_retention') -or $b.retention_source -eq 'legacy'){
      $issue = if($b.retention_issue){ $b.retention_issue } elseif($b.status -eq 'no_manifest'){ 'no MANIFEST.md' } else { 'MANIFEST has no standard Retention field' }
      Write-Output ("WARN BACKUP path={0} status={1} issue={2}" -f $b.path, $b.status, $issue)
    }
  }
}
if($failed -gt 0){ exit 1 }
