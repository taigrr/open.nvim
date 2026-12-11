vim.opt.runtimepath:append(vim.fn.getcwd())

local open = require("open")
local original_open = open.open
local targets = {}

local function assert_equal(actual, expected, label)
  assert(vim.deep_equal(actual, expected), label .. "\nactual: " .. vim.inspect(actual))
end

local ok, failure = xpcall(function()
  -- Exercise real commands and buffer extraction without starting external jobs.
  open.open = function(target)
    table.insert(targets, target)
  end
  open.setup()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "alpha https://example.com/path omega", "second line" })
  vim.api.nvim_win_set_cursor(0, { 1, 18 })
  vim.cmd("OpenUnderCursor")
  assert_equal(targets, { "https://example.com/path" }, "cursor command forwards the complete token")

  targets = {}
  vim.api.nvim_win_set_cursor(0, { 1, 5 })
  vim.cmd("OpenUnderCursor")
  assert_equal(targets, { "" }, "cursor command forwards empty target on whitespace")

  targets = {}
  vim.api.nvim_buf_set_mark(0, "<", 1, 6, {})
  vim.api.nvim_buf_set_mark(0, ">", 1, 29, {})
  vim.cmd("OpenVisual")
  assert_equal(targets, { "https://example.com/path" }, "visual command forwards selected text")

  targets = {}
  vim.api.nvim_buf_set_mark(0, "<", 1, 31, {})
  vim.api.nvim_buf_set_mark(0, ">", 2, 5, {})
  vim.cmd("1,2OpenVisual")
  assert_equal(targets, { "omega second" }, "ranged visual command joins selected lines")

  targets = {}
  open.setup()
  vim.api.nvim_win_set_cursor(0, { 2, 8 })
  vim.cmd("OpenUnderCursor")
  assert_equal(targets, { "line" }, "repeated setup keeps a single working command")
end, debug.traceback)

open.open = original_open
open.setup()
assert(ok, failure)
print("command integration tests passed (5 cases)")
