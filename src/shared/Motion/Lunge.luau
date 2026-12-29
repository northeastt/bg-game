local Framework = script.Parent.Parent
local Approach = require(Framework.Config.Dash).Kinds.Forward.Approach
local DashRules = require(Framework.Rules.DashRules)
local View = require(Framework.Config.View).Lunge

local Lunge = {}
Lunge.__index = Lunge

local STARTUP, LOOP, STRIKE = "DashForward", "DashForwardLoop", "DashForwardStrike"

function Lunge.attach(character, combatant)
	local self = setmetatable({
		character = character,
		clips = character.Clips,
		attacker = combatant.Attacker,
		hit = combatant.Fighter.Kit.DashStrike.Hits[1],
		strike = nil,
	}, Lunge)

	character.Cleanup:Add(combatant.Attacker.Started:Connect(function(swing)
		if swing.Move ~= combatant.Fighter.Kit.DashStrike then
			self:Release(if swing.Move.Bridge then 0 else View.StopFade)
		end
	end))
	character.Cleanup:Add(combatant.Guard.Raised:Connect(function()
		self:Release(View.StopFade)
	end))
	character.Cleanup:Add(combatant.Struck:Connect(function()
		self:Release(View.StopFade)
	end))
	return self
end

function Lunge:Begin()
	self.clips:Play(LOOP, { Priority = View.LoopPriority, Fade = View.LoopFade, Looped = true })
	self.clips:Play(STARTUP, { Priority = View.Priority, Fade = View.Fade })
end

function Lunge:SpeedAt(heading: Vector3, elapsed: number): number
	local root = self.character.Root
	local speed = DashRules.speedAt("Forward", elapsed)
	for _, target in self.attacker:TargetsIn(self.hit, Approach.Box, root.Position, heading) do
		speed = DashRules.approach(speed, (target.Position - root.Position):Dot(heading))
	end
	self:Aim(heading * speed * View.StrikeLead, elapsed + View.StrikeLead)
	return speed
end

function Lunge:Aim(ahead: Vector3, landsAt: number)
	local hit = self.hit
	if self.strike or landsAt < hit.At then
		return
	end
	local root = self.character.Root
	local isLast = landsAt >= (hit.Until or hit.At)
	if isLast or #self.attacker:TargetsIn(hit, hit.Box, root.Position + ahead, root.CFrame.LookVector) > 0 then
		self:Strike(View.StrikeContact - View.StrikeLead)
	end
end

function Lunge:Strike(from: number)
	local clips = self.clips
	local track = clips:Play(STRIKE, { Priority = View.StrikePriority, Fade = View.StrikeFade, From = from })
	if not track then
		return
	end
	local strike = { Track = track }
	self.strike = strike
	clips:Stop(STARTUP, View.StrikeFade)
	clips:Stop(LOOP, View.StopFade)
	task.delay(View.SettleAt - from, function()
		if self.strike == strike then
			self:Release(View.SettleFade)
		end
	end)
end

function Lunge:Land()
	local strike = self.strike
	if not strike or strike.Track.TimePosition > View.StrikeContact + View.StrikeLead then
		self:Strike(View.StrikeContact - View.StrikeFade)
	end
end

function Lunge:Release(fade: number)
	if self.strike then
		self.strike = nil
		self.clips:Stop(STRIKE, fade)
	end
end

function Lunge:Finish(isEarly: boolean)
	self.clips:Stop(STARTUP, View.StopFade)
	self.clips:Stop(LOOP, View.StopFade)
	if isEarly then
		self:Release(View.StopFade)
	end
end

return Lunge
