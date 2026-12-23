local Framework = script.Parent.Parent
local DashRules = require(Framework.Rules.DashRules)
local Gate = require(Framework.Rules.Gate)
local Signal = require(Framework.Packages.Signal)

local Dasher = {}
Dasher.__index = Dasher

function Dasher.new(fighter, options)
	return setmetatable({
		Started = Signal.new(),
		fighter = fighter,
		now = options.Now,
		send = options.Send,
	}, Dasher)
end

function Dasher:Try(direction: string)
	local fighter = self.fighter
	local now = self.now()
	local action = DashRules.action(direction, fighter.Status)
	local isAllowed, reason = Gate.check(fighter, action, now)
	if not isAllowed then
		return nil, reason
	end

	local dash = { Id = fighter:NextId(), Action = action, Direction = direction, StartedAt = now }
	DashRules.start(fighter, action, now, dash.Id)
	self.send("Act", { Id = dash.Id, Action = action, At = now })
	self.Started:Fire(dash)
	return dash
end

return Dasher
