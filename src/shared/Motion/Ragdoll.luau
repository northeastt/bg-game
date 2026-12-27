local PhysicsService = game:GetService("PhysicsService")

local LimpPose = require(script.Parent.LimpPose)

local Ragdoll = {}

local GROUP = "Ragdoll"
local FIGHTER_GROUP = "Fighter"
local LIMP_GROUP = "Limp"
local PREVIEW_GROUP = "RagdollPreview"
local RIG_NAME = "RagdollRig"
local COLLIDER_SCALE = 0.85
local COLLIDER_PHYSICS = PhysicalProperties.new(1, 0.3, 0, 1, 100)
local ONE_PIECE = "Body"
local ONE_PIECE_SCALE = 0.95
local TIP_SPEED = 3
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

local function tip(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyAngularVelocity += root.CFrame.RightVector * TIP_SPEED
	end
end

function Ragdoll.RegisterGroups()
	for _, group in { GROUP, FIGHTER_GROUP, LIMP_GROUP, PREVIEW_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(GROUP, FIGHTER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, true)
	PhysicsService:CollisionGroupSetCollidable(PREVIEW_GROUP, GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(PREVIEW_GROUP, FIGHTER_GROUP, false)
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
	rig:SetAttribute("Limp", isLimp)
	setGroup(character, if isLimp then LIMP_GROUP else FIGHTER_GROUP)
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
