-- Every keymap we define lives here. Plugin maps call require() inside a function,
-- which makes lazy.nvim load the plugin on first use.
-- Plugins' own default maps (mini.surround's sa/sd/sr, mini.move's Alt+hjkl, ...) are
-- changed in that plugin's config instead.
local map = vim.keymap.set

-- General
map('n', '<Esc>', '<cmd>nohlsearch<CR>')
map({ 'n', 'v' }, '<C-S-c>', '"+y', { desc = 'Copy to clipboard' })
-- Only in plain :terminal buffers. A global terminal map would hold back every <Esc> in lazygit
-- and yazi (they use it themselves) until timeoutlen passes; snacks terminals have their own double <Esc>
vim.api.nvim_create_autocmd('TermOpen', {
  group = vim.api.nvim_create_augroup('terminal-keymaps', { clear = true }),
  callback = function(ev)
    -- Plugins set their terminal's filetype right after it opens
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(ev.buf) or vim.bo[ev.buf].filetype ~= '' then return end
      map('t', '<Esc><Esc>', '<C-\\><C-n>', { buffer = ev.buf, desc = 'Exit terminal mode' })
    end)
  end,
})
-- Page scrolling: the cursor moves a page (half a page for <C-u>/<C-d>) and is centered; at the
-- start/end of the file it stops on the first/last line. Repeated presses go from where the
-- previous one is heading, not from the smooth scroll's (snacks.scroll) current frame, which lags.
-- Any other key (or a count) in between starts afresh from where the cursor is.
local last_page = {} ---@type table<integer, {buf:integer, tick:integer, view:table}>
local page_keys = {}
-- A running scroll animation only changes course when the top line moves. A press that only moves
-- the cursor would be undone by its last frame, so it's stopped first. Snacks sets virtualedit=all
-- and scrolloff=0 while animating and restores them when it stops itself; here that's done by hand.
local function stop_scroll_animation(win)
  if vim.wo[win].virtualedit ~= 'all' or vim.go.virtualedit == 'all' then return end
  Snacks.animate.del('scroll_' .. win)
  Snacks.animate.del('scroll_repeat_' .. win)
  vim.wo[win].virtualedit = vim.go.virtualedit
  vim.wo[win].scrolloff = vim.go.scrolloff
end
local function page(key)
  local down = key == '<PageDown>' or key == '<C-f>' or key == '<C-d>'
  local half = key == '<C-u>' or key == '<C-d>'
  return function()
    local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
    stop_scroll_animation(win)
    local last = last_page[win]
    if last and last.buf == buf and last.tick == vim.b.changedtick and vim.v.count == 0 then vim.fn.winrestview(last.view) end
    local height = vim.api.nvim_win_get_height(win)
    local lines = vim.v.count1 * math.max(1, half and vim.wo[win].scroll or height - 2)
    -- j/k step over closed folds; a count past the end stops on the last line
    vim.cmd(('keepjumps normal! %d%szz'):format(lines, down and 'j' or 'k'))
    last_page[win] = { buf = buf, tick = vim.b.changedtick, view = vim.fn.winsaveview() }
  end
end
for _, key in ipairs { '<PageUp>', '<PageDown>', '<C-b>', '<C-f>', '<C-u>', '<C-d>' } do
  map({ 'n', 'x' }, key, page(key))
  page_keys[vim.keycode(key)] = true
