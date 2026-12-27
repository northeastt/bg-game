local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local AimRules = require(Framework.Rules.AimRules)
local Config = require(Framework.Config.LockOn)
local MapCast = require(Framework.Util.MapCast)
local Signal = require(Framework.Packages.Signal)
local Facing = require(script.Parent.Facing)
local Rivals = require(script.Parent.Parent.Combat.Rivals)

local LockOn = {}
LockOn.__index = LockOn

local STEP_NAME = "LockOnCamera"

local function livingRoot(model: Model?): BasePart?
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function LockOn.new(character, id: number)
	local self = setmetatable({
		Target = nil,
		SoftTarget = nil,
		TargetChanged = Signal.new(),
		character = character,
		id = id,
		cast = MapCast.params(character.Model),
		manualUntil = 0,
	}, LockOn)

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function(deltaTime)
		self:Step(deltaTime)
	end)
	character.Cleanup:Add(function()
		RunService:UnbindFromRenderStep(STEP_NAME)
		self:Release()
	end)
	character.Cleanup:Add(UserInputService.InputChanged:Connect(function(input)
		local isStick = input.KeyCode == Enum.KeyCode.Thumbstick2
		if isStick and Vector2.new(input.Position.X, input.Position.Y).Magnitude >= Config.ManualAimThreshold then
			self.manualUntil = os.clock() + Config.ManualAimTime
		end
	end))
	return self
end

function LockOn:Scores(): { [Model]: number }
	local origin = self.character.Root.Position
	local look = workspace.CurrentCamera.CFrame.LookVector
	local scores = {}
	for _, other in Rivals.others(self.id) do
		scores[other.Model] = AimRules.score(look, other.Position - origin)
	end
	return scores
end

function LockOn:Toggle()
	if self.Target then
		self:Release()
		return
	end
	local target = AimRules.pick(self:Scores(), self.SoftTarget)
	if target then
		self.Target = target
		self.releaseFacing = Facing.Hold()
		self.TargetChanged:Fire(target)
	end
end

function LockOn:Release()
	if not self.Target then
		return
	end
	self.Target = nil
	self.releaseFacing()
	self.TargetChanged:Fire(nil)
end

function LockOn:Step(deltaTime: number)
	if self.Target then
		self:Follow(deltaTime)
		return
	end
	local isGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	if Config.SoftTargeting and isGamepad then
		self.SoftTarget = AimRules.pick(self:Scores(), self.SoftTarget)
	else
		self.SoftTarget = nil
	end
end

function LockOn:Follow(deltaTime: number)
	local position = livingRoot(self.Target) and Rivals.positionOf(self.Target)
	local origin = self.character.Root.Position
	if not position or (position - origin).Magnitude > Config.BreakDistance then
		self:Release()
		return
	end
	if os.clock() < self.manualUntil then
		return
	end

	local camera = workspace.CurrentCamera
	local focus = camera.Focus.Position
	local aim = position + Vector3.yAxis * Config.AimHeight - focus
	if aim.Magnitude < 1e-3 then
		return
	end
	local look = AimRules.steer(camera.CFrame.LookVector, aim, deltaTime)
	local distance = math.max(Config.MinimumCameraDistance, (camera.CFrame.Position - focus).Magnitude)
	local wall = workspace:Raycast(focus, -look * distance, self.cast)
	if wall then
		distance = math.max(0, wall.Distance - Config.WallPadding)
	end
	camera.CFrame = CFrame.lookAlong(focus - look * distance, look)
end

function LockOn:FaceSoftTarget()
	local isMouseLocked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	local targetRoot = livingRoot(self.SoftTarget)
	if not Config.AttackHoming or self.Target or isMouseLocked or not targetRoot then
		return
	end
	local root = self.character.Root
	local flat = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then
		root.CFrame = CFrame.lookAlong(root.Position, flat)
	end
end

return LockOn
