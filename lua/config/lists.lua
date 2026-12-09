-- Obsidian-style lists and quotes in markdown, text and git commits:
--   <CR>    continues the line's item: - / * / + / - [ ] (a checked box continues unchecked) /
--           1. -> 2. (later items renumber) / > quotes and callouts, lists inside quotes too.
--           Mid-line, the rest of the line moves into the new item.
--           On an empty item it outdents, then removes the marker; on an empty > line it leaves the quote
--   <S-CR>  new line inside the same item: no marker, aligned with the item's text, quote kept
--   o       like <CR> at the end of the line
--   p / P   several lines of characters put on a quote line all go into the quote (so does a terminal paste)
-- Inside a fenced code block they're plain again: there - and > belong to the code.
-- In any filetype, <CR> in ```lua|``` splits it into a code block with the cursor inside.
-- <CR> is wired through blink.cmp (plugins/blink.lua), so an open completion menu is accepted first.
local M = {}

--- True when the cursor is between a fence's ```<language> and the closing ``` on the same line
function M.in_fence_pair()
  local line, col = vim.api.nvim_get_current_line(), vim.fn.col '.' - 1
  return line:sub(1, col):match '```[%w_+#.-]*$' ~= nil and line:sub(col + 1) == '```'
end

--- ```lua|``` -> ```lua / | / ```, inside the line's quote and list item
function M.split_fence()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local before = vim.api.nvim_get_current_line():sub(1, col)
  -- Quote markers and indent stay, a list marker becomes spaces
  local indent = before:match('^(.-)```'):gsub('[^%s>]', ' ')
  vim.api.nvim_buf_set_lines(0, row - 1, row, false, { before, indent, indent .. '```' })
  vim.api.nvim_win_set_cursor(0, { row + 1, #indent })
end

M.filetypes = { markdown = true, text = true, gitcommit = true }

--- True when `s`, the text before a fence's ```, is only a quote, indent and list marker
function M.fence_prefix(s) return s:gsub('^[%s>]*', ''):gsub('^[-*+] ', ''):gsub('^%d+[.)] ', '') == '' end

--- True when the cursor line is inside a fenced code block (in Markdown, unless `any_filetype`)
function M.in_code_block(any_filetype)
  if not any_filetype and vim.bo.filetype ~= 'markdown' then return false end
  local open = false
  for _, l in ipairs(vim.api.nvim_buf_get_lines(0, 0, vim.fn.line '.' - 1, false)) do
    local prefix = l:match '^(.-)```'
    if prefix and M.fence_prefix(prefix) then open = not open end
  end
  return open
end

--- Splits a line into its quote prefix ("> ", "> > ", may include the indent after it), indent,
--- list marker and text. nil when it's neither quoted nor a list item
local function parse(line)
  local quote, rest = line:match '^(%s*>[> ]*)(.*)$'
  quote, rest = quote or '', rest or line
  local indent, marker, text = rest:match '^(%s*)([-*+] %[.%] ?)(.*)$'
  local num
  if not indent then
    indent, marker, text = rest:match '^(%s*)([-*+] )(.*)$'
  end
  if not indent then
    indent, num, marker, text = rest:match '^(%s*)(%d+)([.)] )(.*)$'
    if num then marker = num .. marker end
  end
  if not indent then
    if quote == '' then return nil end
    indent, marker, text = '', '', rest
  end
  return { quote = quote, indent = indent, marker = marker, text = text, num = tonumber(num) }
end

local function next_marker(p)
  if p.num then return (p.num + 1) .. p.marker:sub(#tostring(p.num) + 1) end
  return (p.marker:gsub('%[.%]', '[ ]'))
end

--- After the item numbered p.num at `row`, renumbers its following siblings (nested lines are skipped)
local function renumber(row, p)
  local n = p.num
  local depth = #p.quote + #p.indent
  for r = row + 1, vim.api.nvim_buf_line_count(0) do
    local line = vim.fn.getline(r)
    local q = parse(line)
    local q_depth = q and #q.quote + #q.indent or #line:match '^%s*'
    if q and q.num and q_depth == depth then
      n = n + 1
      local fixed = q.quote .. q.indent .. n .. q.marker:sub(#tostring(q.num) + 1) .. q.text
      if fixed ~= line then vim.fn.setline(r, fixed) end
    elseif line:match '^%s*$' or q_depth <= depth then
      break
    end
  end
end

local function set_line_and_cursor(row, lines, col)
  vim.api.nvim_buf_set_lines(0, row - 1, row, false, lines)
  vim.api.nvim_win_set_cursor(0, { row + #lines - 1, col })
end

--- True when <CR> on the current line is ours to handle (blink.cmp asks before falling back)
function M.handles()
  -- In code, - and > are the code's own
  if not M.filetypes[vim.bo.filetype] or M.in_code_block() then return false end
  local p = parse(vim.api.nvim_get_current_line())
  -- Only past the marker; with the cursor inside the prefix, <CR> stays a plain newline
  return p ~= nil and vim.fn.col '.' - 1 >= #p.quote + #p.indent + #p.marker
end

--- <CR>, or <S-CR> when `same_item`. Call only when M.handles() (or as <S-CR>, which falls back itself).
--- `at_end` splits at the end of the line instead of the cursor
function M.newline(same_item, at_end)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if at_end then col = #line end
  local p = parse(line)
  if not p then return vim.api.nvim_feedkeys(vim.keycode '<CR>', 'n', false) end
  local before, after = line:sub(1, col), line:sub(col + 1)

  if same_item then
    local prefix = p.quote .. p.indent .. string.rep(' ', vim.fn.strdisplaywidth(p.marker))
    return set_line_and_cursor(row, { before, prefix .. after }, #prefix)
  end

  if p.text:match '^%s*$' then
    if p.marker ~= '' and p.indent ~= '' then
      -- Empty nested item: one level out
      local indent = p.indent:sub(-1) == '\t' and p.indent:sub(1, -2) or p.indent:sub(1, math.max(0, #p.indent - vim.fn.shiftwidth()))
      local new = p.quote .. indent .. p.marker
      return set_line_and_cursor(row, { new }, #new)
    end
    -- Empty item: drop the marker; empty quote line: leave the quote
    local new = p.marker ~= '' and p.quote or ''
    return set_line_and_cursor(row, { new }, #new)
  end

  local prefix = p.quote .. p.indent .. (p.marker ~= '' and next_marker(p) or '')
  set_line_and_cursor(row, { before, prefix .. after }, #prefix)
  if p.num then renumber(row + 1, { quote = p.quote, indent = p.indent, num = p.num + 1 }) end
end

--- The quote ("> ", "> > ") that text inserted at the cursor lands in, or nil. `after`: it goes after
--- the cursor's character (p, a paste in normal mode) rather than before it
function M.paste_quote(after)
  if not M.filetypes[vim.bo.filetype] or M.in_code_block() then return nil end
  local line = vim.api.nvim_get_current_line()
  local quote = (line:match '^%s*>[> ]*' or ''):match '^.*>'
  if not quote then return nil end
  local at = vim.fn.col '.' - 1 + ((after and line ~= '') and 1 or 0)
  return at >= #quote and quote or nil
end

--- `lines` with every line after the first moved into `quote`
local function quoted(lines, quote)
  local out = { lines[1] }
  for i = 2, #lines do out[i] = lines[i] == '' and quote or quote .. ' ' .. lines[i] end
  return out
end

-- Pasting several lines into a quote (terminal paste, p/P) keeps them all in it
local paste, paste_into = vim.paste, nil
vim.paste = function(lines, phase)
  if phase == -1 or phase == 1 then
    local mode = vim.api.nvim_get_mode().mode
    paste_into = (mode == 'n' or mode:match '^[iR]') and M.paste_quote(mode == 'n') or nil
  end
  -- Each chunk of a streamed paste starts on the line the last one ended on
  if paste_into then lines = quoted(lines, paste_into) end
  return paste(lines, phase)
end

--- p/P of several lines of characters on a quote line
function M.put(after)
  local reg = vim.v.register
  local quote = vim.v.count1 == 1 and vim.fn.getregtype(reg) == 'v' and M.paste_quote(after)
  local lines = quote and vim.fn.getreg(reg, 1, true) --[[@as string[] ]]
  if not lines or #lines < 2 then return after and 'p' or 'P' end
  M.pending = quoted(lines, quote)
  return ('<Cmd>lua require("config.lists").put_pending(%s)<CR>'):format(after)
end

function M.put_pending(after)
  vim.api.nvim_put(M.pending, 'c', after, false)
  -- Like p of several lines: the cursor goes to the start of the new text
  vim.api.nvim_win_set_cursor(0, vim.api.nvim_buf_get_mark(0, '['))
end

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('lists', { clear = true }),
  pattern = vim.tbl_keys(M.filetypes),
  callback = function(ev)
    for _, key in ipairs { 'p', 'P' } do
      vim.keymap.set('n', key, function() return M.put(key == 'p') end, { buffer = ev.buf, expr = true, desc = 'Put (into the quote)' })
    end
    vim.keymap.set('i', '<S-CR>', function() M.newline(true) end, { buffer = ev.buf, desc = 'New line in this item' })
    vim.keymap.set('n', 'o', function()
      if not parse(vim.api.nvim_get_current_line()) or M.in_code_block() then return 'o' end
      -- Not A: a count (3o) would repeat the text typed after it on the same line
      return '<Cmd>lua require("config.lists").newline(false, true); vim.cmd.startinsert { bang = true }<CR>'
    end, { buffer = ev.buf, expr = true, desc = 'Next list item / quote line' })
  end,
})

return M
