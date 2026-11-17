return {
  'Julian/lean.nvim',
  event = { 'BufReadPre *.lean', 'BufNewFile *.lean' },
  dependencies = { 'nvim-lua/plenary.nvim' },
  -- lean.nvim has no setup(); it reads vim.g.lean_config. Using `opts` would
  -- make lazy call require('lean').setup() and fail.
  init = function()
    vim.g.lean_config = { mappings = true }
  end,
}
