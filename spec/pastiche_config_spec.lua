return {
  {
    name = "config validates defaults and rejects invalid values",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      local defaults = config.setup({})
      assert(defaults.bin == "cli-anything-pastiche")
      assert(defaults.open_mode == "vsplit")
      assert(defaults.sidebar.width == 42)
      assert(defaults.sidebar.limit == 50)

      local ok_open, err_open = pcall(config.setup, { open_mode = "bad" })
      assert(not ok_open)
      assert(tostring(err_open):match("open_mode"))

      local ok_bin, err_bin = pcall(config.setup, { bin = 42 })
      assert(not ok_bin)
      assert(tostring(err_bin):match("bin"))
    end,
  },
}
