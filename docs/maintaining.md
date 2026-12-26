# 维护说明（命名 / 标签 / 分支同步）

## 这套仓库是做什么的

- **用途**：把一台机器的“环境事实”（装了什么、在哪、怎么装、怎么查、Agent 怎么协作）整理成一个可维护的真相源。
- **怎么用**：把本仓库作为模板初始化成你的私有实例（见 `INIT_PROMPT.md`）；Agent 执行任务前先读 `AGENTS.md`/`policies.md`/`paths.md`/`inventory/`。
- **不做什么**：不存密钥、不存项目业务代码、不替代各平台原生配置。

## 命名建议

- 模板仓库名：`myenv-template`（或 `env-template`）——表达“模板”，避免和你的真实实例混淆。
- 真实实例仓库名：`my-env` / `My_env`（私有）——表达“我的机器环境事实”。
- 目录/文件命名：小写 kebab-case 为主（`env-check.ps1`、`scan-rules.ps1`）；约定俗成的入口文件可大写（`README.md`、`AGENTS.md`、`LICENSE`）。

## 标签（Tags / Topics）建议

GitHub 仓库 Topics（用于被别人搜索到）建议：
- `agent`、`ai-agent`、`developer-environment`、`dotfiles`（可选）、`windows`、`powershell`、`environment-setup`、`template`

Git tag（版本标签）建议：
- 模板首次可发布时打 `v0.1.0`
- 后续按语义化版本：修文档/脚本小改 `v0.1.1`，结构调整 `v0.2.0`

## 分支说明与同步

- `main`：纯模板（无个人偏好内容）。
- `reference`：在 `main` 基础上增加通用 `preferences/` 参考规则。

同步原则（避免漂移）：
1. 结构/脚本/规则修复先改 `main`。
2. 在 `reference` 执行 `git merge main`（把模板修复带进来）。
3. 只有通用偏好内容才只改 `reference`。
4. 发布前可按“干净历史”策略收口：`main` 单提交，`reference` 在其上单提交（见项目提案约定）。

## 发布前检查

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/sanitize-check.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/env-check.ps1 -Quick
```

- 确认无密钥/个人实例内容。
- 确认 README 中分支说明与实际一致。
- 确认 LICENSE/仓库描述/Topics 已设置。
