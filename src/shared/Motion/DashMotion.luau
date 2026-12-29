local RunService = game:GetService("RunService")

local Framework = script.Parent.Parent
local Config = require(Framework.Config.Dash)
local DashRules = require(Framework.Rules.DashRules)
local MapCast = require(Framework.Util.MapCast)
local Mover = require(script.Parent.Mover)
local View = require(Framework.Config.View).Dash

local DashMotion = {}
DashMotion.__index = DashMotion

local STRIKES = { Hit = true, Blocked = true }

function DashMotion.attach(character, combatant, headingFor: (direction: string) -> Vector3)
	local self = setmetatable({
		character = character,
		headingFor = headingFor,
		run = nil,
	}, DashMotion)

	character.Cleanup:Add(combatant.Dasher.Started:Connect(function(dash)
		self:Start(dash)
	end))
	character.Cleanup:Add(character.Status.Removed:Connect(function(name)
		if name == "Dashing" then
			self:Stop()
		end
	end))
	character.Cleanup:Add(character.Status.Added:Connect(function(name)
		if name == "Attacking" then
			self:Blend(Config.Blend.AttackOverDash)
		elseif name == "Skill" then
			self:Blend(Config.Blend.SkillOverDash)
		end
	end))
	character.Cleanup:Add(combatant.Attacker.Contact:Connect(function(claim, strikes)
		if claim.Swing.Move == combatant.Fighter.Kit.DashStrike then
			self:Strike(strikes)
		end
	end))
	return self
end

function DashMotion:Start(dash)
	local character = self.character
	local status = character.Status
	local direction = dash.Direction
	local duration = Config.Actions[dash.Action].Duration
	local isOverAttack = status:Has("Attacking")

	status:Add("NoLean", duration, nil, dash.Id)
	status:Add("NoParkour", Config.NoParkourTime, nil, dash.Id)
	status:Add("QuietJump", Config.QuietJumpTime, nil, dash.Id)

	local run = { Direction = direction, StartedAt = os.clock(), Tracks = {} }
	run.mover = Mover.Start(character.Root, {
		Velocity = self.headingFor(direction) * DashRules.speedAt(direction, 0),
		Force = Vector3.new(Config.HorizontalForce, self:VerticalForce(), Config.HorizontalForce),
		Duration = duration,
		OnStop = function()
			if run.step then
				run.step:Disconnect()
			end
		end,
	})
	run.step = RunService.PreSimulation:Connect(function()
		local elapsed = os.clock() - run.StartedAt
		run.mover:SetVelocity(self.headingFor(direction) * DashRules.speedAt(direction, elapsed))
	end)
	self.run = run
	self:PlayClips(run)
	if isOverAttack then
		self:Blend(Config.Blend.DashOverAttack)
	end
end

function DashMotion:PlayClips(run)
	local clips = self.character.Clips
	local isSide = DashRules.isSide(run.Direction)
	local options = {
		Priority = View.Priority,
		Fade = if isSide then View.SideFade else View.Fade,
		Speed = if isSide then View.SideSpeed else 1,
	}
	local track = clips:Play("Dash" .. run.Direction, options)
	table.insert(run.Tracks, track)
	if isSide then
		self:Settle(run)
	end
	if not track or run.Direction ~= "Forward" then
		return
	end
	local loop = clips:Get("DashForwardLoop")
	table.insert(run.Tracks, loop)
	run.LoopStart = track.Stopped:Once(function()
		if self.run == run then
			clips:Play("DashForwardLoop", { Priority = View.Priority, Fade = View.Fade, Looped = true })
		end
	end)
end

function DashMotion:Settle(run)
	task.delay(View.SideHold, function()
		local track = run.Tracks[1]
		if self.run == run and track and not run.IsBlended then
			run.IsSettling = true
			local endsAt = run.StartedAt + Config.Kinds[run.Direction].Duration
			track:Stop(math.max(endsAt - os.clock(), View.StrikeFade))
		end
	end)
end

function DashMotion:Stop()
	local run = self.run
	if not run then
		return
	end
	self.run = nil
	run.mover:Stop("Finished")
	if run.LoopStart then
		run.LoopStart:Disconnect()
	end

	local root = self.character.Root
	local isEarly = os.clock() - run.StartedAt < Config.Kinds[run.Direction].Duration - 0.05
	if isEarly and not Mover.Get(root) then
		root.AssemblyLinearVelocity *= Vector3.yAxis
	end
	if isEarly or run.Direction == "Forward" then
		for _, track in run.Tracks do
			track:Stop(View.Fade)
		end
	end
end

function DashMotion:Strike(strikes)
	for _, strike in strikes do
		if STRIKES[strike.Guess] then
			self:Stop()
			self.character.Clips:Play("DashForwardStrike", {
				Priority = View.Priority,
				Fade = View.StrikeFade,
				From = View.StrikeFrom,
			})
			return
		end
	end
end

function DashMotion:Blend(weight: number)
	local run = self.run
	local track = run and run.Tracks[1]
	if not track or run.IsSettling or not DashRules.isSide(run.Direction) then
		return
	end
	run.IsBlended = true
	track:AdjustWeight(weight, Config.Blend.Fade)
	task.delay(Config.Blend.StopAfter, function()
		if self.run == run or self.run == nil then
			track:Stop(Config.Blend.Fade)
		end
	end)
end

function DashMotion:VerticalForce(): number
	local character = self.character
	local down = -Vector3.yAxis * Config.LedgeProbe
	local ground = workspace:Raycast(character.Root.Position, down, MapCast.params(character.Model))
	return if ground then Config.VerticalForce.Ground else Config.VerticalForce.Ledge
end

return DashMotion
