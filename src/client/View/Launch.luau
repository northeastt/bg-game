local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Config = require(Framework.Config.View).Launch
local MapCast = require(Framework.Util.MapCast)

local Launch = {}
Launch.__index = Launch

local RIG_NAME = "RagdollRig"
local ROOT_NAME = "HumanoidRootPart"
local STANDING, LYING = 3, 1
local GROUND_PROBE = -Vector3.yAxis * 20
local WALL_PROBE = 60
local LOOKS = { "DataModelMesh", "FaceInstance", "SurfaceAppearance", "WrapLayer", "WrapTarget" }
local WEARS = { "Clothing", "ShirtGraphic", "BodyColors", "CharacterMesh" }

local running = {}

local function isAny(item: Instance, classes): boolean
	for _, class in classes do
		if item:IsA(class) then
			return true
		end
	end
	return false
end

local function smooth(alpha: number): number
	alpha = math.clamp(alpha, 0, 1)
	return alpha * alpha * (3 - 2 * alpha)
end

local function copyPart(part: BasePart): BasePart
	local copy = part:Clone()
	for _, item in copy:GetChildren() do
		if not isAny(item, LOOKS) then
			item:Destroy()
		end
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.LocalTransparencyModifier = 0
	return copy
end

local function hide(model: Model)
	local hidden = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			hidden[item] = item.LocalTransparencyModifier
			item.LocalTransparencyModifier = 1
		end
	end
	return hidden
end

local function roomFor(root: BasePart, direction: Vector3, cast: RaycastParams): number
	local wall = workspace:Raycast(root.Position, direction * WALL_PROBE, cast)
	return if wall then math.max(wall.Distance - LYING, 0) else math.huge
end

local function copyBody(model: Model)
	local ghost = Instance.new("Model")
	ghost.Name = "Launch"
	local parts = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") or item.Name == ROOT_NAME or item:FindFirstAncestor(RIG_NAME) then
			continue
		end
		local copy = copyPart(item)
		copy.Parent = ghost
		table.insert(parts, { Real = item, Copy = copy })
	end
	for _, item in model:GetChildren() do
		if isAny(item, WEARS) then
			item:Clone().Parent = ghost
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = ghost
	return ghost, parts
end

function Launch.new(model: Model, push, direction: Vector3)
	local root = model:FindFirstChild(ROOT_NAME) :: BasePart?
	local rig = model:FindFirstChild(RIG_NAME)
	if not root or not rig or rig:GetAttribute("Limp") then
		return nil
	end

	local cast = MapCast.params(model)
	local ground = workspace:Raycast(root.Position, GROUND_PROBE, cast)
	local ghost, parts = copyBody(model)
	local self = setmetatable({
		root = root,
		rig = rig,
		ghost = ghost,
		parts = parts,
		push = push,
		direction = direction,
		room = roomFor(root, direction, cast),
		from = root.CFrame,
		floor = if ground then ground.Position.Y else -math.huge,
		tip = if (push.Up or 0) < 0 then Config.Slam else Config.Launch,
		elapsed = 0,
		blendAt = nil,
		IsOver = false,
	}, Launch)
	for _, part in parts do
		part.Pose = root.CFrame:ToObjectSpace(part.Real.CFrame)
		part.Copy.CFrame = part.Real.CFrame
	end
	self.hidden = hide(model)
	ghost.Parent = workspace
	return self
end

function Launch:Frame(elapsed: number): CFrame
	local push = self.push
	local pushed = math.min(elapsed, push.Time)
	local after = elapsed - pushed
	local slide = (1 - math.exp(-Config.Drag * after)) / Config.Drag
	local flat = self.direction * math.min(push.Forward * (pushed + slide), self.room)
	local up = push.Up or 0
	local rise = up * elapsed - workspace.Gravity * after * after / 2

	local angle = self.tip.Angle * smooth(elapsed / self.tip.Time)
	local lowest = self.floor + STANDING * math.cos(angle) + LYING * math.sin(angle)
	local start = self.from.Position
	local height = math.max(start.Y + rise, math.min(lowest, start.Y + LYING))
	local position = Vector3.new(start.X + flat.X, height, start.Z + flat.Z)
	return CFrame.new(position)
		* CFrame.fromAxisAngle(Vector3.yAxis:Cross(self.direction), angle)
		* self.from.Rotation
end

function Launch:TryBlend()
	if self.isRejected or self.elapsed >= Config.GiveUp then
		self.blendAt = self.elapsed
		self.blendTime = Config.RejectTime
		return
	elseif not self.limpAt then
		return
	end
	self.limpFrom = self.limpFrom or self.root.Position
	local hasMoved = (self.root.Position - self.limpFrom).Magnitude >= Config.MovedDistance
	if hasMoved or self.elapsed - self.limpAt >= Config.CatchUp then
		self.blendAt = self.elapsed
		self.blendTime = math.clamp(self.elapsed * Config.BlendPerDelay, Config.BlendTime.Min, Config.BlendTime.Max)
	end
end

function Launch:Step(deltaTime: number)
	if self.IsOver then
		return
	elseif not self.root:IsDescendantOf(workspace) then
		self:Finish()
		return
	end
	self.elapsed += deltaTime
	local isLimp = self.rig:GetAttribute("Limp") == true
	if isLimp then
		self.limpAt = self.limpAt or self.elapsed
	end
	if not self.blendAt then
		self:TryBlend()
	end

	local alpha = if self.blendAt then smooth((self.elapsed - self.blendAt) / self.blendTime) else 0
	if alpha >= 1 then
		self:Finish()
		return
	end
	local real = self.root.CFrame
	local frame = self:Frame(self.elapsed):Lerp(real, alpha)
	local copies, frames = table.create(#self.parts), table.create(#self.parts)
	for index, part in self.parts do
		local pose = real:ToObjectSpace(part.Real.CFrame)
		if not self.limpAt then
			part.Pose = pose
		end
		copies[index] = part.Copy
		frames[index] = frame * part.Pose:Lerp(pose, alpha)
	end
	workspace:BulkMoveTo(copies, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Launch:Reject()
	self.isRejected = true
end

function Launch:Finish()
	if self.IsOver then
		return
	end
	self.IsOver = true
	for item, shown in self.hidden do
		item.LocalTransparencyModifier = shown
	end
	self.ghost:Destroy()
	if self.step then
		self.step:Disconnect()
	end
end

function Launch.play(model: Model, push, direction: Vector3)
	if running[model] then
		running[model]:Finish()
	end
	local launch = Launch.new(model, push, direction)
	running[model] = launch
	if not launch then
		return nil
	end
	launch.step = RunService.PreRender:Connect(function(deltaTime)
		launch:Step(deltaTime)
		if launch.IsOver and running[model] == launch then
			running[model] = nil
		end
	end)
	return launch
end

return Launch
