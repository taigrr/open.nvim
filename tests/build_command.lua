vim.opt.runtimepath:append(vim.fn.getcwd())

local build_command = require("open")._private.build_open_command
local targets = {
  "/tmp/my notes/文書.txt",
  "https://example.com/search?q=a&next=b#fragment",
  [[/tmp/quotes'";$(not-a-command)`literal`\file]],
}

local function assert_equal(actual, expected, label)
  assert(vim.deep_equal(actual, expected), label .. "\nactual: " .. vim.inspect(actual))
end

for _, target in ipairs(targets) do
  assert_equal(build_command("custom-open", target), { "custom-open", target }, "string opener preserves target")

  local opener = { "/tmp/my opener", "--profile", "", "--" }
  local original = vim.deepcopy(opener)
  local command = build_command(opener, target)
  assert_equal(command, { "/tmp/my opener", "--profile", "", "--", target }, "list preserves argument boundaries")
  assert_equal(opener, original, "building does not mutate configured opener")
  command[1] = "changed"
  assert_equal(opener, original, "returned command does not alias configured opener")
  assert_equal(build_command(opener, target), { "/tmp/my opener", "--profile", "", "--", target }, "repeat is stable")
end

local windows_opener = { "cmd.exe", "/c", "START", "" }
local original = vim.deepcopy(windows_opener)
for _ = 1, 2 do
  assert_equal(
    build_command(windows_opener, [[C:\my notes\say "hello".txt]]),
    { "cmd.exe", "/c", "START", "", [["C:\my notes\say \"hello\".txt"]] },
    "Windows start quotes target and escapes embedded quotes"
  )
  assert_equal(windows_opener, original, "Windows command building preserves configured arguments")
end

print("command building tests passed")
