local function root_dir(buf, markers)
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    return vim.uv.cwd()
  end
  return vim.fs.root(path, markers) or vim.fs.dirname(path)
end

local function caps()
  local c = vim.lsp.protocol.make_client_capabilities()
  local ok, blink = pcall(require, "blink.cmp")
  if ok then
    c = blink.get_lsp_capabilities(c)
  end
  return c
end

-- A linked git worktree usually has no build of its own. Reuse the main
-- checkout's compile_commands.json with source paths rewritten to the worktree,
-- cached outside the worktree. Returns (worktree root, db dir) or nil.
local function worktree_compile_db(buf)
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    return nil
  end
  local out = vim.fn.systemlist({
    "git", "-C", vim.fs.dirname(path),
    "rev-parse", "--path-format=absolute", "--show-toplevel", "--git-common-dir",
  })
  if vim.v.shell_error ~= 0 or #out < 2 then
    return nil
  end
  local root, main = out[1], vim.fs.dirname(out[2])
  if root == main or vim.uv.fs_stat(root .. "/compile_commands.json") then
    return nil
  end
  local src = vim.uv.fs_realpath(main .. "/compile_commands.json")
  local src_stat = src and vim.uv.fs_stat(src)
  if not src_stat then
    return nil
  end

  local dir = vim.fn.stdpath("cache") .. "/clangd-worktrees/" .. root:gsub("/", "%%")
  local dst = dir .. "/compile_commands.json"
  local dst_stat = vim.uv.fs_stat(dst)
  if not dst_stat or dst_stat.mtime.sec < src_stat.mtime.sec then
    local f = assert(io.open(src, "r"))
    local db = f:read("*a"):gsub(vim.pesc(main), (root:gsub("%%", "%%%%")))
    f:close()
    vim.fn.mkdir(dir, "p")
    f = assert(io.open(dst, "w"))
    f:write(db)
    f:close()
  end
  return root, dir
end

local function start_clangd(buf)
  if vim.fn.executable("clangd") ~= 1 then
    return
  end
  local cmd = {
    "clangd",
    "--background-index",
    "--header-insertion=never",
    "--completion-style=detailed",
    "--function-arg-placeholders=0",
    "--query-driver=/usr/bin/g++*",
  }
  local wt_root, wt_db = worktree_compile_db(buf)
  if wt_db then
    table.insert(cmd, "--compile-commands-dir=" .. wt_db)
  end
  vim.lsp.start({
    name = "clangd",
    cmd = cmd,
    root_dir = wt_root or root_dir(buf, {
      "compile_commands.json",
      "compile_flags.txt",
      "CMakeLists.txt",
      "Makefile",
      ".git",
    }),
    capabilities = caps(),
  })
end

local function start_lua_ls(buf)
  if vim.fn.executable("lua-language-server") ~= 1 then
    return
  end
  vim.lsp.start({
    name = "lua_ls",
    cmd = { "lua-language-server" },
    root_dir = root_dir(buf, { ".luarc.json", ".luarc.jsonc", ".git" }),
    capabilities = caps(),
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        workspace = {
          checkThirdParty = false,
          library = { vim.env.VIMRUNTIME },
        },
        diagnostics = { globals = { "vim" } },
      },
    },
  })
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = { "c", "cpp" },
  callback = function(ev)
    start_clangd(ev.buf)
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  pattern = "lua",
  callback = function(ev)
    start_lua_ls(ev.buf)
  end,
})
