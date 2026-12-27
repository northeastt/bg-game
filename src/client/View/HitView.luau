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

local function launch(claim, strike)
	local hit = hitOf(claim, strike)
	local target = Rivals.find(strike.Target)
	if target and strike.Guess == "Hit" and (hit.Ragdoll or Rivals.isDown(target)) then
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

	cleanup:Add(attacker.Contact:Connect(function(claim, strikes)
		local shaking = nil
		for _, strike in strikes do
			show(claim, strike, strike.Guess)
			react(claim, strike, strike.Guess)
			launch(claim, strike)
			if strike.Guess == "Hit" then
				shaking = hitOf(claim, strike).Shake
			elseif strike.Guess == "Blocked" then
				shaking = shaking or View.BlockedShake
			end
		end
		if shaking then
			shake:Play(shaking.Strength, shaking.Time)
		end
	end))
	cleanup:Add(attacker.Corrected:Connect(function(claim, strike)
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
