local save = require("pastiche.save")

local M = {}
local group = nil

function M.setup()
  if group then
    return
  end
  group = vim.api.nvim_create_augroup("PasticheNvim", { clear = true })
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    group = group,
    pattern = "pastiche://*",
    callback = function(args)
      save.handle_write_cmd(args)
    end,
  })
end

return M