end
vim.on_key(function(_, typed)
  if typed and typed ~= '' and not page_keys[typed] and next(last_page) then last_page = {} end
end, vim.api.nvim_create_namespace 'page-scroll')
vim.api.nvim_create_autocmd('WinClosed', {
  group = vim.api.nvim_create_augroup('page-scroll', { clear = true }),
  callback = function(ev) last_page[tonumber(ev.match)] = nil end,
})
map('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Diagnostics to loclist' })
map('n', '<leader>n', function() Snacks.picker.notifications() end, { desc = 'Notification history' })
map('n', '<leader>z', function() Snacks.zen() end, { desc = 'Zen mode' })
map('n', '<leader>Z', function() Snacks.zen.zoom() end, { desc = 'Zoom window' })
-- Normal mode only: in terminals, ] and [ would wait for a second key (lazygit switches tabs with them)
map('n', ']]', function() Snacks.words.jump(vim.v.count1) end, { desc = 'Next reference' })
map('n', '[[', function() Snacks.words.jump(-vim.v.count1) end, { desc = 'Previous reference' })

-- Flash: <leader>j jumps to any visible spot (type its first chars, then the label shown there)
local flash = function(fn)
  return function() require('flash')[fn]() end
end
map({ 'n', 'x', 'o' }, '<leader>j', flash 'jump', { desc = 'Flash jump' })
map('c', '<C-s>', flash 'toggle', { desc = 'Toggle flash labels in search' })
map('n', 'gC', function() require('treesitter-context').go_to_context(vim.v.count1) end, { desc = 'Go to pinned context' })

-- Formatting (when it runs on save is decided in plugins/conform.lua)
map({ 'n', 'x' }, '<leader>f', function() require('conform').format { async = true } end, { desc = 'Format' })

-- Toggles. which-key shows each one's current state
local function toggle(key, name, get, set) Snacks.toggle.new({ id = name, name = name, get = get, set = set }):map(key) end
-- Ghost text is off by default in prose buffers (plugins/blink.lua). Where the buffer's default
-- differs from the global setting (or it was already overridden), the toggle only affects that buffer.
local function ghost_text() return require('blink.cmp.config').completion.ghost_text.enabled() end
toggle('<leader>tg', 'Ghost text', ghost_text, function(on)
  local override = vim.b.ghost_text
  vim.b.ghost_text = nil
  local buffer_default = ghost_text()
  vim.b.ghost_text = override
  if override ~= nil or buffer_default ~= (vim.g.ghost_text ~= false) then
    vim.b.ghost_text = on
  else
    vim.g.ghost_text = on
  end
end)
toggle('<leader>td', 'Completion docs', function() return require('blink.cmp.config').completion.documentation.auto_show end,
  function(on) require('blink.cmp.config').completion.documentation.auto_show = on end)
toggle('<leader>tf', 'Format on save', function() return vim.g.format_on_save ~= false end, function(on) vim.g.format_on_save = on end)
Snacks.toggle.inlay_hints():map '<leader>th'
Snacks.toggle.diagnostics():map '<leader>tx'
Snacks.toggle.option('wrap', { name = 'Wrap' }):map '<leader>tw'
Snacks.toggle.option('spell', { name = 'Spelling' }):map '<leader>ts'
Snacks.toggle.indent():map '<leader>ti'
Snacks.toggle.scroll():map '<leader>tS'
toggle('<leader>tc', 'Pinned context', function() return require('treesitter-context').enabled() end,
  function(on) require('treesitter-context')[on and 'enable' or 'disable']() end)
toggle('<leader>tm', 'Markdown rendering', function() return require('render-markdown').get() end,
  function(on) require('render-markdown').set(on) end)

-- Windows (move them with the built-in <C-w>H/J/K/L; Alt+hjkl moves lines)
map('n', '<leader>|', '<C-w>v', { desc = 'Split vertically' })
map('n', '<leader>-', '<C-w>s', { desc = 'Split horizontally' })
map('n', '<C-h>', '<C-w>h', { desc = 'Focus left' })
map('n', '<C-j>', '<C-w>j', { desc = 'Focus down' })
map('n', '<C-k>', '<C-w>k', { desc = 'Focus up' })
map('n', '<C-l>', '<C-w>l', { desc = 'Focus right' })

-- Files (yazi). Inside yazi: <F1> help, <C-v>/<C-x>/<C-t> open in split/tab, <C-s> grep here,
-- <C-q> selection to quickfix, <C-y> copy relative path
map({ 'n', 'x' }, '<leader>ee', '<cmd>Yazi<CR>', { desc = 'Yazi at current file' })
map('n', '<leader>ew', '<cmd>Yazi cwd<CR>', { desc = 'Yazi in working directory' })
map('n', '<leader>eR', '<cmd>Yazi toggle<CR>', { desc = 'Resume last yazi session' })
-- Rename/move the current file; imports and note links are updated (config/files.lua)
map('n', '<leader>er', function() require('config.files').rename() end, { desc = 'Rename file' })
map('n', '<leader>em', function() require('config.files').move_to_folder() end, { desc = 'Move file to folder' })

-- Search (snacks.picker). Inside a picker: <C-j>/<C-k> move, <Tab> mark, <C-q> marked to
-- quickfix, <C-s>/<C-v> open in split, <A-p> toggle preview, <A-h>/<A-i> hidden/ignored files
local pick = function(name, opts)
  return function() Snacks.picker[name](opts) end
end
map('n', '<leader>sf', pick 'files', { desc = 'Files' })
map('n', '<leader>sg', pick 'grep', { desc = 'Grep' })
map({ 'n', 'x' }, '<leader>sw', pick 'grep_word', { desc = 'Word under cursor / selection' })
map('n', '<leader>s/', pick 'grep_buffers', { desc = 'Grep open buffers' })
map('n', '<leader>/', pick 'lines', { desc = 'Lines in this buffer' })
map('n', '<leader><leader>', pick 'buffers', { desc = 'Buffers' })
map('n', '<leader>s.', pick 'recent', { desc = 'Recent files' })
map('n', '<leader>sh', pick 'help', { desc = 'Help' })
map('n', '<leader>sk', pick 'keymaps', { desc = 'Keymaps' })
map('n', '<leader>sc', pick 'commands', { desc = 'Commands' })
map('n', '<leader>sd', pick 'diagnostics', { desc = 'Diagnostics' })
-- Previews live; Esc goes back to kosm's theme. A picked theme lasts until kosm writes its colors again
map('n', '<leader>st', pick 'colorschemes', { desc = 'Themes' })
map('n', '<leader>sr', pick 'resume', { desc = 'Resume last search' })
map('n', '<leader>sn', pick('files', { cwd = vim.fn.stdpath 'config' }), { desc = 'Neovim config' })
map('n', '<leader>ss', pick 'pickers', { desc = 'All pickers' })
-- Replace (grug-far): in the selection's text, or empty in normal mode; <leader>sF limits it to this file
map('n', '<leader>sR', function() require('grug-far').open() end, { desc = 'Search and replace' })
map('x', '<leader>sR', function() require('grug-far').with_visual_selection() end, { desc = 'Search and replace selection' })
-- grug-far splits paths on spaces, so they're escaped (timestamped notes have spaces in their names)
map('n', '<leader>sF', function()
  require('grug-far').open { prefills = { paths = (vim.fn.expand '%:.':gsub(' ', '\\ ')) } }
end, { desc = 'Search and replace in file' })

-- Notes (obsidian.nvim). Work from anywhere: they use the current vault, or the last one used
local obsidian = function(cmd)
  return function()
    local vault = require('config.notes').current()
    if not vault then return vim.notify('No Obsidian vault found', vim.log.levels.WARN) end
    local ws = require('config.notes').activate(vault)
    if ws and ws ~= Obsidian.workspace then require('obsidian.workspace').set(ws) end
    vim.cmd('Obsidian ' .. cmd)
  end
end
map('n', '<leader>oo', obsidian 'quick_switch', { desc = 'Find note' })
map('n', '<leader>os', obsidian 'search', { desc = 'Search notes' })
map('n', '<leader>on', function() require('config.notes').new() end, { desc = 'New note' })
map('n', '<leader>ot', function() require('config.notes').new(true) end, { desc = 'New TODO (moves open tasks over)' })
map('n', '<leader>od', function() require('config.notes').todo() end, { desc = 'Latest TODO' })
map('n', '<leader>oN', obsidian 'new_from_template', { desc = 'New note from template' })
-- In vault notes: ]t [t step through TODO notes by date
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('notes-keymaps', { clear = true }),
  pattern = 'markdown',
  callback = function(args)
    if not require('config.notes').root(vim.api.nvim_buf_get_name(args.buf)) then return end
    map('n', ']t', function() require('config.notes').todo(1) end, { buffer = args.buf, desc = 'Next TODO note' })
    map('n', '[t', function() require('config.notes').todo(-1) end, { buffer = args.buf, desc = 'Previous TODO note' })
  end,
})
map('n', '<leader>ob', obsidian 'backlinks', { desc = 'Backlinks' })
map('n', '<leader>ol', obsidian 'links', { desc = 'Links in note' })
map('n', '<leader>og', obsidian 'tags', { desc = 'Tags' })
map('n', '<leader>op', obsidian 'paste_img', { desc = 'Paste image' })
map('n', '<leader>oT', obsidian 'template', { desc = 'Insert template' })

