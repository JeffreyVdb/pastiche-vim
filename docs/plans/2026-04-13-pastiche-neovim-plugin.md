# Pastiche Neovim Plugin Implementation Plan

> **For Hermes:** Use subagent-driven-development skill to implement this plan task-by-task.

**Goal:** Build a Neovim 0.11+ plugin in pure Lua that lets users browse, search, open, create, update, pin, and share Pastiche snippets through the existing `cli-anything-pastiche` binary.

**Architecture:** Use a small layered design: user commands/UI -> plugin application state -> Pastiche backend adapter -> async CLI runner. MVP is CLI-only, but all Pastiche operations go through a backend interface so a future direct HTTP backend can slot in without changing UI logic. Opened snippet buffers are content-only; snippet metadata lives in buffer-local state and `:w` triggers remote update/create via the backend.

**Tech Stack:** Neovim 0.11+, Lua, `vim.system()`, `vim.api`, `vim.json`, external `cli-anything-pastiche` binary.

---

## 1. Product scope

### In scope
- Configurable CLI binary path and CLI passthrough settings
- Sidebar buffer showing paginated snippets
- Prompt-driven search using CLI `snippets list --query`
- Open snippet into editor window
- `:PasticheNew` scratch buffer for new snippet creation
- `:w` on managed buffers performs remote create/update
- Commands to pin/share current snippet
- Opt-in default keymaps
- Required docs: `README.md`, `docs/ARCHITECTURE.md`, `docs/SECURITY.md`
- Tests for config, CLI runner, backend parsing, buffer metadata, commands, save interception

### Out of scope for MVP
- Direct HTTP API backend
- Embedded sidebar search input widget
- Metadata editing inside content buffer
- Local persistence/cache across Neovim restarts
- Telescope/fzf integration
- Syntax-aware snippet language detection beyond user/config defaults
- Delete flow
- Offline mode

## 2. User-facing behavior

### Commands
Implement these user commands:
- `:PasticheSidebar` — open sidebar and load first page
- `:PasticheRefresh` — reload current sidebar page or current snippet metadata
- `:PasticheSearch` — prompt for query, reset offset to 0, reload sidebar
- `:PasticheNextPage` — increment offset by limit, reload sidebar
- `:PastichePrevPage` — decrement offset with floor 0, reload sidebar
- `:PasticheOpen [short_code_or_uuid]` — open explicit snippet or selected sidebar row
- `:PasticheVSplitOpen [short_code_or_uuid]` — force vertical split open
- `:PasticheSplitOpen [short_code_or_uuid]` — force horizontal split open
- `:PasticheNew` — open empty managed scratch buffer for new snippet creation
- `:PastichePin` — toggle pin for current managed snippet, refresh metadata/sidebar
- `:PasticheShare` — toggle public/private for current managed snippet, refresh metadata/sidebar
- `:PasticheRename` — prompt and update title metadata for current snippet
- `:PasticheSetLanguage` — prompt and update language metadata for current snippet
- `:PasticheSetColor` — prompt and update color metadata for current snippet
- `:PasticheWhoAmI` — show current authenticated CLI user info for diagnostics

Notes:
- `:PasticheOpen` with short code should resolve through CLI if needed.
- If no argument is given and cursor is in sidebar, open selected row.
- If no argument is given outside sidebar, error clearly.

### Sidebar behavior
- Dedicated scratch buffer, default vertical split, configurable width
- Rows show:
  - title
  - language
  - pinned marker
  - public marker
- Footer/header should show active query, offset, limit, total, loading state
- Cursor line selects row; `<CR>` opens selected snippet
- No inline editing in sidebar

### Managed snippet buffer behavior
- Buffer contains snippet content only
- Buffer-local state stores snippet id, short code, title, language, color, pinned/public flags, and mode (`new` vs `existing`)
- On `:write`:
  - existing snippet => remote update; if failure, abort write and keep buffer modified
  - new snippet => prompt once for title, call create, attach returned metadata, then mark buffer as managed existing snippet
- Buffer name recommendation:
  - existing: `pastiche://<short_code>-<slug>`
  - new unsaved: `pastiche://new`
- `buftype` should stay normal so editing and `:w` work; mark buffers with plugin-managed vars instead of forcing weird buffer types

## 3. Live CLI facts verified before planning

