local config = require("pastiche.config")

local M = {}

function M.check()
  vim.health.start("pastiche.nvim")
  if vim.fn.has("nvim-0.11") == 1 then
    vim.health.ok("Neovim version OK")
  else
    vim.health.error("Neovim 0.11+ required")
  end

  local bin = config.get().bin
  if vim.fn.executable(bin) == 1 then
    vim.health.ok("CLI executable found: " .. bin)
    local help = vim.system({ bin, "--help" }, { text = true }):wait()
    if help.code == 0 then
      vim.health.ok("CLI responds to --help")
    else
      vim.health.warn("CLI --help failed")
    end
  else
    vim.health.error("CLI executable missing: " .. bin)
  end
end

return M
