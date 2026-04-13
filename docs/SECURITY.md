# Pastiche Neovim Plugin Security

## Trust boundaries

```mermaid
flowchart TD
  U[User in Neovim] --> P[Plugin Lua]
  P --> C[cli-anything-pastiche]
  C --> S[Pastiche service]
```

Plugin scope intentionally narrow. Auth and transport stay delegated to CLI by default.

## Controls

- argv-only `vim.system({ ... })` execution
- no shell concatenation
- optional `api_key` override, never logged, but still exposed on argv if configured
- no disk persistence for snippet content or auth
- save failures keep buffer modified
- sidebar stale responses dropped by generation id
- per-buffer save guard blocks concurrent writes

## Residual risk

Current CLI contract needs `--content` for create/update and `--api-key` when plugin override auth is used. That means snippet content and explicit plugin API keys may appear in process args visible to local privileged observers. MVP accepts this for trusted local workstation model.

Mitigation path:
1. stdin/file transport if CLI adds support
2. direct HTTP backend
3. optional warnings for sensitive content

## Guidance

- prefer CLI-managed auth instead of plugin `api_key`
- do not commit tokens in config
- avoid storing highly sensitive secrets in snippets until CLI transport improves
- use `:checkhealth pastiche` for non-secret diagnostics only
