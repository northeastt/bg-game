local Framework = script.Parent.Parent
local StatusSet = require(Framework.Rules.StatusSet)

local Fighter = {}
Fighter.__index = Fighter

function Fighter.new(id: number, kit, now: () -> number)
	return setmetatable({
		Id = id,
		Kit = kit,
		Status = StatusSet.new(now),
		Swing = nil,
		LastAttack = nil,
		lastActionId = 0,
	}, Fighter)
end

function Fighter:NextId(): number
	self.lastActionId += 1
	return self.lastActionId
end

return Fighter
