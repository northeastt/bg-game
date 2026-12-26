local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Framework.Config.Dummies)

local Brains = {}

local DASHES = { "Right", "Left" }

local function watch(npc)
	local target = npc:Nearest(Config.SightRange)
	if target then
		npc:Face(target.Root.Position)
	end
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
	watch(npc)
	if not npc.Memory.IsAttacking then
		npc.Memory.IsAttacking = true
		npc.Combatant:Attack(true)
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
