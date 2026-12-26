# Inventory 索引

本目录是本机环境盘点的主入口。

## 分类清单

- [`dev-tools.md`](./dev-tools.md)：开发工具/运行时/IDE/Agent
- [`scoop.md`](./scoop.md)：Scoop 安装的软件
- [`npm-global.md`](./npm-global.md)：npm 全局包
- [`winget.md`](./winget.md)：winget 已安装项
- [`commands.md`](./commands.md)：关键命令 -> 实际路径
- [`services.md`](./services.md)：服务/数据库
- [`apps-registry.md`](./apps-registry.md)：Windows 注册表盘点（可选）
- [`apps-scan.md`](./apps-scan.md)：安装目录扫描（可选）
- [`mcp.md`](./mcp.md)：MCP 服务 canonical 定义（跨 Agent 按需自配）

## 使用建议

1. 查 CLI/开发工具：先看 `commands.md` + `scoop.md` + `npm-global.md`。
2. 查 GUI/全量软件：看 `apps-registry.md` / `winget.md`。
3. 查服务/数据库：看 `services.md`。
4. 发现缺失或过期：运行 `../scripts/refresh-inventory.ps1` 并手工校正。
