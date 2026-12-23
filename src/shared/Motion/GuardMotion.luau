local Framework = script.Parent.Parent
local View = require(Framework.Config.View).Block

local GuardMotion = {}

local CLIP = "Block"

function GuardMotion.attach(character, combatant)
	local guard = combatant.Guard
	character.Cleanup:Add(guard.Raised:Connect(function()
		character.Clips:Play(CLIP, { Priority = View.Priority, Fade = View.Fade, Looped = true })
	end))
	character.Cleanup:Add(guard.Lowered:Connect(function()
		character.Clips:Stop(CLIP, View.StopFade)
	end))
end

return GuardMotion
