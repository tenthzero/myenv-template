# My_env Template

My_env is a reusable template for documenting a machine's development environment, including tools, runtimes, paths, installation rules, MCP definitions, and reusable scripts.

## Scope

- Machine-level facts belong in `inventory/`, `paths.md`, `scripts/`, and `skills/`.
- Platform-specific agent configuration belongs in the platform's native user configuration.
- Site notes belong in `notes/sites/` and must not contain credentials.
- A real machine inventory should normally live in a private repository.

## Quick start

1. Copy this repository to a new private environment repository.
2. Give `INIT_PROMPT.md` to your agent, or copy `myenv.config.example.json` to `myenv.config.json`.
3. Fill in confirmed paths and tools only. Keep `myenv.config.json` local.
4. Run the checks below.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/sanitize-check.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/env-check.ps1 -Quick
```

## Security

Never commit passwords, tokens, API keys, cookies, private keys, or credential contents. Run the sanitize scan before publishing and review machine-specific paths manually.

## Branches

- `main` contains the minimal template.
- `reference` contains generic collaboration preferences that can be adapted for a project.

See the Chinese README for the complete workflow and policy details.