Verified against installed binary:
- Global options: `--url`, `--api-key`, `--json`
- Commands: `whoami`, `snippets`, `keys`, `repl`
- Snippet subcommands: `create`, `delete`, `get`, `list`, `pin`, `share`, `short`, `update`
- `snippets list` supports `--query`, `--sort`, `--order`, `--limit`, `--offset`, `--pinned`
- JSON mode returns paginated shape:
  - `items`
  - `limit`
  - `offset`
  - `total`

Implication:
- Full text search is feasible through CLI list query path. Exact ranking/tokenization behavior belongs to server/CLI, but plugin can expose it cleanly.

## 4. Proposed repository layout

Create this initial structure:

```text
README.md
stylua.toml
scripts/
  test_minimal_init.lua
plugin/
  pastiche.lua
lua/
  pastiche/
    init.lua
    config.lua
    commands.lua
    autocmds.lua
    state.lua
    util.lua
    notify.lua
    cli.lua
    backend.lua
    sidebar.lua
    buffers.lua
    save.lua
    metadata.lua
    health.lua
    keymaps.lua
    types.lua
spec/
  pastiche_config_spec.lua
  pastiche_cli_spec.lua
  pastiche_backend_spec.lua
  pastiche_sidebar_spec.lua
  pastiche_buffers_spec.lua
  pastiche_save_spec.lua
  pastiche_commands_spec.lua
docs/
  ARCHITECTURE.md
  SECURITY.md
  plans/
    2026-04-13-pastiche-neovim-plugin.md
```

## 5. Module responsibilities

### `plugin/pastiche.lua`
Thin entrypoint:
- prevent double load
- call `require('pastiche').setup()` only if user opts into eager setup, or define commands that lazy-load core modules
- register default user commands

### `lua/pastiche/init.lua`
Public API:
- `setup(opts)`
- `open_sidebar()`
- `open_snippet(arg, mode)`
- `new_snippet()`

### `lua/pastiche/config.lua`
- default config table
- validation
- merge user config with defaults
- expose getter

Default config suggestion:
```lua
{
  bin = "/usr/local/bin/cli-anything-pastiche",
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
}
```

### `lua/pastiche/cli.lua`
Single responsibility: safe async process wrapper around `vim.system()`.
- build argv from config + operation args
- always pass `--json`
- collect stdout/stderr/exit code
- JSON decode when expected
- normalize errors into Lua tables
- support cancellation token or generation id to ignore stale responses

Important design rule:
- No UI logic here
- No knowledge of snippets or buffers beyond raw command invocation

### `lua/pastiche/backend.lua`
Domain adapter over CLI.
Methods:
- `whoami(cb)`
- `list_snippets(params, cb)`
- `get_snippet(id, cb)`
- `resolve_short_code(code, cb)`
- `create_snippet(fields, cb)`
- `update_snippet(id, fields, cb)`
- `toggle_pin(id, cb)`
- `toggle_share(id, cb)`

Responsibilities:
- map domain requests to CLI commands
- parse/normalize JSON payloads
- handle short-code resolution flow
- hide CLI-specific quirks from UI layer

### `lua/pastiche/state.lua`
Global in-memory session state only.
Track:
- sidebar buffer/window ids
- current query
- current offset
- current limit
- total count
- current items
- inflight request generation ids
- mapping of row number -> snippet item

### `lua/pastiche/sidebar.lua`
- create/render sidebar buffer
- manage page/search UI state
- map cursor row to snippet metadata
- trigger open on selection
- render loading/error/empty states

### `lua/pastiche/buffers.lua`
Managed snippet buffer creation + buffer-local variables.
Suggested buffer vars:
- `vim.b.pastiche_managed = true`
- `vim.b.pastiche_snippet_id`
- `vim.b.pastiche_short_code`
- `vim.b.pastiche_title`
- `vim.b.pastiche_language`
- `vim.b.pastiche_color`
- `vim.b.pastiche_is_public`
- `vim.b.pastiche_is_pinned`
- `vim.b.pastiche_mode` (`new` or `existing`)

### `lua/pastiche/save.lua`
Interception path for `:write`.
Options:
- Prefer `BufWriteCmd` autocmd for managed buffers
- Keep logic separate from general autocmd registration

Flow:
1. Verify buffer is managed
2. Gather current content
3. If new snippet and title missing, prompt via `vim.ui.input`
4. Call backend create/update asynchronously
5. On success:
   - update buffer-local metadata
   - clear modified flag carefully
   - echo success
6. On failure:
   - surface stderr/message
   - do not clear modified flag
   - fail write semantics

### `lua/pastiche/metadata.lua`
Prompt and mutate title/language/color for current buffer via backend update.

### `lua/pastiche/commands.lua`
Register user commands and argument parsing.

