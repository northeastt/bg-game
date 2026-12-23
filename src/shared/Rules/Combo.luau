local Config = require(script.Parent.Parent.Config.Combat).Attack

local Combo = {}

local RESET_BY = { "Stunned", "Ragdolled" }

function Combo.next(fighter, at: number): number
	local last = fighter.LastAttack
	if not last or at - last.StartedAt > Config.ComboReset then
		return 1
	end
	for _, name in RESET_BY do
		if fighter.Status:HadBetween(name, last.StartedAt, at) then
			return 1
		end
	end
	return if last.Step >= #fighter.Kit.Attack then 1 else last.Step + 1
end

function Combo.pick(kit, step: number, height: number, isJumpHeld: boolean)
	if step == #kit.Attack then
		if height >= Config.DownslamHeight then
			return kit.Downslam
		elseif isJumpHeld then
			return kit.Uptilt
		end
	end
	return kit.Attack[step]
end

function Combo.stepOf(kit, move): number?
	if move == kit.Uptilt or move == kit.Downslam then
		return #kit.Attack
	end
	return table.find(kit.Attack, move)
end

return Combo
