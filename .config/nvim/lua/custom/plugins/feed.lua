-- RSS reader, replacing elfeed. Feed list ported from ~/.config/emacs/lisp/init-tools.el.
-- Requires Neovim 0.12, curl, pandoc, tar, tree-sitter-cli; run :checkhealth feed.

local parsers = { 'xml', 'html', 'markdown', 'markdown_inline' }

local function f(url, ...)
  return { url, tags = { ... } }
end

return {
  'neo451/feed.nvim',
  cmd = 'Feed',
  dependencies = { 'nvim-treesitter/nvim-treesitter' },
  init = function()
    vim.keymap.set('n', '<leader>rf', '<cmd>Feed<cr>', { desc = '[R]SS [F]eeds' })
  end,
  config = function()
    -- feed.nvim needs these parsers; no-op if already installed.
    require('nvim-treesitter').install(parsers)

    local title_width = 60 -- title is no longer the last column, so it needs a fixed width

    require('feed').setup {
      ui = {
        order = { 'date', 'title', 'feed', 'tags' },
        title = { width = title_width },
      },
      -- header row; must match ui.order or the column labels won't line up
      winbar = {
        order = { 'date', 'title', 'feed', 'tags', '%=%<', 'progress', 'query', 'last_updated' },
        title = { width = title_width },
      },
      feeds = {
        -- emacs
        f('https://irreal.org/blog/?feed=rss2', 'emacs', 'blog'),
        f('https://nullprogram.com/feed/', 'emacs', 'blog'),
        f('http://yummymelon.com/devnull/feeds/all.atom.xml', 'emacs', 'blog'),
        f('https://karthinks.com/index.xml', 'emacs', 'blog'),
        f('https://xania.org/rss/Coding', 'compilers', 'cpp'),
        f('https://xania.org/rss/Rust', 'compilers', 'rust'),

        -- compilers / LLVM / PLT
        f('https://blog.regehr.org/feed', 'compilers', 'undefined-behavior'),
        f('https://mcyoung.xyz/index.xml', 'compilers', 'llvm'),
        f('https://blog.yossarian.net/feed.xml', 'compilers', 'llvm', 'security'),
        f('https://eli.thegreenplace.net/feeds/all.atom.xml', 'compilers', 'low-level'),
        f('https://www.cs.cornell.edu/~asampson/blog/feed.xml', 'compilers', 'plt'),
        f('https://www.jntrnr.com/atom.xml', 'compilers', 'rust'),
        f('https://www.philipzucker.com/rss.xml', 'plt', 'category-theory'),
        f('https://lambdaland.org/index.xml', 'plt', 'scheme'),
        f('https://bernsteinbear.com/feed.xml', 'compilers', 'plt'),
        f('https://wingolog.org/feed/atom', 'compilers', 'plt'),
        f('https://lobste.rs/t/compilers.rss', 'compilers', 'aggregator'),

        -- rust / systems
        f('https://fasterthanli.me/index.xml', 'rust', 'systems'),
        f('https://matklad.github.io/feed.xml', 'rust', 'ide', 'compilers'),
        f('https://without.boats/index.xml', 'rust', 'async'),
        f('https://blog.cliffle.com/rss.xml', 'rust', 'embedded', 'systems'),
        f('https://blog.rust-lang.org/feed.xml', 'rust', 'official'),
        f('https://this-week-in-rust.org/rss.xml', 'rust', 'news'),
        f('https://www.ralfj.de/blog/feed.rss', 'rust', 'unsafe', 'semantics'),
        f('https://smallcultfollowing.com/babysteps/atom.xml', 'rust', 'language-design'),

        -- low-level / performance
        f('https://lemire.me/blog/feed/', 'performance', 'simd'),
        f('https://travisdowns.github.io/feed.xml', 'performance', 'cpu'),
        f('https://easyperf.net/blog/feed.xml', 'performance', 'cpu'),
        f('https://danluu.com/atom.xml', 'systems', 'performance'),

        -- c++
        f('https://www.modernescpp.com/index.php?format=feed&type=rss', 'cpp'),
        f('https://artificial-mind.net/blog/rss.xml', 'cpp', 'graphics'),
        f('https://herbsutter.com/feed/', 'cpp'),
        f('https://devblogs.microsoft.com/cppblog/feed/', 'cpp', 'msvc'),
      },
    }
  end,
}
