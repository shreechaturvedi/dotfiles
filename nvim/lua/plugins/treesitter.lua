-- The archived `master` branch crashes the highlighter on Neovim 0.12+; `main`
-- only installs parsers + matching queries and leaves highlighting to core.
local parsers = { "c", "cpp", "lua", "markdown", "markdown_inline", "query", "vim", "vimdoc" }

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    local ok, ts = pcall(require, "nvim-treesitter")
    if ok and ts.install then
      local installed = ts.get_installed and ts.get_installed() or {}
      local missing = vim.tbl_filter(function(lang)
        return not vim.tbl_contains(installed, lang)
      end, parsers)
      -- Without the CLI, stay quiet (startup messages force hit-enter); scripts/check.lua reports it.
      if #missing > 0 and vim.fn.executable("tree-sitter") == 1 then
        ts.install(missing)
      end
    end

    -- Highlight any buffer with a parser; silently skip the rest (neo-tree, fzf, ...).
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
      callback = function(ev)
        pcall(vim.treesitter.start, ev.buf)
      end,
    })
  end,
}
