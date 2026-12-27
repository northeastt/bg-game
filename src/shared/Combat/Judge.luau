local Framework = script.Parent.Parent
local Check = require(Framework.Util.Check)
local Config = require(Framework.Config.Combat)
local HitBox = require(Framework.Rules.HitBox)
local Impact = require(Framework.Rules.Impact)
local Signal = require(Framework.Packages.Signal)
local Timeline = require(Framework.Rules.Timeline)
local Verdict = require(Framework.Rules.Verdict)

local Judge = {}
Judge.__index = Judge

local TIMING = Config.Timing
local REACH = Config.Reach

local function comesFirst(case, other): boolean
	if case.ContactAt ~= other.ContactAt then
		return case.ContactAt < other.ContactAt
	elseif case.StartedAt ~= other.StartedAt then
		return case.StartedAt < other.StartedAt
	end
	return case.Attacker.Fighter.Id < other.Attacker.Fighter.Id
end

function Judge.new(records, options)
	return setmetatable({
		Settled = Signal.new(),
		now = options.Now,
		send = options.Send,
		world = options.World,
		history = options.History,
		records = records,
		cases = {},
	}, Judge)
end

function Judge:Claim(record, message)
	local swing = record.Swings[message.Id]
	local hit = swing and swing.Move.Hits[message.Hit]
	if not hit or swing.IsClosed or swing.Claimed[message.Hit] then
		return
	end
	if not Check.isVector(message.Position) or not Check.isVector(message.Look) then
		return
	end

	local opensAt, closesAt = Timeline.window(swing, message.Hit)
	local claim = {
		Swing = swing,
		Hit = message.Hit,
		ContactAt = math.clamp(message.At, opensAt, closesAt),
		Position = message.Position,
		Look = message.Look,
		Outcome = swing.Outcome,
		Open = 0,
	}
	swing.Claimed[message.Hit] = true

	local fault = self:FindFault(record, claim)
	local seen = {}
	local cases = {}
	for index = 1, math.min(#message.Targets, Config.Attack.MaxTargets) do
		local target = message.Targets[index]
		if Check.isNumber(target.Id) and not seen[target.Id] then
			seen[target.Id] = true
			table.insert(cases, {
				Attacker = record,
				Claim = claim,
				Target = target.Id,
				Position = target.Position,
				Guess = target.Guess,
				ContactAt = claim.ContactAt,
				StartedAt = swing.StartedAt,
			})
		end
	end

	if #cases == 0 then
		swing.Claimed[message.Hit] = nil
		return
	end
	claim.Open = #cases
	self:Presume(record, claim, cases)
	for _, case in cases do
		local reason = fault or self:FindTargetFault(case, hit)
		if reason then
			self:Settle(case, reason)
		else
			self:File(case)
		end
	end
end

function Judge:Presume(record, claim, cases)
	local swing = claim.Swing
	for _, case in cases do
		swing.Outcome = Timeline.better(swing.Outcome, case.Guess)
	end
	if claim.Hit == #swing.Move.Hits and record.Fighter.Swing == swing then
		Timeline.finish(record.Fighter, swing, claim.ContactAt, claim.ContactAt)
	end
end

function Judge:FindFault(record, claim): string?
	local now = self.now()
	if claim.ContactAt > now + TIMING.ClockLead then
		return "TooEarly"
	elseif now - claim.ContactAt > TIMING.MaxRewind then
		return "TooLate"
	end
	local isDashing = record.Fighter.Status:HasAt("Dashing", claim.ContactAt)
	local slack = if isDashing then REACH.DashOriginSlack else REACH.OriginSlack
	local from = claim.ContactAt - TIMING.Tolerance
	if not self.history:IsNear(record.Fighter.Id, claim.Position, from, now, slack) then
		return "OutOfPlace"
	end
	return nil
end

function Judge:FindTargetFault(case, hit): string?
	local claim = case.Claim
	if not self.records[case.Target] or case.Target == case.Attacker.Fighter.Id then
		return "Gone"
	elseif not Check.isVector(case.Position) then
		return "OutOfPlace"
	elseif not HitBox.contains(claim.Position, claim.Look, hit.Box, case.Position) then
		return "OutOfRange"
	end
	local from = claim.ContactAt - TIMING.MaxRewind
	local now = self.now()
	if self.history:IsNear(case.Target, case.Position, from, now, REACH.TargetSlack) then
		return nil
	end
	local target = self.records[case.Target]
	local late = math.min(target.Lateness, TIMING.MaxWait)
	local slack = REACH.RagdollSlack + REACH.RagdollSlackPerSecond * late
	local isDown = target.Fighter.Status:HasAt("Ragdolled", claim.ContactAt)
	if not isDown or not self.history:IsNear(case.Target, case.Position, from, now, slack) then
		return "OutOfPlace"
	end
	case.NeedsDown = true
	return nil
end

function Judge:File(case)
	local now = self.now()
	local heardBy = case.ContactAt + self.records[case.Target].Lateness
	case.ReadyAt = math.clamp(heardBy, now, now + TIMING.MaxWait)
	table.insert(self.cases, case)
end

function Judge:Step()
	local now = self.now()
	local undecided = {}
	local waiting = {}
	local cases = self.cases
	table.sort(cases, comesFirst)
	self.cases = {}
	for _, case in cases do
		if now >= case.ReadyAt and not undecided[case.Attacker.Fighter.Id] then
			self:Settle(case, self:Decide(case))
		else
			undecided[case.Target] = true
			table.insert(waiting, case)
		end
	end
	for _, case in self.cases do
		table.insert(waiting, case)
	end
	self.cases = waiting
end

function Judge:Decide(case): string
	local attacker = case.Attacker.Fighter
	local at = case.ContactAt
	local claim = case.Claim
	local target = self.records[case.Target]
	if not target or self.records[attacker.Id] ~= case.Attacker then
		return "Gone"
	elseif attacker.Status:HasAt("Stunned", at) or attacker.Status:HasAt("Ragdolled", at) then
		return "Interrupted"
	elseif (case.Attacker.StruckBy[case.Target] or -math.huge) >= case.StartedAt then
		return "Interrupted"
	end

	local status = target.Fighter.Status
	if case.NeedsDown and not status:HasAt("Ragdolled", at) then
		return "Dodged"
	end
	local hit = claim.Swing.Move.Hits[claim.Hit]
	return Verdict.of(hit, claim.Position, {
		Position = case.Position,
		Look = self.history:LookAt(case.Target, at + target.Lateness) or Vector3.zAxis,
		IsImmune = status:HasAt("Immune", at),
		IsRagdolled = status:HasAt("Ragdolled", at),
		IsBlocking = status:HasAt("Blocking", at),
	})
end

function Judge:Settle(case, outcome: string)
	local claim = case.Claim
	case.Outcome = outcome
	case.IsClose = self:IsClose(case)
	claim.Open -= 1
	claim.Outcome = Timeline.better(claim.Outcome, outcome)
	if outcome == "Hit" then
		self:Land(case)
	end
	if claim.Open == 0 then
		self:FinishClaim(case.Attacker, claim)
	end

	self.send(case.Attacker.Fighter, "Landed", {
		Id = claim.Swing.Id,
		Hit = claim.Hit,
		Target = case.Target,
		Outcome = outcome,
		IsClose = case.IsClose,
	})
	local target = self.records[case.Target]
	if target and (outcome == "Hit" or outcome == "Blocked") then
		self.send(target.Fighter, "Struck", {
			By = case.Attacker.Fighter.Id,
			Move = claim.Swing.Move.Index,
			Hit = claim.Hit,
			Outcome = outcome,
			IsClose = case.IsClose,
			Direction = HitBox.flat(claim.Look),
		})
	end
	self.Settled:Fire(case)
	if outcome == "Hit" then
		local damage = claim.Swing.Move.Hits[claim.Hit].Damage
		self.world.Damage(case.Target, damage, case.Attacker.Fighter.Id)
	end
end

function Judge:IsClose(case): boolean
	local swing = case.Claim.Swing
	local close = swing.Move.Hits[case.Claim.Hit].Close
	if not close then
		return false
	end
	local late = case.Attacker.Lateness
	local from = self.history:PositionAt(case.Attacker.Fighter.Id, swing.StartedAt + late)
	local to = self.history:PositionAt(case.Target, swing.StartedAt - late)
	return from ~= nil and to ~= nil and (to - from).Magnitude <= close.Range
end

function Judge:Land(case)
	local claim = case.Claim
	local target = self.records[case.Target]
	local attackerId = case.Attacker.Fighter.Id
	local hit = Impact.variant(claim.Swing.Move.Hits[claim.Hit], case.IsClose)
	target.StruckAt = math.max(case.ContactAt, target.StruckAt)
	target.StruckBy[attackerId] = math.max(case.ContactAt, target.StruckBy[attackerId] or -math.huge)
	Impact.apply(target.Fighter, hit, case.ContactAt, self.now())
end

function Judge:FinishClaim(record, claim)
	local swing = claim.Swing
	if swing.Outcome == claim.Outcome then
		return
	end
	swing.Outcome = claim.Outcome
	if claim.Hit == #swing.Move.Hits and record.Fighter.Swing == swing then
		local knownAt = self.now() + record.Lateness + TIMING.Tolerance
		Timeline.finish(record.Fighter, swing, claim.ContactAt, knownAt)
	end
end

return Judge
