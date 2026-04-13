return {
  {
    name = "cli builds argv, decodes json, and returns structured errors",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      config.setup({ bin = "pastiche-bin", url = "https://example.test", api_key = "secret" })

      local cli = require("pastiche.cli")
      local captured = {}
      cli._set_system(function(argv, opts, on_exit)
        captured.argv = argv
        captured.opts = opts
        on_exit({ code = 0, signal = 0, stdout = "{\"ok\":true}", stderr = "" })
      end)

      local success
      cli.run({ "whoami" }, {}, function(result)
        success = result
      end)

      assert(success.ok.ok == true)
      assert(captured.argv[1] == "pastiche-bin")
      assert(captured.argv[2] == "--json")
      assert(vim.deep_equal(captured.argv, {
        "pastiche-bin",
        "--json",
        "--url",
        "https://example.test",
        "--api-key",
        "secret",
        "whoami",
      }))

      local decode_result
      cli._set_system(function(_, _, on_exit)
        on_exit({ code = 0, signal = 0, stdout = "not-json", stderr = "" })
      end)
      cli.run({ "whoami" }, {}, function(result)
        decode_result = result
      end)
      assert(decode_result.err)
      assert(decode_result.err.message:match("decode"))

      local error_result
      cli._set_system(function(_, _, on_exit)
        on_exit({ code = 4, signal = 0, stdout = "", stderr = "boom" })
      end)
      cli.run({ "whoami" }, {}, function(result)
        error_result = result
      end)
      assert(error_result.err)
      assert(error_result.err.code == 4)
      assert(error_result.err.stderr == "boom")

      local missing_result
      cli._set_system(function()
        error("ENOENT missing binary")
      end)
      cli.run({ "whoami" }, {}, function(result)
        missing_result = result
      end)
      assert(missing_result.err)
      assert(missing_result.err.message:match("Failed to start CLI"))
    end,
  },
}
