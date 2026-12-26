# tags: what=scan-rules; can-do=shared-secret-scan-rules; use-for=凭据扫描,密钥扫描,secret scan,共享规则
# Shared scan patterns for sanitize-check.ps1, audit-pack-check.ps1, env-check.ps1.
# Keep this file small and dependency-free; dot-source it from other scripts.

$script:SecretPatterns = @(
  @{name='private-key'; rx='-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----'},
  @{name='github-token'; rx='gh[pousr]_[A-Za-z0-9_]{20,}'},
  @{name='aws-key'; rx='AKIA[0-9A-Z]{16}'},
  @{name='google-api-key'; rx='AIza[0-9A-Za-z\-_]{20,}'},
  @{name='openai-like-key'; rx='sk-[A-Za-z0-9]{20,}'},
  @{name='slack-token'; rx='xox[baprs]-[A-Za-z0-9-]{10,}'},
  @{name='credential-assignment'; rx='(?i)["'']?\b(?:password|passwd|pwd|client_secret|secret_key|api[_-]?key|access[_-]?token|refresh[_-]?token|private[_-]?key)\b["'']?\s*[:=]\s*["'']?([A-Za-z0-9_\-./+=]{8,})'; valueGroup=1},
  @{name='env-credential-assignment'; rx='(?im)^\s*(?:export\s+)?[A-Z0-9_]*(?:PASSWORD|PASSWD|SECRET|TOKEN|API_KEY|ACCESS_KEY|PRIVATE_KEY)[A-Z0-9_]*\s*=\s*["'']?([^\s"''#]{8,})'; valueGroup=1}
)

function Test-SecretPlaceholder([string]$v){
  if([string]::IsNullOrWhiteSpace($v)){ return $true }
  if($v -match '(?i)^(password|passwd|secret|token|example|placeholder|changeme|change-me|none|null|true|false|redacted|dummy|sample|xxx+|\*+|\.{3,})'){ return $true }
  if($v -match '(?i)^your[_-]?\w*'){ return $true }
  if($v -match '[\$\{\}%<>]'){ return $true }
  return $false
}
