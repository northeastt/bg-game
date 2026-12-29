local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Cleanup = require(Framework.Util.Cleanup)
local Fighter = require(Framework.Combat.Fighter)
local History = require(Framework.Combat.History)
local Moves = require(Framework.Moves)
local Ragdoll = require(Framework.Motion.Ragdoll)
local Signal = require(Framework.Packages.Signal)

local Weapons = require(script.Parent.Weapons)

local Roster = {}
Roster.__index = Roster

local TAG = "Fighter"
local MAX_LIMP_WAIT = 0.2
local PUBLIC = { Blocking = true, Ragdolled = true, Immune = true }

function Roster.new(now: () -> number)
	return setmetatable({
		Joined = Signal.new(),
		Left = Signal.new(),
		Entries = {},
		History = History.new(),
		now = now,
		lastId = 0,
	}, Roster)
end

function Roster:Add(model: Model, kitName: string, receive: (kind: string, message: any) -> ())
	self.lastId += 1
	local entry = {
		Id = self.lastId,
		Model = model,
		Humanoid = model:FindFirstChildOfClass("Humanoid"),
		Root = model:FindFirstChild("HumanoidRootPart"),
		Fighter = Fighter.new(self.lastId, Moves.Kit(kitName), self.now),
		Receive = receive,
		cleanup = Cleanup.new(),
	}
	self.Entries[entry.Id] = entry

	Weapons.attach(model, entry.Fighter.Kit)
	Ragdoll.Build(model)
	self:Publish(entry)
	entry.cleanup:Add(entry.Humanoid.Died:Connect(function()
		Ragdoll.SetJoints(model, true, entry.Player == nil)
		self:Remove(entry)
	end))
	entry.cleanup:Add(model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			self:Remove(entry)
		end
	end))
	self:Record(entry)
	self.Joined:Fire(entry)
	return entry
end

function Roster:SetLimp(entry, isLimp: boolean)
	local change = (entry.limpChange or 0) + 1
	entry.limpChange = change
	local function set()
		if entry.limpChange == change then
			Ragdoll.SetJoints(entry.Model, isLimp, entry.Player == nil)
			if isLimp then
				Ragdoll.SetOwner(entry.Model, entry.Player)
			end
		end
	end

	local wait = if isLimp and entry.Player then math.min(entry.Player:GetNetworkPing(), MAX_LIMP_WAIT) else 0
	if wait > 0 then
		task.delay(wait, set)
	else
		set()
	end
end

function Roster:Publish(entry)
	local model = entry.Model
	model:SetAttribute("Kit", entry.Fighter.Kit.Name)
	model:SetAttribute("FighterId", entry.Id)
	model:AddTag(TAG)

	local function show(name: string, isActive: boolean)
		if PUBLIC[name] then
			model:SetAttribute(name, isActive or nil)
		end
		if name == "Ragdolled" then
			self:SetLimp(entry, isActive)
		end
	end
	entry.cleanup:Add(entry.Fighter.Status.Added:Connect(function(name)
		show(name, true)
	end))
	entry.cleanup:Add(entry.Fighter.Status.Removed:Connect(function(name)
		show(name, false)
	end))
end

function Roster:Remove(entry)
	if self.Entries[entry.Id] ~= entry then
		return
	end
	self.Entries[entry.Id] = nil
	entry.limpChange = (entry.limpChange or 0) + 1
	entry.cleanup:Run()
	entry.Model:RemoveTag(TAG)
	self.Left:Fire(entry)
end

function Roster:Record(entry)
	local frame = entry.Root.CFrame
	self.History:Record(entry.Id, self.now(), frame.Position, frame.LookVector)
end

function Roster:Step()
	for _, entry in self.Entries do
		self:Record(entry)
		if entry.Player then
			Ragdoll.UpdateSolid(entry.Model, entry.Fighter.Status:Has("Dashing"))
		end
	end
end

function Roster:Seen(viewerId: number)
	local others = {}
	for id, entry in self.Entries do
		if id ~= viewerId then
			local frame = entry.Root.CFrame
			local status = entry.Fighter.Status
			table.insert(others, {
				Id = id,
				Position = frame.Position,
				Look = frame.LookVector,
				IsBlocking = status:Has("Blocking"),
				IsRagdolled = status:Has("Ragdolled"),
				IsImmune = status:Has("Immune"),
			})
		end
	end
	return others
end

return Roster
