--!strict

-- Runs the test cases inside Roblox. Build the place with
-- `rojo build test.project.json -o test.rbxl`, open it in Studio and press Run.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local dollcode = require(ReplicatedStorage:WaitForChild("dollcode"))
local spec = require(script:WaitForChild("spec"))

local passed, failures = spec(dollcode)

for _, failure in failures do
	warn(`FAIL {failure}`)
end
print(`dollcode tests: {passed} passed, {#failures} failed`)

if #failures > 0 then
	error("dollcode tests failed", 0)
end
