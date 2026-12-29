local Framework = script.Parent.Parent
local AirMotion = require(script.Parent.AirMotion)
local Mover = require(script.Parent.Mover)
local View = require(Framework.Config.View).Swing

local SwingMotion = {}

local function follow(character, claim, strikes)
	local push = claim.Swing.Move.Hits[claim.Hit].Follow
	if not push or Mover.Get(character.Root) then
		return
	end
	for _, strike in strikes do
		if strike.Guess == "Hit" then
			Mover.Start(character.Root, {
				Velocity = character:FlatLook() * push.Forward,
				Force = Vector3.new(push.Force, 0, push.Force),
				Duration = push.Time,
			})
			return
		end
	end
end

local function fadeOf(move, elapsed: number): number
	if move.Bridge then
		return 0
	end
	return math.max((move.Blend or View.Fade) - elapsed, View.MinFade)
end

function SwingMotion.attach(character, combatant, now: () -> number)
	local attacker = combatant.Attacker
	local cleanup = character.Cleanup
	local lastClip = nil
	local air = nil

	local function settle(swing, clip: string, elapsed: number)
		local fade = swing.Move.Settle
		if not fade then
			return
		end
		task.delay(swing.Move.Length - fade - elapsed, function()
			if combatant.Fighter.Swing == swing and not swing.IsOver then
				character.Clips:Stop(clip, fade)
			end
		end)
	end

	cleanup:Add(attacker.Started:Connect(function(swing)
		local clip = swing.Move.Animation
		local elapsed = now() - swing.StartedAt
		local fade = fadeOf(swing.Move, elapsed)
		if lastClip and lastClip ~= clip then
			character.Clips:Stop(lastClip, fade)
		end
		lastClip = clip
		if clip then
			character.Clips:Play(clip, {
				Priority = View.Priority,
				Fade = fade,
				From = elapsed,
			})
			settle(swing, clip, elapsed)
		end
		air = AirMotion.start(character, swing, now)
	end))
	cleanup:Add(attacker.Ended:Connect(function(swing, reason)
		local clip = swing.Move.Animation
		if clip and reason ~= "Finished" and reason ~= "Chained" then
			character.Clips:Stop(clip, View.StopFade)
		end
		if air and reason ~= "Finished" then
			air:Stop()
		end
	end))
	cleanup:Add(attacker.Contact:Connect(function(claim, strikes)
		follow(character, claim, strikes)
	end))
end

return SwingMotion
