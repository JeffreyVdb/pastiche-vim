return {
  {
    name = "save creates and updates snippets while preserving modified flag on failure",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      config.setup({ open_mode = "current", default_language = "markdown" })

      local buffers = require("pastiche.buffers")
      local save = require("pastiche.save")
      local calls = {}
      save._set_backend({
        create_snippet = function(fields, cb)
          calls[#calls + 1] = { op = "create", fields = vim.deepcopy(fields) }
          cb({
            ok = {
              id = "created-id",
              short_code = "newcode",
              title = fields.title,
              language = fields.language,
              color = fields.color,
              is_public = false,
              is_pinned = false,
              content = fields.content,
            },
          })
        end,
        update_snippet = function(id, fields, cb)
          calls[#calls + 1] = { op = "update", id = id, fields = vim.deepcopy(fields) }
          if fields.content == "boom" then
            cb({ err = { message = "explode" } })
          else
            cb({
              ok = {
                id = id,
                short_code = "newcode",
                title = fields.title,
                language = fields.language,
                color = fields.color,
                is_public = false,
                is_pinned = false,
                content = fields.content,
              },
            })
          end
        end,
      })

      local prompts = { "Created title" }
      save._set_input(function(opts, on_confirm)
        on_confirm(table.remove(prompts, 1))
      end)

      local new_buf = buffers.open_new()
      vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, { "new body" })
      vim.bo[new_buf].modified = true
      save.save_buffer(new_buf)
      assert(calls[1].op == "create")
      assert(calls[1].fields.title == "Created title")
      assert(vim.b[new_buf].pastiche_mode == "existing")
      assert(vim.b[new_buf].pastiche_snippet_id == "created-id")
      assert(vim.bo[new_buf].modified == false)

      vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, { "updated body" })
      vim.bo[new_buf].modified = true
      save.save_buffer(new_buf)
      assert(calls[2].op == "update")
      assert(calls[2].id == "created-id")
      assert(vim.bo[new_buf].modified == false)

      vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, { "boom" })
      vim.bo[new_buf].modified = true
      save.save_buffer(new_buf)
      assert(calls[3].op == "update")
      assert(vim.bo[new_buf].modified == true)

      vim.b[new_buf].pastiche_color = "yellow"
      vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, { "still here" })
      vim.bo[new_buf].modified = true
      save.save_buffer(new_buf)
      assert(#calls == 3)
      assert(vim.bo[new_buf].modified == true)

      vim.b[new_buf].pastiche_color = vim.NIL
      vim.api.nvim_buf_set_lines(new_buf, 0, -1, false, { "nil color ok" })
      vim.bo[new_buf].modified = true
      save.save_buffer(new_buf)
      assert(#calls == 4)
      assert(calls[4].op == "update")
      assert(calls[4].fields.color == nil)
      assert(vim.bo[new_buf].modified == false)
    end,
  },
}
