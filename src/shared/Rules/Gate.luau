local Config = require(script.Parent.Parent.Config.Combat)

local Gate = {}

local BLOCKED_BY = {
	Attack = { "Stunned", "Ragdolled", "Endlag", "Blocking" },
	Skill = { "Stunned", "Ragdolled", "Endlag", "Blocking" },
	Block = { "Stunned", "Ragdolled", "Endlag", "Stumble", "Dashing", "BlockCooldown" },
	SideDash = { "Stunned", "Ragdolled", "Stumble", "Dashing", "NoSideDash", "SideDashCooldown" },
	BackDash = { "Stunned", "Ragdolled", "Stumble", "Dashing", "SideDashCooldown" },
	FrontDash = { "Stunned", "Ragdolled", "Stumble", "Dashing", "FrontDashCooldown" },
	Evasive = { "Stunned", "Dashing", "EvasiveCooldown" },
	Jump = { "Stunned", "Ragdolled", "Endlag", "Stumble", "Blocking", "NoJump" },
}

function Gate.cooldownName(move): string
	return move.Name .. "Cooldown"
end

function Gate.check(fighter, action: string, at: number, slack: number?): (boolean, string?)
	local status = fighter.Status
	for _, name in BLOCKED_BY[action] do
		if status:HasAt(name, at, slack) then
			return false, name
		end
	end
	if action == "Evasive" and status:LastEnd("Ragdolled") <= at - Config.Timing.MaxRewind then
		return false, "NotRagdolled"
	end

	local swing = fighter.Swing
	local opensAt = swing and swing.Opens[action]
	if opensAt and at + (slack or 0) < opensAt then
		return false, "Attacking"
	end
	return true
end

function Gate.checkSkill(fighter, move, at: number, slack: number?): (boolean, string?)
	if fighter.Status:HasAt(Gate.cooldownName(move), at, slack) then
		return false, "Cooldown"
	end
	return Gate.check(fighter, "Skill", at, slack)
end

return Gate
