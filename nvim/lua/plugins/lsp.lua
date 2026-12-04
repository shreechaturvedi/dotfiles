-- nvim-lspconfig supplies the server configs (command, filetypes, root markers)
-- under lsp/. Mason installs a server the first time a file needs it.
return {
  "neovim/nvim-lspconfig",
  dependencies = { "mason-org/mason.nvim" },
  config = function()
    -- "append": a server you installed yourself (brew, gem, ...) wins over
    -- Mason's copy. Mason's ruby-lsp can't run under ruby-lsp's own bundler setup.
    require("mason").setup({ PATH = "append" })
  end,
}
