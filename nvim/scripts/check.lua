-- Smoke test: catch config breakage after `brew upgrade neovim` or `:Lazy update`.
--   nvim --headless -c 'luafile ~/.config/nvim/scripts/check.lua'
-- Exits non-zero and prints what broke.

local failures = {}
local function fail(what, err)
  failures[#failures + 1] = what .. ": " .. tostring(err)
end

if vim.v.errmsg ~= "" then
  fail("startup", vim.v.errmsg)
end

local samples = {
  c = { "c", "int main(void) { return 0; }" },
  cpp = { "cpp", '#include <vector>\nnamespace a { std::vector<int> v; auto s = R"(x)"; }' },
  lua = { "lua", 'local x = { 1, "two" }\nvim.cmd("echo 1")' },
  markdown = { "md", "# Title\n\n`code` and [link](x)\n\n```cpp\nint x;\n```\n\n```lua\nlocal y\n```" },
  vim = { "vim", "let g:x = 1" },
}

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, "p")
for ft, s in pairs(samples) do
  local path = dir .. "/sample." .. s[1]
  vim.fn.writefile(vim.split(s[2], "\n"), path)
  local ok, err = pcall(function()
    vim.cmd.edit(path)
    local buf = vim.api.nvim_get_current_buf()
    assert(vim.bo[buf].filetype == ft, "filetype is " .. vim.bo[buf].filetype)
    assert(
      vim.treesitter.highlighter.active[buf],
      "no treesitter highlighting (missing parser? `brew install tree-sitter-cli`, then reopen nvim)"
    )
    -- Same path the highlighter takes: parse with injections, then run every highlight query.
    local parser = vim.treesitter.get_parser(buf)
    parser:parse(true)
    parser:for_each_tree(function(tree, ltree)
      local query = vim.treesitter.query.get(ltree:lang(), "highlights")
      if query then
        for _ in query:iter_captures(tree:root(), buf) do
        end
      end
    end)
    vim.cmd.redraw()
  end)
  if not ok then
    fail(ft, err)
  end
  if vim.v.errmsg ~= "" then
    fail(ft, vim.v.errmsg)
    vim.v.errmsg = ""
  end
end
vim.fn.delete(dir, "rf")

if #failures > 0 then
  io.stderr:write("nvim config check FAILED\n  " .. table.concat(failures, "\n  ") .. "\n")
  vim.cmd("cquit 1")
end
io.stdout:write("nvim config check OK\n")
vim.cmd("qall!")
