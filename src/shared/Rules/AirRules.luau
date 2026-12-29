local AirRules = {}

local ENTRY = NumberRange.new(-25, 55)

function AirRules.hangTime(move): number
	return move.Hits[1].At - move.Air.Lead
end

function AirRules.speedAt(move, rising: number, elapsed: number): number
	local hangs = AirRules.hangTime(move)
	if elapsed < hangs then
		return math.clamp(rising, ENTRY.Min, ENTRY.Max) * (1 - elapsed / hangs) ^ 2
	end
	return -move.Air.Fall * math.min((elapsed - hangs) / move.Air.Lead, 1)
end

return AirRules
