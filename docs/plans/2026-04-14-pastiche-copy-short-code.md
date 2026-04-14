# Pastiche Copy Short Code Implementation Plan

> **For Hermes:** Use subagent-driven-development skill to implement this plan task-by-task.

**Goal:** Add a command that copies the current snippet's Pastiche short code from an opened managed snippet buffer into Neovim's `+` clipboard register.

**Architecture:** Keep feature inside existing command-layer and buffer-metadata architecture. Do not call backend or CLI at copy time. Reuse buffer-local `pastiche_short_code` metadata already attached when snippets are opened or saved. Command validates context, validates clipboard availability, writes register, and emits success/error notification.

**Tech Stack:** Neovim 0.11+, Lua, existing `commands.lua`, `buffers.lua`, `notify.lua`, command-spec test harness.

---

## 1. Resolved product decisions

From user grilling:
- UX surface: command only
- Command name: `:PasticheCopyShortCode`
- Payload: short code only, not full URL
- Clipboard target: controlling device clipboard via Neovim `+` register
- Failure mode: if `+` clipboard path unavailable, fail clearly; do not silently pretend success

## 2. Current code facts

Verified with toktoken full reindex and source inspection:
- Buffer metadata already stores short code in `vim.b[bufnr].pastiche_short_code` via `lua/pastiche/buffers.lua`
- Existing snippet commands live in `lua/pastiche/commands.lua`
- Notifications already centralized in `lua/pastiche/notify.lua`
- README command list lives in `README.md`
- Command coverage lives in `spec/pastiche_commands_spec.lua`
- No clipboard/copy feature exists yet
- Opt-in keymaps exist, but user explicitly wants no new default keymap

Implication:
- This feature should stay local to Neovim state. No backend changes. No CLI changes. No config changes.

## 3. Desired user-facing behavior

### Happy path
When user is focused on an existing managed Pastiche snippet buffer:
- `:PasticheCopyShortCode`
- plugin reads `vim.b[current_buf].pastiche_short_code`
- plugin writes that value to `+` register
- plugin shows notification like `Copied Pastiche short code to clipboard: 6l`

### Error paths
Command must error clearly when:
- current buffer is not a managed Pastiche snippet buffer
- current buffer is managed but represents `new` unsaved snippet with no short code yet
- buffer metadata is inconsistent and `pastiche_short_code` is missing/empty
- clipboard provider for `+` register is unavailable or write fails

### Explicit non-goals
- no full short URL generation
- no new config like `public_base_url`
- no backend/CLI lookup at copy time
- no sidebar-selection copy behavior in this feature
- no default keymap

## 4. Design approach

### Why command-layer only
Best fit because:
- command already owns user-triggered actions
- metadata already exists in buffer state
- no new module boundary needed for one small feature
- tests already stub command dependencies cleanly

### Clipboard contract
Use Neovim clipboard path for register `+`.

Recommended implementation shape:
1. detect current buffer context
2. require `pastiche_managed == true`
3. require `pastiche_mode == "existing"`
4. require non-empty `pastiche_short_code`
5. attempt `vim.fn.setreg("+", short_code)` or equivalent wrapper
6. verify write succeeded by reading `vim.fn.getreg("+")`
7. notify success if match, else error

Reason for read-back verification:
- user explicitly wants controlling-device clipboard semantics
- clipboard providers under SSH/tmux can fail or no-op depending on environment
- read-back gives a better signal than assuming success

Note: Neovim `+` register success still depends on environment setup outside plugin scope (`clipboard` provider, tmux bridge, OSC52, etc.). Plugin should surface this dependency in docs and errors.

## 5. Files to change

### Modify
- `lua/pastiche/commands.lua`
- `spec/pastiche_commands_spec.lua`
- `README.md`
- `docs/ARCHITECTURE.md`

### Optional doc tweak if implementation introduces security wording
- `docs/SECURITY.md`

Current expectation: `SECURITY.md` likely needs no change because feature copies already-local metadata and adds no new network or secret-handling path.

## 6. Implementation tasks

### Task 1: Add failing command-spec coverage for copy short code

**Objective:** Lock behavior before editing runtime code.

**Files:**
- Modify: `spec/pastiche_commands_spec.lua`

**Steps:**
1. Extend command registration expectation list with `PasticheCopyShortCode`.
2. Add command execution in same integrated command test or add a new focused test block.
3. Cover success path:
   - current buffer managed
   - mode `existing`
   - `pastiche_short_code = "abc123"`
   - stub clipboard write/read
   - assert success notification fired
4. Cover failure path for unmanaged buffer.
5. Cover failure path for managed `new` buffer or missing short code.
6. Cover failure path for clipboard write/read mismatch or thrown error.

**Implementation note:**
- Prefer dependency injection or temporary stubbing around `vim.fn.setreg` / `vim.fn.getreg` inside test scope.
- Keep assertions exact on user-visible messages.

**Run:**
- `nvim --headless -u NONE -c "luafile scripts/test_minimal_init.lua" -c "luafile spec/run.lua"`

**Expected before implementation:**
- FAIL because command does not exist yet.

### Task 2: Implement command logic in `commands.lua`

**Objective:** Add user command with robust validation and clipboard handling.

**Files:**
- Modify: `lua/pastiche/commands.lua`

