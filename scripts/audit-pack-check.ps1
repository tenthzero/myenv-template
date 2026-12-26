# tags: what=audit-pack-check; can-do=scan-audit-pack-for-secrets-and-personal-data; use-for=外发检查,脱敏检查,审查包检查,敏感扫描
param(
  [string]$PackFile = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if(-not $PackFile){ $PackFile = Join-Path $root 'reviews\env-audit-pack-latest.md' }
if(-not (Test-Path -LiteralPath $PackFile)){ throw "Audit pack not found: $PackFile" }

$fi = Get-Item -LiteralPath $PackFile
$text = Get-Content -LiteralPath $PackFile -Raw -Encoding UTF8
$lines = @($text -split "`r?`n")

. (Join-Path $PSScriptRoot 'scan-rules.ps1')

$secretHits = New-Object System.Collections.Generic.List[string]
for($i=0; $i -lt $lines.Count; $i++){
  foreach($p in $SecretPatterns){
    $m = [regex]::Match($lines[$i], $p.rx)
    if(-not $m.Success){ continue }
    if($p.ContainsKey('valueGroup')){
      $vg = $m.Groups[$p.valueGroup].Value
      if(Test-SecretPlaceholder $vg){ continue }
    }
    $secretHits.Add("line $($i+1) [$($p.name)]") | Out-Null
    break
  }
}

# Report counts only, never values.
$winPaths = [regex]::Matches($text, '(?<![A-Za-z0-9])[A-Za-z]:\\[^\s`"''<>|)\]]+').Count
$fwPaths = [regex]::Matches($text, '(?<![A-Za-z0-9])[A-Za-z]:/[^\s`"''<>|)\]]+').Count
$uncPaths = [regex]::Matches($text, '(?i)(?<![A-Za-z0-9:])//[A-Za-z0-9_.-]+/[^\s`"''<>|)\]]+').Count + [regex]::Matches($text, '\\\\[A-Za-z0-9_.-]+\\[^\s`"''<>|)\]]+').Count
$userMentions = [regex]::Matches($text, '(?i)\bLJX\b').Count
$credMentions = [regex]::Matches($text, '(?i)(credentials\.conf|\.pem\b|\.key\b|token\.|password|secret)').Count

$identifierFile = Join-Path $root 'reviews\redact-identifiers.txt'
$otherMentions = 0
if(Test-Path -LiteralPath $identifierFile){
  foreach($line in (Get-Content -LiteralPath $identifierFile -Encoding UTF8 -ErrorAction SilentlyContinue)){
    $trim = $line.Trim()
    if(-not $trim -or $trim.StartsWith('#')){ continue }
    if($trim -match '^[A-Za-z0-9_-]+=(.+)$'){
      $term = $Matches[1].Trim()
      if($term){ $otherMentions += [regex]::Matches($text, [regex]::Escape($term), [Text.RegularExpressions.RegexOptions]::IgnoreCase).Count }
    }
  }
}

Write-Output "AUDIT_PACK_CHECK file=$PackFile"
Write-Output "PACK_STATS lines=$($lines.Count) bytes=$($fi.Length) windows_paths=$winPaths forward_slash_paths=$fwPaths unc_paths=$uncPaths username_mentions=$userMentions other_identifier_mentions=$otherMentions credential_term_mentions=$credMentions"
Write-Output "NOTE: This pack is for private review and normally contains machine paths/username. Check the stats before sharing; do not publish it publicly. Scan/redaction uses known patterns only and is not a guarantee; manual review is required."
if($secretHits.Count -gt 0){
  foreach($h in ($secretHits | Select-Object -First 20)){ Write-Output "PACK_SECRET_HIT $h" }
  Write-Output "AUDIT_PACK_CHECK_FAILED secret_hits=$($secretHits.Count)"
  exit 1
}
Write-Output "AUDIT_PACK_CHECK_OK secret_hits=0"
exit 0
