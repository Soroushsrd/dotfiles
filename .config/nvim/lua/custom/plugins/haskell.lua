-- Starts haskell-language-server itself, so don't also enable `hls` in config/lsp.lua.
-- The toolchain (ghc, cabal, HLS) comes from ghcup. Keymaps: after/ftplugin/haskell.lua
return {
  'mrcjkb/haskell-tools.nvim',
  version = '^11',
  lazy = false, -- filetype plugin; it lazy-loads itself
  init = function()
    -- A function, so cmp_nvim_lsp is only loaded once a Haskell file is opened.
    vim.g.haskell_tools = function()
      return {
        hls = {
          capabilities = vim.tbl_deep_extend(
            'force',
            vim.lsp.protocol.make_client_capabilities(),
            require('cmp_nvim_lsp').default_capabilities()
          ),
          default_settings = {
            haskell = { formattingProvider = 'ormolu' }, -- bundled with HLS, 2-space indent
          },
        },
      }
    end
  end,
}
