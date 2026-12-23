local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Framework.Config.Dummies)

local Brains = require(script.Parent.Brains)
local Npc = require(script.Parent.Npc)

local Dummies = {}
Dummies.__index = Dummies

local function buildModel(name: string, position: Vector3): Model
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	model.Name = name
	for _, item in model:GetDescendants() do
		if item:IsA("BaseScript") then
			item:Destroy()
		end
	end
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.pi, 0))
	return model
end

function Dummies.new(arena)
	local folder = Instance.new("Folder")
	folder.Name = "Dummies"
	folder.Parent = workspace

	local self = setmetatable({ arena = arena, folder = folder, active = {} }, Dummies)
	for _, spec in Config.List do
		task.spawn(self.Spawn, self, spec)
	end
	return self
end

function Dummies:Spawn(spec)
	local model = buildModel(spec.Name, spec.Position)
	model.Parent = self.folder
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)

	local npc = Npc.new(self.arena, model, spec.Kit, Brains[spec.Brain])
	self.active[npc] = true
	npc.Entry.Humanoid.Died:Once(function()
		self.active[npc] = nil
		task.wait(Config.RespawnTime)
		npc:Destroy()
		self:Spawn(spec)
	end)
end

function Dummies:Step()
	for npc in self.active do
		if npc.Entry.Root.Parent then
			npc:Step()
		else
			npc.Entry.Humanoid.Health = 0
		end
	end
end

return Dummies
