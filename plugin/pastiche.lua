if vim.g.loaded_pastiche_nvim == 1 then
  return
end
vim.g.loaded_pastiche_nvim = 1
require("pastiche").setup({})
