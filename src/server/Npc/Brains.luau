local Brains = {}

function Brains.Idle() end

function Brains.Block(npc)
	npc.Combatant:Block(true)
end

function Brains.Attack(npc)
	npc.Combatant:Attack(true)
end

return Brains
