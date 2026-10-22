local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<CR>")

map("n", "<Tab>", "<cmd>BufferLineCycleNext<CR>", { desc = "Next buffer" })
map("n", "<S-Tab>", "<cmd>BufferLineCyclePrev<CR>", { desc = "Prev buffer" })
-- Terminals send Tab and Ctrl-I as the same byte. kitty + tmux deliver Ctrl-I to
-- nvim as CSI-u instead (see tmux.conf User2); mapping it keeps jump-forward.
map("n", "<C-i>", "<C-i>", { desc = "Jump forward" })
map("n", "<leader>x", "<cmd>bdelete<CR>", { desc = "Close buffer" })

map("n", "<leader>f", function()
  require("fzf-lua").files()
end, { desc = "Find file" })

map("n", "<leader>r", function()
  require("fzf-lua").oldfiles()
end, { desc = "Recent files" })

map("n", "<leader>/", function()
  require("fzf-lua").live_grep()
end, { desc = "Live grep" })

map("n", "gd", vim.lsp.buf.definition, { desc = "Definition" })
map("n", "gr", vim.lsp.buf.references, { desc = "References" })
map("n", "gi", vim.lsp.buf.implementation, { desc = "Implementation" })
map("n", "K", vim.lsp.buf.hover, { desc = "Hover" })
map("n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" })
map("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename" })
