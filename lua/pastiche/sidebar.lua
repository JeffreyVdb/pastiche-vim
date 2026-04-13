local backend = require("pastiche.backend")
local config = require("pastiche.config")
local keymaps = require("pastiche.keymaps")
local state = require("pastiche.state")
local notify = require("pastiche.notify")

local M = {}
local backend_impl = backend

local function ensure_sidebar_window()
  local current = state.get().sidebar
  if current.bufnr and vim.api.nvim_buf_is_valid(current.bufnr) then
    if current.winid and vim.api.nvim_win_is_valid(current.winid) then
      vim.api.nvim_set_current_win(current.winid)
      return current.bufnr, current.winid
    end
  end

  vim.cmd("vsplit")
  local winid = vim.api.nvim_get_current_win()
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(winid, bufnr)
  vim.api.nvim_win_set_width(winid, config.get().sidebar.width)
  vim.bo[bufnr].buftype = "nofile"
  vim.bo[bufnr].bufhidden = "hide"
  vim.bo[bufnr].modifiable = false
  vim.bo[bufnr].swapfile = false
  vim.bo[bufnr].filetype = "pastiche-sidebar"
  keymaps.apply_sidebar_keymaps(bufnr)
  state.update_sidebar({ bufnr = bufnr, winid = winid })
  return bufnr, winid
end

local function render()
  local sidebar_state = state.get().sidebar
  local bufnr = sidebar_state.bufnr
  if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then
    return
  end

  local lines = {
    string.format(
      "query:%s offset:%d limit:%d total:%d state:%s",
      sidebar_state.query or "",
      sidebar_state.offset or 0,
      sidebar_state.limit or 0,
      sidebar_state.total or 0,
      sidebar_state.loading and "loading" or (sidebar_state.error and "error" or "ready")
    ),
    string.rep("-", 40),
  }

  local row_map = {}
  if sidebar_state.error then
    lines[#lines + 1] = "Error: " .. sidebar_state.error
  elseif sidebar_state.loading then
    lines[#lines + 1] = "Loading..."
  elseif #sidebar_state.items == 0 then
    lines[#lines + 1] = "No snippets"
  else
    for _, item in ipairs(sidebar_state.items) do
      local line = string.format(
        "%s [%s]%s%s",
        item.title or "Untitled",
        item.language or "text",
        item.is_pinned and " [PIN]" or "",
        item.is_public and " [PUB]" or ""
      )
      lines[#lines + 1] = line
      row_map[#lines] = item
    end
  end

  lines[#lines + 1] = string.rep("-", 40)
  lines[#lines + 1] = string.format("rows:%d", #sidebar_state.items)

  vim.bo[bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false
  state.update_sidebar({ row_map = row_map })
  if row_map[3] and sidebar_state.winid and vim.api.nvim_win_is_valid(sidebar_state.winid) then
    vim.api.nvim_win_set_cursor(sidebar_state.winid, { 3, 0 })
  end
end

local function request_list()
  local sidebar_state = state.get().sidebar
  local generation = state.next_generation()
  state.update_sidebar({ loading = true, error = nil })
  render()
  backend_impl.list_snippets({
    query = sidebar_state.query,
    offset = sidebar_state.offset,
    limit = sidebar_state.limit,
    pinned = config.get().sidebar.pinned,
  }, function(result)
    if generation ~= state.get().sidebar.generation then
      return
    end
    if result.err then
      state.update_sidebar({ loading = false, error = result.err.message or "list failed" })
      render()
      notify.error(result.err.message or "Failed to load snippets")
      return
    end
    state.update_sidebar({
      loading = false,
      error = nil,
      items = result.ok.items,
      total = result.ok.total,
      limit = result.ok.limit,
      offset = result.ok.offset,
    })
    render()
  end)
end

function M.open()
  ensure_sidebar_window()
  state.update_sidebar({ limit = config.get().sidebar.limit })
  request_list()
end

function M.refresh()
  ensure_sidebar_window()
  request_list()
end

function M.search(query)
  ensure_sidebar_window()
  state.update_sidebar({ query = query, offset = 0 })
  request_list()
end

function M.next_page()
  state.update_sidebar({ offset = state.get().sidebar.offset + state.get().sidebar.limit })
  request_list()
end

function M.prev_page()
  state.update_sidebar({
    offset = math.max(0, state.get().sidebar.offset - state.get().sidebar.limit),
  })
  request_list()
end

function M.get_selected_item()
  local bufnr = vim.api.nvim_get_current_buf()
  local sidebar_state = state.get().sidebar
  if bufnr ~= sidebar_state.bufnr then
    return nil
  end
  return sidebar_state.row_map[vim.api.nvim_win_get_cursor(0)[1]]
end

function M.open_selected(mode)
  local item = M.get_selected_item()
  if not item then
    notify.error("No sidebar snippet selected")
    return
  end
  require("pastiche").open_snippet(item.short_code or item.id, mode)
end

function M._set_backend(mock)
  backend_impl = mock
end

return M
