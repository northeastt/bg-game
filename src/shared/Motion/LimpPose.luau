local RunService = game:GetService("RunService")

local LimpPose = {}

local EASE_TIME = 0.25
local WELD_NAME = "RootWeld"

local function shouldersAndHips(torso: BasePart, rig: Instance)
	local found = {}
	for _, socket in rig:GetChildren() do
		local motor = socket:IsA("BallSocketConstraint") and torso:FindFirstChild(socket.Name)
		if motor and motor:IsA("Motor6D") and motor.Part1 then
			table.insert(found, { Anchor = socket.Attachment0, Motor = motor })
		end
	end
	return found
end

function LimpPose.Start(root: BasePart, torso: BasePart, rig: Instance)
	local rootJoint = root:FindFirstChild("RootJoint")
	if not rootJoint or not rootJoint:IsA("Motor6D") or rig:FindFirstChild(WELD_NAME) then
		return
	end

	local limbs = shouldersAndHips(torso, rig)
	for _, limb in limbs do
		local joint = limb.Motor.Part1.CFrame * limb.Motor.C1
		limb.From = torso.CFrame:PointToObjectSpace(joint.Position)
		limb.Anchor.Position = limb.From
	end

	local from = root.CFrame:ToObjectSpace(torso.CFrame)
	local rest = rootJoint.C0 * rootJoint.C1:Inverse()
	local weld = Instance.new("Weld")
	weld.Name = WELD_NAME
	weld.Part0 = root
	weld.Part1 = torso
	weld.C0 = from
	weld.Parent = rig
	rootJoint.Enabled = false

	local elapsed = 0
	local step
	step = RunService.PreSimulation:Connect(function(deltaTime)
		if weld.Parent ~= rig then
			step:Disconnect()
			return
		end
		elapsed += deltaTime
		local alpha = math.min(elapsed / EASE_TIME, 1)
		alpha = alpha * alpha * (3 - 2 * alpha)
		weld.C0 = from:Lerp(rest, alpha)
		for _, limb in limbs do
			limb.Anchor.Position = limb.From:Lerp(limb.Motor.C0.Position, alpha)
		end
		if alpha >= 1 then
			step:Disconnect()
		end
	end)
end

function LimpPose.Stop(root: BasePart, torso: BasePart, rig: Instance)
	local weld = rig:FindFirstChild(WELD_NAME)
	if not weld then
		return
	end
	local rootJoint = root:FindFirstChild("RootJoint") :: Motor6D
	rootJoint.Enabled = true
	weld:Destroy()
	for _, limb in shouldersAndHips(torso, rig) do
		limb.Anchor.Position = limb.Motor.C0.Position
	end
end

return LimpPose
