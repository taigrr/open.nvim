vim.opt.runtimepath:append(vim.fn.getcwd())

local open = require("open")
local private = open._private

local function assert_equal(actual, expected, label)
  if not vim.deep_equal(actual, expected) then
    error(
      (label or "assert_equal failed") .. "\nexpected: " .. vim.inspect(expected) .. "\nactual: " .. vim.inspect(actual)
    )
  end
end

local function assert_truthy(value, label)
  if not value then
    error(label or "expected truthy value")
  end
end

assert_equal(
  private.clean_word('("https://example.com/path"),'),
  "https://example.com/path",
  "clean_word strips wrappers"
)
for _, target in ipairs({
  "https://en.wikipedia.org/wiki/Function_(mathematics)",
  "https://example.com/a(b(c))",
  "~/notes (draft)",
}) do
  assert_equal(private.clean_word(target), target, "clean_word preserves balanced parentheses")
  assert_equal(private.clean_word("(" .. target .. "),"), target, "clean_word removes only wrapper parentheses")
end
assert_equal(
  private.clean_word("https://example.com/path)"),
  "https://example.com/path",
  "clean_word strips unmatched closing parenthesis"
)

assert_equal(private.clean_word("~/notes.txt..."), "~/notes.txt", "clean_word strips trailing punctuation")
assert_equal(private.expand_home("~/notes.txt"), (os.getenv("HOME") or "") .. "/notes.txt", "expand_home expands tilde")
assert_equal(private.expand_home("~"), os.getenv("HOME") or "", "expand_home expands bare tilde")
assert_equal(private.expand_home("~other/notes.txt"), "~other/notes.txt", "expand_home leaves named homes unchanged")

vim.api.nvim_buf_set_lines(0, 0, -1, false, { "alpha beta", "gamma delta" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
assert_equal(private.get_word_under_cursor(), "alpha", "get_word_under_cursor reads current token")
vim.api.nvim_win_set_cursor(0, { 1, 5 })
assert_equal(private.get_word_under_cursor(), "", "get_word_under_cursor ignores whitespace")
vim.api.nvim_win_set_cursor(0, { 1, 6 })
assert_equal(private.get_word_under_cursor(), "beta", "get_word_under_cursor reads following token")

vim.api.nvim_buf_set_mark(0, "<", 1, 6, {})
vim.api.nvim_buf_set_mark(0, ">", 1, 9, {})
assert_equal(private.get_visual_selection(), "beta", "get_visual_selection reads single-line marks")
vim.api.nvim_buf_set_mark(0, "<", 1, 6, {})
vim.api.nvim_buf_set_mark(0, ">", 2, 4, {})
assert_equal(private.get_visual_selection(), "beta gamma", "get_visual_selection joins multi-line marks")
vim.api.nvim_buf_set_mark(0, "<", 2, 4, {})
vim.api.nvim_buf_set_mark(0, ">", 1, 6, {})
assert_equal(private.get_visual_selection(), "beta gamma", "get_visual_selection normalizes reversed marks")

-- Visual marks use byte offsets at the start of each selected character.
for _, ending in ipairs({ "é", "界", "😀" }) do
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "path/" .. ending, "next/" .. ending })
  vim.api.nvim_buf_set_mark(0, "<", 1, 0, {})
  vim.api.nvim_buf_set_mark(0, ">", 1, 5, {})
  assert_equal(private.get_visual_selection(), "path/" .. ending, "visual selection preserves final " .. ending)
  vim.api.nvim_buf_set_mark(0, ">", 2, 5, {})
  assert_equal(
    private.get_visual_selection(),
    "path/" .. ending .. " next/" .. ending,
    "multi-line visual selection preserves final " .. ending
  )
end

assert_equal(
  private.build_open_command("xdg-open", "https://example.com"),
  { "xdg-open", "https://example.com" },
  "build_open_command handles string opener"
)
assert_equal(
  private.build_open_command({ "cmd.exe", "/c", "start", "" }, "https://example.com?a=1&b=2"),
  { "cmd.exe", "/c", "start", "", '"https://example.com?a=1&b=2"' },
  "build_open_command quotes Windows start targets"
)
assert_equal(
  private.build_open_command({ "cmd.exe", "/c" }, "https://example.com"),
  { "cmd.exe", "/c", "https://example.com" },
  "build_open_command tolerates short cmd.exe opener lists"
)
assert_equal(
  private.build_open_command({ "python", "-m", "webbrowser" }, "https://example.com"),
  { "python", "-m", "webbrowser", "https://example.com" },
  "build_open_command preserves generic list opener args"
)

local uv = vim.uv or vim.loop
assert_truthy(uv, "Neovim exposes uv or loop")

local detect_cases = {
  {
    name = "darwin",
    uname = { sysname = "Darwin", release = "23.0.0" },
    expected = "open",
  },
  {
    name = "linux",
    uname = { sysname = "Linux", release = "6.8.0" },
    expected = "xdg-open",
  },
  {
    name = "wsl",
    uname = { sysname = "Linux", release = "5.15.153.1-microsoft-standard-WSL2" },
    expected = "wslview",
  },
  {
    name = "windows",
    uname = { sysname = "Windows_NT", release = "10.0.22631" },
    expected = { "cmd.exe", "/c", "start", "" },
  },
}

for _, release in ipairs({
  "5.15.153.1-MICROSOFT-standard-WSL2",
  "4.4.0-MiCrOsOfT",
}) do
  table.insert(detect_cases, {
    name = "wsl release " .. release,
    uname = { sysname = "Linux", release = release },
    expected = "wslview",
  })
end

local original_os_uname = uv.os_uname
for _, case in ipairs(detect_cases) do
  uv.os_uname = function()
    return case.uname
  end
  assert_equal(private.detect_opener(), case.expected, "detect_opener " .. case.name)
end
uv.os_uname = original_os_uname

assert_truthy(private.opener_exists("sh"), "opener_exists detects available binary")
assert_equal(private.opener_exists("definitely-not-a-real-open-command"), false, "opener_exists rejects missing binary")

open.setup({ keymap = { open = "gx" } })
assert_truthy(vim.fn.exists(":OpenUnderCursor") == 2, "OpenUnderCursor command exists")
assert_truthy(vim.fn.exists(":OpenVisual") == 2, "OpenVisual command exists")
assert_truthy(vim.fn.maparg("gx", "n") ~= "", "normal mode keymap is installed")
assert_equal(vim.fn.maparg("gx", "v"), ":<C-U>OpenVisual<CR>", "visual mode keymap is installed")

open.setup({ opener = "custom-open" })
assert_equal(private.get_opener(), "custom-open", "setup applies custom opener")
open.setup()
assert_equal(private.get_opener(), private.detect_opener(), "setup resets opener to default")

print("tests passed")
