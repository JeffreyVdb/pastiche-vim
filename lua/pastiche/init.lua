local autocmds = require("pastiche.autocmds")
local backend = require("pastiche.backend")
local buffers = require("pastiche.buffers")
local commands = require("pastiche.commands")
local config = require("pastiche.config")
local keymaps = require("pastiche.keymaps")
local notify = require("pastiche.notify")
local sidebar = require("pastiche.sidebar")

local M = {}

function M.setup(opts)
  local cfg = config.setup(opts or {})
  commands.setup()
  autocmds.setup()
  if cfg.keymaps.enabled then
    keymaps.setup_global_keymaps()
  end
  return cfg
end

function M.open_sidebar()
  sidebar.open()
end

function M.open_snippet(identifier, mode)
  local callback = function(result)
    if result.err then
      notify.error(result.err.message or "Failed to open snippet")
      return
    end
    buffers.open_existing(result.ok, mode)
  end
  if require("pastiche.util").is_uuid(identifier) then
    backend.get_snippet(identifier, callback)
  else
    backend.resolve_short_code(identifier, callback)
  end
end

function M.new_snippet()
  return buffers.open_new()
end

return M
