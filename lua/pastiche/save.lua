local backend = require("pastiche.backend")
local buffers = require("pastiche.buffers")
local notify = require("pastiche.notify")
local util = require("pastiche.util")

local M = {}
local valid_colors = {
  red = true,
  orange = true,
  green = true,
  blue = true,
  purple = true,
  none = true,
}

local backend_impl = backend
local input_impl = function(opts, cb)
  vim.ui.input(opts, cb)
end

local function is_managed(bufnr)
  return vim.b[bufnr].pastiche_managed == true
end

local function current_fields(bufnr)
  local color = vim.b[bufnr].pastiche_color
  if color == vim.NIL then
    color = nil
  end
  return {
    title = vim.b[bufnr].pastiche_title,
    language = vim.b[bufnr].pastiche_language,
    color = color,
    content = util.join_lines(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)),
  }
end

local function finish_success(bufnr, snippet, message)
  buffers.update_metadata(bufnr, vim.tbl_extend("force", snippet, { mode = "existing" }))
  vim.bo[bufnr].modified = false
  notify.notify(message)
end

local function finish_error(bufnr, err)
  vim.bo[bufnr].modified = true
  local message = err.message or "Pastiche save failed"
  if err.stderr and err.stderr ~= "" then
    message = string.format("%s: %s", message, err.stderr)
  end
  notify.error(message)
end

local function with_write_lock(bufnr, fn)
  if vim.b[bufnr].pastiche_write_inflight then
    notify.error("Pastiche save already in flight")
    return
  end
  vim.b[bufnr].pastiche_write_inflight = true
  fn(function()
    vim.b[bufnr].pastiche_write_inflight = false
  end)
end

function M.save_buffer(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not is_managed(bufnr) then
    vim.cmd.write({ bang = false })
    return
  end

  with_write_lock(bufnr, function(done)
    local fields = current_fields(bufnr)
    if fields.color ~= nil and not valid_colors[fields.color] then
      done()
      finish_error(bufnr, {
        message = string.format(
          "Invalid color '%s'. Use one of: red, orange, green, blue, purple, none",
          tostring(fields.color)
        ),
      })
      return
    end
    local mode = vim.b[bufnr].pastiche_mode
    local function handle(result, success_message)
      done()
      if result.err then
        finish_error(bufnr, result.err)
        return
      end
      finish_success(bufnr, result.ok, success_message)
    end

    if mode == "new" then
      if not fields.title or fields.title == "" then
        input_impl({ prompt = "Snippet title: " }, function(value)
          fields.title = util.trim(value or "")
          if fields.title == "" then
            done()
            finish_error(bufnr, { message = "Snippet title required" })
            return
          end
          backend_impl.create_snippet(fields, function(result)
            handle(result, "Created Pastiche snippet")
          end)
        end)
        return
      end

      backend_impl.create_snippet(fields, function(result)
        handle(result, "Created Pastiche snippet")
      end)
      return
    end

    backend_impl.update_snippet(vim.b[bufnr].pastiche_snippet_id, fields, function(result)
      handle(result, "Updated Pastiche snippet")
    end)
  end)
end

function M.handle_write_cmd(args)
  M.save_buffer(args.buf)
end

function M._set_backend(mock)
  backend_impl = mock
end

function M._set_input(fn)
  input_impl = fn
end

return M