### `lua/pastiche/keymaps.lua`
Only active when `keymaps.enabled = true`.
Recommended defaults:
- global:
  - `<leader>ps` => sidebar
  - `<leader>pn` => new snippet
  - `<leader>pf` => search
- sidebar local:
  - `<CR>` open
  - `r` refresh
  - `n` next page
  - `p` prev page
  - `s` search
  - `P` pin toggle
  - `S` share toggle

### `lua/pastiche/notify.lua`
Centralize `vim.notify` usage and allow disable/min-level behavior later.

### `lua/pastiche/health.lua`
Implement `:checkhealth pastiche`.
Checks:
- Neovim version >= 0.11
- binary executable exists
- binary responds to `--help`
- optional `whoami` succeeds if auth configured in CLI environment

## 6. Async model

Use callback-based or small promise-like wrapper around `vim.system()`; keep it simple.

Rules:
- Never block UI waiting for CLI
- Sidebar list requests must track a request generation number; drop stale responses if a newer search/page request finished later
- Save actions must disable re-entrant writes for same buffer while request in flight
- Surface loading state in sidebar and status notifications

Pseudo-flow:
```text
Command/UI
  -> backend op
    -> cli runner (async)
      -> callback on main loop
        -> state mutation
          -> rerender UI / update buffer metadata
```

## 7. Error handling policy

### General
- All CLI failures become clear user-facing messages
- Include stderr when useful, but trim noise
- Never leave buffer metadata half-updated

### Sidebar fetch failure
- Keep sidebar open
- Render error banner/body with retry hint
- Preserve prior query/offset in state

### Save failure
- Abort write
- Keep modified flag set
- Show exact failed operation and stderr if available

### Short-code resolution failure
- If argument looks like UUID, skip resolution and fetch directly
- If short-code resolution fails, show targeted error: `Could not resolve snippet code: <code>`

## 8. Security requirements

Must be reflected in code and docs:
- Prefer CLI-managed auth; plugin should not require storing tokens itself
- If `api_key` config exists, treat as optional override and never log value
- No shell-string command construction; use argv list with `vim.system()` to avoid shell injection
- Escape nothing by hand; pass content as argument vector or stdin if CLI later supports stdin
- Do not persist snippet content or credentials to disk
- Avoid verbose logging of full snippet content on errors
- Restrict health/debug output to non-secret metadata

## 9. Recommended CLI invocation contract

Build argv like:
```lua
{
  config.bin,
  "--json",
  unpack(optional_global_flags),
  "snippets", "list", "--limit", tostring(limit), "--offset", tostring(offset), ...
}
```

Global flags mapping:
- `url` => `--url <value>` when set
- `api_key` => `--api-key <value>` when set

Important note for implementation:
- `snippets create --content TEXT` and `snippets update --content TEXT` imply snippet content travels as process argument. This is acceptable for MVP because binary contract is fixed, but document risk and isolate command construction so later CLI support for stdin/file can replace it without UI changes.

## 10. Testing strategy

Use headless Neovim tests. Pure Lua + external process wrapper means most behavior can be unit-tested with stubs.

### Test layers
1. Config tests
2. CLI runner tests with mocked `vim.system`
3. Backend parsing tests using captured sample JSON
4. Sidebar render/state tests
5. Managed buffer metadata tests
6. Save interception tests for create/update/failure paths
7. Command registration/smoke tests

### Suggested test harness
Choose one early and document it in README:
- `mini.test`
- or `plenary.nvim` test harness as dev-only dependency

Recommendation for MVP:
- `mini.test` as dev/test dependency only, not runtime dependency
- reason: lightweight, Lua-friendly, no runtime install burden for users

### Must-have test cases
- config validation rejects unsupported `open_mode`
- config validation rejects non-string binary path
- CLI runner adds `--json` and optional global flags
- CLI runner returns decoded JSON on success
- CLI runner returns structured error on non-zero exit
- backend list normalizes `items/limit/offset/total`
- backend resolve-short-code path fetches correct snippet
- sidebar rerender preserves current query and pagination markers
- stale async sidebar response is ignored
- `:PasticheNew` creates managed new buffer with correct vars
- first save on new buffer prompts for title and calls create
- successful create updates buffer metadata and filename
- successful update keeps modified flag cleared
- failed update keeps modified flag set
- pin/share command requires existing snippet id
- health check reports missing binary cleanly

## 11. Documentation requirements

