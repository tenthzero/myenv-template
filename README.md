# My_env Template（个人机器环境真相源模板）

English overview: [`README.en.md`](./README.en.md)

> 这是一个**可复用模板**：帮你把“这台机器有什么、Agent 怎么用、哪里有坑”整理成一个可维护的真相源仓库。  
> 本仓库默认是**模板骨架**（不含真实机器清单/个人路径/凭据）；真实实例建议放在私有仓库。

## 这是什么 / 不是什么

- **是**：机器环境层（软件/工具/运行时/路径/安装规则/MCP canonical 定义/脚本与技能）+ 可选的跨平台协作偏好（`preferences/`）。
- **不是**：项目级规则（放项目自己的 `AGENTS.md`）、平台专属配置（放各平台原生用户级配置）、站点账号/凭据库。

## 两个分支（按需选择）

| 分支 | 用途 | 内容 |
|---|---|---|
| `main` | 纯模板 | 结构、规则、脚本骨架、占位清单、示例、初始化提示词；不带个人偏好内容 |
| `reference` | 带通用参考内容 | 在模板基础上加入通用 `preferences/` 参考规则（交互/开发/评审/AGENTS.md 写作规范），可直接裁剪使用 |

> 如果你只想要骨架：用 `main`。如果你想要一套可参考的通用协作规则：看 `reference`。

## 快速开始（推荐：把 `INIT_PROMPT.md` 交给你的 Agent）

1. 克隆/复制本模板。
2. 把 [`INIT_PROMPT.md`](./INIT_PROMPT.md) 的内容交给你正在使用的 Agent，让它按提示词完成初始化（询问你的机器信息、生成实例文件、跑检查）。
3. 或手动初始化：复制 `myenv.config.example.json` 为 `myenv.config.json`，填写本机路径/关注站点；再按 `inventory/` 与 `paths.md` 补齐事实。
4. 运行自检：`powershell -ExecutionPolicy Bypass -File scripts/env-check.ps1`。
5. （可选）启用本地 pre-commit 凭据扫描：`git config core.hooksPath .githooks`。

## 目录结构

- `AGENTS.md`：给 Agent 的入口规则（薄而清晰，细则在 `policies.md`）
- `policies.md`：强制规则（安装优先级/先查再装/安全/记录/边界）
- `paths.md`：关键路径与环境变量（模板占位）
- `inventory/`：机器盘点清单（按类别，模板占位）
- `scripts/`：检查/刷新/脱敏/审计包/清理脚本（PowerShell 优先）
- `templates/`：可复制的 Agent 入口规则与备份/审计模板
- `agents/`：平台驻留 Agent 自维护说明（`agents/<platform>/PROFILE.md` + `CHANGELOG.md`）
- `notes/sites/`：站点级坑与绕法（不写凭据）
- `preferences/`：跨平台协作偏好（`main` 为占位/说明；`reference` 含通用参考内容）
- `examples/demo/`：虚构示例（用于理解结构）
- `docs/`：维护说明和可公开的设计文档
- `exports/`、`reviews/`：本地生成产物（已 gitignore）

## 三层信息模型（核心约定）

| 层 | 内容例子 | 维护者 |
|---|---|---|
| 机器级 | 工具路径、版本、安装规则、MCP canonical 命令 | 环境维护者 / 本仓库维护流程 |
| 平台级 | 某个 Agent 平台的沙箱、MCP 挂载、兜底配方 | **该平台 Agent** 只写 `agents/<platform>/` |
| 站点/任务级 | 某站点证书过期、登录方式、接口状态 | 任何 Agent 可追加 `notes/sites/` |

## 安全与边界

- **禁止**写入密钥、token、密码、私钥、cookie、凭据明文；只记录位置/用途/环境变量名。
- `exports/`、`reviews/` 默认不入库（可能含机器细节）。
- 公开仓库前请运行 `scripts/sanitize-check.ps1` 并人工复核。
- 个人真实实例（真实 `inventory/`、`paths.md`、`agents/`、`notes/sites/`）建议放私有仓库；公开仓库只放模板/示例。

## 维护方式

- 检查：`powershell -ExecutionPolicy Bypass -File scripts/env-check.ps1`（`-Quick` 仅查命令版本；`-Json` 输出 JSON）
- 刷新盘点导出：`powershell -ExecutionPolicy Bypass -File scripts/refresh-inventory.ps1`
- 凭据扫描：`powershell -ExecutionPolicy Bypass -File scripts/sanitize-check.ps1`
- pre-commit：`git config core.hooksPath .githooks`
- 分支/命名/标签/发布前检查：见 [`docs/maintaining.md`](./docs/maintaining.md)

## License

MIT（见 `LICENSE`）。
