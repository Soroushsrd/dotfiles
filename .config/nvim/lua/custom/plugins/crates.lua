return {
  'saecki/crates.nvim',
  ft = { 'toml' },
  config = function()
    require('crates').setup {
      curl_args = { '-sL', '--retry', '3', '--retry-delay', '1', '--connect-timeout', '5' },
      max_parallel_requests = 20, -- Lower this to reduce connection load
      loading_indicator = true,
      autoupdate_throttle = 1000, -- Increase throttle to reduce network requests
      -- In-process LSP replaces the deprecated nvim-cmp source; cmp picks it up via `nvim_lsp`.
      lsp = {
        enabled = true,
        completion = true,
      },
    }
  end,
}
