-- RSS reader, replacing elfeed. Feed list ported from ~/.config/emacs/lisp/init-tools.el.
-- Requires Neovim 0.12, curl, pandoc, tar, tree-sitter-cli; run :checkhealth feed.

local parsers = { 'xml', 'html', 'markdown', 'markdown_inline' }

local function f(url, ...)
  return { url, tags = { ... } }
end

-- Works around three feed.nvim bugs:
--  * its If-None-Match/If-Modified-Since headers are wrapped in literal quotes, so servers
--    ignore them and every update downloads every feed in full
--  * a 304 reply that omits those values erases the saved ones
--  * tree-sitter-xml rejects CDATA text ending in `]`, like WordPress's `[...]` excerpts
local function patch_curl()
  local curl = require 'feed.curl'
  local get = curl.get
  curl.get = function(url, opts, cb)
    opts = vim.tbl_extend('force', {}, opts or {})
    local cmds = vim.list_extend({}, opts.cmds or {})
    if opts.etag then
      vim.list_extend(cmds, { '-H', 'If-None-Match: ' .. opts.etag })
    end
    if opts.last_modified then
      vim.list_extend(cmds, { '-H', 'If-Modified-Since: ' .. opts.last_modified })
    end
    local etag, last_modified = opts.etag, opts.last_modified
    opts.cmds, opts.etag, opts.last_modified = cmds, nil, nil
    return get(url, opts, cb and function(err, res)
      if res and res.status == 304 then
        res.etag = res.etag or etag
        res.last_modified = res.last_modified or last_modified
      elseif res and res.stdout then
        res.stdout = res.stdout:gsub('%]%]%]>', '&#93;]]>')
      end
      cb(err, res)
    end)
  end
end

-- Used instead of `:Feed update`, which updates from a second Neovim that rewrites the
-- tags file and can undo articles marked read meanwhile.
local updating = false
local function update_feeds()
  if updating then
    return
  end
  local db = require 'feed.db'
  local utils = require 'feed.utils'
  local urls = utils.feedlist(db.feeds, false)
  local done, failed = 0, {}
  updating = #urls > 0

  for _, url in ipairs(urls) do
    require('feed.fetch').update_feed(url, { force = false }, function(err)
      done = done + 1
      if err then
        table.insert(failed, ('%s: %s'):format(url, tostring(err):match '[^\r\n]+'))
      end
      local finished = done == #urls
      vim.g.feed_progress = not finished and ('Updating %d/%d'):format(done, #urls) or nil
      vim.cmd.redrawstatus()
      if finished then
        updating = false
        -- Not before the end: refreshing reloads the database and loses unsaved feed state
        if utils.in_index() then
          require('feed.ui').refresh()
        end
        local msg = ('Updated %d/%d feeds'):format(#urls - #failed, #urls)
        if #failed > 0 then
          msg = msg .. '\nFailed:\n' .. table.concat(failed, '\n')
        end
        vim.notify(msg, #failed > 0 and vim.log.levels.WARN or vim.log.levels.INFO, { title = 'Feeds' })
      end
    end)
  end
end

return {
  'neo451/feed.nvim',
  cmd = 'Feed',
  dependencies = { 'nvim-treesitter/nvim-treesitter' },
  init = function()
    -- Open the article list straight away and fetch new articles in the background
    vim.keymap.set('n', '<leader>rf', function()
      vim.cmd 'Feed index'
      update_feeds()
    end, { desc = '[R]SS [F]eeds' })
  end,
  config = function()
    -- feed.nvim needs these parsers; no-op if already installed.
    require('nvim-treesitter').install(parsers)

    local title_width = 60 -- title is no longer the last column, so it needs a fixed width

    patch_curl()
    require('feed.commands').update.impl = update_feeds -- `R` in the list, and :Feed update

    require('feed').setup {
      -- Compress, and give up on stalled feeds. Retries only cover quick failures: a retry
      -- after a partial download would append to the first attempt's output.
      curl_params = { '--compressed', '--max-time', '60', '--retry', '2', '--retry-max-time', '25' },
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
        -- compilers / LLVM / PLT
        f('https://xania.org/feed', 'compilers', 'cpp'),
        f('https://blog.regehr.org/feed', 'compilers', 'undefined-behavior'),
        f('https://mcyoung.xyz/atom.xml', 'compilers', 'llvm'),
        f('https://blog.yossarian.net/feed.xml', 'compilers', 'llvm', 'security'),
        f('https://eli.thegreenplace.net/feeds/all.atom.xml', 'compilers', 'low-level'),
        f('https://www.cs.cornell.edu/~asampson/blog.xml', 'compilers', 'plt'),
        f('https://www.sophiajt.com/atom.xml', 'compilers', 'rust'),
        f('https://www.philipzucker.com/feed.xml', 'plt', 'category-theory'),
        f('https://lambdaland.org/index.xml', 'plt', 'scheme'),
        f('https://bernsteinbear.com/feed.xml', 'compilers', 'plt'),
        f('https://wingolog.org/feed/atom', 'compilers', 'plt'),
        f('https://lobste.rs/t/compilers.rss', 'compilers', 'aggregator'),

        -- rust / systems
        f('https://fasterthanli.me/index.xml', 'rust', 'systems'),
        f('https://matklad.github.io/feed.xml', 'rust', 'ide', 'compilers'),
        f('https://without.boats/index.xml', 'rust', 'async'),
        f('https://cliffle.com/rss.xml', 'rust', 'embedded', 'systems'),
        f('https://blog.rust-lang.org/feed.xml', 'rust', 'official'),
        f('https://this-week-in-rust.org/rss.xml', 'rust', 'news'),
        f('https://www.ralfj.de/blog/feed.xml', 'rust', 'unsafe', 'semantics'),
        f('https://smallcultfollowing.com/babysteps/atom.xml', 'rust', 'language-design'),
        f('https://cetra3.github.io/rss.xml', 'rust', 'blog'),
        f('https://elijahpotter.dev/rss.xml', 'rust', 'blog'),

        -- low-level / performance
        f('https://lemire.me/blog/feed/atom/', 'performance', 'simd'),
        f('https://travisdowns.github.io/feed.xml', 'performance', 'cpu'),
        f('https://easyperf.net/feed.xml', 'performance', 'cpu'),
        f('https://danluu.com/atom.xml', 'systems', 'performance'),
        f('https://nullprogram.com/feed/', 'c', 'systems'),

        -- c++
        f('https://www.modernescpp.com/index.php/feed/', 'cpp'),
        f('https://artificial-mind.net/feed.xml', 'cpp', 'graphics'),
        f('https://herbsutter.com/feed/', 'cpp'),
        f('https://devblogs.microsoft.com/cppblog/feed/', 'cpp', 'msvc'),
      },
    }
  end,
}
