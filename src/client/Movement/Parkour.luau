local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Config = require(Framework.Config.Parkour)
local MapCast = require(Framework.Util.MapCast)
local MoveRules = require(Framework.Rules.MoveRules)
local Mover = require(Framework.Motion.Mover)

local Parkour = {}
Parkour.__index = Parkour

local UP = Vector3.yAxis

function Parkour.new(character, locomotion, isJumpHeld: () -> boolean)
	local self = setmetatable({
		character = character,
		locomotion = locomotion,
		isJumpHeld = isJumpHeld,
		wallJumps = 0,
		cast = MapCast.params(character.Model),
	}, Parkour)

	character.Cleanup:Add(RunService.Heartbeat:Connect(function()
		self:Step()
	end))
	character.Cleanup:Add(locomotion.Landed:Connect(function()
		self.wallJumps = 0
		character.Status:Remove("WallJumpCooldown")
	end))
	return self
end

function Parkour:Step()
	local status = self.character.Status
	if not self.locomotion.Sprinting or status:Has("NoParkour") then
		return
	end
	if self.locomotion.Airborne and self.isJumpHeld() and self:TryWallJump() then
		return
	end
	if not status:Has("VaultCooldown", "JustJumped") then
		self:TryVault()
	end
end

function Parkour:Ray(height: number, direction: Vector3): RaycastResult?
	return workspace:Raycast(self.character.Root.Position + UP * height, direction, self.cast)
end

function Parkour:FindVault(look: Vector3)
	local config = Config.Vault
	local origin = self.character.Root.Position
	local wall = workspace:Spherecast(origin, config.ProbeRadius, look * config.ProbeDistance, self.cast)
	if not wall or math.abs(wall.Normal.Y) > config.WallSteepness then
		return nil
	end
	if not self:Ray(config.BodyProbeHeight, look * config.BodyProbeDistance) then
		return nil
	end
	if self:Ray(config.TopProbeHeight, look * (wall.Distance + config.TopProbeInset)) then
		return nil
	end

	local above = wall.Position + look * config.TopProbeInset + UP * config.TopProbeHeight
	local top = workspace:Raycast(above, -UP * config.TopProbeDepth, self.cast)
	if not top then
		return nil
	end

	local rise = top.Position.Y - wall.Position.Y
	local isLow = rise <= config.LowRise and wall.Distance >= config.LowDistance
	local vault = if isLow then config.Low else config.Medium
	if self:Ray(vault.ClearHeight, look * vault.ClearDistance) then
		return nil
	end
	return vault
end

function Parkour:TryVault(): boolean
	local config = Config.Vault
	local character = self.character
	local look = character:FlatLook()
	local vault = self:FindVault(look)
	if not vault then
		return false
	end

	character.Status:Add("VaultCooldown", config.CooldownTime)
	character.Status:Add("NoJump", config.NoJumpTime)
	character.Status:Add("NoParkour", config.NoParkourTime)
	character.Clips:Play(vault.Clip, {})

	local phases = {}
	for index, phase in vault.Phases do
		phases[index] = {
			Velocity = look * phase.Forward + UP * phase.Up,
			Force = Vector3.one * config.Force,
			Duration = phase.Time,
		}
	end
	Mover.Sequence(character.Root, phases)
	return true
end

function Parkour:WallJumpLimit(): number
	local humanoid = self.character.Humanoid
	local isHurt = humanoid.Health < humanoid.MaxHealth * Config.WallJump.HurtHealth
	return if isHurt then Config.WallJump.MaxWhenHurt else Config.WallJump.MaxPerAirtime
end

function Parkour:FindWall(): RaycastResult?
	local input = self.locomotion.Input
	local side = MoveRules.direction(input)
	if side ~= "Left" and side ~= "Right" then
		return nil
	end
	local right = workspace.CurrentCamera.CFrame.RightVector
	local reach = Vector3.new(right.X, 0, right.Z).Unit * input.X * Config.WallJump.ProbeDistance
	return self:Ray(Config.WallJump.ProbeHeight, reach)
end

function Parkour:TryWallJump(): boolean
	local config = Config.WallJump
	local character = self.character
	local limit = self:WallJumpLimit()
	if self.wallJumps >= limit or character.Status:Has("WallJumpCooldown") then
		return false
	end
	local wall = self:FindWall()
	if not wall then
		return false
	end

	self.wallJumps += 1
	character.Status:Add("WallJumpCooldown", config.CooldownTime)
	character.Status:Add("VaultCooldown", config.VaultCooldownTime)
	character.Status:Add("NoJump", config.NoJumpTime)

	local away = Vector3.new(wall.Normal.X, 0, wall.Normal.Z).Unit
	local isLeft = self.locomotion.Input.X < 0
	character.Clips:Play(if isLeft then "WallJumpLeft" else "WallJumpRight", {})
	self:Leap(away, character:FlatLook(), limit == config.MaxWhenHurt)
	return true
end

function Parkour:Leap(away: Vector3, look: Vector3, isHurt: boolean)
	local cling = Config.WallJump.Cling
	local leap = Config.WallJump.Leap
	local root = self.character.Root

	Mover.Sequence(root, {
		{
			Velocity = -away * cling.Toward + UP * cling.Up,
			Force = Vector3.one * cling.Force,
			Duration = cling.Time,
		},
	}, function()
		local isWallAhead = self:Ray(0, look * leap.AheadProbe) ~= nil
		local rise = if isWallAhead then leap.UpAgainstWall else leap.Up
		if isHurt then
			rise *= Config.WallJump.HurtUpScale
		end

		local velocity = away * leap.Away + look * leap.Forward + UP * rise
		local startedAt = os.clock()
		local step
		local mover = Mover.Start(root, {
			Velocity = velocity,
			Force = Vector3.one * leap.Force,
			Duration = leap.Time,
			OnStop = function()
				if step then
					step:Disconnect()
				end
			end,
		})
		step = RunService.PreSimulation:Connect(function()
			local alpha = math.clamp((os.clock() - startedAt) / leap.Time, 0, 1)
			mover:SetVelocity(velocity * math.lerp(1, leap.EndScale, alpha))
		end)
	end)
end

return Parkour
