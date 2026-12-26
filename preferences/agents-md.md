# AGENTS.md 通用规范（跨平台）

> 适用于所有使用 `AGENTS.md` 的 coding agent（OpenCode、Codex 等）。本文件是通用写作与内容规范，不替代具体平台的原生用户级配置。
> 整理日期：2026-12-21；来源见文末。

## 1. 标准与加载机制

- **`AGENTS.md` 是开放格式，不是官方认证规范**：没有必填字段，就是普通 Markdown；核心定位是「给 Agent 看的 README」。
- 目前由 **Agentic AI Foundation（Linux Foundation）** 托管，被 Codex、OpenCode、Cursor、Copilot、Gemini CLI、Aider、Zed、Amp 等广泛支持。
- 通用加载规则（各平台细节略有差异，以各平台文档为准）：
  - **全局用户级** + **项目级** 分层加载，跨项目生效的规则写全局，项目特有规则写项目根。
  - **就近优先**：离被编辑文件最近的 `AGENTS.md` 优先级最高。
  - **当前对话中用户的明确指令优先于所有文件规则**。
  - 冲突时不要指望平台自动裁决（OpenCode 只合并、不解决冲突），所以规则不要自相矛盾。
- 平台位置（由各平台 Agent 自行维护，本仓库不代改其他平台配置）：
  - **OpenCode**：全局 `~/.config/opencode/AGENTS.md`；项目从根到工作目录逐级加载，子目录文件在探索到该目录时加载；无 `AGENTS.md` 时回退 `CLAUDE.md`；额外文件可用 `opencode.jsonc` 的 `instructions`。
  - **Codex**：全局 `~/.codex/AGENTS.override.md`（若存在），否则 `~/.codex/AGENTS.md`；项目从项目根逐级向下到当前目录，每级取 `AGENTS.override.md` → `AGENTS.md` → fallback 文件名中的一个；越靠近当前目录越靠后、覆盖前面；空文件忽略。Codex 对项目指令有默认大小上限（默认 32 KiB 左右），**全局文件必须精炼**。

## 2. 推荐章节骨架

```markdown
# AGENTS.md
## Commands            # 放最前面：构建 / 测试 / lint / 类型检查，带完整参数
## Testing             # 跑哪些、什么算完成、失败怎么处理
## Project structure   # 只写关键目录职责，不写完整目录树
## Code style          # 只写工具无法自动约束的约定 + 好/坏示例
## Git & PR            # 分支、提交信息、PR 规范
## Boundaries          # Always / Ask first / Never 三档
## Security            # 禁止提交密钥、敏感文件、危险命令
## Delivery report     # 完成时怎么报告结果、限制、未完成项
```

## 3. 诚实交付与边界规则（重点）

> 目标：减少「只改几行无意义代码就算完成」「虚报验证」这类问题。注意这些是**指令/软约束**，不是门禁；硬门禁仍需验收测试与 CI。

### 3.1 诚实与不编造

- 不把猜测当事实；不编造 API、包、flag、路径、命令或运行结果。
- 不把未验证结果当成完成；一次成功的编辑不等于软件能工作。
- 以下情况**不能视为完成**，必须先停下核查：无产物、空文件、结构损坏、超时、无进展、局部可用但整体不可用、只重启不处理根因。
- 不确定就先查（项目文件、实际命令、文档），不要凭习惯猜。

### 3.2 验证与测试完整性

- 完成前必须运行项目真实存在的检查命令（类型检查、lint、构建、测试），并如实报告输出。
- **绝不通过删除测试、跳过测试、放宽断言、屏蔽错误来制造通过结果**；不削弱 lint/CI 检查。
- 无法运行的检查要明确写出「未运行 / 无法运行」及原因，不能省略。
- 完成报告必须区分：
  1. 已实现什么
  2. 哪些检查通过
  3. 哪些检查失败
  4. 哪些无法运行
  5. 哪些仍未验证或属于假设

### 3.3 范围与改动边界

- 只做用户明确要求的事；最小的正确改动优先，「顺带有益」不等于在范围内。
- 修改前先理解现有结构、命名、风格并复用已有实现。
- 不擅自扩写需求、加功能、重构、改风格、重排代码，不修改未点名的内容。
- 与请求无关的问题：默认**只指出、不修改**（安全漏洞、数据丢失、正确性 bug 必须指出）。
- 多步骤任务可先给简短计划；大任务先做最小样本验证再放量。

