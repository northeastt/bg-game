local Config = require(script.Parent.Parent.Config.Combat).Getup

local Impact = {}

local INTERRUPTED = { "Blocking", "Dashing", "Immune", "Endlag", "Stumble" }

function Impact.variant(hit, isClose: boolean?)
	return if isClose and hit.Close then hit.Close else hit
end

function Impact.interrupt(fighter, at: number)
	for _, name in INTERRUPTED do
		fighter.Status:Cut(name, at)
	end
	fighter.Swing = nil
end

function Impact.apply(fighter, hit, contactAt: number, now: number)
	local status = fighter.Status
	Impact.interrupt(fighter, contactAt)
	if hit.Ragdoll then
		local endsAt = now + hit.Ragdoll
		status:Cut("Stunned", contactAt)
		status:Span("Ragdolled", contactAt, endsAt)
		status:Span("Immune", endsAt, endsAt + Config.ImmuneTime)
	elseif hit.Stun then
		status:Span("Stunned", contactAt, now + hit.Stun)
	end
end

return Impact
