# agents/（平台驻留 Agent 环境说明）

本目录用于沉淀“**某个平台的 Agent 会话在这台机器上怎么工作**”的事实（平台级），与机器级 `inventory/` 分离。

## 规则

1. **自治**：`agents/<platform>/` 只由该平台 Agent 维护；其他 Agent 只读。
2. **追加与策展分离**：`CHANGELOG.md` 只追加（带日期与验证证据）；`PROFILE.md` 是当前有效做法。
3. **证据与日期**：写清验证方式与 `last_verified`；未实测标 `（未实测）`。
4. **禁止凭据**：不写密码/token/Cookie/票据/账号明文。
5. **不复制机器清单**：机器级事实引用 `inventory/` / `paths.md`，不要复制粘贴成另一份。

## 目录约定

- `agents/_TEMPLATE-PROFILE.md`
- `agents/_TEMPLATE-CHANGELOG.md`
- `agents/<platform>/PROFILE.md`
- `agents/<platform>/CHANGELOG.md`