### 3.4 高危操作与确认

- 以下操作先给计划并**等待批准**：认证/安全/支付改动、数据迁移、公共 API 变更、删除、破坏性 Git 操作、影响面大（如涉及较多文件）或不可逆的操作。
- 低风险且可逆的事项：说明假设后继续，不要反复追问已明确的内容。

### 3.5 规则本身的设计原则

- 规则写项目真实约束和验收标准，不把通用模板原样变成项目规范；通用标准可结合项目裁剪，但不得突破安全与验证底线。
- 规则保持**通用、简短**，不要写死过细的步骤和 SOP（会随模型和需求变化失效）。
- 只规定「错误的路径」和验收标准，具体做法允许 Agent 调整。
- 规则从实际踩坑中迭代：遇到重复或高代价问题，再沉淀为规则或检查项；不预先堆砌。

## 4. 写作规则

- **Commands 放最前面**：写可执行命令和参数（如 `pytest -v`、`npm run build`），不要只写工具名。
- **技术栈写具体版本**（如 `React 18 + TypeScript + Vite + Tailwind`），不要写「React 项目」。
- **代码示例优先于文字解释**：一段好/坏对比示例胜过几段描述。
- **边界分三档**：`Always` / `Ask first` / `Never`；「绝不提交密钥」是最常见且有效的约束。
- **根文件保持精简**（几十行级为宜）：细节放子目录 `AGENTS.md` 或链接到更详细的文档，做渐进式披露；大型 monorepo 每个子包放自己的 `AGENTS.md`。
- **不写**：
  - 完整的目录树、大段代码概览（Agent 自己能看到）
  - 与 linter / formatter / 配置文件重复的格式规则
  - 空泛的角色描述（「你是一个有用的助手」）
  - 互相矛盾的规则
- **全局 vs 项目**：
  - 全局用户级 `AGENTS.md`：只放跨项目的长期通用规则（如诚实交付、边界、安全底线）。
  - 项目根 `AGENTS.md`：只放这个项目特有的真实命令、目录边界、禁止触碰的文件、技术栈版本、验收标准。

## 5. 与本机环境的关系

- 本文件是跨平台通用偏好，位于 `<MY_ENV_REPO>\preferences\`（私有，不入公开模板）。
- 各平台用户级入口文件（OpenCode、Codex 等）由各平台 Agent 按 `../policies.md` 1.8 自行登记和维护；本仓库不代改其他平台配置。
- 项目级 `AGENTS.md` 写在各自项目里，不写进本仓库。
- 不写密钥、token、密码、隐私明文。

## 6. 参考来源（核实日期 2026-12-21）

### 权威 / 长期维护

1. **AGENTS.md 官方站**（Agentic AI Foundation / Linux Foundation）：https://agents.md/ ；仓库 `agentsmd/agents.md`
2. **OpenAI Codex 文档 — Custom instructions with AGENTS.md**：https://learn.chatgpt.com/docs/agent-configuration/agents-md
3. **OpenCode 文档 — Rules**：https://opencode.ai/docs/rules/
4. **GitHub Blog — How to write a great agents.md: Lessons from over 2,500 repositories**（2025-11）：https://blog.github.com/ai-and-ml/github-copilot/how-to-write-a-great-agents-md-lessons-from-over-2500-repositories/

### 社区资料（较新，仅作参考，不作为权威标准）

5. **yaoiori/agent-preflight-rules**（2026-12-20 创建，CC-BY-4.0，中英双语六条前置规则）：https://github.com/yaoiori/agent-preflight-rules
6. **NTDevLops/UNIVERSAL-AGENTS.md**（2026-07 创建，MIT，英文 20 章通用规则）：https://github.com/NTDevLops/UNIVERSAL-AGENTS.md
7. **atengk/oss-template**（2026-10 创建，Apache-2.0，含 universal/go/python/java/rust/react/vue/flutter 模板）：https://github.com/atengk/oss-template
8. **Ischca/awesome-agents-md**（社区 AGENTS.md 示例与模板清单，更新至 2025-08）：https://github.com/Ischca/awesome-agents-md

> 社区资料特色：5、6 在「诚实报告、不编造、测试完整性、高危确认、完成报告」上针对性强；7 适合作为分语言项目级底稿。三者均很新、星数很少（0–1 star），内容可吸收，但不要整份照搬进全局文件。
