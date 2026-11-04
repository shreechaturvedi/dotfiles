vim.opt.termguicolors = true
vim.opt.background = "dark"
vim.cmd.colorscheme("default")

-- Neovim's builtin maps *.tpp to the TPP presentation language, not C++.
vim.filetype.add({ extension = { tpp = "cpp" } })

vim.opt.expandtab = true
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.shiftround = true
vim.opt.autoindent = true
vim.opt.smartindent = true

-- FoundationDB's .clang-format uses UseTab: ForIndentation.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("FdbTabs", { clear = true }),
  pattern = { "c", "cpp" },
  callback = function(args)
    local path = vim.api.nvim_buf_get_name(args.buf)
    local src = vim.fn.expand("~/src/")
    if vim.startswith(path, src .. "foundationdb/") or vim.startswith(path, src .. "fdb-") then
      vim.bo[args.buf].expandtab = false
      vim.bo[args.buf].tabstop = 4
      vim.bo[args.buf].softtabstop = 4
      vim.bo[args.buf].shiftwidth = 4
    end
  end,
})

vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.numberwidth = 4
vim.opt.statuscolumn = "%=%{v:relnum ? v:relnum : v:lnum} "
vim.opt.cursorline = true
vim.opt.signcolumn = "no"
vim.opt.showtabline = 2
vim.opt.laststatus = 2
vim.opt.cmdheight = 1
vim.opt.showmode = false
vim.opt.ruler = false

vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.wrap = true
vim.opt.scrolloff = 4
vim.opt.sidescrolloff = 8
vim.opt.fillchars = { eob = " ", vert = "│" }
vim.opt.list = false

vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.incsearch = true
vim.opt.hlsearch = false

vim.opt.undofile = true
vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.updatetime = 250
vim.opt.timeoutlen = 400
vim.opt.mouse = "a"
vim.opt.clipboard = "unnamedplus"
if vim.fn.has("mac") == 0 and vim.fn.executable("wl-copy") == 0 then
  -- No local clipboard (okteto pod): yanks also go to the Mac's clipboard via
  -- OSC 52; p pastes the last yank (OSC 52 reads prompt or hang under tmux).
  local osc52 = require("vim.ui.clipboard.osc52")
  local last = { {}, "v" }
  local function copy(reg)
    local send = osc52.copy(reg)
    return function(lines, regtype)
      last = { lines, regtype }
      send(lines, regtype)
    end
  end
  local function paste()
    return last
  end
  vim.g.clipboard = {
    name = "osc52-copy",
    copy = { ["+"] = copy("+"), ["*"] = copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }
elseif vim.fn.has("mac") == 0 then
  -- wl-paste blocks forever on this compositor when the pane isn't focused.
  vim.g.clipboard = {
    name = "wl-copy-timeout",
    copy = {
      ["+"] = { "wl-copy", "--type", "text/plain" },
      ["*"] = { "wl-copy", "--type", "text/plain" },
    },
    paste = {
      ["+"] = { "timeout", "0.15", "wl-paste", "--no-newline" },
      ["*"] = { "timeout", "0.15", "wl-paste", "--no-newline" },
    },
    cache_enabled = 1,
  }
end

-- Block in normal, bar in insert, underline in replace (port of ~/.vimrc DECSCUSR)
vim.opt.guicursor = "n-v-c-sm:block,i-ci-ve:ver25,r-cr-o:hor20"

-- :edit reuses an empty [No Name] buffer, but the dashboard hides it and neo-tree/
-- fzf-lua open files with bufadd(), so it lingers in the bufferline. Wipe it once hidden.
vim.api.nvim_create_autocmd("BufHidden", {
  group = vim.api.nvim_create_augroup("WipeEmptyBuffer", { clear = true }),
  callback = function(args)
    -- A buffer can't be wiped from its own BufHidden, so defer.
    vim.schedule(function()
      if
        vim.api.nvim_buf_is_valid(args.buf)
        and vim.bo[args.buf].buflisted
        and vim.api.nvim_buf_get_name(args.buf) == ""
        and not vim.bo[args.buf].modified
        and vim.api.nvim_buf_line_count(args.buf) == 1
        and vim.api.nvim_buf_get_lines(args.buf, 0, 1, false)[1] == ""
        and #vim.fn.win_findbuf(args.buf) == 0
      then
        vim.api.nvim_buf_delete(args.buf, {})
      end
    end)
  end,
})
