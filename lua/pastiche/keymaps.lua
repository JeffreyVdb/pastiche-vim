local M = {}

function M.setup_global_keymaps()
  vim.keymap.set("n", "<leader>ps", "<cmd>PasticheSidebar<CR>", { desc = "Pastiche sidebar" })
  vim.keymap.set("n", "<leader>pn", "<cmd>PasticheNew<CR>", { desc = "Pastiche new snippet" })
  vim.keymap.set("n", "<leader>pf", "<cmd>PasticheSearch<CR>", { desc = "Pastiche search" })
end

function M.apply_sidebar_keymaps(bufnr)
  local opts = { buffer = bufnr, silent = true }
  vim.keymap.set("n", "<CR>", "<cmd>PasticheOpen<CR>", opts)
  vim.keymap.set("n", "r", "<cmd>PasticheRefresh<CR>", opts)
  vim.keymap.set("n", "n", "<cmd>PasticheNextPage<CR>", opts)
  vim.keymap.set("n", "p", "<cmd>PastichePrevPage<CR>", opts)
  vim.keymap.set("n", "s", "<cmd>PasticheSearch<CR>", opts)
  vim.keymap.set("n", "P", "<cmd>PastichePin<CR>", opts)
  vim.keymap.set("n", "S", "<cmd>PasticheShare<CR>", opts)
end

return M
