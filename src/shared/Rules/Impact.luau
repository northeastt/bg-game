local Config = require(script.Parent.Parent.Config.Combat)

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
	local wasDown = status:HasAt("Ragdolled", contactAt)
	local downUntil = if wasDown then status:LastEnd("Ragdolled") else now
	Impact.interrupt(fighter, contactAt)
	if hit.Ragdoll or wasDown then
		if not wasDown then
			fighter.DownSince = contactAt
		end
		local longest = (fighter.DownSince or contactAt) + Config.Ragdoll.MaxTime
		local endsAt = math.max(downUntil, math.min(now + (hit.Ragdoll or 0), longest))
		status:Cut("Stunned", contactAt)
		status:Span("Ragdolled", contactAt, endsAt)
		status:Span("Immune", endsAt, endsAt + Config.Getup.ImmuneTime)
	elseif hit.Stun then
		status:Span("Stunned", contactAt, now + hit.Stun)
	end
end

return Impact
