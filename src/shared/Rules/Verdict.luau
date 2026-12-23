local Config = require(script.Parent.Parent.Config.Combat).Block
local HitBox = require(script.Parent.HitBox)

local Verdict = {}

function Verdict.isFacing(target, from: Vector3): boolean
	local toAttacker = (from - target.Position) * Vector3.new(1, 0, 1)
	if toAttacker.Magnitude < 1e-3 then
		return true
	end
	return HitBox.flat(target.Look):Angle(toAttacker) <= Config.Arc / 2 + 1e-3
end

function Verdict.of(hit, from: Vector3, target): string
	if target.IsImmune then
		return "Dodged"
	elseif target.IsRagdolled and not hit.HitsRagdolled then
		return "Down"
	elseif target.IsBlocking and not hit.Unblockable and Verdict.isFacing(target, from) then
		return "Blocked"
	end
	return "Hit"
end

return Verdict
