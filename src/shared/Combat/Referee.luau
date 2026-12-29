local Framework = script.Parent.Parent
local Check = require(Framework.Util.Check)
local Combo = require(Framework.Rules.Combo)
local Config = require(Framework.Config.Combat)
local DashConfig = require(Framework.Config.Dash)
local DashRules = require(Framework.Rules.DashRules)
local Gate = require(Framework.Rules.Gate)
local Impact = require(Framework.Rules.Impact)
local Judge = require(script.Parent.Judge)
local Moves = require(Framework.Moves)
local Signal = require(Framework.Packages.Signal)
local Timeline = require(Framework.Rules.Timeline)

local Referee = {}
Referee.__index = Referee

local TIMING = Config.Timing
local SWING_MEMORY = 2

function Referee.new(options)
	local records = {}
	local judge = Judge.new(records, options)
	return setmetatable({
		Settled = judge.Settled,
		Swung = Signal.new(),
		now = options.Now,
		send = options.Send,
		world = options.World,
		history = options.History,
		records = records,
		judge = judge,
		steppedAt = options.Now(),
	}, Referee)
end

function Referee:Add(fighter)
	self.records[fighter.Id] = {
		Fighter = fighter,
		Swings = {},
		StruckBy = {},
		StruckAt = -math.huge,
		BlockId = nil,
		Lateness = 0,
		AddedAt = self.now(),
		LastStamp = self.now(),
	}
end

function Referee:Remove(fighter)
	self.records[fighter.Id] = nil
	self.history:Forget(fighter.Id)
end

function Referee:Stamp(record, at: any): number?
	if not Check.isNumber(at) then
		return nil
	end
	local now = self.now()
	if at < record.AddedAt - TIMING.Tolerance then
		return nil
	end
	record.Lateness = math.clamp(now - at, record.Lateness, math.max(record.Lateness, TIMING.MaxRewind))
	local stamp = math.clamp(at, math.min(record.LastStamp - TIMING.Tolerance, now), now + TIMING.ClockLead)
	record.LastStamp = math.max(record.LastStamp, stamp)
	return stamp
end

function Referee:Act(fighter, message)
	local record = self.records[fighter.Id]
	local at = record and self:Stamp(record, message.At)
	if not at or not Check.isNumber(message.Id) then
		return
	end

	self:CloseSwing(record, at)
	local reason
	if message.Action == "Attack" then
		reason = self:Attack(record, message, at)
	elseif message.Action == "Skill" then
		reason = self:Skill(record, message, at)
	elseif message.Action == "Block" then
		reason = self:Block(record, message, at)
	elseif DashConfig.Actions[message.Action] then
		reason = self:Dash(record, message, at)
	else
		return
	end
	if reason then
		self:Refuse(record, message, reason)
	elseif at < record.StruckAt then
		Impact.interrupt(fighter, record.StruckAt)
	elseif fighter.Swing and fighter.Swing.Id == message.Id then
		self.Swung:Fire(fighter, fighter.Swing)
	end
end

function Referee:Attack(record, message, at: number): string?
	local fighter = record.Fighter
	local move = Moves.ByIndex[message.Move]
	local step = move and Combo.stepOf(fighter.Kit, move)
	local isAllowed, reason = Gate.check(fighter, "Attack", at, TIMING.Tolerance)
	if isAllowed and step ~= Combo.next(fighter, at) then
		isAllowed, reason = false, "WrongStep"
	end
	if isAllowed then
		fighter.LastAttack = { Id = message.Id, Step = step, StartedAt = at }
		self:Begin(record, message.Id, move, at)
	else
		fighter.LastAttack = nil
	end
	return reason
end

function Referee:Skill(record, message, at: number): string?
	local fighter = record.Fighter
	local move = Moves.ByIndex[message.Move]
	if not move or not table.find(fighter.Kit.Skills, move) then
		return "UnknownMove"
	end
	local isAllowed, reason = Gate.checkSkill(fighter, move, at, TIMING.Tolerance)
	if isAllowed then
		if move.Cooldown then
			fighter.Status:Span(Gate.cooldownName(move), at, at + move.Cooldown, nil, message.Id)
		end
		self:Begin(record, message.Id, move, at)
	end
	return reason
end

function Referee:Block(record, message, at: number): string?
	local isAllowed, reason = Gate.check(record.Fighter, "Block", at, TIMING.Tolerance)
	if isAllowed then
		record.BlockId = message.Id
		record.Fighter.Status:Span("Blocking", at, math.huge, nil, message.Id)
	end
	return reason
end

function Referee:Dash(record, message, at: number): string?
	local fighter = record.Fighter
	local isAllowed, reason = Gate.check(fighter, message.Action, at, TIMING.Tolerance)
	if isAllowed then
		DashRules.start(fighter, message.Action, at, message.Id)
		if message.Action == "FrontDash" then
			self:Begin(record, message.Id, fighter.Kit.DashStrike, at)
		end
	end
	return reason
end

function Referee:Begin(record, id: number, move, at: number)
	local swing = Timeline.start(id, move, at)
	swing.Claimed = {}
	record.Fighter.Swing = swing
	record.Swings[id] = swing
end

function Referee:CloseSwing(record, at: number)
	local swing = record.Fighter.Swing
	if not swing or swing.IsClosed then
		return
	end
	local last = #swing.Move.Hits
	local _, closesAt = Timeline.window(swing, last)
	if not swing.Claimed[last] and closesAt <= at then
		swing.IsClosed = true
		Timeline.finish(record.Fighter, swing, closesAt, closesAt)
	end
end

function Referee:Refuse(record, message, reason: string)
	self.send(record.Fighter, "Refused", { Id = message.Id, Action = message.Action, Reason = reason })
	if message.Action == "Evasive" then
		local left = record.Fighter.Status:LastEnd("Ragdolled") - self.now()
		if left > 0 then
			self.send(record.Fighter, "Status", { Name = "Ragdolled", Duration = left })
		end
	end
end

function Referee:Cancel(fighter, message)
	local record = self.records[fighter.Id]
	local at = record and self:Stamp(record, message.At)
	if not at then
		return
	end
	if record.BlockId == message.Id then
		record.BlockId = nil
		fighter.Status:Cut("Blocking", at)
		fighter.Status:Span("BlockCooldown", at, at + Config.Block.Cooldown)
	end

	local swing = record.Swings[message.Id]
	if swing and swing.Move.CanFeint and not swing.IsClosed and not next(swing.Claimed) then
		swing.IsClosed = true
		Timeline.cancel(fighter, swing, at)
	end
end

function Referee:Claim(fighter, message)
	local record = self.records[fighter.Id]
	if record and self:Stamp(record, message.At) then
		self.judge:Claim(record, message)
	end
end

function Referee:Step()
	local now = self.now()
	local faded = (now - self.steppedAt) * TIMING.LatenessFade
	self.steppedAt = now
	for id, record in self.records do
		record.Lateness = math.max(record.Lateness - faded, self.world.Latency(id))
		record.Fighter.Status:Step()
		for swingId, swing in record.Swings do
			if swing.EndsAt + SWING_MEMORY < now then
				record.Swings[swingId] = nil
			end
		end
	end
	self.judge:Step()
end

return Referee
