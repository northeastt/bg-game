local Framework = script.Parent.Parent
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

local function tailOf(swing, at: number): number
	local hits = swing.Move.Hits
	return swing.StartedAt + hits[#hits].At + View.DashTail - at
end

function SwingMotion.attach(character, combatant, now: () -> number)
	local attacker = combatant.Attacker
	local cleanup = character.Cleanup
	local lastClip, lastSwing = nil, nil

	cleanup:Add(attacker.Started:Connect(function(swing)
		local clip = swing.Move.Animation
		local elapsed = now() - swing.StartedAt
		local fade = fadeOf(swing.Move, elapsed)
		if lastClip and lastClip ~= clip then
			character.Clips:Stop(lastClip, fade)
		end
		lastClip, lastSwing = clip, swing
		if clip then
			character.Clips:Play(clip, {
				Priority = View.Priority,
				Fade = fade,
				From = elapsed,
			})
		end
	end))
	cleanup:Add(attacker.Ended:Connect(function(swing, reason)
		local clip = swing.Move.Animation
		if clip and reason ~= "Finished" and reason ~= "Chained" then
			character.Clips:Stop(clip, View.StopFade)
		end
	end))
	cleanup:Add(attacker.Contact:Connect(function(claim, strikes)
		follow(character, claim, strikes)
	end))
	cleanup:Add(combatant.Dasher.Started:Connect(function(dash)
		local swing, clip = lastSwing, lastClip
		if not clip then
			return
		end
		local tail = if dash.Direction == "Forward" then 0 else tailOf(swing, now())
		if tail <= 0 then
			character.Clips:Stop(clip, View.DashFade)
			return
		end
		task.delay(tail, function()
			if lastSwing == swing and character.Status:Has("Dashing") then
				character.Clips:Stop(clip, View.DashFade)
			end
		end)
	end))
end

return SwingMotion
