# Changelog

本文件记录模板项目的重要变更。

## [Unreleased]

- 修复发布前文档编码，移除模板中的私有提案内容，补充英文 README 入口。
- 修复 `make-audit-pack.ps1` 的模板文件依赖，并将 JSON 输出加入 CI smoke test。
- 忽略本机专属的 `myenv.config.json`。
- `main` 分支保持纯模板，不包含个人机器清单和个人偏好实例。
- `reference` 分支提供通用的 `preferences/` 参考规则。
- `env-check.ps1` 支持配置文件、站点证书检查和 JSON 报告，并由 Windows CI 验证。