### `README.md`
Must cover:
- what plugin does
- Neovim version requirement
- installation example for lazy.nvim and native packages
- `setup()` config example
- command reference
- opt-in keymaps behavior
- CLI prerequisite and auth expectation
- notes on save semantics

### `docs/ARCHITECTURE.md`
Must cover:
- layered architecture
- async process flow
- state model
- sidebar rendering model
- managed buffer save lifecycle
- future HTTP backend extension path
- Mermaid diagrams

### `docs/SECURITY.md`
Must cover:
- trust boundaries
- CLI auth delegation
- injection prevention via argv-based process execution
- secret handling guidance
- risks of process-arg content exposure
- mitigation roadmap

## 12. Implementation tasks

### Task 1: Scaffold repository structure

**Objective:** Create initial plugin/doc/test directory structure and placeholder files.

**Files:**
- Create: `plugin/pastiche.lua`
- Create: `lua/pastiche/*.lua`
- Create: `spec/*.lua`
- Create: `scripts/test_minimal_init.lua`
- Create: `stylua.toml`

**Steps:**
1. Create directories and empty modules returning tables.
2. Add `stylua.toml` for consistent Lua formatting.
3. Add minimal `plugin/pastiche.lua` that registers commands through lazy `require`.
4. Add minimal `setup()` in `lua/pastiche/init.lua`.
5. Add smoke test init file for headless test runs.

**Verify:**
- Run headless Neovim with plugin path loaded and confirm no startup errors.

### Task 2: Implement config layer

**Objective:** Provide validated merged configuration accessible to all modules.

**Files:**
- Modify: `lua/pastiche/config.lua`
- Test: `spec/pastiche_config_spec.lua`

**Steps:**
1. Define defaults.
2. Implement deep merge with user opts.
3. Validate types and enums.
4. Expose `setup`, `get`, and `reset_for_tests` helpers.
5. Add tests for defaults and validation failures.

**Verify:**
- Headless test file passes.

### Task 3: Implement async CLI runner

**Objective:** Build safe non-shell process execution wrapper.

**Files:**
- Modify: `lua/pastiche/cli.lua`
- Modify: `lua/pastiche/util.lua`
- Test: `spec/pastiche_cli_spec.lua`

**Steps:**
1. Implement argv builder.
2. Add optional global flags from config.
3. Wrap `vim.system()` with callback.
4. Normalize stdout/stderr/exit code.
5. Decode JSON safely.
6. Add tests using mocked `vim.system`.

**Verify:**
- Tests cover success, decode error, and non-zero exit.

### Task 4: Implement backend adapter

**Objective:** Map snippet operations onto CLI commands.

**Files:**
- Modify: `lua/pastiche/backend.lua`
- Test: `spec/pastiche_backend_spec.lua`

**Steps:**
1. Implement list/get/create/update/resolve/pin/share/whoami methods.
2. Add UUID detection helper.
3. Add resolve-then-get flow for short codes.
4. Normalize fields returned to UI layer.
5. Add fixtures or inline sample JSON from real CLI output.

**Verify:**
- Tests cover each operation mapping.

### Task 5: Implement state container

**Objective:** Keep sidebar session state in memory only.

**Files:**
- Modify: `lua/pastiche/state.lua`

**Steps:**
1. Define default state table.
2. Add getters/setters for sidebar state and inflight generations.
3. Add reset helpers for tests.

**Verify:**
- Backend/UI modules can use state without globals leaking between tests.

### Task 6: Implement sidebar UI

**Objective:** Render paginated list and selection behavior.

**Files:**
- Modify: `lua/pastiche/sidebar.lua`
- Modify: `lua/pastiche/keymaps.lua`
- Test: `spec/pastiche_sidebar_spec.lua`

**Steps:**
1. Create scratch buffer and configured split.
2. Render header/body/footer.
3. Map rows to snippet items.
4. Implement loading, empty, and error states.
5. Bind local sidebar actions.
6. Add tests for render format and row mapping.

**Verify:**
- Headless tests confirm buffer lines and row lookup.

### Task 7: Implement managed snippet buffers

**Objective:** Open snippets and new buffers with metadata attached.

**Files:**
- Modify: `lua/pastiche/buffers.lua`
- Test: `spec/pastiche_buffers_spec.lua`

**Steps:**
1. Implement existing snippet open flow.
2. Implement new scratch managed buffer flow.
3. Set buffer-local variables.
4. Derive display name.
5. Support open modes `current`, `split`, `vsplit`.

**Verify:**
- Tests confirm buffer vars and naming.

### Task 8: Implement save interception

**Objective:** Make `:w` create/update snippets remotely.

