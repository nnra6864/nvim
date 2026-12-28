-- In notes: <CR> follows a link or cycles a checkbox, ]o [o jump between links, and the
-- usual LSP keys work on notes: gd follow link, grr backlinks, grn rename note (updates
-- every link to it), gra note actions (extract, move, merge, insert template, ...)
return {
  -- Fork: upstream main plus the PRs waiting there (tag completion, faster [[Note#heading);
  -- tracks a branch, since upstream release tags would skip the fork's commits
  'nnra6864/obsidian.nvim',
  branch = 'main',
  cmd = 'Obsidian',
  -- Loads for Markdown files inside a vault (any folder with .obsidian), never outside one
  init = function()
    vim.api.nvim_create_autocmd({ 'BufReadPre', 'BufNewFile' }, {
      group = vim.api.nvim_create_augroup('obsidian-vault', { clear = true }),
      pattern = '*.md',
      callback = function(ev)
        local notes = require 'config.notes'
        local vault = notes.root(ev.match)
        if vault then notes.activate(vault) end
      end,
    })
  end,
  ---@module 'obsidian'
  ---@type obsidian.config
  opts = {
    legacy_commands = false,
    -- The vault being opened; more are added as they're opened (config/notes.lua)
    workspaces = { { path = function() return require('config.notes').current() end } },
    picker = { name = 'snacks.picker' },
    -- Rendering is left to render-markdown, which also covers Markdown outside vaults
    ui = { enabled = false },
    -- A named note ([[PurrNet]]) gets exactly that name, an unnamed one the current time. The note
    -- template, and template and attachment folders, come from each vault's settings (config/notes.lua)
    note_id_func = function(title) return title or os.date '%Y-%m-%d %H-%M' end,
    frontmatter = { enabled = false },
    -- <CR> toggles a checkbox like the Obsidian app, instead of cycling through ~ ! > first
    checkbox = { order = { ' ', 'x' } },
    link = { auto_update = true },
    -- Indexes the vault once (in stdpath('cache'), updated as notes change), like the Obsidian
    -- app; without it [[ completion reads every matching note on every keystroke
    cache = { enabled = true },
    -- Suggest notes and tags from the first letter (default: 2)
    completion = { min_chars = 1 },
  },
}
