# pastiche.nvim

Neovim plugin for browsing, searching, opening, creating, updating, pinning, and sharing Pastiche snippets through `cli-anything-pastiche`.

## Requirements

- Neovim `0.11+`
- installed `cli-anything-pastiche`
- CLI auth configured, or plugin `url` / `api_key` overrides

## Installation

### lazy.nvim

```lua
{
  "jeffreyvdb/pastiche-vim",
  config = function()
    require("pastiche").setup({
      bin = "cli-anything-pastiche",
      open_mode = "vsplit",
      default_language = "markdown",
      keymaps = { enabled = false },
      sidebar = { width = 42, limit = 50, pinned = nil },
      notifications = true,
    })
  end,
}
```

### Native packages

```lua
require("pastiche").setup({
  bin = "cli-anything-pastiche",
})
```

## Config

```lua
require("pastiche").setup({
  bin = "cli-anything-pastiche",
  url = nil,
  api_key = nil,
  default_language = "markdown",
  open_mode = "vsplit", -- vsplit | split | current
  keymaps = {
    enabled = false,
  },
  sidebar = {
    width = 42,
    limit = 50,
    pinned = nil,
  },
  notifications = true,
})
```

## Commands

- `:PasticheSidebar`
- `:PasticheRefresh`
- `:PasticheSearch`
- `:PasticheNextPage`
- `:PastichePrevPage`
- `:PasticheOpen [short_code_or_uuid]`
- `:PasticheVSplitOpen [short_code_or_uuid]`
- `:PasticheSplitOpen [short_code_or_uuid]`
- `:PasticheNew`
- `:PasticheCopyShortCode`
- `:PastichePin`
- `:PasticheShare`
- `:PasticheRename`
- `:PasticheSetLanguage`
- `:PasticheSetColor`
- `:PasticheWhoAmI`

## Keymaps

Opt-in only with `keymaps.enabled = true`.

`PasticheCopyShortCode` copies the short code from the currently opened existing managed snippet buffer into Neovim's `+` register. It does not resolve short codes or call the backend; it only reads buffer-local metadata and verifies the clipboard write by reading the register back.

Global:
- `<leader>ps` sidebar
- `<leader>pn` new snippet
- `<leader>pf` search

Sidebar local:
- `<CR>` open
- `r` refresh
- `n` next page
- `p` prev page
- `s` search
- `P` pin toggle
- `S` share toggle

## Save semantics

Managed buffers use `pastiche://...` names and `BufWriteCmd` interception.

- existing snippet `:w` -> remote update
- new snippet first `:w` -> prompt for title, then remote create
- success clears modified flag and updates buffer metadata/name
- failure keeps modified flag set and shows error

## CLI and auth

Plugin uses argv-based `vim.system()` calls only. No shell string building.
Preferred auth model: configure CLI outside plugin. `api_key` exists only as explicit override.

Current CLI contract still sends snippet content via `--content` process args for create/update and passes plugin `api_key` override through `--api-key` argv when configured. Both are acceptable MVP tradeoffs for trusted local workstation use, but both can be visible to privileged local process inspection tools. See `docs/SECURITY.md`.

## Testing

Headless Neovim spec runner:

```bash
stylua plugin lua spec
nvim --headless -u scripts/test_minimal_init.lua -c "luafile spec/run.lua"
```

## Docs

- `docs/ARCHITECTURE.md`
- `docs/SECURITY.md`
- `docs/plans/2026-04-13-pastiche-neovim-plugin.md`
