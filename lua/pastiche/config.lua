local util = require("pastiche.util")

local M = {}

local defaults = {
  bin = "cli-anything-pastiche",
  url = nil,
  api_key = nil,
  default_language = "markdown",
  open_mode = "vsplit",
  keymaps = {
    enabled = false,
  },
  sidebar = {
    width = 42,
    limit = 50,
    pinned = nil,
  },
  notifications = true,
}

local current = vim.deepcopy(defaults)

local function validate_string(name, value, allow_nil)
  if value == nil and allow_nil then
    return
  end
  assert(type(value) == "string", string.format("pastiche config %s must be string", name))
end

local function validate_boolean(name, value)
  assert(type(value) == "boolean", string.format("pastiche config %s must be boolean", name))
end

local function validate()
  validate_string("bin", current.bin, false)
  validate_string("url", current.url, true)
  validate_string("api_key", current.api_key, true)
  validate_string("default_language", current.default_language, false)
  assert(
    vim.tbl_contains({ "vsplit", "split", "current" }, current.open_mode),
    "pastiche config open_mode must be one of: vsplit, split, current"
  )
  validate_boolean("keymaps.enabled", current.keymaps.enabled)
  assert(
    util.is_positive_integer(current.sidebar.width),
    "pastiche config sidebar.width must be positive integer"
  )
  assert(
    util.is_positive_integer(current.sidebar.limit),
    "pastiche config sidebar.limit must be positive integer"
  )
  assert(
    current.sidebar.pinned == nil or type(current.sidebar.pinned) == "boolean",
    "pastiche config sidebar.pinned must be boolean or nil"
  )
  validate_boolean("notifications", current.notifications)
end

function M.setup(opts)
  current = util.tbl_deep_extend(vim.deepcopy(defaults), opts or {})
  validate()
  return current
end

function M.get()
  return current
end

function M.defaults()
  return vim.deepcopy(defaults)
end

function M.reset_for_tests()
  current = vim.deepcopy(defaults)
end

return M
