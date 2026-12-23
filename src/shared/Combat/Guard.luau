local Framework = script.Parent.Parent
local Config = require(Framework.Config.Combat).Block
local Gate = require(Framework.Rules.Gate)
local Signal = require(Framework.Packages.Signal)

local Guard = {}
Guard.__index = Guard

function Guard.new(fighter, options)
	return setmetatable({
		Raised = Signal.new(),
		Lowered = Signal.new(),
		fighter = fighter,
		now = options.Now,
		send = options.Send,
		isHeld = false,
		raisedId = nil,
		retryAt = -math.huge,
	}, Guard)
end

function Guard:Hold()
	self.isHeld = true
	self:Step()
end

function Guard:Release()
	self.isHeld = false
	self:Lower()
end

function Guard:Step()
	local now = self.now()
	if self.raisedId then
		if not self.fighter.Status:HasAt("Blocking", now) then
			self.raisedId = nil
			self.Lowered:Fire()
		end
	elseif self.isHeld and now >= self.retryAt and Gate.check(self.fighter, "Block", now) then
		self:Raise(now)
	end
end

function Guard:Raise(now: number)
	local id = self.fighter:NextId()
	self.raisedId = id
	self.fighter.Status:Span("Blocking", now, math.huge, nil, id)
	self.send("Act", { Id = id, Action = "Block", At = now })
	self.Raised:Fire()
end

function Guard:Lower()
	local id = self.raisedId
	if not id then
		return
	end
	local now = self.now()
	local status = self.fighter.Status
	self.raisedId = nil
	if status:HasAt("Blocking", now) then
		status:Cut("Blocking", now)
		status:Span("BlockCooldown", now, now + Config.Cooldown)
		self.send("Cancel", { Id = id, At = now })
	end
	self.Lowered:Fire()
end

function Guard:Refused(id: number)
	if self.raisedId == id then
		self.raisedId = nil
		self.retryAt = self.now() + Config.RetryTime
		self.Lowered:Fire()
	end
end

return Guard
