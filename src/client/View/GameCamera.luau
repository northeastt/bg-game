local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local CameraRules = require(Framework.Rules.CameraRules)
local Config = require(Framework.Config.View).Camera

local GameCamera = {}

local STEP_NAME = "GameCamera"
local FIRST_PERSON_DISTANCE = 1

local function shiftLockView(): CFrame?
	local camera = workspace.CurrentCamera
	local isFirstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < FIRST_PERSON_DISTANCE
	local isLocked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter and not isFirstPerson
	return if isLocked then camera.CFrame else nil
end

function GameCamera.start(player: Player)
	local nearest = player.CameraMinZoomDistance
	player.CameraMinZoomDistance = Config.StartDistance
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	task.wait(Config.StartTime)
	player.CameraMinZoomDistance = nearest
end

function GameCamera.attach(character, shake)
	local humanoid, root = character.Humanoid, character.Root
	workspace.CurrentCamera.FieldOfView = Config.FieldOfView

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 1, function()
		if root.Parent then
			humanoid.CameraOffset = CameraRules.steady(root.CFrame, shiftLockView()) + shake:Offset()
		end
	end)
	character.Cleanup:Add(function()
		RunService:UnbindFromRenderStep(STEP_NAME)
		humanoid.CameraOffset = Vector3.zero
	end)
end

return GameCamera
