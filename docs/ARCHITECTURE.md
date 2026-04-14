# Pastiche Neovim Plugin Architecture

## Overview

Layers:
- commands and keymaps
- sidebar and buffer UI
- backend adapter
- async CLI runner

Goal: keep UI logic independent from CLI details so future HTTP backend can slot behind same backend contract.

Command-layer actions that only need local buffer metadata, such as copying the current snippet's short code to the `+` clipboard register, belong here too. They should not call the backend when the buffer already has the needed state.

```mermaid
flowchart TD
  U[User commands + keymaps] --> C[commands.lua]
  C --> SB[sidebar.lua]
  C --> B[buffers.lua]
  C --> M[metadata.lua]
  C --> S[state.lua]
  SB --> BK[backend.lua]
  B --> BK
  M --> BK
  SV[save.lua] --> BK
  BK --> CLI[cli.lua]
  CLI --> BIN[cli-anything-pastiche]
```

## Async flow

```mermaid
sequenceDiagram
  participant User
  participant UI
  participant Backend
  participant CLI
  participant Binary

  User->>UI: command
  UI->>Backend: operation callback
  Backend->>CLI: argv request
  CLI->>Binary: vim.system(argv)
  Binary-->>CLI: JSON
  CLI-->>Backend: normalized result
  Backend-->>UI: callback
```

Rules:
- no shell
- sidebar requests use generation id and drop stale responses
- save requests use per-buffer in-flight guard

## State model

Global state in `state.lua`:
- sidebar buffer/window ids
- query, offset, limit, total
- current page items
- row map
- generation counter

Buffer-local state in managed snippet buffers:
- snippet id
- short code
- title
- language
- color
- public/pinned flags
- mode: `new` or `existing`
- write in-flight flag

## Sidebar rendering model

Sidebar uses scratch `nofile` buffer in vertical split. Rendered sections:
- header with query, offset, limit, total, status
- body rows `title [language] [PIN] [PUB]`
- footer with row count

Cursor row maps to snippet item through `state.sidebar.row_map`.

## Save lifecycle

```mermaid
sequenceDiagram
  participant User
  participant Save
  participant Backend
  participant Buffer

  User->>Save: :w
  alt new buffer
    Save->>User: prompt title
    Save->>Backend: create_snippet
  else existing buffer
    Save->>Backend: update_snippet
  end
  alt success
    Backend-->>Save: snippet metadata
    Save->>Buffer: update buffer vars + rename
    Save-->>User: modified=false
  else failure
    Backend-->>Save: error
    Save-->>User: modified stays true
  end
```

## Extensibility path

Backend contract returns normalized shapes:
- list => `{ items, limit, offset, total }`
- snippet => normalized snippet table
- error => `{ message, stderr, code }`

Future HTTP backend can reuse commands, sidebar, buffers, metadata, and save modules without UI changes.
