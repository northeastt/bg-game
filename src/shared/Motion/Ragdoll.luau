local PhysicsService = game:GetService("PhysicsService")

local LimpPose = require(script.Parent.LimpPose)
local MapCast = require(script.Parent.Parent.Util.MapCast)

local Ragdoll = { PassingGroup = "Passing" }

local GROUP = "Ragdoll"
local FIGHTER_GROUP = "Fighter"
local PASSING_GROUP = Ragdoll.PassingGroup
local LIMP_GROUP = "Limp"
local PREVIEW_GROUP = "RagdollPreview"
local RIG_NAME = "RagdollRig"
local COLLIDER_SCALE = 0.85
local COLLIDER_PHYSICS = PhysicalProperties.new(1, 0.3, 0, 1, 100)
local ONE_PIECE = "Body"
local ONE_PIECE_SCALE = 0.95
local TIP_SPEED = 3
local STEADY_TILT = 0.95
local TOUCH_DEPTH = 0.2
local GROUND_REACH = 1
local FLAT_ENOUGH = 0.2
local LIMB_JOINTS = { "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }

local function addAttachment(name: string, frame: CFrame, part: BasePart): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = frame
	attachment.Parent = part
	return attachment
end

local function addSocket(motor: Motor6D, rig: Folder)
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = motor.Name
	socket.Attachment0 = addAttachment(motor.Name .. "Socket0", motor.C0, motor.Part0 :: BasePart)
	socket.Attachment1 = addAttachment(motor.Name .. "Socket1", motor.C1, motor.Part1 :: BasePart)
	socket.LimitsEnabled = false
	socket.MaxFrictionTorque = 0
	socket.Restitution = 0
	socket.Enabled = false
	socket.Parent = rig
end

local function addCollider(limb: BasePart, rig: Folder): Part
	local collider = Instance.new("Part")
	collider.Name = limb.Name
	collider.Size = limb.Size * COLLIDER_SCALE
	collider.CFrame = limb.CFrame
	collider.Transparency = 1
	collider.Massless = true
	collider.CanCollide = false
	collider.CanTouch = false
	collider.CanQuery = false
	collider.CollisionGroup = GROUP
	collider.CustomPhysicalProperties = COLLIDER_PHYSICS

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = collider
	weld.Parent = collider
	collider.Parent = rig
	return collider
end

local function addCapsule(body: BasePart, rig: Folder)
	local size = body.Size * ONE_PIECE_SCALE
	local width = math.min(size.X, size.Z)
	local length = math.max(size.Y - width, 0.1)
	local function add(shape: Enum.PartType, shapeSize: Vector3, offset: CFrame)
		local collider = addCollider(body, rig)
		collider.Shape = shape
		collider.Size = shapeSize
		collider.CFrame = body.CFrame * offset
	end
	add(Enum.PartType.Cylinder, Vector3.new(length, width, width), CFrame.Angles(0, 0, math.pi / 2))
	add(Enum.PartType.Ball, Vector3.one * width, CFrame.new(0, length / 2, 0))
	add(Enum.PartType.Ball, Vector3.one * width, CFrame.new(0, -length / 2, 0))
end

local function onePieceOf(character: Model): BasePart?
	local body = character:FindFirstChild(ONE_PIECE)
	return if body and body:IsA("BasePart") then body else nil
end

local function addLimbs(torso: BasePart, rig: Folder)
	addCollider(torso, rig)
	for _, name in LIMB_JOINTS do
		local motor = torso:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			addSocket(motor, rig)
			addCollider(motor.Part1 :: BasePart, rig)
		end
	end
end

local function setGroup(character: Model, group: string)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.CollisionGroup ~= GROUP then
			part.CollisionGroup = group
		end
	end
end

local function isInside(character: Model, frame: CFrame, size: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	for _, part in workspace:GetPartBoundsInBox(frame, size, params) do
		if part.CollisionGroup == FIGHTER_GROUP then
			return true
		end
	end
	return false
end

local function tip(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyAngularVelocity += root.CFrame.RightVector * TIP_SPEED
	end
end

function Ragdoll.RegisterGroups()
	for _, group in { GROUP, FIGHTER_GROUP, PASSING_GROUP, LIMP_GROUP, PREVIEW_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(GROUP, FIGHTER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, true)
	PhysicsService:CollisionGroupSetCollidable(PREVIEW_GROUP, GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(PREVIEW_GROUP, FIGHTER_GROUP, false)
	for _, group in { GROUP, FIGHTER_GROUP, PASSING_GROUP, PREVIEW_GROUP } do
		PhysicsService:CollisionGroupSetCollidable(PASSING_GROUP, group, false)
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(LIMP_GROUP, group.name, false)
	end
end

function Ragdoll.Build(character: Model)
	local torso = character:FindFirstChild("Torso")
	if not torso or character:FindFirstChild(RIG_NAME) then
		return
	end

	setGroup(character, FIGHTER_GROUP)
	local rig = Instance.new("Folder")
	rig.Name = RIG_NAME
	local body = onePieceOf(character)
	if body then
		addCapsule(body, rig)
	else
		addLimbs(torso, rig)
	end
	rig:SetAttribute("Limp", false)
	rig.Parent = character

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.RequiresNeck = false
		humanoid.BreakJointsOnDeath = false
	end
end

function Ragdoll.SetJoints(character: Model, isLimp: boolean, ownsBody: boolean?)
	local root = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("Torso")
	local rig = character:FindFirstChild(RIG_NAME)
	if not root or not torso or not rig then
		return
	end

	if ownsBody then
		if isLimp then
			LimpPose.Start(root, torso, rig)
		else
			LimpPose.Stop(root, torso, rig)
		end
	end
	if isLimp and not rig:GetAttribute("Limp") and onePieceOf(character) then
		tip(character)
	end
	setGroup(character, if isLimp then LIMP_GROUP else PASSING_GROUP)
	for _, item in rig:GetChildren() do
		if item:IsA("BallSocketConstraint") then
			local motor = torso:FindFirstChild(item.Name)
			if motor and motor:IsA("Motor6D") then
				motor.Enabled = not isLimp
			end
			item.Enabled = isLimp
		elseif item:IsA("BasePart") then
			item.CanCollide = isLimp
		end
	end
	rig:SetAttribute("Limp", isLimp)
end

function Ragdoll.IsLimp(character: Model): boolean
	local rig = character:FindFirstChild(RIG_NAME)
	return rig ~= nil and rig:GetAttribute("Limp") == true
end

function Ragdoll.UpdateSolid(character: Model, isDashing: boolean)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = character:FindFirstChild("Torso") :: BasePart?
	if not root or not torso or torso.CollisionGroup == LIMP_GROUP then
		return
	end

	local wasSolid = torso.CollisionGroup == FIGHTER_GROUP
	local isSolid = not isDashing and root.CFrame.UpVector.Y >= STEADY_TILT
	if isSolid and wasSolid then
		isSolid = not isInside(character, torso.CFrame, torso.Size - Vector3.one * TOUCH_DEPTH * 2)
	elseif isSolid then
		isSolid = not isInside(character, root.CFrame, root.Size) and not isInside(character, torso.CFrame, torso.Size)
	end
	if isSolid ~= wasSolid then
		setGroup(character, if isSolid then FIGHTER_GROUP else PASSING_GROUP)
	end
end

function Ragdoll.Stand(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local leg = character:FindFirstChild("Left Leg") :: BasePart?
	if not root or not humanoid or not leg then
		return
	end

	local height = humanoid.HipHeight + leg.Size.Y + root.Size.Y / 2
	local params = MapCast.params(character)
	params.CollisionGroup = PASSING_GROUP
	local position = root.Position
	local above = position + Vector3.yAxis * GROUND_REACH
	local ground = workspace:Raycast(above, -Vector3.yAxis * (GROUND_REACH + height), params)
	if ground then
		position = Vector3.new(position.X, ground.Position.Y + height, position.Z)
		root.AssemblyLinearVelocity *= Vector3.new(1, 0, 1)
	end

	local look = Vector3.yAxis:Cross(root.CFrame.RightVector)
	if look.Magnitude < FLAT_ENOUGH then
		look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	root.CFrame = CFrame.lookAlong(position, look)
	root.AssemblyAngularVelocity = Vector3.zero
end

function Ragdoll.SetPreview(character: Model)
	local rig = character:FindFirstChild(RIG_NAME)
	for _, item in rig and rig:GetChildren() or {} do
		if item:IsA("BasePart") then
			item.CollisionGroup = PREVIEW_GROUP
		end
	end
end

function Ragdoll.SetOwner(character: Model, owner: Player?)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(owner)
		end
	end
end

function Ragdoll.SetBody(humanoid: Humanoid, isLimp: boolean)
	if isLimp then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	elseif humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

return Ragdoll
