vim.bo.expandtab = true -- GHC warns about tabs
vim.bo.tabstop = 2
vim.bo.softtabstop = 2
vim.bo.shiftwidth = 2

local ok, ht = pcall(require, 'haskell-tools')
if not ok then
  return
end

local buf = vim.api.nvim_get_current_buf()
local function map(keys, func, desc)
  vim.keymap.set('n', keys, func, { buffer = buf, desc = 'Haskell: ' .. desc })
end

-- Buffer-local, so <leader>rr is still "Run compiled program" outside Haskell files.
map('<leader>rr', function() ht.repl.toggle() end, 'Toggle GHCi (package)')
map('<leader>rb', function() ht.repl.toggle(vim.api.nvim_buf_get_name(buf)) end, 'Toggle GHCi (this [B]uffer)')
map('<leader>rl', function() ht.repl.reload() end, 'Re[l]oad GHCi')
map('<leader>rq', function() ht.repl.quit() end, '[Q]uit GHCi')
map('<leader>so', function() ht.hoogle.hoogle_signature() end, '[S]earch H[o]ogle for signature')
map('<leader>cx', vim.lsp.codelens.run, 'E[x]ecute code lens')
map('<leader>ce', function() ht.lsp.buf_eval_all() end, '[E]valuate all >>> snippets')
