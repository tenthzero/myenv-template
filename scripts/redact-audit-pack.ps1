# tags: what=redact-audit-pack; can-do=redact-audit-pack,anonymize-machine-paths; use-for=脱敏,外发审查包,审查包脱敏,redact
param(
  [string]$InFile = '',
  [string]$OutFile = '',
  [string]$IdentifierFile = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if(-not $InFile){ $InFile = Join-Path $root 'reviews\env-audit-pack-latest.md' }
if(-not $OutFile){ $OutFile = Join-Path $root 'reviews\env-audit-pack-latest.redacted.md' }
if(-not (Test-Path -LiteralPath $InFile)){ throw "AUDIT_PACK_NOT_FOUND: $InFile" }
$text = Get-Content -LiteralPath $InFile -Raw -Encoding UTF8
if($null -eq $text){ throw "AUDIT_PACK_EMPTY: $InFile" }

$stats = [ordered]@{}
$pairs = New-Object System.Collections.Generic.List[object]
# Order matters: longest / most specific first.
$pairs.Add(@{name='repo-root'; rx=[regex]::Escape($root); to='%MY_ENV_REPO%'})
if($env:USERPROFILE){ $pairs.Add(@{name='user-home'; rx=[regex]::Escape($env:USERPROFILE); to='%USERPROFILE%'}) }
if($env:USERNAME){ $pairs.Add(@{name='username'; rx="(?i)\b$([regex]::Escape($env:USERNAME))\b"; to='%USER%'}) }
$pairs.Add(@{name='email'; rx='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'; to='%EMAIL%'})
# Optional configurable literal identifiers: lines of "name=literal" (comments start with #).
if(-not $IdentifierFile){ $IdentifierFile = Join-Path $root 'reviews\redact-identifiers.txt' }
if(Test-Path -LiteralPath $IdentifierFile){
  $n = 0
  foreach($line in (Get-Content -LiteralPath $IdentifierFile -Encoding UTF8 -ErrorAction Stop)){
    $trim = $line.Trim()
    if(-not $trim -or $trim.StartsWith('#')){ continue }
    if($trim -notmatch '^([A-Za-z0-9_-]+)=(.+)$'){ throw "REDACT_IDENTIFIER_INVALID: line $($n+1) must be name=literal" }
    $name = $Matches[1]; $term = $Matches[2].Trim()
    if(-not $term){ continue }
    $pairs.Add(@{name=$name; rx='(?i)' + [regex]::Escape($term); to="%$($name.ToUpperInvariant())%"})
    $n++
  }
  Write-Output "REDACT_IDENTIFIERS_LOADED file=$IdentifierFile count=$n"
}
$pairs.Add(@{name='unc-path'; rx='\\\\[A-Za-z0-9_.-]+\\[^\s`"''<>|)\]]*'; to='%UNC_PATH%'})
$pairs.Add(@{name='unc-forward-path'; rx='(?<![A-Za-z0-9:])//[A-Za-z0-9_.-]+/[^\s`"''<>|)\]]*'; to='%UNC_PATH%'})
$pairs.Add(@{name='drive-forward-prefix'; rx='(?<![A-Za-z0-9])([A-Za-z]):/(?=[^\s])'; to='%DRIVE-$1%:/'})
$pairs.Add(@{name='drive-prefix'; rx='(?<![A-Za-z0-9])([A-Za-z]):\\'; to='%DRIVE-$1%:\'})

$out = $text
foreach($p in $pairs){
  $rx = New-Object System.Text.RegularExpressions.Regex($p.rx)
  $count = $rx.Matches($out).Count
  $stats[$p.name] = $count
  if($count -gt 0){
    $out = $rx.Replace($out, $p.to)
  }
}

$dir = Split-Path -Parent $OutFile
if($dir -and -not (Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($OutFile, $out, $utf8NoBom)

$check = $out
if($out -match '\bLJX\b'){ throw 'REDACT_FAILED: username marker still present' }
if($out -match '(?i)(?<![A-Za-z0-9])[A-Za-z]:\\'){ throw 'REDACT_FAILED: unredacted drive path remains' }
if($out -match '(?i)(?<![A-Za-z0-9])[A-Za-z]:/'){ throw 'REDACT_FAILED: unredacted forward-slash drive path remains' }
if($out -match '(?i)(?<![A-Za-z0-9:])//[A-Za-z0-9_.-]+/[^\s]'){ throw 'REDACT_FAILED: unredacted forward-slash UNC path remains' }
if($out -match '\\\\[A-Za-z0-9_.-]+\\[^\s]'){ throw 'REDACT_FAILED: unredacted UNC path remains' }
Write-Output ("AUDIT_PACK_REDACTED_OK`t{0}`treplacements={1}`tnote=known-pattern-replacement-only-manual-review-required" -f $OutFile, (($stats.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ','))
