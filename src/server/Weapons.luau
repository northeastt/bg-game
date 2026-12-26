local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Weapons = {}

local function findTemplate(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Weapons")
	return folder and folder:FindFirstChild(name) :: Model?
end

function Weapons.attach(character: Model, kit)
	local spec = not character:GetAttribute("Unarmed") and kit.Weapon
	local limb = spec and character:FindFirstChild(spec.Limb) :: BasePart?
	if not limb or character:FindFirstChild(spec.Model) then
		return
	end
	local template = findTemplate(spec.Model)
	if not template then
		warn(`No weapon named {spec.Model} in ReplicatedStorage.Assets.Weapons`)
		return
	end

	local weapon = template:Clone()
	local motor = weapon:FindFirstChildOfClass("Motor6D") :: Motor6D
	local grip = motor.C0
	local scale = character:GetScale()
	weapon:ScaleTo(scale)
	motor.C0 = grip.Rotation + grip.Position * scale
	weapon:PivotTo(limb.CFrame * motor.C0)
	weapon.Parent = character
	motor.Part0 = limb
	motor.Parent = limb
end

return Weapons
