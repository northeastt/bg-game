local RunService = game:GetService("RunService")

local Framework = script.Parent.Parent
local Config = require(Framework.Config.Dash)
local DashRules = require(Framework.Rules.DashRules)
local Lunge = require(script.Parent.Lunge)
local MapCast = require(Framework.Util.MapCast)
local Mover = require(script.Parent.Mover)
local Ragdoll = require(script.Parent.Ragdoll)
local View = require(Framework.Config.View).Dash

local DashMotion = {}
DashMotion.__index = DashMotion

local STRIKES = { Hit = true, Blocked = true }
local ALIGNED = 0.999

function DashMotion.attach(character, combatant, headingFor: (direction: string, current: Vector3?) -> Vector3)
	local self = setmetatable({
		character = character,
		headingFor = headingFor,
		lunge = Lunge.attach(character, combatant),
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
		if name == "Skill" then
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
	local isLunge = direction == "Forward"

	status:Add("NoLean", duration, nil, dash.Id)
	status:Add("NoParkour", Config.NoParkourTime, nil, dash.Id)
	status:Add("QuietJump", Config.QuietJumpTime, nil, dash.Id)

	local run = { Id = dash.Id, Direction = direction, StartedAt = os.clock() }
	if isLunge then
		status:Add("Lunging", duration, nil, dash.Id)
		self:Face(self:Steer(run))
	end
	run.mover = Mover.Start(character.Root, {
		Velocity = self:VelocityOf(run),
		Force = Vector3.new(Config.HorizontalForce, self:VerticalForce(), Config.HorizontalForce),
		Duration = duration,
		OnStop = function()
			if run.step then
				run.step:Disconnect()
			end
		end,
	})
	run.step = RunService.PreSimulation:Connect(function()
		run.mover:SetVelocity(self:VelocityOf(run))
	end)
	self.run = run
	self:PlayClips(run)
end

function DashMotion:VelocityOf(run): Vector3
	local elapsed = os.clock() - run.StartedAt
	if run.Direction == "Forward" then
		local heading = self:Steer(run)
		return heading * self.lunge:SpeedAt(heading, elapsed)
	end
	return self.headingFor(run.Direction) * DashRules.speedAt(run.Direction, elapsed)
end

function DashMotion:Steer(run): Vector3
	run.Heading = self.headingFor(run.Direction, run.Heading)
	return run.Heading
end

function DashMotion:Face(heading: Vector3)
	local root = self.character.Root
	if self.character:FlatLook():Dot(heading) < ALIGNED then
		root.CFrame = CFrame.lookAlong(root.Position, heading)
	end
end

function DashMotion:PlayClips(run)
	self.lunge:Release(View.Fade)
	if run.Direction == "Forward" then
		self.lunge:Begin()
		return
	end
	local isSide = DashRules.isSide(run.Direction)
	local options = {
		Priority = View.Priority,
		Fade = if isSide then View.SideFade else View.Fade,
		Speed = if isSide then View.SideSpeed else 1,
	}
	run.Track = self.character.Clips:Play("Dash" .. run.Direction, options)
	if isSide then
		self:Settle(run)
	end
end

function DashMotion:Settle(run)
	task.delay(View.SideHold, function()
		local track = run.Track
		if self.run == run and track and not run.IsBlended then
			run.IsSettling = true
			local endsAt = run.StartedAt + Config.Kinds[run.Direction].Duration
			track:Stop(math.max(endsAt - os.clock(), View.LeastFade))
		end
	end)
end

function DashMotion:Stop(hasLanded: boolean?)
	local run = self.run
	if not run then
		return
	end
	self.run = nil
	run.mover:Stop("Finished")

	local root = self.character.Root
	local isEarly = os.clock() - run.StartedAt < Config.Kinds[run.Direction].Duration - 0.05
	if isEarly and not Mover.Get(root) then
		root.AssemblyLinearVelocity *= Vector3.yAxis
	end
	if run.Direction == "Forward" then
		self.character.Status:Undo(run.Id, "Lunging")
		self.lunge:Finish(isEarly and not hasLanded)
	elseif isEarly and run.Track then
		run.Track:Stop(View.Fade)
	end
end

function DashMotion:Strike(strikes)
	for _, strike in strikes do
		if STRIKES[strike.Guess] then
			self:Stop(true)
			self.lunge:Land()
			return
		end
	end
end

function DashMotion:Blend(weight: number)
	local run = self.run
	local track = run and run.Track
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
	local params = MapCast.params(character.Model)
	params.CollisionGroup = Ragdoll.PassingGroup
	local ground = workspace:Raycast(character.Root.Position, down, params)
	return if ground then Config.VerticalForce.Ground else Config.VerticalForce.Ledge
end

return DashMotion
