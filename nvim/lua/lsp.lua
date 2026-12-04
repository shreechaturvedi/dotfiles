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

-- Most Python here lives inside big repos (foundationdb, fdb-joshua) without its
-- own project file, so root at the repo and make the `fdb` bindings importable.
local function start_basedpyright(buf)
  if vim.fn.executable("basedpyright-langserver") ~= 1 then
    return
  end
  local root = root_dir(buf, { { "pyrightconfig.json" }, { ".git" }, { "pyproject.toml", "setup.py" } })
  local function first(dirs, probe)
    for _, dir in ipairs(dirs) do
      if vim.uv.fs_stat(dir .. probe) then
        return dir
      end
    end
  end
  local fdb = first({ root .. "/bindings/python", vim.env.HOME .. "/src/foundationdb/bindings/python" }, "/fdb")
  local venv = first({ root .. "/.venv", root .. "/venv" }, "/bin/python")
  vim.lsp.start({
    name = "basedpyright",
    cmd = { "basedpyright-langserver", "--stdio" },
    root_dir = root,
    capabilities = caps(),
    settings = {
      python = { pythonPath = venv and venv .. "/bin/python" },
      basedpyright = {
        analysis = {
          -- "recommended" (the default) buries untyped legacy scripts in warnings.
          typeCheckingMode = "basic",
          diagnosticMode = "openFilesOnly",
          extraPaths = { fdb },
        },
      },
    },
  })
end

-- Lint comes from shellcheck, which bash-language-server runs itself.
local function start_bashls(buf)
  if vim.fn.executable("bash-language-server") ~= 1 then
    return
  end
  vim.lsp.start({
    name = "bashls",
    cmd = { "bash-language-server", "start" },
    root_dir = root_dir(buf, { ".git" }),
    capabilities = caps(),
  })
end

-- Servers with hand-written setup above. Every other filetype goes through the
-- generic path below, which uses nvim-lspconfig's config and Mason.
local servers = {
  sh = start_bashls,
  bash = start_bashls,
  c = start_clangd,
  cpp = start_clangd,
  lua = start_lua_ls,
  python = start_basedpyright,
}

-- Several lspconfig servers claim the same filetype (linters, spell checkers,
-- AI assistants), so skip those and let `prefer` pick among real language servers.
local not_a_language_server = {
  ast_grep = true, codebook = true, gitlab_duo = true, harper_ls = true,
  snyk_ls = true, typos_lsp = true, ltex = true, ltex_plus = true,
  vale_ls = true, textlsp = true, grammarly = true, golangci_lint_ls = true,
}
-- Only needed where a filetype has more than one real server.
local prefer = { go = "gopls", javascript = "ts_ls", typescript = "ts_ls", rust = "rust_analyzer", ruby = "ruby_lsp" }

-- The lspconfig server for filetype `ft`, e.g. "go" -> "gopls". Among several
-- candidates, take one already on PATH (e.g. Xcode's sourcekit-lsp for swift)
-- over one that would need installing.
local function server_for(ft)
  if prefer[ft] then
    return prefer[ft]
  end
  local first
  for _, file in ipairs(vim.api.nvim_get_runtime_file("lsp/*.lua", true)) do
    local name = vim.fn.fnamemodify(file, ":t:r")
    local cfg = vim.lsp.config[name]
    if not not_a_language_server[name] and cfg and vim.tbl_contains(cfg.filetypes or {}, ft) then
      if type(cfg.cmd) == "table" and vim.fn.executable(cfg.cmd[1]) == 1 then
        return name
      end
      first = first or name
    end
  end
  return first
end

-- Mason package that provides the lspconfig server `name`, if any.
local function mason_package(name)
  local ok, registry = pcall(require, "mason-registry")
  if not ok then
    return nil
  end
  for _, pkg in ipairs(registry.get_all_packages()) do
    if pkg.spec.neovim and pkg.spec.neovim.lspconfig == name then
      return pkg
    end
  end
end

-- Run `done` once the server's executable is available: already on PATH,
-- or installed by Mason now.
local function ensure_server(name, done)
  local cmd = vim.lsp.config[name].cmd
  -- Some lspconfig cmds are functions (e.g. ruby_lsp), so there's no executable
  -- name to check; for those, rely on the Mason package below.
  if type(cmd) == "table" and vim.fn.executable(cmd[1]) == 1 then
    return done()
  end
  local function install()
    local pkg = mason_package(name)
    if not pkg then
      -- Not in Mason: start anyway in case a function cmd finds it on PATH.
      return type(cmd) == "function" and done() or nil
    end
    if pkg:is_installed() then
      return done()
    end
    if pkg:is_installing() then
      return pkg:once("install:success", vim.schedule_wrap(done))
    end
    vim.notify("Installing " .. pkg.name .. "...")
    pkg:install({}, vim.schedule_wrap(function(ok, err)
      if ok then
        vim.notify(pkg.name .. " installed")
        done()
      else
        vim.notify(
          ("Installing %s failed: %s\nSee %s/mason.log"):format(pkg.name, tostring(err), vim.fn.stdpath("log")),
          vim.log.levels.ERROR
        )
      end
    end))
  end
  -- On the very first run the registry hasn't been downloaded yet.
  local registry = require("mason-registry")
  if #registry.get_all_packages() == 0 then
    registry.refresh(vim.schedule_wrap(install))
  else
    install()
  end
end

-- Homebrew formulas use Formula, bin, shell_output, ... from Homebrew's own
-- library, which `brew` loads before the file; nothing in the file points there.
-- When the buffer is a formula, add that library to ruby-lsp's index. ruby-lsp
-- joins every included pattern onto the workspace path, so make it relative.
local homebrew_lib = "/opt/homebrew/Library/Homebrew"
vim.lsp.config("ruby_lsp", {
  before_init = function(params, config)
    local lines = vim.api.nvim_buf_get_lines(0, 0, 200, false)
    local is_formula = vim.iter(lines):any(function(l)
      return l:match("^%s*class%s+%S+%s*<%s*Formula") ~= nil
    end)
    if not (is_formula and config.root_dir and vim.uv.fs_stat(homebrew_lib)) then
      return
    end
    local up = select(2, vim.uv.fs_realpath(config.root_dir):gsub("/[^/]+", ""))
    local pattern = ("../"):rep(up) .. homebrew_lib:sub(2) .. "/**/*.rb"
    params.initializationOptions = vim.tbl_deep_extend("force", params.initializationOptions or {}, {
      indexing = { includedPatterns = { pattern } },
    })
  end,
})

local function start_generic(ev)
  local name = server_for(ev.match)
  if not name or vim.lsp.is_enabled(name) then
    return
  end
  ensure_server(name, function()
    -- enable() attaches the server to buffers that are already open.
    vim.lsp.enable(name)
  end)
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("LspStart", { clear = true }),
  callback = function(ev)
    local start = servers[ev.match]
    if start then
      start(ev.buf)
    else
      start_generic(ev)
    end
  end,
})
