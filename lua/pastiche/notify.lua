local config = require("pastiche.config")

local M = {}
local notify_impl = function(message, level, opts)
  vim.notify(message, level, opts)
end

function M.notify(message, level, opts)
  if not config.get().notifications then
    return
  end
  notify_impl(message, level or vim.log.levels.INFO, opts or { title = "pastiche.nvim" })
end

function M.error(message)
  M.notify(message, vim.log.levels.ERROR)
end

function M._set_notify(fn)
  notify_impl = fn
end

return M
