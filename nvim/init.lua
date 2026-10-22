vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("options")
require("colors")
require("keymaps")
require("statusline")

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = { { import = "plugins" } },
  install = { colorscheme = { "default" } },
  checker = { enabled = false },
  change_detection = { notify = false },
  ui = { border = "none" },
  performance = {
    rtp = {
      disabled_plugins = {
        "gzip",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})

require("lsp")
require("diagnostics")
require("dashboard")

-- Re-run the modules that are safe to source twice. Plugins (lazy.nvim) and the
-- dashboard still need a restart; running LSP servers keep their old settings.
vim.api.nvim_create_user_command("Reload", function()
  for _, m in ipairs({ "options", "colors", "keymaps", "statusline", "lsp", "diagnostics" }) do
    package.loaded[m] = nil
    require(m)
  end
  vim.notify("config reloaded")
end, { desc = "Reload nvim config" })