**Implementation shape:**
- Add local helper near other command helpers, e.g. `copy_current_short_code()`
- Logic:
  1. `bufnr = vim.api.nvim_get_current_buf()`
  2. reject unless `vim.b[bufnr].pastiche_managed == true`
  3. reject unless `vim.b[bufnr].pastiche_mode == "existing"`
  4. load `short_code = vim.b[bufnr].pastiche_short_code`
  5. reject if not non-empty string
  6. call clipboard write inside `pcall`
  7. read back `+` register inside `pcall`
  8. if read-back mismatch, notify error
  9. on success, notify success
- Register `:PasticheCopyShortCode` in `M.setup()`

**Error message guidance:**
Use explicit messages. Suggested strings:
- `Pastiche copy requires existing managed snippet`
- `Current snippet has no short code yet`
- `Could not copy short code to clipboard register +`

**Success message guidance:**
- `Copied Pastiche short code to clipboard: <code>`

**Do not:**
- call backend
- support sidebar selection here
- write unnamed register
- add config knobs

### Task 3: Harden tests around exact clipboard semantics

**Objective:** Make future regressions obvious.

**Files:**
- Modify: `spec/pastiche_commands_spec.lua`

**Checks to add:**
- command writes `+` register, not another register
- command does not invoke backend or sidebar dependencies
- success path leaves existing behavior untouched for all other commands
- failure path does not emit success notification

**Expected after implementation:**
- command test passes
- existing command tests still pass

### Task 4: Update user docs

**Objective:** Document new command and environment expectation.

**Files:**
- Modify: `README.md`
- Modify: `docs/ARCHITECTURE.md`

**README changes:**
- Add `:PasticheCopyShortCode` to command list
- Add short note near commands or usage section:
  - works for opened existing managed snippets
  - copies snippet short code only
  - uses Neovim `+` clipboard register
  - requires clipboard provider/tmux setup if user wants local workstation clipboard over SSH

**ARCHITECTURE changes:**
- add command to commands/keymaps layer description
- mention command reads local buffer metadata only, no backend roundtrip
- optional sequence diagram snippet update if useful

### Task 5: Final verification

**Objective:** Prove feature works and docs match code.

**Files:**
- none beyond above edits

**Run:**
1. `nvim --headless -u NONE -c "luafile scripts/test_minimal_init.lua" -c "luafile spec/run.lua"`
2. manual smoke test in real Neovim + tmux session:
   - open existing snippet
   - run `:PasticheCopyShortCode`
   - paste on controlling machine
3. negative smoke tests:
   - run command in normal non-Pastiche buffer
   - run command in unsaved `:PasticheNew` buffer

**Expected:**
- spec suite passes
- success notification appears in valid context
- invalid contexts fail clearly
- pasted value equals snippet short code exactly

## 7. Suggested code sketch

Not full implementation. Enough to anchor plan.

```lua
local function copy_current_short_code()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.b[bufnr].pastiche_managed ~= true or vim.b[bufnr].pastiche_mode ~= "existing" then
    notify.error("Pastiche copy requires existing managed snippet")
    return
  end

  local short_code = vim.b[bufnr].pastiche_short_code
  if type(short_code) ~= "string" or vim.trim(short_code) == "" then
    notify.error("Current snippet has no short code yet")
    return
  end

  local ok_set = pcall(vim.fn.setreg, "+", short_code)
  local ok_get, copied = pcall(vim.fn.getreg, "+")
  if not ok_set or not ok_get or copied ~= short_code then
    notify.error("Could not copy short code to clipboard register +")
    return
  end

  d().notify("Copied Pastiche short code to clipboard: " .. short_code)
end
```

If testability gets awkward, move clipboard write/read behind tiny local wrappers in `commands.lua` and inject them through `_set_dependencies()` for specs. Do not create a new standalone module unless implementation genuinely needs reuse.

## 8. Architecture note

```mermaid
sequenceDiagram
  participant User
  participant Command as commands.lua
  participant Buffer as managed buffer metadata
  participant Clipboard as Neovim + register

  User->>Command: :PasticheCopyShortCode
  Command->>Buffer: read pastiche_mode + pastiche_short_code
  alt valid existing snippet
    Command->>Clipboard: setreg('+', short_code)
    Command->>Clipboard: getreg('+')
    alt clipboard verified
      Command-->>User: success notification
    else clipboard failed
      Command-->>User: error notification
    end
  else invalid context
    Command-->>User: error notification
  end
```

## 9. Risks and tradeoffs

### Risk: clipboard behavior differs across SSH/tmux setups
Reality:
- plugin can only target Neovim clipboard provider
- it cannot guarantee local OS clipboard without environment support

Mitigation:
- verify with read-back
- document requirement clearly
- error loudly when clipboard path unavailable

### Tradeoff: command limited to opened existing snippet buffers
Pros:
- simple mental model
- no sidebar coupling
- no backend dependency

Cons:
- cannot copy from sidebar without opening snippet first

This is acceptable for current scope.

### Tradeoff: no unnamed-register fallback
Pros:
- matches user intent exactly
- avoids false sense that local clipboard worked

Cons:
- more failures on minimal terminals

Accepted by explicit user choice.

## 10. Acceptance criteria

Feature is done when all are true:
- `:PasticheCopyShortCode` exists
- command works in existing managed snippet buffers
- command copies short code only
- command targets `+` register only
- command fails clearly for unmanaged/new buffers or clipboard failure
- command does not perform backend/CLI calls
- specs pass
- README and architecture docs mention feature

## 11. Out-of-scope follow-ups

Possible later work, not part of this plan:
- sidebar action to copy selected row short code
- configurable keymap
- full shortlink copy with explicit `public_base_url`
- OSC52-specific fallback or richer clipboard diagnostics
