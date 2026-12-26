---
name: env-check
description: 运行本仓库环境自检脚本并解读 PASS/WARN/FAIL
---
tags: what: env-check; can-do: run-local-env-health-check,report-pass-warn-fail; use-for: 环境自检,健康检查,版本检查,问题报告
# env-check
运行：`powershell -ExecutionPolicy Bypass -File scripts/env-check.ps1`
- `-Quick` 仅检查命令版本。
- 输出包含 PASS/WARN/FAIL/INFO；不要把 WARN 误报为 FAIL。
