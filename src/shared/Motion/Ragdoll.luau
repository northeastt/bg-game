local PhysicsService = game:GetService("PhysicsService")

local Ragdoll = {}

local GROUP = "Ragdoll"
local FIGHTER_GROUP = "Fighter"
local RIG_NAME = "RagdollRig"
local COLLIDER_SCALE = 0.85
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

local function addCollider(limb: BasePart, rig: Folder)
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

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = collider
	weld.Parent = collider
	collider.Parent = rig
end

function Ragdoll.RegisterGroups()
	for _, group in { GROUP, FIGHTER_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(GROUP, FIGHTER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, true)
end

function Ragdoll.Build(character: Model)
	local torso = character:FindFirstChild("Torso")
	if not torso or character:FindFirstChild(RIG_NAME) then
		return
	end

	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = FIGHTER_GROUP
		end
	end

	local rig = Instance.new("Folder")
	rig.Name = RIG_NAME
	addCollider(torso, rig)
	for _, name in LIMB_JOINTS do
		local motor = torso:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			addSocket(motor, rig)
			addCollider(motor.Part1 :: BasePart, rig)
		end
	end
	rig.Parent = character

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.RequiresNeck = false
		humanoid.BreakJointsOnDeath = false
	end
end

function Ragdoll.SetJoints(character: Model, isLimp: boolean)
	local torso = character:FindFirstChild("Torso")
	local rig = character:FindFirstChild(RIG_NAME)
	if not torso or not rig then
		return
	end

	for _, name in LIMB_JOINTS do
		local motor = torso:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			motor.Enabled = not isLimp
		end
	end
	for _, item in rig:GetChildren() do
		if item:IsA("BallSocketConstraint") then
			item.Enabled = isLimp
		elseif item:IsA("BasePart") then
			item.CanCollide = isLimp
		end
	end
end

function Ragdoll.SetBody(humanoid: Humanoid, isLimp: boolean)
	humanoid.PlatformStand = isLimp
	if isLimp then
		humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)
	elseif humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

return Ragdoll
