-- nvim-treesitter `main` branch (the rewrite for Neovim 0.12+). It only installs
-- parsers and queries; highlighting/indent are enabled per buffer below.
-- Requires tree-sitter-cli (pacman: tree-sitter-cli), curl, tar and a C compiler.

local ensure_installed = {
  'bash', 'c', 'cpp', 'cmake', 'make', 'diff', 'html', 'xml', 'css', 'json', 'yaml', 'toml',
  'lua', 'luadoc', 'markdown', 'markdown_inline', 'query', 'vim', 'vimdoc',
  'typescript', 'javascript', 'tsx', 'svelte',
  'zig', 'go', 'gomod', 'gosum', 'rust', 'nu', 'haskell',
}

-- Filetypes that keep their non-treesitter indentexpr.
-- (haskell: nvim-treesitter has no indent queries for it, so every new line would go to column 0)
local indent_disabled = { ruby = true, c = true, cpp = true, haskell = true }
-- Filetypes that also keep regex (:syntax) highlighting alongside treesitter.
local regex_highlight = { ruby = true }

local function attach(buf, lang)
  if not vim.api.nvim_buf_is_valid(buf) or not pcall(vim.treesitter.start, buf, lang) then
    return
  end
  local ft = vim.bo[buf].filetype
  if regex_highlight[ft] then
    vim.bo[buf].syntax = 'on'
  end
  if not indent_disabled[ft] then
    vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end
end

return { -- Highlight, edit, and navigate code
  'nvim-treesitter/nvim-treesitter',
  branch = 'main',
  lazy = false, -- main branch does not support lazy-loading
  build = ':TSUpdate',
  config = function()
    local ts = require 'nvim-treesitter'
    ts.setup()
    ts.install(ensure_installed)

    local available = {}
    for _, lang in ipairs(ts.get_available()) do
      available[lang] = true
    end

    vim.api.nvim_create_autocmd('FileType', {
      group = vim.api.nvim_create_augroup('custom-treesitter', { clear = true }),
      callback = function(args)
        local lang = vim.treesitter.language.get_lang(args.match)
        if not lang then
          return
        end
        if vim.treesitter.language.add(lang) then
          attach(args.buf, lang)
        elseif available[lang] then
          -- auto-install parsers for newly opened languages, then attach
          ts.install(lang):await(function(err)
            if not err then
              vim.schedule(function()
                attach(args.buf, lang)
              end)
            end
          end)
        end
      end,
    })
  end,
}
