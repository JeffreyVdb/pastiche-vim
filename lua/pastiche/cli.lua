local config = require("pastiche.config")
local util = require("pastiche.util")

local M = {}

local system_impl = function(argv, opts, on_exit)
  return vim.system(argv, opts, vim.schedule_wrap(on_exit))
end

local function global_flags()
  local cfg = config.get()
  local flags = { "--json" }
  if cfg.url then
    flags[#flags + 1] = "--url"
    flags[#flags + 1] = cfg.url
  end
  if cfg.api_key then
    flags[#flags + 1] = "--api-key"
    flags[#flags + 1] = cfg.api_key
  end
  return flags
end

function M.build_argv(args)
  local argv = { config.get().bin }
  vim.list_extend(argv, global_flags())
  vim.list_extend(argv, args or {})
  return argv
end

function M.run(args, opts, cb)
  local argv = M.build_argv(args)
  local resolved_opts = vim.tbl_extend("force", { text = true }, opts or {})
  local started, start_err = pcall(system_impl, argv, resolved_opts, function(result)
    if result.code ~= 0 then
      cb({
        err = {
          message = string.format("CLI exited with code %d", result.code),
          code = result.code,
          stderr = util.trim(result.stderr or ""),
          stdout = util.trim(result.stdout or ""),
        },
      })
      return
    end

    local decoded_ok, decoded = pcall(vim.json.decode, result.stdout or "")
    if not decoded_ok then
      cb({
        err = {
          message = "Failed to decode CLI JSON output",
          code = result.code,
          stderr = util.trim(result.stderr or ""),
          stdout = util.trim(result.stdout or ""),
        },
      })
      return
    end

    cb({ ok = decoded })
  end)
  if not started then
    cb({
      err = {
        message = "Failed to start CLI process",
        stderr = tostring(start_err),
        stdout = "",
        code = -1,
      },
    })
  end
end

function M._set_system(fn)
  system_impl = fn
end

return M