**Files:**
- Modify: `lua/pastiche/save.lua`
- Modify: `lua/pastiche/autocmds.lua`
- Test: `spec/pastiche_save_spec.lua`

**Steps:**
1. Register `BufWriteCmd` for managed buffers.
2. Gather buffer content.
3. Prompt for title when needed on first save.
4. Call backend create/update.
5. Update metadata and clear modified only on success.
6. Guard against concurrent writes.
7. Add create/update/failure tests.

**Verify:**
- Existing buffer failed save leaves modified set.
- New buffer successful first save creates id and renames buffer.

### Task 9: Implement metadata mutation commands

**Objective:** Allow title/language/color changes outside content body.

**Files:**
- Modify: `lua/pastiche/metadata.lua`
- Modify: `lua/pastiche/commands.lua`

**Steps:**
1. Implement prompt helpers.
2. Validate managed existing buffer context.
3. Call backend update.
4. Sync buffer vars and sidebar refresh.

**Verify:**
- Commands fail cleanly on unmanaged/new buffers when appropriate.

### Task 10: Implement top-level commands and keymaps

**Objective:** Expose complete user interface.

**Files:**
- Modify: `lua/pastiche/commands.lua`
- Modify: `lua/pastiche/init.lua`
- Modify: `lua/pastiche/keymaps.lua`
- Test: `spec/pastiche_commands_spec.lua`

**Steps:**
1. Register all commands.
2. Implement argument parsing.
3. Add opt-in global keymaps.
4. Ensure sidebar-local mappings exist only for sidebar buffer.
5. Add smoke tests for command existence.

**Verify:**
- `:command` output shows plugin commands in headless test.

### Task 11: Implement health check and notifications

**Objective:** Improve operability and diagnostics.

**Files:**
- Modify: `lua/pastiche/health.lua`
- Modify: `lua/pastiche/notify.lua`

**Steps:**
1. Add binary/version/auth checks.
2. Add simple notify wrapper.
3. Ensure errors are concise and actionable.

**Verify:**
- `:checkhealth pastiche` shows expected statuses.

### Task 12: Write docs

**Objective:** Produce user and architecture/security docs matching actual implementation.

**Files:**
- Modify: `README.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/SECURITY.md`

**Steps:**
1. Document install and setup.
2. Document commands and defaults.
3. Document architecture and security choices.
4. Add Mermaid diagrams to architecture doc.
5. Ensure docs match real config/commands exactly.

**Verify:**
- Manual consistency pass: commands, config keys, and module names all match code.

### Task 13: Final verification

**Objective:** Ensure plugin works end-to-end before merge.

**Files:**
- Modify as needed from findings

**Steps:**
1. Run formatter.
2. Run full test suite.
3. Run minimal manual smoke test in clean Neovim instance.
4. Verify sidebar pagination, search, open, new, save, pin, share.
5. Verify save failure semantics.
6. Verify docs accuracy.

**Verify commands:**
- formatter: `stylua plugin lua spec`
- tests: chosen headless test command
- manual: `nvim --clean -u scripts/test_minimal_init.lua`

## 13. Design decisions and tradeoffs

### CLI-only MVP
Pros:
- auth delegated to existing binary
- lower security surface
- faster MVP
Cons:
- CLI output becomes API contract
- snippet content passes through process args today

### Pure Lua runtime
Pros:
- minimal install friction
- fewer dependencies
Cons:
- more small utilities written in-house

### Content-only buffers
Pros:
- natural Vim editing
- `:w` semantics stay clean
Cons:
- metadata needs separate commands

### Async everything
Pros:
- responsive UI
- future-proof for slower networks
Cons:
- stale response and re-entry complexity

## 14. Future roadmap after MVP

Good next steps once MVP stable:
1. direct HTTP backend adapter
2. delete command with confirmation
3. Telescope picker integration
4. local cache for faster reopen
5. stdin/file-based content handoff to CLI if binary gains support
6. richer sidebar filters: pinned/public/language
7. snippet metadata popup/details pane

## 15. Acceptance criteria

MVP done when all are true:
- User can configure binary path and UI defaults in `setup()`
- User can open sidebar and paginate snippets
- User can search snippets from command prompt
- User can open snippet from sidebar or command argument
- User can create new snippet via `:PasticheNew` then `:w`
- User can update opened snippet via `:w`
- Failed update aborts write and keeps buffer modified
- User can toggle pin/share on existing snippet
- README/architecture/security docs exist and match implementation
- Tests cover config, backend, sidebar, buffer, save, command flows
