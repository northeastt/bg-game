local Config = require(script.Parent.Parent.Config.Movement).Jump

local JumpFatigue = {}
JumpFatigue.__index = JumpFatigue

function JumpFatigue.new()
	return setmetatable({
		height = Config.Height,
		lastJump = -math.huge,
	}, JumpFatigue)
end

function JumpFatigue:Jumped(now: number): (number, number?)
	local isQuick = now - self.lastJump < Config.FatigueWindow
	self.lastJump = now

	if not isQuick then
		self.height = Config.Height
		return self.height, nil
	end

	self.height -= Config.FatigueStep
	if self.height < Config.MinimumHeight then
		self.height = Config.Height
		return self.height, Config.LockTime
	end
	return self.height, nil
end

return JumpFatigue
