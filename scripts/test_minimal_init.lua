vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.runtimepath:append(vim.fn.getcwd() .. "/spec")
vim.g.mapleader = " "
vim.o.swapfile = false
vim.o.hidden = true
vim.o.shadafile = "NONE"
vim.o.shortmess = vim.o.shortmess .. "I"
