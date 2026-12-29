local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SUITES = { "Spec", "Fights", "Clips", "Motion" }
local SHARED_ONLY = "Plain"

return function()
	local framework = ReplicatedStorage.Framework:Clone()
	local plain = Instance.new("Folder")
	plain.Name = SHARED_ONLY
	plain.Parent = framework.Moves
	local isClean = true
	for _, name in SUITES do
		local startedAt = os.clock()
		local passed, failures = require(script[name])(framework)
		print(string.format("%s: %d passed, %d failed, %.1f s", name, passed, #failures, os.clock() - startedAt))
		for _, failure in failures do
			warn("  " .. failure)
		end
		isClean = isClean and #failures == 0
	end
	return isClean
end
