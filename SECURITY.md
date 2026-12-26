# Security Policy

## 报告安全问题

- 请不要在 Issue 或 Pull Request 中公开密钥、令牌、密码、API key、Cookie 或其他凭据。
- 请通过仓库维护者提供的私密渠道报告安全问题，并附上复现步骤和影响范围。
- 在公开报告中只使用脱敏后的路径、日志和配置片段。

## 发布前检查

- `exports/` 和 `reviews/` 可能包含机器细节，默认由 `.gitignore` 排除。
- 发布前运行 `powershell -ExecutionPolicy Bypass -File scripts/sanitize-check.ps1`，再进行人工复核。
