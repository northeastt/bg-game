local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local CameraRules = require(Framework.Rules.CameraRules)

local HeadCamera = {}

local STEP_NAME = "HeadCamera"
local FIRST_PERSON_DISTANCE = 1

local function shiftLockView(): CFrame?
	local camera = workspace.CurrentCamera
	local isFirstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < FIRST_PERSON_DISTANCE
	local isLocked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter and not isFirstPerson
	return if isLocked then camera.CFrame else nil
end

function HeadCamera.attach(character, shake)
	local humanoid, root = character.Humanoid, character.Root
	local fromRoot, speed = nil, Vector3.zero

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 1, function(deltaTime)
		local head = character.Model:FindFirstChild("Head")
		if head and root.Parent then
			local target = CameraRules.target(head.Position - root.Position)
			fromRoot, speed = CameraRules.follow(fromRoot or target, speed, target, deltaTime)
			humanoid.CameraOffset = CameraRules.toCameraOffset(fromRoot, root.CFrame, shiftLockView()) + shake:Offset()
		end
	end)
	character.Cleanup:Add(function()
		RunService:UnbindFromRenderStep(STEP_NAME)
		humanoid.CameraOffset = Vector3.zero
	end)
end

return HeadCamera
