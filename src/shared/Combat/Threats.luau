local Framework = script.Parent.Parent
local Config = require(Framework.Config.Combat)
local Exchange = require(Framework.Rules.Exchange)
local HitBox = require(Framework.Rules.HitBox)
local History = require(script.Parent.History)
local Impact = require(Framework.Rules.Impact)
local Moves = require(Framework.Moves)
local Verdict = require(Framework.Rules.Verdict)

local Threats = {}
Threats.__index = Threats

local BODY_DELAY = 0.05
local CHECK_STEP = 1 / 30
local VERDICT_TIME = Config.Timing.MaxWait + 1 / 30

function Threats.new(fighter, options)
	return setmetatable({
		fighter = fighter,
		now = options.Now,
		world = options.World,
		history = History.new(),
		swings = {},
		stopped = {},
	}, Threats)
end

function Threats:Add(message)
	local move = Moves.ByIndex[message.Move]
	local last = move and move.Hits[#move.Hits]
	if not last then
		return
	end
	local lag = math.max(self.now() - message.At, 0)
	table.insert(self.swings, {
		By = message.By,
		Move = move,
		StartedAt = message.At,
		Lag = lag,
		EndsAt = message.At + (last.Until or last.At) + lag + VERDICT_TIME,
	})
end

function Threats:Step()
	local now = self.now()
	local swings = self.swings
	for index = #swings, 1, -1 do
		if swings[index].EndsAt < now then
			table.remove(swings, index)
		end
	end
	if #swings == 0 then
		if self.isWatching then
			self.isWatching = false
			self.history = History.new()
		end
		return
	end

	self.isWatching = true
	local body = self.world.Body()
	self.history:Record(self.fighter.Id, now, body.Position, body.Look)
	for _, other in self.world.Others() do
		self.history:Record(other.Id, now, other.Position, other.Look)
	end
end

function Threats:Stop(id: number, hit, contactAt: number)
	local stop = self.stopped[id]
	if stop and stop.From > contactAt then
		return
	end
	self.stopped[id] = { From = contactAt, Until = contactAt + (hit.Ragdoll or hit.Stun or 0) }
end

function Threats:Resume(id: number, contactAt: number)
	local stop = self.stopped[id]
	if stop and stop.From == contactAt then
		self.stopped[id] = nil
	end
end

function Threats:IsStopped(id: number, at: number): boolean
	local stop = self.stopped[id]
	return stop ~= nil and stop.From <= at and at < stop.Until
end

function Threats:Reaches(threat, hit, at: number): boolean
	local delay = threat.Lag + BODY_DELAY
	local from = self.history:Find(threat.By, at + delay)
	local me = self.history:Find(self.fighter.Id, at - delay)
	if not from or not me or not HitBox.contains(from.Position, from.Look, hit.Box, me.Position) then
		return false
	end
	local status = self.fighter.Status
	return Verdict.of(hit, from.Position, {
		Position = me.Position,
		Look = me.Look,
		IsImmune = status:HasAt("Immune", at),
		IsRagdolled = status:HasAt("Ragdolled", at),
		IsBlocking = status:HasAt("Blocking", at),
	}) == "Hit"
end

function Threats:Lands(threat, strike): boolean
	local now = self.now()
	for _, hit in threat.Move.Hits do
		local opensAt = threat.StartedAt + hit.At
		local closesAt = threat.StartedAt + (hit.Until or hit.At)
		if closesAt + threat.Lag + VERDICT_TIME < now then
			continue
		end
		for at = opensAt, math.min(closesAt, strike.ContactAt), CHECK_STEP do
			local theirs = { ContactAt = at, StartedAt = threat.StartedAt, By = threat.By }
			if
				Exchange.comesFirst(theirs, strike)
				and not self:IsStopped(threat.By, at)
				and self:Reaches(threat, hit, at)
			then
				return true
			end
		end
	end
	return false
end

function Threats:Beats(contactAt: number, startedAt: number): boolean
	local strike = { ContactAt = contactAt, StartedAt = startedAt, By = self.fighter.Id }
	for _, threat in self.swings do
		if self:Lands(threat, strike) then
			return true
		end
	end
	return false
end

function Threats:Witness(message)
	if message.Outcome ~= "Hit" then
		return
	end
	for index = #self.swings, 1, -1 do
		local swing = self.swings[index]
		if swing.By == message.By and swing.Move.Index == message.Move then
			local hit = swing.Move.Hits[message.Hit]
			self:Stop(message.Target, Impact.variant(hit, message.IsClose), swing.StartedAt + hit.At)
			return
		end
	end
end

function Threats:Settle(id: number, hit, contactAt: number, outcome: string)
	if outcome == "Hit" then
		self:Stop(id, hit, contactAt)
	else
		self:Resume(id, contactAt)
	end
end

return Threats
