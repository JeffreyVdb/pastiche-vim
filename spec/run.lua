local files = {
  "spec/pastiche_config_spec.lua",
  "spec/pastiche_cli_spec.lua",
  "spec/pastiche_backend_spec.lua",
  "spec/pastiche_sidebar_spec.lua",
  "spec/pastiche_buffers_spec.lua",
  "spec/pastiche_save_spec.lua",
  "spec/pastiche_commands_spec.lua",
  "spec/pastiche_health_spec.lua",
}

local failures = {}
local passes = 0

local function reset_modules()
  local prefix = "^pastiche"
  for name, _ in pairs(package.loaded) do
    if name:match(prefix) then
      package.loaded[name] = nil
    end
  end
end

for _, file in ipairs(files) do
  reset_modules()
  local tests = assert(dofile(vim.fn.getcwd() .. "/" .. file), "spec must return table")
  for _, test in ipairs(tests) do
    pcall(vim.cmd, "%bwipeout!")
    local ok, err = pcall(test.run)
    if ok then
      passes = passes + 1
    else
      failures[#failures + 1] = string.format("%s :: %s\n%s", file, test.name, err)
    end
  end
end

if #failures > 0 then
  io.stderr:write(table.concat(failures, "\n\n") .. "\n")
  io.stderr:write(string.format("\n%d passed, %d failed\n", passes, #failures))
  vim.cmd("cquit 1")
else
  print(string.format("%d passed, 0 failed", passes))
  vim.cmd("qa!")
end
