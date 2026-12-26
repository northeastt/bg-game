local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Body = require(Framework.Motion.Body)
local Combatant = require(Framework.Combat.Combatant)
local Config = require(Framework.Config.Dummies)
local Fighter = require(Framework.Combat.Fighter)
local MoveRules = require(Framework.Rules.MoveRules)

local Npc = {}
Npc.__index = Npc

function Npc.new(arena, model: Model, kitName: string, brain: (npc: any) -> ())
	local self = setmetatable({
		arena = arena,
		busyAt = arena.Now(),
		inbox = {},
		outbox = {},
	}, Npc)

	self.Entry = arena.Roster:Add(model, kitName, function(kind, message)
		table.insert(self.inbox, { kind, message })
	end)
	local fighter = Fighter.new(self.Entry.Id, self.Entry.Fighter.Kit, arena.Now)
	self.Combatant = Combatant.new(fighter, {
		Now = arena.Now,
		Send = function(kind, message)
			table.insert(self.outbox, { kind, message })
		end,
		World = {
			Body = function()
				local frame = self.Entry.Root.CFrame
				return { Position = frame.Position, Look = frame.LookVector, Height = 0, IsJumpHeld = false }
			end,
			Others = function()
				return self:Players()
			end,
		},
	})
	self.Body = Body.new(model, self.Combatant, { Now = arena.Now })
	self.home = self.Entry.Root.CFrame
	self.Combatant.Struck:Connect(function()
		self.busyAt = arena.Now()
	end)
	self.Combatant.Attacker.Contact:Connect(function(_, strikes)
		if #strikes > 0 then
			self.busyAt = arena.Now()
		end
	end)
	self.Body.Clips:Play("Idle", { Priority = Enum.AnimationPriority.Idle, Looped = true })
	brain(self)
	return self
end

function Npc:Step()
	local inbox = self.inbox
	self.inbox = {}
	for _, item in inbox do
		self.Combatant:Receive(item[1], item[2])
	end
	self.Combatant:Step()
	self:StayHome()

	local status = self.Body.Status
	self.Entry.Humanoid.WalkSpeed = MoveRules.walkSpeed(false, 1, status)
	self.Entry.Humanoid.AutoRotate = MoveRules.canTurn(status)

	local outbox = self.outbox
	self.outbox = {}
	for _, item in outbox do
		self.arena:Receive(self.Entry, item[1], item[2])
	end
end

function Npc:Players()
	local players = {}
	for _, other in self.arena.Roster:Seen(self.Entry.Id) do
		if self.arena.Roster.Entries[other.Id].Player then
			table.insert(players, other)
		end
	end
	return players
end

function Npc:StayHome()
	local now = self.arena.Now()
	if self.Body.Status:Has("Stunned", "Ragdolled") then
		self.busyAt = now
	end
	if now - self.busyAt < Config.ReturnTime then
		return
	end

	local root = self.Entry.Root
	local offset = root.Position - self.home.Position
	local turn = root.CFrame.LookVector:Angle(self.home.LookVector)
	if (offset * Vector3.new(1, 0, 1)).Magnitude > Config.ReturnDistance or turn > Config.ReturnAngle then
		root.CFrame = self.home
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	else
		self.home += Vector3.yAxis * offset.Y
	end
end

function Npc:Destroy()
	self.Body:Destroy()
	self.arena.Roster:Remove(self.Entry)
	self.Entry.Model:Destroy()
end

return Npc
