local Controls = {}

local SKILLS = { "Skill1", "Skill2", "Skill3", "Skill4" }

function Controls.attach(cleanup, input, parts)
	local combatant = parts.Combatant

	local function onHold(name: string, handler: (isHeld: boolean) -> ())
		cleanup:Add(input:OnPressed(name, function()
			handler(true)
		end))
		cleanup:Add(input:OnReleased(name, function()
			handler(false)
		end))
	end

	onHold("Attack", function(isHeld)
		if isHeld then
			parts.LockOn:FaceSoftTarget()
		end
		combatant:Attack(isHeld)
	end)
	onHold("Block", function(isHeld)
		combatant:Block(isHeld)
	end)
	onHold("Dash", function(isHeld)
		parts.DashInput:Hold(isHeld)
	end)
	cleanup:Add(input:OnPressed("Jump", function()
		combatant:Feint()
	end))
	cleanup:Add(input:OnPressed("LockOn", function()
		parts.LockOn:Toggle()
	end))
	for slot, name in SKILLS do
		cleanup:Add(input:OnPressed(name, function()
			combatant:Skill(slot)
		end))
	end

	if input:IsHeld("Block") then
		combatant:Block(true)
	end
end

return Controls
