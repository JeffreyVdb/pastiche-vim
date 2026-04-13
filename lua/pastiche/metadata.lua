local backend = require("pastiche.backend")
local buffers = require("pastiche.buffers")
local notify = require("pastiche.notify")

local M = {}

local function ensure_existing()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.b[bufnr].pastiche_managed ~= true or vim.b[bufnr].pastiche_mode ~= "existing" then
    notify.error("Pastiche metadata command requires existing managed snippet")
    return nil
  end
  return bufnr
end

local function prompt_and_update(field, prompt)
  local bufnr = ensure_existing()
  if not bufnr then
    return
  end
  vim.ui.input({ prompt = prompt, default = vim.b[bufnr]["pastiche_" .. field] }, function(value)
    if value == nil or value == "" then
      return
    end
    backend.update_snippet(vim.b[bufnr].pastiche_snippet_id, {
      title = field == "title" and value or vim.b[bufnr].pastiche_title,
      language = field == "language" and value or vim.b[bufnr].pastiche_language,
      color = field == "color" and value or vim.b[bufnr].pastiche_color,
      content = table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), "\n"),
    }, function(result)
      if result.err then
        notify.error(result.err.message or "Pastiche metadata update failed")
        return
      end
      buffers.update_metadata(bufnr, result.ok)
      notify.notify("Updated snippet metadata")
    end)
  end)
end

function M.rename_current()
  prompt_and_update("title", "New title: ")
end

function M.set_language()
  prompt_and_update("language", "Language: ")
end

function M.set_color()
  prompt_and_update("color", "Color: ")
end

return M
