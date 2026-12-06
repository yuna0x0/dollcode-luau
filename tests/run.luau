--!strict

-- Runs the test cases outside Roblox: `lune run tests/run` or
-- `luau tests/run.luau`.

local dollcode = require("../src")
local spec = require("./spec")

local passed, failures = spec(dollcode)

for _, failure in failures do
	print(`FAIL {failure}`)
end
print(`{passed} passed, {#failures} failed`)

if #failures > 0 then
	error("tests failed", 0)
end
