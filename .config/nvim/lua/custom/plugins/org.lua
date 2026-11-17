-- Kanagawa palette (same hex values as ~/.config/emacs/lisp/jobfeed.el)
local k = {
  samuraiRed = '#e82424',
  carpYellow = '#e6c384',
  springGreen = '#98bb6c',
  springBlue = '#7fb4ca',
  crystalBlue = '#7e9cd8',
  oniViolet = '#957fb8',
  waveRed = '#e46876',
  waveAqua2 = '#7aa89f',
  surimiOrange = '#ffa066',
  sakuraPink = '#d27e99',
  springViolet2 = '#9cabca',
  fujiGray = '#727169',
  sumiInk6 = '#54546d',
}

-- Applied on every ColorScheme so switching themes doesn't wipe them.
local function set_org_highlights()
  local levels = { k.crystalBlue, k.oniViolet, k.springBlue, k.waveAqua2, k.carpYellow, k.surimiOrange, k.sakuraPink, k.springViolet2 }
  for i, fg in ipairs(levels) do
    vim.api.nvim_set_hl(0, '@org.headline.level' .. i, { fg = fg, bold = i <= 2 })
  end
  vim.api.nvim_set_hl(0, 'OrgSkippedHeading', { fg = k.sumiInk6 })
end

return {
  {
    'nvim-orgmode/orgmode',
    event = 'VeryLazy',
    ft = { 'org' },
    config = function()
      require('orgmode').setup {
        org_agenda_files = { '~/org/**/*', '~/notes/**/*' },
        org_default_notes_file = '~/notes/refile.org',
        org_todo_keywords = { 'TODO', 'INPROGRESS', '|', 'DONE' },
        win_split_mode = { 'float', 0.7 },
        org_hide_leading_stars = true,
        org_todo_keyword_faces = {
          -- tasks.org
          TODO = ':foreground ' .. k.samuraiRed .. ' :weight bold',
          INPROGRESS = ':foreground ' .. k.carpYellow .. ' :weight bold',
          DONE = ':foreground ' .. k.springGreen .. ' :weight bold',
          -- ~/org/jobs.org (matches jobfeed.el)
          NEW = ':foreground ' .. k.springBlue .. ' :weight bold',
          APPLIED = ':foreground ' .. k.carpYellow .. ' :weight bold',
          CALLBACK = ':foreground ' .. k.springGreen .. ' :weight bold',
          INTERVIEW = ':foreground ' .. k.waveRed .. ' :weight bold',
          OFFER = ':foreground ' .. k.oniViolet .. ' :weight bold',
          REJECTED = ':foreground ' .. k.fujiGray,
          SKIP = ':foreground ' .. k.sumiInk6,
        },
      }

      set_org_highlights()
      vim.api.nvim_create_autocmd('ColorScheme', {
        group = vim.api.nvim_create_augroup('OrgKanagawa', { clear = true }),
        callback = set_org_highlights,
      })

      -- Grey out the whole heading line for skipped entries
      vim.api.nvim_create_autocmd({ 'BufWinEnter', 'FileType' }, {
        group = vim.api.nvim_create_augroup('OrgSkippedHeading', { clear = true }),
        pattern = { '*.org', 'org' },
        callback = function()
          if vim.bo.filetype ~= 'org' or vim.w.org_skip_match then
            return
          end
          vim.w.org_skip_match = vim.fn.matchadd('OrgSkippedHeading', [[\v^\*+ SKIP>.*]])
        end,
      })

      -- Experimental LSP support
      vim.lsp.enable 'org'
    end,
  },

  {
    'nvim-orgmode/org-bullets.nvim',
    ft = { 'org' },
    dependencies = { 'nvim-orgmode/orgmode' },
    opts = {
      concealcursor = false, -- show raw stars on the cursor line
      symbols = {
        list = '•',
        headlines = { '◉', '○', '✸', '✿' },
        checkboxes = {
          half = { '◐', '@org.checkbox.halfchecked' },
          done = { '✓', '@org.keyword.done' },
          todo = { '○', '@org.keyword.todo' },
        },
      },
    },
  },
}
