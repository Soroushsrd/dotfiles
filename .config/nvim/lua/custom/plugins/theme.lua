return {
  -- Colorschemes load on demand: lazy.nvim loads one when :colorscheme names it
  { 'loctvl842/monokai-pro.nvim', lazy = true },
  { 'EdenEast/nightfox.nvim', lazy = true },
  { 'sainnhe/sonokai', lazy = true },
  { 'folke/tokyonight.nvim', lazy = true },
  { 'scottmckendry/cyberdream.nvim', name = 'cyberdream', lazy = true },
  { 'rebelot/kanagawa.nvim', name = 'kanagawa', lazy = true },
  { 'maxmx03/solarized.nvim', name = 'solarized', lazy = true },

  -- Themery itself
  {
    'zaldih/themery.nvim',
    lazy = false,
    priority = 1000,
    dependencies = { 'RRethy/base16-nvim' },
    config = function()
      -- Sonokai paints the focused tab (TabLineSel) with a bright red background,
      -- which makes cokeline's red "has errors" filename unreadable. Replace it
      -- with muted greys from the active sonokai style's own palette.
      vim.api.nvim_create_autocmd('ColorScheme', {
        group = vim.api.nvim_create_augroup('SonokaiTabline', { clear = true }),
        pattern = 'sonokai',
        callback = function()
          local conf = vim.fn['sonokai#get_configuration']()
          local p = vim.fn['sonokai#get_palette'](conf.style, conf.colors_override)
          vim.api.nvim_set_hl(0, 'TabLine', { fg = p.grey[1], bg = p.bg1[1] })
          vim.api.nvim_set_hl(0, 'TabLineSel', { fg = p.fg[1], bg = p.bg4[1], bold = true })
        end,
      })

      local themes = {
        -- Monokai Pro (Classic, Transparent)
        {
          name = 'Monokai Pro Classic',
          colorscheme = 'monokai-pro',
          before = [[
            require('monokai-pro').setup {
              transparent_background = true,
              filter = 'classic',
              dim_inactive= false,
              background_clear = {
                "neo-tree",
                "bufferline",
                'telescope'
              }
            }
          ]],
        },
        -- Cyberdream
        {
          name = 'Cyberdream',
          colorscheme = 'cyberdream',
          before = [[
            require('cyberdream').setup({
              italic_comments = true,
              cache = true,
              transparent = true,
            })
          ]],
        },

        -- Nightfox: Duskfox
        {
          name = 'Duskfox',
          colorscheme = 'duskfox',
          before = [[
            require('nightfox').setup {
              options = {
                transparent = false,
                terminal_colors = true,
                dim_inactive = false,
                module_default = true,
              },
            }
          ]],
        },

        {
          name = 'Terafox',
          colorscheme = 'terafox',
          before = [[
            require('nightfox').setup {
              options = {
                transparent = false,
                terminal_colors = true,
                dim_inactive = false,
                module_default = true,
              },
            }
          ]],
        },
        {
          name = 'Nightfox',
          colorscheme = 'nightfox',
          before = [[
            require('nightfox').setup {
              options = {
                transparent = false,
                terminal_colors = true,
                dim_inactive = false,
                module_default = true,
              },
            }
          ]],
        },
        {
          name = 'Kanagawa',
          colorscheme = 'kanagawa',
          before = [[
          require('kanagawa').setup {
            theme = "wave",
            transparent = false,
            background = {
              dark = "wave",
            },
            colors = {
              theme = {
                all = {
                  ui = {
                    bg_gutter = "none",
                  },
                },
              },
            },
          }
        ]],
        },
        -- Sonokai variants
        {
          name = 'Sonokai Atlantis',
          colorscheme = 'sonokai',
          before = [[
            vim.o.termguicolors = true
            vim.g.sonokai_transparent_background = 1
            vim.g.sonokai_float_style = 'dim'
            vim.g.sonokai_menu_selection_background = 'green'
            vim.g.sonokai_style = 'atlantis'
            vim.g.sonokai_enable_italic = 1
            vim.g.sonokai_better_performance = 1
          ]],
          after = [[ vim.o.background = 'dark' ]],
        },
        {
          name = 'Sonokai Maia',
          colorscheme = 'sonokai',
          before = [[
            vim.o.termguicolors = true
            vim.g.sonokai_style = 'maia'
            vim.g.sonokai_transparent_background = 1
            vim.g.sonokai_float_style = 'dim'
            vim.g.sonokai_menu_selection_background = 'green'
            vim.g.sonokai_enable_italic = 1
            vim.g.sonokai_better_performance = 1
          ]],
          after = [[ vim.o.background = 'dark' ]],
        },
        {
          name = 'Sonokai Andromeda',
          colorscheme = 'sonokai',
          before = [[
            vim.o.termguicolors = true
            vim.g.sonokai_style = 'andromeda'
            vim.g.sonokai_transparent_background = 1
            vim.g.sonokai_float_style = 'dim'
            vim.g.sonokai_menu_selection_background = 'green'
            vim.g.sonokai_enable_italic = 1
            vim.g.sonokai_better_performance = 1
          ]],
          after = [[ vim.o.background = 'dark' ]],
        },
        {
          name = 'solarized',
          colorscheme = 'solarized',
          before = [[
            require('solarized').setup {
              variant = 'winter',
              styles = {
                comments = { italic = true },
                keywords = { bold = true },
                functions = { bold = true },
                types = { italic = true },
                parameters = { italic = true },
                statements = { bold = true },
              },
            }
          ]],
          after = [[
            vim.o.background = 'dark'
            vim.o.termguicolors = true
          ]],
        },
        {
          name = 'Dawnfox',
          colorscheme = 'dawnfox',
          before = [[
            require('nightfox').setup {
              options = {
                transparent = false,
                terminal_colors = true,
                dim_inactive = false,
                module_default = true,
              },
            }
          ]],
        },
      }

      require('themery').setup {
        themes = themes,
        livePreview = true,
      }
    end,
  },
}
