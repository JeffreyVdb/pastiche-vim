local cli = require("pastiche.cli")
local util = require("pastiche.util")

local M = {}
local runner = function(argv, opts, cb)
  cli.run(argv, opts, cb)
end
local valid_colors = {
  red = true,
  orange = true,
  green = true,
  blue = true,
  purple = true,
  none = true,
}

local function normalize_snippet(data)
  local snippet = data and (data.snippet or data.item or data) or {}
  local color = snippet.color
  if color == vim.NIL then
    color = nil
  end
  return {
    id = snippet.id,
    short_code = snippet.short_code or snippet.shortCode,
    title = snippet.title or "Untitled",
    language = snippet.language,
    color = color,
    content = snippet.content or "",
    is_public = snippet.is_public == true or snippet.public == true,
    is_pinned = snippet.is_pinned == true or snippet.pinned == true,
  }
end

local function passthrough(cb, mapper)
  return function(result)
    if result.err then
      cb(result)
      return
    end
    cb({ ok = mapper(result.ok) })
  end
end

local function validate_color(color)
  if color == nil then
    return nil
  end
  if valid_colors[color] then
    return nil
  end
  return {
    err = {
      message = string.format(
        "Invalid color '%s'. Use one of: red, orange, green, blue, purple, none",
        tostring(color)
      ),
      code = 2,
    },
  }
end

function M.list_snippets(params, cb)
  local argv = {
    "snippets",
    "list",
    "--limit",
    tostring(params.limit),
    "--offset",
    tostring(params.offset or 0),
  }
  if params.query and params.query ~= "" then
    vim.list_extend(argv, { "--query", params.query })
  end
  if params.pinned ~= nil then
    vim.list_extend(argv, { "--pinned", params.pinned and "true" or "false" })
  end
  runner(
    argv,
    {},
    passthrough(cb, function(payload)
      local items = {}
      for _, item in ipairs(payload.items or {}) do
        items[#items + 1] = normalize_snippet(item)
      end
      return {
        items = items,
        limit = payload.limit or params.limit,
        offset = payload.offset or params.offset or 0,
        total = payload.total or #items,
      }
    end)
  )
end

function M.get_snippet(id, cb)
  runner({ "snippets", "get", id }, {}, passthrough(cb, normalize_snippet))
end

function M.resolve_short_code(code, cb)
  if util.is_uuid(code) then
    M.get_snippet(code, cb)
    return
  end

  runner({ "snippets", "short", code }, {}, function(result)
    if result.err then
      cb({
        err = {
          message = string.format("Could not resolve snippet code: %s", code),
          stderr = result.err.stderr,
          code = result.err.code,
        },
      })
      return
    end
    local snippet = normalize_snippet(result.ok)
    local id = snippet.id or (result.ok.snippet and result.ok.snippet.id)
    if not id then
      cb({ err = { message = string.format("Could not resolve snippet code: %s", code) } })
      return
    end
    M.get_snippet(id, cb)
  end)
end
function M.create_snippet(fields, cb)
  local argv = {
    "snippets",
    "create",
    "--title",
    fields.title,
    "--language",
    fields.language,
    "--content",
    fields.content,
  }
  if fields.color ~= nil and fields.color ~= "" then
    vim.list_extend(argv, { "--color", fields.color })
  end
  runner(argv, {}, passthrough(cb, normalize_snippet))
end

function M.update_snippet(id, fields, cb)
  local color_error = validate_color(fields.color)
  if color_error then
    cb(color_error)
    return
  end
  local argv = { "snippets", "update", id, "--content", fields.content or "" }
  if fields.title then
    vim.list_extend(argv, { "--title", fields.title })
  end
  if fields.language then
    vim.list_extend(argv, { "--language", fields.language })
  end
  if fields.color ~= nil then
    vim.list_extend(argv, { "--color", fields.color })
  end
  runner(argv, {}, passthrough(cb, normalize_snippet))
end

function M.toggle_pin(id, cb)
  runner({ "snippets", "pin", id }, {}, passthrough(cb, normalize_snippet))
end

function M.toggle_share(id, cb)
  runner({ "snippets", "share", id }, {}, passthrough(cb, normalize_snippet))
end

function M.whoami(cb)
  runner(
    { "whoami" },
    {},
    passthrough(cb, function(payload)
      local user = payload.user or payload
      return { id = user.id, email = user.email, name = user.name }
    end)
  )
end

function M._set_cli_runner(fn)
  runner = fn
end

return M
