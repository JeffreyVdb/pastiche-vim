return {
  {
    name = "health check handles missing binary without crashing",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      config.setup({ bin = "definitely-missing-pastiche-bin" })

      local health = require("pastiche.health")
      local events = {}
      local original_health = vim.health
      local original_system = vim.system
      vim.health = {
        start = function(message)
          events[#events + 1] = "start:" .. message
        end,
        ok = function(message)
          events[#events + 1] = "ok:" .. message
        end,
        error = function(message)
          events[#events + 1] = "error:" .. message
        end,
        warn = function(message)
          events[#events + 1] = "warn:" .. message
        end,
      }
      vim.system = function(argv, opts)
        events[#events + 1] = "system:" .. table.concat(argv, " ")
        return {
          wait = function()
            return { code = 0 }
          end,
        }
      end

      local ok, err = pcall(health.check)
      vim.health = original_health
      vim.system = original_system

      assert(ok, err)
      assert(
        vim.tbl_contains(events, "error:CLI executable missing: definitely-missing-pastiche-bin")
      )
      assert(not vim.tbl_contains(events, "system:definitely-missing-pastiche-bin --help"))
    end,
  },
}