-- Bible (config/bible). <leader>bg: type a book, then a space switches to its verses in the same
-- prompt ("exo 3:14", "exo i am who"); <Tab> completes the book. <M-l>/<M-h> change the language
-- inside the pickers. References in notes ("Jn 3:16", "Јн 3, 16", "1 Kor 13:4-7 (el)"):
-- <CR>/gd follow, K shows every translation and the cross-references, gy yanks a quote, grr notes
-- citing it. In the Bible itself K/gy/grr work on the verse at the cursor (gy in visual: the selection).
local bible = function(fn, ...)
  local args = { ... }
  return function() require('config.bible')[fn](unpack(args)) end
end
local bible_picker = function(fn)
  return function() require('config.bible.picker')[fn]() end
end
map('n', '<leader>bb', bible_picker 'books', { desc = 'Books' })
map('n', '<leader>bg', bible_picker 'go', { desc = 'Go to verse' })
map('n', '<leader>bs', bible_picker 'search', { desc = 'Search text' })
map('n', '<leader>bl', bible 'select_lang', { desc = 'Language' })
-- The follower split follows the window you read in; it waits while you're in other files
map('n', '<leader>bp', function() require('config.bible.follow').toggle() end, { desc = 'Parallel translation split' })
map('n', '<leader>bP', function() require('config.bible.follow').select_lang() end, { desc = 'Parallel translation language' })
map('n', '<leader>bX', bible 'xrefs', { desc = 'Cross-references of this verse' })
map('n', '<leader>bR', bible 'select_xref_sources', { desc = 'Cross-reference sets shown' })
map('n', '<leader>bn', function() require('config.bible').normalize() end, { desc = 'Normalize references in note' })
map('x', '<leader>bn', function()
  local s, e = vim.fn.line 'v', vim.fn.line '.'
  vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'n', false)
  require('config.bible').normalize(math.min(s, e), math.max(s, e))
