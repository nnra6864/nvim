-- Makes blink.cmp treat what's typed in a Markdown [[link as one keyword, spaces included.
-- blink's own keyword is a single word: a space closes the menu, and only the last word would
-- filter it. It has no option for that, so this wraps the three functions that decide it.
local M = {}

--- Byte offset where the name being typed in an open [[ starts, if the cursor is in one.
--- Only the part after the last / # ^, so folders, headings and blocks complete on their own.
local function link_start(line, col)
  if vim.bo.filetype ~= 'markdown' or vim.api.nvim_get_mode().mode == 'c' then return end
  local before = line:sub(1, col)
  local inner = before:match '%[%[([^%[%]|]*)$'
  -- Verse numbers ("[[Jn 3:16") are matched alone (config/bible/blink.lua)
  if not inner or inner:match '%d%s*[:,]%s*%d*$' then return end
  return col - #inner:match '[^/#^]*$'
end

--- blink's matcher only takes a run of letters, digits, _ and -, so it gets the name without the rest
local function squeeze(line, col)
  local start = link_start(line, col)
  if not start then return line, col end
  local name = line:sub(start + 1, col):gsub('[%s%p]', function(c) return (c == '_' or c == '-') and c or '' end)
  return line:sub(1, start) .. name .. line:sub(col + 1), start + #name
end

function M.setup()
  local fuzzy = require 'blink.cmp.fuzzy'
  local get_keyword_range, is_keyword_character = fuzzy.get_keyword_range, fuzzy.is_keyword_character
  local match, matched_indices = fuzzy.fuzzy, fuzzy.fuzzy_matched_indices

  function fuzzy.get_keyword_range(line, col, range)
    local first, last = get_keyword_range(line, col, range)
    return link_start(line, col) or first, last
  end

  function fuzzy.is_keyword_character(char)
    if is_keyword_character(char) then return true end
    if char == '' or char:match '[%[%]|]' or vim.bo.filetype ~= 'markdown' then return false end
    local before = vim.api.nvim_get_current_line():sub(1, vim.api.nvim_win_get_cursor(0)[2])
    return vim.api.nvim_get_mode().mode ~= 'c' and before:match '%[%[[^%[%]|]*$' ~= nil
  end

  function fuzzy.fuzzy(line, col, items, range)
    line, col = squeeze(line, col)
    return match(line, col, items, range)
  end

  function fuzzy.fuzzy_matched_indices(line, col, haystack, range)
    line, col = squeeze(line, col)
    return matched_indices(line, col, haystack, range)
  end
end

return M
