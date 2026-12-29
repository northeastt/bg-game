local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local HitBox = require(Framework.Rules.HitBox)
local Impact = require(Framework.Rules.Impact)
local View = require(Framework.Config.View)

local Impacts = require(script.Parent.Impacts)
local Launch = require(script.Parent.Launch)
local Reactions = require(script.Parent.Reactions)
local Rivals = require(script.Parent.Parent.Combat.Rivals)

local HitView = {}

local function hitOf(claim, strike)
	return Impact.variant(claim.Swing.Move.Hits[claim.Hit], strike.IsClose)
end

local function react(claim, strike, outcome: string)
	if strike.CancelReaction then
		strike.CancelReaction()
		strike.CancelReaction = nil
	end
	local target = Rivals.find(strike.Target)
	local reaction = hitOf(claim, strike).Reaction
	if target and outcome == "Hit" and reaction then
		strike.CancelReaction = Reactions.play(target, reaction)
	end
end

local function launch(claim, strike, outcome: string)
	local hit = hitOf(claim, strike)
	local target = Rivals.find(strike.Target)
	if target and outcome == "Hit" and (hit.Ragdoll or Rivals.isDown(target)) then
		strike.Launch = Launch.play(target, hit.Push, HitBox.flat(claim.Look))
	end
end

function HitView.attach(character, combatant, shake)
	local attacker = combatant.Attacker
	local cleanup = character.Cleanup

	local function show(claim, strike, outcome: string)
		local target = Rivals.find(strike.Target)
		if target then
			Impacts.show(character.Model, target, hitOf(claim, strike), outcome)
		end
	end

	local function land(claim, strike, outcome: string)
		show(claim, strike, outcome)
		react(claim, strike, outcome)
		launch(claim, strike, outcome)
		if outcome == "Hit" then
			return hitOf(claim, strike).Shake
		end
		return if outcome == "Blocked" then View.BlockedShake else nil
	end

	cleanup:Add(attacker.Contact:Connect(function(claim, strikes)
		local shaking = nil
		for _, strike in strikes do
			local wanted = if strike.IsHeld then nil else land(claim, strike, strike.Guess)
			if wanted and (not shaking or wanted ~= View.BlockedShake) then
				shaking = wanted
			end
		end
		if shaking then
			shake:Play(shaking.Strength, shaking.Time)
		end
	end))
	cleanup:Add(attacker.Released:Connect(function(claim, strike)
		local shaking = land(claim, strike, strike.Outcome)
		if shaking then
			shake:Play(shaking.Strength, shaking.Time)
		end
	end))
	cleanup:Add(attacker.Corrected:Connect(function(claim, strike)
		if strike.IsHeld then
			return
		end
		react(claim, strike, strike.Outcome)
		if strike.Launch and strike.Outcome ~= "Hit" then
			strike.Launch:Reject()
		end
		if strike.Outcome ~= strike.Guess then
			show(claim, strike, strike.Outcome)
		end
	end))
	cleanup:Add(combatant.Struck:Connect(function(hit, message)
		Impacts.show(Rivals.find(message.By), character.Model, hit, message.Outcome)
		local shaking = if message.Outcome == "Blocked" then View.BlockShake else hit.Shake
		shake:Play(shaking.Strength, shaking.Time)
	end))
end

return HitView