end, { desc = 'Normalize references in selection' })
-- Cross-references and footnotes are hidden like in a printed Bible; this shows them under the verses
toggle('<leader>bx', 'Bible cross-references', function() return require('config.bible').show_extras() end,
  function(on) require('config.bible').set_show_extras(on) end)
-- In Markdown: wraps obsidian.nvim's <CR> and the LSP's gd/grr/K, which still work off references.
-- Re-applied after obsidian.nvim and LSPs set their own buffer maps.
local function bible_keys(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= 'markdown' then return end
  local b = require 'config.bible'
  -- Only in a vault or repo with a Bible in it; elsewhere "Gen 3" or "Rom 2" aren't verses
  local name = vim.api.nvim_buf_get_name(buf)
  if not b.data.find(name) then return end
  if not b.data.locate(name) then b.highlight_refs(buf) end
  b.wrap_key(buf, 'n', '<CR>', function() return b.follow() end, 'Follow reference')
  b.wrap_key(buf, 'n', 'gd', function() return b.follow() end, 'Follow reference')
  b.wrap_key(buf, 'n', 'K', function() return b.hover() end, 'Verse in every translation')
  b.wrap_key(buf, 'n', 'grr', function() return b.backlinks() end, 'Notes citing this')
  b.wrap_key(buf, 'n', 'gy', function()
    if not (b.cursor_ref() or b.cursor_verse()) then return false end
    b.yank()
  end, 'Yank quote')
  b.wrap_key(buf, 'x', 'gy', function()
    if not b.cursor_verse() then return false end
    b.yank(true)
  end, 'Yank quote of verses')
  b.wrap_key(buf, 'n', '<C-w><CR>', function() return b.follow 'vsplit' end, 'Follow reference in split')
end
vim.api.nvim_create_autocmd({ 'FileType', 'BufEnter', 'LspAttach' }, {
  group = vim.api.nvim_create_augroup('bible-keymaps', { clear = true }),
  callback = function(args)
    vim.schedule(function() bible_keys(args.buf) end)
  end,
})

-- Debugging. F-keys while stepping; the view opens with the session
local dap = function(fn, ...)
  local args = { ... }
  return function() require('dap')[fn](unpack(args)) end
end
map('n', '<F5>', dap 'continue', { desc = 'Debug: start/continue' })
map('n', '<F10>', dap 'step_over', { desc = 'Debug: step over' })
map('n', '<F11>', dap 'step_into', { desc = 'Debug: step into' })
map('n', '<F12>', dap 'step_out', { desc = 'Debug: step out' })
map('n', '<leader>dc', dap 'continue', { desc = 'Start/continue' })
map('n', '<leader>db', dap 'toggle_breakpoint', { desc = 'Toggle breakpoint' })
map('n', '<leader>dB', function()
  vim.ui.input({ prompt = 'Condition: ' }, function(cond)
    if cond then require('dap').set_breakpoint(cond) end
  end)
end, { desc = 'Conditional breakpoint' })
map('n', '<leader>dC', dap 'run_to_cursor', { desc = 'Run to cursor' })
map('n', '<leader>dl', dap 'run_last', { desc = 'Rerun last' })
map('n', '<leader>dt', dap 'terminate', { desc = 'Stop' })
-- dap-view is set up when nvim-dap loads, so require that first
local view = function(fn)
  return function()
    require 'dap'
    require('dap-view')[fn]()
  end
end
map({ 'n', 'x' }, '<leader>dw', view 'add_expr', { desc = 'Watch expression' })
map('n', '<leader>dv', view 'toggle', { desc = 'Toggle debug view' })
map({ 'n', 'x' }, '<leader>dh', view 'hover', { desc = 'Value under cursor' })

-- Indent
local indent = function(...)
  local args = { ... }
  return function() require('config.indent').set(unpack(args)) end
end
map('n', '<leader>i2', indent(2), { desc = 'Indent width 2' })
map('n', '<leader>i4', indent(4), { desc = 'Indent width 4' })
map('n', '<leader>i8', indent(8), { desc = 'Indent width 8' })
map('n', '<leader>it', function() require('config.indent').toggle_tabs() end, { desc = 'Toggle tabs/spaces' })
map('n', '<leader>ig', '<cmd>GuessIndent<CR>', { desc = 'Guess indent from file' })
map('n', '<leader>ir', '<cmd>retab!<CR>', { desc = 'Convert file to current tabs/spaces' })

-- LSP. Built in: grn rename, gra code action, K hover, <C-s> signature help (insert).
-- The jumps below replace the built-in quickfix versions with pickers.
vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('lsp-keymaps', { clear = true }),
  callback = function(args)
    local function bmap(lhs, rhs, desc) map('n', lhs, rhs, { buffer = args.buf, desc = desc }) end
    bmap('gd', pick 'lsp_definitions', 'Go to definition')
    bmap('gD', pick 'lsp_declarations', 'Go to declaration')
    bmap('grr', pick 'lsp_references', 'References')
    bmap('gri', pick 'lsp_implementations', 'Implementations')
    bmap('grt', pick 'lsp_type_definitions', 'Type definition')
    bmap('gO', pick 'lsp_symbols', 'Symbols in file')
    bmap('gW', pick 'lsp_workspace_symbols', 'Symbols in workspace')
  end,
})

