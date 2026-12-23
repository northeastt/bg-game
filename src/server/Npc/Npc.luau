local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Body = require(Framework.Motion.Body)
local Combatant = require(Framework.Combat.Combatant)
local Fighter = require(Framework.Combat.Fighter)
local HitBox = require(Framework.Rules.HitBox)
local MoveRules = require(Framework.Rules.MoveRules)
local Mover = require(Framework.Motion.Mover)

local Npc = {}
Npc.__index = Npc

function Npc.new(arena, model: Model, kitName: string, brain: (npc: any) -> ())
	local self = setmetatable({
		Memory = {},
		arena = arena,
		brain = brain,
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
				return arena.Roster:Seen(self.Entry.Id)
			end,
		},
	})
	self.Body = Body.new(model, self.Combatant, { Now = arena.Now })
	self.Body.Clips:Play("Idle", { Priority = Enum.AnimationPriority.Idle, Looped = true })
	return self
end

function Npc:Step()
	local inbox = self.inbox
	self.inbox = {}
	for _, item in inbox do
		self.Combatant:Receive(item[1], item[2])
	end
	self.Combatant:Step()
	self.brain(self)

	local status = self.Body.Status
	self.Entry.Humanoid.WalkSpeed = MoveRules.walkSpeed(false, 1, status)
	self.Entry.Humanoid.AutoRotate = MoveRules.canTurn(status)

	local outbox = self.outbox
	self.outbox = {}
	for _, item in outbox do
		self.arena:Receive(self.Entry, item[1], item[2])
	end
end

function Npc:Now(): number
	return self.arena.Now()
end

function Npc:Nearest(range: number)
	local position = self.Entry.Root.Position
	local nearest, nearestDistance = nil, range
	for id, other in self.arena.Roster.Entries do
		local distance = (other.Root.Position - position).Magnitude
		if id ~= self.Entry.Id and other.Player and distance <= nearestDistance then
			nearest, nearestDistance = other, distance
		end
	end
	return nearest, nearestDistance
end

function Npc:Face(position: Vector3)
	local root = self.Entry.Root
	if self.Body.Status:Has("Stunned", "Ragdolled", "NoTurn") or Mover.Get(root) then
		return
	end
	local toTarget = (position - root.Position) * Vector3.new(1, 0, 1)
	if toTarget.Magnitude > 1 then
		root.CFrame = CFrame.lookAlong(root.Position, HitBox.flat(toTarget))
	end
end

function Npc:Destroy()
	self.Body:Destroy()
	self.arena.Roster:Remove(self.Entry)
	self.Entry.Model:Destroy()
end

return Npc
