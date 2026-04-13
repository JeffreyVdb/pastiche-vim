local config = require("pastiche.config")

local M = {}

local function defaults()
  return {
    sidebar = {
      bufnr = nil,
      winid = nil,
      query = nil,
      offset = 0,
      limit = config.get().sidebar.limit,
      total = 0,
      items = {},
      row_map = {},
      loading = false,
      error = nil,
      generation = 0,
    },
  }
end

local current = defaults()

function M.get()
  return current
end

function M.update_sidebar(partial)
  current.sidebar = vim.tbl_extend("force", current.sidebar, partial or {})
  return current.sidebar
end

function M.next_generation()
  current.sidebar.generation = current.sidebar.generation + 1
  return current.sidebar.generation
end

function M.reset()
  current = defaults()
end

return M