-- Typst
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('typst-keymaps', { clear = true }),
  pattern = 'typst',
  callback = function(args)
    map('n', '<leader>tp', '<cmd>TypstPreviewToggle<CR>', { buffer = args.buf, desc = 'Toggle Typst preview' })
  end,
})

-- Git. Hunks (mini.diff): [h ]h jump, gh/gH apply/reset (works with motions, e.g. ghgh).
-- Inside CodeDiff: ]c [c hunks, ]f [f files, t side-by-side/inline, - stage, g? help
-- Repo of the current file, else of the cwd
local function git_root()
  local file = vim.bo.buftype == '' and vim.api.nvim_buf_get_name(0) or ''
  return vim.fs.root(file ~= '' and vim.fs.dirname(file) or vim.fn.getcwd(), '.git')
end
-- CodeDiff reads submodules as files and errors on them, so their paths are left out
local function codediff(...)
  local root = git_root()
  if not root then return vim.notify('Not in a git repository', vim.log.levels.WARN) end
  local args = { '--repo', root, ... }
  local subs = vim.fn.systemlist { 'git', '-C', root, 'config', '--file', '.gitmodules', '--get-regexp', '\\.path$' }
  if vim.v.shell_error == 0 and #subs > 0 then
    vim.list_extend(args, { '--', '.' })
    for _, line in ipairs(subs) do table.insert(args, ':(exclude)' .. line:match '%S+$') end
  end
  vim.cmd.CodeDiff(args)
end
map('n', '<leader>gg', function() Snacks.lazygit() end, { desc = 'Lazygit' })
map('n', '<leader>gd', codediff, { desc = 'Diff changes (and resolve conflicts)' })
map('n', '<leader>gh', '<cmd>CodeDiff history %<CR>', { desc = 'History of this file' })
map('x', '<leader>gh', ':CodeDiff history<CR>', { desc = 'History of these lines' })
map('n', '<leader>gH', '<cmd>CodeDiff history<CR>', { desc = 'History of the repo' })
-- Pick one commit to see its changes, or mark two with <Tab> to diff them against each other
map('n', '<leader>gc', function()
  Snacks.picker.git_log {
    title = 'Commit (mark two with Tab to compare)',
    cwd = git_root(),
    confirm = function(picker)
      local items = picker:selected { fallback = true }
      picker:close()
      if #items == 0 then return end
      -- The log lists newest first, so a higher idx is older
      table.sort(items, function(a, b) return a.idx > b.idx end)
      local old, new = items[1].commit, items[#items].commit
      if old == new then old = new .. '^' end
      codediff(old, new)
    end,
  }
end, { desc = 'Diff commits' })
map({ 'n', 'x' }, '<leader>gB', function() Snacks.gitbrowse() end, { desc = 'Open in browser' })
map({ 'n', 'x' }, '<leader>gY', function()
  Snacks.gitbrowse { open = function(url) vim.fn.setreg('+', url) end, notify = false }
end, { desc = 'Copy browser URL' })
map('n', '<leader>go', function() MiniDiff.toggle_overlay() end, { desc = 'Toggle inline diff' })
map({ 'n', 'x' }, '<leader>gb', function() MiniGit.show_at_cursor() end, { desc = 'Blame/commit at cursor' })
