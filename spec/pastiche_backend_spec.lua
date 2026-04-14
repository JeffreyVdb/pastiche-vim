return {
  {
    name = "backend maps snippet operations and resolves short codes",
    run = function()
      local backend = require("pastiche.backend")
      local calls = {}
      backend._set_cli_runner(function(argv, opts, cb)
        calls[#calls + 1] = { argv = argv, opts = opts }
        local command = table.concat(argv, " ")
        if command:match("snippets list") then
          cb({
            ok = {
              items = {
                {
                  id = "1",
                  short_code = "abc",
                  title = "One",
                  language = "lua",
                  content = "hi",
                  is_public = true,
                  is_pinned = false,
                },
              },
              limit = 25,
              offset = 50,
              total = 70,
            },
          })
        elseif command:match("snippets short") then
          cb({ ok = { snippet = { id = "resolved-id" } } })
        elseif command:match("snippets get") then
          cb({
            ok = {
              snippet = {
                id = "resolved-id",
                short_code = "abc",
                title = "Resolved",
                language = "lua",
                color = vim.NIL,
                content = "print('x')",
                is_public = false,
                is_pinned = true,
              },
            },
          })
        elseif command:match("snippets create") then
          cb({
            ok = {
              snippet = {
                id = "new-id",
                short_code = "new1",
                title = "New",
                language = "lua",
                color = "green",
                content = "body",
                is_public = false,
                is_pinned = false,
              },
            },
          })
        elseif command:match("snippets update") then
          cb({
            ok = {
              snippet = {
                id = "resolved-id",
                short_code = "abc",
                title = "Updated",
                language = "lua",
                color = "blue",
                content = "body2",
                is_public = false,
                is_pinned = true,
              },
            },
          })
        elseif command:match("snippets pin") then
          cb({
            ok = {
              snippet = {
                id = "resolved-id",
                short_code = "abc",
                title = "Updated",
                language = "lua",
                color = "blue",
                content = "body2",
                is_public = false,
                is_pinned = false,
              },
            },
          })
        elseif command:match("snippets share") then
          cb({
            ok = {
              snippet = {
                id = "resolved-id",
                short_code = "abc",
                title = "Updated",
                language = "lua",
                color = "blue",
                content = "body2",
                is_public = true,
                is_pinned = false,
              },
            },
          })
        elseif command:match("whoami") then
          cb({ ok = { user = { id = "u1", email = "me@example.test" } } })
        else
          error("unexpected command: " .. command)
        end
      end)

      local listed
      backend.list_snippets({ query = "lua", offset = 50, limit = 25 }, function(result)
        listed = result
      end)
      assert(listed.ok.total == 70)
      assert(listed.ok.items[1].title == "One")

      local resolved
      backend.resolve_short_code("abc", function(result)
        resolved = result
      end)
      assert(resolved.ok.id == "resolved-id")
      assert(#calls >= 3)

      local fetched
      backend.get_snippet("resolved-id", function(result)
        fetched = result
      end)
      assert(fetched.ok.short_code == "abc")
      assert(fetched.ok.color == nil)

      local created
      backend.create_snippet(
        { title = "New", language = "lua", color = "green", content = "body" },
        function(result)
          created = result
        end
      )
      assert(created.ok.id == "new-id")
      assert(vim.tbl_contains(calls[#calls].argv, "--color"))

      local created_without_color
      backend.create_snippet(
        { title = "NoColor", language = "lua", content = "body" },
        function(result)
          created_without_color = result
        end
      )
      assert(created_without_color.ok.id == "new-id")
      assert(not vim.tbl_contains(calls[#calls].argv, "--color"))

      local updated
      backend.update_snippet(
        "resolved-id",
        { title = "Updated", content = "body2" },
        function(result)
          updated = result
        end
      )
      assert(updated.ok.title == "Updated")

      local invalid_color
      local calls_before_invalid = #calls
      backend.update_snippet(
        "resolved-id",
        { title = "Updated", content = "body2", color = "yellow" },
        function(result)
          invalid_color = result
        end
      )
      assert(invalid_color.err)
      assert(invalid_color.err.message:match("Invalid color"))
      assert(#calls == calls_before_invalid)

      local pinned
      backend.toggle_pin("resolved-id", function(result)
        pinned = result
      end)
      assert(pinned.ok.is_pinned == false)

      local shared
      backend.toggle_share("resolved-id", function(result)
        shared = result
      end)
      assert(shared.ok.is_public == true)

      local me
      backend.whoami(function(result)
        me = result
      end)
      assert(me.ok.email == "me@example.test")
    end,
  },
}
