local Framework = script.Parent.Parent
local Clips = require(script.Parent.Clips)
local Moves = require(Framework.Moves)

local BridgeTimes = {}

function BridgeTimes.of(kitName: string)
	local bridges = {}
	for _, move in Moves.ByIndex do
		local id = move.Kit == kitName and move.Bridge and move.Animation and Clips.idOf(kitName, move.Animation)
		if id then
			bridges[id] = { Time = move.Bridge, IsOneHanded = move.OneHanded == true }
		end
	end
	return bridges
end

return BridgeTimes
