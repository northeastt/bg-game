local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Framework.Config.Dummies)

local Brains = {}

local DASHES = { "Right", "Left" }

local function watch(npc)
	local target, distance = npc:Nearest(Config.SightRange)
	if target then
		npc:Face(target.Root.Position)
	end
	return target, distance
end

function Brains.Idle() end

function Brains.Block(npc)
	watch(npc)
	if not npc.Memory.IsBlocking then
		npc.Memory.IsBlocking = true
		npc.Combatant:Block(true)
	end
end

function Brains.Attack(npc)
	local target, distance = watch(npc)
	local isInReach = target ~= nil and distance <= Config.ReachRange
	if isInReach ~= npc.Memory.IsAttacking then
		npc.Memory.IsAttacking = isInReach
		npc.Combatant:Attack(isInReach)
	end
end

function Brains.Dash(npc)
	watch(npc)
	local memory = npc.Memory
	local now = npc:Now()
	if now >= (memory.DashAt or 0) then
		memory.DashAt = now + Config.DashInterval
		local dashes = memory.Dashes or 0
		if npc.Combatant:Dash(DASHES[dashes % #DASHES + 1]) then
			memory.Dashes = dashes + 1
		end
	end
end

return Brains
