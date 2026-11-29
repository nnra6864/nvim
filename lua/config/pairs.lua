-- Auto-closing, on top of mini.pairs. Typing a closer before an existing one jumps over it.
-- Brackets: no pair when a word is right after the cursor (|word -> (word).
-- Quotes and backticks: a single one when
--   - a word is right after the cursor      |a  -> "a
--   - the line already has an unclosed one  "a| -> "a"
--   - (' only) a word is right before       don| -> don't   (not after a string prefix: f| -> f'')
-- otherwise they pair (a| -> a""). After a closing bracket they pair too: in code (char)| -> (char)''.
-- Prose is stricter: ' and " pair only where a quotation can start, which is at the start of the line or
-- after a space, an opening bracket, a dash and the like. Anywhere else it's an apostrophe or a closing quote:
--   [[Unreal Engine]]| -> [[Unreal Engine]]'s     **Bold**| -> **Bold**'s     café| -> café's
-- Prose is the filetypes below, and comments and strings in code. Fenced code blocks are code.
-- Prompts (pickers, inputs) never pair quotes: in pickers 'word and 'word' mean different things.
-- In Markdown, a \ inside `code` is literal, so `\` closes and pairing continues after it,
-- and ` in an empty span widens it: `|` -> ``|`` -> ```|```.
-- ``` at the start of a line (after any quote or list marker) opens a code block, ```|```
-- (<CR> after the language splits it, config/lists.lua), or closes the one already open.
local M = {}

local lists = require 'config.lists'

M.prose = { [''] = true, markdown = true, text = true, gitcommit = true, typst = true, tex = true, plaintex = true, help = true }

local function set(words)
  local res = {}
  for _, w in ipairs(words) do
    res[w] = true
  end
  return res
end
-- Words that ' opens a string right after
local prefixes = {
  python = set { 'r', 'b', 'u', 'f', 't', 'rb', 'br', 'rf', 'fr', 'rt', 'tr' },
  dart = set { 'r' },
  c = set { 'L', 'u', 'U', 'u8' },
  cpp = set { 'L', 'u', 'U', 'u8' },
}

--- True when `char` is part of a word, in any script
local function is_word(char)
  if #char <= 1 then return char:match '[%w_]' ~= nil end
  local class = vim.fn.charclass(char)
  return class == 2 or class > 3 -- 3 is emoji
end

local function last_char(s) return s:match '[%z\1-\127\194-\244][\128-\191]*$' or s:sub(-1) end
local function first_char(s) return s:match '^[%z\1-\127\194-\244][\128-\191]*' or '' end

local opens_after = set { '(', '[', '{', '-', '/', '=', ':', '+', '|', '–', '—', '…', '“', '‘', '„', '‚', '«', '‹', '¿', '¡' }

--- Prose: true when a quotation can start after `before`. Markup is looked through, so *| can, **bold**| can't
local function can_open(before)
  local char = last_char((before:gsub('[*_~`$"\']+$', '')))
  return char == '' or char:match '^%s$' ~= nil or char == '\u{a0}' or opens_after[char] ~= nil
end

--- Prose: true when a quotation opened with `q` is still open at the end of `s`. Apostrophes don't count
local function quote_open(s, q)
  local open, i = false, 1
  while i <= #s do
    local c = s:sub(i, i)
    if c == '\\' then
      i = i + 1
    elseif c == q then
      if not open then
        open = can_open(s:sub(1, i - 1))
      elseif q ~= "'" or not is_word(first_char(s:sub(i + 1))) then
        open = false
      end
    end
    i = i + 1
  end
  return open
end

--- 'comment' (and its start column on this line) or 'string' when the cursor is inside one. Needs a treesitter parser
local function prose_node()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  row = row - 1
  if col == 0 then return end
  local ok, parser = pcall(vim.treesitter.get_parser, 0, nil, { error = false })
  if not ok or not parser then return end
  local tree = (parser:parse() or {})[1]
  local node = tree and tree:root():descendant_for_range(row, col - 1, row, col)
  while node do
    local srow, scol, erow, ecol = node:range()
    local inside = erow > row or ecol > col
    local type = node:type()
    if type:find 'comment' then
      -- A line comment has no end to be inside of, so its very end counts
      if inside or not vim.api.nvim_get_current_line():sub(1, col):find '%*/$' then return 'comment', srow == row and scol or 0 end
    elseif inside and (type:find 'interpolation$' or type:find 'substitution$') then
      return -- code inside a string
    elseif inside and type:find 'string' then
      return 'string'
    end
    node = node:parent()
  end
end

--- Markdown code spans: outside them \ escapes, inside a run of N ` closes only on N `
local function in_code_span(s)
  local i, open = 1, nil
  while i <= #s do
    local c = s:sub(i, i)
    if c == '\\' and not open then
      i = i + 2
    elseif c == '`' then
      local run = #s:match('^`+', i)
      if not open then
        open = run
      elseif run == open then
        open = nil
      end
      i = i + run
    else
      i = i + 1
    end
  end
  return open ~= nil
end

local left = vim.keycode '<C-g>U<Left>'

local function quote(q)
  if vim.bo.buftype == 'prompt' then return q end
  local line, col = vim.api.nvim_get_current_line(), vim.fn.col '.' - 1
  local before, after = line:sub(1, col), line:sub(col + 1)
  local prev, next = last_char(before), first_char(after)
  local markdown = vim.bo.filetype == 'markdown'
  if q == '`' and after == '' and lists.fence_prefix((before:gsub('`*$', ''))) then
    -- The closing fence of an open block: typed as is
    if lists.in_code_block(true) then return q end
    -- Outside Markdown, ` then ` jumps over the pair, so the third one opens the block
    if not markdown and before:match '``$' then return '````' .. left:rep(3) end
  end
  -- Markdown: ` in an empty code span widens it, `|` -> ``|`` -> ```|``` (a code block at line start)
  if q == '`' and markdown then
    local run = #before:match '`*$'
    -- (only an opening run: in ``x`|` the run before the cursor is closing the span)
    if run > 0 and run == #after:match '^`*' and not in_code_span(before:sub(1, -run - 1)) then return '``' .. left end
  end
  if next == q then return MiniPairs.closeopen(q .. q, '..') end
  if prev == '\\' or is_word(next) then return q end

  local kind, start
  if q ~= '`' then
    if not M.prose[vim.bo.filetype] then
      kind, start = prose_node()
    elseif not lists.in_code_block(true) then
      kind, start = 'text', 0
    end
  end
  if kind and not can_open(before:sub((start or 0) + 1)) then return q end

  local unclosed
  if q == '`' and markdown then
    unclosed = in_code_span(before)
  elseif kind == 'text' or kind == 'comment' then
    unclosed = quote_open(before:sub(start + 1), q)
  else
    local _, unescaped = before:gsub('\\.', ''):gsub(vim.pesc(q), '')
    unclosed = unescaped % 2 == 1
  end
  if unclosed then return q end

  if q == "'" and is_word(prev) then
    local known, word = prefixes[vim.bo.filetype], before:match '[%w_]+$' or ''
    if vim.bo.filetype == 'python' then word = word:lower() end
    if not (known and known[word]) then return q end
  end
  return MiniPairs.open(q .. q, '..')
end

function M.setup()
  -- \195-\223 starts an accented Latin, Greek or Cyrillic letter; \128-\191 is the rest of a multibyte character
  local bracket = '^[^\\][\128-\191]*[^%w\128-\191\195-\223]'
  require('mini.pairs').setup {
    mappings = {
      ['('] = { action = 'open', pair = '()', neigh_pattern = bracket },
      ['['] = { action = 'open', pair = '[]', neigh_pattern = bracket },
      ['{'] = { action = 'open', pair = '{}', neigh_pattern = bracket },
    },
  }
  -- Overrides mini.pairs' insert-mode quote mappings (pairs stay registered, so <BS> still deletes both)
  for _, q in ipairs { '"', "'", '`' } do
    vim.keymap.set('i', q, function() return quote(q) end, { expr = true, replace_keycodes = false, desc = 'Smart ' .. q })
  end
end

return M
