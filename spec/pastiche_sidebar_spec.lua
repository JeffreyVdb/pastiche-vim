return {
  {
    name = "sidebar renders markers and ignores stale responses",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      config.setup({ sidebar = { width = 30, limit = 2 } })

      local state = require("pastiche.state")
      state.reset()
      local sidebar = require("pastiche.sidebar")
      local queued = {}
      sidebar._set_backend({
        list_snippets = function(params, cb)
          queued[#queued + 1] = { params = vim.deepcopy(params), cb = cb }
        end,
      })

      sidebar.open()
      sidebar.search("new")
      assert(#queued == 2)
      queued[1].cb({
        ok = {
          items = {
            {
              id = "old",
              short_code = "old",
              title = "Old",
              language = "txt",
              is_pinned = false,
              is_public = false,
            },
          },
          offset = 0,
          limit = 2,
          total = 1,
        },
      })
      queued[2].cb({
        ok = {
          items = {
            {
              id = "1",
              short_code = "abc",
              title = "Hello",
              language = "lua",
              is_pinned = true,
              is_public = true,
            },
          },
          offset = 0,
          limit = 2,
          total = 1,
        },
      })

      local lines = vim.api.nvim_buf_get_lines(state.get().sidebar.bufnr, 0, -1, false)
      assert(lines[1]:match("query:new"))
      assert(vim.tbl_contains(lines, "Hello [lua] [PIN] [PUB]"))
      assert(sidebar.get_selected_item().id == "1")

      sidebar.next_page()
      assert(queued[3].params.offset == 2)
      sidebar.prev_page()
      assert(queued[4].params.offset == 0)
    end,
  },
}
