local Framework = script.Parent.Parent
local Combo = require(Framework.Rules.Combo)
local Config = require(Framework.Config.Combat).Attack
local Gate = require(Framework.Rules.Gate)
local HitBox = require(Framework.Rules.HitBox)
local Impact = require(Framework.Rules.Impact)
local Signal = require(Framework.Packages.Signal)
local Timeline = require(Framework.Rules.Timeline)
local Verdict = require(Framework.Rules.Verdict)

local Attacker = {}
Attacker.__index = Attacker

local CLAIM_MEMORY = 3
local CONNECTS = { Hit = true, Blocked = true }

local function doConnect(strikes): boolean
	for _, strike in strikes do
		if CONNECTS[strike.Guess] then
			return true
		end
	end
	return false
end

function Attacker.new(fighter, options, threats)
	return setmetatable({
		Started = Signal.new(),
		Contact = Signal.new(),
		Released = Signal.new(),
		Corrected = Signal.new(),
		Ended = Signal.new(),
		fighter = fighter,
		now = options.Now,
		send = options.Send,
		world = options.World,
		threats = threats,
		isHeld = false,
		pressedAt = -math.huge,
		slot = nil,
		slotPressedAt = -math.huge,
		claims = {},
	}, Attacker)
end

function Attacker:Press()
	self.isHeld = true
	self.pressedAt = self.now()
	self:TryStart()
end

function Attacker:Release()
	self.isHeld = false
end

function Attacker:PressSkill(slot: number)
	self.slot = slot
	self.slotPressedAt = self.now()
	self:TryStart()
end

function Attacker:Step()
	local swing = self.fighter.Swing
	if swing and not swing.IsOver then
		self:Advance(swing)
	end
	self:Forget()
end

function Attacker:TryStart()
	local now = self.now()
	local skill = self:WaitingSkill(now)
	if skill then
		self:TrySkill(skill, now)
	elseif self.isHeld or now - self.pressedAt <= Config.BufferTime then
		self:TryAttack(now)
	end
end

function Attacker:WaitingSkill(now: number)
	if now - self.slotPressedAt > Config.BufferTime then
		return nil
	end
	local move = self.fighter.Kit.Skills[self.slot]
	local isReady = move and not self.fighter.Status:HasAt(Gate.cooldownName(move), now)
	return if isReady then move else nil
end

function Attacker:TrySkill(move, now: number)
	if not Gate.checkSkill(self.fighter, move, now) then
		return
	end
	self.slotPressedAt = -math.huge
	local swing = self:Begin(self.fighter:NextId(), move, now)
	if move.Cooldown then
		self.fighter.Status:Span(Gate.cooldownName(move), now, now + move.Cooldown, nil, swing.Id)
	end
	self.send("Act", { Id = swing.Id, Action = "Skill", Move = move.Index, At = now })
end

function Attacker:TryAttack(now: number)
	local fighter = self.fighter
	if not Gate.check(fighter, "Attack", now) then
		return
	end

	local startedAt = self:Backdate(now)
	local body = self.world.Body()
	local step = Combo.next(fighter, startedAt)
	local move = Combo.pick(fighter.Kit, step, body.Height, body.IsJumpHeld)

	self.pressedAt = -math.huge
	local swing = self:Begin(fighter:NextId(), move, startedAt)
	fighter.LastAttack = { Id = swing.Id, Step = step, StartedAt = startedAt }
	self.send("Act", { Id = swing.Id, Action = "Attack", Move = move.Index, At = startedAt })
end

function Attacker:Backdate(now: number): number
	local swing = self.fighter.Swing
	local opensAt = swing and swing.Opens.Attack
	if not opensAt then
		return now
	end
	local wanted = if self.isHeld then opensAt else math.max(opensAt, self.pressedAt)
	local startedAt = math.clamp(wanted, now - Config.MaxBackdate, now)
	return if Gate.check(self.fighter, "Attack", startedAt) then startedAt else now
end

function Attacker:Begin(id: number, move, startedAt: number)
	local fighter = self.fighter
	self:End("Chained")
	local swing = Timeline.start(id, move, startedAt)
	swing.Near = self:FindNear(move)
	fighter.Swing = swing
	local isSkill = table.find(fighter.Kit.Skills, move) ~= nil
	fighter.Status:Span(if isSkill then "Skill" else "Attacking", startedAt, swing.EndsAt, nil, id)
	self.Started:Fire(swing)
	return swing
end

function Attacker:FindNear(move)
	local near = {}
	local close = move.Hits[1].Close
	if close then
		local position = self.world.Body().Position
		for _, other in self.world.Others() do
			near[other.Id] = (other.Position - position).Magnitude <= close.Range
		end
	end
	return near
end

function Attacker:End(reason: string)
	local swing = self.fighter.Swing
	if not swing or swing.IsOver then
		return
	end
	swing.IsOver = true
	self.fighter.Status:Undo(swing.Id, "Attacking")
	self.fighter.Status:Undo(swing.Id, "Skill")
	self.Ended:Fire(swing, reason)
end

function Attacker:Cancel(): boolean
	local swing = self.fighter.Swing
	if not swing or swing.IsOver or not swing.Move.CanFeint or swing.Outcome ~= "Whiff" then
		return false
	end
	local now = self.now()
	Timeline.cancel(self.fighter, swing, now)
	self:End("Cancelled")
	self.send("Cancel", { Id = swing.Id, At = now })
	return true
