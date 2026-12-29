local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Config = require(Framework.Config.View).Launch
local HitMotion = require(Framework.Motion.HitMotion)
local Ragdoll = require(Framework.Motion.Ragdoll)

local Rivals = require(script.Parent.Parent.Combat.Rivals)

local Launch = {}
Launch.__index = Launch

local RIG_NAME = "RagdollRig"
local ROOT_NAME = "HumanoidRootPart"
local TWIN = "LaunchTwin"
local LOOKS = { "DataModelMesh", "FaceInstance", "SurfaceAppearance", "WrapLayer", "WrapTarget" }
local PHYSICAL = { "BasePart", "Attachment", "JointInstance", "WeldConstraint", "Constraint", "Folder", "Accoutrement", "Model" }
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

local function addHumanoid(model: Model): Humanoid
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	return humanoid
end

local function copyPart(part: BasePart): BasePart?
	local copy = part:Clone() :: BasePart?
	if not copy then
		return nil
	end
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

local function copyPhysics(model: Model): (Model, { [BasePart]: BasePart })
	local originals = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(originals, item)
			item:SetAttribute(TWIN, #originals)
		end
	end
	local wasArchivable = model.Archivable
	model.Archivable = true
	local body = model:Clone()
	model.Archivable = wasArchivable
	for _, item in originals do
		item:SetAttribute(TWIN, nil)
	end
	body.Name = "LaunchBody"
	for _, tag in body:GetTags() do
		body:RemoveTag(tag)
	end
	for name in body:GetAttributes() do
		body:SetAttribute(name, nil)
	end

	local twins = {}
	local copies = body:GetDescendants()
	for _, copy in copies do
		if copy:IsA("BasePart") then
			local item = originals[copy:GetAttribute(TWIN)]
			copy:SetAttribute(TWIN, nil)
			twins[item] = copy
			copy.CFrame = item.CFrame
			copy.Anchored = false
			copy.CanTouch = false
			copy.CanQuery = false
			copy.Transparency = 1
		end
	end
	for _, copy in copies do
		if not isAny(copy, PHYSICAL) or copy:IsA("LinearVelocity") then
			copy:Destroy()
		end
	end
	return body, twins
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
		if copy then
			copy.Parent = ghost
			table.insert(parts, { Real = item, Copy = copy })
		end
	end
	for _, item in model:GetChildren() do
		local copy = if isAny(item, WEARS) then item:Clone() else nil
		if copy then
			copy.Parent = ghost
		end
	end
	addHumanoid(ghost).EvaluateStateMachine = false
	return ghost, parts
end

local function isStill(root: BasePart): boolean
	return root.AssemblyLinearVelocity.Magnitude <= Config.SettleSpeed
		and root.AssemblyAngularVelocity.Magnitude <= Config.SettleSpin
end

function Launch.new(model: Model, push, direction: Vector3)
	local root = model:FindFirstChild(ROOT_NAME) :: BasePart?
	local rig = model:FindFirstChild(RIG_NAME)
	if not root or not rig then
		return nil
	end

	local ghost, parts = copyBody(model)
	local body, twins = copyPhysics(model)
	for _, part in parts do
		part.Body = twins[part.Real]
		part.Copy.CFrame = part.Real.CFrame
	end
	local self = setmetatable({
		model = model,
		root = root,
		rig = rig,
		ghost = ghost,
		body = body,
		bodyRoot = twins[root],
		parts = parts,
		hidden = hide(model),
		from = root.Position,
		lastPlace = root.Position,
		trail = {},
		drift = Vector3.zero,
		elapsed = 0,
		pushedAt = 0,
		blendAt = nil,
		IsOver = false,
	}, Launch)

	Ragdoll.SetJoints(body, true, true)
	Ragdoll.SetPreview(body)
	body.Parent = workspace
	Ragdoll.SetBody(addHumanoid(body), true)
	ghost.Parent = workspace
	self.bodyRoot.AssemblyLinearVelocity = root.AssemblyLinearVelocity
	self:Push(push, direction)
	return self
end

function Launch:Push(push, direction: Vector3)
	self.direction = direction
	self.isSlam = (push.Up or 0) < 0
	self.pushSpeed = Vector2.new(push.Forward, push.Up or 0).Magnitude
	self.pushedAt = self.elapsed
	HitMotion.push({ Root = self.bodyRoot }, {
		Forward = push.Forward,
		Up = push.Up,
		Time = push.Time,
		Force = push.Force,
		Tip = push.Tip,
	}, direction)
end

function Launch:PlaceAt(time: number): Vector3
	local trail = self.trail
	for index = #trail, 1, -1 do
		local point = trail[index]
		if point.Time <= time then
			local after = trail[index + 1]
			if not after then
				return point.Position
			end
			return point.Position:Lerp(after.Position, (time - point.Time) / (after.Time - point.Time))
		end
	end
	return self.from
end

function Launch:FindDelay(): number?
	local isFast = self.isSlam or self.root.AssemblyLinearVelocity.Magnitude >= self.pushSpeed / 2
	self.isLaunched = self.isLaunched or (self.wasLimp and isFast)
	local moved = (self.root.Position - self.from).Magnitude
	if not self.isLaunched or moved < Config.StartDistance then
		return nil
	end
	for _, point in self.trail do
		if (point.Position - self.from).Magnitude >= moved then
			return self.elapsed - point.Time
		end
	end
	return nil
end

function Launch:Follow(deltaTime: number)
	local place = self.bodyRoot.Position
	local ahead = math.max((place - self.lastPlace):Dot(self.direction), 0)
	self.lastPlace = place
	table.insert(self.trail, { Time = self.elapsed, Position = place })
	self.delay = self.delay or self:FindDelay()
	if self.delay then
		local apart = self.root.Position - self:PlaceAt(self.elapsed - self.delay)
		local wanted = Vector3.new(apart.X, 0, apart.Z)
		local change = (wanted - self.drift) * (1 - math.exp(-Config.FollowRate * deltaTime))
		local tooFarBack = -ahead * Config.FollowGive - change:Dot(self.direction)
		self.drift += change + self.direction * math.max(tooFarBack, 0)
	end
end

function Launch:Blend(duration: number)
	self.blendAt = self.elapsed
	self.blendTime = duration
end

function Launch:TryBlend()
	local isLimp = self.rig:GetAttribute("Limp") == true
	self.wasLimp = self.wasLimp or isLimp
	if self.isRejected or (self.wasLimp and not isLimp) or (not isLimp and self.elapsed >= Config.GiveUp) then
		self:Blend(Config.RejectTime)
		return
	elseif not isLimp then
		return
	end
	local sincePush = self.elapsed - self.pushedAt
	local isDown = self.delay and sincePush - self.delay >= Config.SettleFrom
	if (isDown and isStill(self.root) and isStill(self.bodyRoot)) or sincePush >= Config.SettleBy then
		self:Blend(Config.BlendTime)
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
	if self.seen then
		self:StandUp(deltaTime)
		return
	elseif not self.bodyRoot:IsDescendantOf(workspace) then
		self:Finish()
		return
	end
	self:Follow(deltaTime)
	if not self.blendAt then
		self:TryBlend()
	end

	local alpha = if self.blendAt then smooth((self.elapsed - self.blendAt) / self.blendTime) else 0
	if alpha >= 1 then
		if self.isRejected or self.rig:GetAttribute("Limp") ~= true then
			self:Finish()
		else
			self:Rest()
			self:StandUp(deltaTime)
		end
		return
	end
	local real = self.root.CFrame
	local own = self.bodyRoot.CFrame
	local frame = (own + self.drift):Lerp(real, alpha)
	local isEscaping = self.wasLimp and self.rig:GetAttribute("Limp") ~= true
	Rivals.showAt(self.model, if self.isRejected or isEscaping then nil else frame.Position)
	local copies, frames = table.create(#self.parts), table.create(#self.parts)
	for index, part in self.parts do
		local realPose = real:ToObjectSpace(part.Real.CFrame)
		local ownPose = if part.Body then own:ToObjectSpace(part.Body.CFrame) else realPose
		copies[index] = part.Copy
		frames[index] = frame * ownPose:Lerp(realPose, alpha)
	end
	workspace:BulkMoveTo(copies, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Launch:Rest()
	Rivals.showAt(self.model, nil)
	self.body:Destroy()
	self.seen = self.root.CFrame
	self.between = self.seen
	for _, part in self.parts do
		part.Pose = self.seen:ToObjectSpace(part.Real.CFrame)
	end
end

function Launch:StandUp(deltaTime: number)
	local real = self.root.CFrame
	local step = 1 - math.exp(-Config.StandRate * deltaTime)
	self.between = self.between:Lerp(real, step)
	self.seen = self.seen:Lerp(self.between, step)
	if self.rig:GetAttribute("Limp") ~= true then
		self.upAt = self.upAt or self.elapsed
		if (real.Position - self.seen.Position).Magnitude > Config.StandGap then
			self.upAt = math.min(self.upAt, self.elapsed - Config.StandTime)
		end
	end

	local alpha = if self.upAt then smooth((self.elapsed - self.upAt - Config.StandTime) / Config.StandFade) else 0
	if alpha >= 1 then
		self:Finish()
		return
	end
	local frame = self.seen:Lerp(real, alpha)
	local copies, frames = table.create(#self.parts), table.create(#self.parts)
	for index, part in self.parts do
		local pose = real:ToObjectSpace(part.Real.CFrame)
		part.Pose = part.Pose:Lerp(pose, step)
		copies[index] = part.Copy
		frames[index] = frame * part.Pose:Lerp(pose, alpha)
	end
	workspace:BulkMoveTo(copies, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Launch:Reject()
	self.isRejected = true
	Rivals.showAt(self.model, nil)
end

function Launch:Finish()
	if self.IsOver then
		return
	end
	self.IsOver = true
	Rivals.showAt(self.model, nil)
	for item, shown in self.hidden do
		item.LocalTransparencyModifier = shown
	end
	self.ghost:Destroy()
	self.body:Destroy()
	if self.step then
		self.step:Disconnect()
	end
end

function Launch.play(model: Model, push, direction: Vector3)
	local current = running[model]
	if current and not current.blendAt then
		current:Push(push, direction)
		return current
	elseif current then
		current:Finish()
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
