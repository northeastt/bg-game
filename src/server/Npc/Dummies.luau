local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local CombatConfig = require(Framework.Config.Combat)
local Config = require(Framework.Config.Dummies)
local Moves = require(Framework.Moves)

local Brains = require(script.Parent.Brains)
local Npc = require(script.Parent.Npc)

local Dummies = {}
Dummies.__index = Dummies

local function brainOf(template: Model): string
	local name = template:GetAttribute("Brain") or Config.DefaultBrain
	if not Brains[name] then
		warn(`{template.Name} has an unknown Brain: {name}`)
	end
	return if Brains[name] then name else Config.DefaultBrain
end

local function kitOf(template: Model): string
	local wanted = template:GetAttribute("Kit")
	return if Moves.Has(wanted) then wanted else CombatConfig.DefaultKit
end

local function build(template: Model): Model
	local model = template:Clone()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	return model
end

function Dummies.new(arena)
	local self = setmetatable({ arena = arena, active = {} }, Dummies)
	self.folder = workspace:FindFirstChild(Config.Folder)
	for _, template in if self.folder then self.folder:GetChildren() else {} do
		if template:IsA("Model") and template:FindFirstChildOfClass("Humanoid") then
			template.Parent = nil
			task.spawn(self.Spawn, self, template)
		end
	end
	return self
end

function Dummies:Spawn(template: Model)
	local brain = brainOf(template)
	local model = build(template)
	model:SetAttribute("Unarmed", not Config.ArmedBrains[brain])
	model.Parent = self.folder
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)

	local npc = Npc.new(self.arena, model, kitOf(template), Brains[brain])
	self.active[npc] = true
	npc.Entry.Humanoid.Died:Once(function()
		self.active[npc] = nil
		task.wait(Config.RespawnTime)
		npc:Destroy()
		self:Spawn(template)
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
