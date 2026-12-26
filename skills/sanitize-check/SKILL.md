---
name: sanitize-check
description: 运行凭据/敏感信息扫描，防止密钥入库
---
tags: what: sanitize-check; can-do: scan-secrets-in-repo; use-for: 凭据扫描,密钥扫描,pre-commit
# sanitize-check
运行：`powershell -ExecutionPolicy Bypass -File scripts/sanitize-check.ps1`
- pre-commit 模式：`-Staged`
- 命中后先清理敏感内容，不要绕过。
