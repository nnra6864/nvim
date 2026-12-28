local group = vim.api.nvim_create_augroup('config', { clear = true })

vim.api.nvim_create_autocmd('TextYankPost', {
  group = group,
  desc = 'Highlight yanked text',
  callback = function() vim.hl.on_yank() end,
})

-- Notes in Obsidian vaults save themselves like in the app: a second after typing stops, and
-- right away on leaving insert mode or the buffer, or when Neovim loses focus. Files outside vaults are untouched.
local timers = {}

local function in_vault(buf)
  if vim.b[buf].in_vault == nil then
    local name = vim.api.nvim_buf_get_name(buf)
    vim.b[buf].in_vault = vim.bo[buf].buftype == '' and name ~= '' and require('config.notes').root(name) ~= nil
  end
  return vim.b[buf].in_vault
end

local autosave

local function autosave_later(buf)
  timers[buf] = timers[buf] or vim.uv.new_timer()
  timers[buf]:start(1000, 0, vim.schedule_wrap(function() autosave(buf) end))
end

function autosave(buf)
  if not vim.api.nvim_buf_is_valid(buf) or not vim.bo[buf].modified or not in_vault(buf) then return end
  if vim.bo[buf].readonly or not vim.bo[buf].modifiable then return end
  local ok, err = pcall(vim.api.nvim_buf_call, buf, function() vim.cmd 'silent lockmarks update' end)
  if ok then return end
  -- Neovim refuses to write (E565) while a mapping is waiting for a key, like `di` before its bracket
  if tostring(err):find('E565:', 1, true) then return autosave_later(buf) end
  vim.notify('Autosave failed: ' .. err, vim.log.levels.WARN)
end

vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI' }, {
  group = group,
  desc = 'Autosave vault notes after typing stops',
  callback = function(ev)
    if in_vault(ev.buf) then autosave_later(ev.buf) end
  end,
})

vim.api.nvim_create_autocmd({ 'InsertLeave', 'BufLeave', 'FocusLost' }, {
  group = group,
  desc = 'Autosave vault notes',
  callback = function(ev) autosave(ev.buf) end,
})

vim.api.nvim_create_autocmd({ 'BufFilePost', 'BufWipeout' }, {
  group = group,
  desc = 'Forget autosave state of renamed or closed buffers',
  callback = function(ev)
    if ev.event == 'BufFilePost' then vim.b[ev.buf].in_vault = nil end
    if ev.event == 'BufWipeout' and timers[ev.buf] then
      timers[ev.buf]:close()
      timers[ev.buf] = nil
    end
  end,
})

vim.api.nvim_create_autocmd('BufReadPost', {
  group = group,
  desc = 'Reopen files where the cursor was last time',
  callback = function(ev)
    -- Commit messages and the like start fresh each time
    if vim.bo[ev.buf].buftype ~= '' or vim.tbl_contains({ 'gitcommit', 'gitrebase' }, vim.bo[ev.buf].filetype) then return end
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then pcall(vim.api.nvim_win_set_cursor, 0, mark) end
  end,
})

vim.api.nvim_create_autocmd({ 'BufNewFile', 'BufReadPost' }, {
  group = group,
  pattern = '*.md',
  desc = 'Start new vault notes from the note template',
  callback = function(ev) require('config.notes').fill(ev.buf) end,
})

-- When Neovim exits because its terminal went away (a killed tuios session), its buffers are
-- already half unloaded while the LSP servers shut down. Anything that touches one then (which-key,
-- the statusline redrawing) reads it in again, which resets the cursor, and that reset position is
-- what gets saved for next time. So the state is saved as soon as the terminal goes, while the
-- cursors are still right, and the save on exit is skipped.
vim.api.nvim_create_autocmd('UILeave', {
  group = group,
  desc = 'Save cursor positions before exiting with the terminal',
  callback = function()
    if #vim.api.nvim_list_uis() > 0 or vim.o.shada == '' then return end
    vim.cmd.wshada()
    local shada = vim.o.shada
    vim.o.shada = ''
    -- A UI that detaches without Neovim exiting (--remote-ui) gets the save on exit back
    vim.api.nvim_create_autocmd('UIEnter', { group = group, once = true, callback = function() vim.o.shada = shada end })
  end,
})

-- The file history (v:oldfiles, which picks the note to reopen) and cursor positions normally
-- reach disk only on exit. When Neovim gets killed outright (tuios crashing), the files opened
-- since the last save are lost and the next start lands a note or two back. So it's saved each
-- time a file is opened or Neovim loses focus, too. The note opened last in a vault is also
-- saved on its own (see notes.remember_note), since the history can't always order notes
-- switched between within a second.
vim.api.nvim_create_autocmd({ 'BufEnter', 'FocusLost' }, {
  group = group,
  desc = 'Save the file history as files are opened',
  callback = function(ev)
    local name = vim.api.nvim_buf_get_name(ev.buf)
    if vim.bo[ev.buf].buftype ~= '' or name == '' then return end
    if ev.event == 'BufEnter' and name:match '%.md$' then require('config.notes').remember_note(name) end
    if vim.v.vim_did_enter == 0 or vim.o.shada == '' then return end
    -- After the BufEnter work is done, so the cursor it saves is where the file was reopened
    vim.schedule(function() pcall(vim.cmd.wshada) end)
  end,
})

-- `nvim` with no files, inside a vault, opens the note open last time, like the Obsidian app
-- (or, with no history in that vault, the note edited last)
vim.api.nvim_create_autocmd('VimEnter', {
  group = group,
  desc = 'Open the last opened note when starting in a vault',
  -- So the note's own autocmds (filetype, obsidian.nvim) run
  nested = true,
  callback = function()
    if vim.fn.argc() > 0 or vim.api.nvim_buf_get_name(0) ~= '' or vim.bo.modified or vim.bo.buftype ~= '' then return end
    local notes = require 'config.notes'
    local vault = notes.root(vim.fn.getcwd())
    local note = vault and (notes.last_opened(vault) or notes.last_edited(vault))
    if note then vim.cmd.edit(vim.fn.fnameescape(note)) end
  end,
})

-- Opening a directory (`nvim .`, `:e dir/`) runs open_directory instead of showing a listing.
-- Change it to pick something else, e.g. `require('yazi').yazi(nil, dir)` for yazi,
-- or `vim.cmd.lcd(dir)` first to also make it the working directory
vim.g.loaded_netrwPlugin = 1

local function open_directory(dir) Snacks.picker.files { cwd = dir } end

vim.api.nvim_create_autocmd('BufEnter', {
  group = group,
  desc = 'Open directories with open_directory',
  callback = function(ev)
    local dir = vim.api.nvim_buf_get_name(ev.buf)
    -- BufEnter can fire more than once for the same directory buffer; open it only the first time
    if vim.b[ev.buf].directory_opened or dir == '' or vim.fn.isdirectory(dir) == 0 then return end
    vim.b[ev.buf].directory_opened = true
    -- The empty directory buffer goes away once a picked file replaces it
    vim.bo[ev.buf].bufhidden = 'wipe'
    vim.schedule(function() open_directory(vim.fs.normalize(dir)) end)
  end,
})
