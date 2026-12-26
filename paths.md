# 关键路径（Paths）

> 本文件记录本机重要目录与工具位置。请在初始化时填写真实值；不要写密钥内容。

## 盘符与常用目录

- `<USER_HOME>\`：用户主目录
- `<REPO_ROOT>\`：本仓库根目录
- （按需补充）

## 常见开发工具路径（示例/待填写）

| 工具 | 路径 | 备注 |
|---|---|---|
| scoop | `<...>\scoop\shims\scoop.ps1` |  |
| node | `<...>\node.exe` |  |
| git | `<...>\git.exe` |  |
| python | `<...>\python.exe` |  |

## 环境体检关键路径（由 `scripts/env-check.ps1` 读取）

<!-- env-check:paths:start -->
- `C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`
<!-- env-check:paths:end -->

## 备注

- 同一工具多版本并存时，标注“默认/备用/用途”。
- 路径变化后同步更新本文件与相关 `inventory/*.md`。
