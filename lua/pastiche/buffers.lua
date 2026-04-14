local config = require("pastiche.config")
local util = require("pastiche.util")

local M = {}

local function ensure_window(mode)
  local selected = mode or config.get().open_mode
  if selected == "split" then
    vim.cmd("split")
  elseif selected == "vsplit" then
    vim.cmd("vsplit")
  end
end

local function find_existing_buffer(predicate)
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(bufnr) and predicate(bufnr) then
      return bufnr
    end
  end
  return nil
end

local function focus_buffer(bufnr, mode)
  ensure_window(mode)
  vim.api.nvim_set_current_buf(bufnr)
  return bufnr
end

local function normalize_value(value)
  if value == vim.NIL then
    return nil
  end
  return value
end

local function derive_filetype(bufnr, language)
  if type(language) ~= "string" then
    return "text"
  end

  local trimmed = vim.trim(language)
  if trimmed == "" then
    return "text"
  end

  local candidates = { trimmed }
  local first_token = trimmed:match("^([^%s]+)")
  if first_token and first_token ~= trimmed then
    candidates[#candidates + 1] = first_token
  end
  candidates[#candidates + 1] = "text"

  for _, candidate in ipairs(candidates) do
    local ok = pcall(function()
      vim.bo[bufnr].filetype = candidate
    end)
    if ok then
      return candidate
    end
  end

  return "text"
end

local function set_buffer_metadata(bufnr, snippet)
  local short_code = normalize_value(snippet.short_code)
  local title = normalize_value(snippet.title)
  local language = normalize_value(snippet.language)
  local color = normalize_value(snippet.color)

  vim.b[bufnr].pastiche_managed = true
  vim.b[bufnr].pastiche_snippet_id = normalize_value(snippet.id)
  vim.b[bufnr].pastiche_short_code = short_code
  vim.b[bufnr].pastiche_title = title
  vim.b[bufnr].pastiche_language = language
  vim.b[bufnr].pastiche_color = color
  vim.b[bufnr].pastiche_is_public = snippet.is_public == true
  vim.b[bufnr].pastiche_is_pinned = snippet.is_pinned == true
  vim.b[bufnr].pastiche_mode = snippet.mode or "existing"
  vim.bo[bufnr].filetype = derive_filetype(bufnr, language)
end

function M.rename_buffer(bufnr)
  local mode = vim.b[bufnr].pastiche_mode
  if mode == "new" then
    vim.api.nvim_buf_set_name(bufnr, "pastiche://new")
    return
  end
  local short_code = vim.b[bufnr].pastiche_short_code or vim.b[bufnr].pastiche_snippet_id or "snippet"
  local slug = util.slugify(vim.b[bufnr].pastiche_title or "snippet")
  vim.api.nvim_buf_set_name(bufnr, string.format("pastiche://%s-%s", short_code, slug))
end

function M.open_new()
  local existing = find_existing_buffer(function(bufnr)
    return vim.b[bufnr].pastiche_managed == true and vim.b[bufnr].pastiche_mode == "new"
  end)
  if existing then
    return focus_buffer(existing, "current")
  end

  ensure_window("current")
  local bufnr = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(bufnr)
  vim.bo[bufnr].buftype = ""
  vim.bo[bufnr].bufhidden = "hide"
  vim.bo[bufnr].swapfile = false
  set_buffer_metadata(bufnr, {
    id = nil,
    short_code = nil,
    title = nil,
    language = config.get().default_language,
    color = nil,
    is_public = false,
    is_pinned = false,
    mode = "new",
  })
  M.rename_buffer(bufnr)
  return bufnr
end

function M.open_existing(snippet, mode)
  local existing = find_existing_buffer(function(bufnr)
    return vim.b[bufnr].pastiche_managed == true and vim.b[bufnr].pastiche_snippet_id == snippet.id
  end)
  if existing then
    focus_buffer(existing, mode)
    if vim.bo[existing].modified then
      return existing
    end
    vim.api.nvim_buf_set_lines(existing, 0, -1, false, vim.split(snippet.content or "", "\n", { plain = true }))
    set_buffer_metadata(existing, vim.tbl_extend("force", snippet, { mode = "existing" }))
    M.rename_buffer(existing)
    vim.bo[existing].modified = false
    return existing
  end

  ensure_window(mode)
  local bufnr = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(bufnr)
  vim.bo[bufnr].buftype = ""
  vim.bo[bufnr].bufhidden = "hide"
  vim.bo[bufnr].swapfile = false
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.split(snippet.content or "", "\n", { plain = true }))
  set_buffer_metadata(bufnr, vim.tbl_extend("force", snippet, { mode = "existing" }))
  M.rename_buffer(bufnr)
  vim.bo[bufnr].modified = false
  return bufnr
end

function M.update_metadata(bufnr, snippet)
  set_buffer_metadata(
    bufnr,
    vim.tbl_extend("force", {
      id = vim.b[bufnr].pastiche_snippet_id,
      short_code = vim.b[bufnr].pastiche_short_code,
      title = vim.b[bufnr].pastiche_title,
      language = vim.b[bufnr].pastiche_language,
      color = vim.b[bufnr].pastiche_color,
      is_public = vim.b[bufnr].pastiche_is_public,
      is_pinned = vim.b[bufnr].pastiche_is_pinned,
      mode = vim.b[bufnr].pastiche_mode,
    }, snippet or {})
  )
  M.rename_buffer(bufnr)
end

return M
