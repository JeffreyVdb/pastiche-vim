return {
  {
    name = "setup registers commands and forwards key command actions",
    run = function()
      local pastiche = require("pastiche")
      local sidebar_calls = {}
      local buffers_calls = {}
      local metadata_calls = {}
      local backend_calls = {}
      local buffer_updates = {}
      local commands = require("pastiche.commands")

      commands._set_dependencies({
        sidebar = {
          open = function()
            sidebar_calls[#sidebar_calls + 1] = "open"
          end,
          refresh = function()
            sidebar_calls[#sidebar_calls + 1] = "refresh"
          end,
          search = function(query)
            sidebar_calls[#sidebar_calls + 1] = "search:" .. query
          end,
          next_page = function()
            sidebar_calls[#sidebar_calls + 1] = "next"
          end,
          prev_page = function()
            sidebar_calls[#sidebar_calls + 1] = "prev"
          end,
          open_selected = function(mode)
            sidebar_calls[#sidebar_calls + 1] = "open_selected:" .. mode
          end,
          get_selected_item = function()
            return { id = "selected-1", short_code = "sel" }
          end,
        },
        buffers = {
          open_new = function()
            buffers_calls[#buffers_calls + 1] = "new"
          end,
          update_metadata = function(_, snippet)
            buffer_updates[#buffer_updates + 1] = snippet.id
          end,
        },
        metadata = {
          rename_current = function()
            metadata_calls[#metadata_calls + 1] = "rename"
          end,
          set_language = function()
            metadata_calls[#metadata_calls + 1] = "language"
          end,
          set_color = function()
            metadata_calls[#metadata_calls + 1] = "color"
          end,
        },
        backend = {
          whoami = function(cb)
            backend_calls[#backend_calls + 1] = "whoami"
            cb({ ok = { email = "me@example.test" } })
          end,
          get_snippet = function(id, cb)
            backend_calls[#backend_calls + 1] = "get:" .. id
            cb({
              ok = {
                id = id,
                short_code = "abc",
                title = "Title",
                language = "lua",
                color = "blue",
                is_public = false,
                is_pinned = false,
                content = "body",
              },
            })
          end,
          resolve_short_code = function(code, cb)
            backend_calls[#backend_calls + 1] = "resolve:" .. code
            cb({
              ok = {
                id = "resolved-" .. code,
                short_code = code,
                title = "Title",
                language = "lua",
                color = "blue",
                is_public = false,
                is_pinned = false,
                content = "body",
              },
            })
          end,
          toggle_pin = function(id, cb)
            backend_calls[#backend_calls + 1] = "pin:" .. id
            cb({
              ok = {
                id = id,
                short_code = "abc",
                title = "Title",
                language = "lua",
                color = "blue",
                is_public = false,
                is_pinned = true,
                content = "body",
              },
            })
          end,
          toggle_share = function(id, cb)
            backend_calls[#backend_calls + 1] = "share:" .. id
            cb({
              ok = {
                id = id,
                short_code = "abc",
                title = "Title",
                language = "lua",
                color = "blue",
                is_public = true,
                is_pinned = false,
                content = "body",
              },
            })
          end,
        },
        open_snippet = function(id, mode)
          buffers_calls[#buffers_calls + 1] = string.format("open:%s:%s", id, mode)
        end,
        notify = function(message)
          backend_calls[#backend_calls + 1] = "notify:" .. message
        end,
        ui_input = function(opts, cb)
          local prompt = opts.prompt or ""
          if prompt:match("Search") then
            cb("lua")
          end
        end,
      })

      pastiche.setup({ keymaps = { enabled = true }, open_mode = "current" })

      local command_names = {
        "PasticheSidebar",
        "PasticheRefresh",
        "PasticheSearch",
        "PasticheNextPage",
        "PastichePrevPage",
        "PasticheOpen",
        "PasticheVSplitOpen",
        "PasticheSplitOpen",
        "PasticheNew",
        "PastichePin",
        "PasticheShare",
        "PasticheRename",
        "PasticheSetLanguage",
        "PasticheSetColor",
        "PasticheWhoAmI",
      }
      for _, name in ipairs(command_names) do
        assert(vim.fn.exists(":" .. name) == 2, name)
      end

      vim.cmd("PasticheSidebar")
      vim.cmd("PasticheRefresh")
      vim.cmd("PasticheSearch")
      vim.cmd("PasticheNextPage")
      vim.cmd("PastichePrevPage")
      vim.cmd("PasticheOpen abc")
      vim.cmd("PasticheVSplitOpen def")
      vim.cmd("PasticheSplitOpen ghi")
      vim.cmd("PasticheNew")

      local buf = vim.api.nvim_get_current_buf()
      vim.b[buf].pastiche_managed = true
      vim.b[buf].pastiche_mode = "existing"
      vim.b[buf].pastiche_snippet_id = "snippet-1"

      vim.cmd("PastichePin")
      vim.cmd("PasticheShare")

      vim.b[buf].pastiche_managed = nil
      vim.b[buf].pastiche_snippet_id = nil
      require("pastiche.state").update_sidebar({ bufnr = buf })
      vim.cmd("PastichePin")
      vim.cmd("PasticheShare")

      vim.b[buf].pastiche_managed = true
      vim.b[buf].pastiche_snippet_id = "snippet-1"
      vim.cmd("PasticheRefresh")

      vim.cmd("PasticheRename")
      vim.cmd("PasticheSetLanguage")
      vim.cmd("PasticheSetColor")
      vim.cmd("PasticheWhoAmI")

      assert(vim.tbl_contains(sidebar_calls, "open"))
      assert(vim.tbl_contains(sidebar_calls, "refresh"))
      assert(vim.tbl_contains(sidebar_calls, "search:lua"))
      assert(vim.tbl_contains(sidebar_calls, "next"))
      assert(vim.tbl_contains(sidebar_calls, "prev"))
      assert(vim.tbl_contains(buffers_calls, "new"))
      assert(vim.tbl_contains(buffers_calls, "open:resolved-abc:current"))
      assert(vim.tbl_contains(buffers_calls, "open:resolved-def:vsplit"))
      assert(vim.tbl_contains(buffers_calls, "open:resolved-ghi:split"))
      assert(vim.tbl_contains(metadata_calls, "rename"))
      assert(vim.tbl_contains(metadata_calls, "language"))
      assert(vim.tbl_contains(metadata_calls, "color"))
      assert(vim.tbl_contains(backend_calls, "pin:snippet-1"))
      assert(vim.tbl_contains(backend_calls, "share:snippet-1"))
      assert(vim.tbl_contains(backend_calls, "pin:selected-1"))
      assert(vim.tbl_contains(backend_calls, "share:selected-1"))
      assert(vim.tbl_contains(backend_calls, "get:snippet-1"))
      assert(vim.tbl_contains(backend_calls, "whoami"))
      assert(vim.tbl_contains(buffer_updates, "snippet-1"))
    end,
  },
}
