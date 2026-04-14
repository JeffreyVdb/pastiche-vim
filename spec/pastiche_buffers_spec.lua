return {
  {
    name = "buffers create managed new and existing snippet buffers",
    run = function()
      local config = require("pastiche.config")
      config.reset_for_tests()
      config.setup({ open_mode = "current", default_language = "markdown" })
      local buffers = require("pastiche.buffers")

      local new_buf = buffers.open_new()
      assert(vim.b[new_buf].pastiche_managed == true)
      assert(vim.b[new_buf].pastiche_mode == "new")
      assert(vim.b[new_buf].pastiche_language == "markdown")
      assert(vim.api.nvim_buf_get_name(new_buf) == "pastiche://new")
      assert(vim.bo[new_buf].filetype == "markdown")

      local existing_buf = buffers.open_existing({
        id = "id-1",
        short_code = "abc123",
        title = "Lua Hello",
        language = "lua",
        color = "blue",
        is_public = true,
        is_pinned = false,
        content = "print('hello')",
      }, "current")

      assert(vim.b[existing_buf].pastiche_snippet_id == "id-1")
      assert(vim.b[existing_buf].pastiche_short_code == "abc123")
      assert(vim.b[existing_buf].pastiche_title == "Lua Hello")
      assert(vim.api.nvim_buf_get_lines(existing_buf, 0, -1, false)[1] == "print('hello')")
      assert(vim.api.nvim_buf_get_name(existing_buf) == "pastiche://abc123-lua-hello")
      assert(vim.bo[existing_buf].filetype == "lua")

      local second_new = buffers.open_new()
      assert(second_new == new_buf)

      local second_existing = buffers.open_existing({
        id = "id-1",
        short_code = "abc123",
        title = "Lua Hello",
        language = "lua",
        color = "blue",
        is_public = true,
        is_pinned = false,
        content = "print('hello again')",
      }, "current")
      assert(second_existing == existing_buf)
      assert(vim.api.nvim_buf_get_lines(second_existing, 0, -1, false)[1] == "print('hello again')")

      vim.api.nvim_buf_set_lines(existing_buf, 0, -1, false, { "local edit" })
      vim.bo[existing_buf].modified = true
      local third_existing = buffers.open_existing({
        id = "id-1",
        short_code = "abc123",
        title = "Lua Hello",
        language = "lua",
        color = "blue",
        is_public = true,
        is_pinned = false,
        content = "remote overwrite",
      }, "current")
      assert(third_existing == existing_buf)
      assert(vim.api.nvim_buf_get_lines(third_existing, 0, -1, false)[1] == "local edit")
      assert(vim.bo[third_existing].modified == true)

      local odd_language_buf = buffers.open_existing({
        id = "id-2",
        short_code = "67",
        title = "Louis",
        language = "markdown tasks",
        color = "green",
        is_public = false,
        is_pinned = true,
        content = "# Louis",
      }, "current")
      assert(vim.bo[odd_language_buf].filetype == "markdown")

      local nil_metadata_buf = buffers.open_existing({
        id = "id-3",
        short_code = vim.NIL,
        title = "Nil Meta",
        language = vim.NIL,
        color = vim.NIL,
        is_public = false,
        is_pinned = false,
        content = "plain",
      }, "current")
      assert(vim.b[nil_metadata_buf].pastiche_short_code == nil)
      assert(vim.b[nil_metadata_buf].pastiche_language == nil)
      assert(vim.bo[nil_metadata_buf].filetype == "text")
    end,
  },
}
