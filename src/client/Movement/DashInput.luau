local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local BufferTime = require(Framework.Config.Combat).Attack.BufferTime
local Config = require(Framework.Config.Dash)
local DashRules = require(Framework.Rules.DashRules)
local HitBox = require(Framework.Rules.HitBox)
local MoveRules = require(Framework.Rules.MoveRules)
local Facing = require(script.Parent.Facing)

local DashInput = {}
DashInput.__index = DashInput

function DashInput.new(character, combatant, locomotion)
	local self = setmetatable({
		character = character,
		combatant = combatant,
		locomotion = locomotion,
		isHeld = false,
		pressedAt = -math.huge,
	}, DashInput)

	character.Cleanup:Add(combatant.Dasher.Started:Connect(function(dash)
		self.pressedAt = -math.huge
		if Config.Kinds[dash.Direction].FacesCamera then
			Facing.HoldFor(Config.FaceCameraTime)
		end
	end))
	return self
end

function DashInput:Hold(isHeld: boolean)
	self.isHeld = isHeld
	if isHeld then
		self.pressedAt = os.clock()
		self.combatant:Dash(self:Direction())
	end
end

function DashInput:Step()
	local isWaiting = self.isHeld or os.clock() - self.pressedAt <= BufferTime
	if isWaiting and not self.character.Status:Has("Ragdolled") then
		self.combatant:Dash(self:Direction())
	end
end

function DashInput:Direction(): string
	local isGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	return MoveRules.direction(self.locomotion.Input, if isGamepad then Config.GamepadSideBias else 1)
end

function DashInput:HeadingFor(direction: string, current: Vector3?): Vector3
	local camera = workspace.CurrentCamera.CFrame
	if direction == "Forward" then
		local cameraLook = if Facing.isCameraLed() then HitBox.flat(camera.LookVector) else nil
		return DashRules.aim(current, self.character:FlatLook(), self.character.Humanoid.MoveDirection, cameraLook)
	end

	local right = Vector3.new(camera.RightVector.X, 0, camera.RightVector.Z).Unit
	if direction == "Back" then
		return right:Cross(Vector3.yAxis)
	end
	return if direction == "Right" then right else -right
end

return DashInput
