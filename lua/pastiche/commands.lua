local backend = require("pastiche.backend")
local buffers = require("pastiche.buffers")
local metadata = require("pastiche.metadata")
local notify = require("pastiche.notify")
local sidebar = require("pastiche.sidebar")
local util = require("pastiche.util")

local M = {}

local deps = nil
local registered = false

local function d()
  deps = deps or {}
  deps.sidebar = deps.sidebar or sidebar
  deps.buffers = deps.buffers or buffers
  deps.metadata = deps.metadata or metadata
  deps.backend = deps.backend or backend
  deps.open_snippet = deps.open_snippet
    or function(id, mode)
      require("pastiche").open_snippet(id, mode)
    end
  deps.notify = deps.notify or function(message, level)
    notify.notify(message, level)
  end
  deps.clipboard_set = deps.clipboard_set or function(register, value)
    vim.fn.setreg(register, value)
  end
  deps.clipboard_get = deps.clipboard_get or function(register)
    return vim.fn.getreg(register)
  end
  deps.ui_input = deps.ui_input or function(opts, cb)
    vim.ui.input(opts, cb)
  end
  return deps
end

local function current_snippet_id(opts)
  opts = opts or {}
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.b[bufnr].pastiche_managed == true and vim.b[bufnr].pastiche_snippet_id then
    return vim.b[bufnr].pastiche_snippet_id
  end

  if opts.allow_sidebar ~= false and bufnr == require("pastiche.state").get().sidebar.bufnr then
    local item = d().sidebar.get_selected_item and d().sidebar.get_selected_item() or nil
    if item and item.id then
      return item.id
    end
    notify.error("No sidebar snippet selected")
    return nil
  end

  notify.error("Current buffer is not managed Pastiche snippet")
  return nil
end

local function open_identifier(identifier, mode)
  if not identifier or identifier == "" then
    if vim.api.nvim_get_current_buf() == require("pastiche.state").get().sidebar.bufnr then
      d().sidebar.open_selected(mode or "current")
      return
    end
    notify.error("Provide snippet short code or UUID")
    return
  end

  if util.is_uuid(identifier) then
    d().open_snippet(identifier, mode or "current")
    return
  end

  d().backend.resolve_short_code(identifier, function(result)
    if result.err then
      notify.error(result.err.message or "Could not resolve snippet")
      return
    end
    d().open_snippet(result.ok.id, mode or "current")
  end)
end

local function refresh_current_snippet()
  local bufnr = vim.api.nvim_get_current_buf()
  local id = vim.b[bufnr].pastiche_managed == true and vim.b[bufnr].pastiche_snippet_id or nil
  if not id then
    d().sidebar.refresh()
    return
  end
  d().backend.get_snippet(id, function(result)
    if result.err then
      notify.error(result.err.message or "Failed to refresh snippet")
      return
    end
    if vim.bo[bufnr].modified then
      notify.error("Cannot refresh modified Pastiche buffer")
      return
    end
    vim.api.nvim_buf_set_lines(
      bufnr,
      0,
      -1,
      false,
      vim.split(result.ok.content or "", "\n", { plain = true })
    )
    d().buffers.update_metadata(bufnr, result.ok)
    vim.bo[bufnr].modified = false
  end)
end

local function copy_current_short_code()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.b[bufnr].pastiche_managed ~= true or vim.b[bufnr].pastiche_mode ~= "existing" then
    d().notify("Pastiche copy requires existing managed snippet", vim.log.levels.ERROR)
    return
  end

  local short_code = vim.b[bufnr].pastiche_short_code
  if type(short_code) ~= "string" or vim.trim(short_code) == "" then
    d().notify("Current snippet has no short code yet", vim.log.levels.ERROR)
    return
  end

  local ok_set = pcall(d().clipboard_set, "+", short_code)
  local ok_get, copied = pcall(d().clipboard_get, "+")
  if not ok_set or not ok_get or copied ~= short_code then
    d().notify("Could not copy short code to clipboard register +", vim.log.levels.ERROR)
    return
  end

  d().notify("Copied Pastiche short code to clipboard: " .. short_code)
end

function M.setup()
  if registered then
    return
  end
  registered = true

  vim.api.nvim_create_user_command("PasticheSidebar", function()
    d().sidebar.open()
  end, {})

  vim.api.nvim_create_user_command("PasticheRefresh", function()
    refresh_current_snippet()
  end, {})

  vim.api.nvim_create_user_command("PasticheSearch", function()
    d().ui_input({ prompt = "Search query: " }, function(value)
      if value ~= nil then
        d().sidebar.search(value)
      end
    end)
  end, {})

  vim.api.nvim_create_user_command("PasticheNextPage", function()
    d().sidebar.next_page()
  end, {})

  vim.api.nvim_create_user_command("PastichePrevPage", function()
    d().sidebar.prev_page()
  end, {})

  vim.api.nvim_create_user_command("PasticheOpen", function(opts)
    open_identifier(opts.args, "current")
  end, { nargs = "?" })

  vim.api.nvim_create_user_command("PasticheVSplitOpen", function(opts)
    open_identifier(opts.args, "vsplit")
  end, { nargs = "?" })

  vim.api.nvim_create_user_command("PasticheSplitOpen", function(opts)
    open_identifier(opts.args, "split")
  end, { nargs = "?" })

  vim.api.nvim_create_user_command("PasticheNew", function()
    d().buffers.open_new()
  end, {})

  vim.api.nvim_create_user_command("PasticheCopyShortCode", function()
    copy_current_short_code()
  end, {})

  vim.api.nvim_create_user_command("PastichePin", function()
    local id = current_snippet_id({ allow_sidebar = true })
    if not id then
      return
    end
    d().backend.toggle_pin(id, function(result)
      if result.err then
        notify.error(result.err.message or "Pin toggle failed")
        return
      end
      local bufnr = vim.api.nvim_get_current_buf()
      if vim.b[bufnr].pastiche_managed == true then
        d().buffers.update_metadata(bufnr, result.ok)
      end
      d().sidebar.refresh()
    end)
  end, {})

  vim.api.nvim_create_user_command("PasticheShare", function()
    local id = current_snippet_id({ allow_sidebar = true })
    if not id then
      return
    end
    d().backend.toggle_share(id, function(result)
      if result.err then
        notify.error(result.err.message or "Share toggle failed")
        return
      end
      local bufnr = vim.api.nvim_get_current_buf()
      if vim.b[bufnr].pastiche_managed == true then
        d().buffers.update_metadata(bufnr, result.ok)
      end
      d().sidebar.refresh()
    end)
  end, {})

  vim.api.nvim_create_user_command("PasticheRename", function()
    d().metadata.rename_current()
  end, {})
  vim.api.nvim_create_user_command("PasticheSetLanguage", function()
    d().metadata.set_language()
  end, {})
  vim.api.nvim_create_user_command("PasticheSetColor", function()
    d().metadata.set_color()
  end, {})
  vim.api.nvim_create_user_command("PasticheWhoAmI", function()
    d().backend.whoami(function(result)
      if result.err then
        notify.error(result.err.message or "whoami failed")
        return
      end
      d().notify(result.ok.email or result.ok.name or "Authenticated")
    end)
  end, {})
end

function M._set_dependencies(mock)
  deps = mock
end

function M._reset_for_tests()
  registered = false
  deps = nil
end

return M
