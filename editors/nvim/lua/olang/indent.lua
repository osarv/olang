-- olang's indent rule (indent/olang.lua sets it as 'indentexpr'): brackets counted on the line above, outside strings,
-- characters and comments
local M = {}

local open = { ["{"] = true, ["("] = true, ["["] = true }
local close = { ["}"] = true, [")"] = true, ["]"] = true }

-- the line's code with strings, character literals and comments blanked, so their brackets are not counted
local function code(text)
  local out, i, n = {}, 1, #text
  while i <= n do
    local c = text:sub(i, i)
    if c == "#" then break end
    if c == '"' or c == "'" then
      local j = i + 1
      while j <= n and text:sub(j, j) ~= c do
        if text:sub(j, j) == "\\" then j = j + 1 end
        j = j + 1
      end
      i = j + 1
    else
      out[#out + 1] = c
      i = i + 1
    end
  end
  return table.concat(out)
end

-- inside a "## ... ##" block comment or a """ raw string, per the syntax groups (where highlighting is on)
local function inside(lnum, col)
  local name = vim.fn.synIDattr(vim.fn.synID(lnum, col, 1), "name")
  return name == "olangBlockComment" or name == "olangRawString"
end

-- how many brackets the line leaves open (closers it starts with are not counted: they moved the line itself back)
local function opened(lnum)
  local text = vim.fn.getline(lnum)
  local first = vim.fn.indent(lnum) + 1
  if inside(lnum, first) then return 0 end
  local s = code(text):gsub("^%s*[%}%)%]]*", "")
  local depth = 0
  for c in s:gmatch("[%{%}%(%)%[%]]") do
    if open[c] then depth = depth + 1 elseif close[c] then depth = depth - 1 end
  end
  return depth
end

function M.get(lnum)
  local prev = vim.fn.prevnonblank(lnum - 1)
  if prev == 0 then return 0 end
  -- a line inside a block comment or raw string keeps what was typed
  if inside(lnum, math.max(1, vim.fn.indent(lnum) + 1)) and inside(prev, #vim.fn.getline(prev)) then return -1 end
  local sw = vim.fn.shiftwidth()
  local ind = vim.fn.indent(prev)
  local net = opened(prev)
  if net > 0 then ind = ind + sw elseif net < 0 then ind = ind + sw * net end
  if vim.fn.getline(lnum):match("^%s*[%}%)%]]") then ind = ind - sw end
  return math.max(ind, 0)
end

return M