end

function Attacker:Advance(swing)
	local now = self.now()
	while swing.NextHit <= #swing.Move.Hits do
		local index = swing.NextHit
		local opensAt, closesAt = Timeline.window(swing, index)
		if now < opensAt then
			return
		end
		local strikes = self:Reach(swing, index)
		if now < closesAt and not doConnect(strikes) then
			return
		end
		swing.NextHit += 1
		self:Resolve(swing, index, math.min(now, closesAt), strikes)
	end
	if now >= swing.EndsAt then
		self:End("Finished")
	end
end

function Attacker:Reach(swing, index: number)
	local hit = swing.Move.Hits[index]
	local body = self.world.Body()
	local strikes = {}
	for _, other in self.world.Others() do
		if #strikes < Config.MaxTargets and HitBox.contains(body.Position, body.Look, hit.Box, other.Position) then
			table.insert(strikes, {
				Target = other.Id,
				Position = other.Position,
				Guess = Verdict.of(hit, body.Position, other),
				IsClose = swing.Near[other.Id] == true,
			})
		end
	end
	return strikes
end

function Attacker:TargetsIn(hit, box, position: Vector3, look: Vector3)
	local targets = {}
	for _, other in self.world.Others() do
		if HitBox.contains(position, look, box, other.Position) and CONNECTS[Verdict.of(hit, position, other)] then
			table.insert(targets, other)
		end
	end
	return targets
end

function Attacker:Resolve(swing, index: number, contactAt: number, strikes)
	local before = swing.Outcome
	local hit = swing.Move.Hits[index]
	local isLosing = #strikes > 0 and self.threats:Beats(contactAt, swing.StartedAt)
	for _, strike in strikes do
		swing.Outcome = Timeline.better(swing.Outcome, strike.Guess)
		strike.IsHeld = isLosing
		if strike.Guess == "Hit" and not strike.IsHeld then
			self.threats:Stop(strike.Target, Impact.variant(hit, strike.IsClose), contactAt)
		end
	end
	if #strikes > 0 then
		self:Claim(swing, index, contactAt, strikes, before)
	end
	if index == #swing.Move.Hits then
		Timeline.finish(self.fighter, swing, contactAt, contactAt)
	end
end

function Attacker:Claim(swing, index: number, contactAt: number, strikes, before: string)
	local body = self.world.Body()
	local claim = {
		Swing = swing,
		Hit = index,
		ContactAt = contactAt,
		Position = body.Position,
		Look = body.Look,
		Before = before,
		Strikes = {},
	}
	local targets = {}
	for _, strike in strikes do
		claim.Strikes[strike.Target] = strike
		table.insert(targets, { Id = strike.Target, Position = strike.Position, Guess = strike.Guess })
	end
	table.insert(self.claims, claim)
	self.send("Claim", {
		Id = swing.Id,
		Hit = index,
		At = contactAt,
		Position = body.Position,
		Look = body.Look,
		Targets = targets,
	})
	self.Contact:Fire(claim, strikes)
end

function Attacker:Landed(result)
	for _, claim in self.claims do
		local strike = claim.Strikes[result.Target]
		if claim.Swing.Id == result.Id and claim.Hit == result.Hit and strike then
			self:Settle(claim, strike, result)
			return
		end
	end
end

function Attacker:Settle(claim, strike, result)
	local isAsExpected = strike.Guess == result.Outcome and strike.IsClose == result.IsClose
	strike.Outcome = result.Outcome
	strike.IsClose = result.IsClose
	local hit = Impact.variant(claim.Swing.Move.Hits[claim.Hit], strike.IsClose)
	self.threats:Settle(strike.Target, hit, claim.ContactAt, strike.Outcome)
	if strike.IsHeld then
		self.Released:Fire(claim, strike)
	end
	if isAsExpected then
		return
	end

	local swing = claim.Swing
	local outcome = claim.Before
	for _, other in claim.Strikes do
		outcome = Timeline.better(outcome, other.Outcome or other.Guess)
	end
	local isCurrent = self.fighter.Swing == swing
	if outcome ~= swing.Outcome and claim.Hit == #swing.Move.Hits then
		swing.Outcome = outcome
		if isCurrent then
			Timeline.finish(self.fighter, swing, claim.ContactAt, self.now())
		end
	end
	self.Corrected:Fire(claim, strike)
end

function Attacker:ResetCombo(id: number)
	local last = self.fighter.LastAttack
	if last and (last.Id == id or last.Step > 1) then
		self.fighter.LastAttack = nil
	end
end

function Attacker:Refused(id: number)
	local swing = self.fighter.Swing
	if swing and swing.Id == id then
		self:End("Refused")
		self.fighter.Swing = nil
	end
	for _, claim in self.claims do
		if claim.Swing.Id == id then
			for _, strike in claim.Strikes do
				strike.Outcome = "Refused"
				self.threats:Resume(strike.Target, claim.ContactAt)
				self.Corrected:Fire(claim, strike)
			end
		end
	end
end

function Attacker:Forget()
	local oldest = self.now() - CLAIM_MEMORY
	while self.claims[1] and self.claims[1].ContactAt < oldest do
		table.remove(self.claims, 1)
	end
end

return Attacker
