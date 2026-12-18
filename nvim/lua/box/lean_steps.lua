-- Step history for Lean proofs.
--
-- lean.nvim's infoview shows the goal at the cursor only. This module adds a
-- second window under it that shows how the goal changed over the last few
-- steps, ending at the cursor:
--
--     ⊢ (a + b) * (a - b) = a ^ 2 - b ^ 2
--   112 │ rw[mul_sub,
--     ⊢ (a + b) * a - (a + b) * b = a ^ 2 - b ^ 2
--   112 │ add_mul,
--     ⊢ a * a + b * a - (a + b) * b = a ^ 2 - b ^ 2
--
-- How it works: the Lean server can report the goal at any position in the
-- file. We ask for it at a set of positions above the cursor (the start of
-- each line, after each comma, and at each closing bracket, so every rule
-- inside `rw [a, b, c]` counts as a step), drop positions where nothing
-- changed, and print the source text that lies between the remaining ones.
--
-- :LeanSteps      toggle the window
-- :LeanSteps 8    show the last 8 steps
-- <LocalLeader>h  toggle the window (in Lean buffers)

local M = {}

M.n = 5 -- how many earlier states to show, in addition to the current one

local MAX_LINES = 20 -- how many lines above the cursor to search for steps
local DEBOUNCE_MS = 250 -- wait for typing to pause; also lets Neovim send the edit to the server first

local enabled = true
local buf, win -- the history buffer and the window showing it
local generation = 0 -- raised on every refresh, so replies to an older refresh are ignored
local timer = vim.uv.new_timer()
local ns = vim.api.nvim_create_namespace("box_lean_steps")
local group = vim.api.nvim_create_augroup("box_lean_steps", { clear = true })

--- Positions to ask the server about, oldest first, ending at the cursor.
--- Rows and columns are 0-based; columns count bytes.
local function sample_points(srcbuf, crow, ccol)
  local first = math.max(0, crow - MAX_LINES)
  local lines = vim.api.nvim_buf_get_lines(srcbuf, first, crow + 1, false)
  local points = {}
  for i, text in ipairs(lines) do
    local row = first + i - 1
    local cols = {}
    local indent = #text:match("^%s*")
    if indent < #text then
      cols[#cols + 1] = indent -- start of the line's text: the state before this line runs
    end
    for pos in text:gmatch("(),") do
      cols[#cols + 1] = pos -- just after a comma: the state after one rewrite rule
    end
    for pos in text:gmatch("()%]") do
      cols[#cols + 1] = pos -- just after a closing bracket: the state after the last rule
    end
    table.sort(cols)
    for _, col in ipairs(cols) do
      if row < crow or col < ccol then
        points[#points + 1] = { row = row, col = col }
      end
    end
  end
  -- The cursor is often in the middle of a word. For the step label, read on
  -- to the end of that word, so it says `add_zero` and not `add_`. At the
  -- start of a word the state is still the one before it, so do not read on.
  local cursor_line = lines[#lines] or ""
  local word_end
  if cursor_line:sub(ccol, ccol):match("[^%s,%[]") then
    word_end = (cursor_line:find("[%s,%]]", ccol + 1) or #cursor_line + 1) - 1
  end
  points[#points + 1] = { row = crow, col = ccol, label_col = word_end }
  return points
end

--- The lines to print for the state at `point`. The goal itself (from the `⊢`
--- line on) is always printed. Hypotheses are printed only when they differ
--- from the previous state, because the infoview already lists them all.
local function state_lines(point, prev)
  if #point.goals == 0 then
    return { "  no goals" }
  end
  local seen = {}
  if prev and prev.goals[1] then
    for _, line in ipairs(vim.split(prev.goals[1], "\n")) do
      seen[line] = true
    end
  end
  local out = {}
  for _, goal in ipairs(point.goals) do
    local in_goal = false
    for _, line in ipairs(vim.split(goal, "\n")) do
      in_goal = in_goal or vim.startswith(line, "⊢")
      if in_goal or (prev and not seen[line]) then
        out[#out + 1] = "  " .. line
      end
    end
  end
  return out
end

local function ensure_window()
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "hide"
    vim.api.nvim_buf_set_name(buf, "lean-steps")
  end
  if win and vim.api.nvim_win_is_valid(win) then
    return
  end
  -- Put the window under the infoview if there is one, else under the code.
  local config = { split = "below", win = vim.api.nvim_get_current_win(), height = 10 }
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "leaninfo" then
      config = { split = "below", win = w }
    end
  end
  win = vim.api.nvim_open_win(buf, false, config)
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].wrap = true
  -- Closing the window by hand turns the feature off, so it does not reopen
  -- on the next cursor move.
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(win),
    once = true,
    callback = function()
      enabled = false
    end,
  })
end

--- The source text between two positions with whitespace collapsed, and the
--- 0-based row on which that text starts.
local function step_between(srcbuf, from, to)
  local pieces = vim.api.nvim_buf_get_text(srcbuf, from.row, from.col, to.row, to.label_col or to.col, {})
  local row = from.row
  for i, piece in ipairs(pieces) do
    if piece:match("%S") then
      row = from.row + i - 1
      break
    end
  end
  local text = table.concat(pieces, " "):gsub("%s+", " ")
  return vim.trim(text), row
end

local function render(srcbuf, points)
  -- Keep the unbroken run of positions inside the proof that ends at the
  -- cursor. The server returns nothing for positions outside a tactic proof.
  local run = {}
  for i = #points, 1, -1 do
    if not points[i].goals then
      break
    end
    table.insert(run, 1, points[i])
  end
  -- Where neighbouring positions have the same state, keep only the earlier
  -- one, so the text up to the next change is the whole step that caused it.
  local distinct = {}
  for _, point in ipairs(run) do
    local last = distinct[#distinct]
    if not (last and vim.deep_equal(last.goals, point.goals)) then
      distinct[#distinct + 1] = point
    end
  end
  -- If two different states have only whitespace between them, the first was
  -- reported at the very end of a tactic. Lean lists extra goals there for
  -- some tactics (`repeat` shows one per round), so trust the second, which
  -- is the state at the start of the next tactic.
  local kept = {}
  for i, point in ipairs(distinct) do
    local nxt = distinct[i + 1]
    if not (nxt and step_between(srcbuf, point, { row = nxt.row, col = nxt.col }) == "") then
      kept[#kept + 1] = point
    end
  end
  kept = vim.list_slice(kept, math.max(1, #kept - M.n))

  local lines, step_rows = {}, {}
  for i, point in ipairs(kept) do
    local prev = kept[i - 1]
    if prev then
      -- The source text between the two positions is the step that was taken.
      local step, row = step_between(srcbuf, prev, point)
      step_rows[#step_rows + 1] = #lines
      lines[#lines + 1] = ("%d │ %s"):format(row + 1, step)
    end
    vim.list_extend(lines, state_lines(point, prev))
  end
  if #kept == 0 then
    lines = { "  (cursor is not inside a tactic proof)" }
  end

  ensure_window()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, row in ipairs(step_rows) do
    vim.api.nvim_buf_set_extmark(buf, ns, row, 0, { line_hl_group = "Function" })
  end
  -- Scroll so the newest state, at the bottom, is visible.
  vim.api.nvim_win_set_cursor(win, { #lines, 0 })
end

local function refresh()
  local srcbuf = vim.api.nvim_get_current_buf()
  if not enabled or vim.bo[srcbuf].filetype ~= "lean" then
    return
  end
  local client = vim.lsp.get_clients({ bufnr = srcbuf, name = "leanls" })[1]
  if not client then
    return
  end
  generation = generation + 1
  local mine = generation
  local cursor = vim.api.nvim_win_get_cursor(0)
  local points = sample_points(srcbuf, cursor[1] - 1, cursor[2])
  local pending = #points
  local doc = vim.lsp.util.make_text_document_params(srcbuf)
  for _, point in ipairs(points) do
    local text = vim.api.nvim_buf_get_lines(srcbuf, point.row, point.row + 1, false)[1] or ""
    -- The server counts columns in UTF-16 units, Neovim in bytes.
    local character = vim.str_utfindex(text, "utf-16", math.min(point.col, #text))
    local params = { textDocument = doc, position = { line = point.row, character = character } }
    client:request("$/lean/plainGoal", params, function(_, result)
      point.goals = result and result.goals
      pending = pending - 1
      if pending == 0 and mine == generation and vim.api.nvim_buf_is_valid(srcbuf) then
        render(srcbuf, points)
      end
    end, srcbuf)
  end
end

local function schedule()
  timer:stop()
  timer:start(DEBOUNCE_MS, 0, vim.schedule_wrap(refresh))
end

--- Toggle the window, or with a number set how many steps to show and open it.
function M.toggle(n)
  if n then
    M.n = n
    enabled = true
  else
    enabled = not enabled
  end
  if enabled then
    refresh()
  elseif win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
  end
end

--- Turn the step history on for one Lean buffer.
function M.attach(bufnr)
  if vim.b[bufnr].box_lean_steps then
    return
  end
  vim.b[bufnr].box_lean_steps = true
  vim.api.nvim_create_autocmd(
    { "CursorMoved", "CursorMovedI", "TextChanged", "InsertLeave", "BufEnter", "LspAttach" },
    { group = group, buffer = bufnr, callback = schedule }
  )
  vim.keymap.set("n", "<LocalLeader>h", function()
    M.toggle()
  end, { buffer = bufnr, desc = "Lean: toggle step history" })
  schedule()
end

vim.api.nvim_create_user_command("LeanSteps", function(opts)
  M.toggle(tonumber(opts.args))
end, { nargs = "?", desc = "Toggle the Lean step history, or set how many steps it shows" })

return M
